--[[
    ArcadiaNexus – Bubble Shooter
    Games/BubbleShooter/Logic.lua

    Reine Spielregeln, kein UI, kein Timer.
    Hex-Layout: abwechselnd lange und kurze Reihen, siehe unten.
    y wächst nach unten; Schuss fliegt nach oben (vy < 0).
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BS_Logic = {}
local L = ArcadiaNexus.BS_Logic

-- Raster von Wand zu Wand, abwechselnd lange Reihen (COLS Felder) und kurze (COLS - 1, halbe Kugel versetzt).
-- Dadurch gibt es keinen Streifen ohne Felder an der Wand und jede Form lässt sich spiegeln
-- (docs/GDD/BubbleShooter/03_LEVEL_UND_FLUGBAHN.md). state.parity: 0 = Reihe 1 ist lang, 1 = Reihe 1 ist kurz.
L.CELL        = 30
L.RADIUS      = L.CELL / 2
L.PAD         = 6
-- Kontaktabstand der Mittelpunkte in Kugelbreiten: Im Vorbeiflug dürfen sich Kugeln leicht überlappen.
L.CONTACT     = 0.84
L.HEX_W       = L.CELL
L.HEX_H       = L.CELL * math.sqrt(3) / 2
L.COLS        = 11
L.ROWS        = 12
L.DANGER_ROW  = 11
L.COLOR_COUNT = 6
-- Sonderkugeln der Kampagne, ohne Farbe (AB12): Der Runenstein platzt nie, er fällt nur oder wird von einer Kraft getroffen.
-- Der Energiekern explodiert, sobald direkt daneben etwas platzt, und reißt seine Nachbarn mit.
L.STONE       = 7
L.CORE        = 8
L.POP_MIN     = 3
L.SHOT_SPEED  = 840
L.ARENA_W     = 335
L.ARENA_H     = 462
L.GRID_W      = L.COLS * L.HEX_W
L.FIELD_W     = L.ARENA_W
L.GRID_LEFT   = (L.FIELD_W - L.GRID_W) * 0.5
L.GRID_H      = (L.ROWS - 1) * L.HEX_H + L.CELL
L.FIELD_H     = L.ARENA_H
L.SHOOTER_X   = L.FIELD_W / 2
L.SHOOTER_Y   = 421       -- Drehpunkt der Kanone, in der Schale ihres Sockels
L.SHOT_MAX_LIFE = 3.2     -- Reserve: der flachste Schuss (AIM_MAX) braucht bis zur Decke rund 2,7 s
-- Grenzen für Maus und Pad (Audit 1.3.0, N-068): Rohr, Ziellinie und Schuss haben denselben Winkel, und der Schuss
-- erreicht immer die Decke.
L.AIM_MIN     = -math.pi + 0.18
L.AIM_MAX     = -0.18

L.POP_POINTS  = 10
L.DROP_POINTS = 25

L.POWER_MAX          = 100
L.POWER_PER_SUCCESS  = 22
L.OVERCHARGE_STREAK  = 5
L.OVERCHARGE_SECS    = 10
L.OVERCHARGE_SCORE   = 2
L.OVERCHARGE_POWER   = 2

L.TIME_START         = 120
L.MISS_PHASES        = { 6, 5, 4, 3 }
L.ROWS_PER_PHASE     = 4

L.POWERS = { "joker", "bomb", "lightning", "dragonfire" }

L.AIM = {
    easy   = { length = 420, bounce = true  },
    normal = { length = 180, bounce = true  },
    hard   = { length = 140, bounce = false },
}

-- Nachbarn {Reihe, Spalte}: LONG für lange, SHORT für kurze (versetzte) Reihen
local N_LONG  = { { 0, 1 }, { -1, 0 }, { -1, -1 }, { 0, -1 }, { 1, -1 }, { 1, 0 } }
local N_SHORT = { { 0, 1 }, { -1, 1 }, { -1,  0 }, { 0, -1 }, { 1,  0 }, { 1, 1 } }

local function Shuffle(tbl)
    local AU = ArcadiaNexus.ArrayUtils
    if AU and AU.Shuffle then
        return AU.Shuffle(tbl)
    end
    for i = #tbl, 2, -1 do
        local j = math.random(i)
        tbl[i], tbl[j] = tbl[j], tbl[i]
    end
    return tbl
end

local function Dist2(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return dx * dx + dy * dy
end

function L.ScoreKey(mode, difficulty)
    return (mode or "endless") .. "_" .. (difficulty or "easy")
end

function L:IsLongRow(row, parity)
    return (row + (parity or 0)) % 2 == 1
end

function L:RowCols(state, row)
    return self:IsLongRow(row, state.parity) and state.cols or state.cols - 1
end

function L:InBounds(state, row, col)
    return row >= 1 and row <= state.rows and col >= 1 and col <= self:RowCols(state, row)
end

function L:Neighbors(state, row, col)
    local dirs = self:IsLongRow(row, state.parity) and N_LONG or N_SHORT
    local out = {}
    for i = 1, 6 do
        local nr, nc = row + dirs[i][1], col + dirs[i][2]
        if self:InBounds(state, nr, nc) then
            out[#out + 1] = { nr, nc }
        end
    end
    return out
end

function L:HexToPixel(row, col, parity)
    local x = self.GRID_LEFT + (col - 1) * self.HEX_W + (self:IsLongRow(row, parity) and 0 or self.HEX_W * 0.5) + self.RADIUS
    local y = self.PAD + (row - 1) * self.HEX_H + self.RADIUS
    return x, y
end

-- Grenzen für den Mittelpunkt einer fliegenden Kugel: linke Wand, rechte Wand, Decke
function L:CollisionBounds()
    return self.GRID_LEFT + self.RADIUS, self.GRID_LEFT + self.GRID_W - self.RADIUS, self.PAD + self.RADIUS
end

function L:GetCell(state, row, col)
    local grid = state.grid
    if not grid or not grid[row] then return 0 end
    return grid[row][col] or 0
end

function L:SetCell(state, row, col, color)
    if not state.grid[row] then state.grid[row] = {} end
    state.grid[row][col] = color
end

function L:EmptyGrid(cols, rows)
    local grid = {}
    for r = 1, rows do
        grid[r] = {}
        for c = 1, cols do
            grid[r][c] = 0
        end
    end
    return grid
end

function L:ParseMap(map, cols, rows)
    cols = cols or self.COLS
    rows = rows or self.ROWS
    local grid = self:EmptyGrid(cols, rows)
    if not map or map == "" then return grid end
    map = map:gsub("\r\n", "\n"):gsub("\r", "\n"):gsub("|", "\n")
    local rowIdx = 1
    for line in string.gmatch(map, "[^\n]+") do
        if rowIdx > rows then break end
        for c = 1, math.min(self:IsLongRow(rowIdx) and cols or cols - 1, #line) do
            local ch = line:sub(c, c)
            if ch >= "1" and ch <= "9" then
                grid[rowIdx][c] = tonumber(ch)
            else
                grid[rowIdx][c] = 0
            end
        end
        rowIdx = rowIdx + 1
    end
    return grid
end

function L:EncodeMap(grid, cols, rows)
    cols = cols or self.COLS
    rows = rows or self.ROWS
    local lines = {}
    for r = 1, rows do
        local chars = {}
        for c = 1, cols do
            local v = grid[r] and grid[r][c] or 0
            chars[c] = (v > 0) and tostring(v) or "."
        end
        lines[r] = table.concat(chars)
    end
    return table.concat(lines, "|")
end

function L:SeedRng(state, seed)
    seed = math.floor(tonumber(seed) or 1)
    seed = seed % 2147483647
    if seed <= 0 then seed = 1 end
    state.rngS = seed
end

function L:Rand(state)
    if not state.rngS then self:SeedRng(state, 1) end
    local s = (state.rngS * 48271) % 2147483647
    state.rngS = s
    return s / 2147483647
end

function L:RandInt(state, n)
    if not n or n < 1 then return 1 end
    return math.floor(self:Rand(state) * n) + 1
end

-- Campaign puzzles must be replayable: the same level always begins with
-- the same two bubbles and produces the same following queue.  Endless and
-- time modes deliberately keep their per-run random seed.
function L:CampaignQueueSeed(levelIndex)
    levelIndex = math.max(1, math.floor(tonumber(levelIndex) or 1))
    return 0x5EED + levelIndex * 104729
end

-- Campaign-specific rating rule. CampaignProgress stores the result but
-- intentionally knows nothing about shots, bubbles, or this threshold.
function L:GradeCampaignStars(state)
    if not state or state.mode ~= "shot" then return 0 end
    local limit = math.max(1, tonumber(state.shotLimit) or 1)
    local remaining = math.max(0, limit - (tonumber(state.shotsUsed) or 0))
    if remaining >= math.max(3, math.ceil(limit * 0.35)) then return 3 end
    if remaining >= 1 then return 2 end
    return 1
end

function L:CountOccupied(state)
    local n = 0
    for r = 1, state.rows do
        for c = 1, state.cols do
            if self:GetCell(state, r, c) > 0 then n = n + 1 end
        end
    end
    return n
end

function L:ColorsOnBoard(state)
    local seen, list = {}, {}
    for r = 1, state.rows do
        for c = 1, state.cols do
            local v = self:GetCell(state, r, c)
            if v > 0 and v <= self.COLOR_COUNT and not seen[v] then
                seen[v] = true
                list[#list + 1] = v
            end
        end
    end
    table.sort(list)
    return list
end

function L:PickNextColor(state)
    local colors = self:ColorsOnBoard(state)
    if #colors == 0 then
        local maxC = state.colorCount or self.COLOR_COUNT
        return self:RandInt(state, maxC)
    end
    return colors[self:RandInt(state, #colors)]
end

function L:FillQueue(state)
    state.queue = state.queue or { 0, 0 }
    if (state.queue[1] or 0) == 0 then
        state.queue[1] = self:PickNextColor(state)
    end
    if (state.queue[2] or 0) == 0 then
        state.queue[2] = self:PickNextColor(state)
    end
end

function L:ConsumeQueue(state)
    local color = state.queue[1]
    state.queue[1] = state.queue[2]
    state.queue[2] = self:PickNextColor(state)
    return color
end

function L:FindGroup(state, row, col)
    local color = self:GetCell(state, row, col)
    if color <= 0 then return {} end
    local key = function(r, c) return r * 100 + c end
    local seen, stack, group = {}, { { row, col } }, {}
    seen[key(row, col)] = true
    while #stack > 0 do
        local cell = table.remove(stack)
        group[#group + 1] = cell
        local neigh = self:Neighbors(state, cell[1], cell[2])
        for i = 1, #neigh do
            local nr, nc = neigh[i][1], neigh[i][2]
            local k = key(nr, nc)
            if not seen[k] and self:GetCell(state, nr, nc) == color then
                seen[k] = true
                stack[#stack + 1] = { nr, nc }
            end
        end
    end
    return group
end

function L:CeilingConnected(state)
    local key = function(r, c) return r * 100 + c end
    local seen, stack = {}, {}
    for c = 1, state.cols do
        if self:GetCell(state, 1, c) > 0 then
            local k = key(1, c)
            if not seen[k] then
                seen[k] = true
                stack[#stack + 1] = { 1, c }
            end
        end
    end
    while #stack > 0 do
        local cell = table.remove(stack)
        local neigh = self:Neighbors(state, cell[1], cell[2])
        for i = 1, #neigh do
            local nr, nc = neigh[i][1], neigh[i][2]
            local k = key(nr, nc)
            if not seen[k] and self:GetCell(state, nr, nc) > 0 then
                seen[k] = true
                stack[#stack + 1] = { nr, nc }
            end
        end
    end
    return seen
end

-- Geschafft, sobald keine farbige Kugel mehr hängt; übrige Steine und Kerne lässt PopAndDrop dann fallen.
function L:IsWin(state)
    return #self:ColorsOnBoard(state) == 0
end

function L:IsLoss(state)
    if state.lost then return true end
    for c = 1, state.cols do
        if self:GetCell(state, state.dangerRow, c) > 0 then
            return true
        end
        if state.dangerRow < state.rows and self:GetCell(state, state.rows, c) > 0 then
            return true
        end
    end
    return false
end

-- Nächstes freies Feld. Der Kontaktabstand und das Raster ohne Randstreifen garantieren, dass es höchstens 17,3 px
-- entfernt ist und an der berührten Kugel oder an der Decke liegt.
function L:SnapCell(state, x, y)
    local bestR, bestC, best = nil, nil, 1e18
    for r = 1, state.rows do
        for c = 1, self:RowCols(state, r) do
            if self:GetCell(state, r, c) == 0 then
                local px, py = self:HexToPixel(r, c, state.parity)
                local d = Dist2(x, y, px, py)
                -- Gleichstand: das erste Feld, damit Zielhilfe und Schuss trotz Rundung gleich entscheiden
                if d < best - 1e-3 then bestR, bestC, best = r, c, d end
            end
        end
    end
    return bestR, bestC
end

local function ClearCells(self, state, cells)
    local removed = {}
    for i = 1, #cells do
        local r, c = cells[i][1], cells[i][2]
        local color = self:GetCell(state, r, c)
        if color > 0 then
            removed[#removed + 1] = { r, c, color }
            self:SetCell(state, r, c, 0)
        end
    end
    return removed
end

-- Energiekerne neben (oder unter) den geräumten Feldern zünden. cleared wächst dabei: Kerne können einander auslösen.
local function Detonate(self, state, cleared)
    local i = 1
    while i <= #cleared do
        local blast = cleared[i][3] == self.CORE
        for _, n in ipairs(self:Neighbors(state, cleared[i][1], cleared[i][2])) do
            if blast or self:GetCell(state, n[1], n[2]) == self.CORE then
                cleared[#cleared + 1] = ClearCells(self, state, { n })[1]
            end
        end
        i = i + 1
    end
end

-- Platzen ab (row, col) oder nach einer Kraft (destroyed: schon geräumte Felder), dann fällt alles ohne Halt.
function L:PopAndDrop(state, row, col, destroyed)
    local popped, dropped = {}, {}
    if row and col and self:GetCell(state, row, col) > 0 then
        local group = self:FindGroup(state, row, col)
        if #group >= self.POP_MIN then
            popped = ClearCells(self, state, group)
        end
    end
    Detonate(self, state, destroyed or popped)
    do
        local connected = self:IsWin(state) and {} or self:CeilingConnected(state)
        local falling = {}
        for r = 1, state.rows do
            for c = 1, state.cols do
                if self:GetCell(state, r, c) > 0 and not connected[r * 100 + c] then
                    falling[#falling + 1] = { r, c }
                end
            end
        end
        dropped = ClearCells(self, state, falling)
    end
    return popped, dropped
end

function L:ApplyBomb(state, row, col)
    local cells = { { row, col } }
    local neigh = self:Neighbors(state, row, col)
    for i = 1, #neigh do
        cells[#cells + 1] = neigh[i]
    end
    local destroyed = ClearCells(self, state, cells)
    local _, dropped = self:PopAndDrop(state, nil, nil, destroyed)
    return destroyed, dropped
end

function L:ApplyLightning(state, x, y, color)
    local targets = {}
    for r = 1, state.rows do
        for c = 1, state.cols do
            if self:GetCell(state, r, c) == color then
                local px, py = self:HexToPixel(r, c, state.parity)
                targets[#targets + 1] = { r, c, Dist2(x, y, px, py) }
            end
        end
    end
    table.sort(targets, function(a, b) return a[3] < b[3] end)
    local pick = {}
    for i = 1, math.min(6, #targets) do
        pick[#pick + 1] = { targets[i][1], targets[i][2] }
    end
    local destroyed = ClearCells(self, state, pick)
    local _, dropped = self:PopAndDrop(state, nil, nil, destroyed)
    return destroyed, dropped
end

function L:ApplyDragonDestroy(state, row, col)
    local color = self:GetCell(state, row, col)
    if color <= 0 then return false end
    self:SetCell(state, row, col, 0)
    state.shot.dragonHits = (state.shot.dragonHits or 0) + 1
    state.shot.dragonRemoved = state.shot.dragonRemoved or {}
    state.shot.dragonRemoved[#state.shot.dragonRemoved + 1] = { row, col, color }
    return true
end

function L:MissLimit(state)
    local idx = math.floor((state.rowsSpawned or 0) / self.ROWS_PER_PHASE) + 1
    if idx > #self.MISS_PHASES then idx = #self.MISS_PHASES end
    return self.MISS_PHASES[idx]
end

function L:GenerateRow(state, fillChance)
    fillChance = fillChance or 0.72
    local colors = {}
    local maxC = state.colorCount or self.COLOR_COUNT
    for i = 1, maxC do colors[i] = i end
    local row = {}
    for c = 1, state.cols do
        if self:Rand(state) < fillChance then
            row[c] = colors[self:RandInt(state, #colors)]
        else
            row[c] = 0
        end
    end
    return row
end

function L:SpawnRowFromTop(state)
    for c = 1, state.cols do
        if self:GetCell(state, state.rows, c) > 0 then
            state.lost = true
            return false
        end
        if self:GetCell(state, state.dangerRow, c) > 0 then
            -- wird um eine Reihe nach unten geschoben → Verlust
            state.lost = true
            return false
        end
    end
    for r = state.rows, 2, -1 do
        for c = 1, state.cols do
            self:SetCell(state, r, c, self:GetCell(state, r - 1, c))
        end
    end
    -- Alles rückt eine Reihe tiefer und behält seine Spalte: Lange und kurze Reihen tauschen die Plätze.
    state.parity = 1 - (state.parity or 0)
    local fresh = self:GenerateRow(state, 0.78)
    for c = 1, state.cols do
        self:SetCell(state, 1, c, c <= self:RowCols(state, 1) and fresh[c] or 0)
    end
    state.rowsSpawned = (state.rowsSpawned or 0) + 1
    if self:IsLoss(state) then
        state.lost = true
        return false
    end
    return true
end

function L:TimeBonus(popCount, dropCount)
    local t = 0
    if popCount >= 10 then
        t = 4
    elseif popCount >= 5 then
        t = 2
    elseif popCount >= 3 then
        t = 1
    end
    if dropCount >= 1 then
        t = t + math.max(1, math.floor((dropCount + 1) / 2))
    end
    return t
end

function L:DropFanfare(dropCount)
    if dropCount >= 20 then return "arcane" end
    if dropCount >= 10 then return "massive" end
    if dropCount >= 5 then return "chain" end
    if dropCount >= 1 then return "small" end
    return nil
end

-- Erster Kontakt auf der Strecke (x, y) + t * (ux, uy), t <= reach: Entfernung, Art (wall, ceiling, bubble), Reihe, Spalte
function L:Trace(state, x, y, ux, uy, reach)
    local minX, maxX, minY = self:CollisionBounds()
    local best, kind, hitRow, hitCol = reach, nil, nil, nil
    local function Plane(t, name)
        t = math.max(0, t)
        if t <= best then best, kind = t, name end
    end
    if ux < 0 then Plane((minX - x) / ux, "wall") elseif ux > 0 then Plane((maxX - x) / ux, "wall") end
    if uy < 0 then Plane((minY - y) / uy, "ceiling") end
    local contact = (self.CELL * self.CONTACT) ^ 2
    for r = 1, state.rows do
        for c = 1, self:RowCols(state, r) do
            if self:GetCell(state, r, c) > 0 then
                local px, py = self:HexToPixel(r, c, state.parity)
                local dx, dy = px - x, py - y
                local along = dx * ux + dy * uy
                local off = dx * dx + dy * dy - along * along
                if along > 0 and off < contact then
                    local t = math.max(0, along - math.sqrt(contact - off))
                    if t < best then best, kind, hitRow, hitCol = t, "bubble", r, c end
                end
            end
        end
    end
    return best, kind, hitRow, hitCol
end

-- Die Vorschau rechnet mit derselben Bahn wie der Schuss (Trace), ohne das Feld zu verändern.
-- Powers stop at first contact too; a normal snap marker is never promised for them.
L.AIM_STEP = 8
function L:AimPreview(state, angle, difficulty)
    local spec = self.AIM[difficulty or "normal"] or self.AIM.normal
    local ux, uy = self:Direction(angle)
    local x, y, left, bounced = self.SHOOTER_X, self.SHOOTER_Y, spec.length, false
    local points = { { x, y } }
    while left > 1e-6 do
        local dist, kind, hitRow, hitCol = self:Trace(state, x, y, ux, uy, left)
        for d = self.AIM_STEP, dist - 1e-6, self.AIM_STEP do
            points[#points + 1] = { x + ux * d, y + uy * d }
        end
        x, y, left = x + ux * dist, y + uy * dist, left - dist
        points[#points + 1] = { x, y }
        if kind == "wall" then
            if not spec.bounce or bounced then break end
            ux, bounced = -ux, true
        elseif kind then
            local snap
            if difficulty == "easy" and not state.pendingPower then
                local r, c = self:SnapCell(state, x, y)
                if r then
                    local sx, sy = self:HexToPixel(r, c, state.parity)
                    snap = { sx, sy, row = r, col = c, hitRow = hitRow, hitCol = hitCol }
                end
            end
            return points, bounced, snap
        end
    end
    return points, bounced
end

-- Einheitsrichtung zum Winkel; immer mindestens leicht nach oben
function L:ClampAim(angle) return math.max(self.AIM_MIN, math.min(self.AIM_MAX, angle)) end

function L:Direction(angle)
    local ux, uy = math.cos(angle), math.min(math.sin(angle), -0.12)
    local len = math.sqrt(ux * ux + uy * uy)
    return ux / len, uy / len
end

function L:Fire(state, angle, power)
    if not state or state.shot and state.shot.active then return false end
    if state.won or state.lost then return false end
    power = power or state.pendingPower
    local color = state.queue[1]
    if power == "joker" then
        power = nil
    end
    if power == "bomb" or power == "lightning" or power == "dragonfire" then
        state.pendingPower = nil
        state.stats.powerUsed = (state.stats.powerUsed or 0) + 1
    else
        color = self:ConsumeQueue(state)
        power = nil
    end
    local ux, uy = self:Direction(angle)
    state.shot = {
        active = true,
        x = self.SHOOTER_X,
        y = self.SHOOTER_Y,
        vx = ux * self.SHOT_SPEED,
        vy = uy * self.SHOT_SPEED,
        color = color,
        power = power,
        dragonHits = 0,
        dragonRemoved = {},
        life = 0,
    }
    state.shotsUsed = (state.shotsUsed or 0) + 1
    return true
end

function L:SetJokerColor(state, color)
    if not state or state.pendingPower ~= "joker" then return false end
    local onBoard = self:ColorsOnBoard(state)
    local ok = false
    for i = 1, #onBoard do
        if onBoard[i] == color then ok = true break end
    end
    if not ok then return false end
    state.queue[1] = color
    state.pendingPower = nil
    state.stats.powerUsed = (state.stats.powerUsed or 0) + 1
    return true
end

function L:_FinishShot(shot, kind, bounced)
    shot.active = false
    shot.landed = true
    shot.landKind = kind
    return bounced and "bounce_landed" or "landed"
end

-- Bewegt die Kugel um dt. Wand, Decke und Kugeln sind exakte Schnittpunkte: Das Ergebnis hängt nicht von der Bildrate ab.
function L:TickShot(state, dt)
    local shot = state.shot
    if not shot or not shot.active then return "idle" end
    dt = math.max(0, math.min(dt, 0.1))
    dt = math.min(dt, self.SHOT_MAX_LIFE - (shot.life or 0))
    shot.life = (shot.life or 0) + dt
    local speed = math.sqrt(shot.vx * shot.vx + shot.vy * shot.vy)
    local left, bounced = speed * dt, false
    while left > 1e-9 do
        local ux, uy = shot.vx / speed, shot.vy / speed
        local dist, kind, hitRow, hitCol = self:Trace(state, shot.x, shot.y, ux, uy, left)
        shot.x, shot.y, left = shot.x + ux * dist, shot.y + uy * dist, left - dist
        if kind == "wall" then
            shot.vx, bounced = -shot.vx, true
        elseif kind and shot.power == "dragonfire" then
            if kind == "bubble" then self:ApplyDragonDestroy(state, hitRow, hitCol) end
            if kind == "ceiling" or (shot.dragonHits or 0) >= 4 then
                return self:_FinishShot(shot, "dragonfire", bounced)
            end
        elseif kind then
            shot.hitRow, shot.hitCol = hitRow, hitCol
            return self:_FinishShot(shot, kind, bounced)
        end
    end
    if shot.life >= self.SHOT_MAX_LIFE - 1e-9 then
        return self:_FinishShot(shot, shot.power == "dragonfire" and "dragonfire" or "miss_off", bounced)
    end
    return bounced and "bounce" or "flying"
end

local function GrantPower(self, state)
    local fill = self.POWER_PER_SUCCESS
    if (state.overchargeLeft or 0) > 0 then
        fill = fill * self.OVERCHARGE_POWER
    end
    state.energy = (state.energy or 0) + fill
    if state.energy >= self.POWER_MAX and not state.pendingPower then
        state.energy = state.energy - self.POWER_MAX
        local bag = { "joker", "bomb", "lightning", "dragonfire" }
        Shuffle(bag)
        state.pendingPower = bag[1]
        return state.pendingPower
    end
    if state.energy > self.POWER_MAX then
        state.energy = self.POWER_MAX
    end
    return nil
end

function L:ResolveLanding(state)
    if state.won or state.lost then return {win=state.won,loss=state.lost,popped={},dropped={},destroyed={}} end
    local shot = state.shot
    local result = {
        popped = {},
        dropped = {},
        destroyed = {},
        placed = nil,
        scoreDelta = 0,
        combo = state.combo or 1,
        miss = false,
        win = false,
        loss = false,
        timeBonus = 0,
        powerGranted = nil,
        power = nil,
        overchargeStarted = false,
        rowSpawned = false,
        fanfare = nil,
        snapRow = nil,
        snapCol = nil,
    }
    if not shot or not shot.landed then
        return result
    end

    local power = shot.power
    result.power = power
    local popped, dropped, destroyed = {}, {}, {}

    if shot.power == "dragonfire" or shot.landKind == "dragonfire" then
        destroyed = shot.dragonRemoved or {}
        local _, gravDrop = self:PopAndDrop(state, nil, nil, destroyed)
        dropped = gravDrop
        if #destroyed == 0 and #dropped == 0 then
            result.miss = true
        end
    elseif shot.landKind == "miss_off" then
        result.miss = true
    elseif power == "bomb" then
        local sr, sc = self:SnapCell(state, shot.x, shot.y)
        if not sr then
            sr, sc = shot.hitRow, shot.hitCol
        end
        result.snapRow, result.snapCol = sr, sc
        if sr and sc then
            destroyed, dropped = self:ApplyBomb(state, sr, sc)
        end
    elseif power == "lightning" then
        destroyed, dropped = self:ApplyLightning(state, shot.x, shot.y, shot.color)
    else
        local sr, sc = self:SnapCell(state, shot.x, shot.y)
        result.snapRow, result.snapCol = sr, sc
        if not sr then
            state.lost = true
            result.loss = true
        else
            if sr >= state.dangerRow then
                self:SetCell(state, sr, sc, shot.color)
                state.lost = true
                result.placed = { sr, sc, shot.color }
                result.loss = true
            else
                self:SetCell(state, sr, sc, shot.color)
                result.placed = { sr, sc, shot.color }
                popped, dropped = self:PopAndDrop(state, sr, sc)
            end
        end
    end

    result.popped = popped
    result.dropped = dropped
    result.destroyed = destroyed

    local popN = #popped
    local dropN = #dropped
    local destN = #destroyed
    local success = popN > 0 or dropN > 0 or destN > 0

    if result.loss then
        success = false
    end

    if success then
        local combo = state.combo or 1
        local oc = ((state.overchargeLeft or 0) > 0) and self.OVERCHARGE_SCORE or 1
        local delta = (popN * self.POP_POINTS + dropN * self.DROP_POINTS) * combo * oc
        if destN > 0 and popN == 0 then
            delta = delta + destN * self.POP_POINTS * combo * oc
        end
        state.score = (state.score or 0) + delta
        result.scoreDelta = delta
        result.popScore = (popN * self.POP_POINTS + ((destN > 0 and popN == 0) and destN * self.POP_POINTS or 0)) * combo * oc
        result.dropScore = dropN * self.DROP_POINTS * combo * oc
        state.combo = combo + 1
        result.combo = combo
        if combo > (state.stats.maxCombo or 0) then
            state.stats.maxCombo = combo
        end
        state.successStreak = (state.successStreak or 0) + 1
        if dropN > (state.stats.maxDrop or 0) then
            state.stats.maxDrop = dropN
        end
        result.powerGranted = GrantPower(self, state)
        if (state.overchargeLeft or 0) <= 0 and state.successStreak >= self.OVERCHARGE_STREAK then
            state.overchargeLeft = self.OVERCHARGE_SECS
            state.stats.overchargeCount = (state.stats.overchargeCount or 0) + 1
            result.overchargeStarted = true
        end
        if state.mode == "time" then
            result.timeBonus = self:TimeBonus(popN, dropN)
            state.timeLeft = (state.timeLeft or 0) + result.timeBonus
        end
        result.fanfare = self:DropFanfare(dropN)
        state.misses = 0
    else
        if not result.loss then
            result.miss = true
            state.combo = 1
            state.successStreak = 0
            if state.mode == "endless" then
                state.misses = (state.misses or 0) + 1
                if state.misses >= self:MissLimit(state) then
                    state.misses = 0
                    result.rowSpawned = self:SpawnRowFromTop(state)
                    if state.lost then result.loss = true end
                end
            end
        end
    end

    if state.mode == "shot" and state.shotLimit and not result.loss then
        local remain = state.shotLimit - (state.shotsUsed or 0)
        if remain <= 0 and not self:IsWin(state) then
            state.lost = true
            result.loss = true
        end
    end

    if self:IsWin(state) then
        state.won = true
        result.win = true
        result.loss = false
        state.lost = false
    elseif self:IsLoss(state) then
        state.lost = true
        result.loss = true
    end

    result.combo = result.combo or 1
    shot.active = false
    shot.landed = false
    return result
end

function L:TickTimers(state, dt)
    if not state or state.won or state.lost then return end
    if (state.overchargeLeft or 0) > 0 then
        state.overchargeLeft = state.overchargeLeft - dt
        if state.overchargeLeft < 0 then state.overchargeLeft = 0 end
    end
    if state.mode == "time" then
        state.timeLeft = (state.timeLeft or 0) - dt
        if state.timeLeft <= 0 then
            state.timeLeft = 0
            state.lost = true
        end
    end
end

function L:GridHasBubbles(grid)
    for _, row in pairs(grid or {}) do
        for _, v in pairs(row) do
            if (tonumber(v) or 0) > 0 then return true end
        end
    end
    return false
end

function L:CloneGrid(grid)
    local g = {}
    for r, row in pairs(grid or {}) do
        g[r] = {}
        for c, v in pairs(row) do
            g[r][c] = v
        end
    end
    return g
end

local function Copy(v)
    if type(v)~="table" then return v end
    local out={} for k,x in pairs(v) do out[k]=Copy(x) end return out
end
L.SNAPSHOT_VERSION=4
L.LAYOUT_VERSION=5      -- Raster und Kampagnenlevel; ältere Zwischenstände passen nicht mehr

function L:Serialize(state)
    if not state then return nil end
    return {
        snapshotVersion = self.SNAPSHOT_VERSION,
        layoutVersion = self.LAYOUT_VERSION,
        parity = state.parity,
        runId = state.runId,
        phase = state.shot and state.shot.active and "FLYING" or "AIMING",
        shot = Copy(state.shot),
        aimAngle = state.aimAngle,
        mode           = state.mode,
        difficulty     = state.difficulty,
        levelIndex     = state.levelIndex,
        cols           = state.cols,
        rows           = state.rows,
        colorCount     = state.colorCount,
        shotLimit      = state.shotLimit,
        dangerRow      = state.dangerRow,
        grid           = self:CloneGrid(state.grid),
        queue          = { state.queue[1], state.queue[2] },
        score          = state.score,
        combo          = state.combo,
        energy         = state.energy,
        pendingPower   = state.pendingPower,
        shotsUsed      = state.shotsUsed,
        misses         = state.misses,
        rowsSpawned    = state.rowsSpawned,
        boardSeed      = state.boardSeed,
        rngS           = state.rngS,
        timeLeft       = state.timeLeft,
        successStreak  = state.successStreak,
        overchargeLeft = state.overchargeLeft,
        stats          = {
            maxCombo        = state.stats.maxCombo,
            maxDrop         = state.stats.maxDrop,
            powerUsed       = state.stats.powerUsed,
            overchargeCount = state.stats.overchargeCount,
        },
    }
end

function L:ApplySerialized(state, data)
    if not data or data.snapshotVersion~=self.SNAPSHOT_VERSION or data.layoutVersion~=self.LAYOUT_VERSION then return state end
    state.runId = data.runId
    state.phase = data.phase
    state.shot = Copy(data.shot)
    state.aimAngle = type(data.aimAngle) == "number" and self:ClampAim(data.aimAngle) or nil
    state.parity         = data.parity or 0
    state.grid           = self:CloneGrid(data.grid)
    state.queue          = { data.queue and data.queue[1] or 1, data.queue and data.queue[2] or 1 }
    state.score          = data.score or 0
    state.combo          = data.combo or 1
    state.energy         = data.energy or 0
    state.pendingPower   = data.pendingPower
    state.shotsUsed      = data.shotsUsed or 0
    state.misses         = data.misses or 0
    state.rowsSpawned    = data.rowsSpawned or 0
    state.boardSeed      = data.boardSeed or state.boardSeed
    state.rngS           = data.rngS or state.rngS
    state.timeLeft       = data.timeLeft
    state.successStreak  = data.successStreak or 0
    state.overchargeLeft = data.overchargeLeft or 0
    state.stats          = Copy(data.stats or state.stats)
    return state
end

local function SeedBoard(self, state, fillRows)
    fillRows = fillRows or 5
    for r = 1, fillRows do
        local row = self:GenerateRow(state, 0.82)
        for c = 1, state.cols do
            -- vermeide initiale 3er am Start
            local v = row[c]
            if v > 0 then
                local left1 = c > 1 and row[c - 1] == v
                local left2 = c > 2 and row[c - 2] == v
                if left1 and left2 then
                    v = (v % (state.colorCount or 6)) + 1
                    row[c] = v
                end
            end
            self:SetCell(state, r, c, c <= self:RowCols(state, r) and row[c] or 0)
        end
    end
end

function L:NewState(cfg)
    cfg = cfg or {}
    local cols = cfg.cols or self.COLS
    local rows = cfg.rows or self.ROWS
    local state = {
        mode           = cfg.mode or "endless",
        difficulty     = cfg.difficulty or "easy",
        levelIndex     = cfg.levelIndex or 1,
        cols           = cols,
        rows           = rows,
        parity         = cfg.parity or 0,
        colorCount     = cfg.colors or cfg.colorCount or self.COLOR_COUNT,
        shotLimit      = cfg.shotLimit,
        dangerRow      = cfg.dangerRow or self.DANGER_ROW,
        grid           = self:EmptyGrid(cols, rows),
        queue          = { 0, 0 },
        score          = cfg.mode == "shot" and 0 or (cfg.score or 0),
        combo          = 1,
        energy         = 0,
        pendingPower   = nil,
        shotsUsed      = 0,
        misses         = 0,
        rowsSpawned    = 0,
        timeLeft       = (cfg.mode == "time") and self.TIME_START or nil,
        successStreak  = 0,
        overchargeLeft = 0,
        shot           = nil,
        won            = false,
        lost           = false,
        stats          = {
            maxCombo        = 1,
            maxDrop         = 0,
            powerUsed       = 0,
            overchargeCount = 0,
        },
    }
    local seed = cfg.boardSeed or cfg.seed
    if not seed and cfg.mode == "shot" then
        local def = cfg.levelDef
        if not def then
            local Levels = ArcadiaNexus.BS_Levels
            if Levels and Levels.Get then def = Levels:Get(cfg.levelIndex or 1) end
        end
        seed = (def and def.queueSeed) or self:CampaignQueueSeed(cfg.levelIndex)
    end
    if not seed and time then seed = time() end
    state.boardSeed = seed or 1
    self:SeedRng(state, state.boardSeed)
    if cfg.grid then
        state.grid = self:CloneGrid(cfg.grid)
    elseif cfg.map then
        state.grid = self:ParseMap(cfg.map, cols, rows)
    elseif cfg.mode == "shot" then
        local Levels = ArcadiaNexus.BS_Levels
        local def = cfg.levelDef
        if not def and Levels and Levels.Get then
            def = Levels:Get(state.levelIndex)
        end
        if def then
            state.cols = def.cols or cols
            state.rows = def.rows or rows
            state.colorCount = def.colors or state.colorCount
            state.shotLimit = def.shotLimit or state.shotLimit
            state.grid = self:ParseMap(def.map, state.cols, state.rows)
            if not state.grid[1] then
                state.grid = self:EmptyGrid(state.cols, state.rows)
            end
        end
    else
        SeedBoard(self, state, cfg.fillRows or 5)
    end
    self:FillQueue(state)
    if cfg.midGame and self:GridHasBubbles(cfg.midGame.grid) then
        self:ApplySerialized(state, cfg.midGame)
        self:FillQueue(state)
    end
    return state
end

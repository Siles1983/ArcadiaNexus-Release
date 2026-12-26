local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Goblin Blast
    Games/GoblinBlast/CampaignActors.lua
    Alles, was sich in der Kampagne bewegt (docs/GDD/GoblinBlast/01_GDD.md §5 bis §7): Goblin auf Förderbändern,
    Gegner, Bosse, Loren, rutschende Bomben. Ergänzt GB_Logic, ohne UI.

    Bewegung läuft überall gleich: gx/gy ist die Kachel, von der etwas kommt, moving = { fx, fy, tx, ty, progress }
    der Weg zur nächsten, px/py die Lage dazwischen. Am Ziel springt gx/gy um und moving wird nil.
]]

local L = ArcadiaNexus.GB_Logic

-- invuln: Sekunden nach einem Treffer; summon: Art und Abstand der gerufenen Gegner; act: Abstand der Boss-Handlung
L.ENEMY_KINDS = {
    kobold     = { speed = 1.5, hp = 1, points = 100 },
    rat        = { speed = 2.8, hp = 1, points = 100 },
    ogre       = { speed = 1.2, hp = 2, points = 200, invuln = 1 },
    ghost      = { speed = 1.3, hp = 1, points = 150 },
    bomber     = { speed = 1.8, hp = 1, points = 150 },
    ratking    = { speed = 2.3, hp = 3, points = 1000, boss = true, invuln = 1.5, summon = "rat", summonEvery = 10 },
    powderogre = { speed = 1.5, hp = 4, points = 1000, boss = true, invuln = 1.5, actEvery = 8 },
    cartbaron  = { speed = 2.6, hp = 4, points = 1000, boss = true, invuln = 1.5 },
    overseer   = { speed = 1.6, hp = 5, points = 1000, boss = true, invuln = 1.5, summon = "ghost", summonEvery = 6, actEvery = 5 },
}
L.BELT_SPEED = 1.5
L.CART_SPEED = 2
L.STATION_TIME = 2           -- so lange steht der Lorenbaron an einer Haltestelle und ist verwundbar
local KICK_SPEED     = 6
local MAX_SUMMONED   = 4     -- gerufene Gegner geben keine Punkte, sonst ließe sich endlos sammeln
local MAX_BARRELS    = 6     -- so viele Fässer stehen höchstens, bevor der Pulveroger keine neuen stellt
local BOSS_CHASE     = 0.35  -- so oft läuft ein Boss an einer Kreuzung zum Goblin
local GHOST_SIGHT    = 5
local BOMBER_CHANCE  = 0.35
local OVERSEER_BOMBS = 3
local OVERSEER_RAGE  = 1.35  -- Tempo ab dem zweiten Treffer

local DIRS = { "up", "right", "down", "left" }
local OPPOSITE = { up = "down", down = "up", left = "right", right = "left" }

local function Vec(dir) local v = L.DIR_VECS[dir]; return v[1], v[2] end
local function Key(x, y) return y * 100 + x end

-- ============================================================
-- Gemeinsame Bewegung
-- ============================================================
local function StartMove(a, dir, speed)
    local dx, dy = Vec(dir)
    a.moving = { fx = a.gx, fy = a.gy, tx = a.gx + dx, ty = a.gy + dy, progress = 0, speed = speed }
end

--- Einen Schritt weiter. Rückgabe: true, wenn die Zielkachel erreicht ist, und die übrige Strecke.
local function Advance(a, distance)
    local m = a.moving
    local amount = math.min(distance, 1 - m.progress)
    m.progress = m.progress + amount
    a.px, a.py = m.fx + (m.tx - m.fx) * m.progress, m.fy + (m.ty - m.fy) * m.progress
    if m.progress < 1 - 1e-10 then return false, 0 end
    a.gx, a.gy, a.px, a.py, a.moving = m.tx, m.ty, m.tx, m.ty, nil
    return true, distance - amount
end

--- Tempo auf einem Förderband: mit dem Band schneller, dagegen langsamer, quer unverändert.
local function WithBelt(board, a, dir, speed)
    local belt = board.belts[Key(a.gx, a.gy)]
    if belt == dir then return speed + L.BELT_SPEED end
    if belt and belt == OPPOSITE[dir] then return math.max(0.5, speed - L.BELT_SPEED) end
    return speed
end

local function Distance(board, x, y)
    return math.abs(x - board.player.gx) + math.abs(y - board.player.gy)
end

--- Steht dort ein Gegner oder ist einer dorthin unterwegs?
local function EnemyOn(board, x, y)
    for _, e in ipairs(board.enemies) do
        if e.gx == x and e.gy == y or e.moving and e.moving.tx == x and e.moving.ty == y then return e end
    end
end

local function PlayerOn(board, x, y)
    local p = board.player
    return p.gx == x and p.gy == y or p.moving and p.moving.tx == x and p.moving.ty == y
end

-- ============================================================
-- Goblin
-- ============================================================
--- Läuft er gegen eine liegende Bombe, rutscht sie los.
local function Kick(board, x, y, dir)
    local bomb = board.player.kick and L.BombAt(board, x, y)
    if bomb and not bomb.moving and not bomb.cart and bomb.gx == x and bomb.gy == y then bomb.slide = dir end
end

function L:MoveCampaignPlayer(board, dt, events)
    local p, left = board.player, dt
    local want = board.heldDirs[#board.heldDirs]
    -- Vom Band getragen: Eine Taste übernimmt sofort, die Gegenrichtung dreht auf der Stelle um.
    if p.moving and p.moving.carried and want then
        local m = p.moving
        local dx, dy = Vec(want)
        if dx == m.fx - m.tx and dy == m.fy - m.ty then
            p.gx, p.gy, p.dir = m.tx, m.ty, want
            p.moving = { fx = m.tx, fy = m.ty, tx = m.fx, ty = m.fy, progress = 1 - m.progress,
                speed = math.max(0.5, p.speed - self.BELT_SPEED) }
        else m.carried, m.speed = nil, p.speed end
    end
    for _ = 1, 3 do
        if not p.moving then
            local dir = want
            if dir then
                p.dir = dir
                local dx, dy = Vec(dir)
                if self.IsWalkable(board, p.gx + dx, p.gy + dy, true) then
                    StartMove(p, dir, WithBelt(board, p, dir, p.speed))
                else Kick(board, p.gx + dx, p.gy + dy, dir) end
            end
            local belt = board.belts[Key(p.gx, p.gy)]
            if not p.moving and belt then
                local dx, dy = Vec(belt)
                if self.IsWalkable(board, p.gx + dx, p.gy + dy, true) then
                    StartMove(p, belt, self.BELT_SPEED)
                    p.moving.carried = true
                end
            end
            if not p.moving then break end
        end
        local speed = p.moving.speed
        local arrived, rest = Advance(p, speed * left)
        if not arrived then break end
        left = rest / speed
        self:PlayerArrived(board, events)
        if left <= 1e-10 then break end
    end
end

--- Fernzünder: die älteste eigene Bombe geht im nächsten Schritt hoch.
function L:Detonate(board)
    if board.state ~= "RUNNING" or not board.player.remote then return false end
    for _, bomb in ipairs(board.bombs) do
        if bomb.owner == "player" and bomb.t > 0 then bomb.t = 0; return true end
    end
    return false
end

-- ============================================================
-- Gegner
-- ============================================================
function L:AddEnemy(board, x, y, kind, summoned)
    local def = self.ENEMY_KINDS[kind]
    local e = {
        id = board.nextEnemyId, kind = kind, gx = x, gy = y, px = x, py = y,
        dir = DIRS[math.random(#DIRS)], animT = 0, bombActive = false,
        speed = def.speed, hp = def.hp, points = summoned and 0 or def.points, invuln = 0,
        summoned = summoned or nil, summonT = def.summonEvery, actT = def.actEvery,
    }
    if kind == "cartbaron" then e.waitT, e.armored = 0, true end
    board.enemies[#board.enemies + 1] = e
    board.nextEnemyId = board.nextEnemyId + 1
    return e
end

function L:GetBoss(board)
    for _, e in ipairs(board.enemies) do if self.ENEMY_KINDS[e.kind].boss then return e end end
end

local function Free(board, x, y)
    return L.IsWalkable(board, x, y, false) and not L.ExplosionAt(board, x, y)
end

--- Darf dieser Gegner dorthin? Geister gehen durch alles außer Mauern und Sprengzielen.
local function MayEnter(board, e, x, y)
    if e.kind ~= "ghost" then return Free(board, x, y) end
    local cell = board.grid[y] and board.grid[y][x]
    return cell ~= nil and cell ~= L.SOLID and cell ~= L.TARGET and not L.ExplosionAt(board, x, y)
end

--- Kacheln, die eine Bombe treffen würde.
local function BlastCells(board, x, y, radius, cells)
    cells = cells or {}
    cells[Key(x, y)] = true
    for _, dir in ipairs(DIRS) do
        local dx, dy = Vec(dir)
        for i = 1, radius do
            local cx, cy = x + dx * i, y + dy * i
            if board.grid[cy][cx] ~= L.FLOOR then break end
            cells[Key(cx, cy)] = true
        end
    end
    return cells
end

--- Weg aus der eigenen Bombe: erste Richtung des kürzesten Wegs auf eine sichere Kachel, sonst nil.
local function EscapeOwnBombs(board, e)
    local danger
    for _, bomb in ipairs(board.bombs) do
        if bomb.ownerId == e.id then danger = BlastCells(board, bomb.gx, bomb.gy, bomb.radius, danger) end
    end
    if not danger then return nil, nil end
    if not danger[Key(e.gx, e.gy)] then return nil, danger end
    local list, seen, i = { { e.gx, e.gy } }, { [Key(e.gx, e.gy)] = true }, 1
    while list[i] do
        local at = list[i]
        if not danger[Key(at[1], at[2])] then return at[3], danger end
        for _, dir in ipairs(DIRS) do
            local dx, dy = Vec(dir)
            local x, y = at[1] + dx, at[2] + dy
            if not seen[Key(x, y)] and Free(board, x, y) then
                seen[Key(x, y)] = true
                list[#list + 1] = { x, y, at[3] or dir }
            end
        end
        i = i + 1
    end
    return nil, danger
end

--- Richtung an einer Feldmitte: Kobold ziellos, Ratte stur geradeaus, Oger wartet vor Bomben, Geist zieht heran,
--- Bombengoblin und Oberaufseher gehen eigenen Bomben aus dem Weg, Bosse jagen oder fliehen.
function L:PickCampaignDir(board, e)
    local kind = self.ENEMY_KINDS[e.kind]
    if e.kind == "ogre" then
        local dx, dy = Vec(e.dir)
        if self.BombAt(board, e.gx + dx, e.gy + dy) then return nil end
    end
    local danger
    if e.kind == "bomber" or e.kind == "overseer" then
        local out
        out, danger = EscapeOwnBombs(board, e)
        if out then return out end
    end
    local open, sides, ahead = {}, {}, false
    for _, dir in ipairs(DIRS) do
        local dx, dy = Vec(dir)
        local x, y = e.gx + dx, e.gy + dy
        if MayEnter(board, e, x, y) and not (danger and danger[Key(x, y)]) then
            open[#open + 1] = dir
            if dir == e.dir then ahead = true end
            if dir ~= OPPOSITE[e.dir] then sides[#sides + 1] = dir end
        end
    end
    if #open == 0 then return nil end
    local flee = e.kind == "ratking" and e.invuln > 0
    local chase = kind.boss and math.random() < BOSS_CHASE
        or e.kind == "ghost" and Distance(board, e.gx, e.gy) < GHOST_SIGHT and math.random() < 0.75
    if flee or chase then
        local best, bestDist
        for _, dir in ipairs(open) do
            local dx, dy = Vec(dir)
            local dist = Distance(board, e.gx + dx, e.gy + dy)
            if flee then dist = -dist end
            if not best or dist < bestDist then best, bestDist = dir, dist end
        end
        return best
    end
    local steady = e.kind == "rat" or kind.boss
    if ahead and (steady or math.random() < 0.6) then return e.dir end
    if kind.boss and #sides > 0 then return sides[math.random(#sides)] end
    return open[math.random(#open)]
end

-- ── Schienen ──────────────────────────────────────────────────
--- Nächste Richtung auf der Schiene: geradeaus, sonst um die Kurve, am Ende zurück.
local function RailDir(board, a)
    local function Rail(dir) local dx, dy = Vec(dir); return board.rails[Key(a.gx + dx, a.gy + dy)] end
    if Rail(a.dir) then return a.dir end
    for _, dir in ipairs(DIRS) do if dir ~= OPPOSITE[a.dir] and Rail(dir) then return dir end end
    return Rail(OPPOSITE[a.dir]) and OPPOSITE[a.dir] or nil
end

--- Lore oder Lorenbaron weiterfahren. onArrive darf mit true anhalten.
local function RideRail(board, a, distance, onArrive)
    for _ = 1, 3 do
        if not a.moving then
            local dir = RailDir(board, a)
            if not dir then return end
            a.dir = dir
            StartMove(a, dir)
        end
        local arrived, rest = Advance(a, distance)
        if not arrived or onArrive and onArrive() then return end
        distance = rest
    end
end

local function UpdateBaron(board, e, dt)
    if e.waitT > 0 then
        e.waitT = math.max(0, e.waitT - dt)
        e.armored = e.waitT <= 0
        return
    end
    e.armored = true
    RideRail(board, e, e.speed * board.diff.speedMul * dt, function()
        if not board.stations[Key(e.gx, e.gy)] then return false end
        e.waitT, e.armored = L.STATION_TIME, false
        return true
    end)
end

local function Speed(board, e)
    local rage = e.kind == "overseer" and e.hp <= L.ENEMY_KINDS.overseer.hp - 2 and OVERSEER_RAGE or 1
    return e.speed * rage * board.diff.speedMul
end

function L:UpdateCampaignEnemy(board, e, dt)
    e.animT = e.animT + dt
    e.invuln = math.max(0, e.invuln - dt)
    if e.summonT then e.summonT = e.summonT - dt end
    if e.actT then e.actT = e.actT - dt end
    if e.kind == "cartbaron" then return UpdateBaron(board, e, dt) end
    local left = dt
    for _ = 1, 3 do
        if not e.moving then
            local dir = self:PickCampaignDir(board, e)
            local belt = board.belts[Key(e.gx, e.gy)]
            if dir and e.speed > 0 then
                e.dir = dir
                StartMove(e, dir, e.kind == "ghost" and Speed(board, e) or WithBelt(board, e, dir, Speed(board, e)))
            elseif belt and e.kind ~= "ghost" then
                local dx, dy = Vec(belt)
                if not Free(board, e.gx + dx, e.gy + dy) then return end
                StartMove(e, belt, self.BELT_SPEED)
            else return end
        end
        local speed = e.moving.speed
        local arrived, rest = Advance(e, speed * left)
        if not arrived then return end
        left = rest / speed
        if e.kind == "bomber" then self.EnemyTryPlaceBomb(board, e, BOMBER_CHANCE) end
        if left <= 1e-10 then return end
    end
end

function L:HurtEnemy(e, events)
    local kind = self.ENEMY_KINDS[e.kind]
    e.hp = e.hp - 1
    e.invuln = kind.invuln or 1
    events[#events + 1] = { type = kind.boss and "boss_hit" or "enemy_hit" }
end

-- ── Handlungen der Bosse ──────────────────────────────────────
--- Fällige Rufe: Rattenkönig ab Beginn, Oberaufseher erst nach zwei Treffern.
local function Summon(board, boss, events)
    local kind = L.ENEMY_KINDS[boss.kind]
    if not boss.summonT or boss.summonT > 0 then return end
    if boss.kind == "overseer" and boss.hp > kind.hp - 2 then boss.summonT = 0; return end
    boss.summonT = kind.summonEvery
    local living, added, wanted = 0, 0, boss.kind == "ratking" and 2 or 1
    for _, e in ipairs(board.enemies) do if e.summoned then living = living + 1 end end
    for _, dir in ipairs(DIRS) do
        local dx, dy = Vec(dir)
        local x, y = boss.gx + dx, boss.gy + dy
        if added < wanted and living + added < MAX_SUMMONED and #board.enemies < ArcadiaNexus.GB_LevelFormat.MAX_ENEMIES
            and Free(board, x, y) and Distance(board, x, y) >= 2 then
            L:AddEnemy(board, x, y, kind.summon, true).dir = dir
            added = added + 1
        end
    end
    if added > 0 then events[#events + 1] = { type = "summon" } end
end

--- Pulveroger: ein Fass auf ein freies Feld neben sich, nie direkt neben den Goblin oder an dessen Start.
local function PlaceBarrel(board, boss, events)
    local count = 0
    for y = 0, L.GRID_H - 1 do for x = 0, L.GRID_W - 1 do if board.grid[y][x] == L.BARREL then count = count + 1 end end end
    if count >= MAX_BARRELS then return end
    local first = math.random(#DIRS)
    for i = 0, 3 do
        local dx, dy = Vec(DIRS[(first + i - 1) % 4 + 1])
        local x, y = boss.gx + dx, boss.gy + dy
        if Free(board, x, y) and not EnemyOn(board, x, y) and not PlayerOn(board, x, y) and Distance(board, x, y) >= 2
            and math.abs(x - board.spawn.x) + math.abs(y - board.spawn.y) >= 2 and not board.powerups[Key(x, y)] then
            board.grid[y][x] = L.BARREL
            events[#events + 1] = { type = "wall" }
            return
        end
    end
end

--- Oberaufseher: drei Bomben in einer Reihe vor sich, dann dreht er um. Vor Mauern wird die Reihe kürzer.
local function LayBombRow(board, boss)
    local dx, dy = Vec(boss.dir)
    local placed = 0
    for i = 1, OVERSEER_BOMBS do
        local x, y = boss.gx + dx * i, boss.gy + dy * i
        if not L.IsWalkable(board, x, y, false) or PlayerOn(board, x, y) then break end
        board.bombs[#board.bombs + 1] = { id = board.nextBombId, gx = x, gy = y, t = L.BOMB_FUSE, radius = 2,
            passable = false, owner = "enemy", ownerId = boss.id }
        board.nextBombId = board.nextBombId + 1
        placed = placed + 1
    end
    if placed > 0 then boss.dir = OPPOSITE[boss.dir] end
    return placed > 0
end

local function BossActs(board, events)
    local boss = L:GetBoss(board)
    if not boss then return end
    Summon(board, boss, events)
    if not boss.actT or boss.actT > 0 or boss.moving then return end
    if boss.kind == "powderogre" then PlaceBarrel(board, boss, events)
    elseif not LayBombRow(board, boss) then boss.actT = 0.5; return end   -- Wand voraus: gleich noch einmal
    boss.actT = L.ENEMY_KINDS[boss.kind].actEvery
end

-- ============================================================
-- Loren und Bomben
-- ============================================================
local function UpdateCarts(board, dt)
    local riders = {}
    for _, cart in ipairs(board.carts) do
        RideRail(board, cart, L.CART_SPEED * dt)
        riders[#riders + 1] = cart
    end
    local boss = L:GetBoss(board)
    if boss and boss.kind == "cartbaron" then riders[#riders + 1] = boss end
    for _, cart in ipairs(riders) do
        local load
        for _, bomb in ipairs(board.bombs) do if bomb.cart == cart.id then load = bomb end end
        for _, bomb in ipairs(board.bombs) do
            if not load and not bomb.cart and math.abs((bomb.px or bomb.gx) - cart.px) + math.abs((bomb.py or bomb.gy) - cart.py) < 0.5 then
                bomb.cart, bomb.moving, bomb.slide, bomb.passable, load = cart.id, nil, nil, false, bomb
            end
        end
        if load then
            load.px, load.py = cart.px, cart.py
            load.gx, load.gy = math.floor(cart.px + 0.5), math.floor(cart.py + 0.5)
        end
    end
end

--- Getretene Bomben rutschen bis zum Hindernis, liegende fahren auf dem Band mit.
local function UpdateBombs(board, dt)
    for _, bomb in ipairs(board.bombs) do
        local left = dt
        for _ = 1, 3 do
            if bomb.cart then break end
            if not bomb.moving then
                local dir = bomb.slide or board.belts[Key(bomb.gx, bomb.gy)]
                if not dir then break end
                local dx, dy = Vec(dir)
                local x, y = bomb.gx + dx, bomb.gy + dy
                if not L.IsWalkable(board, x, y, false) or EnemyOn(board, x, y) or bomb.slide and PlayerOn(board, x, y) then
                    bomb.slide = nil
                    break
                end
                StartMove(bomb, dir, bomb.slide and KICK_SPEED or L.BELT_SPEED)
            end
            local speed = bomb.moving.speed
            local arrived, rest = Advance(bomb, speed * left)
            if not arrived then break end
            left = rest / speed
            local p = board.player
            if bomb.gx ~= p.gx or bomb.gy ~= p.gy then bomb.passable = false end
        end
    end
end

--- Eine Bombe explodiert auf der Kachel, auf der sie überwiegend liegt.
function L:SettleBomb(bomb)
    local m = bomb.moving
    if m and m.progress >= 0.5 then bomb.gx, bomb.gy = m.tx, m.ty end
    bomb.moving, bomb.slide, bomb.px, bomb.py, bomb.cart = nil, nil, nil, nil, nil
end

--- Alles, was sich nach Goblin und Gegnern bewegt, dazu die Zündschnur.
function L:StepField(board, dt, events)
    BossActs(board, events)
    UpdateCarts(board, dt)
    UpdateBombs(board, dt)
    local p = board.player
    for _, cart in ipairs(board.carts) do
        local dx, dy = cart.px - p.px, cart.py - p.py
        if dx * dx + dy * dy < 0.36 then self.HitPlayer(board, events) end
    end
    if board.state == "RUNNING" and board.goal == "escape" and board.levelTime >= board.fuse
        and not self:CampaignGoalReached(board) then
        board.state, board.burned = "LOST", true
        events[#events + 1] = { type = "lost" }
    end
end

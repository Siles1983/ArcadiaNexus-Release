local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Goblin Blast
    Games/GoblinBlast/CampaignLogic.lua
    Regeln der Kampagne (docs/GDD/GoblinBlast/01_GDD.md §3 bis §8): Feld aus einem Textlevel, Blöcke, Ziel,
    Sterne und der Stand eines laufenden Levels. Ergänzt GB_Logic, ohne UI. Bewegung und Gegner: CampaignActors.lua.

    Das Board entspricht dem des Endlos-Modus. Zusätzlich:
      mode = "campaign", def (Level), goal, spawn {x,y}, exit {x,y} oder nil, items [CellKey] = Art,
      hits (Treffer am Goblin), player.speed/kick/remote/shield,
      belts [CellKey] = Richtung, rails [CellKey] = true, stations [CellKey] = true, carts { id, gx, gy, dir … },
      targets [CellKey] = { x, y, kind, hp }, targetCount, fuse (Sekunden, nur Flucht)
]]

local L = ArcadiaNexus.GB_Logic

-- Zelltypen der Kampagne; alles über BRICK behandelt BlastBlock.
L.IRON, L.IRON_CRACKED, L.BARREL, L.TARGET = 3, 4, 5, 6
L.TARGET_HP = { safe = 3, kettle = 2 }
local SCORE_IRON, BARREL_RADIUS = 20, 2

--- cfg = { def, level, difficulty, runId }
function L:NewCampaignBoard(cfg)
    local def, diff = cfg.def, self.DIFFS[cfg.difficulty]
    if type(def) ~= "table" or not diff then return nil end
    local parts = ArcadiaNexus.GB_LevelFormat.Parse(def, cfg.difficulty)
    local gear = def.start or {}
    local board = {
        mode = "campaign", def = def, level = cfg.level or 1, goal = def.goal, runId = cfg.runId,
        difficulty = cfg.difficulty, diff = diff, lvl = { parTime = def.par },
        state = "RUNNING", score = 0, lives = diff.lives, hits = 0, time = 0, levelTime = 0, lastTimeBonus = 0,
        simRemainder = 0, nextEnemyId = 1, nextBombId = 1,
        grid = parts.grid, spawn = parts.start, exit = parts.exit, items = parts.items,
        belts = parts.belts, rails = parts.rails, stations = parts.stations, carts = {},
        targets = {}, targetCount = #parts.targets, fuse = def.fuse,
        bombs = {}, explosions = {}, enemies = {}, powerups = {}, heldDirs = {},
        stats = { walls = 0, enemies = 0, powerups = 0, maxChain = 0, levelReached = cfg.level or 1 },
        player = {
            gx = parts.start.x, gy = parts.start.y, px = parts.start.x, py = parts.start.y,
            dir = "down", animT = 0, invuln = 0, bombsActive = 0,
            radius = gear.radius or 2, bombsMax = gear.bombs or 1, speed = gear.speed or 4.5,
            kick = gear.kick or nil, remote = gear.remote or nil, shield = gear.shield or nil,
        },
    }
    for _, t in ipairs(parts.targets) do
        board.targets[self.CellKey(t.x, t.y)] = { x = t.x, y = t.y, kind = t.kind, hp = self.TARGET_HP[t.kind] }
    end
    -- Loren zählen negativ, damit ihre Kennung nie die eines Gegners ist (bomb.cart).
    for i, c in ipairs(parts.carts) do
        board.carts[i] = { id = -i, gx = c.x, gy = c.y, px = c.x, py = c.y, dir = "right" }
    end
    for _, e in ipairs(parts.enemies) do self:AddEnemy(board, e.x, e.y, e.kind) end
    return board
end

-- ============================================================
-- Blöcke
-- ============================================================
--- Ein Strahl trifft Eisenkiste, Pulverfass oder Sprengziel. cells: Kacheln der laufenden Explosion.
--- Rückgabe: Länge der Kette, die ein Pulverfass auslöst, sonst 0.
function L:BlastBlock(board, x, y, cells, events)
    local cell, key = board.grid[y][x], self.CellKey(x, y)
    if cell == self.IRON then
        board.grid[y][x] = self.IRON_CRACKED
        return 0
    elseif cell == self.TARGET then
        local target = board.targets[key]
        target.hp = target.hp - 1
        events[#events + 1] = { type = "target_hit" }
        if target.hp > 0 then return 0 end
        board.targets[key] = nil
    elseif cell == self.IRON_CRACKED then
        board.score = board.score + SCORE_IRON * board.diff.multi
        board.stats.walls = board.stats.walls + 1
        if board.items[key] then
            board.powerups[key] = { x = x, y = y, kind = board.items[key] }
            board.items[key] = nil
        end
    end
    board.grid[y][x] = self.FLOOR
    if cell == self.BARREL then
        return self.ExplodeBomb(board, { gx = x, gy = y, radius = BARREL_RADIUS }, events)
    end
    cells[#cells + 1] = { x = x, y = y, tex = "explosion" }
    return 0
end

-- ============================================================
-- Ziel und Sterne
-- ============================================================
function L:ExitOpen(board)
    local exit = board.exit
    return exit ~= nil and board.grid[exit.y][exit.x] == self.FLOOR
end

function L:CampaignGoalReached(board)
    if board.goal == "exit" or board.goal == "escape" then
        local p, exit = board.player, board.exit
        return self:ExitOpen(board) and p.gx == exit.x and p.gy == exit.y
            and math.abs(p.px - exit.x) + math.abs(p.py - exit.y) < 0.5
    elseif board.goal == "target" then return next(board.targets) == nil
    elseif board.goal == "boss" then return self:GetBoss(board) == nil end
    return #board.enemies == 0
end

--- Sterne eines geschafften Levels: geschafft, unter Zielzeit, ohne Treffer.
function L:CampaignStars(board)
    if board.state ~= "LEVEL_WON" then return 0, false, false end
    local fast, clean = board.levelTime <= board.lvl.parTime, board.hits == 0
    return 1 + (fast and 1 or 0) + (clean and 1 or 0), fast, clean
end

-- ============================================================
-- Stand eines laufenden Levels
-- ============================================================
L.CAMPAIGN_SAVE_VERSION = 2
local SKIP = { def = true, diff = true, lvl = true, resultData = true, spawn = true, exit = true, goal = true,
    belts = true, rails = true, stations = true, targetCount = true, fuse = true }

function L:SnapshotCampaign(board)
    if not board or board.state ~= "RUNNING" then return nil end
    local out = {}
    for k, v in pairs(board) do if not SKIP[k] then out[k] = self:Copy(v) end end
    out.heldDirs = {}
    out.version = self.CAMPAIGN_SAVE_VERSION
    out.signature = ArcadiaNexus.GB_LevelFormat.Signature(board.def)
    return out
end

local function Num(n, lo, hi) return type(n) == "number" and n == n and n >= lo and n <= hi end
local function Int(n, lo, hi) return Num(n, lo, hi) and n % 1 == 0 end

--- Baut das Level neu auf und übernimmt den Stand. nil, wenn er beschädigt ist oder das Level sich geändert hat.
function L:RestoreCampaign(data, def)
    if type(data) ~= "table" or type(def) ~= "table" or data.version ~= self.CAMPAIGN_SAVE_VERSION
        or data.mode ~= "campaign" or data.state ~= "RUNNING" or not self.DIFFS[data.difficulty]
        or type(data.runId) ~= "string" or not Int(data.level, 1, 1000)
        or data.signature ~= ArcadiaNexus.GB_LevelFormat.Signature(def) then return nil end
    local b = self:NewCampaignBoard({ def = def, level = data.level, difficulty = data.difficulty, runId = data.runId })
    local big = 1e9
    if not Int(data.lives, 1, b.diff.lives) or data.hits ~= b.diff.lives - data.lives or not Int(data.score, 0, big)
        or not Num(data.time, 0, big) or not Num(data.levelTime, 0, big) or not Num(data.simRemainder, 0, self.FIXED_STEP + 1e-8)
        or not Int(data.nextEnemyId, 1, big) or not Int(data.nextBombId, 1, big) then return nil end
    for _, key in ipairs({ "grid", "items", "bombs", "explosions", "enemies", "powerups", "stats", "player", "targets", "carts" }) do
        if type(data[key]) ~= "table" then return nil end
    end
    for _, key in ipairs({ "walls", "enemies", "powerups", "maxChain" }) do
        if not Int(data.stats[key], 0, big) then return nil end
    end
    -- Das Feld ändert sich nur, indem Blöcke verschwinden oder Eisenkisten anknacksen; der Pulveroger stellt Fässer dazu.
    local ogre = def.goal == "boss" and ArcadiaNexus.GB_LevelFormat.BOSS[def.hall] == "powderogre"
    for y = 0, self.GRID_H - 1 do
        for x = 0, self.GRID_W - 1 do
            local now, was = type(data.grid[y]) == "table" and data.grid[y][x], b.grid[y][x]
            local fits = now == was or was > self.SOLID and now == self.FLOOR or was == self.IRON and now == self.IRON_CRACKED
                or ogre and was ~= self.SOLID and now == self.BARREL
            if not fits then return nil end
            b.grid[y][x] = now
            local key, target = self.CellKey(x, y), nil
            if was == self.TARGET then
                target = data.targets[key]
                if (now == self.TARGET) ~= (type(target) == "table") or target and not Int(target.hp, 1, b.targets[key].hp) then return nil end
                b.targets[key] = target and { x = x, y = y, kind = b.targets[key].kind, hp = target.hp } or nil
            elseif data.targets[key] ~= nil then return nil end
        end
    end
    local function Cell(x, y) return Int(x, 0, self.GRID_W - 1) and Int(y, 0, self.GRID_H - 1) and b.grid[y][x] == self.FLOOR end
    local function Open(x, y)   -- für Geister: alles außer Mauer und Sprengziel
        return Int(x, 0, self.GRID_W - 1) and Int(y, 0, self.GRID_H - 1) and b.grid[y][x] ~= self.SOLID and b.grid[y][x] ~= self.TARGET
    end
    local function Moving(a, allowed)
        local m = a.moving
        if m == nil then return a.px == a.gx and a.py == a.gy end
        return type(m) == "table" and m.fx == a.gx and m.fy == a.gy and allowed(m.tx, m.ty)
            and math.abs(m.tx - m.fx) + math.abs(m.ty - m.fy) == 1 and Num(m.progress, 0, 1)
            and (m.speed == nil or Num(m.speed, 0.1, 12))
            and math.abs(a.px - (m.fx + (m.tx - m.fx) * m.progress)) < 1e-6
            and math.abs(a.py - (m.fy + (m.ty - m.fy) * m.progress)) < 1e-6
    end
    local function Actor(a, allowed)
        allowed = allowed or Cell
        if type(a) ~= "table" or not allowed(a.gx, a.gy) or not self.DIR_VECS[a.dir] or not Num(a.px, 0, self.GRID_W)
            or not Num(a.py, 0, self.GRID_H) or not Num(a.animT, 0, big) or not Num(a.invuln, 0, 2) then return false end
        return Moving(a, allowed)
    end
    local p = data.player
    if not Actor(p) or not Int(p.radius, 1, 6) or not Int(p.bombsMax, 1, 5) or not Num(p.speed, 4.5, 6)
        or not Int(p.bombsActive, 0, p.bombsMax) or p.moving and p.moving.speed == nil then return nil end
    for _, key in ipairs({ "kick", "remote", "shield" }) do if p[key] ~= nil and p[key] ~= true then return nil end end
    if #data.enemies > ArcadiaNexus.GB_LevelFormat.MAX_ENEMIES then return nil end
    for _, e in ipairs(data.enemies) do
        local kind = type(e) == "table" and Actor(e, e.kind == "ghost" and Open or Cell) and self.ENEMY_KINDS[e.kind]
        if not kind or not Int(e.hp, 1, kind.hp) or not Int(e.id, 1, data.nextEnemyId - 1) or e.speed ~= kind.speed
            or e.points ~= (e.summoned and 0 or kind.points) or kind.summonEvery and not Num(e.summonT, -1, kind.summonEvery)
            or kind.actEvery and not Num(e.actT, -big, kind.actEvery)
            or e.kind ~= "cartbaron" and e.moving and e.moving.speed == nil
            or e.kind == "cartbaron" and (not Num(e.waitT, 0, self.STATION_TIME) or not b.rails[self.CellKey(e.gx, e.gy)]) then return nil end
    end
    if #data.carts ~= #b.carts then return nil end
    local riders = {}
    for i, cart in ipairs(data.carts) do
        if type(cart) ~= "table" or cart.id ~= b.carts[i].id or not self.DIR_VECS[cart.dir] or not Cell(cart.gx, cart.gy)
            or not b.rails[self.CellKey(cart.gx, cart.gy)] or not Num(cart.px, 0, self.GRID_W) or not Num(cart.py, 0, self.GRID_H)
            or not Moving(cart, Cell) then return nil end
        riders[cart.id] = true
    end
    for _, e in ipairs(data.enemies) do if e.kind == "cartbaron" then riders[e.id] = true end end
    local own = 0
    for _, bomb in ipairs(data.bombs) do
        if type(bomb) ~= "table" or not Cell(bomb.gx, bomb.gy) or not Num(bomb.t, 0, self.BOMB_FUSE) or not Int(bomb.radius, 1, 6)
            or bomb.exploded or type(bomb.passable) ~= "boolean" or bomb.slide ~= nil and not self.DIR_VECS[bomb.slide]
            or bomb.owner ~= "player" and (bomb.owner ~= "enemy" or not Int(bomb.ownerId, 1, data.nextEnemyId - 1)) then return nil end
        if bomb.cart ~= nil then
            if not riders[bomb.cart] or bomb.moving or not Num(bomb.px, 0, self.GRID_W) or not Num(bomb.py, 0, self.GRID_H) then return nil end
        elseif bomb.moving then
            if type(bomb.moving) ~= "table" or bomb.moving.speed == nil or not Num(bomb.px, 0, self.GRID_W)
                or not Num(bomb.py, 0, self.GRID_H) or not Moving(bomb, Cell) then return nil end
        end
        if bomb.owner == "player" then own = own + 1 end
    end
    if own ~= p.bombsActive then return nil end
    for _, blast in ipairs(data.explosions) do
        if type(blast) ~= "table" or not Num(blast.t, 0, 0.45) or type(blast.cells) ~= "table" then return nil end
        for _, c in ipairs(blast.cells) do
            if type(c) ~= "table" or not Cell(c.x, c.y)
                or c.tex ~= "explosion" and c.tex ~= "explosion_h" and c.tex ~= "explosion_v" then return nil end
        end
    end
    local kinds = ArcadiaNexus.GB_LevelFormat.ITEMS
    for key, pu in pairs(data.powerups) do
        if type(pu) ~= "table" or not Cell(pu.x, pu.y) or key ~= self.CellKey(pu.x, pu.y) or not kinds[pu.kind] then return nil end
    end
    for key, kind in pairs(data.items) do if b.items[key] ~= kind then return nil end end
    for _, key in ipairs({ "lives", "hits", "score", "time", "levelTime", "simRemainder", "nextEnemyId", "nextBombId",
        "items", "bombs", "explosions", "enemies", "powerups", "stats", "player", "carts" }) do
        b[key] = self:Copy(data[key])
    end
    if self:CampaignGoalReached(b) or b.fuse and b.levelTime >= b.fuse then return nil end
    return b
end

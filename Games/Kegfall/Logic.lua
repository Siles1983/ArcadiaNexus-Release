local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Kegfall
    Games/Kegfall/Logic.lua
    Reine Spielregeln (docs/GDD/Kegfall/01_GDD.md §2 bis §9): kein UI, keine Timer, kein Zufall. Gleiche Eingabe ergibt gleichen Lauf.

    Pixel ab links oben, y nach unten. Figur: y = Fußpunkt; Fass: y = Mittelpunkt. row = Etage, auf der etwas steht oder rollt.
    Lauf- und Sprungwerte stammen aus Barrel Brawl (gemessen, Entwurf §2).
]]

ArcadiaNexus.KF_Logic = {}
local L = ArcadiaNexus.KF_Logic
local F = ArcadiaNexus.KF_LevelFormat

L.STEP = 1 / 120
L.SAVE_VERSION = 3
L.DIFFS = {   -- keg = Tempo der Fässer in px/s, beat = Faktor auf den Takt der Rohre
    easy   = { lives = 3, keg = 80,  beat = 1.25 },
    normal = { lives = 3, keg = 90,  beat = 1.0 },
    hard   = { lives = 2, keg = 105, beat = 0.85 },
}
L.MAX_KEGS = 14
L.WARN = 0.6              -- so lange rüttelt ein Rohr vor dem Fass
L.HOLD = 0.6              -- Ventil halten
L.POINTS = { level = 500, valve = 200, hops = 50, load = 100, keg = 100, smash = 50, second = 10, clean = 300 }
L.KEG_CAP = 10            -- übersprungene und zerschlagene Fässer mit Punkten je Level

local T, FIELD_W, FIELD_H = F.TILE, F.W * F.TILE, F.H * F.TILE
local GRAVITY, RUN, CLIMB, JUMP = 640, 95, 65, 250
local MAX_FALL = 90       -- tiefer kostet ein Leben (drei Reihen)
local SNAP = 10           -- Einrasten an der Leiter
local STEP_OFF = 12       -- so nah an einer Etage kommt man seitlich von der Leiter
local REST = 6            -- so nah stellt man sich beim Loslassen auf die Etage
local BUFFER, COYOTE = 0.12, 0.08
local INVULN = 2.5
local FOAM_ACCEL = 240    -- auf Schaum wird man nur so schnell schneller und langsamer (px/s²)
local BELT = 40           -- so schnell schiebt ein Förderband den Gnom
local LIFT_SPEED, LIFT_REST, LIFT_HALF, LIFT_EXIT = 40, 1.2, 14, 6      -- halbe Breite; so nah an einer Etage kommt man herunter
local STEAM_CYCLE, STEAM_ON, STEAM_HISS, STEAM_SHIFT, STEAM_H = 3, 2, 1.4, 0.9, 46
local RELIEF = 0.34       -- so viel Druck nimmt ein geschlossenes Ventil
local KEG_R, KEG_GAP, KEG_DRIFT = 12, 64, 0.35
local TOUCH_X, TOUCH_Y = 7 + 9, 12 + 9     -- halbe Trefferflächen von Figur und Fass
local GEARED = { left = -1, right = 1 }

L.INVULN = INVULN

function L:Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = self:Copy(x) end
    return out
end

local function Key(x, y) return y * 100 + x end
local function Col(x) return math.floor(x / T) end

-- ============================================================
-- Aufbau
-- ============================================================
--- opts = { def, level, difficulty, runId }; im Endlos-Modus dazu run (siehe NewRun) und lives.
function L:NewBoard(opts)
    local def, diff = opts.def, self.DIFFS[opts.difficulty] and opts.difficulty or "normal"
    local map, d = F.Parse(def), self.DIFFS[diff]
    local b = {
        mode = opts.run and "endless" or "campaign", run = opts.run, def = def, map = map, level = opts.level, difficulty = diff, runId = opts.runId, state = "RUNNING",
        levelTime = 0, simRemainder = 0, lives = opts.lives or d.lives, hits = 0, score = 0, kegScored = 0,
        input = {}, jumpT = 0, useSpent = true, hold = 0,
        player = { dir = 1, animT = 0, invuln = 0 }, kegs = {}, timers = {}, gear = self:Copy(def.gear or {}), touched = {},
        walls = self:Copy(map.planks), closed = {}, hops = {}, pressure = 0,
        stats = { valves = 0, hops = 0, loaded = 0, jumped = 0, smashed = 0 },
    }
    b.keg = self:KegSpeed(b)
    for i, p in ipairs(map.pipes) do b.timers[i] = p.first end
    self:_Place(b)
    return b
end

function L:_Place(b)
    local p, start = b.player, b.map.start
    p.x, p.y, p.row = start.x * T + T / 2, (start.y + 1) * T, start.y + 1
    p.state, p.vx, p.vy, p.coyote, p.jumpY, p.jumpRow, p.moving = "GROUND", 0, 0, 0, 0, nil, false
    p.leave, p.skip, p.lift, p.slide = nil, nil, nil, 0
end

-- ============================================================
-- Tempo (im Endlos-Modus steigt es mit jedem geschafften Level)
-- ============================================================
function L:KegSpeed(b)
    local keg = self.DIFFS[b.difficulty].keg
    return b.run and math.min(self.ENDLESS.maxKeg, keg * self.ENDLESS.keg ^ b.run.cleared) or keg
end

--- Sekunden zwischen zwei Fässern eines Rohrs.
function L:Interval(b, pipe)
    local every = pipe.every * self.DIFFS[b.difficulty].beat
    return b.run and math.min(every, math.max(self.ENDLESS.minEvery, every * self.ENDLESS.beat ^ b.run.cleared)) or every
end

-- ============================================================
-- Aufzug und Dampf: allein aus der Levelzeit, im Spielstand steht darum nichts davon
-- ============================================================
function L:LiftY(b, index)
    local lift = b.map.lifts[index]
    local way = (lift.bottom - lift.top) * T
    local travel = way / LIFT_SPEED
    local t = b.levelTime % (2 * (travel + LIFT_REST))
    local up      -- 0 unten, 1 oben
    if t < LIFT_REST then up = 0
    elseif t < LIFT_REST + travel then up = (t - LIFT_REST) / travel
    elseif t < 2 * LIFT_REST + travel then up = 1
    else up = 1 - (t - 2 * LIFT_REST - travel) / travel end
    return lift.bottom * T - up * way
end

--- Düse in Spalte x: "on" (Dampf), "hiss" (gleich) oder nil. Nachbarn laufen versetzt.
function L:Steam(b, x)
    local t = (b.levelTime + STEAM_SHIFT * (x % 3)) % STEAM_CYCLE
    return t >= STEAM_ON and "on" or t >= STEAM_HISS and "hiss" or nil
end

function L:Neutralize(b)
    b.input, b.jumpT, b.useSpent, b.hold = {}, 0, true, 0
    b.player.moving = false
end

--- Fortschritt des Ziels: erledigt, verlangt
function L:Goal(b)
    local goal, st = b.def.goal, b.stats
    if goal == "hops" then return st.hops, b.map.hopCount end
    if goal == "load" then return st.loaded, b.def.need end
    return st.valves, b.map.valveCount
end
function L:ExitOpen(b)
    local done, need = self:Goal(b)
    return done >= need
end

-- ============================================================
-- Eingabe: "left", "right", "up", "down", "use"
-- ============================================================
function L:Press(b, what)
    if what == "use" then b.useSpent = false
    elseif what == "left" or what == "right" then
        b.input.last = what
        b.player.leave = b.player.state == "CLIMB" or nil      -- neuer Druck auf der Leiter: gleich absteigen
    else b.player.skip = nil end
    b.input[what] = true
end
function L:Release(b, what)
    b.input[what] = nil
    if what == "use" then b.useSpent, b.hold = true, 0 end
end
function L:Jump(b) b.jumpT = BUFFER end

local function Direction(input)
    if input.left and input.right then return input.last == "left" and -1 or 1 end
    return input.left and -1 or input.right and 1 or 0
end

-- ============================================================
-- Figur
-- ============================================================
local function Stands(b, x, row)
    return F.Floor(b.map, b.gear, Col(x - 2), row) or F.Floor(b.map, b.gear, Col(x + 2), row)
end

--- Seitlich bewegen, bis Feldrand oder Bretterwand im Weg ist. bodyRow = Zeile der Figur.
local function MoveX(b, p, dx, bodyRow)
    local x = math.max(8, math.min(FIELD_W - 8, p.x + dx))
    if dx ~= 0 and F.Blocked(b.map, b.gear, b.walls, Col(x + (dx > 0 and 7 or -7)), bodyRow) then return false end
    p.x = x
    return true
end

function L:_Hit(b, events, cause)
    b.lives, b.hits = b.lives - 1, b.hits + 1
    b.cause = cause
    self:Neutralize(b)
    for _, k in ipairs(b.kegs) do k.over, k.side = nil, nil end
    events[#events + 1] = { type = "hit", cause = cause, x = b.player.x, y = b.player.y }
    if b.lives <= 0 then
        b.state = "LOST"
        events[#events + 1] = { type = "lost" }
    else
        self:_Place(b)
        b.player.invuln = INVULN
    end
end

local function TakeOff(b, p, dir, events)
    p.state, p.vy, p.vx = "AIR", -JUMP, dir * RUN
    p.jumpRow, p.coyote, b.jumpT, p.lift = p.row, 0, 0, nil
    if dir ~= 0 then p.dir = dir end
    events[#events + 1] = { type = "jump" }
end

--- Auf die Leiter: top und bottom sind die Etagen über und unter der Figur.
local function Grab(b, p, x, top, bottom)
    p.state, p.top, p.bottom, p.grabY, p.leave = "CLIMB", top, bottom, p.y, nil
    p.x, p.vx, p.vy, p.coyote, p.moving, p.slide = x * T + T / 2, 0, 0, 0, false, 0
    b.jumpT, b.hold = 0, 0
end

--- Im Sprung nach der Leiter greifen: hoch halten, ab dem Scheitel. p.skip = Leiter, von der man gerade abgesprungen ist.
local function GrabInAir(b, p)
    local x, k = Col(p.x), math.floor((p.y - 1) / T)
    if x == p.skip or math.abs(p.x - x * T - T / 2) > SNAP or not b.map.ladder[Key(x, k)] then return false end
    local bottom = F.LadderTo(b.map, b.gear, x, k, 1)
    local top = F.LadderTo(b.map, b.gear, x, k + 1, -1)
    if not top or not bottom then return false end
    Grab(b, p, x, top, bottom)
    return true
end

local function StandOn(p, row)
    p.y, p.row, p.state, p.leave = row * T, row, "GROUND", nil
end

--- Auf die Plattform in der Spalte der Figur, wenn sie höchstens reach über oder unter den Füßen steht.
local function BoardLift(b, p, reach)
    local index = b.map.liftAt[Col(p.x)]
    if not index or math.abs(p.x - Col(p.x) * T - T / 2) > LIFT_HALF + 2 then return false end
    local y = L:LiftY(b, index)
    if math.abs(y - p.y) > reach then return false end
    p.state, p.lift, p.y, p.vx, p.vy, p.coyote, p.slide = "LIFT", index, y, 0, 0, 0, 0
    p.x = math.max(Col(p.x) * T + T / 2 - LIFT_HALF, math.min(Col(p.x) * T + T / 2 + LIFT_HALF, p.x))
    return true
end

--- Mitfahren. Zu Fuß verlässt man die Plattform nur an einer Etage, springen geht überall.
function L:_StepLift(b, p, dt, dir, events)
    local lift = b.map.lifts[p.lift]
    p.y = self:LiftY(b, p.lift)
    if b.jumpT > 0 then
        p.jumpY = p.y
        TakeOff(b, p, dir, events)
        p.jumpRow = nil
        return
    end
    p.moving = dir ~= 0
    if dir == 0 then return end
    p.dir, p.animT = dir, p.animT + dt
    local mid = lift.x * T + T / 2
    local x = p.x + dir * RUN * dt
    if math.abs(x - mid) > LIFT_HALF then
        local row, side = math.floor(p.y / T + 0.5), lift.x + dir
        if math.abs(row * T - p.y) <= LIFT_EXIT and F.Floor(b.map, b.gear, side, row) and not F.Blocked(b.map, b.gear, b.walls, side, row - 1) then
            p.state, p.lift, p.row, p.y, p.x = "GROUND", nil, row, row * T, mid + dir * (T / 2 + 2)
            return
        end
        x = mid + dir * LIFT_HALF
    end
    p.x = x
end

--- Klettern. Links oder rechts steigt an der nächsten Etage ab, mit Sprung lässt man überall los.
function L:_StepClimb(b, p, dt, dir, events)
    local input = b.input
    if b.jumpT > 0 and dir ~= 0 then
        p.skip, p.jumpY = Col(p.x), p.y
        TakeOff(b, p, dir, events)
        p.jumpRow, p.leave = nil, nil
        return
    end
    b.jumpT = 0
    local dy = input.up and -1 or input.down and 1 or 0
    p.y, p.moving = p.y + dy * CLIMB * dt, dy ~= 0
    if p.moving then p.animT = p.animT + dt end
    local up, down = p.y - p.top * T, p.bottom * T - p.y
    local near = up < down and p.top or p.bottom
    -- Wer beim Anlaufen die Richtung noch hält, soll nicht gleich wieder absteigen.
    if dir ~= 0 and (p.leave or math.abs(p.y - p.grabY) > T / 2) and math.min(up, down) <= STEP_OFF then
        StandOn(p, near)
        p.skip = Col(p.x)
    elseif dy < 0 and up <= 0 then StandOn(p, p.top)
    elseif dy > 0 and down <= 0 then StandOn(p, p.bottom)
    elseif dy == 0 and math.min(up, down) <= REST then StandOn(p, near) end
end

function L:_StepPlayer(b, dt, events)
    local p, input = b.player, b.input
    if b.jumpT > 0 then b.jumpT = b.jumpT - dt end
    local dir = Direction(input)

    if p.state == "CLIMB" then
        self:_StepClimb(b, p, dt, dir, events)
        return
    end
    if p.state == "LIFT" then
        self:_StepLift(b, p, dt, dir, events)
        return
    end

    if p.state == "AIR" then
        if p.coyote > 0 then
            p.coyote = p.coyote - dt
            if b.jumpT > 0 then TakeOff(b, p, dir, events) end      -- Kantenhilfe
        end
        if input.up and p.vy >= 0 and GrabInAir(b, p) then return end
        MoveX(b, p, p.vx * dt, math.floor((p.y - 4) / T))
        p.vy = p.vy + GRAVITY * dt
        local from = p.y
        p.y = p.y + p.vy * dt
        if p.vy > 0 then
            local row = math.ceil((from - 0.01) / T)
            if row * T <= p.y and row < F.H and Stands(b, p.x, row) then
                p.y, p.row, p.state, p.slide, p.vx, p.vy, p.coyote = row * T, row, "GROUND", p.vx, 0, 0, 0
                if p.y - p.jumpY > MAX_FALL then self:_Hit(b, events, "FALL") end
                return
            end
            local lift = b.map.liftAt[Col(p.x)]
            local y = lift and self:LiftY(b, lift)
            if y and from <= y + 2 and p.y >= y then
                local deep = y - p.jumpY > MAX_FALL
                if BoardLift(b, p, 1e9) then
                    if deep then self:_Hit(b, events, "FALL") end
                    return
                end
            end
        end
        if p.y > FIELD_H + 40 then self:_Hit(b, events, "FALL") end
        return
    end

    -- Am Boden: Sprung, Leiter, Laufen
    local x = Col(p.x)
    if p.skip and p.skip ~= x then p.skip = nil end
    if b.jumpT > 0 then
        p.jumpY = p.y
        TakeOff(b, p, dir, events)
        return
    end
    if (input.up or input.down) and not p.skip then
        local floor = math.abs(p.x - x * T - T / 2) <= SNAP and F.LadderTo(b.map, b.gear, x, p.row, input.up and -1 or 1)
        if floor then
            Grab(b, p, x, math.min(floor, p.row), math.max(floor, p.row))
            return
        end
    end
    if BoardLift(b, p, 0.5) then return end
    p.moving = dir ~= 0
    if p.moving then p.dir, p.animT = dir, p.animT + dt end
    local ground, want = Key(x, p.row), dir * RUN
    if b.map.foam[ground] then
        local step = FOAM_ACCEL * dt
        p.slide = p.slide + math.max(-step, math.min(step, want - p.slide))
    else p.slide = want end
    local speed = p.slide + (b.map.belts[ground] or 0) * BELT
    if speed ~= 0 and not MoveX(b, p, speed * dt, p.row - 1) then p.slide = 0 end
    if not Stands(b, p.x, p.row) and BoardLift(b, p, LIFT_EXIT) then return end
    if not Stands(b, p.x, p.row) then      -- über die Kante oder durch eine geöffnete Klappe
        p.state, p.vx, p.vy, p.coyote, p.jumpY, p.jumpRow = "AIR", p.slide * 0.6, 0, COYOTE, p.y, nil
    end
end

--- Hebel (ein Druck) und Ventil (halten) auf der Kachel, auf der die Figur steht.
function L:_StepUse(b, dt, events)
    local p = b.player
    local key = p.state == "GROUND" and b.input.use and Key(Col(p.x), p.row - 1)
    local letter, valve = key and b.map.levers[key], key and b.map.valves[key]
    if letter and not b.useSpent then
        b.useSpent = true
        b.gear[letter], b.touched[letter] = F.FLIP[b.gear[letter]], true
        events[#events + 1] = { type = "lever", letter = letter, key = key }
    end
    if not valve or b.closed[valve] or b.useSpent then b.hold = 0; return end
    b.hold = b.hold + dt
    if b.hold >= self.HOLD then
        b.hold, b.useSpent, b.closed[valve] = 0, true, true
        b.stats.valves, b.score = b.stats.valves + 1, b.score + self.POINTS.valve
        b.pressure = math.max(0, b.pressure - RELIEF)
        events[#events + 1] = { type = "valve", valve = valve }
        if self:ExitOpen(b) then events[#events + 1] = { type = "open" } end
    end
end

--- Hopfensäcke sammelt man im Vorbeigehen, auch im Sprung.
function L:_StepHops(b, events)
    local p = b.player
    if b.map.hopCount == 0 or p.state == "CLIMB" then return end
    local key = Key(Col(p.x), math.floor((p.y - 4) / T))
    if not b.map.hops[key] or b.hops[key] then return end
    b.hops[key] = true
    b.stats.hops, b.score = b.stats.hops + 1, b.score + self.POINTS.hops
    events[#events + 1] = { type = "hops", key = key, x = p.x, y = p.y - 12, points = self.POINTS.hops }
    if self:ExitOpen(b) then events[#events + 1] = { type = "open" } end
end

--- Der Kessel heizt, bis alle Ventile zu sind. Voller Druck: Level verloren, im Endlos-Modus ein Leben und das Level von vorn.
function L:_StepPressure(b, dt, events)
    if b.def.goal ~= "pressure" or self:ExitOpen(b) then return end
    b.pressure = b.pressure + dt / b.def.pressure
    if b.pressure < 1 then return end
    b.pressure = 1
    events[#events + 1] = { type = "boil" }
    if b.run then
        self:_Hit(b, events, "PRESSURE")
        if b.state == "RUNNING" then self:_ResetLevel(b) end
    else
        b.state, b.cause = "LOST", "PRESSURE"
        events[#events + 1] = { type = "lost" }
    end
end

-- ============================================================
-- Fässer
-- ============================================================
function L:_KegPoints(b, stat, points, events, k)
    if b.kegScored >= self.KEG_CAP then return end
    b.kegScored, b.score, b.stats[stat] = b.kegScored + 1, b.score + points, b.stats[stat] + 1
    events[#events + 1] = { type = stat, x = k.x, y = k.y, points = points }
end

--- Fass zerbricht. Punkte nur, wenn es vorher über eine selbst gestellte Weiche oder Klappe lief.
function L:_Break(b, k, events)
    k.gone = true
    events[#events + 1] = { type = "break", x = k.x, y = k.y }
    if k.steered then self:_KegPoints(b, "smashed", self.POINTS.smash, events, k) end
end

--- Fass im Karren. Ist er voll, verschwinden weitere Fässer ohne Punkte.
function L:_Load(b, k, events)
    k.gone = true
    if self:ExitOpen(b) then return end
    b.stats.loaded, b.score = b.stats.loaded + 1, b.score + self.POINTS.load
    events[#events + 1] = { type = "load", x = k.x, y = k.y, points = self.POINTS.load }
    if self:ExitOpen(b) then events[#events + 1] = { type = "open" } end
end

function L:_StepPipes(b, dt, events)
    for i, pipe in ipairs(b.map.pipes) do
        if not b.closed[pipe.valve] then
            b.timers[i] = b.timers[i] - dt
            if b.timers[i] <= 0 then
                b.timers[i] = b.timers[i] + self:Interval(b, pipe)
                if #b.kegs < self.MAX_KEGS then
                    b.kegs[#b.kegs + 1] = { x = pipe.x * T + T / 2, y = pipe.y * T + T / 2, dir = pipe.dir, state = "FALL", vy = 0, roll = 0 }
                    events[#events + 1] = { type = "spawn", pipe = i }
                end
            end
        end
    end
end

--- Rollt voraus auf derselben Etage eins in dieselbe Richtung, wartet das hintere, bis 64 px Luft sind.
local function MustWait(b, k, index)
    for j, o in ipairs(b.kegs) do
        if o ~= k and not o.gone and o.state == "ROLL" and o.row == k.row and o.dir == k.dir then
            local ahead = (o.x - k.x) * k.dir
            if ahead > 0 and ahead < KEG_GAP or ahead == 0 and j < index then return true end
        end
    end
    return false
end

function L:_StepKegs(b, dt, events)
    local map, gear, kegs, speed = b.map, b.gear, b.kegs, b.keg
    for i, k in ipairs(kegs) do
        if k.state == "FALL" then
            k.vy = k.vy + GRAVITY * dt
            local from = k.y + KEG_R
            if k.row then      -- von einer Kante; aus dem Rohr fällt es senkrecht
                local x = math.max(4, math.min(FIELD_W - 4, k.x + k.dir * math.min(speed, 105) * KEG_DRIFT * dt))
                if not map.solid[Key(Col(x + k.dir * KEG_R), math.floor(k.y / T))] then k.x = x end
            end
            k.y = k.y + k.vy * dt
            local row = math.ceil((from - 0.01) / T)
            if row * T <= k.y + KEG_R and row < F.H and F.Floor(map, gear, Col(k.x), row) then
                k.y, k.row, k.state, k.vy = row * T - KEG_R, row, "ROLL", 0
                k.dir = map.belts[Key(Col(k.x), row)] or k.dir      -- sonst träfe es dort gelandete Fässer als Gegenverkehr
            elseif k.y > FIELD_H + 30 then k.gone = true end
        elseif not MustWait(b, k, i) then
            local x, from = Col(k.x), k.x
            local here = Key(x, k.row - 1)
            local mid, letter = x * T + T / 2, map.switches[here]
            k.dir = map.belts[Key(x, k.row)] or k.dir
            k.x, k.roll = k.x + k.dir * speed * dt, k.roll + k.dir * speed * dt
            local passed = (from - mid) * (k.x - mid) <= 0
            if letter and passed then
                k.dir = GEARED[gear[letter]]
                k.steered = k.steered or b.touched[letter]
            end
            local flap = map.flaps[Key(x, k.row)]
            if flap and b.touched[flap] then k.steered = true end
            local front = Key(Col(k.x + k.dir * KEG_R), k.row - 1)
            if b.walls[front] then
                b.walls[front] = nil
                events[#events + 1] = { type = "wall", key = front }
                self:_Break(b, k, events)
            elseif passed and map.bumpers[here] then self:_Break(b, k, events)
            elseif passed and map.carts[here] then self:_Load(b, k, events)
            elseif map.solid[front] then k.dir = -k.dir
            elseif k.x < -14 or k.x > FIELD_W + 14 then k.gone = true
            elseif k.x >= 0 and k.x < FIELD_W and not F.Floor(map, gear, Col(k.x - k.dir * 2), k.row) then
                local lift = map.lifts[map.liftAt[Col(k.x - k.dir * 2)]]
                if lift and k.row >= lift.top and k.row < lift.bottom then self:_Break(b, k, events)      -- in den Schacht
                else k.state, k.vy = "FALL", 0 end
            end
        end
    end
    for i = 1, #kegs do      -- Gegenverkehr
        local a = kegs[i]
        for j = i + 1, #kegs do
            local o = kegs[j]
            if not a.gone and not o.gone and a.state == "ROLL" and o.state == "ROLL" and a.row == o.row and a.dir ~= o.dir and math.abs(a.x - o.x) < 20 then
                self:_Break(b, a, events); self:_Break(b, o, events)
            end
        end
    end
    for i = #kegs, 1, -1 do if kegs[i].gone then table.remove(kegs, i) end end
end

function L:_StepTouch(b, events)
    local p = b.player
    for _, k in ipairs(b.kegs) do
        if p.invuln <= 0 and math.abs(p.x - k.x) < TOUCH_X and math.abs(p.y - 12 - k.y) < TOUCH_Y then
            self:_Hit(b, events, "KEG")
            return
        end
    end
    local x, foot = Col(p.x), math.floor((p.y - 4) / T)
    for y = foot, foot + 1 do      -- der Dampf reicht höher als ein Sprung
        if p.invuln <= 0 and p.state ~= "CLIMB" and b.map.vents[Key(x, y)] and (y + 1) * T - p.y < STEAM_H and self:Steam(b, x) == "on" then
            self:_Hit(b, events, "STEAM")
            return
        end
    end
    -- Übersprungen: das Fass lief unter dem Sprung durch, gezählt wird nach sicherer Landung.
    for _, k in ipairs(b.kegs) do
        if p.state == "AIR" and p.jumpRow then
            if k.state == "ROLL" and k.row == p.jumpRow and not k.scored then
                local side = k.x >= p.x and 1 or -1
                if k.side and k.side ~= side and p.y < k.y - 9 then k.over = true end
                k.side = side
            end
        else
            if k.over then
                k.scored = true
                self:_KegPoints(b, "jumped", self.POINTS.keg, events, k)
            end
            k.over, k.side = nil, nil
        end
    end
end

-- ============================================================
-- Ablauf
-- ============================================================
function L:_Step(b, events)
    local dt, p = self.STEP, b.player
    b.levelTime = b.levelTime + dt
    if p.invuln > 0 then p.invuln = math.max(0, p.invuln - dt) end
    self:_StepPlayer(b, dt, events)
    if b.state ~= "RUNNING" then return end
    self:_StepUse(b, dt, events)
    self:_StepHops(b, events)
    self:_StepPressure(b, dt, events)
    if b.state ~= "RUNNING" then return end
    self:_StepPipes(b, dt, events)
    self:_StepKegs(b, dt, events)
    self:_StepTouch(b, events)
    local exit = b.map.exit
    if b.state == "RUNNING" and p.state == "GROUND" and p.row == exit.y + 1 and Col(p.x) == exit.x and self:ExitOpen(b) then
        self:_Win(b, events)
    end
end

function L:_Win(b, events)
    b.state = "LEVEL_WON"
    local points = self.POINTS
    b.timeBonus = math.max(0, math.floor(b.def.par - b.levelTime)) * points.second
    local level = b.run and math.min(self.ENDLESS.maxLevel, points.level + self.ENDLESS.level * b.run.cleared) or points.level
    b.score = b.score + level + b.timeBonus + (b.hits == 0 and points.clean or 0)
    events[#events + 1] = { type = "won" }
end

--- Zeit in festen Schritten vorrücken; liefert die Ereignisse dieses Bilds.
function L:Update(b, dt)
    local events = {}
    b.simRemainder = b.simRemainder + dt
    while b.state == "RUNNING" and b.simRemainder >= self.STEP - 1e-9 do
        b.simRemainder = math.max(0, b.simRemainder - self.STEP)
        self:_Step(b, events)
    end
    return events
end

--- Sterne, unter der Zielzeit?, ohne Treffer? – ohne Sieg 0.
function L:Stars(b)
    if b.state ~= "LEVEL_WON" then return 0, false, false end
    local fast, clean = b.levelTime <= b.def.par, b.hits == 0
    return 1 + (fast and 1 or 0) + (clean and 1 or 0), fast, clean
end

-- ============================================================
-- Endlos-Modus
-- run = { seed, halls, level, cleared, score, valves, hops, loaded, jumped, smashed, hits, timeMs }: Summen der beendeten Level.
-- ============================================================
L.ENDLESS = { keg = 1.04, maxKeg = 150, beat = 0.96, minEvery = 1.6, level = 50, maxLevel = 1000, lifeEvery = 5 }
local SUMS = { "valves", "hops", "loaded", "jumped", "smashed" }

--- Nächstes Level des Laufs: gemischt aus den freigeschalteten Hallen, nie zweimal nacheinander dasselbe.
local function Draw(run)
    local LV, list = ArcadiaNexus.KF_Levels, {}
    for n = 1, math.min(LV:CampaignCount(), run.halls * LV.HALL_SIZE) do
        if n ~= run.level then list[#list + 1] = n end
    end
    run.seed = run.seed * 16807 % 2147483647
    run.level = list[run.seed % #list + 1]
end

function L:NewRun(seed, halls)
    local run = { seed = seed % 2147483646 + 1, halls = halls, level = 0, cleared = 0, score = 0, hits = 0, timeMs = 0 }
    for _, key in ipairs(SUMS) do run[key] = 0 end
    Draw(run)
    return run
end

function L:EndlessBoard(run, difficulty, runId, lives)
    return self:NewBoard({ def = ArcadiaNexus.KF_Levels:GetCampaignLevel(run.level), level = run.level, difficulty = difficulty,
        runId = runId, run = run, lives = lives })
end

--- Summen des Laufs, das Level auf dem Feld eingerechnet. cleared zählt es nur, wenn es geschafft ist.
function L:RunTotals(b)
    local out = self:Copy(b.run)
    for _, key in ipairs(SUMS) do out[key] = out[key] + b.stats[key] end
    out.score, out.hits, out.timeMs = out.score + b.score, out.hits + b.hits, out.timeMs + math.floor(b.levelTime * 1000 + 0.5)
    if b.state == "LEVEL_WON" then out.cleared = out.cleared + 1 end
    return out
end

--- Nach einem geschafften Level: das Board des nächsten. Alle fünf Level kommt ein Leben zurück.
function L:NextEndless(b)
    local run, lives = self:RunTotals(b), b.lives
    if run.cleared % self.ENDLESS.lifeEvery == 0 then lives = math.min(self.DIFFS[b.difficulty].lives, lives + 1) end
    Draw(run)
    local board = self:EndlessBoard(run, b.difficulty, b.runId, lives)
    board.lifeBack = lives > b.lives
    return board
end

--- Übergekochter Kessel im Endlos-Modus: alles auf Anfang, nur Leben, Treffer und verbrauchte Zeit bleiben.
function L:_ResetLevel(b)
    b.run.timeMs = b.run.timeMs + math.floor(b.levelTime * 1000 + 0.5)
    b.levelTime, b.pressure, b.score, b.kegScored, b.kegs = 0, 0, 0, 0, {}
    b.gear, b.touched, b.walls, b.closed, b.hops = self:Copy(b.def.gear or {}), {}, self:Copy(b.map.planks), {}, {}
    for key in pairs(b.stats) do b.stats[key] = 0 end
    for i, pipe in ipairs(b.map.pipes) do b.timers[i] = pipe.first end
end

-- ============================================================
-- Spielstand
-- ============================================================
local SKIP = { def = true, map = true, keg = true, lifeBack = true }

function L:Snapshot(b)
    if not b or b.state ~= "RUNNING" then return nil end
    local out = {}
    for k, v in pairs(b) do if not SKIP[k] then out[k] = self:Copy(v) end end
    out.input, out.jumpT, out.useSpent, out.hold = {}, 0, true, 0
    out.version, out.signature = self.SAVE_VERSION, F.Signature(b.def)
    return out
end

local function Num(n, lo, hi) return type(n) == "number" and n == n and n >= lo and n <= hi end
local function Int(n, lo, hi) return Num(n, lo, hi) and n % 1 == 0 end

local function ValidPlayer(b, p)
    if not Num(p.x, 8, FIELD_W - 8) or not Num(p.y, -60, FIELD_H + 40) or not Int(p.row, 1, F.H - 1) or p.dir ~= 1 and p.dir ~= -1
        or not Num(p.vx, -RUN, RUN) or not Num(p.vy, -JUMP, 2000) or not Num(p.coyote, -1, COYOTE) or not Num(p.jumpY, 0, FIELD_H)
        or not Num(p.invuln, 0, INVULN) or not Num(p.animT, 0, 1e9) or not Num(p.slide, -RUN, RUN) or p.jumpRow ~= nil and not Int(p.jumpRow, 1, F.H - 1)
        or p.skip ~= nil and not Int(p.skip, 0, F.W - 1) then return false end
    if p.state == "GROUND" then return p.y == p.row * T end
    if p.state == "CLIMB" then
        return Num(p.grabY, 0, FIELD_H) and Int(p.top, 0, F.H - 1) and Int(p.bottom, 1, F.H - 1) and p.top < p.bottom and p.y >= p.top * T and p.y <= p.bottom * T
            and F.LadderTo(b.map, b.gear, Col(p.x), p.bottom, -1) == p.top
    end
    if p.state == "LIFT" then return b.map.lifts[p.lift] ~= nil and Col(p.x) == b.map.lifts[p.lift].x and math.abs(p.y - L:LiftY(b, p.lift)) < 1 end
    return p.state == "AIR"
end

local function ValidRun(run)
    local LV = ArcadiaNexus.KF_Levels
    if type(run) ~= "table" or not Int(run.seed, 1, 2147483646) or not Int(run.halls, 1, LV:HallOf(LV:CampaignCount())) then return false end
    for _, key in ipairs({ "cleared", "score", "hits", "timeMs", "valves", "hops", "loaded", "jumped", "smashed" }) do
        if not Int(run[key], 0, 1e9) then return false end
    end
    return run.jumped + run.smashed <= L.KEG_CAP * run.cleared
end

local function ValidKeg(k)
    return type(k) == "table" and Num(k.x, -14, FIELD_W + 14) and Num(k.y, 0, FIELD_H + 30) and (k.dir == 1 or k.dir == -1) and Num(k.vy, 0, 2000)
        and Num(k.roll, -1e9, 1e9) and (k.state == "FALL" and (k.row == nil or Int(k.row, 1, F.H - 1)) or k.state == "ROLL" and Int(k.row, 1, F.H - 1))
end

--- Baut das Level neu auf und übernimmt den Stand. nil, wenn er beschädigt ist oder das Level sich geändert hat.
function L:Restore(data, def)
    if type(data) ~= "table" or type(def) ~= "table" or data.version ~= self.SAVE_VERSION or data.state ~= "RUNNING"
        or not self.DIFFS[data.difficulty] or type(data.runId) ~= "string" or not Int(data.level, 1, 1000) or data.signature ~= F.Signature(def) then return nil end
    if data.mode ~= (data.run and "endless" or "campaign") or data.run and (not ValidRun(data.run) or data.run.level ~= data.level) then return nil end
    local b = self:NewBoard({ def = def, level = data.level, difficulty = data.difficulty, runId = data.runId, run = self:Copy(data.run) })
    local d, big = self.DIFFS[data.difficulty], 1e9
    if not Int(data.lives, 1, d.lives) or not Int(data.hits, 0, d.lives - data.lives) or not data.run and data.hits ~= d.lives - data.lives
        or not Num(data.pressure, 0, 1) or not Int(data.score, 0, big) or not Num(data.levelTime, 0, big)
        or not Num(data.simRemainder, 0, self.STEP + 1e-8) or not Int(data.kegScored, 0, self.KEG_CAP) then return nil end
    for _, key in ipairs({ "player", "kegs", "timers", "gear", "touched", "walls", "closed", "hops", "stats" }) do
        if type(data[key]) ~= "table" then return nil end
    end
    for letter, state in pairs(b.gear) do
        if data.gear[letter] ~= state and data.gear[letter] ~= F.FLIP[state] then return nil end
        b.gear[letter] = data.gear[letter]
        b.touched[letter] = data.touched[letter] == true or nil
    end
    for key in pairs(b.walls) do b.walls[key] = data.walls[key] == true or nil end
    local valves = 0
    for _, valve in pairs(b.map.valves) do
        if data.closed[valve] == true then b.closed[valve], valves = true, valves + 1 end
    end
    local sacks = 0
    for key in pairs(b.map.hops) do if data.hops[key] == true then b.hops[key], sacks = true, sacks + 1 end end
    if data.stats.valves ~= valves or data.stats.hops ~= sacks or not Int(data.stats.loaded, 0, def.need or 0) or not Int(data.stats.jumped, 0, self.KEG_CAP) or not Int(data.stats.smashed, 0, self.KEG_CAP)
        or data.stats.jumped + data.stats.smashed ~= data.kegScored
        or data.score ~= valves * self.POINTS.valve + data.stats.jumped * self.POINTS.keg + data.stats.smashed * self.POINTS.smash
            + sacks * self.POINTS.hops + data.stats.loaded * self.POINTS.load then return nil end
    for i, pipe in ipairs(b.map.pipes) do
        if not Num(data.timers[i], 0, math.max(pipe.first, self:Interval(b, pipe))) then return nil end
        b.timers[i] = data.timers[i]
    end
    b.levelTime = data.levelTime      -- der Aufzug hängt an ihr
    if #data.kegs > self.MAX_KEGS or not ValidPlayer(b, data.player) then return nil end
    for _, k in ipairs(data.kegs) do if not ValidKeg(k) then return nil end end
    b.player, b.kegs, b.stats = self:Copy(data.player), self:Copy(data.kegs), self:Copy(data.stats)
    for _, key in ipairs({ "lives", "hits", "score", "simRemainder", "kegScored", "pressure" }) do b[key] = data[key] end
    self:Neutralize(b)
    return b
end

--- Endlos-Lauf fortsetzen. Passt nur das Level auf dem Feld nicht mehr, beginnt es von vorn und der Lauf bleibt.
function L:RestoreEndless(data)
    if type(data) ~= "table" or not ValidRun(data.run) then return nil end
    local def = ArcadiaNexus.KF_Levels:GetCampaignLevel(data.run.level)
    local b = self:Restore(data, def)
    if b then return b end
    if not def or not self.DIFFS[data.difficulty] or type(data.runId) ~= "string" or not Int(data.lives, 1, self.DIFFS[data.difficulty].lives) then return nil end
    return self:EndlessBoard(self:Copy(data.run), data.difficulty, data.runId, data.lives)
end

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Totemfall/Logic.lua
-- Regeln ohne UI: Totems, Elemente, Gegner, Wellen, Riss. Karten und Wellen stehen in Levels.lua.
-- Fester Takt, kein Zufall: gleiche Eingaben = gleicher Ablauf.
-- Koordinaten in px ab der linken oberen Ecke des Spielfelds, y nach unten. Felder zählen ab 1.
--
-- Elemente:  Wasser macht nass (langsam).  Luft: der Blitz springt nur auf nasse Gegner über.
--            Feuer setzt in Brand, auf nassen Gegnern brennt es nur halb so stark.
--            Erde betäubt und entlädt einen Brand auf einen Schlag (Eruption, trifft auch die Umstehenden).
--            Brennende Umstehende brechen kurz darauf selbst aus (Kettenreaktion), jeder höchstens einmal.

local L = {}
ArcadiaNexus.TF_Logic = L
local D = ArcadiaNexus.TF_Levels

L.DT = 1 / 30
L.COLS, L.ROWS, L.CELL = 14, 10, 40
L.PORTAL_MAX = 100
L.BUILD_TIME = 15          -- s Bauzeit nach einer geschafften Welle; früher rufen bringt Mana
L.CALL_BONUS = 2           -- Mana je gesparter Sekunde
L.SELL = 0.7               -- Anteil der Kosten beim Abbauen
L.SHOT_SPEED = 320
L.STUN_IMMUNE = 1.4        -- s nach einer Betäubung, damit Erdtotems niemanden festnageln
L.WET_BURN = 0.5           -- Brand auf nassen Gegnern
L.ERUPTION = { factor = 2.6, radius = 50, delay = 0.12 }       -- delay = s bis zur nächsten Eruption der Kette
L.STARS = { 10, 40 }                                          -- Aufladung bis … % gibt drei bzw. zwei Sterne
L.CAST = { cooldown = 14, damage = 50, perWave = 15, radius = 60, jumps = 3, jumpRange = 80, wet = 1.5 }

-- Je Stufe eine Zeile. cost = Preis dieser Stufe.
L.KINDS = { "water", "air", "fire", "earth" }
L.TOTEM = {
    water = {
        { cost = 60, range = 78, every = 1.0, damage = 2, slow = 0.28, wet = 2.5 },
        { cost = 55, range = 88, every = 1.0, damage = 5, slow = 0.36, wet = 3.0 },
        { cost = 95, range = 98, every = 1.0, damage = 9, slow = 0.44, wet = 3.5 },
    },
    air = {
        { cost = 70, range = 105, every = 0.95, damage = 13, jumps = 2, jumpRange = 62 },
        { cost = 65, range = 115, every = 0.85, damage = 19, jumps = 3, jumpRange = 68 },
        { cost = 115, range = 125, every = 0.75, damage = 28, jumps = 4, jumpRange = 74 },
    },
    fire = {
        { cost = 70, range = 95, every = 1.3, damage = 8, splash = 36, burn = 8, burnTime = 4 },
        { cost = 65, range = 103, every = 1.2, damage = 14, splash = 40, burn = 14, burnTime = 4 },
        { cost = 115, range = 112, every = 1.1, damage = 23, splash = 44, burn = 24, burnTime = 4 },
    },
    earth = {
        { cost = 80, range = 70, every = 2.6, damage = 11, stun = 0.55 },
        { cost = 70, range = 76, every = 2.4, damage = 20, stun = 0.70 },
        { cost = 125, range = 84, every = 2.2, damage = 34, stun = 0.90 },
    },
}

-- load = Aufladung des Risses in %, armor = Abzug je Treffer (Erde und Brand gehen hindurch)
-- dry = wird nicht nass; heal = heilt Dämonen in der Nähe (Anteil ihrer Lebenspunkte), Betäubung bricht es ab;
-- call = ruft bei diesen Anteilen seines Lebens Wichtel. channel = s, in denen sich beides ankündigt (der Gegner steht).
L.ENEMY = {
    void = { hp = 62, speed = 42, armor = 0, load = 5, mana = 6, size = 24 },
    imp = { hp = 30, speed = 72, armor = 0, load = 3, mana = 3, size = 18 },
    guard = { hp = 230, speed = 32, armor = 7, load = 12, mana = 16, size = 30 },
    infernal = { hp = 190, speed = 38, armor = 2, load = 10, mana = 14, size = 30, fireproof = true },
    hunter = { hp = 85, speed = 62, armor = 0, load = 7, mana = 8, size = 24, dry = true },
    warlock = { hp = 120, speed = 38, armor = 0, load = 8, mana = 14, size = 26,
        channel = 1.2, heal = { every = 4, range = 75, share = 0.25, boss = 0.03 } },
    boss = { hp = 1400, speed = 24, armor = 6, load = 100, mana = 100, size = 42, boss = true },
    pit = { hp = 1900, speed = 24, armor = 6, load = 100, mana = 150, size = 48, boss = true,
        channel = 1.5, call = { 0.66, 0.33 }, brood = 8 },
}

L.ENTRANCE = 48                           -- px Weg, nach denen sich der Grubenlord zeigt (nach dem Horn der Welle)
L.WAVE_BONUS = { 30, 5 }                  -- Mana für eine geschaffte Welle: fest + je Welle

-- ── Karte ────────────────────────────────────────────────────
local function Center(c, r) return (c - 0.5) * L.CELL, (r - 0.5) * L.CELL end
L.Center = Center

local function Key(c, r) return r * 100 + c end

--- Karten aufbereiten: belegte Wegfelder, Wege als Strecken mit Längen.
L.MAPS = {}
for id, def in pairs(D.MAPS) do
    local map = { id = id, from = def.from, rift = { c = def.rift[1], r = def.rift[2] }, blocked = {}, routes = {} }
    for n, corners in ipairs(def.paths) do
        local route = { length = 0 }
        for i = 1, #corners - 1 do
            local a, b = corners[i], corners[i + 1]
            local x0, y0 = Center(a[1], a[2])
            local x1, y1 = Center(b[1], b[2])
            local len = math.abs(x1 - x0) + math.abs(y1 - y0)          -- nur gerade Strecken
            route[i] = { x = x0, y = y0, dx = (x1 - x0) / len, dy = (y1 - y0) / len, from = route.length, len = len }
            route.length = route.length + len
            for c = math.min(a[1], b[1]), math.max(a[1], b[1]) do
                for r = math.min(a[2], b[2]), math.max(a[2], b[2]) do map.blocked[Key(c, r)] = true end
            end
        end
        map.routes[n] = route
    end
    L.MAPS[id] = map
end

--- Ort auf einem Weg nach d px.
function L.At(map, lane, d)
    local route = map.routes[lane]
    d = math.max(0, math.min(route.length, d))
    for _, s in ipairs(route) do
        if d <= s.from + s.len then return s.x + s.dx * (d - s.from), s.y + s.dy * (d - s.from) end
    end
end

function L.IsPath(map, c, r) return map.blocked[Key(c, r)] == true end

function L.CellAt(x, y)
    local c, r = math.floor(x / L.CELL) + 1, math.floor(y / L.CELL) + 1
    if c < 1 or r < 1 or c > L.COLS or r > L.ROWS then return nil end
    return c, r
end

-- ── Spielstand ───────────────────────────────────────────────
--- phase: "build" (Bauzeit) → "wave" → … → "won" | "lost". wave = zuletzt gerufene Welle.
function L.New(n)
    local level = assert(D.LEVELS[n], "Totemfall: Level fehlt")
    return {
        level = n, def = level, map = L.MAPS[level.map], lanes = level.lanes, waves = level.waves,
        t = 0, phase = "build", wave = 0, timer = nil,             -- timer nil = wartet auf die erste Welle
        mana = level.mana, portal = 0, cast = 0,                   -- portal = Aufladung des Risses in %
        totems = {}, grid = {}, enemies = {}, shots = {}, spawns = {}, blasts = {}, events = {},
        kills = 0, leaked = 0, chains = 0, eruptions = 0, casts = 0,
        boom = 0, reaction = 0,                                    -- meiste Treffer einer Eruption, längste Kettenreaktion
        free = false, safe = false,                                -- Testhilfen
    }
end

--- Ist dieses Totem im Level freigegeben?
function L.Allowed(g, kind)
    if not g.def.totems then return L.TOTEM[kind] ~= nil end
    for _, k in ipairs(g.def.totems) do if k == kind then return true end end
    return false
end

--- Sterne eines gewonnenen Levels nach der Aufladung.
function L.Stars(portal)
    return portal <= L.STARS[1] and 3 or portal <= L.STARS[2] and 2 or 1
end

local function Event(g, e) g.events[#g.events + 1] = e end

--- Große Eruption: ab der dritten Stufe der Kettenreaktion oder fünf Treffern (lauter Schlag, Feld wackelt).
function L.IsBigEruption(e) return e.step >= 3 or e.hits >= 5 end

function L.IsOver(g) return g.phase == "won" or g.phase == "lost" end

--- Kosten der nächsten Stufe, nil bei voller Stufe.
function L.UpgradeCost(t)
    local next = L.TOTEM[t.kind][t.level + 1]
    return next and next.cost
end

function L.CanPay(g, cost) return g.free or g.mana >= cost end

local function Pay(g, cost)
    if not L.CanPay(g, cost) then return false end
    if not g.free then g.mana = g.mana - cost end
    return true
end

function L.TotemAt(g, c, r) return g.grid[Key(c, r)] end

function L.CanPlace(g, c, r)
    return c ~= nil and c >= 1 and r >= 1 and c <= L.COLS and r <= L.ROWS and not g.map.blocked[Key(c, r)] and not g.grid[Key(c, r)]
end

local function Put(g, kind, c, r)
    local x, y = Center(c, r)
    local t = { kind = kind, level = 1, c = c, r = r, x = x, y = y, wait = 0.3, spent = L.TOTEM[kind][1].cost, damage = 0 }
    g.totems[#g.totems + 1] = t
    g.grid[Key(c, r)] = t
    return t
end

function L.Place(g, kind, c, r)
    local def = L.TOTEM[kind]
    if L.IsOver(g) or not def or not L.Allowed(g, kind) or not L.CanPlace(g, c, r) or not Pay(g, def[1].cost) then return nil end
    local t = Put(g, kind, c, r)
    Event(g, { kind = "place", x = t.x, y = t.y, totem = kind })
    return t
end

function L.Upgrade(g, t)
    local cost = L.UpgradeCost(t)
    if L.IsOver(g) or not cost or not Pay(g, cost) then return false end
    t.level, t.spent = t.level + 1, t.spent + cost
    Event(g, { kind = "upgrade", x = t.x, y = t.y, totem = t.kind })
    return true
end

function L.SellValue(t) return math.floor(t.spent * L.SELL) end

function L.Sell(g, t)
    if L.IsOver(g) or g.grid[Key(t.c, t.r)] ~= t then return false end
    g.grid[Key(t.c, t.r)] = nil
    for i, other in ipairs(g.totems) do if other == t then table.remove(g.totems, i) break end end
    g.mana = g.mana + L.SellValue(t)
    Event(g, { kind = "sell", x = t.x, y = t.y })
    return true
end

-- ── Schaden ──────────────────────────────────────────────────
--- how: nil = normal, "pierce" = ohne Rüstung, "fire" = Feuer (Rüstung zählt, feuerfeste nehmen ein Viertel)
local function Hurt(g, e, amount, how, totem)
    if e.dead then return end
    if how ~= "pierce" then amount = math.max(amount * 0.25, amount - e.def.armor) end
    if how == "fire" and e.def.fireproof then amount = amount * 0.25 end
    amount = math.min(amount, e.hp)
    e.hp = e.hp - amount
    if totem then totem.damage = totem.damage + amount end
    if e.hp <= 0 then
        e.dead = true
        g.kills, g.mana = g.kills + 1, g.mana + e.def.mana
        Event(g, { kind = "kill", x = e.x, y = e.y, enemy = e.kind })
    end
end

local function Near(x, y, e, range)
    local dx, dy = e.x - x, e.y - y
    return dx * dx + dy * dy <= range * range
end

--- Gegner in Reichweite, der dem Portal am nächsten ist. unlit: nur solche, die nicht brennen.
local function First(g, x, y, range, unlit)
    local best, left
    for _, e in ipairs(g.enemies) do
        if not e.dead and Near(x, y, e, range) and not (unlit and e.burnUntil > g.t) then
            local rest = g.map.routes[e.lane].length - e.d
            if not best or rest < left then best, left = e, rest end
        end
    end
    return best
end

--- Vorderster Gegner im ganzen Feld (Zielhilfe für das Gamepad).
function L.Lead(g) return First(g, 0, 0, 1e4) end

local function IsWet(g, e) return e.wetUntil > g.t end

--- Blitz vom Ort x, y auf `target`, von dort weiter. onlyWet: springt nur auf nasse Gegner. Gibt die Zahl der Sprünge zurück.
local function Lightning(g, x, y, target, damage, jumps, range, onlyWet, wetFactor, totem)
    local hit, path, count = {}, { x, y }, 0
    while target do
        hit[target] = true
        path[#path + 1], path[#path + 2] = target.x, target.y
        Hurt(g, target, damage * (IsWet(g, target) and wetFactor or 1), nil, totem)
        if count == jumps then break end
        local nextOne, dist
        for _, e in ipairs(g.enemies) do
            if not e.dead and not hit[e] and (not onlyWet or IsWet(g, e)) then
                local dx, dy = e.x - target.x, e.y - target.y
                local dd = dx * dx + dy * dy
                if dd <= range * range and (not dist or dd < dist) then nextOne, dist = e, dd end
            end
        end
        target = nextOne
        if target then count = count + 1 end
    end
    Event(g, { kind = "bolt", path = path, big = not onlyWet })
    return count
end

local function Ignite(g, e, dps, time, totem)
    if e.dead or e.def.fireproof then return end
    if e.burnUntil <= g.t or dps >= e.burn then e.burn, e.burnBy = dps, totem end
    e.burnUntil = math.max(e.burnUntil, g.t + time)
end

--- Brennenden Gegner zur Eruption vormerken. Der Brand ist damit verbraucht. step = Stelle in der Kettenreaktion.
local function Prime(g, e, step, totem)
    local damage = e.burn * (e.burnUntil - g.t) * L.ERUPTION.factor
    e.burnUntil = 0
    g.blasts[#g.blasts + 1] = { at = g.t + (step > 1 and L.ERUPTION.delay or 0), e = e, step = step,
        damage = damage, totem = totem }
end

--- Fällige Eruptionen. Ein Gegner, der vorher fällt, bricht trotzdem aus.
local function StepBlasts(g)
    local i = 1
    while i <= #g.blasts do
        local b = g.blasts[i]
        if b.at <= g.t then
            table.remove(g.blasts, i)
            local x, y, hits = b.e.x, b.e.y, 0
            for _, other in ipairs(g.enemies) do
                if not other.dead and Near(x, y, other, L.ERUPTION.radius) then
                    hits = hits + 1
                    if other.burnUntil > g.t then Prime(g, other, b.step + 1, b.totem) end
                    Hurt(g, other, b.damage, "pierce", b.totem)
                end
            end
            g.eruptions, g.boom, g.reaction = g.eruptions + 1, math.max(g.boom, hits), math.max(g.reaction, b.step)
            Event(g, { kind = "eruption", x = x, y = y, step = b.step, hits = hits })
        else
            i = i + 1
        end
    end
end

-- ── Totems ───────────────────────────────────────────────────
local ACT = {}

function ACT.water(g, t, s)
    local any
    for _, e in ipairs(g.enemies) do
        if not e.dead and Near(t.x, t.y, e, s.range) then
            any = true
            if not e.def.dry then
                e.slow = e.wetUntil > g.t and math.max(e.slow, s.slow) or s.slow
                e.wetUntil = math.max(e.wetUntil, g.t + s.wet)
            end
            Hurt(g, e, s.damage, nil, t)
        end
    end
    if any then Event(g, { kind = "pulse", x = t.x, y = t.y, r = s.range, totem = "water" }) end
    return any
end

function ACT.air(g, t, s)
    local e = First(g, t.x, t.y, s.range)
    if not e then return false end
    local n = Lightning(g, t.x, t.y, e, s.damage, IsWet(g, e) and s.jumps or 0, s.jumpRange, true, 1, t)
    if n > 0 then g.chains = g.chains + 1 end
    return true
end

function ACT.fire(g, t, s)
    local e = First(g, t.x, t.y, s.range, true) or First(g, t.x, t.y, s.range)
    if not e then return false end
    g.shots[#g.shots + 1] = { x = t.x, y = t.y, px = t.x, py = t.y, tx = e.x, ty = e.y, target = e, totem = t, stats = s }
    return true
end

function ACT.earth(g, t, s)
    local any
    for _, e in ipairs(g.enemies) do
        if not e.dead and Near(t.x, t.y, e, s.range) then
            any = true
            Hurt(g, e, s.damage, "pierce", t)
            if e.burnUntil > g.t then Prime(g, e, 1, t) end
            if not e.dead and g.t >= e.stunFree then
                e.stunUntil = g.t + s.stun * (e.def.boss and 0.4 or 1)
                e.stunFree = e.stunUntil + L.STUN_IMMUNE
                if e.def.heal and e.channel then e.channel, e.wait = nil, e.def.heal.every end
            end
        end
    end
    if any then Event(g, { kind = "pulse", x = t.x, y = t.y, r = s.range, totem = "earth" }) end
    return any
end

local function StepShots(g)
    for i = #g.shots, 1, -1 do
        local s = g.shots[i]
        s.px, s.py = s.x, s.y
        if not s.target.dead and not s.target.gone then s.tx, s.ty = s.target.x, s.target.y end
        local dx, dy = s.tx - s.x, s.ty - s.y
        local dist, step = math.sqrt(dx * dx + dy * dy), L.SHOT_SPEED * L.DT
        if dist <= step then
            table.remove(g.shots, i)
            Event(g, { kind = "burst", x = s.tx, y = s.ty, r = s.stats.splash })
            for _, e in ipairs(g.enemies) do
                if not e.dead and Near(s.tx, s.ty, e, s.stats.splash) then
                    Hurt(g, e, s.stats.damage, "fire", s.totem)
                    Ignite(g, e, s.stats.burn, s.stats.burnTime, s.totem)
                end
            end
        else
            s.x, s.y = s.x + dx / dist * step, s.y + dy / dist * step
        end
    end
end

-- ── Zauber ───────────────────────────────────────────────────
--- Kettenblitz auf den Gegner, der x, y am nächsten ist. Springt auch auf trockene über, nasse trifft er härter.
function L.Cast(g, x, y)
    local C = L.CAST
    if g.cast > 0 or L.IsOver(g) then return false end
    local best, dist
    for _, e in ipairs(g.enemies) do
        local dx, dy = e.x - x, e.y - y
        local dd = dx * dx + dy * dy
        if not e.dead and dd <= C.radius * C.radius and (not dist or dd < dist) then best, dist = e, dd end
    end
    if not best then return false end
    g.cast, g.casts = C.cooldown, g.casts + 1
    Lightning(g, best.x, best.y - 60, best, C.damage + C.perWave * g.wave, C.jumps, C.jumpRange, false, C.wet)
    return true
end

-- ── Wellen ───────────────────────────────────────────────────
--- Gruppen der nächsten Welle, nil nach der letzten.
function L.NextWave(g) return g.waves[g.wave + 1] end

--- Mana-Bonus, wenn die nächste Welle jetzt gerufen wird.
function L.CallBonus(g)
    return g.phase == "build" and g.timer and math.floor(g.timer) * L.CALL_BONUS or 0
end

function L.CallWave(g)
    local wave = L.NextWave(g)
    if g.phase ~= "build" or not wave then return false end
    g.mana = g.mana + L.CallBonus(g)
    g.wave, g.phase, g.timer = g.wave + 1, "wave", nil
    for _, group in ipairs(wave) do
        for i = 1, group[2] do
            local lane = group[3] > 0 and group[3] or g.lanes[(i - 1) % #g.lanes + 1]
            g.spawns[#g.spawns + 1] = { at = g.t + group[5] + (i - 1) * group[4], kind = group[1], lane = lane, hp = wave.hp * (g.def.hard or 1) }
        end
    end
    Event(g, { kind = "wave", value = g.wave })
    return true
end

local function Spawn(g, s)
    local def = L.ENEMY[s.kind]
    local d = s.d or 0
    local x, y = L.At(g.map, s.lane, d)
    local hp = def.hp * s.hp
    g.enemies[#g.enemies + 1] = {
        kind = s.kind, def = def, lane = s.lane, d = d, x = x, y = y, px = x, py = y, hp = hp, max = hp, scale = s.hp,
        slow = 0, wetUntil = 0, burn = 0, burnUntil = 0, stunUntil = 0, stunFree = 0,
        wait = def.heal and def.heal.every * 0.6, calls = 0,       -- channel = Rest der Ankündigung in s
    }
end

local function Reach(g, e)
    e.gone = true
    g.leaked = g.leaked + 1
    if not g.safe then g.portal = math.min(L.PORTAL_MAX, g.portal + e.def.load) end
    Event(g, { kind = "leak", x = e.x, y = e.y, value = e.def.load })
    if g.portal >= L.PORTAL_MAX then
        g.phase = "lost"
        Event(g, { kind = "lost" })
    end
end

--- Heilung und Ruf: erst ankündigen, dann wirken. Gibt true zurück, solange der Gegner dafür steht.
local function Channel(g, e)
    local def, heal = e.def, e.def.heal
    if not def.channel then return false end
    if def.call and not e.arrived and e.d >= L.ENTRANCE then
        e.arrived = true
        Event(g, { kind = "arrive", x = e.x, y = e.y })
    end
    if not e.channel then
        local start
        if heal then
            e.wait = e.wait - L.DT
            start = e.wait <= 0
        else
            start = def.call[e.calls + 1] and e.hp / e.max <= def.call[e.calls + 1]
        end
        if not start then return false end
        e.channel = def.channel
        Event(g, { kind = heal and "chant" or "roar", x = e.x, y = e.y })
        return true
    end
    e.channel = e.channel - L.DT
    if e.channel > 0 then return true end
    e.channel = nil
    if heal then
        e.wait = heal.every
        for _, o in ipairs(g.enemies) do
            if o ~= e and not o.dead and not o.gone and Near(e.x, e.y, o, heal.range) then
                o.hp = math.min(o.max, o.hp + o.max * (o.def.boss and heal.boss or heal.share))
            end
        end
        Event(g, { kind = "heal", x = e.x, y = e.y, r = heal.range })
    else
        e.calls = e.calls + 1
        for i = 1, def.brood do
            g.spawns[#g.spawns + 1] = { at = g.t + i * 0.12, kind = "imp", lane = e.lane, hp = e.scale, d = math.max(0, e.d - 10) }
        end
    end
    return false
end

local function StepEnemies(g)
    local dt = L.DT
    for _, e in ipairs(g.enemies) do
        e.px, e.py = e.x, e.y
        if e.burnUntil > g.t then Hurt(g, e, e.burn * (IsWet(g, e) and L.WET_BURN or 1) * dt, "pierce", e.burnBy) end
        if not e.dead and e.stunUntil <= g.t and not Channel(g, e) then
            e.d = e.d + e.def.speed * (IsWet(g, e) and 1 - e.slow or 1) * dt
            e.x, e.y = L.At(g.map, e.lane, e.d)
            if e.d >= g.map.routes[e.lane].length and g.phase ~= "lost" then Reach(g, e) end
        end
    end
end

local function Sweep(g)
    local n = 0
    for i = 1, #g.enemies do
        local e = g.enemies[i]
        g.enemies[i] = nil
        if not e.dead and not e.gone then n = n + 1 g.enemies[n] = e end
    end
end

--- Ein Takt. Gibt false zurück, sobald die Partie entschieden ist.
function L.Step(g)
    if L.IsOver(g) then return false end
    g.t = g.t + L.DT
    g.cast = math.max(0, g.cast - L.DT)
    if g.timer then
        g.timer = g.timer - L.DT
        if g.timer <= 0 then g.timer = 0 L.CallWave(g) end
    end
    for i = #g.spawns, 1, -1 do
        if g.spawns[i].at <= g.t then Spawn(g, table.remove(g.spawns, i)) end
    end
    StepEnemies(g)
    Sweep(g)                                                       -- wer am Riss ist, zählt nicht auch noch als besiegt
    for _, t in ipairs(g.totems) do
        t.wait = t.wait - L.DT
        if t.wait <= 0 then
            local s = L.TOTEM[t.kind][t.level]
            t.wait = ACT[t.kind](g, t, s) and s.every or 0          -- ohne Ziel bleibt das Totem bereit
        end
    end
    StepShots(g)
    StepBlasts(g)
    Sweep(g)
    if g.phase == "wave" and #g.enemies == 0 and #g.spawns == 0 then
        if g.wave == #g.waves then
            g.phase = "won"
            Event(g, { kind = "won" })
        else
            local bonus = L.WAVE_BONUS[1] + L.WAVE_BONUS[2] * g.wave
            g.phase, g.timer, g.mana = "build", L.BUILD_TIME, g.mana + bonus
            Event(g, { kind = "cleared", value = g.wave, mana = bonus })
        end
    end
    return not L.IsOver(g)
end

-- ── Unterbrechung und Ergebnis ──────────────────────────────
local COUNTERS = { "wave", "mana", "portal", "kills", "leaked", "chains", "eruptions", "casts", "boom", "reaction" }

local function Int(v, lo, hi) return type(v) == "number" and v == math.floor(v) and v >= lo and v <= hi end

--- Stand zwischen zwei Wellen, nur Zahlen und Namen. Während einer Welle gibt es keinen.
function L.Snapshot(g)
    if g.phase ~= "build" then return nil end
    local s = { version = D.VERSION, level = g.level, t = g.t, cast = g.cast, totems = {} }
    for _, key in ipairs(COUNTERS) do s[key] = g[key] end
    for i, t in ipairs(g.totems) do
        s.totems[i] = { kind = t.kind, level = t.level, c = t.c, r = t.r, damage = math.floor(t.damage + 0.5) }
    end
    return s
end

--- Partie aus einem Stand; nil, wenn er nicht (mehr) zum Level passt. Die nächste Welle wartet auf den Spieler.
function L.Restore(s)
    local def = type(s) == "table" and D.LEVELS[s.level]
    if not def or s.version ~= D.VERSION or type(s.totems) ~= "table" then return nil end
    for _, key in ipairs(COUNTERS) do if not Int(s[key], 0, 1000000) then return nil end end
    if s.wave >= #def.waves or s.portal >= L.PORTAL_MAX or type(s.t) ~= "number" or not (s.t >= 0 and s.t < 1e6)
        or type(s.cast) ~= "number" or not (s.cast >= 0 and s.cast <= L.CAST.cooldown) then return nil end
    local g = L.New(s.level)
    g.t, g.cast = s.t, s.cast
    for _, key in ipairs(COUNTERS) do g[key] = s[key] end
    for _, saved in ipairs(s.totems) do
        if type(saved) ~= "table" or not L.TOTEM[saved.kind] or not L.Allowed(g, saved.kind) or not Int(saved.level, 1, #L.TOTEM[saved.kind])
            or not Int(saved.c, 1, L.COLS) or not Int(saved.r, 1, L.ROWS) or not L.CanPlace(g, saved.c, saved.r)
            or not Int(saved.damage, 0, 1000000000) then return nil end
        local t = Put(g, saved.kind, saved.c, saved.r)
        t.damage = saved.damage
        for n = 2, saved.level do t.level, t.spent = n, t.spent + L.TOTEM[t.kind][n].cost end
    end
    return g
end

--- Zählt diese Niederlage als gespielt? Erst ab der Hälfte der Wellen, damit sich schnelles Verlieren nicht lohnt.
function L.CountsAsPlayed(level, wave) return wave * 2 >= #D.LEVELS[level].waves end

--- Gegner eines Levels: alle aus den Wellen und dazu höchstens so viele gerufene.
function L.EnemyCount(level)
    local sum, called = 0, 0
    for _, wave in ipairs(D.LEVELS[level].waves) do
        for _, group in ipairs(wave) do
            local def = L.ENEMY[group[1]]
            sum = sum + group[2]
            if def.call then called = called + group[2] * #def.call * def.brood end
        end
    end
    return sum, called
end

--- Ist dieses Ergebnis möglich? (Ergebnisvertrag in Results.lua)
function L.ValidResult(data)
    local tf, st = data.tf, data.stats
    if type(tf) ~= "table" or type(st) ~= "table" or not Int(tf.level, 1, D.COUNT) then return false end
    local waves, sum, called = #D.LEVELS[tf.level].waves, L.EnemyCount(tf.level)
    for _, key in ipairs({ "eruptions", "chains" }) do if not Int(st[key], 0, 100000) then return false end end
    if not Int(tf.wave, 1, waves) or not Int(tf.portal, 0, L.PORTAL_MAX) or not Int(tf.leaked, 0, sum + called) or not Int(tf.seconds, 1, 100000)
        or not Int(st.kills, 0, sum + called - tf.leaked) or not Int(st.boom, 0, sum + called) then return false end
    if (tf.portal == 0) ~= (tf.leaked == 0) or (st.eruptions == 0 and st.boom > 0) then return false end
    if data.result == "WIN" then
        return tf.wave == waves and tf.portal < L.PORTAL_MAX and tf.stars == L.Stars(tf.portal) and st.kills + tf.leaked >= sum
    end
    return data.result == "LOSS" and tf.portal == L.PORTAL_MAX and tf.stars == 0 and L.CountsAsPlayed(tf.level, tf.wave)
end

-- ── Testhilfen (Dev-Addon) ─────────────────────────────────────
--- Mana, das eine Welle einbringt, wenn alle Gegner fallen.
function L.WaveMana(g, n)
    local sum = L.WAVE_BONUS[1] + L.WAVE_BONUS[2] * n
    for _, group in ipairs(g.waves[n]) do sum = sum + L.ENEMY[group[1]].mana * group[2] end
    return sum
end

--- Feld leeren und vor Welle n warten. Beim Sprung nach vorn gibt es das Mana der übersprungenen Wellen.
function L.JumpTo(g, n)
    if L.IsOver(g) or not g.waves[n] then return false end
    for i = g.wave + (g.phase == "wave" and 0 or 1), n - 1 do g.mana = g.mana + L.WaveMana(g, math.max(1, i)) end
    g.enemies, g.spawns, g.shots, g.blasts = {}, {}, {}, {}
    g.wave, g.phase, g.timer = n - 1, "build", nil
    return true
end

function L.MaxAll(g)
    for _, t in ipairs(g.totems) do t.level = #L.TOTEM[t.kind] end
end

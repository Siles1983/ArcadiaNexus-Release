local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Pattern Engine (Phase 1a)
    Games/ArgusFinalAssault/Sim/Patterns.lua

    Umsetzungsvertrag §7.3. Muster werden beim Laden EINMAL je Schwierigkeit zu einem zeitlich sortierten
    Ereignisprogramm kompiliert (Wiederholungen ausgerollt, Schwierigkeitsfaktoren eingerechnet, Varianten
    aufgelöst). Zur Laufzeit läuft ein Emitter (gepoolt) mit Cursor über das Programm – keine Tabellen im Takt.

    Ein Programmschritt („shot“) ist eine Salve zum Zeitpunkt t:
        mode  1 single, 2 fan, 3 ring, 4 multi (parallel), 5 wall
        n, arc (rad), spacing, ang (rad, Grundrichtung), aimed (Ziel = Spielerposition beim Auslösen),
        spd (WE/s, bereits mit Faktor), def (Bullets-Eintrag), beh (kompiliertes Verhalten), gaps (Wand).
    Winkel: Daten in Grad, 0 = nach oben, im Uhrzeigersinn; intern Bogenmaß, Richtung = (sin a, cos a).

    Fairness (GDD §9.3): kein Projektil näher als spawnMinDist am Spieler (übersprungen, gezählt in fairSkips);
    Geschwindigkeit höchstens maxBulletSpeed (Validator lehnt höhere Daten ab, die Laufzeit klemmt zusätzlich).
]]

local Pat = {}
ArcadiaNexus.AFA_Patterns = Pat

local rad, floor, atan2, sin, cos, pi = math.rad, math.floor, math.atan2, math.sin, math.cos, math.pi
local TWO_PI = 2 * pi

local MODE = { single = 1, fan = 2, ring = 3, multi = 4, wall = 5, aimed = 1, spiral = 3, doubleSpiral = 3,
               turret = 3 }
Pat.MODE = MODE

local BEH = { linear = 1, accel = 2, curve = 3, wave = 4, homing = 5, stopAim = 6, split = 7 }
Pat.BEH = BEH

local function Pick(v, diff)
    if type(v) == "table" then return v[diff] end
    return v
end

local function IsFixed(p, key)
    if not p.fixed then return false end
    for _, k in ipairs(p.fixed) do if k == key then return true end end
    return false
end

local function Count(p, key, diff, f)
    local n = Pick(p[key], diff) or 1
    if IsFixed(p, key) then return n end
    n = floor(n * f.count + 0.5)
    if n < 1 then n = 1 end
    return n
end

local function Interval(p, v, diff, f)
    v = Pick(v, diff) or 0
    if IsFixed(p, "interval") then return v end
    return v * f.interval
end

local function Speed(p, v, diff, f, rules)
    v = Pick(v, diff) or 0
    if not IsFixed(p, "speed") then v = v * f.speed end
    if v > rules.maxBulletSpeed then v = rules.maxBulletSpeed end
    return v
end

local Compile -- forward

local function CompileBehavior(b, data, diff, f, rules, cache, depth)
    if not b then return nil end
    local code = BEH[b.kind]
    if not code then error("AFA pattern: unbekanntes Verhalten " .. tostring(b.kind)) end
    local out = { code = code }
    if code == 2 then
        out.a1 = Pick(b.accel, diff) or 0
        out.a2 = b.maxSpeed and Speed({}, b.maxSpeed, diff, f, rules) or rules.maxBulletSpeed
        out.a3 = b.minSpeed and Speed({}, b.minSpeed, diff, f, rules) or 0
    elseif code == 3 then
        out.a1 = rad(Pick(b.turn, diff) or 0)
    elseif code == 4 then
        out.a1, out.a2 = Pick(b.amp, diff) or 0, Pick(b.freq, diff) or 0
    elseif code == 5 then
        out.a1, out.a2 = rad(Pick(b.turn, diff) or 0), Pick(b.dur, diff) or 0
    elseif code == 6 then
        out.a1, out.a2 = Pick(b.stopAt, diff) or 0, Pick(b.wait, diff) or 0
        out.a3 = Speed({}, b.speed2, diff, f, rules)
    elseif code == 7 then
        out.a1 = Pick(b.at, diff) or 1
        out.sub = Compile(b.pattern, data, diff, rules, cache, depth + 1)
    end
    return out
end

local function Push(list, shot) list[#list + 1] = shot end

local function Shot(t, mode, p, def, spd, beh, extra)
    local s = { t = t, mode = mode, def = def, spd = spd, beh = beh, n = 1, arc = 0, spacing = 0,
                ang = rad(p.angle or 180), aimed = p.aimed and true or false, jitter = rad(p.jitter or 0) }
    if extra then for k, v in pairs(extra) do s[k] = v end end
    return s
end

local function SortByTime(list)
    -- stabil: bei gleicher Zeit bleibt die Reihenfolge der Daten (Determinismus)
    for i = 1, #list do list[i]._o = i end
    table.sort(list, function(a, b)
        if a.t ~= b.t then return a.t < b.t end
        return a._o < b._o
    end)
    for i = 1, #list do list[i]._o = nil end
end

local function Shift(list, dt, dang)
    local out = {}
    for i = 1, #list do
        local s, c = list[i], {}
        for k, v in pairs(s) do c[k] = v end
        c.t = s.t + dt
        if dang ~= 0 and not c.aimed then c.ang = c.ang + dang end
        out[i] = c
    end
    return out
end

--- Kompiliert das Muster id für diff. Ergebnis: { shots = {…}, dur = Sekunden, id = id }.
Compile = function(id, data, diff, rules, cache, depth)
    depth = depth or 0
    if depth > 8 then error("AFA pattern: Verschachtelung zu tief bei " .. tostring(id)) end
    local key = id .. "@" .. diff
    if cache[key] then return cache[key] end
    local p = data.Patterns[id]
    if not p then error("AFA pattern: unbekanntes Muster " .. tostring(id)) end
    if p.variants and p.variants[diff] then
        local v = Compile(p.variants[diff], data, diff, rules, cache, depth + 1)
        cache[key] = v
        return v
    end
    local f = data.Difficulty[diff]
    local shots = {}
    local kind = p.kind
    if kind == "seq" then
        local t = 0
        for _, step in ipairs(p.steps) do
            if step.wait then
                t = t + Interval(p, step.wait, diff, f)
            else
                local sub = Compile(step.pattern, data, diff, rules, cache, depth + 1)
                for _, s in ipairs(Shift(sub.shots, t, 0)) do Push(shots, s) end
                t = t + sub.dur
            end
        end
    elseif kind == "par" then
        for _, part in ipairs(p.parts) do
            local sub = Compile(part, data, diff, rules, cache, depth + 1)
            for _, s in ipairs(Shift(sub.shots, 0, 0)) do Push(shots, s) end
        end
    else
        local def = data.Bullets[p.bullet]
        if not def then error("AFA pattern: unbekanntes Projektil " .. tostring(p.bullet) .. " in " .. id) end
        local spd = Speed(p, p.speed, diff, f, rules)
        local beh = CompileBehavior(p.behavior, data, diff, f, rules, cache, depth)
        if kind == "single" then
            Push(shots, Shot(0, 1, p, def, spd, beh))
        elseif kind == "fan" then
            Push(shots, Shot(0, 2, p, def, spd, beh, { n = Count(p, "count", diff, f), arc = rad(Pick(p.arc, diff) or 0) }))
        elseif kind == "ring" then
            Push(shots, Shot(0, 3, p, def, spd, beh, { n = Count(p, "count", diff, f), ang = rad(p.angle or 0) }))
        elseif kind == "multi" then
            Push(shots, Shot(0, 4, p, def, spd, beh, { n = Count(p, "count", diff, f), spacing = Pick(p.spacing, diff) or 16 }))
        elseif kind == "wall" then
            local gaps = {}
            for i, g in ipairs(p.gaps or {}) do
                local w = Pick(g.width, diff) or 0
                if w < f.wallGapMin then w = f.wallGapMin end                -- Fairness: Mindestlücke je Schwierigkeit
                gaps[i] = { pos = Pick(g.pos, diff) or 0, width = w }
            end
            Push(shots, Shot(0, 5, p, def, spd, beh, { spacing = Pick(p.spacing, diff) or 24, gaps = gaps }))
        elseif kind == "aimed" then
            local n, iv = Count(p, "count", diff, f), Interval(p, p.interval, diff, f)
            for i = 0, n - 1 do Push(shots, Shot(i * iv, 1, p, def, spd, beh, { aimed = true })) end
        elseif kind == "spiral" or kind == "doubleSpiral" then
            local arms, step = Pick(p.arms, diff) or 1, rad(Pick(p.step, diff) or 10)
            local iv, nShots = Interval(p, p.interval, diff, f), Count(p, "shots", diff, f)
            for i = 0, nShots - 1 do
                local a = rad(p.angle or 0) + i * step
                Push(shots, Shot(i * iv, 3, p, def, spd, beh, { n = arms, ang = a, aimed = false }))
                if kind == "doubleSpiral" then
                    Push(shots, Shot(i * iv, 3, p, def, spd, beh, { n = arms, ang = -a, aimed = false }))
                end
            end
        elseif kind == "turret" then
            local iv, nShots = Interval(p, p.interval, diff, f), Count(p, "shots", diff, f)
            local a0, w = rad(Pick(p.angleStart, diff) or 180), rad(Pick(p.rotSpeed, diff) or 0)
            local n = Pick(p.count, diff) or 1
            for i = 0, nShots - 1 do
                Push(shots, Shot(i * iv, n > 1 and 3 or 1, p, def, spd, beh, { n = n, ang = a0 + w * i * iv, aimed = false }))
            end
        else
            error("AFA pattern: unbekannte Art " .. tostring(kind) .. " in " .. id)
        end
    end
    -- Wiederholungen
    local rep = Pick(p.rep, diff) or 1
    if rep > 1 then
        local every = Interval(p, p.every, diff, f)
        local rot = rad(Pick(p.rotate, diff) or 0)
        local base = shots
        shots = {}
        for r = 0, rep - 1 do
            for _, s in ipairs(Shift(base, r * every, r * rot)) do Push(shots, s) end
        end
    end
    SortByTime(shots)
    local dur = 0
    for _, s in ipairs(shots) do if s.t > dur then dur = s.t end end
    local prog = { id = id, shots = shots, dur = dur }
    cache[key] = prog
    return prog
end

--- Alle Muster für eine Schwierigkeit kompilieren. Rückgabe: { [id] = prog }.
function Pat.CompileAll(data, diff)
    local cache, out = {}, {}
    for id in pairs(data.Patterns) do
        out[id] = Compile(id, data, diff, data.Rules, cache, 0)
    end
    return out
end
Pat.Compile = function(id, data, diff, cache) return Compile(id, data, diff, data.Rules, cache or {}, 0) end

--- Anzahl Projektile, die ein Programm höchstens erzeugt (für Budgetprüfung im Validator; Wand: Feldbreite).
function Pat.BulletCount(prog, fieldW)
    local n = 0
    for _, s in ipairs(prog.shots) do
        local k = s.n
        if s.mode == 5 then
            k = floor(fieldW / s.spacing) + 1
        end
        if s.beh and s.beh.code == 7 and s.beh.sub then
            k = k + k * Pat.BulletCount(s.beh.sub, fieldW)
        end
        n = n + k
    end
    return n
end

------------------------------------------------------------------------------------------------------------------
-- Laufzeit: Emitter
------------------------------------------------------------------------------------------------------------------

local function MakeEmitter() return {} end
local function ResetEmitter(e)
    e.prog, e.cursor, e.age = nil, 1, 0
    e.x, e.y, e.ox, e.oy = 0, 0, 0, 0
    e.owner, e.ownerGen, e.ownerSalvo, e.seg, e.dang = nil, 0, 0, 0, 0
end

function Pat.NewEmitterPool(capacity)
    return ArcadiaNexus.AFA_Pool.New(capacity, MakeEmitter, ResetEmitter)
end

--- Neuen Emitter starten. owner (optional): Gegner, dessen Position + (ox, oy) der Ursprung ist; stirbt der Besitzer
--- (owner.gen ändert sich), endet der Emitter. Sonst fester Ursprung (x, y). dang: zusätzlicher Winkel (Bogenmaß).
--- ctx (optional): Salven mit t = 0 sofort auslösen (kein Schritt Verzug; nötig, wenn der Besitzer gleich vergeht).
local Fire -- forward
function Pat.Start(epool, prog, x, y, owner, ox, oy, seg, dang, ctx)
    local e = epool:Acquire()
    if not e then return nil end
    e.prog, e.x, e.y = prog, x, y
    e.owner, e.ox, e.oy = owner, ox or 0, oy or 0
    e.ownerGen = owner and owner.gen or 0
    e.ownerSalvo = owner and owner.salvo or 0      -- relocate (7.3): laufende Salven enden beim Ausblenden
    e.seg, e.dang = seg or 0, dang or 0
    if ctx then
        local shots, c = prog.shots, 1
        while c <= #shots and shots[c].t <= 1e-9 do
            Fire(ctx, shots[c], x, y, e.seg, e.dang)
            c = c + 1
        end
        e.cursor = c
    end
    return e
end

--- Eine Salve ausführen. ctx: { bullets = Pool, tx, ty (Spielerposition), rules, stats, spawn, rng }.
Fire = function(ctx, s, x, y, seg, dang)
    local rules = ctx.rules
    local tx, ty = ctx.tx, ctx.ty
    local base = s.ang + (dang or 0)
    if s.aimed then base = atan2(tx - x, ty - y) end
    if s.jitter > 0 then base = base + (ctx.rng:Float() * 2 - 1) * s.jitter end     -- deterministischer Zufall
    local minD2 = rules.spawnMinDist * rules.spawnMinDist
    local stats = ctx.stats
    local Spawn = ctx.spawn
    local mode, n = s.mode, s.n
    local function One(px, py, a)
        local dx, dy = px - tx, py - ty
        if dx * dx + dy * dy < minD2 then
            stats.fairSkips = stats.fairSkips + 1
            return
        end
        local o = Spawn(ctx.bullets, s.def, px, py, a, s.spd, s.beh, 0, seg)
        if o then stats.spawned = stats.spawned + 1 else stats.refusedBullets = stats.refusedBullets + 1 end
    end
    if mode == 1 then
        One(x, y, base)
    elseif mode == 2 then
        if n == 1 then One(x, y, base) else
            local step = s.arc / (n - 1)
            local a0 = base - s.arc / 2
            for i = 0, n - 1 do One(x, y, a0 + i * step) end
        end
    elseif mode == 3 then
        local step = TWO_PI / n
        for i = 0, n - 1 do One(x, y, base + i * step) end
    elseif mode == 4 then
        -- parallele Reihe quer zur Flugrichtung
        local px, py = cos(base), -sin(base)
        local off0 = -(n - 1) * s.spacing / 2
        for i = 0, n - 1 do
            local o = off0 + i * s.spacing
            One(x + px * o, y + py * o, base)
        end
    elseif mode == 5 then
        local W = rules.fieldW
        local sp = s.spacing
        local cx = sp / 2
        while cx <= W do
            local blocked = false
            for _, g in ipairs(s.gaps) do
                if cx > g.pos - g.width / 2 and cx < g.pos + g.width / 2 then blocked = true break end
            end
            if not blocked then One(cx, y, base) end
            cx = cx + sp
        end
    end
end
Pat.Fire = Fire

--- Alle Emitter einen Schritt weiterführen. Rückgabe: Anzahl beendeter Emitter.
function Pat.Update(epool, dt, ctx)
    local active = epool.active
    local ended = 0
    local i = epool.n
    while i >= 1 do
        local e = active[i]
        local alive = true
        local owner = e.owner
        if owner then
            if owner.gen ~= e.ownerGen or not owner.alive or (owner.salvo or 0) ~= e.ownerSalvo then
                alive = false
            else
                e.x, e.y = owner.x + e.ox, owner.y + e.oy
            end
        end
        if alive then
            e.age = e.age + dt
            local shots = e.prog.shots
            local c = e.cursor
            while c <= #shots and shots[c].t <= e.age + 1e-9 do
                Fire(ctx, shots[c], e.x, e.y, e.seg, e.dang)
                c = c + 1
            end
            e.cursor = c
            if c > #shots then alive = false end
        end
        if not alive then
            epool:ReleaseAt(i)
            ended = ended + 1
        end
        i = i - 1
    end
    return ended
end

--- Teilung: das Teilungsprojektil startet sein Unterprogramm an seiner Position (ohne Besitzer).
function Pat.SplitHandler(epool, ctx)
    return function(o)
        if o.sub then
            if not Pat.Start(epool, o.sub, o.x, o.y, nil, 0, 0, o.seg, 0, ctx) then
                ctx.stats.refusedEmitters = ctx.stats.refusedEmitters + 1
            end
        end
    end
end

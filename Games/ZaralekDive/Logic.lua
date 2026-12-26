local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ZaralekDive/Logic.lua
-- Flugkern und Höhlengenerator, ohne UI und ohne WoW-API. Maße in Pixeln des Spielfelds, y wächst nach unten.
-- Die Höhle entsteht aus einer Fluglinie, deren Steigung und Krümmung der Drache immer fliegen kann; Wände und Zapfen
-- werden darum herum gebaut und lassen um die Linie stets `clear` frei. Getroffen wird genau das, was gezeichnet wird.

local L = {}
ArcadiaNexus.ZD_Logic = L

L.RULE_VERSION = 1
L.MIN_REWARD_M = 300       -- kürzere Flüge zählen nur für die Bestenliste (E-ZD6)
L.EARLY_M = 20             -- Absturz bis hier: geheimer Erfolg „Vorführeffekt“
L.DT = 1 / 60              -- fester Takt
L.COL = 20                 -- Abstand der Höhlenstützstellen
L.PX_PER_M = 10            -- 10 px = 1 m

-- Flug. Halten = steigen, loslassen = sinken. Steiles Sinken bringt Schwung (mit dem Quadrat), Steigen kostet ihn.
L.F = {
    lift = -620, gravity = 560, vyUp = -200, vyDown = 240,
    baseFrom = 180, baseTo = 290,          -- Grundtempo (px/s), steigt mit der Strecke
    boost = 170,                           -- höchstens so viel Schwung obendrauf
    gain = 190, loss = 42, drag = 0.22,    -- px/s je Sekunde bei vollem Sinken/Steigen, Abklingen je Sekunde
    radius = 10,
}
-- Höhle: von … bis … über `full` Meter
L.C = {
    full = 2000, start = 28,               -- volle Schwierigkeit (m), gerade Startstrecke (Stützstellen)
    half = { 145, 84 }, clear = { 92, 44 }, gap = { 32, 14 },      -- halbe Höhe, Freiraum, Abstand der Zapfen
    slopeUp = 0.28, slopeDown = 0.36, curve = 0.0020,
}
L.MULT_AT = { 0, 0.30, 0.65 }              -- Anteil am vollen Schwung je Stufe
L.MULT = { 1, 2, 5 }                       -- Punktefaktor je Stufe (E-ZD2)
L.CRYSTAL = { points = 50, radius = 26, push = 12 }
L.ZONE_M = 600                             -- alle 600 m eine andere Zone
L.ZONES = 5
-- Gefahr je Zone (GDD §5); ab der zweiten Runde kommt die der vorigen Zone dazu. Nie näher als `apart` Stützstellen.
L.ZONE_HAZARD = { false, "stalactite", "lava", "beam", "flame" }
-- Ablauf hängt nur an der Entfernung zum Drachen (px): ab `warn` Ankündigung, von `from` bis `to` Bewegung, danach steht
-- die Gefahr fertig da. 450 px sind auch bei Höchsttempo (460 px/s) fast eine Sekunde Vorlauf.
L.H = {
    chance = 0.75, apart = 24, warn = 450, from = 290, to = 130,
    w = { stalactite = 34, lava = 30, flame = 36 },       -- halbe Breite am Fuß
    pair = 6,                                             -- zweite Schattenflamme, Stützstellen später
    beamW = 46, beamH = 14, beamGap = 78,                 -- halbe Länge, Dicke, Durchflug auf der engen Seite
}
local F, C, H = L.F, L.C, L.H

-- ── Zufall: Lehmer/Park–Miller ──
local MOD, MUL = 2147483647, 48271
local function Unit(h)
    h.rng = (h.rng * MUL) % MOD
    return (h.rng - 1) / (MOD - 1)
end
local function Lerp(a, b, t) return a + (b - a) * t end

--- Runde (0 = erste) und Zone nach `m` Metern Höhle.
function L.ZoneAt(m)
    local n = math.floor(math.max(0, m) / L.ZONE_M)
    return n % L.ZONES + 1, math.floor(n / L.ZONES)
end

--- Schwierigkeit 0…1 an einer Stelle der Höhle (x in px ab Höhlenanfang, Startzone eingerechnet).
function L.Difficulty(x) return math.max(0, math.min(1, x / L.PX_PER_M / C.full)) end

-- ── Höhle ──
--- Nächster Bogen der Fluglinie: weiche S-Kurve, Höhenunterschied durch Steigung und Krümmung begrenzt.
local function NextArc(cave)
    local a = cave.arc
    local n = 8 + math.floor(Unit(cave) * 16)
    local len = n * L.COL
    local down = Unit(cave) < (a.delta > 0 and 0.35 or 0.70)        -- meist im Wechsel, insgesamt geht es abwärts
    local slope = down and C.slopeDown or C.slopeUp
    local most = math.min(slope * len * 2 / math.pi, C.curve * 2 * len * len / (math.pi * math.pi))
    local delta = most * (0.45 + 0.55 * Unit(cave)) * (down and 1 or -1)
    cave.arc = { from = a.from + a.n, n = n, y = a.y + a.delta, delta = delta }
end

--- Wandabstand: alle fünf Stützstellen ein neuer Zufallswert, dazwischen linear.
local function Wall(cave, side, i, half)
    local w = cave.walls[side]
    if i >= w.to then w.a, w.b, w.to = w.b, 0.82 + Unit(cave) * 0.42, i + 5 end
    return half * Lerp(w.b, w.a, (w.to - i) / 5)
end

local SPIKE = { [0] = 1, 0.62, 0.22 }      -- Form eines Zapfens über fünf Stützstellen

--- Freiraum je Seite der Fluglinie an Stützstelle i.
local function ClearAt(cave, i) return Lerp(C.clear[1], C.clear[2], L.Difficulty(i * L.COL + cave.off)) end

--- Welche Gefahr an Stützstelle `at` steht (oder nil: normaler Zapfen). Verbraucht immer gleich viele Zufallszahlen.
local function PickHazard(cave, at)
    local u, v = Unit(cave), Unit(cave)
    local zone, lap = L.ZoneAt((at * L.COL + cave.off) / L.PX_PER_M)
    local kind = L.ZONE_HAZARD[zone]
    if lap > 0 and v < 0.5 or not kind and lap > 0 then kind = L.ZONE_HAZARD[(zone - 2) % L.ZONES + 1] or kind end
    if not kind or u > H.chance or at < cave.lastHazard + H.apart then return nil end
    return kind
end

--- Fertige Form einer Gefahr; die Fluglinie behält ringsum ihren Freiraum. up = kommt von der Decke.
local function BuildHazard(cave, p)
    local edge, base, n = nil, nil, p.kind == "beam" and 3 or 2
    local sign = p.up and -1 or 1
    for i = p.at - n, p.at + n do
        local c = cave.cols[i]
        local e, b = sign * c.line + ClearAt(cave, i), sign * (p.up and c.top or c.bot)
        edge, base = math.max(edge or e, e), math.max(base or b, b)
    end
    local h = { kind = p.kind, at = p.at, x = p.at * L.COL, up = p.up }
    if p.kind == "beam" then
        local a, b = sign * edge, sign * (edge + H.beamH)
        h.w, h.y0, h.y1 = H.beamW, math.min(a, b), math.max(a, b)
        local c = cave.cols[p.at]                        -- Belohnung auf der engen Seite
        cave.crystals[#cave.crystals + 1] = { x = h.x, y = (b + (p.up and c.top or c.bot)) / 2 }
    else
        h.w, h.tip, h.base = H.w[p.kind], sign * edge, sign * (base + 6)
        if sign * (h.base - h.tip) < 12 then return end  -- kein Platz: die Wand steht schon dort
    end
    cave.hazards[#cave.hazards + 1] = h
end

--- Ausbuchtung am Balken, k Stützstellen hinter (vor) ihm: voll auf ±3, danach weich auslaufend.
local function Bulge(k)
    return math.max(0, math.min(1, k < 0 and 1 + (k + 3) / 6 or 1 - (k - 3) / 13))
end

local function AddColumn(cave)
    local i = #cave.cols + 1
    while i >= cave.arc.from + cave.arc.n do NextArc(cave) end
    local a, d = cave.arc, L.Difficulty(i * L.COL + cave.off)
    local line = a.y + a.delta * (1 - math.cos(math.pi * (i - a.from) / a.n)) / 2
    local half, clear = Lerp(C.half[1], C.half[2], d), Lerp(C.clear[1], C.clear[2], d)
    local top, bot = line - Wall(cave, "top", i, half), line + Wall(cave, "bot", i, half)
    local s = cave.spike
    if i > s.last + 2 then
        local gap = math.floor(Lerp(C.gap[1], C.gap[2], d) * (0.8 + Unit(cave) * 0.5))
        local crystalAt = s.last + math.floor(gap / 2)
        s = { at = s.last + gap, up = Unit(cave) < 0.5, both = Unit(cave) < d * 0.35, crystalAt = crystalAt,
              crystalUp = Unit(cave) < 0.5 }
        s.last, s.kind = s.at, PickHazard(cave, s.at)
        if s.kind then
            cave.lastHazard = s.at
            -- Ein Stalaktit hängt an der Decke, trifft aber den Boden; Lava kommt immer von unten.
            local up = s.up and s.kind ~= "stalactite" and s.kind ~= "lava"
            cave.pending[#cave.pending + 1] = { kind = s.kind, at = s.at, up = up }
            s.up = up
            if s.kind == "beam" then s.last = s.at + 13 end
            if s.kind == "flame" then
                s.last = s.at + H.pair
                cave.pending[#cave.pending + 1] = { kind = s.kind, at = s.last, up = not up }
            end
        end
        cave.spike = s
    end
    local w = SPIKE[math.abs(i - s.at)]
    if s.kind == "beam" then
        local k = Bulge(i - s.at)
        local room = clear + 22 + H.beamH + H.beamGap
        if s.up then top = math.min(top, Lerp(top, line - room, k)) else bot = math.max(bot, Lerp(bot, line + room, k)) end
    elseif w and not s.kind then
        if s.up or s.both then top = math.max(top, Lerp(top, line - clear, w)) end
        if not s.up or s.both then bot = math.min(bot, Lerp(bot, line + clear, w)) end
    end
    cave.cols[i] = { top = top, bot = bot, line = line }
    if i == s.crystalAt then
        cave.crystals[#cave.crystals + 1] = { x = i * L.COL, y = s.crystalUp and top + 30 or bot - 30 }
    end
    local p = cave.pending[1]
    if p and i >= p.at + 4 then table.remove(cave.pending, 1); BuildHazard(cave, p) end
end

local function EnsureCave(cave, x)
    local n = math.ceil(x / L.COL) + 1
    while #cave.cols < n do AddColumn(cave) end
end

--- Wert der Höhle an der Stelle x (linear zwischen den Stützstellen). key = "top" | "bot" | "line"
function L.At(run, key, x)
    local f = math.max(1, x / L.COL)
    local i = math.floor(f)
    EnsureCave(run.cave, (i + 1) * L.COL)
    local a, b = run.cave.cols[i], run.cave.cols[i + 1]
    return Lerp(a[key], b[key], f - i)
end

--- Stützstelle i (für die Darstellung).
function L.Column(run, i)
    i = math.max(1, i)
    EnsureCave(run.cave, i * L.COL)
    return run.cave.cols[i]
end

--- Decke und Boden an der Stelle x einschließlich der fertig stehenden Gefahren (ohne Balken).
function L.Limits(run, x)
    local top, bot, by = L.At(run, "top", x), L.At(run, "bot", x), nil
    local list = run.cave.hazards
    for n = run.firstHazard, #list do
        local h = list[n]
        if h.x - x > 60 then break end
        local near = h.tip and 1 - math.abs(x - h.x) / h.w or 0
        if near > 0 then
            local y = Lerp(h.base, h.tip, near)
            if h.up and y > top then top, by = y, h.kind elseif not h.up and y < bot then bot, by = y, h.kind end
        end
    end
    return top, bot, by
end

--- Zustand einer Gefahr aus ihrer Entfernung: "idle" | "warn" | "move" | "set", dazu Fortschritt 0…1.
function L.HazardPhase(run, h)
    local d = h.x - run.x
    if d > H.warn then return "idle", 0 end
    if d > H.from then return "warn", (H.warn - d) / (H.warn - H.from) end
    if d > H.to then return "move", (H.from - d) / (H.from - H.to) end
    return "set", 1
end

local function HitBeam(run)
    local list = run.cave.hazards
    for n = run.firstHazard, #list do
        local h = list[n]
        if h.x - run.x > 80 then return false end
        if h.y0 then
            local dx = math.max(0, math.abs(run.x - h.x) - h.w)
            local dy = math.max(0, h.y0 - run.y, run.y - h.y1)
            if dx * dx + dy * dy < F.radius * F.radius then return true end
        end
    end
    return false
end

-- ── Lauf ──
--- startM = Höhle beginnt, als wären schon so viele Meter geflogen (Dev-Addon: Startzone). Punkte zählen ab 0.
function L.NewRun(seed, startM)
    seed = math.floor(tonumber(seed) or 1) % MOD
    if seed <= 0 then seed = 1 end
    local cave = {
        rng = seed, cols = {}, crystals = {}, hazards = {}, pending = {}, lastHazard = 0,
        off = (startM or 0) * L.PX_PER_M,
        arc = { from = 1, n = C.start, y = 0, delta = 0 },
        walls = { top = { a = 1, b = 1, to = 0 }, bot = { a = 1, b = 1, to = 0 } },
        spike = { at = C.start, last = C.start, up = true, both = false, crystalAt = 0 },
    }
    for _ = 1, 5 do Unit(cave) end                     -- benachbarte Seeds auseinanderziehen
    local x = 3 * L.COL
    return {
        seed = seed, cave = cave, x = x, y = 0, vy = 0, px = x, py = 0, x0 = x,
        boost = 0, speed = F.baseFrom, score = 0, crystals = 0, mult = 1, zone = L.ZoneAt(startM or 0),
        dive = 0, bestDive = 0, firstHazard = 1,         -- Strecke am Stück in der höchsten Stufe (m)
        tick = 0, t = 0, dead = false, nextCrystal = 1, events = {},
    }
end

local function Event(run, kind, value) run.events[#run.events + 1] = { kind = kind, value = value } end

function L.Meters(run) return (run.x - run.x0) / L.PX_PER_M end

--- Ein Takt. hold = Taste gehalten. Gibt false zurück, wenn der Lauf vorbei ist.
function L.Step(run, hold)
    if run.dead then return false end
    local dt = L.DT
    run.tick, run.t = run.tick + 1, run.t + dt
    run.px, run.py = run.x, run.y
    run.vy = math.max(F.vyUp, math.min(F.vyDown, run.vy + (hold and F.lift or F.gravity) * dt))

    local b = run.boost
    if run.vy > 0 then b = b + F.gain * (run.vy / F.vyDown) ^ 2 * dt
    else b = b - F.loss * (run.vy / F.vyUp) * dt end
    run.boost = math.max(0, math.min(F.boost, b - b * F.drag * dt))
    run.speed = Lerp(F.baseFrom, F.baseTo, L.Difficulty(run.x - run.x0 + run.cave.off)) + run.boost
    local before = L.Meters(run)
    run.x, run.y = run.x + run.speed * dt, run.y + run.vy * dt

    local mult, share = 1, run.boost / F.boost
    for i, at in ipairs(L.MULT_AT) do if share >= at then mult = L.MULT[i] end end
    if mult > run.mult then Event(run, "mult", mult) end
    run.mult = mult
    run.score = run.score + (L.Meters(run) - before) * mult
    run.dive = mult == L.MULT[#L.MULT] and run.dive + L.Meters(run) - before or 0
    run.bestDive = math.max(run.bestDive, run.dive)

    EnsureCave(run.cave, run.x + 100)
    while true do                                       -- Kristalle: eingesammelt oder vorbei
        local c = run.cave.crystals[run.nextCrystal]
        if not c or c.x > run.x + L.CRYSTAL.radius then break end
        local dx, dy = c.x - run.x, c.y - run.y
        if dx * dx + dy * dy <= L.CRYSTAL.radius ^ 2 then
            c.taken = true
            run.crystals, run.score = run.crystals + 1, run.score + L.CRYSTAL.points * mult
            run.boost = math.min(F.boost, run.boost + L.CRYSTAL.push)
            Event(run, "crystal", L.CRYSTAL.points * mult)
        elseif dx > -L.CRYSTAL.radius then
            break
        end
        run.nextCrystal = run.nextCrystal + 1
    end

    local zone = L.ZoneAt(L.Meters(run) + run.cave.off / L.PX_PER_M)
    if zone ~= run.zone then run.zone = zone; Event(run, "zone", zone) end

    local list = run.cave.hazards
    while list[run.firstHazard] and list[run.firstHazard].x < run.x - 220 do run.firstHazard = run.firstHazard + 1 end

    -- Treffer: Mitte sowie ein Punkt davor und dahinter
    for _, off in ipairs({ -F.radius, 0, F.radius }) do
        local r = off == 0 and F.radius or F.radius * 0.5
        local top, bot, by = L.Limits(run, run.x + off)
        if run.y - r < top or run.y + r > bot then
            run.dead, run.cause = true, by or "wall"
        end
    end
    if HitBeam(run) then run.dead, run.cause = true, "beam" end
    if run.dead then
        Event(run, "crash", run.cause)
        return false
    end
    return true
end

-- ── Ergebnis ──
local COUNTS = { "meters", "crystals", "dive", "seconds" }
local function Int(n) return type(n) == "number" and n >= 0 and n <= 2147483647 and n == math.floor(n) end

--- GAME_RESULT-Daten eines beendeten Flugs. Alle Werte abgerundet, so passen sie immer zueinander.
function L.ResultData(run, runId)
    return {
        gameId = "ZARALEKDIVE", runId = runId, ruleVersion = L.RULE_VERSION, difficulty = "normal", result = "LOSS",
        score = math.floor(run.score),
        stats = { meters = math.floor(L.Meters(run)), crystals = run.crystals, dive = math.floor(run.bestDive),
            seconds = math.floor(run.t) },
    }
end

--- Plausibilität: Punkte, Meter, Kristalle, Sturzflug und Zeit müssen zusammenpassen.
function L.ValidResult(data)
    local st = type(data) == "table" and data.stats
    if type(st) ~= "table" or data.ruleVersion ~= L.RULE_VERSION or data.result ~= "LOSS"
        or data.difficulty ~= "normal" or not Int(data.score) then return false end
    for _, k in ipairs(COUNTS) do if not Int(st[k]) then return false end end
    local most, m = L.MULT[#L.MULT], st.meters
    if st.dive > m or st.crystals > m / 10 + 3 then return false end
    if m + 1 < st.seconds * F.baseFrom / L.PX_PER_M
        or m > (st.seconds + 1) * (F.baseTo + F.boost) / L.PX_PER_M then return false end
    return data.score >= m + (most - 1) * st.dive + st.crystals * L.CRYSTAL.points
        and data.score <= most * (m + 1 + st.crystals * L.CRYSTAL.points)
end

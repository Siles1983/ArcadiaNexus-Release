local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Movement Engine (Phase 1a)
    Games/ArgusFinalAssault/Sim/Movement.lua

    Umsetzungsvertrag §7.4. Pfade werden beim Laden kompiliert (Wegpunkte in line/hover zerlegt, Bézierkurven mit
    Bogenlängentabelle aus 32 Stützstellen). Die Tabelle ist unabhängig von Formationsversatz und Spiegelung
    (Verschiebung und Spiegelung erhalten Längen) und wird deshalb von allen Gegnern eines Pfads geteilt.
    Transformation eines Pfadpunkts: x' = x + ox, y' = y + oy, bei Spiegelung x' = W − x'. Richtungen (Grad, 0 = oben,
    im Uhrzeigersinn) werden bei Spiegelung negiert.

    Zustand je Gegner (im Gegnerobjekt): mv (Pfad), mi (Bewegungsindex), mt (Zeit in der Bewegung), sx/sy (Position
    zu Beginn der Bewegung), hd (Kurs bei chase), ca/cr (Winkel/Radius bei circle), mirror, ox, oy.
    Rückgabe von Step: true, solange der Pfad läuft; false, wenn die letzte Bewegung zu Ende ist (hover/exit laufen
    bis zum Feldrand bzw. ihrer Dauer).
    ground (6.3, Bodenziele): bewegt sich mit dem Boden nach unten (Tempo = level.scroll, Step-Argument scroll) und
    optional seitlich (vx WE/s, bei Spiegelung negiert); endet wie exit erst am Feldrand.
    relocate (7.3, E-7-4): Positionswechsel mit Zielmarke. Ziel = to oder aus pick der Punkt, der am weitesten von der
    aktuellen Position entfernt ist (deterministisch, spiegelsymmetrisch; Gleichstand: erster). Ablauf: warn s Marke am
    Ziel (rl = 1, Gegner steht), dann BLINK s Ausblenden/Einblenden (rl = 2, phased: keine Körperkollision, unverwundbar,
    Sprung zur Hälfte, salvo + 1 beendet laufende Salven). Zustand: rl, rlX/rlY (Ziel), rlT (Zeit in der Bewegung),
    rlWarn; fade (Deckkraft 0…1) für die Darstellung. Die Mindestdauer der Marke (Reaktionsfenster) prüft der Validator.
    Einflug von unten (9.1, E-9-1): Pfad mit Start unter dem Feld (y < 0) trägt warn (s); der Gegner wartet so lange
    unsichtbar unter dem Feld (vorangestelltes hover), die Darstellung zeigt die Randmarke (Mv.BelowMark). Kompiliert:
    below = true, warn. Feuerfreigabe erst über Spielerhöhe + BELOW_FIRE (Sim/Enemies.lua); Warnzeit ≥ Reaktionsfenster
    und Außenbahnen prüft der Validator.
]]

local Mv = {}
ArcadiaNexus.AFA_Movement = Mv

local sin, cos, rad, sqrt, atan2, pi = math.sin, math.cos, math.rad, math.sqrt, math.atan2, math.pi
local TWO_PI = 2 * pi
local ARC_SAMPLES = 32
Mv.ARC_SAMPLES = ARC_SAMPLES
local BLINK = 0.3
Mv.BLINK = BLINK
Mv.BELOW_FIRE = 60          -- Gegner von unten feuern erst über Spielerhöhe + 60 WE (E-9-1)

local function Bez(p, t)
    local u = 1 - t
    local a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
    return a * p[1][1] + b * p[2][1] + c * p[3][1] + d * p[4][1],
           a * p[1][2] + b * p[2][2] + c * p[3][2] + d * p[4][2]
end
Mv.Bezier = Bez

--- Bogenlängentabelle: len[i] = Länge bis zur Stützstelle i (0 … ARC_SAMPLES).
local function ArcTable(p)
    local len = { [0] = 0 }
    local px, py = Bez(p, 0)
    local total = 0
    for i = 1, ARC_SAMPLES do
        local x, y = Bez(p, i / ARC_SAMPLES)
        total = total + sqrt((x - px) ^ 2 + (y - py) ^ 2)
        len[i] = total
        px, py = x, y
    end
    return len, total
end

--- Bogenlänge s → Kurvenparameter t (linear zwischen den Stützstellen).
local function ArcParam(len, s)
    local total = len[ARC_SAMPLES]
    if s <= 0 then return 0 end
    if s >= total then return 1 end
    local lo, hi = 0, ARC_SAMPLES
    while hi - lo > 1 do
        local mid = math.floor((lo + hi) / 2)
        if len[mid] < s then lo = mid else hi = mid end
    end
    local seg = len[hi] - len[lo]
    local f = seg > 0 and (s - len[lo]) / seg or 0
    return (lo + f) / ARC_SAMPLES
end
Mv.ArcParam = ArcParam

--- Kompiliert einen Pfad. Rückgabe: { start = {x,y}, moves = { {k=…, …} } } mit k: 1 line, 2 bezier, 3 sine,
--- 4 circle, 5 hover, 6 chase, 7 exit, 8 ground, 9 relocate.
function Mv.CompilePath(id, path)
    if not path or not path.start or not path.moves then error("AFA path: ungültiger Pfad " .. tostring(id)) end
    local out = { id = id, start = { path.start[1], path.start[2] }, moves = {} }
    local function add(m) out.moves[#out.moves + 1] = m end
    if path.start[2] < 0 then                               -- Einflug von unten (9.1, E-9-1): erst die Randmarke
        out.below, out.warn = true, path.warn or 0
        if out.warn > 0 then add({ k = 5, dur = out.warn }) end
    end
    for _, m in ipairs(path.moves) do
        local k = m.kind
        if k == "line" then
            add({ k = 1, tx = m.to[1], ty = m.to[2], speed = m.speed })
        elseif k == "bezier" then
            local len, total = ArcTable(m.p)
            add({ k = 2, p = m.p, len = len, total = total, speed = m.speed, dur = total / m.speed })
        elseif k == "sine" then
            add({ k = 3, dir = rad(m.dir), speed = m.speed, amp = m.amp, freq = m.freq, dur = m.dur })
        elseif k == "circle" then
            add({ k = 4, cx = m.center[1], cy = m.center[2], w = rad(m.w), dur = m.dur })
        elseif k == "hover" then
            add({ k = 5, dur = m.dur })
        elseif k == "waypoints" then
            for _, pt in ipairs(m.pts) do
                add({ k = 1, tx = pt[1], ty = pt[2], speed = m.speed })
                if (m.hold or 0) > 0 then add({ k = 5, dur = m.hold }) end
            end
        elseif k == "chase" then
            add({ k = 6, speed = m.speed, turn = rad(m.turn), dur = m.dur })
        elseif k == "exit" then
            add({ k = 7, dir = rad(m.dir), speed = m.speed })
        elseif k == "ground" then
            add({ k = 8, vx = m.vx or 0 })
        elseif k == "relocate" then
            local pts = m.to and { m.to } or m.pick
            if not pts or #pts == 0 then error("AFA path: relocate ohne Ziel in " .. tostring(id)) end
            add({ k = 9, pts = pts, warn = m.warn or 1 })
        else
            error("AFA path: unbekannte Bewegung " .. tostring(k) .. " in " .. tostring(id))
        end
    end
    return out
end

local function TX(e, x) x = x + e.ox; if e.mirror then return 480 - x end return x end
local function TY(e, y) return y + e.oy end
local function TDir(e, a) if e.mirror then return -a end return a end

--- Gegner auf den Pfadanfang setzen. W = Feldbreite (Spiegelachse).
function Mv.Begin(e, cpath, mirror, ox, oy)
    e.mv, e.mi, e.mt = cpath, 1, 0
    e.mirror, e.ox, e.oy = mirror and true or false, ox or 0, oy or 0
    e.x, e.y = TX(e, cpath.start[1]), TY(e, cpath.start[2])
    e.px, e.py = e.x, e.y
    e.sx, e.sy = e.x, e.y
    e.hd, e.ca, e.cr = pi, 0, 0
    e.mvInit = false
    e.rl, e.rlT, e.rlWarn, e.phased, e.fade = 0, 0, 0, false, 1
end

local function NextMove(e)
    e.mi = e.mi + 1
    e.mt = 0
    e.sx, e.sy = e.x, e.y
    e.mvInit = false
end

--- Ziel eines Positionswechsels (7.3/7.4): der Punkt aus pts mit dem größten Abstand zu (x, y); Gleichstand: erster.
--- tf (optional): Gegner, dessen Versatz/Spiegelung auf die Punkte angewendet wird. Rückgabe: x, y.
function Mv.PickFarthest(pts, x, y, tf)
    local bx, by, bd
    for _, pt in ipairs(pts) do
        local gx, gy = pt[1], pt[2]
        if tf then gx, gy = TX(tf, gx), TY(tf, gy) end
        local d = (gx - x) ^ 2 + (gy - y) ^ 2
        if not bd or d > bd + 1e-9 then bx, by, bd = gx, gy, d end
    end
    return bx, by
end

--- Randmarke eines Einflugs von unten (9.1, E-9-1): Fortschritt 0…1 der Vorwarnung oder nil (keine Marke).
function Mv.BelowMark(e)
    local mv = e.mv
    if not (mv and mv.below and mv.warn > 0) or e.mi ~= 1 then return nil end
    return e.mt / mv.warn
end

--- Positionswechsel mit Zielmarke (E-7-4), gemeinsam für Gegner (relocate) und Boss (Teleport, 7.4). o trägt x, y,
--- rlX/rlY (Ziel), salvo; t = Zeit seit Beginn des Wechsels. Setzt rl (1 Marke, 2 Blinkphase, 0 fertig), rlT,
--- phased, fade; Sprung zur Hälfte der Blinkphase; salvo + 1 beim Ausblenden. Rückgabe: true, wenn fertig.
function Mv.Relocate(o, t, warn)
    local dur, half = warn + BLINK, warn + BLINK / 2
    o.rlT = math.min(t, dur)
    if t < warn then
        o.rl, o.phased, o.fade = 1, false, 1
        return false
    elseif t < dur then
        if o.rl ~= 2 then o.salvo = (o.salvo or 0) + 1 end
        o.rl, o.phased = 2, true
        if t >= half then o.x, o.y = o.rlX, o.rlY end
        o.fade = math.abs(t - half) / (BLINK / 2)
        return false
    end
    o.x, o.y = o.rlX, o.rlY
    o.rl, o.phased, o.fade = 0, false, 1
    return true
end

--- Einen Schritt bewegen. tx/ty = Spielerposition (für chase), scroll = Bodentempo (für ground, Standard 30).
function Mv.Step(e, dt, tx, ty, scroll)
    e.px, e.py = e.x, e.y
    local moves = e.mv.moves
    local rest = dt
    local guard = 0
    while rest > 0 do
        guard = guard + 1
        if guard > 16 then break end
        local m = moves[e.mi]
        if not m then return false end
        local k = m.k
        if k == 1 then
            local gx, gy = TX(e, m.tx), TY(e, m.ty)
            local dx, dy = gx - e.sx, gy - e.sy
            local dist = sqrt(dx * dx + dy * dy)
            local dur = dist / m.speed
            local t = e.mt + rest
            if t >= dur then
                e.x, e.y = gx, gy
                rest = t - dur
                NextMove(e)
            else
                local f = dur > 0 and t / dur or 1
                e.x, e.y = e.sx + dx * f, e.sy + dy * f
                e.mt = t
                rest = 0
            end
        elseif k == 2 then
            local t = e.mt + rest
            local s = t * m.speed
            local u = ArcParam(m.len, s)
            local bx, by = Bez(m.p, u)
            -- Bézierpunkte sind absolut: Versatz/Spiegelung wie alle Pfadpunkte
            e.x, e.y = TX(e, bx), TY(e, by)
            if t >= m.dur then
                rest = t - m.dur
                NextMove(e)
            else
                e.mt = t
                rest = 0
            end
        elseif k == 3 then
            local t = e.mt + rest
            local done = t >= m.dur
            if done then t = m.dur end
            local dir = TDir(e, m.dir)
            local along = m.speed * t
            local lat = m.amp * sin(TWO_PI * m.freq * t)
            if e.mirror then lat = -lat end
            local dx, dy = sin(dir), cos(dir)
            e.x = e.sx + dx * along + dy * lat
            e.y = e.sy + dy * along - dx * lat
            if done then
                rest = (e.mt + rest) - m.dur
                NextMove(e)
            else
                e.mt = t
                rest = 0
            end
        elseif k == 4 then
            local cx, cy = TX(e, m.cx), TY(e, m.cy)
            if not e.mvInit then
                e.ca = atan2(e.x - cx, e.y - cy)
                e.cr = sqrt((e.x - cx) ^ 2 + (e.y - cy) ^ 2)
                e.mvInit = true
            end
            local t = e.mt + rest
            local done = t >= m.dur
            if done then t = m.dur end
            local a = e.ca + TDir(e, m.w) * t
            e.x, e.y = cx + sin(a) * e.cr, cy + cos(a) * e.cr
            if done then
                rest = (e.mt + rest) - m.dur
                NextMove(e)
            else
                e.mt = t
                rest = 0
            end
        elseif k == 5 then
            local t = e.mt + rest
            if t >= m.dur then
                rest = t - m.dur
                NextMove(e)
            else
                e.mt = t
                rest = 0
            end
        elseif k == 6 then
            local t = e.mt + rest
            local step = rest
            if t >= m.dur then step = m.dur - e.mt end
            if tx then
                local want = atan2(tx - e.x, ty - e.y)
                local d = (want - e.hd) % TWO_PI
                if d > pi then d = d - TWO_PI end
                local mt = m.turn * step
                if d > mt then d = mt elseif d < -mt then d = -mt end
                e.hd = e.hd + d
            end
            e.x, e.y = e.x + sin(e.hd) * m.speed * step, e.y + cos(e.hd) * m.speed * step
            if t >= m.dur then
                rest = t - m.dur
                NextMove(e)
            else
                e.mt = t
                rest = 0
            end
        elseif k == 7 then
            local dir = TDir(e, m.dir)
            e.x, e.y = e.x + sin(dir) * m.speed * rest, e.y + cos(dir) * m.speed * rest
            e.mt = e.mt + rest
            rest = 0
        elseif k == 8 then
            local vx = e.mirror and -m.vx or m.vx
            e.x, e.y = e.x + vx * rest, e.y - (scroll or 30) * rest
            e.mt = e.mt + rest
            rest = 0
        elseif k == 9 then
            if not e.mvInit then
                e.rlX, e.rlY = Mv.PickFarthest(m.pts, e.x, e.y, e)
                e.rlWarn = m.warn
                e.mvInit = true
            end
            local t = e.mt + rest
            if Mv.Relocate(e, t, m.warn) then
                e.relocated = true                      -- Enemies.Update: Eintrittsverzögerung neu (Fairness 6)
                rest = t - (m.warn + BLINK)
                NextMove(e)
            else
                e.mt = t
                rest = 0
            end
        end
    end
    return e.mv.moves[e.mi] ~= nil
end


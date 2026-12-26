local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Gegnerlaser (Phase 8.4, E-8-5, AFA-EN-P2)
    Games/ArgusFinalAssault/Sim/Lasers.lua

    Ein Laser ist ein Segment ab der Mündung eines Besitzers (Bosskomponente oder Gegner): Ursprung = Besitzer +
    muzzle WE in Strahlrichtung, Länge length, Breite width (WE). Winkel: 0 = nach unten, positiv = zur Spielerseite
    +x (wie die Geschützdrehung in Render/Boss.lua). Ablauf:
        Vorwarnung   warn s (Aufrufer: max(telegraph, Reaktionsfenster)); nur Anzeige (dünne FX-05-Linie entlang
                     der Startbahn), kein Treffer
        Strahl       dur s; drehend (sweep): Winkel läuft mit speed (rad/s) von a0 nach a1, dur = |a1 − a0| / speed;
                     fest (aim): Winkel a0 für dur s
    Treffer: Abstand der Spieler-Hitbox zum Segment ≤ HIT_RATIO × halbe Breite (Assetvertrag EN-P2: Trefferbreite =
    70 % der Kernbreite), nach den bestehenden Trefferregeln (Pl.TakeHit: nie während Unverwundbarkeit) und
    höchstens einmal je Laser. Kein Streifer, keine Deckung durch Hindernisse; die Matrix-Fähigkeit und der
    Druckring räumen ihn nicht (Phasenwechsel und Bossende räumen ihn, Sim/Boss.lua). Stirbt der Besitzer, endet er.
]]

local Lz = {}
ArcadiaNexus.AFA_Lasers = Lz

local sin, cos, abs = math.sin, math.cos, math.abs
local Col = ArcadiaNexus.AFA_Collision

Lz.HIT_RATIO = 0.7

local function Make() return {} end
local function Reset(l)
    l.owner, l.gen = false, 0
    l.from = false
    l.muzzle, l.length, l.width = 0, 0, 0
    l.t, l.warn, l.dur = 0, 0, 0
    l.a, l.a0, l.a1, l.dir, l.speed = 0, 0, 0, 1, 0
    l.firing, l.hit = false, false
    l.source = false
end

function Lz.NewPool(capacity)
    return ArcadiaNexus.AFA_Pool.New(capacity, Make, Reset)
end

--- Laser anlegen. o = { owner (Gegnerobjekt), from (Komponenten-id, Anzeige), muzzle, length, width, warn,
--- a0, a1 (rad), speed (rad/s, > 0 → drehend) | dur (s, fest), source }. Rückgabe: Laser oder nil (Pool voll).
function Lz.Start(pool, o)
    local l = pool:Acquire()
    if not l then return nil end
    l.owner, l.gen = o.owner, o.owner.gen
    l.from = o.from or false
    l.muzzle, l.length, l.width = o.muzzle or 0, o.length, o.width
    l.warn = o.warn > 0 and o.warn or 0.01
    l.a0, l.a1 = o.a0, o.a1 or o.a0
    l.a = l.a0
    if o.speed and o.speed > 0 and l.a1 ~= l.a0 then
        l.speed = o.speed
        l.dir = l.a1 > l.a0 and 1 or -1
        l.dur = abs(l.a1 - l.a0) / o.speed
    else
        l.speed, l.a1 = 0, l.a0
        l.dur = o.dur or 0.5
    end
    l.source = o.source or "laser"
    return l
end

--- Segment des Lasers in Weltlage: x0, y0 (Mündung), x1, y1 (Ende).
function Lz.Segment(l)
    local e = l.owner
    local dx, dy = sin(l.a), -cos(l.a)
    local x0, y0 = e.x + dx * l.muzzle, e.y + dy * l.muzzle
    return x0, y0, x0 + dx * l.length, y0 + dy * l.length
end

--- Trifft der Laser die Hitbox (px, py, hr)?
function Lz.Touches(l, px, py, hr)
    local x0, y0, x1, y1 = Lz.Segment(l)
    local rr = Lz.HIT_RATIO * l.width / 2 + hr
    return Col.PointSegmentSq(px, py, x0, y0, x1, y1) <= rr * rr
end

--- Einen Schritt. onHit(l) beim Treffer (Rückgabe true = angerechnet, dann nie wieder für diesen Laser).
--- onFire(l) (optional) einmal, wenn der Strahl nach der Vorwarnung zu feuern beginnt (Klang, E-10-7).
function Lz.Step(pool, dt, px, py, hr, onHit, onFire)
    local i = pool.n
    while i >= 1 do
        local l = pool.active[i]
        local e = l.owner
        if not (e and e.alive and e.gen == l.gen) then
            pool:ReleaseAt(i)
        else
            l.t = l.t + dt
            if l.t >= l.warn - 1e-9 then
                local u = l.t - l.warn
                if u > l.dur then
                    pool:ReleaseAt(i)
                else
                    if not l.firing and onFire then onFire(l) end
                    l.firing = true
                    if l.speed > 0 then
                        local s = l.speed * u
                        local span = abs(l.a1 - l.a0)
                        l.a = l.a0 + l.dir * (s < span and s or span)
                    end
                    if not l.hit and Lz.Touches(l, px, py, hr) and onHit(l) then l.hit = true end
                end
            end
        end
        i = i - 1
    end
end

--- Laser eines Besitzers (Anzeige: Geschützdrehung). Rückgabe: Laser oder nil.
function Lz.Of(pool, owner)
    for i = 1, pool.n do
        local l = pool.active[i]
        if l.owner == owner and l.gen == owner.gen then return l end
    end
end

--- Alle Laser räumen (Phasenwechsel, Bossende). Rückgabe: Anzahl.
function Lz.Clear(pool)
    local n = pool.n
    for i = n, 1, -1 do pool:ReleaseAt(i) end
    return n
end

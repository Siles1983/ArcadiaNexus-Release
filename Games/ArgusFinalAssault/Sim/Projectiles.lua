local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Projectile Engine (Phase 1a)
    Games/ArgusFinalAssault/Sim/Projectiles.lua

    Umsetzungsvertrag §7.2. Ein Projektil ist eine wiederverwendete Tabelle aus einem Pool (Gegner/Spieler getrennt).
    Verhalten als Zahlencode (keine Funktion je Projektil): 1 linear, 2 accel, 3 curve, 4 wave, 5 homing, 6 stopAim,
    7 split. Winkel intern im Bogenmaß, 0 = nach oben, positiv im Uhrzeigersinn: Richtung = (sin a, cos a).
    px/py = Position vor dem Schritt (zeitsynchrone Kollision und Interpolation im Renderer).
]]

local Proj = {}
ArcadiaNexus.AFA_Projectiles = Proj

local sin, cos, atan2, sqrt, pi = math.sin, math.cos, math.atan2, math.sqrt, math.pi
local TWO_PI = 2 * pi

Proj.LINEAR, Proj.ACCEL, Proj.CURVE, Proj.WAVE, Proj.HOMING, Proj.STOPAIM, Proj.SPLIT = 1, 2, 3, 4, 5, 6, 7

local function Make() return {} end

--- Reset-Vertrag: ALLE Laufzeitfelder (wiederverwendete Instanzen tragen nichts mit, auch nicht near/grazed).
local function Reset(o)
    o.x, o.y, o.px, o.py = 0, 0, 0, 0
    o.ang, o.spd, o.vx, o.vy = 0, 0, 0, 0
    o.beh, o.a1, o.a2, o.a3, o.a4, o.sub, o.state = 1, 0, 0, 0, 0, nil, 0
    o.bx, o.by = 0, 0
    o.age, o.life, o.delay = 0, 30, 0
    o.radius, o.damage, o.pierce = 3, 1, 0
    o.def, o.seg = nil, 0
    o.near, o.grazed, o.hit = false, false, false
    o.hitT = -1
    o.home = 0                      -- Spielerbolzen „zielsuchend“: Lenkrate in rad/s (Player.SteerHoming), 0 = aus
end
Proj.Reset = Reset

function Proj.NewPool(capacity)
    return ArcadiaNexus.AFA_Pool.New(capacity, Make, Reset)
end

local function SetVel(o)
    o.vx, o.vy = sin(o.ang) * o.spd, cos(o.ang) * o.spd
end
Proj.SetVel = SetVel

--- Projektil erzeugen. beh = kompiliertes Verhalten { code, a1 … a4, sub } oder nil (linear). Rückgabe: Objekt oder nil.
function Proj.Spawn(pool, def, x, y, ang, spd, beh, delay, seg)
    local o = pool:Acquire()
    if not o then return nil end
    o.def = def
    o.radius = def.radius
    o.damage = def.damage or 1
    o.x, o.y, o.px, o.py = x, y, x, y
    o.bx, o.by = x, y
    o.ang, o.spd = ang, spd
    o.delay = delay or 0
    o.seg = seg or 0
    if beh then
        o.beh, o.a1, o.a2, o.a3, o.a4, o.sub = beh.code, beh.a1 or 0, beh.a2 or 0, beh.a3 or 0, beh.a4 or 0, beh.sub
        if beh.code == 6 then o.a4 = spd end            -- stopAim merkt sich die Startgeschwindigkeit
    end
    SetVel(o)
    return o
end

local function TurnToward(o, tx, ty, maxTurn)
    local want = atan2(tx - o.x, ty - o.y)
    local d = (want - o.ang) % TWO_PI
    if d > pi then d = d - TWO_PI end
    if d > maxTurn then d = maxTurn elseif d < -maxTurn then d = -maxTurn end
    o.ang = o.ang + d
end
Proj.TurnToward = TurnToward

--- Alle Projektile eines Pools einen Schritt bewegen. onSplit(o) wird für Teilungsprojektile gerufen (Patterns).
--- onLeaveNear(o): Projektil wird entfernt (Rand/Lebensdauer/Teilung), während es „nah“ am Spieler ist
--- → Streiferprüfung (GDD §4.1 „oder fliegt aus dem Feld“).
--- Rückgabe: Anzahl entfernter Projektile.
function Proj.Update(pool, dt, W, H, margin, targetX, targetY, onSplit, onLeaveNear)
    local active = pool.active
    local removed = 0
    local i = pool.n
    while i >= 1 do
        local o = active[i]
        o.px, o.py = o.x, o.y
        o.age = o.age + dt
        local kill = false
        if o.age >= o.delay then
            local a = o.age - o.delay
            local beh = o.beh
            if beh == 1 then
                o.x, o.y = o.x + o.vx * dt, o.y + o.vy * dt
            elseif beh == 2 then
                local s = o.spd + o.a1 * dt
                if o.a1 >= 0 then
                    if o.a2 > 0 and s > o.a2 then s = o.a2 end
                elseif s < o.a3 then s = o.a3 end
                o.spd = s
                SetVel(o)
                o.x, o.y = o.x + o.vx * dt, o.y + o.vy * dt
            elseif beh == 3 then
                o.ang = o.ang + o.a1 * dt
                SetVel(o)
                o.x, o.y = o.x + o.vx * dt, o.y + o.vy * dt
            elseif beh == 4 then
                o.bx, o.by = o.bx + o.vx * dt, o.by + o.vy * dt
                local lat = o.a1 * sin(TWO_PI * o.a2 * a)
                o.x, o.y = o.bx + cos(o.ang) * lat, o.by - sin(o.ang) * lat
            elseif beh == 5 then
                if a < o.a2 and targetX then
                    TurnToward(o, targetX, targetY, o.a1 * dt)
                    SetVel(o)
                end
                o.x, o.y = o.x + o.vx * dt, o.y + o.vy * dt
            elseif beh == 6 then
                if a < o.a1 then
                    o.spd = o.a4 * (1 - a / o.a1)
                    SetVel(o)
                elseif a < o.a1 + o.a2 then
                    o.spd = 0
                    SetVel(o)
                elseif o.state == 0 then
                    o.state = 1
                    if targetX then o.ang = atan2(targetX - o.x, targetY - o.y) end
                    o.spd = o.a3
                    SetVel(o)
                end
                o.x, o.y = o.x + o.vx * dt, o.y + o.vy * dt
            elseif beh == 7 then
                o.x, o.y = o.x + o.vx * dt, o.y + o.vy * dt
                if a >= o.a1 then
                    if onSplit then onSplit(o) end
                    kill = true
                end
            end
        else
            o.px, o.py = o.x, o.y
        end
        if not kill then
            local x, y = o.x, o.y
            if x < -margin or x > W + margin or y < -margin or y > H + margin or o.age >= o.life then
                kill = true
            end
        end
        if kill then
            if o.near and onLeaveNear then onLeaveNear(o) end
            pool:ReleaseAt(i)
            removed = removed + 1
        end
        i = i - 1
    end
    return removed
end

--- Hilfsfunktion für Tests und Werkzeuge: Geschwindigkeit eines Projektils.
function Proj.Speed(o) return sqrt(o.vx * o.vx + o.vy * o.vy) end

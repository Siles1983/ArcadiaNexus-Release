--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/BallGame.lua
    Pflege-Spiel „Ball hochhalten“ (docs/GDD/ATG/01_GDD.md §5). Rein: kein UI. Feld 560 × 340, y wächst nach unten.
    Das Tier läuft unter den Ball und stupst ihn hoch. Mittig getroffen steigt er gerade, am Rand fliegt er zur Seite.
    Der Ball dreht sich (g.angle, im Uhrzeigersinn, nur Anzeige): links getroffen nach links, rechts nach rechts, je schneller er fliegt, desto schneller.
    Eingabe: g.dir (-1, 0, 1, Tasten) oder g.targetX (Maus). Nach dem Ende g.over und g.stars (1 bis 3).
]]

local ArcadiaNexus = _G.ArcadiaNexus
local C = {}
ArcadiaNexus.ATG_BallGame = C

C.W, C.H       = 560, 340
C.DURATION     = 25
C.SPEED        = 360           -- Laufgeschwindigkeit des Tiers
C.REACH        = 50            -- halbe Trefferbreite
C.HIT_Y, C.FLOOR_Y = 222, 304  -- Höhe des Kopfes und Boden
C.EDGE         = 40
C.RADIUS       = 18
C.HEIGHT       = 180           -- so hoch steigt der Ball
C.G0, C.G1     = 480, 820      -- Schwerkraft am Anfang und am Ende: Der Ball wird schneller
C.SIDE, C.DRIFT = 130, 80      -- Ablenkung am Rand und Zufall
C.SPIN_MIN, C.SPIN = 0.8, 0.018 -- Drehung in rad/s: Grundwert und Anteil je px/s Tempo
C.SPIN_AIM     = 5             -- so nah an der Mitte (px) behält der Ball seine Drehrichtung
C.PAUSE        = 0.8           -- nach einem Bodenkontakt bis zum nächsten Einwurf
C.TWO, C.THREE = 3, 1          -- höchstens so viele Bodenkontakte für zwei und drei Sterne

local function Serve(g)
    g.bx, g.by, g.vx, g.vy, g.wait = C.W / 2 + g.random(-120, 120), 40, 0, 0, nil
    g.spin = g.bx < C.W / 2 and 1 or -1
end

function C.New(random)
    local g = { t = 0, x = C.W / 2, dir = 0, hits = 0, drops = 0, angle = 0, events = {}, random = random or math.random }
    Serve(g)
    return g
end

function C.Tick(g, dt)
    if g.over then return end
    g.events = {}
    g.t = g.t + dt
    if g.dir ~= 0 then
        g.x, g.targetX = g.x + g.dir * C.SPEED * dt, nil
    elseif g.targetX then
        local d, step = g.targetX - g.x, C.SPEED * dt
        g.x = math.abs(d) <= step and g.targetX or g.x + (d > 0 and step or -step)
    end
    g.x = math.max(C.EDGE, math.min(C.W - C.EDGE, g.x))
    if g.wait then
        g.wait = g.wait - dt
        if g.wait <= 0 then Serve(g) end
    else
        local gravity = C.G0 + (C.G1 - C.G0) * math.min(1, g.t / C.DURATION)
        g.vy = g.vy + gravity * dt
        local before = g.by
        g.bx, g.by = g.bx + g.vx * dt, g.by + g.vy * dt
        g.angle = (g.angle + g.spin * (C.SPIN_MIN + C.SPIN * math.sqrt(g.vx * g.vx + g.vy * g.vy)) * dt) % (2 * math.pi)
        if g.bx < C.RADIUS then g.bx, g.vx, g.spin = C.RADIUS, math.abs(g.vx), 1
        elseif g.bx > C.W - C.RADIUS then g.bx, g.vx, g.spin = C.W - C.RADIUS, -math.abs(g.vx), -1 end
        local off = g.bx - g.x
        if g.vy > 0 and before <= C.HIT_Y + 20 and g.by >= C.HIT_Y and math.abs(off) <= C.REACH then
            g.by, g.vy = C.HIT_Y, -math.sqrt(2 * gravity * C.HEIGHT)
            g.vx = 0.3 * g.vx + off / C.REACH * C.SIDE + g.random(-C.DRIFT, C.DRIFT)
            if math.abs(off) > C.SPIN_AIM then g.spin = off > 0 and 1 or -1 end
            g.hits = g.hits + 1
            g.events[1] = { type = "hit", x = g.bx, y = g.by }
        elseif g.by >= C.FLOOR_Y then
            g.by, g.drops, g.wait = C.FLOOR_Y, g.drops + 1, C.PAUSE
            g.events[1] = { type = "drop", x = g.bx, y = g.by }
        end
    end
    if g.t >= C.DURATION then
        g.over = true
        g.stars = g.drops <= C.THREE and 3 or g.drops <= C.TWO and 2 or 1
    end
end

function C.TimeLeft(g) return math.max(0, C.DURATION - g.t) end

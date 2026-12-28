--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/TrickGame.lua
    Pflege-Spiel „Im Takt“ (docs/GDD/ATG/01_GDD.md §5): Ein Ring zieht sich zusammen. Wer drückt, wenn er auf dem festen
    Ring liegt, trifft den Takt. Je Ring zählt nur der erste Druck. Rein: kein UI.
    Eingabe: C.Press(g). Nach dem Ende g.over und g.stars (1 bis 3).
]]

local ArcadiaNexus = _G.ArcadiaNexus
local C = {}
ArcadiaNexus.ATG_TrickGame = C

C.W, C.H       = 560, 340
C.RINGS        = 10
C.SLOW, C.FAST = 1.9, 1.15     -- Zeit bis zum Treffpunkt beim ersten und beim letzten Ring
C.JITTER       = 0.2           -- so viel schwankt sie, damit man hinsehen muss
C.PERFECT, C.GOOD = 0.10, 0.20 -- Abstand vom Treffpunkt in Sekunden
C.GAP          = 0.35          -- Pause zwischen zwei Ringen
C.R_START, C.R_GOAL = 130, 44  -- Halbmesser am Anfang und am Treffpunkt
C.TWO, C.THREE = 0.45, 0.75    -- Anteil am Möglichen für zwei und drei Sterne

function C.New(random)
    random = random or math.random
    local g = { t = 0, n = 1, time = 0, score = 0, plan = {}, events = {}, left = 0 }
    for i = 1, C.RINGS do
        g.plan[i] = C.SLOW + (C.FAST - C.SLOW) * (i - 1) / (C.RINGS - 1) + (random() * 2 - 1) * C.JITTER
        g.left = g.left + g.plan[i] + C.GOOD + C.GAP
    end
    return g
end

--- Halbmesser des laufenden Rings oder nil in der Pause.
function C.Radius(g)
    if g.pause or g.over then return nil end
    return math.max(0, C.R_START + (C.R_GOAL - C.R_START) * g.time / g.plan[g.n])
end

local function Judge(g, result)
    g.score = g.score + (result == "perfect" and 2 or result == "good" and 1 or 0)
    g.last, g.pause = result, C.GAP
    g.pending = { type = result }
end

function C.Press(g)
    if g.over or g.pause then return end
    local off = math.abs(g.time - g.plan[g.n])
    Judge(g, off <= C.PERFECT and "perfect" or off <= C.GOOD and "good" or "miss")
end

function C.Tick(g, dt)
    if g.over then return end
    g.events, g.pending = { g.pending }, nil
    g.t, g.left = g.t + dt, g.left - dt
    if g.pause then
        g.pause = g.pause - dt
        if g.pause <= 0 then
            g.pause, g.time, g.n = nil, 0, g.n + 1
            if g.n > C.RINGS then
                g.n, g.over = C.RINGS, true
                local share = g.score / (2 * C.RINGS)
                g.stars = share >= C.THREE and 3 or share >= C.TWO and 2 or 1
            end
        end
        return
    end
    g.time = g.time + dt
    if g.time > g.plan[g.n] + C.GOOD then Judge(g, "miss") end
end

function C.TimeLeft(g) return math.max(0, g.left) end

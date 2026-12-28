--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/WashGame.lua
    Pflege-Spiel „Schrubben“ (docs/GDD/ATG/01_GDD.md §5). Rein: kein UI. Feld 560 × 340, y wächst nach unten.
    Schmutzflecken mit dem Schwamm wegreiben: Es zählt der Weg über dem Fleck. Schüttelt sich das Tier, muss man
    absetzen, sonst spritzt es. Eingabe: C.Move (Maus) oder g.dx, g.dy (Tasten), dazu g.scrub.
    Nach dem Ende g.over und g.stars (1 bis 3).
]]

local ArcadiaNexus = _G.ArcadiaNexus
local C = {}
C.RUB_EVERY = 0.32             -- so oft meldet das Spiel Schrubben (Klang), Sekunden
ArcadiaNexus.ATG_WashGame = C

C.W, C.H       = 560, 340
C.DURATION     = 30
C.SPOTS        = 6
C.RADIUS       = 36            -- Reichweite des Schwamms
C.RUB          = 300           -- so viel Weg braucht ein Fleck
C.MAX_SPEED    = 900           -- schneller reiben hilft nicht
C.KEY_SPEED    = 420
C.PET_X, C.PET_Y, C.PET_R = 280, 178, 112
C.WARN, C.SHAKE = 0.7, 1.1     -- Ankündigung und Dauer des Schüttelns
C.CALM_MIN, C.CALM_MAX = 4.5, 6.5
C.GRACE        = 0.25          -- so lange darf man beim Schütteln noch reiben
C.SPLASH       = 0.35          -- so viel Schmutz kommt durch Spritzen zurück

--- spread: So breit liegen die Flecken (1 = Kreis um das Tier), schmale Tiere brauchen weniger.
function C.New(random, spread)
    random = random or math.random
    local g = { t = 0, x = 80, y = 280, dx = 0, dy = 0, moved = 0, scrub = false, spots = {}, splashes = 0, events = {}, random = random }
    local turn = random(0, 59)
    for i = 1, C.SPOTS do
        local angle = math.rad(turn + (i - 1) * 60)
        local r = C.PET_R * (i % 2 == 0 and 0.45 or 0.78)
        g.spots[i] = { x = C.PET_X + math.cos(angle) * r * (spread or 1), y = C.PET_Y + math.sin(angle) * r, dirt = 1 }
    end
    g.mode, g.modeLeft = "calm", C.CALM_MIN + random() * (C.CALM_MAX - C.CALM_MIN)
    return g
end

--- Schwamm an eine Stelle bewegen (Maus).
function C.Move(g, x, y)
    x, y = math.max(0, math.min(C.W, x)), math.max(0, math.min(C.H, y))
    local dx, dy = x - g.x, y - g.y
    g.moved = g.moved + math.sqrt(dx * dx + dy * dy)
    g.x, g.y = x, y
end

local function Nearest(g)
    local best, dist
    for _, spot in ipairs(g.spots) do
        local dx, dy = spot.x - g.x, spot.y - g.y
        local d = math.sqrt(dx * dx + dy * dy)
        if spot.dirt > 0 and d <= C.RADIUS and (not dist or d < dist) then best, dist = spot, d end
    end
    return best
end

function C.CleanCount(g)
    local n = 0
    for _, spot in ipairs(g.spots) do if spot.dirt <= 0 then n = n + 1 end end
    return n
end

function C.Tick(g, dt)
    if g.over then return end
    g.events = {}
    g.t = g.t + dt
    if g.dx ~= 0 or g.dy ~= 0 then
        local len = math.sqrt(g.dx * g.dx + g.dy * g.dy)
        C.Move(g, g.x + g.dx / len * C.KEY_SPEED * dt, g.y + g.dy / len * C.KEY_SPEED * dt)
    end
    g.modeLeft = g.modeLeft - dt
    if g.modeLeft <= 0 then
        if g.mode == "calm" then g.mode, g.modeLeft = "warn", C.WARN
        elseif g.mode == "warn" then g.mode, g.modeLeft, g.splashed = "shake", C.SHAKE, nil
        else g.mode, g.modeLeft = "calm", C.CALM_MIN + g.random() * (C.CALM_MAX - C.CALM_MIN) end
        g.events[#g.events + 1] = { type = g.mode }
    end
    local way = math.min(g.moved, C.MAX_SPEED * dt)
    g.moved = 0
    if g.scrub and way > 0 then
        if g.mode == "shake" then
            local dx, dy = g.x - C.PET_X, g.y - C.PET_Y
            local onPet = dx * dx + dy * dy <= (C.PET_R + C.RADIUS) ^ 2
            if onPet and not g.splashed and C.SHAKE - g.modeLeft > C.GRACE then
                g.splashed, g.splashes = true, g.splashes + 1
                local spot = g.spots[g.random(1, C.SPOTS)]
                spot.dirt = math.min(1, spot.dirt + C.SPLASH)
                g.events[#g.events + 1] = { type = "splash", x = g.x, y = g.y }
            end
        else
            local spot = Nearest(g)
            if spot then
                spot.dirt = spot.dirt - way / C.RUB
                if g.t >= (g.nextRub or 0) then
                    g.nextRub = g.t + C.RUB_EVERY
                    g.events[#g.events + 1] = { type = "rub" }
                end
                if spot.dirt <= 0 then
                    spot.dirt = 0
                    g.events[#g.events + 1] = { type = "clean", x = spot.x, y = spot.y }
                end
            end
        end
    end
    local clean = C.CleanCount(g)
    if clean == C.SPOTS or g.t >= C.DURATION then
        g.over = true
        g.stars = clean == C.SPOTS and g.splashes <= 1 and 3 or clean >= C.SPOTS - 1 and 2 or 1
    end
end

function C.TimeLeft(g) return math.max(0, C.DURATION - g.t) end

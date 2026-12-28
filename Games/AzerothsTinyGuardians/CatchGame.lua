--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/CatchGame.lua
    Pflege-Spiel „Futter fangen“ (docs/GDD/ATG/01_GDD.md §5). Rein: kein UI. Feld 560 × 340, y wächst nach unten.
    Das Tier läuft unter fallendes Futter und lässt alte Stiefel liegen. Die Leibspeise zählt doppelt.
    Eingabe: g.dir (-1, 0, 1, Tasten) oder g.targetX (Maus). Nach dem Ende g.over und g.stars (1 bis 3).
]]

local ArcadiaNexus = _G.ArcadiaNexus
local C = {}
ArcadiaNexus.ATG_CatchGame = C

C.W, C.H        = 560, 340
C.DURATION      = 30
C.SPEED         = 340          -- Laufgeschwindigkeit des Tiers
C.REACH         = 44           -- halbe Fangbreite
C.CATCH_Y, C.MISS_Y = 262, 306 -- Höhe des Mauls und Boden
C.TOP           = 24
C.COUNT, C.GAP  = 24, 1.12     -- so viele Dinge fallen, Abstand in Sekunden
C.EDGE          = 40
C.VALUE         = { food = 1, treat = 2, boot = -1 }
C.TWO, C.THREE  = 0.5, 0.8     -- Anteil am Möglichen für zwei und drei Sterne

--- Der ganze Durchgang steht vorher fest: Aufeinanderfolgendes liegt so nah, dass jedes Futter erreichbar ist.
function C.New(random)
    random = random or math.random
    local g = { t = 0, x = C.W / 2, dir = 0, items = {}, plan = {}, score = 0, caught = 0, boots = 0, events = {} }
    local kinds = {}
    for i = 1, C.COUNT do kinds[i] = i <= 6 and "boot" or i <= 10 and "treat" or "food" end
    for i = C.COUNT, 2, -1 do
        local j = random(1, i)
        kinds[i], kinds[j] = kinds[j], kinds[i]
    end
    local reach, x, best = C.SPEED * C.GAP * 0.62, C.W / 2, 0
    for i, kind in ipairs(kinds) do
        x = random(math.floor(math.max(C.EDGE, x - reach)), math.floor(math.min(C.W - C.EDGE, x + reach)))
        g.plan[i] = { at = (i - 1) * C.GAP, kind = kind, x = x, vy = 150 + 2 * i }
        best = best + math.max(0, C.VALUE[kind])
    end
    g.best = best
    return g
end

function C.Tick(g, dt)
    if g.over then return end
    g.events = {}
    g.t = g.t + dt
    if g.dir ~= 0 then
        g.x, g.targetX = g.x + g.dir * C.SPEED * dt, nil
    elseif g.targetX then
        local d = g.targetX - g.x
        local step = C.SPEED * dt
        g.x = math.abs(d) <= step and g.targetX or g.x + (d > 0 and step or -step)
    end
    g.x = math.max(C.EDGE, math.min(C.W - C.EDGE, g.x))
    while g.plan[1] and g.plan[1].at <= g.t do
        local item = table.remove(g.plan, 1)
        item.y = C.TOP
        g.items[#g.items + 1] = item
    end
    for i = #g.items, 1, -1 do
        local item = g.items[i]
        item.y = item.y + item.vy * dt
        if item.y >= C.CATCH_Y and item.y < C.MISS_Y and math.abs(item.x - g.x) <= C.REACH then
            table.remove(g.items, i)
            g.score = math.max(0, g.score + C.VALUE[item.kind])
            if item.kind == "boot" then g.boots = g.boots + 1 else g.caught = g.caught + 1 end
            g.events[#g.events + 1] = { type = item.kind, x = item.x, y = item.y }
        elseif item.y >= C.MISS_Y then
            table.remove(g.items, i)
        end
    end
    if g.t >= C.DURATION or (#g.plan == 0 and #g.items == 0) then
        g.over = true
        local share = g.score / g.best
        g.stars = share >= C.THREE and 3 or share >= C.TWO and 2 or 1
    end
end

function C.TimeLeft(g) return math.max(0, C.DURATION - g.t) end

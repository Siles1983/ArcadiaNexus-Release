--[[
    ArcadiaNexus – Snake
    Games/Snake/Themes.lua
    Version: 3.0.0

    Schwierigkeiten und Beutetiere. Die Schlange selbst zeichnet Renderer.lua.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.SNK_Themes = {}
local T = ArcadiaNexus.SNK_Themes

-- Beute im Wechsel, jede zählt gleich
T.PREY = { "snk_mouse", "snk_frog", "snk_egg", "snk_beetle" }

T.DIFFICULTY = {
    easy   = { gridSize = 20, tickRate = 0.18, multiplier = 1 },
    normal = { gridSize = 16, tickRate = 0.12, multiplier = 2 },
    hard   = { gridSize = 10, tickRate = 0.07, multiplier = 4 },
}

function T:NormalizeDifficulty(key)
    return self.DIFFICULTY[key] and key or "easy"
end

function T:GetDiff(diffKey)
    return self.DIFFICULTY[diffKey] or self.DIFFICULTY.easy
end

--- Bild der Beute, die nach `eaten` gefressenen Tieren liegt.
function T:GetPrey(eaten)
    return self.PREY[(eaten or 0) % #self.PREY + 1]
end

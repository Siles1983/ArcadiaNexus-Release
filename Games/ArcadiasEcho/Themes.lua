--[[
    ArcadiaNexus – Arcadia's Echo
    Games/ArcadiasEcho/Themes.lua

    Ein Set aus 16 gemalten Runen (docs/GDD/ArcadiasEcho/01_GDD.md §3). Einfach zeigt 1–4, Normal 1–9, Schwer 1–16.
    Die vier alten Symbolsets sind entfallen; jeder gespeicherte Wert von `theme` ergibt „runes“.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AE_Themes = {}
local T = ArcadiaNexus.AE_Themes

local function Hex(h)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 }
end

T.RUNES = {
    { key = "sun",       art = "ae_rune_01", color = Hex("FFC83A") },
    { key = "bolt",      art = "ae_rune_02", color = Hex("4FC8F0") },
    { key = "eye",       art = "ae_rune_03", color = Hex("B060F0") },
    { key = "tree",      art = "ae_rune_04", color = Hex("6CD04A") },
    { key = "wave",      art = "ae_rune_05", color = Hex("3F7CF0") },
    { key = "flame",     art = "ae_rune_06", color = Hex("FF7A2A") },
    { key = "moon",      art = "ae_rune_07", color = Hex("C8D8F0") },
    { key = "hammer",    art = "ae_rune_08", color = Hex("D88A4A") },
    { key = "skull",     art = "ae_rune_09", color = Hex("F0E4C4") },
    { key = "crown",     art = "ae_rune_10", color = Hex("F0A030") },
    { key = "spiral",    art = "ae_rune_11", color = Hex("30D0B8") },
    { key = "claw",      art = "ae_rune_12", color = Hex("F04040") },
    { key = "key",       art = "ae_rune_13", color = Hex("90A8B8") },
    { key = "star",      art = "ae_rune_14", color = Hex("FF70B0") },
    { key = "arrow",     art = "ae_rune_15", color = Hex("C0E830") },
    { key = "hourglass", art = "ae_rune_16", color = Hex("8070F0") },
}

T.THEMES = { runes = { symbols = T.RUNES } }

-- ============================================================
-- Schwierigkeits-Konfiguration
-- ============================================================
T.DIFFICULTY = {
    easy   = { grid = 2, startLen = 1, label = "Easy",   maxSpeed = 0.4 },
    normal = { grid = 3, startLen = 1, label = "Normal", maxSpeed = 0.3 },
    hard   = { grid = 4, startLen = 1, label = "Hard",   maxSpeed = 0.2 },
}

function T:GetTheme()
    return self.THEMES.runes
end

--- Runen der Schwierigkeit mit Namen in der Sprache des Clients.
function T:GetSymbolsForDiff(_, diffKey)
    local L = ArcadiaNexus.GetLocaleTable("ARCADIASECHO")
    local diff = self:GetDiff(diffKey)
    local result = {}
    for i = 1, diff.grid * diff.grid do
        local rune = self.RUNES[i]
        result[i] = { index = i, art = rune.art, color = rune.color, name = L["rune_" .. rune.key] }
    end
    return result
end

function T:GetDiff(diffKey)
    return self.DIFFICULTY[diffKey] or self.DIFFICULTY.easy
end

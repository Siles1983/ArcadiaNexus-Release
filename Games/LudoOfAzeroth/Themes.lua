--[[
    Ludo of Azeroth – Themes.lua
    Farben der vier Völker: Stormwind, Orgrimmar, Thunder Bluff, Ironforge.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.LOA_Themes = {}
local T = ArcadiaNexus.LOA_Themes

T.DEFAULT = {
    -- Lack der Figuren, Schein im Ziel
    colors = {
        { 0.18, 0.44, 0.88 },
        { 0.85, 0.22, 0.18 },
        { 0.25, 0.66, 0.23 },
        { 0.95, 0.76, 0.19 },
    },
    -- Schrift auf dunklem Holz
    text = {
        { 0.50, 0.69, 1.00 },
        { 1.00, 0.50, 0.45 },
        { 0.50, 0.88, 0.48 },
        { 1.00, 0.85, 0.35 },
    },
    -- Tönung der grauen Start-, Ziel- und Hausfelder
    fields = {
        { 0.30, 0.53, 0.94 },
        { 0.94, 0.28, 0.22 },
        { 0.30, 0.75, 0.27 },
        { 1.00, 0.80, 0.22 },
    },
}

function T:GetTheme(_key)
    return self.DEFAULT
end

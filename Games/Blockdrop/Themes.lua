-- Blockdrop – Games/Blockdrop/Themes.lua
-- Fracht je Form (docs/GDD/Blockdrop/01_GDD.md §3). r/g/b färbt den Landeschatten, bei tint auch das Bild selbst.

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BLD_Themes = {}
local T = ArcadiaNexus.BLD_Themes

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Blockdrop\\assets\\"

T.CARGO = {
    I = { r = 0.42, g = 0.78, b = 0.91, path = ASSET .. "bld_fish" },
    O = { r = 0.94, g = 0.75, b = 0.23, path = ASSET .. "bld_gold" },
    T = { r = 0.72, g = 0.42, b = 0.95, path = ASSET .. "bld_crystal" },
    L = { r = 0.92, g = 0.52, b = 0.22, path = ASSET .. "bld_barrel" },
    J = { r = 0.36, g = 0.56, b = 0.95, path = ASSET .. "bld_crate" },
    S = { r = 0.42, g = 0.74, b = 0.34, path = ASSET .. "bld_sack" },
    Z = { r = 0.92, g = 0.30, b = 0.26, path = ASSET .. "bld_bomb" },
}

local PLAIN = ASSET .. "bld_crate_plain"
T.COLORS = {
    I = { r = 0.31, g = 0.82, b = 0.94, path = PLAIN, tint = true },
    O = { r = 0.96, g = 0.78, b = 0.20, path = PLAIN, tint = true },
    T = { r = 0.71, g = 0.36, b = 0.94, path = PLAIN, tint = true },
    L = { r = 0.94, g = 0.54, b = 0.19, path = PLAIN, tint = true },
    J = { r = 0.23, g = 0.45, b = 0.94, path = PLAIN, tint = true },
    S = { r = 0.35, g = 0.75, b = 0.28, path = PLAIN, tint = true },
    Z = { r = 0.93, g = 0.25, b = 0.22, path = PLAIN, tint = true },
}

function T:Get(themeID)
    return themeID == "COLORS" and self.COLORS or self.CARGO
end

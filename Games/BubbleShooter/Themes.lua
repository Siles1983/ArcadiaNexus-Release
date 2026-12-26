--[[
    ArcadiaNexus – Arcane Barrage
    Games/BubbleShooter/Themes.lua

    Bilder und Farben der Kugeln, Reihenfolge wie in Logic.lua: sechs Energien, Runenstein, Energiekern.
    Es gibt nur noch das gemalte Set; ein früher gespeichertes Thema wird nicht mehr ausgewertet.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BS_Themes = {}
local T = ArcadiaNexus.BS_Themes

T.ORBS = {
    { art = "ab_orb_ley",   color = { 0.74, 0.42, 1.00 } },
    { art = "ab_orb_fel",   color = { 0.50, 0.92, 0.22 } },
    { art = "ab_orb_light", color = { 1.00, 0.80, 0.26 } },
    { art = "ab_orb_frost", color = { 0.36, 0.72, 1.00 } },
    { art = "ab_orb_ember", color = { 1.00, 0.42, 0.16 } },
    { art = "ab_orb_void",  color = { 0.62, 0.30, 0.86 } },
    { art = "ab_orb_stone", color = { 0.62, 0.60, 0.66 }, plain = true },
    { art = "ab_orb_core",  color = { 0.24, 0.92, 0.88 } },
}

--- Farbblind-Modus: dieselben Zeichen in Weiß auf dunkler Kugel. Der Runenstein ist schon farblos.
function T:OrbArt(color, colorblind)
    local orb = self.ORBS[color] or self.ORBS[1]
    return colorblind and not orb.plain and orb.art .. "_cb" or orb.art
end

function T:Color(color)
    return (self.ORBS[color] or self.ORBS[1]).color
end

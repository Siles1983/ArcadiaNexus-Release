local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Runes.lua
-- Runenkatalog von Titan's Seal (docs/GDD/TitansSeal/02_GDD.md §6, 03 §2).
-- Native Atlas-Runen Rune-01..08 (light/dark); Fallback auf die Runen-Icons INV_Misc_Rune_01..08, falls der Atlas
-- im Client fehlt (Muster Nether Bound, Games/Hangman/Renderer.lua). Namen nur für Tooltip und Anleitung.

local Runes = { COUNT = 8 }
ArcadiaNexus.TS_Runes = Runes

function Runes.Atlas(index, variant)
    return string.format("Rune-%02d-%s", index, variant or "light")
end

function Runes.Icon(index)
    return "Interface\\Icons\\INV_Misc_Rune_0" .. index
end

--- Setzt Rune `index` auf die Textur; liefert true, wenn der native Atlas verwendet wurde.
function Runes.Apply(tex, index, variant)
    if not tex or type(index) ~= "number" or index < 1 or index > Runes.COUNT then return false end
    local atlas = Runes.Atlas(index, variant)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
        tex:SetAtlas(atlas)
        return true
    end
    tex:SetTexture(Runes.Icon(index))
    return false
end

function Runes.Name(index)
    local L = ArcadiaNexus.GetLocaleTable("TITANSSEAL")
    return L["rune_" .. tostring(index)] or tostring(index)
end

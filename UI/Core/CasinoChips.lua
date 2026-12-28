local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – UI/Core/CasinoChips.lua
-- Gemeinsame Casino-Chips (Gallywix-Slotmachine 02 §8.3, E-GS4/E-GS5): die vier Atlanten unter Shared/Chips mit je
-- 3 × 3 Varianten. TexCoords 1:1 aus Games/Blackjack/Renderer.lua übernommen; Blackjack nutzt seit Runde 8 diesen
-- Baustein, HigherOrLower ebenso, ShellGame seit Runde 9 (mit eigenen Werten je Kapital).

local UI = ArcadiaNexus.UI
local CHIPS = "Interface\\AddOns\\ArcadiaNexus\\Shared\\Chips\\"

local CC = {}
UI.CasinoChips = CC

-- { left, right, top, bottom } je Variante
CC.ATLAS = {
    green = {
        file = CHIPS .. "chip_atlas_green",
        coords = {
            {0.0430,0.2930,0.0391,0.2891}, {0.3711,0.6250,0.0391,0.2891}, {0.7031,0.9531,0.0391,0.2891},
            {0.0430,0.2930,0.3711,0.6172}, {0.3711,0.6250,0.3711,0.6172}, {0.7031,0.9531,0.3711,0.6172},
            {0.0430,0.2930,0.6992,0.9453}, {0.3711,0.6250,0.6992,0.9453}, {0.7031,0.9531,0.6992,0.9453},
        },
    },
    red = {
        file = CHIPS .. "chip_atlas_red",
        coords = {
            {0.0430,0.2969,0.0352,0.2891}, {0.3711,0.6250,0.0352,0.2891}, {0.7031,0.9531,0.0352,0.2891},
            {0.0430,0.2969,0.3711,0.6211}, {0.3711,0.6250,0.3711,0.6211}, {0.7031,0.9531,0.3711,0.6211},
            {0.0430,0.2969,0.6953,0.9492}, {0.3711,0.6250,0.6953,0.9492}, {0.7031,0.9531,0.6953,0.9492},
        },
    },
    blue = {
        file = CHIPS .. "chip_atlas_blue",
        coords = {
            {0.0508,0.2930,0.0430,0.2891}, {0.3789,0.6211,0.0430,0.2891}, {0.7070,0.9492,0.0430,0.2891},
            {0.0508,0.2930,0.3750,0.6172}, {0.3789,0.6211,0.3750,0.6172}, {0.7070,0.9492,0.3750,0.6172},
            {0.0508,0.2930,0.6992,0.9453}, {0.3789,0.6211,0.6992,0.9453}, {0.7070,0.9492,0.6992,0.9453},
        },
    },
    yellow = {
        file = CHIPS .. "chip_atlas_yellow",
        coords = {
            {0.0508,0.2930,0.0469,0.2891}, {0.3789,0.6250,0.0469,0.2891}, {0.7070,0.9492,0.0469,0.2891},
            {0.0508,0.2930,0.3750,0.6172}, {0.3789,0.6250,0.3750,0.6172}, {0.7070,0.9492,0.3750,0.6172},
            {0.0508,0.2930,0.7031,0.9453}, {0.3789,0.6250,0.7031,0.9453}, {0.7070,0.9492,0.7031,0.9453},
        },
    },
}

-- Werte je Farbe, vom größten zum kleinsten
CC.VALUES = {
    { color = "yellow", value = 500 }, { color = "blue", value = 100 }, { color = "red", value = 50 }, { color = "green", value = 25 },
}

--- Zerlegt einen Betrag in möglichst wenige Chips, große zuerst: { "blue", "green" } für 125.
--- `limit` begrenzt die gezeigten Chips; ein Rest unter 25 bleibt ohne Chip.
function CC.Split(amount, limit)
    local out = {}
    for _, c in ipairs(CC.VALUES) do
        while amount >= c.value and (not limit or #out < limit) do
            amount = amount - c.value
            out[#out + 1] = c.color
        end
    end
    return out
end

--- Setzt Atlas und Variante auf eine Textur. `variant` 1–9; ohne Angabe zufällig (nur Optik).
function CC.SetVariant(tex, color, variant)
    local atlas = CC.ATLAS[color]
    if not (tex and atlas) then return false end
    local c = atlas.coords[variant or math.random(1, #atlas.coords)] or atlas.coords[1]
    tex:SetTexture(atlas.file)
    tex:SetTexCoord(c[1], c[2], c[3], c[4])
    return true
end

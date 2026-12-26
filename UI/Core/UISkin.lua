local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus
    UI/Core/UISkin.lua

    Gemeinsame Optik-Bausteine im Stil der WoW-Erfolge (PLAN_BIBLIOTHEK_FEINSCHLIFF, E-BF2/E-BF3).
    Ersetzt die grüne Textur UI-Achievement-Category-Highlight, die für schmale Listenzeilen gedacht ist und auf großen
    Flächen nur teilweise leuchtet.

    Exportiert:
        UI.CreateRedBar(frame) → { links, rechts, mitte }   roter Balken, 23 px hoch, oben am Frame (2 px Abstand)
        UI.SetPlusMinus(icon, open)                         Symbol am Balken: Minus = offen, Plus = zu
        UI.CreateGoldHover(frame, l, t, r, b)               Goldschimmer beim Überfahren; Einzüge optional (Standard 0)
        UI.CreateGoldActive(frame, l, t, r, b)              Goldton für den aktiven Eintrag, stärker; SetAlpha(0|1)
        UI.CreateRowHover(frame, rowBG)                     dasselbe in der Form einer Leder-Listenzeile
        UI.CreateRowActive(frame, rowBG)                    (UI-Achievement-Category-Background), deckungsgleich mit rowBG
        UI.CreateHubBackground(frame, area)                 Hintergrund aller Reiter und des Rasters (auch frame._hubBg)
]]

local UI = ArcadiaNexus.UI

local TEX_STATS = "Interface\\AchievementFrame\\UI-Achievement-Stat-Buttons"
local TEX_ROW   = "Interface\\AchievementFrame\\UI-Achievement-Category-Background"

-- Hintergrund der Reiter: Pergament der WoW-Statistik, abgedunkelt. Höher = heller (1 = wie im Client).
local TEX_BG   = "Interface\\AchievementFrame\\UI-Achievement-StatsBackground"
local BG_SHADE = 0.45

-- Deckkraft auf ebenen Flächen (Kacheln, Balken, Knöpfe)
local HOVER_ALPHA, ACTIVE_ALPHA = 0.12, 0.24
-- Aufhellung der Leder-Zeilen; die dunkle Textur braucht kräftigere Werte
local ROW_HOVER  = { 0.70, 0.50, 0.18 }
local ROW_ACTIVE = { 1.00, 0.76, 0.30 }

--- Roter Balken wie die Überschriften im WoW-Statistikfenster. TexCoords aus Blizzards AchievementStatTemplate.
function UI.CreateRedBar(frame)
    local function Part(left, right)
        local t = frame:CreateTexture(nil, "BACKGROUND")
        t:SetTexture(TEX_STATS)
        t:SetTexCoord(left, right, 0, 0.1796875)
        t:SetSize(23, 23)
        return t
    end
    local l, r, m = Part(0, 0.08984375), Part(0.91015625, 1), Part(0.08984375, 0.91015625)
    l:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -2)
    r:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -2)
    m:SetPoint("TOPLEFT", l, "TOPRIGHT", 0, 0)
    m:SetPoint("TOPRIGHT", r, "TOPLEFT", 0, 0)
    return { l, r, m }
end

--- Einheitlicher Hintergrund (PLAN_HUB_FEINSCHLIFF Schritt 4). Füllt `area` (Standard: frame) bis an den Goldrahmen, gehört
--- aber `frame` und verschwindet mit ihm. Laufende Spiele behalten so den Hintergrund des Inhaltsbereichs.
function UI.CreateHubBackground(frame, area)
    area = area or frame
    local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetTexture(TEX_BG)
    bg:SetPoint("TOPLEFT", area, "TOPLEFT", 3, -3)
    bg:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -3, 3)
    bg:SetVertexColor(BG_SHADE, BG_SHADE, BG_SHADE)
    frame._hubBg = bg
    return bg
end

function UI.SetPlusMinus(icon, open)
    icon:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
end

local function Flat(frame, layer, alpha, l, t, r, b)
    local tex = frame:CreateTexture(nil, layer, nil, 0)
    tex:SetColorTexture(1, 0.75, 0.3, alpha)
    tex:SetPoint("TOPLEFT", frame, "TOPLEFT", l or 0, -(t or 0))
    tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(r or 0), b or 0)
    tex:SetBlendMode("ADD")
    return tex
end

function UI.CreateGoldHover(frame, l, t, r, b)
    return Flat(frame, "HIGHLIGHT", HOVER_ALPHA, l, t, r, b)
end

function UI.CreateGoldActive(frame, l, t, r, b)
    local tex = Flat(frame, "ARTWORK", ACTIVE_ALPHA, l, t, r, b)
    tex:SetAlpha(0)
    return tex
end

local function Row(frame, layer, rowBG, c)
    local tex = frame:CreateTexture(nil, layer, nil, 0)
    tex:SetTexture(TEX_ROW)
    tex:SetTexCoord(0, 0.6640625, 0, 1)
    tex:SetAllPoints(rowBG)
    tex:SetBlendMode("ADD")
    tex:SetVertexColor(c[1], c[2], c[3])
    return tex
end

function UI.CreateRowHover(frame, rowBG)
    return Row(frame, "HIGHLIGHT", rowBG, ROW_HOVER)
end

function UI.CreateRowActive(frame, rowBG)
    local tex = Row(frame, "ARTWORK", rowBG, ROW_ACTIVE)
    tex:SetAlpha(0)
    return tex
end

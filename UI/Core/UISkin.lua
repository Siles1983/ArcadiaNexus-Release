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
        UI.CreatePlaque(parent) → frame                     kleine rot-goldene Plakette („Neu“, Zahl am Reiter): SetLabel(text)
        UI.CreateTileSizeSlider(parent, range, columns, onChange, tipTitle, tipText) → box
                                                            Regler „Spalten je Reihe“, rechts = größer; range = { MIN, MAX };
                                                            box:SetColumns(n) ohne onChange; Maße UI.TILE_SIZE_W/H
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

--- Nimmt keine Maus, Klicks landen auf dem Element darunter. Die Breite folgt dem Text.
function UI.CreatePlaque(parent)
    local plaque = CreateFrame("Frame", nil, parent)
    plaque:SetFrameLevel(parent:GetFrameLevel() + 3)
    local edge = plaque:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints(plaque)
    edge:SetColorTexture(0.90, 0.75, 0.30, 1)
    local fill = plaque:CreateTexture(nil, "BORDER")
    fill:SetPoint("TOPLEFT", plaque, "TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", plaque, "BOTTOMRIGHT", -1, 1)
    fill:SetColorTexture(0.50, 0.04, 0.02, 1)
    local text = plaque:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    text:SetPoint("CENTER", plaque, "CENTER", 0, 0)
    plaque._text = text
    function plaque:SetLabel(label)
        text:SetText(label)
        self:SetSize(math.ceil(text:GetStringWidth() or 24) + 10, 16)
    end
    return plaque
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

-- ============================================================
-- KACHELGRÖSSE (Bibliothek und Sammlungen)
-- ============================================================
-- Links neun kleine Felder, rechts vier große, dazwischen der WoW-Regler, alles in einer dunklen Box mit goldenem Rand.
-- Die Symbole sind Farbflächen (scharf auf jeder Skalierung). Der Wert ist gespiegelt, damit rechts = größer ist.
UI.TILE_SIZE_W, UI.TILE_SIZE_H = 140, 22
local SIZE_PAD = 8 -- Innenabstand der Symbole
local GOLD = { 0.90, 0.75, 0.30 }

-- Raster-Symbol aus n × n Feldern, senkrecht mittig an einer Seite von box
local function FieldIcon(box, side, n, field, gap)
    local size = n * field + (n - 1) * gap
    local left = side == "LEFT" and SIZE_PAD or UI.TILE_SIZE_W - SIZE_PAD - size
    local icon = {}
    for row = 0, n - 1 do
        for col = 0, n - 1 do
            local t = box:CreateTexture(nil, "ARTWORK")
            t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
            t:SetSize(field, field)
            t:SetPoint("TOPLEFT", box, "TOPLEFT", left + col * (field + gap),
                -((UI.TILE_SIZE_H - size) / 2 + row * (field + gap)))
            icon[#icon + 1] = t
        end
    end
    return icon
end

function UI.CreateTileSizeSlider(parent, range, columns, onChange, tipTitle, tipText)
    local function Mirror(n) return range.MIN + range.MAX - n end
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetSize(UI.TILE_SIZE_W, UI.TILE_SIZE_H)
    box._small = FieldIcon(box, "LEFT", 3, 3, 2)
    box._large = FieldIcon(box, "RIGHT", 2, 6, 2)

    -- Box um Symbole und Regler: hebt sie vom Pergament ab
    box:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    box:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
    box:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.8)

    local slider = UI.CreateSlider(box, "", range.MIN, range.MAX, 1, Mirror(columns), function(v)
        onChange(Mirror(math.floor(v + 0.5)))
    end)
    -- 13 und 14 px: Breite der Symbole; dazwischen 7 px Luft
    slider:SetPoint("LEFT", box, "LEFT", SIZE_PAD + 13 + 7, 0)
    slider:SetPoint("RIGHT", box, "RIGHT", -(SIZE_PAD + 14 + 7), 0)
    slider._label:Hide()
    slider._valFS:Hide()
    slider._padSkip = true -- die Fokus-Navigation bedient keine Regler
    slider:SetScript("OnEnter", function(self) UI.ShowFrameTooltip(self, tipTitle, tipText) end)
    slider:SetScript("OnLeave", function() UI.HideFrameTooltip() end)
    box._slider = slider
    function box:SetColumns(n) slider:SetValue(Mirror(n)) end
    return box
end

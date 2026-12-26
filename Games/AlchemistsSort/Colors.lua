-- ============================================================
--  AlchemistsSort – Colors.lua
--  Farb-Definitionen: ID → { r, g, b }
--  Reine SetVertexColor-Farben; die Muster der Tränke (Assets/als_pat_*) sind neutral grau.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.ALS_Colors = {}
local C = ArcadiaNexus.ALS_Colors

-- Geordnete Palette (Index = Reihenfolge der Einführung je Level-Bereich)
C.PALETTE = { "RED", "BLUE", "GREEN", "YELLOW", "PURPLE", "ORANGE", "CYAN", "PINK" }

-- RGB-Tabellen
C.RED    = { 0.851, 0.216, 0.169 }  -- D9372B
C.BLUE   = { 0.184, 0.388, 0.788 }  -- 2F63C9
C.GREEN  = { 0.247, 0.659, 0.227 }  -- 3FA83A
C.YELLOW = { 0.941, 0.773, 0.192 }  -- F0C531
C.PURPLE = { 0.557, 0.247, 0.769 }  -- 8E3FC4
C.ORANGE = { 0.910, 0.510, 0.165 }  -- E8822A
C.CYAN   = { 0.247, 0.761, 0.812 }  -- 3FC2CF
C.PINK   = { 0.886, 0.439, 0.624 }  -- E2709F

-- Shake-Farbe für ungültigen Zug
C.SHAKE_COLOR = { 1.0, 0.2, 0.2 }  -- rot

-- Lookup: colorID → RGB
function C:Get(colorID)
    return C[colorID] or { 0.5, 0.5, 0.5 }
end

-- Anzahl Farben für einen Level-Bereich
-- Fixed catalog 1–1000, then 8 colors for every later random level.
-- Bands match _tools/build_als_catalog.py.
function C:GetColorCount(levelNum)
    if levelNum <= 40  then return 3
    elseif levelNum <= 120 then return 4
    elseif levelNum <= 250 then return 5
    elseif levelNum <= 450 then return 6
    elseif levelNum <= 700 then return 7
    else                        return 8
    end
end

-- Farb-Subset für gegebene Anzahl (ersten N aus Palette)
function C:GetPalette(n)
    local result = {}
    for i = 1, math.min(n, #C.PALETTE) do
        result[i] = C.PALETTE[i]
    end
    return result
end

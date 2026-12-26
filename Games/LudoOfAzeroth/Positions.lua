--[[
    Ludo of Azeroth – Positions.lua
    Lage der Felder im Fenster (Öffnung 560 × 436, TOPLEFT, y nach unten positiv): Raster 11 × 11 zu 38 px.
    Alle Werte sind Feldmitten. Vorschau und Prüfung: docs/GDD/LudoOfAzeroth/bau_vorlagen.py
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.LOA_Positions = {}
local P = ArcadiaNexus.LOA_Positions

P.CELL = 38
local LEFT, TOP = 8, 9

--- Mitte der Zelle in Spalte s und Zeile z, beide ab 1.
function P:Cell(s, z)
    return { x = LEFT + self.CELL * (s - 0.5), y = TOP + self.CELL * (z - 0.5) }
end

local function Cells(list)
    local out = {}
    for i, cell in ipairs(list) do out[i] = P:Cell(cell[1], cell[2]) end
    return out
end

P.MAIN = Cells({
    { 7, 1 }, { 7, 2 }, { 7, 3 }, { 7, 4 }, { 7, 5 }, { 8, 5 }, { 9, 5 }, { 10, 5 }, { 11, 5 }, { 11, 6 },
    { 11, 7 }, { 10, 7 }, { 9, 7 }, { 8, 7 }, { 7, 7 }, { 7, 8 }, { 7, 9 }, { 7, 10 }, { 7, 11 }, { 6, 11 },
    { 5, 11 }, { 5, 10 }, { 5, 9 }, { 5, 8 }, { 5, 7 }, { 4, 7 }, { 3, 7 }, { 2, 7 }, { 1, 7 }, { 1, 6 },
    { 1, 5 }, { 2, 5 }, { 3, 5 }, { 4, 5 }, { 5, 5 }, { 5, 4 }, { 5, 3 }, { 5, 2 }, { 5, 1 }, { 6, 1 },
})

-- Reihenfolge der Völker: Stormwind, Orgrimmar, Thunder Bluff, Ironforge
P.HOME = {
    Cells({ { 2, 6 }, { 3, 6 }, { 4, 6 }, { 5, 6 } }),
    Cells({ { 6, 2 }, { 6, 3 }, { 6, 4 }, { 6, 5 } }),
    Cells({ { 6, 10 }, { 6, 9 }, { 6, 8 }, { 6, 7 } }),
    Cells({ { 10, 6 }, { 9, 6 }, { 8, 6 }, { 7, 6 } }),
}

P.BASE = {}
for color, corner in ipairs({ { 2, 2 }, { 9, 2 }, { 2, 9 }, { 9, 9 } }) do
    local s, z = corner[1], corner[2]
    P.BASE[color] = Cells({ { s, z }, { s + 1, z }, { s, z + 1 }, { s + 1, z + 1 } })
end

P.DICE = { x = 495, y = 198 }

function P:GetMain(globalIdx)
    return self.MAIN[globalIdx]
end

function P:GetHome(colorIdx, slot)
    local t = self.HOME[colorIdx]
    return t and t[slot]
end

function P:GetBase(colorIdx, slot)
    local t = self.BASE[colorIdx]
    return t and t[slot]
end

function P:GetDice()
    return self.DICE
end

function P:GetPixelPos(colorIdx, relPos, baseSlot)
    if relPos == 0 then
        return self:GetBase(colorIdx, baseSlot or 1)
    end

    local board = ArcadiaNexus.LOA_Board
    if not board then return nil end

    if relPos <= 40 then
        local globalIdx = board:GetMainGlobalIdx(colorIdx, relPos)
        return self:GetMain(globalIdx)
    end

    if relPos <= 44 then
        return self:GetHome(colorIdx, relPos - 40)
    end

    return nil
end

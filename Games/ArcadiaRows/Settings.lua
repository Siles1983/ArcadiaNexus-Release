--[[
    Gaming Hub
    Games/ArcadiaRows/Settings.lua
    Version: 1.0.0

    Identische Struktur wie TicTacToe/Settings.lua.
    Namespace: ArcadiaNexus.AR_Settings
    SavedVariable-Key: "ArcadiaRows"
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AR_Settings = {}

local S = ArcadiaNexus.AR_Settings

-- ============================================================
-- Defaults
-- ============================================================

S.Defaults = {
    -- Symbole
    symbolMode       = "STANDARD",  -- "STANDARD" | "FACTION"
    symbolAutoDetect = true,         -- bei FACTION: eigene Münze nach der Charakter-Fraktion
    player1Symbol    = "ALLIANCE",   -- bei FACTION ohne Automatik: "ALLIANCE" | "HORDE"

    -- Sound
    soundEnabled = true,
    soundOnDrop  = true,
    soundOnPop   = true,
    soundOnWin   = true,
    soundOnLoss  = true,
    soundOnDraw  = true,

    -- Anzeige
    instantDrops = false,

    -- Regeln (nur Hotseat / KI; MATCH ignoriert Pop-out)
    popOut = false,
}

-- ============================================================
-- DB-Zugriff
-- ============================================================

local DB_KEY = "ARCADIAROWS"
local P = ArcadiaNexus.Persistence

local function GetDB()
    return P:GetGameSettings(DB_KEY)
end

-- ============================================================
-- PUBLIC API: Get / Set / Reset
-- ============================================================

function S:Get(key)
    local db = GetDB()
    if db[key] ~= nil then
        return db[key]
    end
    return self.Defaults[key]
end

function S:Set(key, value)
    local db = GetDB()
    db[key]  = value
    self:_EnforceRules(key)
end

function S:Reset()
    local db = GetDB()
    for k, _ in pairs(self.Defaults) do
        db[k] = nil
    end
end

function S:GetAll()
    local result = {}
    for k, _ in pairs(self.Defaults) do
        result[k] = self:Get(k)
    end
    return result
end

-- ============================================================
-- AUSSCHLUSS-REGELN (identisch zu TicTacToe)
-- ============================================================

function S:_EnforceRules(changedKey)
    local db = GetDB()

    -- Sounds: Master aus → alle Einzel-Sounds aus
    if changedKey == "soundEnabled" and db["soundEnabled"] == false then
        db["soundOnDrop"] = false
        db["soundOnPop"]  = false
        db["soundOnWin"]  = false
        db["soundOnLoss"] = false
        db["soundOnDraw"] = false
    end

    -- Einzel-Sound ein → Master muss an sein
    if (changedKey == "soundOnDrop" or changedKey == "soundOnPop"
        or changedKey == "soundOnWin" or changedKey == "soundOnLoss" or changedKey == "soundOnDraw")
        and db[changedKey] == true then
        db["soundEnabled"] = true
    end
end

function S:GetPuzzleIndex(diff)
    local db = GetDB()
    db.puzzleIndex = db.puzzleIndex or {}
    return db.puzzleIndex[diff] or 1
end

function S:SetPuzzleIndex(diff, idx)
    local db = GetDB()
    db.puzzleIndex = db.puzzleIndex or {}
    db.puzzleIndex[diff] = idx
end

function S:GetPuzzlesSolved()
    local db = GetDB()
    return db.puzzlesSolved or 0
end

function S:IncrementPuzzlesSolved()
    local db = GetDB()
    db.puzzlesSolved = (db.puzzlesSolved or 0) + 1
    return db.puzzlesSolved
end

function S:GetPopWins()
    local db = GetDB()
    return db.popWins or 0
end

function S:IncrementPopWins()
    local db = GetDB()
    db.popWins = (db.popWins or 0) + 1
    return db.popWins
end

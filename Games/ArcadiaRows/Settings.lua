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

--- Laufender Zähler. Jede Buchung schreibt seinen Stand auch in die Bestenliste, dort steht darum nie mehr als hier.
--- Ausnahme: Die Übernahme aus 1.2.4 bringt nur die Bestenliste mit, der Zähler begann danach wieder bei 0. Der
--- mitgebrachte Stand kommt dann einmal dazu; danach ist der Zähler wieder der größere Wert.
local function Counter(key, stat)
    local db = GetDB()
    local own, carried = db[key] or 0, 0
    for _, entry in ipairs(ArcadiaNexus.ScoreManager:GetAllEntries("ARCADIAROWS")) do
        local value = entry.customStats and entry.customStats[stat]
        if type(value) == "number" and value > carried then carried = value end
    end
    if carried > own then
        own = own + carried
        db[key] = own
    end
    return own
end

local function Increment(key, stat)
    local value = Counter(key, stat) + 1
    GetDB()[key] = value
    return value
end

function S:GetPuzzlesSolved() return Counter("puzzlesSolved", "puzzleSolved") end
function S:IncrementPuzzlesSolved() return Increment("puzzlesSolved", "puzzleSolved") end
function S:GetPopWins() return Counter("popWins", "popWins") end
function S:IncrementPopWins() return Increment("popWins", "popWins") end

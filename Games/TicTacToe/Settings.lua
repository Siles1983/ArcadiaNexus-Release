--[[
    Gaming Hub
    Games/TicTacToe/Settings.lua
    Version: 1.0.0

    Verantwortlichkeiten:
      - Default-Werte definieren
      - Einstellungen lesen / schreiben (ArcadiaNexusData)
      - Gegenseitige Ausschluss-Regeln durchsetzen
      - Keinerlei UI-Code

    Zugriff von außen NUR über die öffentliche API:
      ArcadiaNexus.TicTacToeSettings:Get(key)
      ArcadiaNexus.TicTacToeSettings:Set(key, value)
      ArcadiaNexus.TicTacToeSettings:Reset()
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.TicTacToeSettings = {}

local S = ArcadiaNexus.TicTacToeSettings

-- ============================================================
-- DEFAULTS
-- ============================================================

S.Defaults = {

    -- === SYMBOLE ===
    -- Welches Symbol-Set wird genutzt?
    -- Werte: "STANDARD" | "FACTION"
    symbolMode = "STANDARD",

    -- Bei symbolMode = "FACTION": eigener Stein, wenn symbolAutoDetect aus ist
    -- Werte: "ALLIANCE" | "HORDE"
    player1Symbol = "ALLIANCE",

    -- Bei symbolMode = "FACTION": eigenen Stein nach der Charakter-Fraktion wählen?
    symbolAutoDetect = true,

    -- === SOUNDS ===
    -- Sounds generell aktiv?
    soundEnabled = true,

    -- Einzelne Sound-Events (nur relevant wenn soundEnabled = true)
    soundOnWin  = true,
    soundOnLoss = true,
    soundOnDraw = true,
    soundOnPlace = true,
}

-- ============================================================
-- INTERNE HILFSFUNKTION: DB-Pfad sicherstellen
-- ============================================================

local DB_KEY = "TICTACTOE"
local P = ArcadiaNexus.Persistence

local function GetDB()
    return P:GetGameSettings(DB_KEY)
end

-- ============================================================
-- PUBLIC API: Get
-- ============================================================

function S:Get(key)
    local db = GetDB()
    if db[key] ~= nil then
        return db[key]
    end
    return S.Defaults[key]
end

-- ============================================================
-- PUBLIC API: Set
-- Schreibt den Wert und erzwingt danach Ausschluss-Regeln.
-- ============================================================

function S:Set(key, value)
    local db = GetDB()
    db[key] = value
    self:_EnforceRules(key)
end

-- ============================================================
-- PUBLIC API: Reset
-- Setzt alle TicTacToe-Einstellungen auf Defaults zurück: Die Werte werden gelöscht, Get liefert dann die Defaults
-- (PLAN_AUDIT_2026-11-22, G-26; vorher wurden die Defaults fest in die DB geschrieben).
-- ============================================================

function S:Reset()
    local db = GetDB()
    for k in pairs(S.Defaults) do
        db[k] = nil
    end
end

-- ============================================================
-- PUBLIC API: GetAll
-- Gibt eine flache Kopie aller aktuellen Einstellungen zurück.
-- Nützlich für die UI, damit sie alles in einem Rutsch lesen kann.
-- ============================================================

function S:GetAll()
    local result = {}
    for k, _ in pairs(S.Defaults) do
        result[k] = self:Get(k)
    end
    return result
end

-- ============================================================
-- INTERNE AUSSCHLUSS-REGELN
-- Wird nach jedem Set() aufgerufen.
-- ============================================================

function S:_EnforceRules(changedKey)

    local db = GetDB()

    -- ── Regel 1: Sounds generell deaktiviert → alle Einzel-Sounds aus ──
    if changedKey == "soundEnabled" and db["soundEnabled"] == false then
        db["soundOnWin"]  = false
        db["soundOnLoss"] = false
        db["soundOnDraw"] = false
        db["soundOnPlace"] = false
    end

    -- ── Regel 2: Ein Einzel-Sound aktiviert → soundEnabled muss true sein ──
    if (changedKey == "soundOnWin" or changedKey == "soundOnLoss"
        or changedKey == "soundOnDraw" or changedKey == "soundOnPlace")
        and db[changedKey] == true then
        db["soundEnabled"] = true
    end
end

-- S:Init (Defaults in die DB schreiben) entfällt: ungenutzt, Get liefert die Defaults selbst (G-26).

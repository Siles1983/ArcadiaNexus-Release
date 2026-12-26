local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/Settings.lua
-- Einstellungen, der eine Spielstand und offene Ergebnisse von Rune Puzzle unter gameSettings.RUNEPUZZLE
-- (nur über Persistence, docs/GDD/RunePuzzle/02_Umsetzungsvertrag.md §4/§7).

local S = {}
ArcadiaNexus.RP_Settings = S

local DB_KEY = "RUNEPUZZLE"
local P = ArcadiaNexus.Persistence

S.MAX_SLOTS = 1
S.Defaults = {
    soundEnabled    = true,
    soundOnPlace    = true,
    soundOnClear    = true,
    soundOnCombo    = true,
    soundOnGameOver = true,
    reducedMotion   = false,
    particles       = true,
}

local function GetDB() return P:GetGameSettings(DB_KEY) end

local function Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = Copy(x) end
    return out
end
S.Copy = Copy

function S:Get(key)
    local v = GetDB()[key]
    if v == nil then return self.Defaults[key] end
    return v
end

function S:Set(key, value)
    if self.Defaults[key] == nil or type(value) ~= type(self.Defaults[key]) then return false end
    P:SetGameSetting(DB_KEY, key, value)
    return true
end

function S:GetAll()
    local t = {}
    for k in pairs(self.Defaults) do t[k] = self:Get(k) end
    return t
end

--- Alle Einstellungen auf Standard; Spielstand und offene Ergebnisse bleiben.
function S:Reset()
    local db = GetDB()
    for k in pairs(self.Defaults) do db[k] = nil end
end

-- ── Spielstand (1 Platz) ─────────────────────────────────────
function S:LoadSlot(slot)
    if slot ~= nil and slot ~= 1 then return nil end
    local slots = GetDB().slots
    return type(slots) == "table" and slots[1] or nil
end
function S:LoadSave() return self:LoadSlot(1) end

function S:SaveSlot(slot, save)
    if (slot ~= nil and slot ~= 1) or type(save) ~= "table" then return false end
    local db = GetDB()
    if db.slots ~= nil and type(db.slots) ~= "table" then return false end
    local copy = Copy(save)
    copy.timestamp = time and time() or 0
    db.slots = { [1] = copy }
    return true
end

function S:DeleteSlot(slot)
    if slot ~= nil and slot ~= 1 then return false end
    local db = GetDB()
    if type(db.slots) == "table" then db.slots[1] = nil end
    return true
end

-- ── Offene Ergebnisse (V4) ───────────────────────────────────
--- Offenes Ergebnis sichern. true nur, wenn es wirklich abgelegt ist; ein fremder Wert bleibt unangetastet.
function S:SavePending(data)
    local db = GetDB()
    if db.pendingResults == nil then db.pendingResults = {} end
    if type(db.pendingResults) ~= "table" or type(data) ~= "table" or data.runId == nil then return false end
    db.pendingResults[data.runId] = Copy(data)
    return true
end
function S:GetPending()
    local p = GetDB().pendingResults
    return type(p) == "table" and p or {}
end
function S:ClearPending(runId)
    local p = GetDB().pendingResults
    if type(p) == "table" then p[runId] = nil end
end

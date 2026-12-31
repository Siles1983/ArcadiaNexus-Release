--[[
    Gaming Hub
    Games/Chess/Settings.lua
    Version: 1.0.0
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.Chess_Settings = {}
local S = ArcadiaNexus.Chess_Settings

S.Defaults = {
    difficulty           = "easy",
    soundEnabled         = true,
    soundOnMove          = true,
    soundOnCaptureEnemy  = true,
    soundOnCaptureOwn    = true,
    soundOnCheck         = true,
    soundOnWin           = true,
    soundOnLoss          = true,
    soundOnDraw          = true,
}

local DB_KEY = "CHESS"
local P = ArcadiaNexus.Persistence

local function GetDB()
    return P:GetGameSettings(DB_KEY)
end

function S:Get(key)
    local db = GetDB()
    if db[key] ~= nil then return db[key] end
    return self.Defaults[key]
end

function S:Set(key, value) P:SetGameSetting(DB_KEY, key, value) end

function S:Reset()
    local db = GetDB()
    for k in pairs(self.Defaults) do db[k] = nil end
end

function S:GetAll()
    local r = {}
    for k in pairs(self.Defaults) do r[k] = self:Get(k) end
    return r
end

-- ============================================================
-- Spielstand (Roadmap 1.25, Schritt 5): ein Slot für die Partie gegen die KI.
-- MATCH-Partien werden nie gespeichert.
-- ============================================================
S.MAX_SLOTS = 1

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

function S:LoadSlot(slot)
    if slot ~= 1 then return nil end
    local saves = GetDB().saves
    return type(saves) == "table" and saves[1] or nil
end

function S:SaveSlot(slot, save)
    if slot ~= 1 or type(save) ~= "table" then return false end
    local db = GetDB()
    if type(db.saves) ~= "table" then db.saves = {} end
    db.saves[1] = Copy(save)
    db.saves[1].timestamp = time and time() or 0
    return true
end

function S:DeleteSlot(slot)
    if slot ~= 1 then return false end
    local db = GetDB()
    if type(db.saves) == "table" then db.saves[1] = nil end
    ArcadiaNexus.LocalResults:Prune()
    return true
end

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

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ZaralekDive/Settings.lua
-- Einstellungen und offene Ergebnisse unter gameSettings.ZARALEKDIVE (nur über Persistence). Kein Spielstand.

local S = {}
ArcadiaNexus.ZD_Settings = S

S.Defaults = {
    soundEnabled = true,
    soundOnFlight = true,
    backgroundMotion = true,
}

local P = ArcadiaNexus.Persistence
local function GetDB() return P:GetGameSettings("ZARALEKDIVE") end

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
    P:SetGameSetting("ZARALEKDIVE", key, value)
    return true
end

function S:GetAll()
    local r = {}
    for k in pairs(self.Defaults) do r[k] = self:Get(k) end
    return r
end

--- Alle Einstellungen auf Standard; offene Ergebnisse bleiben.
function S:Reset()
    local db = GetDB()
    for k in pairs(self.Defaults) do db[k] = nil end
end

-- ── Offene Ergebnisse ──
--- true nur, wenn das Ergebnis wirklich abgelegt ist; ein fremder Wert bleibt unangetastet.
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

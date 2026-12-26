local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Totemfall/Settings.lua
-- Einstellungen, drei Spielstände und offene Ergebnisse in gameSettings.TOTEMFALL.

local S = {}
ArcadiaNexus.TF_Settings = S

S.Defaults = {
    soundEnabled = true,
    soundOnGame = true,
    soundOnHits = true,
    screenShake = true,
}
S.MAX_SLOTS = 3
S.SAVE_VERSION = 1

local DB_KEY = "TOTEMFALL"
local P = ArcadiaNexus.Persistence

local function GetDB() return P:GetGameSettings(DB_KEY) end

function S:Get(key)
    local db = GetDB()
    if db[key] ~= nil then return db[key] end
    return self.Defaults[key]
end

--- Nur bekannte Schalter; Spielstände und offene Ergebnisse haben eigene Wege.
function S:Set(key, value)
    if self.Defaults[key] == nil or type(value) ~= type(self.Defaults[key]) then return false end
    P:SetGameSetting(DB_KEY, key, value)
    return true
end

function S:Reset()
    local db = GetDB()
    for k in pairs(self.Defaults) do db[k] = nil end
end

function S:GetAll()
    local r = {}
    for k in pairs(self.Defaults) do r[k] = self:Get(k) end
    return r
end

-- ── Spielstände ──────────────────────────────────────────────
local function ValidSlot(slot)
    return type(slot) == "number" and slot >= 1 and slot <= S.MAX_SLOTS and slot == math.floor(slot)
end
S.ValidSlot = ValidSlot

local function Int(v, lo, hi) return type(v) == "number" and v == math.floor(v) and v >= lo and v <= hi end

--- Spielstand: { saveVersion, saveId, campaign (CampaignProgress), best = { [level] = kleinste Aufladung eines Siegs },
--- run? = Logic.Snapshot + runId + tested?, runId?, timestamp }. runId steht zusätzlich oben im Slot, damit
--- LocalResults:Prune die Lauf-ID festhält. Ob run noch zum Level passt, prüft Logic.Restore beim Öffnen;
--- passt er nicht, verfällt nur die unterbrochene Partie, nicht der Fortschritt.
function S:ValidateSave(save)
    local count = ArcadiaNexus.TF_Levels.COUNT
    if type(save) ~= "table" or save.saveVersion ~= S.SAVE_VERSION or type(save.saveId) ~= "string" then return false end
    local c = save.campaign
    if type(c) ~= "table" or type(c.stars) ~= "table" or not Int(c.currentLevel, 1, count) or not Int(c.clearedLevel, 0, count)
        or type(save.best) ~= "table" then return false end
    for level, stars in pairs(c.stars) do if not Int(level, 1, count) or not Int(stars, 0, 3) then return false end end
    for level, portal in pairs(save.best) do if not Int(level, 1, count) or not Int(portal, 0, 99) then return false end end
    return save.run == nil or type(save.run) == "table" and type(save.run.runId) == "string"
end

function S:LoadSlot(slot)
    local slots = ValidSlot(slot) and GetDB().slots
    return type(slots) == "table" and slots[slot] or nil
end

function S:SaveSlot(slot, save)
    if not ValidSlot(slot) or type(save) ~= "table" then return false end
    local db = GetDB()
    if db.slots ~= nil and type(db.slots) ~= "table" then return false end
    db.slots = db.slots or {}
    db.slots[slot] = save
    return true
end

--- Nicht der Slot, der gerade gespielt wird oder dessen Karte offen ist.
function S:DeleteSlot(slot)
    local E = ArcadiaNexus.TF_Engine
    if not ValidSlot(slot) or (E and E.slot == slot) then return false end
    local slots = GetDB().slots
    if type(slots) == "table" then slots[slot] = nil end
    if ArcadiaNexus.LocalResults then ArcadiaNexus.LocalResults:Prune() end
    return true
end

-- ── Offene Ergebnisse: erst sichern, dann buchen; gescheiterte werden beim nächsten Öffnen nachgebucht ──
function S:GetPending()
    local db = GetDB()
    if type(db.pendingResults) ~= "table" then return {} end
    return db.pendingResults
end

--- false, wenn der Speicher nicht beschreibbar ist (ein fremder Wert bleibt unangetastet).
function S:SavePending(data)
    local db = GetDB()
    if db.pendingResults ~= nil and type(db.pendingResults) ~= "table" then return false end
    if type(data) ~= "table" or type(data.runId) ~= "string" then return false end
    db.pendingResults = db.pendingResults or {}
    db.pendingResults[data.runId] = data
    return true
end

function S:ClearPending(runId)
    local db = GetDB()
    if type(db.pendingResults) == "table" then db.pendingResults[runId] = nil end
end

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/Settings.lua
-- Einstellungen, die eine Schmiede, offene Schichtberichte und der Rekord aller Schmieden von „Arbeit, Arbeit!“ unter
-- gameSettings.WORKWORK (nur über Persistence; docs/GDD/Arbeit, Arbeit!/02_Umsetzungsvertrag.md §3).
-- Beschädigte Behälter werden nie still verworfen: Sie wandern nach `broken` (höchstens BROKEN_KEEP Einträge, Audit A-04).

local S = {}
ArcadiaNexus.WW_Settings = S

local DB_KEY = "WORKWORK"
local P = ArcadiaNexus.Persistence

S.MAX_SLOTS = 1
S.BROKEN_KEEP = 3
S.Defaults = {
    soundEnabled   = true,
    soundStrike    = true,
    soundPiece     = true,
    soundBuy       = true,
    soundMilestone = true,
    soundCourier   = true,
    soundDoor      = true,
    reducedMotion  = false,
    particles      = true,
    floatNumbers   = true,
    speech         = true,
    buyAmount      = "1",
}
S.AMOUNTS = { "1", "10", "max" }
local AMOUNT_OK = { ["1"] = true, ["10"] = true, max = true }

local function GetDB()
    local db = P:GetGameSettings(DB_KEY)
    -- Bis 1.3.1 galt „Käufe“ auch für fertige Werkstücke und „Kurier“ auch für die Tür. Wer das abgeschaltet hatte, behält es
    -- dort einmalig aus; danach sind die Schalter unabhängig.
    if not db.forgeSoundsSplit then
        for key, old in pairs({ soundPiece = "soundBuy", soundDoor = "soundCourier" }) do
            if db[old] == false and db[key] == nil then db[key] = false end
        end
        db.forgeSoundsSplit = true
    end
    return db
end

local function Copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = Copy(x) end
    return out
end
S.Copy = Copy

function S:Get(key)
    local v = GetDB()[key]
    if v == nil or type(v) ~= type(self.Defaults[key]) then return self.Defaults[key] end
    if key == "buyAmount" and not AMOUNT_OK[v] then return self.Defaults[key] end
    return v
end

function S:Set(key, value)
    if self.Defaults[key] == nil or type(value) ~= type(self.Defaults[key]) then return false end
    if key == "buyAmount" and not AMOUNT_OK[value] then return false end
    P:SetGameSetting(DB_KEY, key, value)
    return true
end

function S:GetAll()
    local t = {}
    for k in pairs(self.Defaults) do t[k] = self:Get(k) end
    return t
end

--- Alle Einstellungen auf Standard; Schmiede, offene Berichte und Rekord bleiben.
function S:Reset()
    local db = GetDB()
    for k in pairs(self.Defaults) do db[k] = nil end
end

-- ── Beschädigte Daten aufbewahren ────────────────────────────
--- Unbrauchbare Daten sichern statt löschen (neueste zuerst, höchstens BROKEN_KEEP).
function S:KeepBroken(kind, value)
    local db = GetDB()
    if type(db.broken) ~= "table" then db.broken = {} end
    table.insert(db.broken, 1, { kind = kind, data = Copy(value), at = GetServerTime and GetServerTime() or 0 })
    while #db.broken > self.BROKEN_KEEP do table.remove(db.broken) end
end

function S:GetBroken()
    local b = GetDB().broken
    return type(b) == "table" and b or {}
end

-- ── Schmiede (1 Platz) ───────────────────────────────────────
--- Ist der Behälter der Spielstände selbst beschädigt (kein Spielstand lesbar, Schreiben müsste ihn ersetzen)?
function S:IsContainerBroken()
    local slots = GetDB().slots
    return slots ~= nil and type(slots) ~= "table"
end

function S:LoadSlot(slot)
    if slot ~= nil and slot ~= 1 then return nil end
    local slots = GetDB().slots
    return type(slots) == "table" and slots[1] or nil
end
function S:LoadSave() return self:LoadSlot(1) end

function S:SaveSlot(slot, save)
    if (slot ~= nil and slot ~= 1) or type(save) ~= "table" then return false end
    local db = GetDB()
    if db.slots ~= nil and type(db.slots) ~= "table" then self:KeepBroken("slots", db.slots) end
    local copy = Copy(save)
    copy._rt = nil
    db.slots = { [1] = copy }
    return true
end

function S:DeleteSlot(slot)
    if slot ~= nil and slot ~= 1 then return false end
    local db = GetDB()
    if type(db.slots) == "table" then db.slots[1] = nil end
    return true
end

-- ── Offene Schichtberichte (V4) ──────────────────────────────
function S:SavePending(data)
    if type(data) ~= "table" or type(data.runId) ~= "string" then return false end
    local db = GetDB()
    if db.pendingResults ~= nil and type(db.pendingResults) ~= "table" then
        self:KeepBroken("pendingResults", db.pendingResults)
        db.pendingResults = nil
    end
    if db.pendingResults == nil then db.pendingResults = {} end
    db.pendingResults[data.runId] = Copy(data)
    return true
end

--- Offene Berichte. Unlesbare Einträge (kein Bericht) wandern nach `broken` und kommen nie zurück.
function S:GetPending()
    local db = GetDB()
    local p = db.pendingResults
    if type(p) ~= "table" then return {} end
    for id, data in pairs(p) do
        if type(data) ~= "table" or data.runId ~= id then
            self:KeepBroken("pending", { id = id, data = data })
            p[id] = nil
        end
    end
    return p
end

function S:ClearPending(runId)
    local p = GetDB().pendingResults
    if type(p) == "table" then p[runId] = nil end
end

-- ── Rekord aller Schmieden (E-WW21) ──────────────────────────
local function Count(v) return type(v) == "number" and v == v and v >= 0 and v < math.huge and v == math.floor(v) end

--- Bester Stand über alle Schmieden: { levels = {…}, stage, rank, stars }. Fremde Werte werden ersetzt.
function S:GetRecord(stations)
    local db = GetDB()
    local r = db.record
    if type(r) ~= "table" or type(r.levels) ~= "table" then
        r = { levels = {}, stage = 1, rank = 0, stars = 0 }
        db.record = r
    end
    for i = 1, stations do
        if not Count(r.levels[i]) then r.levels[i] = 0 end
    end
    for _, k in ipairs({ "stage", "rank", "stars" }) do
        if not Count(r[k]) then r[k] = (k == "stage") and 1 or 0 end
    end
    return r
end

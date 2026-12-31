local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Settings.lua
-- Einstellungen, drei Konten (Slots, E-GS1) und offene Ergebnisse von „Gallywix - Fistful of Fortune“ unter
-- gameSettings.GALLYWIXSLOTS (nur über Persistence, Ausnahme A-16: nur der eigene Bereich; 02 §5).

local S = {}
ArcadiaNexus.GWS_Settings = S

local DB_KEY = "GALLYWIXSLOTS"
local P = ArcadiaNexus.Persistence

S.MAX_SLOTS = 3
S.Defaults = {
    soundEnabled     = true,
    soundLever       = true,
    soundBet         = true,
    soundReels       = true,     -- Walzen
    soundStrike      = true,     -- Schlag, Ausfall, Explosion
    soundWin         = true,     -- Gewinn, großer Gewinn, Jackpot
    soundBonus       = true,     -- Boni, Tresor, Uhr, Pleite
    soundResult      = true,     -- Partie gewonnen, verloren, unentschieden
    reducedMotion    = false,
    autoFreeSpins    = true,
    fastReels        = false,
    gallywixComments = true,
    showModel        = true,
}

local function GetDB()
    local db = P:GetGameSettings(DB_KEY)
    -- Bis 1.3.1 hieß der Schalter „Hebel und Walzen“. Wer ihn abgeschaltet hatte, behält den Hebel einmalig aus;
    -- danach sind beide unabhängig.
    if not db.reelSoundsSplit then
        if db.soundReels == false and db.soundLever == nil then db.soundLever = false end
        db.reelSoundsSplit = true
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
    if v == nil then return self.Defaults[key] end
    return v
end

function S:Set(key, value)
    if self.Defaults[key] == nil or type(value) ~= type(self.Defaults[key]) then return false end
    P:SetGameSetting(DB_KEY, key, value)
    -- Darstellung folgt sofort (Modell, Sprechblase), auch aus dem SettingsPanel
    if ArcadiaNexus.Engine and ArcadiaNexus.Engine.Emit then ArcadiaNexus.Engine:Emit("GWS_SETTING", key, value) end
    return true
end

function S:GetAll()
    local t = {}
    for k in pairs(self.Defaults) do t[k] = self:Get(k) end
    return t
end

--- Alle Einstellungen auf Standard; Konten und offene Ergebnisse bleiben.
function S:Reset()
    local db = GetDB()
    for k in pairs(self.Defaults) do db[k] = nil end
end

-- ── Konten (3 Slots) ─────────────────────────────────────────
local function ValidSlot(n) return type(n) == "number" and n >= 1 and n <= S.MAX_SLOTS and n == math.floor(n) end

function S:LoadSlot(n)
    if not ValidSlot(n) then return nil end
    local slots = GetDB().slots
    return type(slots) == "table" and slots[n] or nil
end

--- Slot schreiben (Kopie). `runId` steht zusätzlich oben im Slot, solange eine Partie läuft: Dort schützt die
--- Journal-Bereinigung offene Läufe (LocalResults:Prune).
function S:SaveSlot(n, slot)
    if not ValidSlot(n) or type(slot) ~= "table" then return false end
    local db = GetDB()
    if db.slots == nil then db.slots = {} end
    if type(db.slots) ~= "table" then return false end
    local copy = Copy(slot)
    copy.runId = slot.partie and slot.partie.runId or nil
    copy.timestamp = time and time() or 0
    db.slots[n] = copy
    return true
end

function S:DeleteSlot(n)
    if not ValidSlot(n) then return false end
    local db = GetDB()
    if type(db.slots) == "table" then db.slots[n] = nil end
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

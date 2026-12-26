-- ArcadiaNexus – Games/Starweaver/Settings.lua
-- Einstellungen und Spielstände von Starweaver in gameSettings.STARWEAVER (nur über Persistence).
-- Spielstand je Slot (Schritt 4, v3): Kampagnenfortschritt (CampaignProgress: Sterne, Freischaltung), Bestwerte in
-- Zügen und höchstens ein laufendes Rätsel (Kampagnenlevel oder Chaos, E-SW1).

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.SW_Settings = {}
local S = ArcadiaNexus.SW_Settings

local CFG = ArcadiaNexus.SW_Config
local P = ArcadiaNexus.Persistence
local DB_KEY = "STARWEAVER"
local DEFAULTS = {
    mode         = "CAMPAIGN",
    difficulty   = "EASY",
    lineGlow     = true,     -- GDD 7.2 / 12
    soundEnabled = true,
}
S.DEFAULTS = DEFAULTS
S.MAX_SLOTS = 3

local VALID_MODE, VALID_DIFF = {}, {}
for _, m in ipairs(CFG.MODES) do VALID_MODE[m] = true end
for _, d in ipairs(CFG.DIFFICULTIES) do VALID_DIFF[d] = true end

local function GetDB() return P:GetGameSettings(DB_KEY) end

function S:NormalizeMode(value)
    value = type(value) == "string" and value:upper() or ""
    return VALID_MODE[value] and value or DEFAULTS.mode
end

function S:NormalizeDifficulty(value)
    value = type(value) == "string" and value:upper() or ""
    return VALID_DIFF[value] and value or DEFAULTS.difficulty
end

--- Ab tatsächlichem Spielstart (und auf der Kampagnenkarte) sind Modus und Schwierigkeit fest
--- (Spielkonfiguration-Sperre).
function S:IsConfigLocked()
    local E = ArcadiaNexus.SW_Engine
    return E and (E._run ~= nil or E.state == "MAP") or false
end

function S:Get(key)
    local v = GetDB()[key]
    if v == nil then return DEFAULTS[key] end
    return v
end

function S:Set(key, value)
    if (key == "mode" or key == "difficulty") and self:IsConfigLocked() then return false end
    if key == "mode" then value = self:NormalizeMode(value) end
    if key == "difficulty" then value = self:NormalizeDifficulty(value) end
    if key == "lineGlow" or key == "soundEnabled" then value = value and true or false end
    GetDB()[key] = value
    local R = ArcadiaNexus.SW_Renderer
    if R and R.RefreshControls then R:RefreshControls() end
    return true
end

function S:Reset()
    local db, locked = GetDB(), self:IsConfigLocked()
    for k in pairs(DEFAULTS) do
        if not (locked and (k == "mode" or k == "difficulty")) then db[k] = nil end
    end
    local R = ArcadiaNexus.SW_Renderer
    if R and R.RefreshControls then R:RefreshControls() end
end

-- ============================================================
-- Spielstände
-- ============================================================
local function ValidSlot(slot)
    return type(slot) == "number" and slot >= 1 and slot <= S.MAX_SLOTS and slot == math.floor(slot)
end

local function Int(v, lo, hi)
    return type(v) == "number" and v == math.floor(v) and v >= lo and v <= hi
end

--- Laufendes Rätsel im Slot (höchstens eins, E-SW1): { mode, n, moves, pos = { x1, y1, … }, levelsVersion } und je
--- Modus level (Kampagne) oder seed + difficulty (Chaos). Prüft Form und Lage (im Feld, kein Überlappen); ob n zum
--- Level passt und ob levelsVersion noch gilt, prüft die Engine beim Fortsetzen (sonst wird nur das Rätsel verworfen).
local function ValidRun(run, count)
    if type(run) ~= "table" or VALID_MODE[run.mode] ~= true or not Int(run.n, 3, 30)
        or not Int(run.moves, 0, 100000) or type(run.runId) ~= "string"
        or (run.devTouched ~= nil and run.devTouched ~= true) then return false end
    if run.mode == "CAMPAIGN" then
        if not Int(run.level, 1, count) then return false end
    elseif not Int(run.seed, 1, 2147483646) or VALID_DIFF[run.difficulty] ~= true then
        return false
    end
    local pos = run.pos
    if type(pos) ~= "table" or #pos ~= 2 * run.n then return false end
    local pts = {}
    for i = 1, run.n do
        local x, y = pos[2 * i - 1], pos[2 * i]
        if not Int(x, 0, 1000) or not Int(y, 0, 1000) then return false end
        pts[i] = { x, y }
    end
    local Logic = ArcadiaNexus.SW_Logic
    return not Logic or Logic.LayoutOk(pts)
end

--- Kampagnenfortschritt (CampaignProgress-Felder) und Bestwerte (Züge je Level).
local function ValidCampaign(c, best, count)
    if type(c) ~= "table" or type(c.stars) ~= "table" or not Int(c.currentLevel, 1, count)
        or not Int(c.clearedLevel, 0, count) or type(best) ~= "table" then return false end
    for level, stars in pairs(c.stars) do
        if not Int(level, 1, count) or not Int(stars, 0, 3) then return false end
    end
    for level, moves in pairs(best) do
        if not Int(level, 1, count) or not Int(moves, 1, 100000) then return false end
    end
    return true
end

--- Spielstand v3: { saveVersion, saveId, campaign = { currentLevel, clearedLevel, stars, campaignVersion }, best, run?,
--- runId?, timestamp }. saveId unterscheidet einen neu angelegten Slot vom alten (Nachbuchung schreibt nur in denselben);
--- runId oben im Slot hält die Lauf-ID des laufenden Rätsels im Ergebnis-Journal fest (LocalResults:Prune).
function S:ValidateSave(save)
    local LV = ArcadiaNexus.SW_Levels
    local count = LV and LV.COUNT or 100
    if type(save) ~= "table" or save.saveVersion ~= CFG.SAVE_VERSION or type(save.saveId) ~= "string" then
        return false
    end
    if not ValidCampaign(save.campaign, save.best, count) then return false end
    return save.run == nil or ValidRun(save.run, count)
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

function S:DeleteSlot(slot)
    local E = ArcadiaNexus.SW_Engine
    if not ValidSlot(slot) or (E and (E._run or E.state == "MAP") and E.activeSlot == slot) then return false end
    local slots = GetDB().slots
    if type(slots) == "table" then slots[slot] = nil end
    if ArcadiaNexus.LocalResults then ArcadiaNexus.LocalResults:Prune() end
    return true
end

-- ============================================================
-- Offene Ergebnisse (Buchung gescheitert): bleiben gespeichert und werden beim nächsten Start nachgebucht
-- (Vertrag V4: erst Ergebnis sichern, dann Spielstand löschen). LocalResults:Prune hält deren runId fest.
-- ============================================================
function S:GetPending()
    local db = GetDB()
    if type(db.pendingResults) ~= "table" then db.pendingResults = {} end
    return db.pendingResults
end

--- Ergebnis sichern. false, wenn der Speicher nicht beschreibbar ist (fremder Wert bleibt unangetastet).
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

--- Sound nur, wenn der Hauptschalter an ist.
function S:PlaySound(kit)
    if kit and self:Get("soundEnabled") ~= false then PlaySound(kit) end
end

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Settings.lua
-- Einstellungen und der eine Spielstand von Titan's Seal unter gameSettings.TITANSSEAL (nur über Persistence).
-- reducedMotion (02 §10) und showLog (02 §7) wirken ab der Szene (Schritt 3/4); gespeichert werden sie schon jetzt.

local S = {}
ArcadiaNexus.TS_Settings = S

local DB_KEY = "TITANSSEAL"
local P = ArcadiaNexus.Persistence
local DEFAULTS = {
    difficulty    = "normal",
    soundEnabled  = true,
    soundOnPlace  = true,
    soundOnSubmit = true,
    soundOnSpin   = true,    -- Öffnungssequenz: der Runenring dreht sich
    soundOnWin    = true,
    soundOnLose   = true,
    reducedMotion = false,
    showLog       = true,
}

S.MAX_SLOTS = 1

local function GetDB()
    local db = P:GetGameSettings(DB_KEY)
    -- Bis 1.3.1 galt „Sieg (Tor öffnet)“ auch für den Runenring. Wer das abgeschaltet hatte, behält es dort einmalig aus;
    -- danach sind beide Schalter unabhängig.
    if not db.winSoundsSplit then
        if db.soundOnWin == false and db.soundOnSpin == nil then db.soundOnSpin = false end
        db.winSoundsSplit = true
    end
    return db
end

function S:Get(key)
    local v = GetDB()[key]
    if v == nil then return DEFAULTS[key] end
    return v
end

function S:Set(key, value)
    if key == "difficulty" then
        if ArcadiaNexus.TS_Engine.activeGame or not ArcadiaNexus.TS_Logic.CONFIGS[value] then return false end
    elseif DEFAULTS[key] == nil or type(value) ~= type(DEFAULTS[key]) then
        return false
    end
    P:SetGameSetting(DB_KEY, key, value)
    return true
end

function S:GetAll()
    local t = {}
    for k in pairs(DEFAULTS) do t[k] = self:Get(k) end
    return t
end

--- Alle Einstellungen auf Standard. Die Schwierigkeit einer laufenden Partie bleibt (wie bei S:Set).
function S:Reset()
    local db = GetDB()
    local keepDifficulty = ArcadiaNexus.TS_Engine and ArcadiaNexus.TS_Engine.activeGame ~= nil
    for k in pairs(DEFAULTS) do
        if not (k == "difficulty" and keepDifficulty) then db[k] = nil end
    end
end

function S:LoadSlot(slot)
    if slot ~= nil and slot ~= 1 then return nil end
    local slots = GetDB().slots
    return slots and slots[1] or nil
end
function S:LoadSave() return self:LoadSlot(1) end

function S:SaveSlot(slot, save)
    if slot ~= nil and slot ~= 1 then return false end
    GetDB().slots = { [1] = save }
    return true
end
function S:SaveGame(save) return self:SaveSlot(1, save) end

--- Beendete Partie: Spielstand freigeben und buchen (LR:BookFinished). Eine Dev-Partie wird nur freigegeben.
function S:BookFinished(data)
    local LR, db = ArcadiaNexus.LocalResults, GetDB()
    if data.dev then LR:FreeSlot(db, "slots", 1, data.runId) else LR:BookFinished(db, "slots", 1, data) end
end

--- Offene Ergebnisse nachbuchen, einen beendeten Altstand aufräumen.
function S:CleanSlots()
    local LR, db = ArcadiaNexus.LocalResults, GetDB()
    LR:RetryFinished(db)
    LR:FreeFinished(DB_KEY, db, "slots", function(save) return save.phase ~= "PLAYING" and not save.resultPending end)
end

function S:DeleteSlot(slot)
    if slot ~= nil and slot ~= 1 then return false end
    if ArcadiaNexus.TS_Engine.activeGame then return false end
    local db = GetDB()
    if db.slots then db.slots[1] = nil end
    ArcadiaNexus.LocalResults:Prune()
    return true
end

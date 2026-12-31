-- ============================================================
--  Darkmoon Pinball – Settings.lua
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.DMP_Settings = {}
local S = ArcadiaNexus.DMP_Settings

S.Defaults = {
    soundEnabled   = true,
    soundOnBumper  = true,
    soundOnFlipper = true,
    soundOnDrain   = true,
    soundOnLaunch  = true,
    soundOnPlunger = true,
    soundOnKickback = true,
    soundOnTilt    = true,
    screenFlash    = true,
    reducedMotion  = false,
    tableId        = "darkmoon_midway",
    soundOnTarget  = true,
    soundOnSling   = true,
    soundOnMission = true,
    soundOnJackpot = true,
    soundOnMultiball = true,
    soundOnSave    = true,
    soundOnRamp = true,
    soundOnLock = true,
    soundOnKicker = true,
    soundOnMissionFail = true,
    soundOnBallLost = true,
    soundOnWin = true,
    soundOnLose = true,
}

local DB_KEY = "DARKMOON_PINBALL"
local P = ArcadiaNexus.Persistence

local function GetDB()
    local db = P:GetGameSettings(DB_KEY)
    -- Collider-Schalter (bis 1.2.6 `debugOverlay`) liegt im Dev-Addon (PLAN_DEVMODE Schritt 7); Altwert wegräumen.
    db.debugOverlay = nil
    -- Bis 1.3.1 galt „Drain“ auch für das Ende der Partie. Wer ihn abgeschaltet hatte, behält das Ende einmalig stumm;
    -- danach sind die Schalter unabhängig.
    if not db.drainSoundSplit then
        if db.soundOnDrain == false then
            if db.soundOnWin == nil then db.soundOnWin = false end
            if db.soundOnLose == nil then db.soundOnLose = false end
        end
        db.drainSoundSplit = true
    end
    return db
end

function S:Get(key)
    local db = GetDB()
    if db[key] ~= nil then return db[key] end
    return self.Defaults[key]
end

function S:Set(key,value)
    local E=ArcadiaNexus.DMP_Engine
    if key=="tableId" and E and (E.state=="PLAYING" or E.state=="PAUSED") then return false end
    P:SetGameSetting(DB_KEY,key,value); return true
end

function S:Reset()
    local db = GetDB()
    for k in pairs(self.Defaults) do
        if k~="tableId" or not ArcadiaNexus.DMP_Engine or (ArcadiaNexus.DMP_Engine.state~="PLAYING" and ArcadiaNexus.DMP_Engine.state~="PAUSED") then db[k]=nil end
    end
end

function S:GetAll()
    local r = {}
    for k in pairs(self.Defaults) do
        r[k] = self:Get(k)
    end
    return r
end

S.MAX_SLOTS=3
function S:GetActiveSlot() return GetDB().activeSlot or 1 end
function S:SetActiveSlot(slot) GetDB().activeSlot=slot end
function S:LoadSlot(slot) local db=GetDB(); return db.saves and db.saves[slot] end
function S:SaveSlot(slot,data)
    if not slot or slot%1~=0 or slot<1 or slot>3 then return end
    local db=GetDB(); db.saves=db.saves or {}
    db.saves[slot]=ArcadiaNexus.DMP_Logic:Copy(data)
    if data then db.saves[slot].timestamp=time() end
end
function S:DeleteSlot(slot) local db=GetDB(); if db.saves then db.saves[slot]=nil end end
--- Offenes Ergebnis sichern. true nur, wenn es wirklich abgelegt ist; ein fremder Wert bleibt unangetastet.
function S:SavePending(data)
    local db=GetDB()
    if db.pendingResults==nil then db.pendingResults={} end
    if type(db.pendingResults)~="table" or type(data)~="table" or data.runId==nil then return false end
    local ok,copy=pcall(function() return ArcadiaNexus.DMP_Logic:Copy(data) end)
    if not ok or type(copy)~="table" then return false end
    db.pendingResults[data.runId]=copy
    return true
end
function S:GetPending() return GetDB().pendingResults or {} end
function S:ClearPending(id) local db=GetDB(); if db.pendingResults then db.pendingResults[id]=nil end end

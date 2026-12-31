-- ============================================================
--  ArgusOrbitDefense – Settings.lua
--  Persistente Einstellungen + Spielfortschritt.
--  Kein UI, kein Gameplay.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AOD_Settings = {}
local S = ArcadiaNexus.AOD_Settings

S.MAX_SLOTS = 3

S.Defaults = {
    difficulty          = "normal",
    gameMode            = "endless",
    soundEnabled        = true,
    soundOnShoot        = true,    -- auch Schnellfeuer und Streuschuss
    soundOnExplode      = true,    -- Gestein, Gegner, Minen, Bosse
    soundOnWarn         = true,    -- Boss-Warnung
    soundOnPowerUpBomb  = true,
    soundOnPowerUpLife  = true,
    soundOnPowerUpShield= true,
    soundOnEngine       = true,    -- Spieler und Gegner
    soundOnLifeLost     = true,
    soundOnWaveClear    = true,
    soundOnWin          = true,
    soundOnLose         = true,
    screenFlash         = true,
    shipParallax        = true,    -- Sterne folgen leicht der Schiffposition
}

local DB_KEY = "ARGUSORBDEFENSE"
local P = ArcadiaNexus.Persistence

local function GetDB()
    local db = P:GetGameSettings(DB_KEY)
    -- Bis 1.3.1 galt „Explosion“ auch für die Boss-Warnung. Wer das abgeschaltet hatte, behält es dort einmalig aus;
    -- danach sind beide Schalter unabhängig.
    if not db.explodeSoundsSplit then
        if db.soundOnExplode == false and db.soundOnWarn == nil then db.soundOnWarn = false end
        db.explodeSoundsSplit = true
    end
    return db
end

function S:Get(key)
    local E=ArcadiaNexus.AOD_Engine
    if (key=="difficulty" or key=="gameMode") and E and E.gameState and E.state~="IDLE" then return E.gameState[key] end
    local db = GetDB()
    if db[key] ~= nil then return db[key] end
    return self.Defaults[key]
end

function S:Set(key,value)
    local E=ArcadiaNexus.AOD_Engine
    if (key=="difficulty" or key=="gameMode") and E and E.gameState and E.state~="IDLE" then return false end
    if key=="difficulty" and not ArcadiaNexus.AOD_Logic.DIFFICULTY_DEFS[value] then return false end
    if key=="gameMode" and value~="levels" and value~="endless" then return false end
    P:SetGameSetting(DB_KEY,key,value); return true
end

function S:Reset()
    local db = GetDB()
    local E=ArcadiaNexus.AOD_Engine
    for k in pairs(self.Defaults) do
        if (k~="difficulty" and k~="gameMode") or not (E and E.gameState and E.state~="IDLE") then db[k]=nil end
    end
    local R=ArcadiaNexus.AOD_Renderer
    if R and R.RefreshConfig then R:RefreshConfig() end
end

function S:GetAll()
    local r = {}
    for k in pairs(self.Defaults) do r[k] = self:Get(k) end
    return r
end

-- ── Save-Slots ────────────────────────────────────────────────
local function EnsureSaves(db)
    if not db.saves then db.saves = {} end
    if not db.activeSlot then db.activeSlot = 1 end
    -- Altformat savedLevel/… entfernt: die neue DB enthält keine Spielstände aus 1.2.x (Altformate Stufe A).
    return db.saves
end

function S:GetActiveSlot()
    local db = GetDB()
    EnsureSaves(db)
    return db.activeSlot or 1
end

function S:SetActiveSlot(slot)
    local db = GetDB()
    EnsureSaves(db)
    slot = tonumber(slot) or 1
    if slot >= 1 and slot <= S.MAX_SLOTS then db.activeSlot = slot end
end

function S:LoadSlot(slot)
    slot = tonumber(slot) or self:GetActiveSlot()
    if slot < 1 or slot > S.MAX_SLOTS then return nil end
    local db = GetDB()
    EnsureSaves(db)
    return db.saves[slot]
end

function S:SaveSlot(slot, data)
    if not slot or slot < 1 or slot > S.MAX_SLOTS then return end
    local db = GetDB()
    EnsureSaves(db)[slot] = data
    if data then data.timestamp = time() end
end

function S:DeleteSlot(slot)
    slot = tonumber(slot)
    if not slot or slot < 1 or slot > S.MAX_SLOTS then return end
    local db = GetDB()
    EnsureSaves(db)
    db.saves[slot] = nil
end

function S:ResetSlot(slot) self:DeleteSlot(slot) end
function S:SaveProgress(state,slot,phase)
    local save=ArcadiaNexus.AOD_Logic:Snapshot(state,phase)
    if save then self:SaveSlot(slot,save) end
end
function S:LoadProgress(slot) return ArcadiaNexus.AOD_Logic:Copy(self:LoadSlot(slot)) end
--- Offenes Ergebnis sichern. true nur, wenn es wirklich abgelegt ist; ein fremder Wert bleibt unangetastet.
function S:SavePending(data)
    local db=GetDB()
    if db.pendingResults==nil then db.pendingResults={} end
    if type(db.pendingResults)~="table" or type(data)~="table" or data.runId==nil then return false end
    local ok,copy=pcall(function() return ArcadiaNexus.AOD_Logic:Copy(data) end)
    if not ok or type(copy)~="table" then return false end
    db.pendingResults[data.runId]=copy
    return true
end
function S:ClearPending(id) local db=GetDB(); if db.pendingResults then db.pendingResults[id]=nil end end
function S:GetPending() return GetDB().pendingResults or {} end
function S:ApplyResult(data)
    local db=GetDB()
    -- Früher: Altzähler nach legacyCounters (counterVersion). Die neue DB beginnt ohne Altzähler.
    db.wins, db.losses, db.played = db.wins or 0, db.losses or 0, db.played or 0
    db.totalMeteors=(db.totalMeteors or 0)+(data.meteorDelta or 0)
    db.totalHunters=(db.totalHunters or 0)+(data.hunterDelta or 0)
    db.stagesCleared=(db.stagesCleared or 0)+(data.stagesDelta or 0)
    if data.recordPlayed then
        db.played=db.played+1
        local key=data.result=="WIN" and "wins" or "losses"; db[key]=db[key]+1
    end
end

function S:ClearProgress(slot)
    self:DeleteSlot(slot or self:GetActiveSlot())
end

-- ── Statistiken ───────────────────────────────────────────────
function S:IncrementStat(key, amount)
    local db  = GetDB()
    db[key]   = (db[key] or 0) + (amount or 1)
end

function S:GetStat(key)
    return GetDB()[key] or 0
end

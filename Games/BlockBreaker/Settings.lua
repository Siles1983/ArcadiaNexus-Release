-- ============================================================
--  BlockBreaker – Settings.lua
--  Persistente Einstellungen. Kein UI, kein Gameplay.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BB_Settings = {}
local S = ArcadiaNexus.BB_Settings

S.MAX_SLOTS = 3

S.Defaults = {
    difficulty      = "easy",   -- "easy" | "normal" | "hard"
    soundEnabled    = true,
    soundOnBounce   = true,
    soundOnBreak    = true,
    soundOnDamage   = true,
    soundOnBlast    = true,
    soundOnGate     = true,
    soundOnPowerUp  = true,
    soundOnLifeLost = true,
    soundOnWin      = true,
    soundOnLose     = true,
    screenFlash     = true,
    reducedMotion   = false,
}

local DB_KEY = "BLOCKBREAKER"
local P = ArcadiaNexus.Persistence

local function GetDB()
    local db = P:GetGameSettings(DB_KEY)
    -- Schalter der Dev-Leiste (bis 1.2.6 `debugOverlay`) liegt im Dev-Addon (PLAN_DEVMODE Schritt 7); Altwert wegräumen.
    db.debugOverlay = nil
    -- Neue Level und Regeln (docs/GDD/BlockBreaker/01_GDD.md §8): Zeiten der alten Level, offene Ergebnisse alter Regeln
    -- (nie mehr buchbar) und das Theme einmal wegräumen. Alte Spielstände bleiben liegen und zeigen „Alter Stand“.
    local rules = ArcadiaNexus.BB_Logic.SAVE_VERSION
    if db.rulesVersion ~= rules then
        db.levelBestMs, db.theme = nil, nil
        if type(db.pendingResults) == "table" then
            for id, data in pairs(db.pendingResults) do
                if type(data) ~= "table" or data.ruleVersion ~= rules then db.pendingResults[id] = nil end
            end
        end
        db.rulesVersion = rules
    end
    -- Bis 1.3.1 galt „Block zerstört“ auch für beschädigte Blöcke, Sprengung und Tor. Wer das abgeschaltet hatte,
    -- behält es dort einmalig aus; danach sind die vier Schalter unabhängig.
    if not db.breakSoundsSplit then
        if db.soundOnBreak == false then
            for _, key in ipairs({ "soundOnDamage", "soundOnBlast", "soundOnGate" }) do
                if db[key] == nil then db[key] = false end
            end
        end
        db.breakSoundsSplit = true
    end
    return db
end

function S:Get(key)
    local E=ArcadiaNexus.BB_Engine
    if key=="difficulty" and E and E.gameState and E.state~="IDLE" and E.state~="GAMEOVER" then return E.gameState.difficulty end
    local db = GetDB()
    if db[key] ~= nil then return db[key] end
    return self.Defaults[key]
end

function S:Set(key,value)
    if key=="difficulty" then
        local E=ArcadiaNexus.BB_Engine
        if E and E.gameState and E.state~="IDLE" and E.state~="GAMEOVER" then return false end
        if not ArcadiaNexus.BB_Logic.DIFFICULTY_DEFS[value] then return false end
    end
    P:SetGameSetting(DB_KEY,key,value); return true
end

function S:Reset()
    local db = GetDB()
    local E=ArcadiaNexus.BB_Engine
    local locked=E and E.gameState and E.state~="IDLE" and E.state~="GAMEOVER"
    for k in pairs(self.Defaults) do if k~="difficulty" or not locked then db[k]=nil end end
    local R=ArcadiaNexus.BB_Renderer; if R and R.RefreshConfig then R:RefreshConfig() end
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
    EnsureSaves(db)[slot] = ArcadiaNexus.BB_Logic:Copy(data)
    if data then EnsureSaves(db)[slot].timestamp=time() end
end

function S:DeleteSlot(slot)
    slot = tonumber(slot)
    if not slot or slot < 1 or slot > S.MAX_SLOTS then return end
    local db = GetDB()
    EnsureSaves(db)
    db.saves[slot] = nil
    self:ClearLevelTimes(slot)
end

function S:NoteLevelTime(slot, level, elapsedMs)
    slot, level, elapsedMs = tonumber(slot), tonumber(level), tonumber(elapsedMs)
    if not slot or slot < 1 or slot > S.MAX_SLOTS then return end
    if not level or level < 1 or level > 100 or level % 1 ~= 0 then return end
    if not elapsedMs or elapsedMs < 0 or elapsedMs ~= elapsedMs or elapsedMs >= math.huge or elapsedMs % 1 ~= 0 then return end
    local db = GetDB()
    db.levelBestMs = db.levelBestMs or {}
    db.levelBestMs[slot] = db.levelBestMs[slot] or {}
    local prev = db.levelBestMs[slot][level]
    if not prev or elapsedMs < prev then db.levelBestMs[slot][level] = elapsedMs end
end

function S:GetLevelTime(slot, level)
    local all = GetDB().levelBestMs
    local row = all and all[tonumber(slot)]
    return row and row[tonumber(level)] or nil
end

function S:ClearLevelTimes(slot)
    slot = tonumber(slot)
    local all = GetDB().levelBestMs
    if all and slot then all[slot] = nil end
end

function S:SaveProgress(state,slot,phase)
    local save=ArcadiaNexus.BB_Logic:Snapshot(state,phase)
    if save then self:SaveSlot(slot,save) end
end
function S:LoadProgress(slot) return ArcadiaNexus.BB_Logic:Copy(self:LoadSlot(slot)) end
--- Offenes Ergebnis sichern. true nur, wenn es wirklich abgelegt ist; ein fremder Wert bleibt unangetastet.
function S:SavePending(data)
    local db=GetDB()
    if db.pendingResults==nil then db.pendingResults={} end
    if type(db.pendingResults)~="table" or type(data)~="table" or data.runId==nil then return false end
    local ok,copy=pcall(function() return ArcadiaNexus.BB_Logic:Copy(data) end)
    if not ok or type(copy)~="table" then return false end
    db.pendingResults[data.runId]=copy
    return true
end
function S:ClearPending(id) local db=GetDB(); if db.pendingResults then db.pendingResults[id]=nil end end
function S:GetPending() return GetDB().pendingResults or {} end

function S:ClearProgress(slot)
    slot = tonumber(slot) or self:GetActiveSlot()
    if not slot or slot < 1 or slot > S.MAX_SLOTS then return end
    local db = GetDB()
    EnsureSaves(db)
    db.saves[slot] = nil
end

-- ============================================================
--  AlienDefense – Settings.lua
--  Persistente Einstellungen. Kein UI, kein Gameplay.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AD_Settings = {}
local S = ArcadiaNexus.AD_Settings

S.MAX_SLOTS = 3

S.Defaults = {
    difficulty        = "easy",
    soundEnabled      = true,
    soundOnShoot      = true,
    soundOnAlienShoot = true,
    soundOnAlienDeath = true,
    soundOnPlayerHit  = true,
    soundOnWeaponDrop = true,
    soundOnWin        = true,
    soundOnLose       = true,
    screenFlash       = true,
}

local DB_KEY = "ALIENDEFENSE"
local P = ArcadiaNexus.Persistence

local function GetDB()
    return P:GetGameSettings(DB_KEY)
end
function S:GetDB() return GetDB() end

function S:Get(key)
    local E = ArcadiaNexus.AD_Engine
    if key == "difficulty" and E and E.gameState and E.state ~= "IDLE" then return E.gameState.difficulty end
    local db = GetDB()
    if db[key] ~= nil then return db[key] end
    return self.Defaults[key]
end

function S:Set(key, value)
    local E = ArcadiaNexus.AD_Engine
    if key == "difficulty" and E and E.gameState and E.state ~= "IDLE" then return false end
    if key == "difficulty" and not ArcadiaNexus.AD_Logic.DIFFICULTY_DEFS[value] then return false end
    P:SetGameSetting(DB_KEY, key, value)
    return true
end

function S:Reset()
    local db = GetDB()
    local E=ArcadiaNexus.AD_Engine
    for k in pairs(self.Defaults) do
        if k~="difficulty" or not (E and E.gameState and E.state~="IDLE") then db[k]=nil end
    end
    local R=ArcadiaNexus.AD_Renderer
    if R and R._diffDropdown then R._diffDropdown:RefreshDisplay() end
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
    if data then data.timestamp = data.timestamp or time() end
end

function S:DeleteSlot(slot)
    slot = tonumber(slot)
    if not slot or slot < 1 or slot > S.MAX_SLOTS then return end
    local db = GetDB()
    EnsureSaves(db)
    db.saves[slot] = nil
end

function S:ResetSlot(slot) self:DeleteSlot(slot) end
function S:LoadProgress(slot) return ArcadiaNexus.AD_Logic:Copy(self:LoadSlot(slot)) end
function S:SaveProgress(state, slot)
    local save = ArcadiaNexus.AD_Logic:Snapshot(state)
    if save then self:SaveSlot(slot, save) end
end

-- ── Stände aus 1.3.0 (version = 2) ────────────────────────────
local function Count(n) return type(n) == "number" and n >= 0 and n < math.huge and n == math.floor(n) end

--- Abschlussergebnis eines Durchgangs nach alten Regeln, sonst nil. Ändert nichts am Stand.
--- Der Beleg des Laufs setzt die Untergrenze, damit schon gebuchte Zwischenstände nie zurückfallen.
function S:LegacyResult(slot)
    local save, LR = self:LoadSlot(slot), ArcadiaNexus.LocalResults
    if type(save) ~= "table" or save.version ~= 2 or type(save.state) ~= "table" then return nil end
    local s, id = save.state, save.runId
    if not LR:GetSerial(DB_KEY, id) or s.runId ~= id or not ArcadiaNexus.AD_Logic.DIFFICULTY_DEFS[s.difficulty] then return nil end
    local receipt = LR:GetReceipt(id)
    if not receipt and not LR:CanBook(DB_KEY, id) then return nil end
    if not (Count(s.score) and Count(s.clearedWave) and Count(s.totalWavesCleared) and Count(s.totalKillsAllWaves)) then return nil end
    receipt = receipt or {}
    local function Value(own, booked)
        if receipt.closed then return booked end
        return math.max(own, booked or 0)
    end
    local cleared = Value(s.clearedWave, receipt.clearedWave)
    return { gameId = DB_KEY, difficulty = s.difficulty, runId = id, ruleVersion = 2, score = Value(s.score, receipt.score),
        result = cleared >= 30 and "WIN" or "LOSS", closed = true,
        stats = { clearedWave = cleared, wavesCleared = Value(s.totalWavesCleared, receipt.wavesCleared),
            enemiesKilled = Value(s.totalKillsAllWaves, receipt.enemiesKilled) } }
end

--- Kann der Stand weitergespielt werden? Alles andere bleibt liegen, bis der Spieler es löscht.
function S:CanContinue(save) return ArcadiaNexus.AD_Logic:Restore(save) ~= nil end

function S:ClearProgress(slot) self:DeleteSlot(slot) end

-- Failed bookings are not playable saves; pinned by LocalResults.Prune.
--- Offenes Ergebnis sichern. true nur, wenn es wirklich abgelegt ist; ein fremder Wert bleibt unangetastet.
function S:SavePending(data)
    local db=GetDB()
    if db.pendingResults==nil then db.pendingResults={} end
    if type(db.pendingResults)~="table" or type(data)~="table" or data.runId==nil then return false end
    local ok,copy=pcall(function() return ArcadiaNexus.AD_Logic:Copy(data) end)
    if not ok or type(copy)~="table" then return false end
    db.pendingResults[data.runId]=copy
    return true
end
function S:ClearPending(runId)
    local db=GetDB()
    if db.pendingResults then db.pendingResults[runId]=nil end
end
function S:GetPending() return GetDB().pendingResults or {} end

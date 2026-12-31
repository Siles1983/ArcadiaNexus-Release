local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Kegfall
    Games/Kegfall/Settings.lua
    Einstellungen und Speicherplätze.
    db.slots[slot] = { difficulty, currentLevel, clearedLevel, stars, best = { [level] = { score, timeMs } },
                       run = laufendes Level (KF_Logic:Snapshot) oder nil, runId = run.runId, timestamp }
    db.saves[slot] = unterbrochener Endlos-Lauf (KF_Logic:Snapshot, dazu timestamp); hängt nicht an der Kampagne des Platzes.
    runId steht jeweils oben, weil LocalResults:Prune nur dort nach geschützten Läufen sieht.
]]

ArcadiaNexus.KF_Settings = {}
local S = ArcadiaNexus.KF_Settings
local P = ArcadiaNexus.Persistence
local GAME_ID = "KEGFALL"

S.MAX_SLOTS = 3
S.Defaults = {
    difficulty   = "easy",
    soundEnabled = true,
    soundOnStart = true,
    soundOnJump  = true,
    soundOnGear  = true,
    soundOnScore = true,
    soundOnOpen  = true,
    soundOnHit   = true,
    soundOnWin   = true,
    soundOnLose  = true,
}

local function GetDB() return P:GetGameSettings(GAME_ID) end

--- Ein laufendes Level hält seine Schwierigkeit fest.
local function Running()
    local E = ArcadiaNexus.KF_Engine
    return E and E.board and E.state ~= "IDLE" and E.state ~= "GAMEOVER" and E.board or nil
end

function S:Get(key)
    local board = key == "difficulty" and Running()
    if board then return board.difficulty end
    local value = GetDB()[key]
    if value ~= nil then return value end
    return self.Defaults[key]
end

function S:Set(key, value)
    if key == "difficulty" and Running() then return false end
    P:SetGameSetting(GAME_ID, key, value)
    return true
end

function S:Reset()
    local db = GetDB()
    for key in pairs(self.Defaults) do
        if key ~= "difficulty" or not Running() then db[key] = nil end
    end
end

function S:GetAll()
    local out = {}
    for key in pairs(self.Defaults) do out[key] = self:Get(key) end
    return out
end

-- ============================================================
-- Speicherplätze
-- ============================================================
local function CampaignOpts() return { levelCount = ArcadiaNexus.KF_Levels:CampaignCount() } end
local function ValidSlot(slot) return type(slot) == "number" and slot % 1 == 0 and slot >= 1 and slot <= S.MAX_SLOTS end

function S:GetActiveSlot()
    local slot = GetDB().activeSlot
    return ValidSlot(slot) and slot or 1
end
function S:SetActiveSlot(slot) if ValidSlot(slot) then GetDB().activeSlot = slot end end

function S:GetCampaign(slot)
    local slots = GetDB().slots
    local c = ValidSlot(slot) and type(slots) == "table" and slots[slot] or nil
    if type(c) ~= "table" or not ArcadiaNexus.KF_Logic.DIFFS[c.difficulty] then return nil end
    ArcadiaNexus.CampaignProgress.Normalize(c, CampaignOpts())
    if type(c.best) ~= "table" then c.best = {} end
    if type(c.run) ~= "table" then c.run, c.runId = nil, nil end
    return c
end

function S:NewCampaign(slot, difficulty)
    if not ValidSlot(slot) or not ArcadiaNexus.KF_Logic.DIFFS[difficulty] then return false end
    local db = GetDB()
    if type(db.slots) ~= "table" then db.slots = {} end
    db.slots[slot] = { difficulty = difficulty, currentLevel = 1, clearedLevel = 0, stars = {}, best = {}, timestamp = time() }
    return true
end

function S:ClearSlot(slot)
    local slots = GetDB().slots
    if type(slots) == "table" and ValidSlot(slot) then slots[slot] = nil end
    self:SaveEndless(slot, nil)
end

function S:GetEndless(slot)
    local saves = GetDB().saves
    local save = ValidSlot(slot) and type(saves) == "table" and saves[slot]
    return type(save) == "table" and type(save.run) == "table" and save or nil
end

function S:SaveEndless(slot, snapshot)
    if not ValidSlot(slot) then return end
    local db = GetDB()
    if type(db.saves) ~= "table" then db.saves = {} end
    if snapshot then snapshot.timestamp = time() end
    db.saves[slot] = snapshot
end

--- Für das Speichermenü; nil, wenn der Platz leer ist.
function S:GetSlotOverview(slot)
    local campaign, endless = self:GetCampaign(slot), self:GetEndless(slot)
    if not campaign and not endless then return nil end
    return { campaign = campaign, endless = endless, timestamp = math.max(campaign and campaign.timestamp or 0, endless and endless.timestamp or 0) }
end

--- Hallen, deren erstes Level in diesem Platz offen ist; Halle 1 gehört immer dazu.
function S:UnlockedHalls(slot)
    local LV, halls = ArcadiaNexus.KF_Levels, 1
    while self:IsLevelUnlocked(slot, halls * LV.HALL_SIZE + 1) do halls = halls + 1 end
    return halls
end

function S:IsLevelUnlocked(slot, level)
    local c = self:GetCampaign(slot)
    return c ~= nil and type(level) == "number" and level >= 1 and level <= ArcadiaNexus.KF_Levels:CampaignCount()
        and ArcadiaNexus.CampaignProgress.IsLevelUnlocked(c, level, CampaignOpts())
end

function S:SaveRun(slot, run)
    local c = self:GetCampaign(slot)
    if not c then return end
    c.run, c.runId, c.timestamp = run, run and run.runId or nil, time()
end

--- Beendetes Level eintragen; stats nur bei einem Sieg. Rückgabe: { stars, improved, newScore, newTime } oder nil.
function S:FinishLevel(slot, level, stats, score)
    local c = self:GetCampaign(slot)
    if not c then return nil end
    c.run, c.runId, c.timestamp = nil, nil, time()
    if not stats then return nil end
    local best = type(c.best[level]) == "table" and c.best[level] or {}
    local record = { newScore = score > (best.score or 0), newTime = not best.timeMs or stats.timeMs < best.timeMs }
    record.stars, record.improved = ArcadiaNexus.CampaignProgress.RecordLevel(c, level, stats.stars, CampaignOpts())
    c.best[level] = { score = math.max(best.score or 0, score), timeMs = math.min(best.timeMs or stats.timeMs, stats.timeMs) }
    return record
end

--- Sterne und Punkte der ganzen Kampagne eines Platzes, das übergebene Ergebnis schon eingerechnet.
--- Beste Punkte dieses Levels im Platz; nil, solange es nicht geschafft ist.
function S:BestScore(slot, level)
    local c = self:GetCampaign(slot)
    return c and type(c.best[level]) == "table" and c.best[level].score or nil
end

function S:CampaignTotals(slot, level, stars, score)
    local c, sumStars, sumPoints = self:GetCampaign(slot), 0, 0
    if not c then return stars, score end
    for n = 1, ArcadiaNexus.KF_Levels:CampaignCount() do
        local got = ArcadiaNexus.CampaignProgress.GetStars(c, n)
        local points = type(c.best[n]) == "table" and c.best[n].score or 0
        if n == level then got, points = math.max(got, stars), math.max(points, score) end
        sumStars, sumPoints = sumStars + got, sumPoints + points
    end
    return sumStars, sumPoints
end

-- ============================================================
-- Offene Ergebnisse
-- ============================================================
--- true nur, wenn das Ergebnis wirklich abgelegt ist; ein fremder Wert bleibt unangetastet.
function S:SavePending(data)
    local db = GetDB()
    if db.pendingResults == nil then db.pendingResults = {} end
    if type(db.pendingResults) ~= "table" or type(data) ~= "table" or data.runId == nil then return false end
    db.pendingResults[data.runId] = ArcadiaNexus.KF_Logic:Copy(data)
    return true
end
function S:GetPending()
    local pending = GetDB().pendingResults
    return type(pending) == "table" and pending or {}
end
function S:ClearPending(runId)
    local pending = GetDB().pendingResults
    if type(pending) == "table" then pending[runId] = nil end
end

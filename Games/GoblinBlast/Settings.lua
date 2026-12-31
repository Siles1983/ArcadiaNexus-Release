--[[
    ArcadiaNexus – Goblin Blast
    Games/GoblinBlast/Settings.lua
    Version: 1.0.0
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.GB_Settings = {}
local S = ArcadiaNexus.GB_Settings

S.MAX_SLOTS = 3

S.Defaults = {
    difficulty      = "easy",
    soundEnabled    = true,
    soundOnStart    = true,
    soundOnBomb     = true,
    soundOnExplode  = true,
    soundOnPowerup  = true,
    soundOnShield   = true,
    soundOnDie      = true,
    soundOnWin      = true,
    soundOnLose     = true,
}

local DB_KEY = "GOBLINBLAST"
local P = ArcadiaNexus.Persistence

local function GetDB()
    local db = P:GetGameSettings(DB_KEY)
    -- Bis 1.3.1 galt „Treffer / Spiel vorbei“ auch für Schild und Niederlage. Wer das abgeschaltet hatte, behält es dort
    -- einmalig aus; danach sind die drei Schalter unabhängig.
    if not db.dieSoundsSplit then
        if db.soundOnDie == false then
            for _, key in ipairs({ "soundOnShield", "soundOnLose" }) do
                if db[key] == nil then db[key] = false end
            end
        end
        db.dieSoundsSplit = true
    end
    return db
end

function S:Get(key)
    local E=ArcadiaNexus.GB_Engine
    if key=="difficulty" and E and E.board and E.state~="IDLE" and E.state~="GAMEOVER" then return E.board.difficulty end
    local db = GetDB()
    if db[key] ~= nil then return db[key] end
    return self.Defaults[key]
end

function S:Set(key, value)
    local E=ArcadiaNexus.GB_Engine
    if key=="difficulty" and E and E.state~="IDLE" and E.state~="GAMEOVER" then return false end
    P:SetGameSetting(DB_KEY,key,value); return true
end

function S:Reset()
    local db = GetDB()
    for k in pairs(self.Defaults) do
        if k~="difficulty" or not ArcadiaNexus.GB_Engine or ArcadiaNexus.GB_Engine.state=="IDLE" or ArcadiaNexus.GB_Engine.state=="GAMEOVER" then db[k]=nil end
    end
end

function S:GetAll()
    local r = {}
    for k in pairs(self.Defaults) do r[k] = self:Get(k) end
    return r
end

-- ── Save-Slots ────────────────────────────────────────────────
local function PackProgress(p)
    return {
        level    = p.level,
        score    = p.score or 0,
        lives    = p.lives or 3,
        diff     = p.diff or "easy",
        radius   = p.radius or 2,
        bombsMax = p.bombsMax or 1,
        time     = p.time or 0,
        stats    = p.stats and {
            walls    = p.stats.walls    or 0,
            enemies  = p.stats.enemies  or 0,
            powerups = p.stats.powerups or 0,
            maxChain = p.stats.maxChain or 0,
        } or nil,
        timestamp = time(),
    }
end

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
    EnsureSaves(db)[slot] = ArcadiaNexus.GB_Logic:Copy(data)
    if data then db.saves[slot].timestamp=time() end
end

function S:DeleteSlot(slot)
    slot = tonumber(slot)
    if not slot or slot < 1 or slot > S.MAX_SLOTS then return end
    local db = GetDB()
    EnsureSaves(db)
    db.saves[slot] = nil
end

-- ── Kampagne ─────────────────────────────────────────────────
-- db.slots[slot] = { difficulty, currentLevel, clearedLevel, stars, best = { [level] = { score, timeMs } },
--                    run = laufendes Level (GB_Logic:SnapshotCampaign) oder nil, runId = run.runId, timestamp }
-- runId steht oben, weil LocalResults:Prune nur dort nach geschützten Läufen sieht. Der Endlos-Lauf desselben
-- Platzes bleibt in db.saves[slot]; Stände von vor der Kampagne laufen damit unverändert weiter.
local function CampaignOpts() return { levelCount = ArcadiaNexus.GB_Levels:CampaignCount() } end

local function ValidSlot(slot) return type(slot) == "number" and slot % 1 == 0 and slot >= 1 and slot <= S.MAX_SLOTS end

function S:GetCampaign(slot)
    local db = GetDB()
    local c = ValidSlot(slot) and type(db.slots) == "table" and db.slots[slot] or nil
    if type(c) ~= "table" or not ArcadiaNexus.GB_Logic.DIFFS[c.difficulty] then return nil end
    ArcadiaNexus.CampaignProgress.Normalize(c, CampaignOpts())
    if type(c.best) ~= "table" then c.best = {} end
    if type(c.run) ~= "table" then c.run, c.runId = nil, nil end
    return c
end

function S:NewCampaign(slot, difficulty)
    if not ValidSlot(slot) or not ArcadiaNexus.GB_Logic.DIFFS[difficulty] then return false end
    local db = GetDB()
    if type(db.slots) ~= "table" then db.slots = {} end
    db.slots[slot] = { difficulty = difficulty, currentLevel = 1, clearedLevel = 0, stars = {}, best = {}, timestamp = time() }
    return true
end

function S:IsLevelUnlocked(slot, level)
    local c = self:GetCampaign(slot)
    return c ~= nil and ValidSlot(slot) and type(level) == "number" and level >= 1
        and level <= ArcadiaNexus.GB_Levels:CampaignCount()
        and ArcadiaNexus.CampaignProgress.IsLevelUnlocked(c, level, CampaignOpts())
end

function S:SaveCampaignRun(slot, run)
    local c = self:GetCampaign(slot)
    if not c then return end
    c.run, c.runId, c.timestamp = run, run and run.runId or nil, time()
end

--- Beendetes Level eintragen; stats nur bei einem Sieg. Rückgabe: { stars, improved, newScore, newTime } oder nil.
function S:FinishCampaignLevel(slot, level, stats, score)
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
function S:CampaignTotals(slot, level, stars, score)
    local c, sumStars, sumPoints = self:GetCampaign(slot), 0, 0
    if not c then return 0, 0 end
    for n = 1, ArcadiaNexus.GB_Levels:CampaignCount() do
        local got = ArcadiaNexus.CampaignProgress.GetStars(c, n)
        local points = type(c.best[n]) == "table" and c.best[n].score or 0
        if n == level then got, points = math.max(got, stars), math.max(points, score) end
        sumStars, sumPoints = sumStars + got, sumPoints + points
    end
    return sumStars, sumPoints
end

--- Was im Speichermenü zu einem Platz steht: Kampagne und Endlos-Lauf. nil, wenn beides fehlt.
function S:GetSlotOverview(slot)
    local campaign, endless = self:GetCampaign(slot), self:LoadSlot(slot)
    if not campaign and not endless then return nil end
    return { campaign = campaign, endless = endless,
        timestamp = math.max(campaign and campaign.timestamp or 0, type(endless) == "table" and endless.timestamp or 0) }
end

--- Platz ganz leeren (Löschen im Speichermenü).
function S:ClearSlot(slot)
    self:DeleteSlot(slot)
    local db = GetDB()
    if type(db.slots) == "table" and ValidSlot(slot) then db.slots[slot] = nil end
end

-- New runs write their validated actual world instead of a fabricated checkpoint.
function S:ResetSlot(slot,config)
    config=config or {difficulty=self:Get("difficulty")}
    local L=ArcadiaNexus.GB_Logic
    if not L.DIFFS[config.difficulty] then return false end
    local b=L:NewBoard(config); b.runId=ArcadiaNexus.LocalResults:NewRun("GOBLINBLAST")
    self:SaveSlot(slot,L:Snapshot(b,"PLAYING")); return true
end
function S:SaveProgress(snapshot,slot) self:SaveSlot(slot or self:GetActiveSlot(),snapshot) end
function S:LoadProgress(slot)
    return self:LoadSlot(slot or self:GetActiveSlot())
end

function S:ClearProgress(slot)
    self:DeleteSlot(slot or self:GetActiveSlot())
end

--- Offenes Ergebnis sichern. true nur, wenn es wirklich abgelegt ist; ein fremder Wert bleibt unangetastet.
function S:SavePending(data)
    local db=GetDB()
    if db.pendingResults==nil then db.pendingResults={} end
    if type(db.pendingResults)~="table" or type(data)~="table" or data.runId==nil then return false end
    local ok,copy=pcall(function() return ArcadiaNexus.GB_Logic:Copy(data) end)
    if not ok or type(copy)~="table" then return false end
    db.pendingResults[data.runId]=copy
    return true
end
function S:GetPending() return GetDB().pendingResults or {} end
function S:ClearPending(id) local db=GetDB(); if db.pendingResults then db.pendingResults[id]=nil end end

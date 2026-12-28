-- Opt-in local result receipts for the modernized games.
-- All progression mutations and their receipt are prepared together, then
-- published before UI notification. Failure restores the saved state in place (StageStore).
--
-- Phase 2.3: Spiele deklarieren ihre Ergebnisregeln selbst (Games/<Spiel>/Results.lua) über
-- LR:RegisterContract(gameId, vertrag). Gebucht wird nur über _ProcessContract, das keine Spiel-IDs kennt.
--
-- Vertrag (alle Felder optional, Standard in Klammern):
--   outcomes         = { WIN=true, LOSS=true, ... }   erlaubte data.result-Werte  ({WIN,LOSS})
--   difficulty       = function(data) → bool          gültige Schwierigkeit       (easy/normal/hard)
--   validate         = function(data, old, ctx) → bool  Plausibilität; old = vorhandener Beleg.
--                      Läuft hinter dem Sicherungspunkt: bei false/Fehler wird alles zurückgespielt,
--                      was die Prüfung geschrieben hat (Wurzeln und gameSettings[gameId]).
--   rewarded         = function(data) → bool         false: nur Bestenliste (Score, Beleg), keine XP/Achievements/
--                                                    Challenges/Streak, zählt nicht als gespielt (Standard: true)
--   ownChallenges    = function(data) → bool         nur bei rewarded = false: true lässt das Ergebnis trotzdem für die
--                                                    Challenges dieses Spiels zählen, nicht für allgemeine (Standard: nein)
--   progress         = true                           STATS-Zwischenstände, Belohnung erst beim Abschluss
--   progressWork     = function(work, data, old)      Deltas für Zwischenstände (nur mit progress)
--   onProgress       = function(work)                 Achievement-Fortschritt ohne Belohnung (nur mit progress)
--   ownsSettings     = true                           gameSettings[gameId] gehört zur Buchung (Sicherungspunkt)
--   apply            = function(work, old)            eigene Buchung innerhalb der Transaktion
--   rewardDifficulty = function(work) → value         Schwierigkeit für XP/Achievements/Challenges
--   receiptScore     = false                          Score nicht in den Beleg (true)
--   receipt          = { "feld", ... }                Felder aus data in den Beleg
--   personalStats    = true                           Kopie von data.stats als receipt.personalStats
--   extendReceipt    = function(receipt, data, work, old, ctx)  nach dem Anlegen/Übernehmen des Belegs
--   readback         = function(data, receipt, work)  Rückgabewerte nach dem Commit
--   score            = { ... }                        Bestenlisten-Regeln, gelesen von Core/ScoreManager.lua (Felder dort)
--   matchRewardDifficulty = "normal"                 MATCH-Ergebnisse (difficulty "match") belohnen mit dieser
--                                                    Schwierigkeit; gelesen von Core/GameResultProcessor.lua
-- ctx = { serial, GetSerial(gameId, runId), Copy, xpGained(), goldGained() }
--
-- Wiederholung (Beleg vorhanden): keine Belohnung, Gespielt-Zähler unverändert; ohne progress bleiben auch die
-- Bestwerte der Bestenliste stehen (work.replayFrozen → ScoreManager). score.runs ändert daran nichts, es regelt nur
-- den Highscore-Platz je Lauf. Wer einen Lauf absichtlich erneut bucht, braucht progress und Monotonie in validate.
local ArcadiaNexus = _G.ArcadiaNexus
local A = _G.ArcadiaNexus
local LR = {}
A.LocalResults = LR
local CONTRACTS = {}
local ROOTS = { "leaderboard", "profile", "achievements", "challenges", "streak", "tavernGold", "localResults", "history" }
function LR:Supports(gameId) return CONTRACTS[gameId] ~= nil end

--- Ein Spiel meldet seinen Ergebnisvertrag an (aus Games/<Spiel>/Results.lua).
function LR:RegisterContract(gameId, contract)
    assert(type(gameId) == "string" and type(contract) == "table", "RegisterContract(gameId, contract)")
    -- Dev-Spiele buchen nie; ein Vertrag ließe ihr Ergebnis ewig „ausstehend“ (PLAN_AUDIT_2026-11-22, 1.1 F1).
    local GR = A.GameRegistry
    local info = GR and GR.GetById and GR.GetById(gameId)
    if info and info.devOnly then
        GH_LogError("LocalResults", "Ergebnisvertrag für Dev-Spiel abgelehnt: " .. gameId)
        return nil
    end
    CONTRACTS[gameId] = contract
    return contract
end

function LR:GetContract(gameId) return CONTRACTS[gameId] end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = Copy(v) end
    return out
end

local function FreshJournal() return { serial = 0, receipts = {}, issued = {}, retiredThrough = 0 } end

function LR:GetJournal()
    return A.ResultJournalStore.Get(FreshJournal)
end

-- This journal owns local run identities and receipts independently of game slots.
-- Slot cleanup must preserve receipts pinned by active or recoverable runs.
function LR:NewRun(gameId)
    assert(self:Supports(gameId), "Unsupported local result consumer")
    local j = self:GetJournal()
    if not j.namespace then
        j.namespace = tostring(GetServerTime()) .. ":" .. tostring(UnitGUID and UnitGUID("player") or "local")
            .. ":" .. tostring(math.random(1, 2147483646))
    end
    j.serial = j.serial + 1
    local id = j.namespace .. ":" .. gameId .. ":" .. j.serial
    j.issued[id] = j.serial
    return id
end

function LR:GetSerial(gameId, runId)
    local j = self:GetJournal()
    if type(runId) ~= "string" or not j.namespace then return nil end
    local prefix = j.namespace .. ":" .. gameId .. ":"
    if runId:sub(1, #prefix) ~= prefix then return nil end
    local n = tonumber(runId:sub(#prefix + 1))
    if not n or n < 1 or n > j.serial or n ~= math.floor(n) then return nil end
    return n
end

function LR:GetReceipt(runId) return self:GetJournal().receipts[runId] end

--- Kann eine Laufkennung noch zum ersten Mal gebucht werden? Gleiche Bedingung wie in _ProcessContract: gültige Serie,
--- noch kein Beleg und nicht schon durch die Bereinigung ausgesondert. Für Spiele, die einen Lauf über Sitzungen fortsetzen.
function LR:CanBook(gameId, runId)
    local serial = self:GetSerial(gameId, runId)
    if not serial then return false end
    local j = self:GetJournal()
    if j.receipts[runId] then return false end
    return serial > j.retiredThrough or j.issued[runId] ~= nil
end

function LR:Prune(protectedRunId)
    local j, pinned = self:GetJournal(), {}
    local cutoff = math.max(0, j.serial - 256)
    -- Extra protection exists only for this pass. It is not stored.
    if type(protectedRunId)=="string" then pinned[protectedRunId]=true end
    for _,settings in pairs(A.ResultJournalStore.AllGameSettings()) do
        if type(settings)=="table" then
            for _,key in ipairs({"slots","saves","pendingResults"}) do
                for _,save in pairs(type(settings[key])=="table" and settings[key] or {}) do
                    if type(save)=="table" and save.runId then pinned[save.runId]=true end
                end
            end
        end
    end
    for id, receipt in pairs(j.receipts) do
        if receipt.serial <= cutoff and not pinned[id] then j.receipts[id] = nil end
    end
    for id, serial in pairs(j.issued) do
        if serial <= cutoff and not pinned[id] then j.issued[id] = nil end
    end
    j.retiredThrough = math.max(j.retiredThrough, cutoff)
end

-- Beendete Runden geben ihren Speicherslot frei (docs/rebuild/PLAN_REMASTER_9.md, A1). Das Spiel übergibt seinen eigenen
-- Bereich db (Persistence:GetGameSettings) und den Namen der Slot-Tabelle darin ("slots" oder "saves"). Offene Ergebnisse
-- liegen unter db.pendingResults[runId]; Prune hält ihre Belege fest, solange sie dort stehen.

--- Slot leeren, aber nur, wenn darin wirklich dieser Lauf liegt.
function LR:FreeSlot(db, key, slot, runId)
    local slots = db[key]
    if type(slots) == "table" and type(slots[slot]) == "table" and slots[slot].runId == runId then slots[slot] = nil end
end

--- Ergebnis einer beendeten Runde: sichern, Slot freigeben, buchen, Sicherung leeren. Scheitert die Buchung, bleibt die
--- Sicherung liegen und RetryFinished holt sie nach. Lässt sich nichts sichern, bleibt der Slot bis nach der Buchung.
function LR:BookFinished(db, key, slot, data)
    local pending = db.pendingResults
    if pending == nil then pending = {}; db.pendingResults = pending end
    local saved = type(pending) == "table" and type(data.runId) == "string"
    if saved then
        data.processed, data.processingFailed = nil, nil
        pending[data.runId] = Copy(data)
        self:FreeSlot(db, key, slot, data.runId)
    end
    A.Engine:Emit("GAME_RESULT", data)
    if not data.processed then return false end
    if saved then pending[data.runId] = nil else self:FreeSlot(db, key, slot, data.runId) end
    return true
end

--- Gesicherte, noch nicht gebuchte Ergebnisse nachbuchen. Was wieder scheitert, bleibt liegen.
function LR:RetryFinished(db)
    if type(db.pendingResults) ~= "table" then return end
    local open = {}
    for id, data in pairs(db.pendingResults) do
        if type(data) == "table" and data.runId == id then open[id] = Copy(data) end
    end
    for id, data in pairs(open) do
        A.Engine:Emit("GAME_RESULT", data)
        if data.processed then db.pendingResults[id] = nil end
    end
end

--- Beendete Altstände (bis 1.3.0 blieben sie liegen) aufräumen. isFinished(save) erkennt die Schlussphase; ein Lauf, der
--- noch gebucht werden kann, bleibt in jedem Fall stehen.
function LR:FreeFinished(gameId, db, key, isFinished)
    if type(db[key]) ~= "table" then return end
    for slot, save in pairs(db[key]) do
        if type(save) == "table" and isFinished(save) and not self:CanBook(gameId, save.runId) then db[key][slot] = nil end
    end
end

function LR:IsPreparing() return self._preparing == true end

local DEFAULT_OUTCOMES = { WIN = true, LOSS = true }
local DEFAULT_DIFFICULTY = { easy = true, normal = true, hard = true }

local function FinishAfterCommit(self, data, events)
    self._publishing = true
    A.ResultTransaction:Publish(events)
    self._publishing = false
    -- After commit, receipt reads and notification. A cleanup error cannot revoke the booking.
    local cleaned, cleanErr = pcall(function()
        local journal = self:GetJournal()
        local cutoff = math.max(0, journal.serial - 256)
        if cutoff > journal.retiredThrough then self:Prune(data.runId) end
    end)
    if not cleaned then
        pcall(function()
            GH_LogError("LocalResults", tostring(cleanErr))
        end)
    end
    return true
end

--- Spielneutraler Buchungspfad. Reihenfolge und Semantik entsprechen dem alten Pfad in Process.
function LR:_ProcessContract(data, C)
    local outcomes = C.outcomes or DEFAULT_OUTCOMES
    if not outcomes[data.result] then return false end
    if C.difficulty then
        if not C.difficulty(data) then return false end
    elseif not DEFAULT_DIFFICULTY[data.difficulty] then return false end
    local serial = self:GetSerial(data.gameId, data.runId)
    if not serial or type(data.score) ~= "number" or data.score < 0
        or data.score ~= data.score or data.score == math.huge then return false end
    local j = self:GetJournal()
    local old = j.receipts[data.runId]
    if not old and serial <= j.retiredThrough and not j.issued[data.runId] then return false end
    if old and (old.gameId ~= data.gameId or old.difficulty ~= data.difficulty
        or old.result ~= data.result and not (C.progress and old.result == "STATS")) then return false end
    local ctx = {
        serial = serial, Copy = Copy,
        GetSerial = function(gameId, runId) return self:GetSerial(gameId, runId) end,
    }
    -- Sicherungspunkt schon vor der Prüfung (Roadmap 1.25, H2): Lehnt validate ab oder scheitert die Buchung,
    -- wird auch zurückgespielt, was die Prüfung selbst in die Spieldaten geschrieben hat. Prüfen verändert nichts.
    local stage = A.StageStore
    local snap = stage.Snapshot(ROOTS)
    local settingsSnap = stage.SnapshotEntry("gameSettings", data.gameId)
    local function Reject()
        stage.Restore(snap, ROOTS)
        stage.RestoreEntry(settingsSnap, "gameSettings", data.gameId)
        return false
    end
    if C.validate then
        local okValid, valid = pcall(C.validate, data, old, ctx)
        if not okValid then
            GH_LogError("LocalResults", "validate " .. tostring(data.gameId) .. ": " .. tostring(valid))
            return Reject()
        end
        if not valid then return Reject() end
    end
    if data.recordPlayed == false and not old then return Reject() end

    local work = Copy(data)
    work.recordPlayed, work.localReplay = not old, old ~= nil
    -- Wiederholung derselben runId: Bestwerte (bestLevel, customStats) bleiben, wie die Erstbuchung sie gesetzt hat.
    -- Nur progress bucht einen Lauf absichtlich mit wachsenden Werten (PLAN_SCOREMANAGER_REPLAY, E-SR1/E-SR2).
    work.replayFrozen = old ~= nil and not C.progress
    local reward = not old
    -- Vom Spiel als nicht belohnbar markierte Ergebnisse (z. B. freiwilliges Beenden) zählen nur für die Bestenliste.
    if reward and C.rewarded and not C.rewarded(data) then
        reward, work.recordPlayed = false, false
        work.ownChallengesOnly = C.ownChallenges ~= nil and C.ownChallenges(data) == true
    end
    if C.progress then
        reward = data.result ~= "STATS" and (not old or old.result == "STATS")
        work.recordPlayed, work.localReplay = reward, not reward
        if C.progressWork then C.progressWork(work, data, old) end
    end
    local Peek = A.ResultJournalStore.Peek
    local beforeXP = Peek("profile", "totalXP") or 0
    local beforeGold = Peek("tavernGold", "balance") or 0
    ctx.xpGained = function() return math.max(0, (Peek("profile", "totalXP") or 0) - beforeXP) end
    ctx.goldGained = function() return (Peek("tavernGold", "balance") or 0) - beforeGold end

    -- Gebucht wird auf den Live-Daten; ein Fehler spielt den Sicherungspunkt (oben) an Ort und Stelle zurück.
    -- Gehaltene Tabellenreferenzen bleiben gültig (kein Austausch der DB mehr).
    local tx = A.ResultTransaction:Begin()
    self._preparing = true
    local ok, err = pcall(function()
        -- Testhilfe des Dev-Addons (PLAN_AUDIT_2026-11-22, 1.4): absichtlich scheitern, damit der echte Fehlerweg läuft.
        if A.DevFailBooking and A.DevFailBooking(data.gameId) then error("Dev: Buchung absichtlich gescheitert") end
        if C.ownsSettings then stage.EnsureEntry("gameSettings", data.gameId) end
        local function Step(module)
            assert(module and module.HandleGameResult, "Missing local result step")
            module:HandleGameResult(work)
        end
        if C.apply then C.apply(work, old) end
        Step(A.ScoreManager)
        if C.rewardDifficulty then work.difficulty = C.rewardDifficulty(work) end
        if reward then Step(A.XPManager) end
        if reward then Step(A.AchievementManager)
        elseif C.progress and C.onProgress then C.onProgress(work) end
        if reward then Step(A.ChallengeManager); Step(A.StreakManager)
        elseif work.ownChallengesOnly then Step(A.ChallengeManager) end
        local receipt
        if old then
            receipt = Copy(old)
        else
            receipt = {
                serial = serial, gameId = data.gameId, difficulty = data.difficulty,
                result = data.result, timestamp = GetServerTime(),
                score = C.receiptScore ~= false and data.score or nil,
            }
            for _, field in ipairs(C.receipt or {}) do receipt[field] = data[field] end
            if C.personalStats then receipt.personalStats = Copy(data.stats) end
        end
        j = self:GetJournal()
        j.receipts[data.runId] = receipt
        if C.extendReceipt then C.extendReceipt(receipt, data, work, old, ctx) end
        j.issued[data.runId] = nil
    end)
    self._preparing = false
    local events = A.ResultTransaction:Close(tx, ok)
    if not ok then
        stage.Restore(snap, ROOTS)
        stage.RestoreEntry(settingsSnap, "gameSettings", data.gameId)
        data.processingFailed = true
        GH_LogError("LocalResults", tostring(err))
        return false
    end
    data.processingFailed = nil
    data.newHighscore, data.localReplay = work.newHighscore, work.localReplay
    data.newMetricRecords = work.newMetricRecords
    data.awardedXP = ctx.xpGained()
    data.awardedGold = ctx.goldGained()
    data.processed = true
    if C.readback then C.readback(data, self:GetReceipt(data.runId), work) end
    return FinishAfterCommit(self, data, events)
end

function LR:Process(data)
    if self._preparing or self._publishing then return false end
    if type(data) ~= "table" then return false end
    data.processed, data.awardedXP, data.awardedGold = nil, 0, 0
    if not self:Supports(data.gameId) or data.resultId then return false end
    return self:_ProcessContract(data, CONTRACTS[data.gameId])
end

--[[
    ArcadiaNexus – Core/GameResultProcessor.lua
    Sequenzielle Verarbeitungskette für GAME_RESULT-Events.

    Pipeline (synchron, ohne Frame-Delays):
      1. ScoreManager      → leaderboard, data.newHighscore
      2. XPManager         → Profil-XP, Level-Up
      3. AchievementManager → Achievements prüen / freischalten
      4. ChallengeManager  → Daily/Weekly-Fortschritt
      5. StreakManager     → erstes gezähltes Spiel des Tages

    API:
      ArcadiaNexus.GameResultProcessor:Init()
      ArcadiaNexus.GameResultProcessor:Process(data)

    MATCH (resultId) bucht jeden Schritt auf einer Kopie und schreibt die
    Schrittmarke erst danach. Offene Buchungen liegen mit den Ergebnisdaten
    in matchResults und werden beim Login nachgeholt, auch ohne Rejoin.
    data.matchBooked == true ist die Bestätigung für die Engine.
    Ein gespeichertes true oder complete ist bereits abgeschlossen. Abgeschlossene Einträge
    schrumpfen auf { complete, at } und werden beim Login begrenzt (MatchStore.PruneResults).
    Spiele mit Ergebnisvertrag buchen solo nur mit runId über LocalResults; ohne runId wird
    das Ergebnis abgelehnt (false), nie über den allgemeinen Weg ohne Beleg gebucht.
    Ergebnisse von Dev-Spielen (devOnly) werden vor allen Zweigen verworfen (data.discarded,
    Ereignis DEV_RESULT_DISCARDED).
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.GameResultProcessor = {}

local GRP = ArcadiaNexus.GameResultProcessor
local ROOTS = { "leaderboard", "profile", "achievements", "challenges", "streak", "tavernGold", "history" }

local function Clone(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do
        out[k] = Clone(v)
    end
    return out
end

-- ============================================================
-- INIT
-- ============================================================

function GRP:Init()
    self._inflight = {}
    ArcadiaNexus.Engine:On("GAME_RESULT", function(data)
        self:Process(data)
    end)
    self:ResumeOpen()
    self:PruneMatchResults()
    GH_LogInfo("GameResultProcessor", "GAME_RESULT-Pipeline registriert")
end


--- UI-Meldungen nach der Schrittmarke. Fehler hier ändern die Buchung nicht.
--- Gepuffert hat sie Core/ResultTransaction.lua während _CommitStep.
function GRP:_Publish()
    local events = self._pendingEvents
    self._pendingEvents = nil
    self._booking = false
    ArcadiaNexus.ResultTransaction:Publish(events)
end

function GRP:_Character()
    return ArcadiaNexus.CharacterStore.CurrentKey()
end

function GRP:_Identity(data)
    local character = self:_Character()
    if not character or type(data) ~= "table" then return nil end
    if not data.matchHost or not data.resultId or not data.gameId then return nil end
    return character, tostring(data.matchHost) .. ":" .. data.gameId .. ":" .. tostring(data.resultId)
end

--- Offene MATCH-Buchungen fortsetzen. Ein Rejoin ist dafür nicht nötig.
function GRP:ResumeOpen()
    local character = self:_Character()
    local store = ArcadiaNexus.MatchStore
    if not character or not store or not store.OpenBookings then return end
    local open = store.OpenBookings(character)
    for i = 1, #open do
        local payload = Clone(open[i].payload)
        if type(payload) == "table" and payload.gameId and payload.result then
            self:Process(payload)
        end
    end
end

--- Abgeschlossene MATCH-Einträge begrenzen (nach ResumeOpen, damit nachgeholte Buchungen erst abschließen).
function GRP:PruneMatchResults()
    local character = self:_Character()
    local store = ArcadiaNexus.MatchStore
    if not character or not store or not store.PruneResults then return 0 end
    local ok, removed = pcall(store.PruneResults, character)
    if not ok then
        GH_LogError("GameResultProcessor", "PruneResults: " .. tostring(removed))
        return 0
    end
    return removed
end

function GRP:_CommitStep(fn)
    local stage = ArcadiaNexus.StageStore
    -- Sicherungspunkt statt Wurzeltausch: gehaltene Tabellenreferenzen bleiben gültig.
    local snap = stage.Snapshot(ROOTS)
    local RT = ArcadiaNexus.ResultTransaction
    local tx = RT:Begin()
    self._booking = true
    self._pendingEvents = nil
    local ok, err = pcall(fn)
    self._booking = false
    -- Bei Erfolg bleiben die Meldungen bis _Publish (nach der Schrittmarke) liegen.
    self._pendingEvents = RT:Close(tx, ok)
    if not ok then
        self._pendingEvents = nil
        stage.Restore(snap, ROOTS)
        return false, err
    end
    return true
end

-- ============================================================
-- PIPELINE
-- ============================================================

--- MATCH-Ergebnis (difficulty "match") für XP/Achievements/Challenges/Streak: Belohnungsschwierigkeit aus dem
--- Ergebnisvertrag des Spiels (matchRewardDifficulty). Ohne Feld bleibt das Ergebnis unverändert.
local function ProgressionData(data)
    if data.difficulty ~= "match" then return data end
    local LR = ArcadiaNexus.LocalResults
    local contract = LR and LR.GetContract and LR:GetContract(data.gameId)
    local difficulty = contract and contract.matchRewardDifficulty
    if not difficulty then return data end
    local copy = {}
    for key, value in pairs(data) do copy[key] = value end
    copy.difficulty = difficulty
    return copy
end

--- Dev-Spiele (devOnly) buchen nichts ins Profil (PLAN_AUDIT_2026-11-22, Paket 1, A-01): kein Score, keine XP,
--- keine Erfolge, keine Challenges, kein Gold. Kein Aufrufer wertet den Rückgabewert aus; data.discarded ist nur ein
--- Info-Merker für Dev-Addon und Tests. Spielneutral: gelesen wird nur das Registry-Feld devOnly.
function GRP:_DiscardDevResult(data)
    local GR = ArcadiaNexus.GameRegistry
    local info = GR and GR.GetById and GR.GetById(data.gameId)
    if not (info and info.devOnly) then return false end
    data.discarded = true
    GH_LogInfo("GameResultProcessor", "Dev-Spiel: Ergebnis verworfen (" .. tostring(data.gameId) .. ")")
    ArcadiaNexus.Engine:Emit("DEV_RESULT_DISCARDED", data)
    return true
end

function GRP:Process(data)
    if not data or not data.gameId or not data.result then return end
    if ArcadiaNexus.RetiredContent and ArcadiaNexus.RetiredContent:IsGame(data.gameId) then return false end
    if self:_DiscardDevResult(data) then return false end
    -- Explicit consumers opt into the roadmap's local receipt contract. Other games and
    -- Match resultId deliveries continue through the original pipeline below.
    local LR = ArcadiaNexus.LocalResults
    if LR and LR:Supports(data.gameId) and not data.resultId then
        if data.runId then return LR:Process(data) end
        -- Spiel mit Ergebnisvertrag ohne Lauf-ID: nicht still ohne Beleg und Doppelschutz buchen (Roadmap 1.25, H1).
        GH_LogError("GameResultProcessor", "Ergebnis ohne runId abgelehnt: " .. tostring(data.gameId))
        return false
    end

    if data.resultId then
        return self:_ProcessMatch(data)
    end

    self:_RunStep("ScoreManager", ArcadiaNexus.ScoreManager, "HandleGameResult", data)
    -- Zwischenstände aktualisieren nur Scores und Spielstatistiken.
    if data.recordPlayed == false then return true end
    local progressionData = ProgressionData(data)
    self:_RunStep("XPManager", ArcadiaNexus.XPManager, "HandleGameResult", progressionData)
    self:_RunStep("AchievementManager", ArcadiaNexus.AchievementManager, "HandleGameResult", progressionData)
    self:_RunStep("ChallengeManager", ArcadiaNexus.ChallengeManager, "HandleGameResult", progressionData)
    self:_RunStep("StreakManager", ArcadiaNexus.StreakManager, "HandleGameResult", progressionData)
    return true
end

function GRP:_RunStep(label, module, method, data)
    if not module or not module[method] then return end
    local ok, err = pcall(module[method], module, data)
    if not ok then
        GH_LogError("GameResultProcessor", label .. ": " .. tostring(err))
    end
end

function GRP:_ProcessMatch(data)
    local store = ArcadiaNexus.MatchStore
    local character, key = self:_Identity(data)
    if not store or not character then return false end
    self._inflight = self._inflight or {}
    if self._inflight[key] then return false end
    self._inflight[key] = true
    local function done(ok)
        self._inflight[key] = nil
        self._booking = false
        if ok then data.matchBooked = true end
        return ok == true
    end

    local rec, status = store.BeginBooking(character, key, data)
    if status == "complete" then return done(true) end
    if type(rec) ~= "table" then return done(false) end
    if rec.steps.score and type(rec.derived) == "table" then
        data.newHighscore = rec.derived.newHighscore == true
    end

    if not rec.steps.score and ArcadiaNexus.ScoreManager and ArcadiaNexus.ScoreManager.HandleGameResult then
        local ok, err = self:_CommitStep(function()
            ArcadiaNexus.ScoreManager:HandleGameResult(data)
        end)
        if not ok then
            GH_LogError("GameResultProcessor", "ScoreManager: " .. tostring(err))
            return done(false)
        end
        store.CommitBookingStep(character, key, "score", { newHighscore = data.newHighscore == true })
        self:_Publish()
    end

    if data.recordPlayed == false then
        store.FinishBooking(character, key)
        return done(true)
    end

    local progression = ProgressionData(data)

    local steps = {
        { "xp", "XPManager", ArcadiaNexus.XPManager },
        { "achievements", "AchievementManager", ArcadiaNexus.AchievementManager },
        { "challenges", "ChallengeManager", ArcadiaNexus.ChallengeManager },
        { "streak", "StreakManager", ArcadiaNexus.StreakManager },
    }
    for i = 1, #steps do
        local id, label, module = steps[i][1], steps[i][2], steps[i][3]
        if not rec.steps[id] and module and module.HandleGameResult then
            local ok, err = self:_CommitStep(function()
                module:HandleGameResult(progression)
            end)
            if not ok then
                GH_LogError("GameResultProcessor", label .. ": " .. tostring(err))
                return done(false)
            end
            store.CommitBookingStep(character, key, id)
            self:_Publish()
        end
    end

    store.FinishBooking(character, key)
    return done(true)
end

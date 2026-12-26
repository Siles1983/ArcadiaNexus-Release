--[[
    Gaming Hub
    Core/ScoreManager.lua
    Version: 1.0.0

    Verantwortlichkeiten:
      - Highscore-Verwaltung (Top 3 pro Spiel + Difficulty)
      - Win/Loss/Draw-Statistiken pro Spiel
      - Keine UI-Abhängigkeiten
      - Kein Spiel schreibt direkt in die DB
      - Wird von GameResultProcessor aufgerufen (nicht direkt auf GAME_RESULT)

    GAME_RESULT-Event Payload (Standard für alle Spiele):
      {
        gameId     = "TICTACTOE",   -- exakt RegisterGame.id (UPPERCASE)
        difficulty = "normal",      -- "easy"|"normal"|"hard" oder nil
        score      = 150,           -- numerischer Score (0 wenn kein Konzept)
        result     = "WIN",         -- "WIN"|"LOSS"|"DRAW"|"STATS"
        recordPlayed = true,        -- false: nur Score/Stats, kein Gespielt/W-L
        stats      = { … },         -- optional; numerisch → customStats (max)
      }

    Öffentliche API:
      SM:GetScores(gameId, difficulty)  → { highscores={}, wins=N, losses=N, draws=N, gamesPlayed=N, bestLevel=N, customStats={} }
      SM:GetBestScore(gameId, difficulty) → bester Score (Highscore #1)
      SM:GetAllGames()                  → { gameId = { difficulties = {...} } }
      SM:GetGameTotals(gameId)          → { plays, wins, losses, draws, bestScore }
      SM:GetOverallTotals(lb)           → { wins, losses, draws, games } über alle Spiele
      SM:GetRankedGames()               → { { gameId, plays, ... }, ... } nach Partien
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.ScoreManager = {}

local SM = ArcadiaNexus.ScoreManager

-- ============================================================
-- Konstanten
-- ============================================================

local MAX_HIGHSCORES = 3   -- Nur Top 3 speichern

-- ============================================================
-- DB-Init
-- ============================================================

function SM:Init()
    GH_LogInfo("ScoreManager", "Leaderboard bereit")
    ArcadiaNexus.StatsStore.GetLeaderboard()
end

-- ============================================================
-- Sicherstellen dass Eintrag existiert
-- ============================================================

-- ============================================================
-- Spielregeln (Phase 2.4)
-- Jedes Spiel deklariert seine Bestenlisten-Regeln im Ergebnisvertrag (Games/<Spiel>/Results.lua),
-- Feld `score`. Der ScoreManager kennt keine Spiel-IDs. Alle Felder optional:
--   runs       = true                         Highscores pro Lauf (runId): ein Lauf belegt höchstens einen Platz.
--                                            Keine Erlaubnis zur Mehrfachbuchung: Bei einer Wiederholung bleiben bestLevel und
--                                            customStats wie gebucht (data.replayFrozen, außer progress-Verträge).
--   zeroCounts = function(data) → bool        Score 0 zählt als Highscore
--   normalize  = function(entry, key)         Formatmarker beim Lesen (idempotent)
--   oldScoreKeys = { "easy", … } | true       Highscores unter diesen Schlüsseln (true: unter allen) stammen aus
--                                              alten Regeln und werden beim Lesen verworfen; Zähler bleiben
--                                              (PLAN_HISTORISCHE_HIGHSCORES Schritt 3)
--   mergeKeys  = { alt = "neu", … }           Einträge entfallener Schlüssel gehen in einem anderen auf (Zähler als
--                                              Summe, Bestwerte als Höchstwert); der alte Eintrag wird entfernt
--   played     = function(entry, data) → bool  eigene Zählung von Gespielt/Siegen; true = erledigt
--   aggregate  = function(entry, data) → bool  spielbezogene Werte vor Level/Stats/Highscores; true = fertig
--   level      = function(data, stats) → n     Quelle für bestLevel statt der Standardfelder
-- ============================================================

local NO_RULES = {}

local function Rules(gameId)
    local LR = ArcadiaNexus.LocalResults
    local contract = LR and LR.GetContract and LR:GetContract(gameId)
    return contract and contract.score or NO_RULES
end

-- Archivfelder früherer Versionen (nur Feldnamen, keine Spiel-IDs). Sie werden nicht mehr geschrieben (Gate).
local HISTORICAL_FIELDS = { "legacyHighscores", "legacyHighscoreRuns", "legacyCampaignScores" }

local function IsOldScoreKey(oldKeys, key)
    if oldKeys == true then return true end
    if type(oldKeys) ~= "table" then return false end
    for i = 1, #oldKeys do if oldKeys[i] == key then return true end end
    return false
end

--- Historische Highscores eines Eintrags verwerfen; Zähler und alle übrigen Felder bleiben.
--- Idempotent ohne Marker: geschrieben wird nur, wenn noch etwas zu löschen ist.
local function DropHistoricalScores(entry, key, oldKeys)
    for i = 1, #HISTORICAL_FIELDS do
        if entry[HISTORICAL_FIELDS[i]] ~= nil then entry[HISTORICAL_FIELDS[i]] = nil end
    end
    local copy = entry.legacyStats
    if type(copy) == "table" then copy.highscores, copy.highscoreRuns = nil, nil end
    if IsOldScoreKey(oldKeys, key) then
        if type(entry.highscores) == "table" and #entry.highscores > 0 then entry.highscores = {} end
        if entry.highscoreRuns ~= nil then entry.highscoreRuns = nil end
    end
end

--- Rangfolge der Läufe: höhere Punktzahl zuerst, bei Gleichstand die bisherige Reihenfolge (`order`). table.sort ist
--- nicht stabil, ohne `order` tauschen gleich gute Läufe die Plätze (Audit 1.3.0, N-090).
local function ByScore(a, b)
    if a.score == b.score then return a.order < b.order end
    return a.score > b.score
end

local function PlayedCount(entry)
    local played = tonumber(entry.gamesPlayed)
    if played and played > 0 then return played end
    return (entry.wins or 0) + (entry.losses or 0) + (entry.draws or 0)
end

--- Eintrag `from` in `into` aufgehen lassen: Zähler als Summe, Bestwerte als Höchstwert, Highscores als gemeinsame
--- Top 3. Übrige Felder kommen nur mit, wenn `into` sie nicht hat.
local function MergeEntry(into, from)
    into.gamesPlayed = PlayedCount(into) + PlayedCount(from)
    for _, field in ipairs({ "wins", "losses", "draws" }) do
        into[field] = (into[field] or 0) + (from[field] or 0)
    end
    if into.bestLevel or from.bestLevel then
        into.bestLevel = math.max(into.bestLevel or 0, from.bestLevel or 0)
    end
    if type(from.customStats) == "table" then
        into.customStats = into.customStats or {}
        for key, value in pairs(from.customStats) do
            local prev = into.customStats[key]
            if prev == nil or type(value) == "number" and type(prev) == "number" and value > prev then
                into.customStats[key] = value
            end
        end
    end
    local records, withRuns = {}, into.highscoreRuns ~= nil or from.highscoreRuns ~= nil
    for _, entry in ipairs({ into, from }) do
        for i, score in ipairs(entry.highscores or {}) do
            records[#records + 1] = { score = score, runId = entry.highscoreRuns and entry.highscoreRuns[i] or false,
                order = #records }
        end
    end
    table.sort(records, ByScore)
    into.highscores, into.highscoreRuns = {}, withRuns and {} or nil
    for i = 1, math.min(MAX_HIGHSCORES, #records) do
        into.highscores[i] = records[i].score
        if withRuns then into.highscoreRuns[i] = records[i].runId end
    end
    for field, value in pairs(from) do
        if into[field] == nil and field ~= "highscoreRuns" then into[field] = value end
    end
end

--- Entfallene Schlüssel zusammenführen. Idempotent ohne Marker: Der alte Eintrag ist danach weg.
local function MergeKeys(entries, mergeKeys)
    for oldKey, newKey in pairs(mergeKeys) do
        local from = entries[oldKey]
        if type(from) == "table" and oldKey ~= newKey then
            if type(entries[newKey]) == "table" then MergeEntry(entries[newKey], from)
            else entries[newKey] = from end
            entries[oldKey] = nil
        end
    end
end

--- Alle Einträge der Bestenliste auf das aktuelle Format bringen (StatsStore.GetLeaderboard).
function SM:NormalizeLeaderboard(lb)
    if type(lb) ~= "table" then return end
    for gameId, entries in pairs(lb) do
        if type(entries) == "table" then
            local rules = Rules(gameId)
            for key, entry in pairs(entries) do
                if type(entry) == "table" then
                    if rules.normalize then rules.normalize(entry, key) end
                    DropHistoricalScores(entry, key, rules.oldScoreKeys)
                end
            end
            if rules.mergeKeys then MergeKeys(entries, rules.mergeKeys) end
        end
    end
end

-- Spielneutrale Bausteine für normalize/aggregate der Spiele.

--- Highscores nach alten Regeln verwerfen und eine neue, vergleichbare Rangliste beginnen.
--- Es gibt kein Archiv mehr (PLAN_HISTORISCHE_HIGHSCORES): nur die aktuelle Top 3 wird gezeigt.
function SM.DiscardHighscores(entry)
    entry.highscores, entry.highscoreRuns = {}, nil
end

--- Komplette Wertung neu beginnen: Highscores verwerfen, Zähler (S/N/Gespielt, bestes Level, Werte) sichern.
--- Die gesicherten Zähler zeigt keine Bestenliste; Summen und Erfolge zählen sie weiter (SM.EntryTotals).
function SM.ArchiveRun(entry)
    entry.legacyWins = entry.wins or 0; entry.legacyLosses = entry.losses or 0
    entry.legacyGamesPlayed = entry.gamesPlayed or 0; entry.legacyBestLevel = entry.bestLevel or 0
    entry.legacyCustomStats = entry.customStats
    entry.highscores = {}; entry.highscoreRuns = nil; entry.customStats = {}
    entry.wins, entry.losses, entry.gamesPlayed, entry.bestLevel = 0, 0, 0, 0
end

function SM:_EnsureEntry(gameId, difficulty)
    local lb = ArcadiaNexus.StatsStore.GetLeaderboard()
    if not lb[gameId] then
        lb[gameId] = {}
    end
    local key = difficulty or "default"
    if not lb[gameId][key] then
        lb[gameId][key] = {
            highscores = {},
            wins       = 0,
            losses     = 0,
            draws      = 0,
        }
    end
    local entry = lb[gameId][key]
    -- Neue Einträge bekommen die Formatmarker des Spiels sofort.
    local normalize = Rules(gameId).normalize
    if normalize then normalize(entry, key) end
    return entry
end

--- Zählt ein spieleigenes Feld des Bestenlisten-Eintrags hoch (z. B. fehlerfreie Siege), statt dass Spiele
--- _EnsureEntry benutzen (PLAN_AUDIT_2026-11-22, G-08). Nur aus einer Buchung (Vertrag apply) aufrufen.
function SM:IncrementStat(gameId, difficulty, field, delta)
    if type(gameId) ~= "string" or type(field) ~= "string" then return nil end
    local entry = self:_EnsureEntry(gameId, difficulty)
    entry[field] = (tonumber(entry[field]) or 0) + (tonumber(delta) or 1)
    return entry[field]
end

-- ============================================================
-- GAME_RESULT verarbeiten
-- ============================================================

function SM:HandleGameResult(data)
    if not data or not data.gameId or not data.result then return end

    -- Difficulty-Key normalisieren: "EASY"/"NORMAL"/"HARD" → "easy"/"normal"/"hard"
    -- Manche Spiele liefern Großbuchstaben
    local difficulty = data.difficulty
    if type(difficulty) == "string" then
        difficulty = difficulty:lower()
    end

    local entry = self:_EnsureEntry(data.gameId, difficulty)
    local rules = Rules(data.gameId)

    local recordPlayed = data.recordPlayed ~= false
    if recordPlayed and rules.played and rules.played(entry, data) then
        -- Das Spiel hat Gespielt/Siege selbst gezählt.
    elseif recordPlayed then
        entry.gamesPlayed = (entry.gamesPlayed or 0) + 1
        if data.result == "WIN" then
            entry.wins = (entry.wins or 0) + 1
        elseif data.result == "LOSS" then
            entry.losses = (entry.losses or 0) + 1
        elseif data.result == "DRAW" then
            entry.draws = (entry.draws or 0) + 1
        end
    end

    -- Spielbezogene Werte (Etappen, Levelbestwerte, Kampagne). true: Spiel hat das Ergebnis vollständig verbucht.
    if rules.aggregate and rules.aggregate(entry, data) then return end

    -- Wiederholung ohne progress (LocalResults setzt replayFrozen): Bestwerte bleiben, wie die Erstbuchung sie gesetzt
    -- hat. Sonst könnte dieselbe runId mit höheren Zahlen Rekorde und darauf beruhende Erfolge anheben
    -- (PLAN_SCOREMANAGER_REPLAY, Suite replay_stats).
    local frozen = data.replayFrozen == true

    -- Höchstes erreichtes Level (Standard: clearedWave / levelReached / waveReached / level)
    local stats = data.stats
    local levelReached
    if stats and rules.level then
        levelReached = rules.level(data, stats)
    elseif stats then
        levelReached = tonumber(stats.clearedWave) or tonumber(stats.levelReached)
            or tonumber(stats.waveReached) or tonumber(stats.level)
    end
    if not frozen and levelReached and levelReached > (entry.bestLevel or 0) then
        entry.bestLevel = levelReached
    end

    -- Zusätzliche Statistiken aus GAME_RESULT.stats (max-Aggregation)
    if data.stats and not frozen then
        entry.customStats = entry.customStats or {}
        for key, val in pairs(data.stats) do
            if key ~= "levelReached" and type(val) == "number" then
                local prev = entry.customStats[key]
                if not prev or val > prev then
                    entry.customStats[key] = val
                end
            end
        end
    end

    -- Highscore eintragen und auf Top 3 kürzen (nur positive Scores)
    local score = data.score or 0
    -- Lokale Wiederholung (Beleg vorhanden): Ohne score.runs gibt es keinen Platz je Lauf, ein erneutes Eintragen
    -- würde denselben Lauf doppelt führen. Mit runs ersetzt der Lauf seinen Platz wie bisher (PLAN_AUDIT_2026-11-22, K-04).
    if data.localReplay and not (rules.runs and data.runId) then
        data.newHighscore = false
        self:_RecordDeclaredMetrics(entry, data)
        return
    end
    if (score > 0 or score == 0 and rules.zeroCounts and rules.zeroCounts(data)) and not data.skipHighscores then
        local hs = entry.highscores
        -- Alten Bestwert VOR dem Eintragen merken (für ChallengeManager)
        local prevBest = hs[1] or 0
        data.newHighscore = (score > prevBest)
        if rules.runs and data.runId then
            local records, found = {}, false
            local ids = entry.highscoreRuns or {}
            for i, value in ipairs(hs) do
                if ids[i] == data.runId then
                    if not found then records[#records + 1] = { score = math.max(value, score), runId = data.runId } end
                    found = true
                else records[#records + 1] = { score = value, runId = ids[i] or false } end
            end
            if not found then records[#records + 1] = { score = score, runId = data.runId } end
            for i, record in ipairs(records) do record.order = i end
            table.sort(records, ByScore)
            entry.highscoreRuns = {}
            for i = 1, math.min(MAX_HIGHSCORES, #records) do
                hs[i], entry.highscoreRuns[i] = records[i].score, records[i].runId
            end
            for i = #hs, math.min(MAX_HIGHSCORES, #records) + 1, -1 do hs[i] = nil end
        else
            -- Numeric API and pre-existing writers retain their behavior. Keep
            -- metadata aligned if a writer without runId touches this entry.
            table.insert(hs, score)
            if entry.highscoreRuns then
                local records = {}
                for i, value in ipairs(hs) do records[i] = {score=value, runId=entry.highscoreRuns[i] or false, order=i} end
                table.sort(records, ByScore)
                entry.highscoreRuns = {}
                for i, record in ipairs(records) do hs[i], entry.highscoreRuns[i] = record.score, record.runId end
            else table.sort(hs, function(a, b) return a > b end) end
        end
        while #hs > MAX_HIGHSCORES do
            table.remove(hs)
            if entry.highscoreRuns then table.remove(entry.highscoreRuns) end
        end
    end
    self:_RecordDeclaredMetrics(entry,data)
end

-- Separate metric lists never enter score or max-stat aggregation. Schema
-- owns eligibility, ordering and storage field. Ties keep insertion order.
function SM:_RecordDeclaredMetrics(entry,data)
    local LR=ArcadiaNexus.LeaderboardRegistry
    local schema=LR and LR.GetSchema(data.gameId)
    for _,section in ipairs(schema and schema.sections or {}) do
        if section.type=="top_scores" and section.resultField and section.field
            and (not section.result or section.result==data.result) and data.runId then
            local value=data[section.resultField]
            if type(value)=="number" and value==math.floor(value) and value>=0 and value<math.huge then
                local records=entry[section.field] or {}
                local best=records[1] and records[1].value
                data.newMetricRecords=data.newMetricRecords or {}
                data.newMetricRecords[section.field]=not data.localReplay and
                    (best==nil or (section.order=="asc" and value<best) or (section.order~="asc" and value>best))
                local found=false
                for _,record in ipairs(records) do if record.runId==data.runId then found=true end end
                if not found then records[#records+1]={value=value,runId=data.runId} end
                for i,record in ipairs(records) do record._order=i end
                table.sort(records,function(a,b)
                    if a.value==b.value then return a._order<b._order end
                    if section.order=="asc" then return a.value<b.value end
                    return a.value>b.value
                end)
                while #records>(section.count or 3) do table.remove(records) end
                for _,record in ipairs(records) do record._order=nil end
                entry[section.field]=records
            end
        end
    end
end

-- ============================================================
-- Öffentliche Abfrage-API
-- ============================================================

-- Gibt Scores für ein Spiel + Difficulty zurück
-- difficulty = nil → key "default"
function SM:GetScores(gameId, difficulty)
    -- Ebenfalls normalisieren für konsistente Abfragen
    if type(difficulty) == "string" then
        difficulty = difficulty:lower()
    end
    local key   = difficulty or "default"
    local lb    = ArcadiaNexus.StatsStore.GetLeaderboard()
    if not lb or not lb[gameId] or not lb[gameId][key] then
        return {
            highscores  = {},
            wins        = 0,
            losses      = 0,
            draws       = 0,
            gamesPlayed = 0,
            customStats = {},
        }
    end
    -- GetLeaderboard hat alle Einträge bereits normalisiert (SM:NormalizeLeaderboard).
    return lb[gameId][key]
end

-- Optionales lb reicht die bereits gelesene Tabelle innerhalb einer Abfrage weiter.
function SM:GetAllEntries(gameId, lb)
    if lb == nil then lb = ArcadiaNexus.StatsStore.GetLeaderboard() end
    if not lb or not lb[gameId] then return {} end
    local list = {}
    for _, entry in pairs(lb[gameId]) do
        if type(entry) == "table" then list[#list + 1] = entry end
    end
    return list
end

-- Gibt alle bekannten GameIDs zurück
function SM:GetAllGames()
    return ArcadiaNexus.StatsStore.GetLeaderboard()
end

--- Partien eines Eintrags: laufende Zähler, dazu die beim Regelwechsel gesicherten (legacy…) und die Kampagnenlevel.
--- Alle Summen gehen hierüber (Audit 1.3.0, N-005 und N-052); Ranglistenseiten lesen weiter die Einzelfelder.
--- @return number wins, number losses, number draws, number plays
function SM.EntryTotals(entry)
    local wins, losses = entry.wins or 0, entry.losses or 0
    local draws = entry.draws or 0
    local campaignWins, campaignLosses = entry.campaignWins or 0, entry.campaignLosses or 0
    -- Nur mit SM.ArchiveRun gesicherte Partien; eigene legacy-Felder eines Spiels (z. B. Wellen) sind keine.
    local oldWins, oldLosses, oldPlays = 0, 0, tonumber(entry.legacyGamesPlayed)
    if oldPlays then
        oldWins, oldLosses = entry.legacyWins or 0, entry.legacyLosses or 0
        if oldPlays <= 0 then oldPlays = oldWins + oldLosses end
    end
    return wins + oldWins + campaignWins, losses + oldLosses + campaignLosses, draws,
        PlayedCount(entry) + (oldPlays or 0) + campaignWins + campaignLosses
end

--- Summe über alle Spiele; games = Siege + Niederlagen + Unentschieden (Erfolg „Spielsüchtig“).
function SM:GetOverallTotals(lb)
    if lb == nil then lb = ArcadiaNexus.StatsStore.GetLeaderboard() end
    local wins, losses, draws = 0, 0, 0
    for gameId in pairs(lb or {}) do
        for _, entry in ipairs(self:GetAllEntries(gameId, lb)) do
            local w, l, d = SM.EntryTotals(entry)
            wins, losses, draws = wins + w, losses + l, draws + d
        end
    end
    return { wins = wins, losses = losses, draws = draws, games = wins + losses + draws }
end

function SM:GetGameTotals(gameId, lb)
    local plays, wins, losses, draws, best = 0, 0, 0, 0, 0
    for _, entry in ipairs(self:GetAllEntries(gameId, lb)) do
        local w, l, d, played = SM.EntryTotals(entry)
        plays, wins, losses, draws = plays + played, wins + w, losses + l, draws + d
        for _, hs in ipairs(entry.highscores or {}) do
            if type(hs) == "number" and hs > best then
                best = hs
            end
        end
    end
    return {
        plays     = plays,
        wins      = wins,
        losses    = losses,
        draws     = draws,
        bestScore = best,
    }
end

function SM:GetRankedGames(lb)
    if lb == nil then lb = ArcadiaNexus.StatsStore.GetLeaderboard() end
    local list = {}
    if type(lb) ~= "table" then return list end
    for gameId, _ in pairs(lb) do
        local totals = self:GetGameTotals(gameId, lb)
        if totals.plays > 0 then
            totals.gameId = gameId
            list[#list + 1] = totals
        end
    end
    table.sort(list, function(a, b)
        if a.plays ~= b.plays then
            return a.plays > b.plays
        end
        return tostring(a.gameId) < tostring(b.gameId)
    end)
    return list
end

-- Bester gespeicherter Score (Highscore #1) für Spiel + Difficulty
function SM:GetBestScore(gameId, difficulty)
    local entry = self:GetScores(gameId, difficulty)
    return (entry.highscores and entry.highscores[1]) or 0
end

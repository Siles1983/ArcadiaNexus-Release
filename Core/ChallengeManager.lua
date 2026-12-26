--[[
    ArcadiaNexus – ChallengeManager
    Core/ChallengeManager.lua
    Verwaltet Daily/Weekly Challenges und Spiel des Tages.
    Gleicher Seed = gleiche Challenges für alle Spieler täglich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local CM = {}
ArcadiaNexus.ChallengeManager = CM

-- ============================================================
-- CHALLENGE-POOL
-- Format: { id, diff, gameId, title_de, title_en, desc_de, desc_en,
--           goal, metric, reward={xp,gold} }
-- metric: "score"|"wins"|"gamesPlayed"|"highscore"
--         "stat" (nur spielgebunden, PLAN_MRGLBASH E-MB1): liest den Zahlenwert data.stats[stat] des Ergebnisses,
--         statMode "max" (Standard, bester Wert des Tages) oder "sum" (Summe des Tages). Das Spiel bestimmt die Werte.
-- Hier stehen nur spielübergreifende Challenges (gameId = nil). Spielgebundene Tages-Challenges
-- deklariert das Spiel in Games/<Spiel>/Challenges.lua über CM:RegisterChallenges (Phase 2.5).
-- Challenges unbekannter oder DevOnly-Spiele filtert FilterKnownChallenges beim Auslosen.
-- ============================================================
local GAME_DAILIES = {}
local GAME_WEEKLIES = {}   -- spielgebundene Wochen-Challenges (diff = "WEEKLY"), ziehen mit dem Wochenpool
local DAILY_DIFF = { EASY = true, MEDIUM = true, HARD = true, WEEKLY = true }

--- Ein Spiel meldet seine Challenges an (aus Games/<Spiel>/Challenges.lua).
--- diff EASY|MEDIUM|HARD = Tages-Challenge, diff WEEKLY = Wochen-Challenge (losen mit dem Wochenpool).
function CM:RegisterChallenges(gameId, list)
    assert(type(gameId) == "string" and type(list) == "table", "RegisterChallenges(gameId, list)")
    for _, def in ipairs(list) do
        assert(type(def.id) == "string" and DAILY_DIFF[def.diff], "Challenge braucht id und diff")
        if def.metric == "stat" then
            assert(type(def.stat) == "string" and (def.statMode == nil or def.statMode == "max" or def.statMode == "sum"),
                "Challenge mit metric stat braucht stat und statMode max|sum: " .. def.id)
        end
        for _, known in ipairs(GAME_DAILIES) do assert(known.id ~= def.id, "Challenge doppelt: " .. def.id) end
        for _, known in ipairs(GAME_WEEKLIES) do assert(known.id ~= def.id, "Challenge doppelt: " .. def.id) end
        def.gameId = gameId
        if def.diff == "WEEKLY" then
            GAME_WEEKLIES[#GAME_WEEKLIES + 1] = def
        else
            GAME_DAILIES[#GAME_DAILIES + 1] = def
        end
    end
end

local DAILY_POOL = {
    -- EINFACH
    { id="d_play1",      diff="EASY",   gameId=nil,         title_de="Spieler des Tages",    title_en="Player of the Day",
      desc_de="Spiele 1x ein beliebiges Spiel",              desc_en="Play any game 1 time",
      goal=1,  metric="gamesPlayed",  reward={xp=20,  gold=1} },

    -- MITTEL
    { id="d_win3",       diff="MEDIUM", gameId=nil,         title_de="Siegesserie",          title_en="Winning Streak",
      desc_de="Gewinne 3x beliebige Spiele",                  desc_en="Win 3 games of any type",
      goal=3,  metric="wins",         reward={xp=40,  gold=3} },

    { id="d_hard_win",   diff="MEDIUM", gameId=nil,         title_de="Herausforderung",      title_en="Challenge Accepted",
      desc_de="Gewinne 1x auf Schwer",                        desc_en="Win 1 game on Hard",
      goal=1,  metric="wins_hard",    reward={xp=50,  gold=5} },

    -- SCHWER
    { id="d_win5",       diff="HARD",   gameId=nil,         title_de="Unaufhaltsam",         title_en="Unstoppable",
      desc_de="Gewinne 5x beliebige Spiele",                  desc_en="Win 5 games of any type",
      goal=5,  metric="wins",         reward={xp=75,  gold=8} },

    { id="d_topscore",   diff="HARD",   gameId=nil,         title_de="Rekordbrecher",        title_en="Record Breaker",
      desc_de="Erreiche deinen Highscore in einem Spiel",     desc_en="Beat your highscore in any game",
      goal=1,  metric="highscore",    reward={xp=80,  gold=10} },

    { id="d_2hard_nodeath",diff="HARD", gameId=nil,         title_de="Unbesiegbar",          title_en="Invincible",
      desc_de="Gewinne 2x auf Schwer ohne Niederlage dazwischen", desc_en="Win 2 Hard games without a loss in between",
      goal=2,  metric="wins_hard_nodeath", reward={xp=100, gold=15} },

    { id="d_play5",      diff="HARD",   gameId=nil,         title_de="Marathon-Spieler",     title_en="Marathon Player",
      desc_de="Spiele 5x beliebige Spiele",                   desc_en="Play 5 games of any type",
      goal=5,  metric="gamesPlayed",  reward={xp=60,  gold=7} },
}

local WEEKLY_POOL = {
    { id="w_win10",    title_de="Wöchentlicher Sieger",    title_en="Weekly Victor",
      desc_de="Gewinne 10x beliebige Spiele",               desc_en="Win 10 games of any type",
      goal=10, metric="wins",        reward={xp=200, gold=30} },

    { id="w_5games",   title_de="Allrounder",              title_en="All-Rounder",
      desc_de="Spiele 5 verschiedene Spieltypen",            desc_en="Play 5 different game types",
      goal=5,  metric="uniqueGames", reward={xp=150, gold=25} },

    { id="w_3hs",      title_de="Highscore-Jäger",         title_en="Highscore Hunter",
      desc_de="Schlage in 3 verschiedenen Spielen deinen Highscore", desc_en="Beat your highscore in 3 different games",
      goal=3,  metric="hsGames",     reward={xp=300, gold=50} },

    { id="w_play20",   title_de="Ausdauer-Gamer",          title_en="Endurance Gamer",
      desc_de="Spiele insgesamt 20 Spiele diese Woche",      desc_en="Play 20 total games this week",
      goal=20, metric="gamesPlayed", reward={xp=180, gold=28} },

    { id="w_hard3",    title_de="Schwere Woche",           title_en="Hard Week",
      desc_de="Gewinne 3x auf Schwer",                      desc_en="Win 3 games on Hard",
      goal=3,  metric="wins_hard",   reward={xp=220, gold=35} },
}

-- ============================================================
-- ZEITSTEMPEL-HELPERS
-- ============================================================
-- Alle Tagesgrenzen kommen aus Core/DayClock.lua (Realm-Mitternacht, PLAN_AUDIT_2026-11-22 K-01). Vorher galten für Reset,
-- Seed/Spiel des Tages und Streak drei verschiedene Zeitbasen.
local function Clock() return ArcadiaNexus.DayClock end

--- Seed des heutigen Realm-Tags (Sekunden bis Mitternacht dieses Datums seit 1970; früher UTC-Mitternacht).
function CM:_GetDayTimestamp()
    local DC = Clock()
    return DC.SeedOf(DC.Today())
end

--- Seed des Montags der aktuellen Realm-Woche.
function CM:_GetWeekTimestamp()
    local DC = Clock()
    return DC.SeedOf(DC.WeekStart(DC.Today()))
end

--- YYYYMMDD des heutigen Realm-Tags (auch ohne Kalender-API dasselbe Format).
function CM:_DateInt()
    local DC = Clock()
    return DC.DateInt(DC.Today())
end

function CM:_WeekInt()
    return math.floor(self:_GetWeekTimestamp() / 86400)
end

-- _DateInt uses YYYYMMDD when the calendar API is available. Convert that
-- value to a consecutive day number so month and year boundaries count.
local function DaySerial(dateInt)
    if type(dateInt) ~= "number" then return nil end
    if dateInt < 10000000 then return dateInt end
    local year = math.floor(dateInt / 10000)
    local month = math.floor(dateInt / 100) % 100
    local day = dateInt % 100
    local a = math.floor((14 - month) / 12)
    local y = year + 4800 - a
    local m = month + 12 * a - 3
    return day + math.floor((153 * m + 2) / 5) + 365 * y
        + math.floor(y / 4) - math.floor(y / 100)
        + math.floor(y / 400) - 32045
end

local function AdvanceStreak(history, key, period, step)
    if type(period) ~= "number" then return end
    local streak = history[key]
    if type(streak) ~= "table" then
        streak = { current = 0, best = 0, lastPeriod = nil }
        history[key] = streak
    end
    if streak.lastPeriod == period then return end
    streak.current = (streak.lastPeriod == period - step)
        and ((streak.current or 0) + 1) or 1
    streak.best = math.max(streak.best or 0, streak.current)
    streak.lastPeriod = period
end

-- ============================================================
-- DETERMINISTISCHER SHUFFLE (ArrayUtils)
-- ============================================================
local AU = ArcadiaNexus.ArrayUtils

local function IsKnownGame(gameId)
    if gameId == nil then return true end
    local GR = ArcadiaNexus.GameRegistry
    local info = GR and GR.GetById and GR.GetById(gameId)
    return type(info) == "table" and info.devOnly ~= true
end

local function FilterKnownChallenges(pool)
    local out = {}
    for _, c in ipairs(pool) do
        if IsKnownGame(c.gameId) then
            out[#out + 1] = c
        else
            GH_LogWarn("ChallengeManager", "Challenge '" .. tostring(c.id) ..
                "' ignoriert: unbekannte gameId '" .. tostring(c.gameId) .. "'")
        end
    end
    return out
end

function CM:_HasInvalidActive()
    local db = ArcadiaNexus.StatsStore.GetChallenges()
    local function scan(list)
        if type(list) ~= "table" then return false end
        for _, ch in ipairs(list) do
            if ch and not IsKnownGame(ch.gameId) then return true end
        end
        return false
    end
    return scan(db.daily and db.daily.active) or scan(db.weekly and db.weekly.active)
end

-- ============================================================
-- CHALLENGE-GENERIERUNG
-- ============================================================
--- Tagespool: spielübergreifende + angemeldete Challenges, nach id sortiert.
--- Die Sortierung macht die Auslosung unabhängig von der Ladereihenfolge der Spiele.
function CM:_DailyPool()
    local pool = {}
    for _, c in ipairs(DAILY_POOL) do pool[#pool + 1] = c end
    for _, c in ipairs(GAME_DAILIES) do pool[#pool + 1] = c end
    table.sort(pool, function(a, b) return a.id < b.id end)
    return pool
end

--- Definition einer Challenge nach id und ihre Art ("daily" | "weekly"); nil, wenn unbekannt.
--- Für Anzeigen (Verlauf), die nur die id kennen.
function CM:GetDefinition(id)
    if type(id) ~= "string" then return nil end
    for _, c in ipairs(WEEKLY_POOL) do if c.id == id then return c, "weekly" end end
    for _, c in ipairs(DAILY_POOL) do if c.id == id then return c, "daily" end end
    for _, c in ipairs(GAME_DAILIES) do if c.id == id then return c, "daily" end end
    for _, c in ipairs(GAME_WEEKLIES) do if c.id == id then return c, "weekly" end end
    return nil
end

--- Ist für dieses Spiel gerade eine Challenge mit diesem Zähler (metric "stat") offen? Für Spiele, die kleine Aktionen nur
--- dann buchen, wenn sie eine Challenge voranbringen (sonst füllt jede Aktion das Ergebnis-Journal).
function CM:HasOpenStat(gameId, stat)
    for _, list in ipairs({ self:GetDailies(), self:GetWeekly() }) do
        for _, ch in ipairs(list) do
            if not ch.claimed and ch.gameId == gameId and ch.metric == "stat" and ch.stat == stat then return true end
        end
    end
    return false
end

--- Wochenpool: spielübergreifende Liste in fester Reihenfolge, dahinter angemeldete Spiel-Wochen-Challenges nach id.
--- Ohne angemeldete Spiel-Challenges ist der Pool unverändert (gleiche Auslosung wie bisher).
function CM:_WeeklyPool()
    local pool = {}
    for _, c in ipairs(WEEKLY_POOL) do pool[#pool + 1] = c end
    local extra = {}
    for _, c in ipairs(GAME_WEEKLIES) do extra[#extra + 1] = c end
    table.sort(extra, function(a, b) return a.id < b.id end)
    for _, c in ipairs(extra) do pool[#pool + 1] = c end
    return pool
end

--- Art einer aktiven Challenge: "weekly", wenn sie in der aktiven Wochen-Challenge steht, sonst "daily".
function CM:KindOf(ch)
    local db = ArcadiaNexus.StatsStore.GetChallenges()
    local weekly = db.weekly and db.weekly.active
    if type(weekly) == "table" then
        for _, active in ipairs(weekly) do if active == ch then return "weekly" end end
    end
    local _, kind = self:GetDefinition(ch and ch.id)
    return kind or "daily"
end

function CM:_GenerateDailies(dayTs)
    local easy, medium, hard = {}, {}, {}
    for _, c in ipairs(FilterKnownChallenges(self:_DailyPool())) do
        if     c.diff == "EASY"   then table.insert(easy,   c)
        elseif c.diff == "MEDIUM" then table.insert(medium, c)
        elseif c.diff == "HARD"   then table.insert(hard,   c)
        end
    end
    AU.ShuffleSeeded(easy,   dayTs)
    AU.ShuffleSeeded(medium, dayTs + 1)
    AU.ShuffleSeeded(hard,   dayTs + 2)

    local result = {}
    if easy[1]   then table.insert(result, easy[1])   end
    if medium[1] then table.insert(result, medium[1]) end
    if hard[1]   then table.insert(result, hard[1])   end
    return result
end

function CM:_GenerateWeekly(weekTs)
    local pool = {}
    for _, c in ipairs(FilterKnownChallenges(self:_WeeklyPool())) do table.insert(pool, c) end
    AU.ShuffleSeeded(pool, weekTs)
    return pool[1]
end

-- ============================================================
-- INIT / RESET-CHECK
-- ============================================================
function CM:Init()
    ArcadiaNexus.StatsStore.GetChallenges()

    self:_ResetIfNeeded()
    if self:_HasInvalidActive() then
        GH_LogWarn("ChallengeManager", "Aktive Challenges mit unbekannter gameId – neu auslosen")
        local db = ArcadiaNexus.StatsStore.GetChallenges()
        db.daily = nil
        db.weekly = nil
        self:_ResetIfNeeded()
    end
end

function CM:HandleGameResult(data)
    local ok, err = pcall(function()
        CM:_ResetIfNeeded()
        CM:_UpdateProgress(data)
    end)
    if not ok then
        if ArcadiaNexus.ResultTransaction:IsOpen() then error(err) end
        GH_LogError("ChallengeManager", "HandleGameResult: " .. tostring(err))
    end
end

function CM:_ResetIfNeeded()
    local db    = ArcadiaNexus.StatsStore.GetChallenges()
    local today = self:_DateInt()
    local week  = self:_WeekInt()
    local dayTs = self:_GetDayTimestamp()
    local wkTs  = self:_GetWeekTimestamp()

    -- Daily Reset
    if not db.daily or db.daily.date ~= today then
        local defs = self:_GenerateDailies(dayTs)
        local active = {}
        for _, def in ipairs(defs) do
            table.insert(active, {
                id       = def.id,
                diff     = def.diff,
                gameId   = def.gameId,
                title_de = def.title_de,
                title_en = def.title_en,
                desc_de  = def.desc_de,
                desc_en  = def.desc_en,
                goal     = def.goal,
                metric   = def.metric,
                stat     = def.stat,
                statMode = def.statMode,
                reward   = { xp=def.reward.xp, gold=def.reward.gold },
                progress = 0,
                claimed  = false,
            })
        end
        db.daily = { date=today, active=active, hardWinStreak=0 }
    end

    -- Weekly Reset
    if not db.weekly or db.weekly.weekStart ~= week then
        local def = self:_GenerateWeekly(wkTs)
        if def then
            db.weekly = {
                weekStart = week,
                active    = {{
                    id       = def.id,
                    gameId   = def.gameId,
                    title_de = def.title_de,
                    title_en = def.title_en,
                    desc_de  = def.desc_de,
                    desc_en  = def.desc_en,
                    goal     = def.goal,
                    metric   = def.metric,
                    stat     = def.stat,
                    statMode = def.statMode,
                    reward   = { xp=def.reward.xp, gold=def.reward.gold },
                    progress = 0,
                    claimed  = false,
                }},
            }
        end
        -- Wöchentliche Tracking-Sets zurücksetzen
        db._uniqueGames = {}
        db._hsGames     = {}
    end
end

function CM:_UpdateProgress(data)
    local db = ArcadiaNexus.StatsStore.GetChallenges()
    if not db then return end
    -- Unbelohntes Ergebnis (Vertragsfeld ownChallenges): nur Challenges dieses Spiels, keine Serie, keine Sammelzähler.
    local ownOnly = data.ownChallengesOnly == true

    -- Die Serie gehört zum aktuellen Tageszustand und überlebt einen Reload.
    local daily = db.daily or {}
    if ownOnly then                                        -- Serie bleibt stehen
    elseif data.result == "LOSS" then
        daily.hardWinStreak = 0
    elseif data.result == "WIN" and type(data.difficulty) == "string"
           and data.difficulty:lower() == "hard" then
        daily.hardWinStreak = (tonumber(daily.hardWinStreak) or 0) + 1
    end

    -- Highscore-tracking: hat Spieler seinen eigenen Highscore geschlagen?
    -- data.newHighscore wird von ScoreManager VOR dem Eintragen gesetzt
    local beatsHighscore = data.newHighscore == true and not ownOnly

    -- Unique Games für Weekly
    local _uniqueGames = db._uniqueGames or {}
    if data.gameId and not ownOnly then _uniqueGames[data.gameId] = true end
    db._uniqueGames = _uniqueGames

    local _hsGames = db._hsGames or {}
    if beatsHighscore and data.gameId then _hsGames[data.gameId] = true end
    db._hsGames = _hsGames

    -- Alle aktiven Challenges (Daily + Weekly) durchlaufen
    local allActive = {}
    if db.daily and db.daily.active then
        for _, c in ipairs(db.daily.active) do table.insert(allActive, c) end
    end
    if db.weekly and db.weekly.active then
        for _, c in ipairs(db.weekly.active) do table.insert(allActive, c) end
    end

    for _, ch in ipairs(allActive) do
        if not ch.claimed and (not ownOnly or ch.gameId == data.gameId) then
            local m = ch.metric
            local ok = not ch.gameId or ch.gameId == data.gameId

            if m == "gamesPlayed" and ok then
                ch.progress = ch.progress + 1

            elseif m == "wins" and data.result == "WIN" and ok then
                ch.progress = ch.progress + 1

            elseif m == "wins_hard" and data.result == "WIN"
                   and data.difficulty and data.difficulty:lower() == "hard" then
                ch.progress = ch.progress + 1

            elseif m == "score" and data.score and ok then
                ch.progress = math.max(ch.progress, data.score)

            elseif m == "stat" and ch.gameId and ok and type(data.stats) == "table" then
                local v = tonumber(data.stats[ch.stat])
                if v and v > 0 and v ~= math.huge then
                    if ch.statMode == "sum" then ch.progress = ch.progress + v
                    else ch.progress = math.max(ch.progress, v) end
                end

            elseif m == "highscore" and beatsHighscore then
                ch.progress = ch.progress + 1

            elseif m == "wins_hard_nodeath" and data.result == "LOSS" then
                ch.progress = 0

            elseif m == "wins_hard_nodeath" and type(data.difficulty) == "string"
                   and data.difficulty:lower() == "hard" and data.result == "WIN" then
                ch.progress = math.min(daily.hardWinStreak or 0, ch.goal)

            elseif m == "uniqueGames" then
                ch.progress = 0
                for _ in pairs(_uniqueGames) do ch.progress = ch.progress + 1 end

            elseif m == "hsGames" then
                ch.progress = 0
                for _ in pairs(_hsGames) do ch.progress = ch.progress + 1 end
            end

            -- Fertig?
            if ch.progress >= ch.goal then
                if ArcadiaNexus.ResultTransaction:IsOpen() then
                    CM:_Complete(ch)
                else
                    local ok, err = pcall(function() CM:_Complete(ch) end)
                    if not ok then ArcadiaNexus.ReportError("ChallengeManager", err) end
                end
            end
        end
    end

    -- UI-Refresh Signal
    ArcadiaNexus.Engine:Emit("CHALLENGE_PROGRESS", {})
end

-- ============================================================
-- CHALLENGE ABSCHLIESSEN
-- ============================================================
function CM:_Complete(ch)
    ch.claimed = true

    local db = ArcadiaNexus.StatsStore.GetChallenges()
    local hist = db.history
    if db.daily and db.daily.active then
        for _, active in ipairs(db.daily.active) do
            if active == ch then
                AdvanceStreak(hist, "dailyStreak", DaySerial(db.daily.date), 1)
                break
            end
        end
    end
    if db.weekly and db.weekly.active then
        for _, active in ipairs(db.weekly.active) do
            if active == ch then
                AdvanceStreak(hist, "weeklyStreak", db.weekly.weekStart, 7)
                break
            end
        end
    end

    -- Belohnungen
    if ch.reward.xp > 0 then
        ArcadiaNexus.Engine:Emit("ACHIEVEMENT_XP", { amount = ch.reward.xp })
    end
    if ch.reward.gold > 0 then
        local TG = ArcadiaNexus.TavernGold
        if TG then TG:Add(ch.reward.gold, "challenge") end
    end

    -- Statistik
    if hist then
        hist.completedTotal = (hist.completedTotal or 0) + 1
        hist.goldEarned     = (hist.goldEarned or 0) + (ch.reward.gold or 0)
    end

    ArcadiaNexus.Engine:Emit("CHALLENGE_COMPLETE", ch)
end

-- ============================================================
-- SPIEL DES TAGES
-- ============================================================
function CM:GetGameOfDay()
    local dayTs = self:_GetDayTimestamp()
    local GR = ArcadiaNexus.GameRegistry
    -- Ohne Dev-Spiele, auch im DevMode (PLAN_DEVMODE B5): sonst weicht das Spiel des Tages je nach DevMode ab.
    -- Spiele mit gameOfDay = false in RegisterGame bleiben außen vor.
    -- Ausgeblendete Spiele zählen weiter mit, damit die Auslosung nicht von den Einstellungen abhängt.
    local games = GR and GR.GetIds(GR.FILTER_GAME_OF_DAY) or {}
    if #games == 0 then return nil end
    table.sort(games)   -- Sortierung für Konsistenz

    local idx = AU.SeededIndex(#games, dayTs + 9999)
    return games[idx]
end

-- ============================================================
-- PUBLIC GETTER
-- ============================================================
function CM:GetDailies()
    self:_ResetIfNeeded()
    local db = ArcadiaNexus.StatsStore.GetChallenges()
    return (db and db.daily and db.daily.active) or {}
end

function CM:GetWeekly()
    self:_ResetIfNeeded()
    local db = ArcadiaNexus.StatsStore.GetChallenges()
    return (db and db.weekly and db.weekly.active) or {}
end

function CM:GetHistory()
    local db = ArcadiaNexus.StatsStore.GetChallenges()
    return (db and db.history) or { completedTotal=0, goldEarned=0 }
end

function CM:GetDaysUntilReset()
    local DC = Clock()
    local diff = DC.SecondsUntil(DC.WeekStart(DC.Today()) + 7)
    return math.max(0, math.ceil(diff / 86400))
end

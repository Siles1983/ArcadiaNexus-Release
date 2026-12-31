local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Ergebnisvertrag für Core/LocalResults.lua (Phase 4.3)
    Games/ArgusFinalAssault/Results.lua

    Umsetzungsvertrag §10.3–§10.6. Ein Levelversuch = ein runId, GAME_RESULT genau einmal am Levelende (Engine
    E:_Book). Gebucht wird nur mit Slot und ohne Dev-Eingriff; Testlevel/Dev-Szenen haben keinen runId.

    data = { gameId, runId, ruleVersion = 1, result = "WIN" | "LOSS", difficulty = slot.difficulty, score, slot,
             campaignId, level (Index), playTime (ganze s), lbEligible, lost, skipHighscores = true,
             stats = { kills, grazes, hits, noHit, missionDone, bossKill, noMatrix (0/1), argunitDrops, stars,
                       levelIndex } }
    noMatrix (Phase 4.6, gewonnen ohne Matrix-Fähigkeit) darf fehlen: offene Ergebnisse von vor 4.6 bleiben gültig.
    reserveScore, reserveKills (Remaster, Nachschub) dürfen ebenso fehlen: reserveScore steckt in score, hat eine eigene
    Obergrenze (Scoring.ReserveCap) und zählt nicht für den Stern; reserveKills zählen nicht zu kills.

    stats.hasty (0/1, nur bei Niederlage: Besprechung sofort weggedrückt) und variants (Liste der Waffenvarianten an
    Bord) kamen mit den Erfolgen des Remasters dazu und dürfen fehlen.

    validate liest den Slot nur (Level freigeschaltet), prüft Wertebereiche, Punkte ≤ Höchstpunktzahl des Levels und
    Sterne passend zu den Flags. apply bucht im Sicherungspunkt (ownsSettings) über AFA_Progression.Apply in den Slot
    des Ergebnisses – nur, wenn dort noch derselbe Feldzug (campaignId) liegt und der runId nicht in appliedRuns steht.
    Ist der Slot inzwischen gelöscht oder neu angelegt, bucht das Ergebnis nur Profil-Werte (XP, Verlauf).

    Bestenliste (Phase 4.6, GDD §10.3, Vertrag §10.3 O-10): data.skipHighscores, keine Top 3 je Lauf. apply legt nach
    der Slotbuchung die Kennzahlen des Feldzugs auf work.afaLb; score.aggregate führt je Schwierigkeit:
        campaigns[campaignId] = Kampagnenpunkte (Summe lbBest, nur steigend), campaignTop = drei beste (absteigend,
        eine Zeile je Kampagne; Kampagnen gelöschter Slots bleiben), bestStars, bestChapters, bestMissions,
        perfectChapters, fullUpgrade (Bestwerte eines Feldzugs), levelsCleared (Erstabschlüsse), bossesDefeated,
        campaignsCompleted, noHitBosses[Kapitel], noMatrixWins, mothershipNoHit, kills, argunitEarned (Summen),
        bestGraze (meiste Streifer in einem Level), bestLevel, reserveKills (Summe), hastyLosses (Summe),
        firstTry[Level] (allererster Anflug gewonnen, samt Auftrag), variantWins[Variante] (Sieg damit an Bord).
    Ohne gültigen Slot (gelöscht/neu angelegt) zählen nur Abschüsse, Nachschub, Streifer und hastyLosses. Wiederholte Zustellung desselben runId
    (localReplay) zählt nichts. Dev-/Test-/Benchmarkläufe haben keinen runId und kommen hier nie an.
]]

local A = ArcadiaNexus
local GAME_ID = "ARGUSASSAULT"
local STATS = { "kills", "grazes", "hits", "noHit", "missionDone", "bossKill", "argunitDrops", "stars", "levelIndex" }
local FLAGS = { noHit = true, missionDone = true, bossKill = true }
local TOP = 3                                               -- campaignTop: drei beste Kampagnen je Schwierigkeit

local function Int(n, lo, hi)
    return type(n) == "number" and n == math.floor(n) and n >= (lo or 0) and n <= (hi or 2147483647)
end

--- Liste bekannter Waffenvarianten, höchstens eine je Waffenplatz, keine doppelt.
local function ValidVariants(list)
    if list == nil then return true end
    if type(list) ~= "table" then return false end
    local U, known, n = A.AFA_Data.Upgrades, {}, 0
    for _, id in ipairs(U.secondaries) do
        for _, v in ipairs(U[id].variants) do known[v] = true end
    end
    for _, v in pairs(list) do
        if not known[v] then return false end
        known[v], n = nil, n + 1
    end
    return n == #list and n <= 2
end

local function LevelOf(index)
    local Pg = A.AFA_Progression
    return Int(index, 1, A.AFA_Data.Rules.levelCount) and A.AFA_Data.Levels[Pg.LevelId(index)] or nil
end

--- Slot des Ergebnisses, wenn er noch denselben Feldzug enthält (nur lesen).
local function SlotOf(data)
    local S = A.AFA_Settings
    local save = S:LoadSlot(data.slot)
    if not S:ValidateSave(save) or save.campaignId ~= data.campaignId then return nil end
    return save
end

--- Punkte ohne Nachschub: Grundlage für Höchstpunktzahl und Stern.
local function BaseScore(data) return data.score - (data.stats.reserveScore or 0) end

--- Kriterien aus den gemeldeten Flags (WIN: clear immer, score nach Schwelle, mission nach Flag).
local function CriteriaOf(data, level)
    local st = data.stats
    return A.AFA_Progression.Criteria(A.AFA_Data, level, data.difficulty, data.result, BaseScore(data),
                                     st.missionDone == 1)
end

local function Valid(data, old)
    local st = data.stats
    if data.ruleVersion ~= 1 or data.gameId ~= GAME_ID or type(st) ~= "table" then return false end
    if not Int(data.slot, 1, A.AFA_Settings.MAX_SLOTS) or type(data.campaignId) ~= "string" then return false end
    if not Int(data.score) or not Int(data.playTime) or type(data.lbEligible) ~= "boolean" then return false end
    for _, k in ipairs(STATS) do
        if not Int(st[k], 0, FLAGS[k] and 1 or nil) then return false end
    end
    if st.noMatrix ~= nil and not Int(st.noMatrix, 0, 1) then return false end
    if st.reserveScore ~= nil and not Int(st.reserveScore) then return false end
    if st.reserveKills ~= nil and not Int(st.reserveKills) then return false end
    if st.hasty ~= nil and not Int(st.hasty, 0, data.result == "WIN" and 0 or 1) then return false end
    if not ValidVariants(data.variants) then return false end
    local level = LevelOf(data.level)
    if not level or st.levelIndex ~= data.level or st.stars > 3 then return false end
    if st.bossKill == 1 and (level.bosses or 0) == 0 then return false end
    if (st.noHit == 1) ~= (st.hits == 0) then return false end
    local win = data.result == "WIN"
    if not win and (st.stars ~= 0 or st.missionDone ~= 0 or st.bossKill ~= 0 or (st.noMatrix or 0) ~= 0) then
        return false
    end
    if win and st.stars < 1 then return false end
    local Sc, D = A.AFA_Scoring, A.AFA_Data
    if (st.reserveScore or 0) > Sc.ReserveCap(D, level, data.difficulty) or BaseScore(data) < 0 then return false end
    if BaseScore(data) > Sc.LevelMaxScore(D, level, data.difficulty) then return false end
    if st.stars ~= A.AFA_Progression.CountCriteria(CriteriaOf(data, level)) then return false end
    if old then return old.score == data.score end           -- Nachbuchung desselben Versuchs
    local save = SlotOf(data)
    if save and (save.difficulty ~= data.difficulty or not A.AFA_Progression.IsUnlocked(save, data.level)) then
        return false
    end
    return true
end

--- Buchung in den Slot (im Sicherungspunkt). Legt den Zuwachs für readback auf work.afaGain.
local function Apply(work, old)
    if old then return end
    local S, save = A.AFA_Settings, SlotOf(work)
    if not save or save.appliedRuns[work.runId] then return end
    local st = work.stats
    local level = LevelOf(work.level)
    local firstTry = work.result == "WIN" and st.missionDone == 1 and save.levels[work.level] == nil
        and save.tried ~= nil and save.tried[work.level] == work.runId
    work.afaGain = A.AFA_Progression.Apply(A.AFA_Data, save, {
        result = work.result, levelIndex = work.level, score = work.score, drops = st.argunitDrops,
        kills = st.kills, grazes = st.grazes, hits = st.hits, time = work.playTime, bossKill = st.bossKill == 1,
        lbEligible = work.lbEligible, criteria = CriteriaOf(work, level),
    })
    S:MarkApplied(save, work.runId)
    if not S:SaveSlot(work.slot, save) then error("AFA: Slot konnte nicht geschrieben werden") end
    local Pg, D = A.AFA_Progression, A.AFA_Data
    local R = D.Rules
    work.afaLb = {
        points = Pg.CampaignPoints(save), stars = Pg.TotalStars(save), chapters = Pg.ChaptersCleared(R, save),
        missions = Pg.MissionCount(save), perfect = Pg.PerfectChapters(R, save),
        full = Pg.FullyUpgraded(D, save), firstClear = work.afaGain.firstClear == true,
        argunit = work.afaGain.argunit, cleared = save.campaign.clearedLevel, firstTry = firstTry,
    }
end

local function Max(entry, field, v)
    if v > (entry[field] or 0) then entry[field] = v end
end

--- Merker in einer Menge des Eintrags (Kapitel, Level, Variante).
local function Mark(entry, field, key)
    if type(entry[field]) ~= "table" then entry[field] = {} end
    entry[field][key] = true
end

local function Add(entry, field, v)
    entry[field] = (entry[field] or 0) + v
end

--- Drei beste Kampagnen (absteigend, eine Zeile je Kampagne).
local function TopOf(campaigns)
    local list = {}
    for _, points in pairs(campaigns) do list[#list + 1] = points end
    table.sort(list, function(a, b) return a > b end)
    for i = #list, TOP + 1, -1 do list[i] = nil end
    return list
end

--- score.aggregate: Werte der Bestenliste und Erfolge. Gibt immer true zurück (keine Standard-Highscores/-Stats).
local function Aggregate(entry, data)
    if data.recordPlayed == false or type(data.stats) ~= "table" then return true end
    local st, lb, win = data.stats, data.afaLb, data.result == "WIN"
    Add(entry, "kills", st.kills)
    Add(entry, "reserveKills", st.reserveKills or 0)
    Add(entry, "hastyLosses", st.hasty or 0)
    Max(entry, "bestGraze", st.grazes)
    if win then
        Add(entry, "bossesDefeated", st.bossKill)
        Add(entry, "noMatrixWins", st.noMatrix or 0)
    end
    if not lb then return true end
    Add(entry, "argunitEarned", lb.argunit)
    if not win then return true end
    entry.campaigns = type(entry.campaigns) == "table" and entry.campaigns or {}
    local id = data.campaignId
    if lb.points > (entry.campaigns[id] or 0) then entry.campaigns[id] = lb.points end
    entry.campaignTop = TopOf(entry.campaigns)
    Max(entry, "bestStars", lb.stars)
    Max(entry, "bestChapters", lb.chapters)
    Max(entry, "bestMissions", lb.missions)
    Max(entry, "perfectChapters", lb.perfect)
    Max(entry, "bestLevel", lb.cleared)
    if lb.full then entry.fullUpgrade = 1 end
    if lb.firstTry then Mark(entry, "firstTry", data.level) end
    for _, v in ipairs(data.variants or {}) do Mark(entry, "variantWins", v) end
    local last = data.level == A.AFA_Data.Rules.levelCount
    if lb.firstClear then
        Add(entry, "levelsCleared", 1)
        if last then Add(entry, "campaignsCompleted", 1) end
    end
    if st.bossKill == 1 and st.noHit == 1 then
        Mark(entry, "noHitBosses", A.AFA_Progression.Chapter(A.AFA_Data.Rules, data.level))
        if last and data.difficulty == "hard" then entry.mothershipNoHit = 1 end
    end
    return true
end

A.LocalResults:RegisterContract(GAME_ID, {
    outcomes = { WIN = true, LOSS = true },
    validate = function(data, old) return Valid(data, old) end,
    rewarded = function() return true end,                  -- auch eine Niederlage zählt als gespielt (§10.3)
    receipt = { "level", "slot", "campaignId" },
    ownsSettings = true,
    apply = Apply,
    readback = function(data, _, work) data.afaGain = work.afaGain end,
    score = { aggregate = Aggregate },
})

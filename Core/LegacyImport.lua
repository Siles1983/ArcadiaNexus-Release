--[[
    ArcadiaNexus – Core/LegacyImport.lua

    Einmalige Übernahme des Spieler-Fortschritts aus der Alt-DB 1.2.4 (`ArcadiaNexusDB`,
    schemaVersion 10) in die neue Live-DB (`ArcadiaNexusData`).

    Entscheidung Siles 2026-11-14 (CLAUDE.md, docs/rebuild/PLAN_PHASE_2.md, E1):
      übernommen:      Profil, Achievements, Tavern Gold, Bestenlisten, Login-Streak, Challenge-Statistik
      nicht übernommen: Spielstände, aktive Challenges, Einstellungen, Fensterpositionen, Ergebnis-Belege

    Regeln:
      - Die Alt-DB wird nur gelesen, nie verändert. WoW schreibt sie beim Logout unverändert zurück.
      - Nur aus schemaVersion 10. Ältere Stände: einmal mit 1.2.4 einloggen, danach erneut laden.
      - Läuft nur, solange die neue DB keinen Import-Vermerk hat und unberührt ist.
      - Gerechnet wird in einer Arbeitskopie; übernommen wird erst am Ende. Bei einem Fehler bleibt die neue DB samt
        Vermerk unberührt, der nächste Start versucht es erneut (Audit 1.3.0, N-007).
      - Jeder Wert wird geprüft. Unpassende Werte werden übersprungen und gezählt, nie geraten.
      - Diese Datei ist die einzige, die `ArcadiaNexusDB` liest.

    API:
      ArcadiaNexus.LegacyImport:Run(db) → summary|nil, reason
        db = die frisch initialisierte Live-DB (Persistence ruft das auf)
]]

local ArcadiaNexus = _G.ArcadiaNexus
local LI = {}
ArcadiaNexus.LegacyImport = LI

LI.SOURCE_SCHEMA = 10
local MAX_DEPTH = 8

local function IsFiniteNumber(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function IsCount(v)
    return IsFiniteNumber(v) and v >= 0 and v == math.floor(v)
end

--- Tiefe Kopie, die nur Datenwerte übernimmt (Zahl endlich, Text, Wahrheitswert, Tabelle).
--- Gibt zusätzlich die Zahl verworfener Werte zurück.
local function CleanCopy(value, depth)
    local t = type(value)
    if t == "number" then
        if IsFiniteNumber(value) then return value, 0 end
        return nil, 1
    elseif t == "string" or t == "boolean" then
        return value, 0
    elseif t == "table" then
        if depth >= MAX_DEPTH then return nil, 1 end
        local out, dropped = {}, 0
        for k, v in pairs(value) do
            local kt = type(k)
            if (kt == "string" or (kt == "number" and IsFiniteNumber(k))) then
                local copy, d = CleanCopy(v, depth + 1)
                dropped = dropped + d
                if copy ~= nil then out[k] = copy end
            else
                dropped = dropped + 1
            end
        end
        return out, dropped
    end
    return nil, 1
end

--- Neue DB gilt als unberührt, solange weder gespielt noch etwas freigeschaltet wurde.
function LI:IsUntouched(db)
    local profile = db.profile or {}
    if (profile.totalXP or 0) ~= 0 or (profile.totalGames or 0) ~= 0 then return false end
    if type(db.achievements) == "table" and type(db.achievements.unlocked) == "table"
        and next(db.achievements.unlocked) ~= nil then return false end
    if type(db.leaderboard) == "table" and next(db.leaderboard) ~= nil then return false end
    return true
end

local PROFILE_COUNTS = { "level", "xp", "xpRequired", "totalXP", "totalGames", "wins", "losses", "draws" }

local function ImportProfile(old, new, summary)
    if type(old) ~= "table" then return end
    for _, key in ipairs(PROFILE_COUNTS) do
        if IsCount(old[key]) then new[key] = old[key]
        elseif old[key] ~= nil then summary.skipped = summary.skipped + 1 end
    end
    if old.activeTitle == nil or type(old.activeTitle) == "string" then new.activeTitle = old.activeTitle end
    if type(old.titleVisible) == "boolean" then new.titleVisible = old.titleVisible end
    summary.profile = true
end

local function ImportAchievements(old, new, summary)
    if type(old) ~= "table" then return end
    for _, part in ipairs({ "unlocked", "progress" }) do
        if type(old[part]) == "table" then
            for id, value in pairs(old[part]) do
                if type(id) == "string" then
                    local copy, dropped = CleanCopy(value, 1)
                    summary.skipped = summary.skipped + dropped
                    if copy ~= nil then
                        new[part][id] = copy
                        if part == "unlocked" then summary.achievements = summary.achievements + 1 end
                    end
                else
                    summary.skipped = summary.skipped + 1
                end
            end
        end
    end
end

local function ImportGold(old, new, summary)
    if type(old) ~= "table" then return end
    for _, key in ipairs({ "balance", "lifetime" }) do
        if IsCount(old[key]) then new[key] = old[key]
        elseif old[key] ~= nil then summary.skipped = summary.skipped + 1 end
    end
    summary.gold = new.balance or 0
end

-- Entfernte Spiele werden hier nicht gefiltert: Persistence ruft direkt danach
-- RetiredContent:CleanDB auf, das dieselben Regeln wie 1.2.4 anwendet
-- (gelöschte Spiele fallen raus, archivierte Historie bleibt absichtlich erhalten).
local function ImportLeaderboard(old, new, summary)
    if type(old) ~= "table" then return end
    for gameId, byDifficulty in pairs(old) do
        if type(gameId) == "string" and type(byDifficulty) == "table" then
            local copy, dropped = CleanCopy(byDifficulty, 1)
            summary.skipped = summary.skipped + dropped
            if copy and next(copy) ~= nil then
                new[gameId] = copy
                summary.games = summary.games + 1
            end
        else
            summary.skipped = summary.skipped + 1
        end
    end
end

local function ImportStreak(old, new, summary)
    if type(old) ~= "table" then return end
    for _, key in ipairs({ "current", "best", "lastLogin" }) do
        if IsCount(old[key]) then new[key] = old[key]
        elseif old[key] ~= nil then summary.skipped = summary.skipped + 1 end
    end
end

local function ImportChallengeHistory(old, new, summary)
    if type(old) ~= "table" or type(old.history) ~= "table" then return end
    local copy, dropped = CleanCopy(old.history, 1)
    summary.skipped = summary.skipped + dropped
    if copy then
        for k, v in pairs(copy) do new.history[k] = v end
    end
end

local AREAS = { "profile", "achievements", "tavernGold", "leaderboard", "streak", "challenges" }

local function DeepCopy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = DeepCopy(v) end
    return out
end

--- Übernimmt den Fortschritt in `db`. Schreibt immer einen Vermerk `db.legacyImport`,
--- außer wenn die neue DB bereits benutzt wurde (dann bleibt alles, wie es ist).
--- @return table|nil summary, string|nil reason
function LI:Run(db)
    if type(db) ~= "table" or db.legacyImport ~= nil then return nil, "done" end
    if not self:IsUntouched(db) then return nil, "in-use" end

    local old = _G.ArcadiaNexusDB
    if old == nil then
        db.legacyImport = { status = "none", at = GetServerTime and GetServerTime() or 0 }
        return nil, "none"
    end
    if type(old) ~= "table" or old.schemaVersion ~= self.SOURCE_SCHEMA then
        -- Kein Vermerk: Nach einem Login mit 1.2.4 (Schema 10) läuft der Import erneut,
        -- solange die neue DB unberührt bleibt.
        return nil, "schema"
    end

    local summary = { profile = false, achievements = 0, gold = 0, games = 0, skipped = 0 }
    local work = {}
    for _, key in ipairs(AREAS) do work[key] = DeepCopy(db[key]) end
    ImportProfile(old.profile, work.profile, summary)
    ImportAchievements(old.achievements, work.achievements, summary)
    ImportGold(old.tavernGold, work.tavernGold, summary)
    ImportLeaderboard(old.leaderboard, work.leaderboard, summary)
    ImportStreak(old.streak, work.streak, summary)
    ImportChallengeHistory(old.challenges, work.challenges, summary)
    local note = {
        status = "ok",
        from = "1.2.4",
        sourceSchema = old.schemaVersion,
        at = GetServerTime and GetServerTime() or 0,
        achievements = summary.achievements,
        games = summary.games,
        skipped = summary.skipped,
    }

    -- Ab hier nur noch Zuweisungen: ganz oder gar nicht. Beim Laden hält noch niemand Verweise auf die Bereiche.
    for _, key in ipairs(AREAS) do db[key] = work[key] end
    db.legacyImport = note
    return summary
end

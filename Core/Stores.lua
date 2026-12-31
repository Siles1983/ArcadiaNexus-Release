--[[
    ArcadiaNexus – Core/Stores.lua
    Kleine Domain-Stores für Schreibzugriffe auf ArcadiaNexusData.

    Persistence bleibt Schema- und Migrations-Owner.
    Profile / Stats / GameSettings / Match / Gold / Achievements /
    Favorites / HiddenGames gehen über diese APIs.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local function DB()
    -- Solange die Initialisierung nicht abgeschlossen ist, bleiben SavedVariables unangetastet.
    local persistence = ArcadiaNexus.Persistence
    if not (persistence and persistence.dbReady) then
        return {}
    end
    if _G.ArcadiaNexusData == nil then
        _G.ArcadiaNexusData = {}
    elseif type(_G.ArcadiaNexusData) ~= "table" then
        return {}
    end
    return _G.ArcadiaNexusData
end

local function CopyTable(orig)
    if type(orig) ~= "table" then return orig end
    local copy = {}
    for k, v in pairs(orig) do
        copy[k] = CopyTable(v)
    end
    return copy
end

-- ============================================================
-- PROFILE
-- ============================================================

local EMPTY_PROFILE = {
    level        = 1,
    xp           = 0,
    totalXP      = 0,
    totalGames   = 0,
    wins         = 0,
    losses       = 0,
    draws        = 0,
    activeTitle  = nil,
    titleVisible = true,
}

local ProfileStore = {}
ArcadiaNexus.ProfileStore = ProfileStore

function ProfileStore.Get()
    local db = DB()
    if type(db.profile) ~= "table" then
        db.profile = CopyTable(EMPTY_PROFILE)
    end
    return db.profile
end

function ProfileStore.SetActiveTitle(title)
    local p = ProfileStore.Get()
    p.activeTitle = title
    return p
end

function ProfileStore.SetTitleVisible(visible)
    local p = ProfileStore.Get()
    p.titleVisible = visible and true or false
    return p
end

-- ============================================================
-- STATS (Leaderboard, Streak, Challenges)
-- ============================================================

local EMPTY_STREAK = { current = 0, best = 0, lastLogin = 0 }
local EMPTY_CHALLENGES = {
    daily   = {},
    weekly  = {},
    history = { completedTotal = 0, goldEarned = 0 },
}

local StatsStore = {}
ArcadiaNexus.StatsStore = StatsStore

function StatsStore.GetLeaderboard()
    local db = DB()
    if type(db.leaderboard) ~= "table" then
        db.leaderboard = {}
    end
    if ArcadiaNexus.RetiredContent then ArcadiaNexus.RetiredContent:CleanLeaderboard(db.leaderboard) end
    -- Formatmarker je Spiel (score.normalize im Ergebnisvertrag), beim Lesen angewandt.
    local SM = ArcadiaNexus.ScoreManager
    if SM and SM.NormalizeLeaderboard then SM:NormalizeLeaderboard(db.leaderboard) end
    return db.leaderboard
end

--- Hat die Bestenliste eines Spiels Einträge?
function StatsStore.HasGameLeaderboard(gameId)
    local lb = DB().leaderboard
    local entry = type(lb) == "table" and gameId and lb[gameId]
    return type(entry) == "table" and next(entry) ~= nil
end

--- Setzt die Bestenliste EINES Spiels zurück (Plan 1.5, Abschnitt 8; Achievements, Gold, Level bleiben).
--- Die Tabelle bleibt dasselbe Objekt (R3), nur ihr Inhalt wird geleert. Rückgabe: true, wenn etwas gelöscht wurde.
function StatsStore.ResetGameLeaderboard(gameId)
    local lb = DB().leaderboard
    local entry = type(lb) == "table" and gameId and lb[gameId]
    if type(entry) ~= "table" or next(entry) == nil then return false end
    for k in pairs(entry) do entry[k] = nil end
    return true
end

function StatsStore.GetStreak()
    local db = DB()
    if type(db.streak) ~= "table" then
        db.streak = CopyTable(EMPTY_STREAK)
    end
    return db.streak
end

function StatsStore.GetChallenges()
    local db = DB()
    if type(db.challenges) ~= "table" then
        db.challenges = CopyTable(EMPTY_CHALLENGES)
    end
    local ch = db.challenges
    if type(ch.history) ~= "table" then
        ch.history = { completedTotal = 0, goldEarned = 0 }
    end
    return ch
end

-- ============================================================
-- GAME SETTINGS (Facade auf Persistence)
-- ============================================================

local GameSettingsStore = {}
ArcadiaNexus.GameSettingsStore = GameSettingsStore

function GameSettingsStore.Get(gameID)
    local P = ArcadiaNexus.Persistence
    if P and P.GetGameSettings then
        return P:GetGameSettings(gameID)
    end
    if not gameID then return {} end
    local db = DB()
    if type(db.gameSettings) ~= "table" then
        db.gameSettings = {}
    end
    if type(db.gameSettings[gameID]) ~= "table" then
        db.gameSettings[gameID] = {}
    end
    return db.gameSettings[gameID]
end

function GameSettingsStore.Set(gameID, key, value)
    return ArcadiaNexus.Persistence:SetGameSetting(gameID, key, value)
end

-- ============================================================
-- MATCH TICKET
-- ============================================================

local MatchStore = {}
ArcadiaNexus.MatchStore = MatchStore

function MatchStore.GetTicket()
    local t = DB().matchTicket
    if type(t) ~= "table" then return nil end
    return t
end

function MatchStore.SetTicket(ticket)
    if type(ticket) ~= "table" then
        DB().matchTicket = nil
        return
    end
    DB().matchTicket = ticket
end

function MatchStore.ClearTicket()
    DB().matchTicket = nil
end

function MatchStore.NextSerial()
    local db = DB()
    db.matchSerial = (tonumber(db.matchSerial) or 0) + 1
    return db.matchSerial
end

local function ResultsFor(character)
    if not character then return nil end
    local db = DB()
    if type(db.matchResults) ~= "table" then
        db.matchResults = {}
    end
    if type(db.matchResults[character]) ~= "table" then
        db.matchResults[character] = {}
    end
    return db.matchResults[character]
end

--- true = neu markiert; false = bereits verbucht oder unvollständige Identität.
--- Ein gespeichertes `true` bleibt der Abschlussmarker älterer Buchungen.
function MatchStore.TryMarkResult(character, key)
    if not character or not key then return false end
    local results = ResultsFor(character)
    if results[key] then return false end
    results[key] = true
    return true
end

--- Legt eine offene Buchung samt Ergebnisdaten an.
--- Rückgabe: record, nil  oder  nil, "complete" wenn schon abgeschlossen
--- (Tabelle mit complete oder altes `true`).
function MatchStore.BeginBooking(character, key, payload)
    local results = ResultsFor(character)
    if not results or not key then return nil end
    local cur = results[key]
    if cur == true or (type(cur) == "table" and cur.complete) then
        return nil, "complete"
    end
    if type(cur) ~= "table" then
        local stored = CopyTable(payload or {})
        stored.matchBooked = nil
        stored.newHighscore = nil
        results[key] = { complete = false, steps = {}, payload = stored, derived = {} }
    end
    return results[key]
end

function MatchStore.CommitBookingStep(character, key, step, derived)
    local results = ResultsFor(character)
    local rec = results and key and results[key]
    if type(rec) ~= "table" or rec.complete or not step then return end
    rec.steps[step] = true
    if type(derived) == "table" then
        rec.derived = rec.derived or {}
        for k, v in pairs(derived) do rec.derived[k] = v end
    end
end

local function Now()
    return (GetServerTime and GetServerTime()) or (time and time()) or 0
end

--- Abgeschlossen: nur noch der Doppelschutz zählt. Ergebnisdaten werden nach dem Abschluss nie mehr gelesen.
function MatchStore.FinishBooking(character, key)
    local results = ResultsFor(character)
    local rec = results and key and results[key]
    if type(rec) ~= "table" then return end
    results[key] = { complete = true, at = Now() }
end

-- Grenzen für abgeschlossene Einträge (SPEICHERKONZEPT 5.). Offene Buchungen bleiben immer.
MatchStore.RESULT_MAX_AGE = 30 * 24 * 3600
MatchStore.RESULT_MAX_COMPLETE = 500

--- Zeitpunkt eines abgeschlossenen Eintrags: `at` oder die Serverzeit im Schlüssel
--- (`Host:Spiel:M<kennung>-<zeit>-<zähler>-R1`, Runtime NewMatchId). Unbekannt = nil.
local function CompletedAt(key, rec)
    if type(rec) == "table" and type(rec.at) == "number" then return rec.at end
    local stamp = type(key) == "string" and key:match(":M%x+%-(%x+)%-%x+%-R%d+$")
    return stamp and tonumber(stamp, 16) or nil
end

local function IsComplete(rec)
    return rec == true or (type(rec) == "table" and rec.complete == true)
end

--- Entfernt abgeschlossene Einträge, die älter als RESULT_MAX_AGE sind, und kappt auf RESULT_MAX_COMPLETE
--- (älteste zuerst, Einträge ohne Zeit gelten als älteste). Rückgabe: Anzahl entfernter Einträge.
function MatchStore.PruneResults(character, now)
    local db = DB()
    local results = character and type(db.matchResults) == "table" and db.matchResults[character]
    if type(results) ~= "table" then return 0 end
    now = now or Now()
    local removed, kept = 0, {}
    for key, rec in pairs(results) do
        if IsComplete(rec) then
            local at = CompletedAt(key, rec)
            if at and now - at > MatchStore.RESULT_MAX_AGE then
                results[key] = nil
                removed = removed + 1
            else
                kept[#kept + 1] = { key = key, at = at or 0 }
            end
        end
    end
    local excess = #kept - MatchStore.RESULT_MAX_COMPLETE
    if excess > 0 then
        table.sort(kept, function(a, b)
            if a.at ~= b.at then return a.at < b.at end
            return tostring(a.key) < tostring(b.key)
        end)
        for i = 1, excess do
            results[kept[i].key] = nil
        end
        removed = removed + excess
    end
    return removed
end

function MatchStore.OpenBookings(character)
    local results = ResultsFor(character)
    local out = {}
    if not results then return out end
    for _, rec in pairs(results) do
        if type(rec) == "table" and not rec.complete then
            out[#out + 1] = rec
        end
    end
    return out
end

-- ============================================================
-- TAVERN GOLD
-- ============================================================

local EMPTY_GOLD = { balance = 0, lifetime = 0, lastFirstGameDay = 0 }

local TavernGoldStore = {}
ArcadiaNexus.TavernGoldStore = TavernGoldStore

function TavernGoldStore.Get()
    local db = DB()
    if type(db.tavernGold) ~= "table" then
        db.tavernGold = CopyTable(EMPTY_GOLD)
    end
    local g = db.tavernGold
    -- Früheres Buchungsprotokoll (bis 1.2.5) entfällt; Buchungen stehen im Verlauf (E-V2).
    g.log = nil
    if type(g.lifetime) ~= "number" then g.lifetime = 0 end
    if type(g.balance) ~= "number" then g.balance = 0 end
    if type(g.lastFirstGameDay) ~= "number" then g.lastFirstGameDay = 0 end
    return g
end

function TavernGoldStore.GetBalance()
    return TavernGoldStore.Get().balance or 0
end

function TavernGoldStore.GetLifetime()
    return TavernGoldStore.Get().lifetime or 0
end

-- ============================================================
-- ACHIEVEMENTS
-- ============================================================

local EMPTY_ACHIEVEMENTS = { unlocked = {}, progress = {} }

local AchievementStore = {}
ArcadiaNexus.AchievementStore = AchievementStore

function AchievementStore.Get()
    local db = DB()
    if type(db.achievements) ~= "table" then
        db.achievements = CopyTable(EMPTY_ACHIEVEMENTS)
    end
    local a = db.achievements
    if type(a.unlocked) ~= "table" then a.unlocked = {} end
    if type(a.progress) ~= "table" then a.progress = {} end
    -- Formatmarker je Gruppe (normalizeProgress in Games/<Spiel>/<Spiel>_Achievements.lua), beim Lesen angewandt.
    for _, group in ipairs(ArcadiaNexus.AchievementData or {}) do
        local progress = group.normalizeProgress and a.progress[group.id]
        if type(progress) == "table" then group.normalizeProgress(progress, a.unlocked) end
    end
    return a
end

function AchievementStore.GetUnlocked()
    return AchievementStore.Get().unlocked
end

function AchievementStore.GetProgress()
    return AchievementStore.Get().progress
end

function AchievementStore.EnsureGroup(groupId)
    local progress = AchievementStore.GetProgress()
    if type(progress[groupId]) ~= "table" then
        progress[groupId] = { tier = 0, current = 0 }
    end
    -- Heilt Profile, denen ein früherer Import Werte über 1e12 gestrichen hat (Audit 1.3.0, N-003): Ohne Zahl bräche
    -- jede Prüfung der Gruppe ab. Erreichte Stufen bleiben über `unlocked` erhalten.
    local prog = progress[groupId]
    if type(prog.tier) ~= "number" then prog.tier = 0 end
    if type(prog.current) ~= "number" then prog.current = 0 end
    return prog
end

--- Laufender Zähler eines Spiels vor dem Hochzählen. Im Betrieb liegt der Erfolgsfortschritt nie über dem Zähler.
--- Liegt er darüber, brachte die Übernahme aus 1.2.4 nur den Fortschritt mit und der Zähler begann wieder bei 0:
--- Dann kommt der mitgebrachte Stand einmal dazu. Nur für Zähler, die ihre Erfolge unverändert als Wert melden.
--- @param own number|nil Zähler des Spiels
--- @param groupIds table Erfolgsgruppen, die diesen Zähler anzeigen
function AchievementStore.ResumeCounter(own, groupIds)
    own = own or 0
    local progress, carried = AchievementStore.GetProgress(), 0
    for _, id in ipairs(groupIds) do
        local current = type(progress[id]) == "table" and progress[id].current
        if type(current) == "number" and current > carried then carried = current end
    end
    return carried > own and own + carried or own
end

function AchievementStore.Unlock(achId, timestamp)
    if not achId then return end
    AchievementStore.GetUnlocked()[achId] = timestamp or (GetServerTime and GetServerTime() or 0)
end

function AchievementStore.IsUnlocked(achId)
    return AchievementStore.GetUnlocked()[achId] ~= nil
end

--- Vollständige SavedVariables für Achievement-Conditions (Lesen, kein Schema-Owner).
function AchievementStore.ConditionDB()
    return DB()
end

-- ============================================================
-- SAMMLUNGEN (Core/CollectionManager.lua)
-- Einmal verdiente Trophäen bleiben, auch wenn ihr Spiel fehlt oder die Bestenliste gelöscht wird.
-- ============================================================

local CollectionStore = {}
ArcadiaNexus.CollectionStore = CollectionStore

--- { unlocked = { [id] = Zeit }, revealed = { [id] = true } }
function CollectionStore.Get()
    local db = DB()
    if type(db.collection) ~= "table" then db.collection = {} end
    local c = db.collection
    if type(c.unlocked) ~= "table" then c.unlocked = {} end
    if type(c.revealed) ~= "table" then c.revealed = {} end
    return c
end

function CollectionStore.IsUnlocked(id) return CollectionStore.Get().unlocked[id] ~= nil end
function CollectionStore.IsRevealed(id) return CollectionStore.Get().revealed[id] == true end

--- Das erste Datum bleibt.
function CollectionStore.Unlock(id, timestamp)
    local unlocked = CollectionStore.Get().unlocked
    if id == nil or unlocked[id] ~= nil then return false end
    unlocked[id] = timestamp or (GetServerTime and GetServerTime() or 0)
    return true
end

--- Nur verdiente Trophäen. Rückgabe: true, wenn sie jetzt enthüllt wurde.
function CollectionStore.Reveal(id)
    local c = CollectionStore.Get()
    if id == nil or c.unlocked[id] == nil or c.revealed[id] then return false end
    c.revealed[id] = true
    return true
end

function CollectionStore.CountRevealed()
    local n = 0
    for _ in pairs(CollectionStore.Get().revealed) do n = n + 1 end
    return n
end

-- ============================================================
-- POSTFACH (Core/MailManager.lua)
-- ============================================================
-- Je Profil: mail = { inbox = { { id, t, read, pin, answer, v, game }, … älteste zuerst }, senders = { [id] = Stand },
--   sent = { [brief-id] = Zeit }, day = Tag des letzten Briefs, checked = Tag der letzten Prüfung }.
-- Accountweit: settings.mail = { off, since, muted = { [id] = true }, mutedSince = { [id] = Zeit } }.
-- Nur IDs, keine Texte. Grenzen (R5): MAX Briefe, davon höchstens MAX_PINNED angeheftet.
local MailStore = { MAX = 30, MAX_PINNED = 10 }
ArcadiaNexus.MailStore = MailStore

local function Sub(t, key)
    if type(t[key]) ~= "table" then t[key] = {} end
    return t[key]
end

function MailStore.Get()
    local mail = Sub(DB(), "mail")
    Sub(mail, "senders")
    local sent, inbox = Sub(mail, "sent"), Sub(mail, "inbox")
    for id, t in pairs(sent) do if type(t) ~= "number" then sent[id] = nil end end
    if type(mail.day) ~= "number" then mail.day = nil end
    if type(mail.checked) ~= "number" then mail.checked = nil end
    for i = #inbox, 1, -1 do
        local e = inbox[i]
        if type(e) ~= "table" or type(e.id) ~= "string" or type(e.t) ~= "number" then table.remove(inbox, i) end
    end
    return mail
end

function MailStore.GetInbox() return MailStore.Get().inbox end
function MailStore.SetDay(field, day) MailStore.Get()[field] = day end

--- Stand eines Absenders als Kopie, fehlende oder kaputte Werte ergänzt. Zurückschreiben mit SetSender.
--- last = sein letzter Brief, base = Spielstart, seit dem die Ruhezeit läuft, idle = Inaktivitätsbriefe darin, used = welche,
--- jealous = Eifersuchtsbrief darin schon da, back/backAt = Briefe der beendeten Ruhezeit und wann sie endete, answer = Stempel,
--- wait = Ereignisbrief, der auf eine freie Zustellung wartet, forms = Gestalt des Absenders je zuletzt zugestelltem Brief.
function MailStore.GetSender(id)
    local s = MailStore.Get().senders[id]
    s = type(s) == "table" and s or {}
    local used = {}
    for k, v in pairs(type(s.used) == "table" and s.used or {}) do if v == true then used[k] = true end end
    local forms = {}
    for k, v in pairs(type(s.forms) == "table" and s.forms or {}) do if type(v) == "string" then forms[k] = v end end
    local w = type(s.wait) == "table" and type(s.wait.id) == "string" and type(s.wait.t) == "number" and s.wait or nil
    return {
        last = tonumber(s.last) or 0, base = tonumber(s.base), idle = tonumber(s.idle) or 0, used = used,
        jealous = s.jealous == true, back = tonumber(s.back) or 0, backAt = tonumber(s.backAt) or 0,
        answer = type(s.answer) == "string" and s.answer or nil, forms = forms,
        wait = w and { id = w.id, t = w.t, form = type(w.form) == "string" and w.form or nil } or nil,
    }
end

function MailStore.SetSender(id, state) MailStore.Get().senders[id] = state end

--- Hängt einen Brief an. Ist das Postfach voll, fällt der älteste nicht angeheftete heraus, gelesene zuerst.
function MailStore.Add(entry)
    local mail = MailStore.Get()
    local inbox = mail.inbox
    while #inbox >= MailStore.MAX do
        local drop
        for i, e in ipairs(inbox) do
            if not e.pin and e.read then drop = i break end
            if not e.pin then drop = drop or i end
        end
        table.remove(inbox, drop or 1)
    end
    inbox[#inbox + 1] = entry
    mail.sent[entry.id] = entry.t
end

--- Löscht genau diesen Eintrag. sent und der Stand des Absenders bleiben: Der Brief kommt dadurch nicht noch einmal.
function MailStore.Remove(entry)
    local inbox = MailStore.GetInbox()
    for i, e in ipairs(inbox) do
        if e == entry then table.remove(inbox, i) return true end
    end
    return false
end

function MailStore.MarkRead(entry)
    if entry.read then return false end
    entry.read = true
    return true
end

function MailStore.SetPinned(entry, pinned)
    if (entry.pin == true) == pinned then return false end
    if pinned then
        local n = 0
        for _, e in ipairs(MailStore.GetInbox()) do if e.pin then n = n + 1 end end
        if n >= MailStore.MAX_PINNED then return false end
    end
    entry.pin = pinned or nil
    return true
end

function MailStore.SetAnswer(entry, stampId)
    if entry.answer ~= nil then return false end
    entry.answer = stampId
    return true
end

function MailStore.GetSettings()
    local s = Sub(Sub(DB(), "settings"), "mail")
    Sub(s, "muted")
    for id, t in pairs(Sub(s, "mutedSince")) do if type(t) ~= "number" then s.mutedSince[id] = nil end end
    if type(s.since) ~= "number" then s.since = 0 end
    return s
end

function MailStore.SetEnabled(on, now)
    local s = MailStore.GetSettings()
    s.off = not on or nil
    if on then s.since = now end
end

function MailStore.SetMuted(id, muted, now)
    local s = MailStore.GetSettings()
    s.muted[id] = muted or nil
    if not muted then s.mutedSince[id] = now end
end

-- ============================================================
-- AUSSEHEN DES PROFILS („Make It Yours“, docs/GDD/Arcadia Profile/01_GDD.md §8)
-- ============================================================
-- Je Profil: profileLook = { theme, order = { vier Box-IDs }, shown = { ["box.eintrag"] = bool, nur Abweichungen },
--   watermark, showcase = { kind, trophies, achievements, records, guardian } }. Nicht im Export (ProfileTransfer).
-- Gelesen wird immer eine geprüfte Kopie. Was nicht passt, zählt als Standard und bleibt gespeichert, wie es ist.
local ProfileLookStore = {
    BOXES = { "profile", "games", "challenges", "showcase" }, -- oben links, oben rechts, unten links, unten rechts
    -- Ein- und ausblendbare Einträge je Box, dazu die Elemente des Kopfes („hero“)
    ENTRIES = {
        hero       = { "title", "gold", "streak" },
        profile    = { "nextTitle", "totalXP", "bestStreak", "achievements", "collection", "gold" },
        games      = { "total", "record", "topScore", "topGames", "categories" },
        challenges = { "achievements", "gotd", "daily", "weekly", "done" },
    },
    WATERMARKS = { "topgame", "arcadia", "off" },
    THEME = "classic", WATERMARK = "topgame", KIND = "titles",
}
ArcadiaNexus.ProfileLookStore = ProfileLookStore

-- Diese Einträge sind im Standard aus, alle anderen an.
local OFF = { ["profile.achievements"] = true, ["profile.collection"] = true, ["profile.gold"] = true }

local function TableOf(v) return type(v) == "table" and v or {} end

--- Jede Box genau einmal, sonst die Standardanordnung.
local function CheckedOrder(order)
    local known, out = {}, {}
    for _, id in ipairs(ProfileLookStore.BOXES) do known[id] = true end
    for i = 1, #ProfileLookStore.BOXES do
        local id = TableOf(order)[i]
        if id == nil or not known[id] then return CopyTable(ProfileLookStore.BOXES) end
        known[id] = nil
        out[i] = id
    end
    return out
end

--- { ["box.eintrag"] = bool } für jeden Eintrag. Wäre in einer Box alles aus, gilt für sie der Standard.
local function CheckedShown(saved)
    saved = TableOf(saved)
    local out = {}
    for box, entries in pairs(ProfileLookStore.ENTRIES) do
        local any = box == "hero"
        for _, entry in ipairs(entries) do
            local id = box .. "." .. entry
            if type(saved[id]) == "boolean" then out[id] = saved[id] else out[id] = not OFF[id] end
            any = any or out[id]
        end
        if not any then
            for _, entry in ipairs(entries) do out[box .. "." .. entry] = not OFF[box .. "." .. entry] end
        end
    end
    return out
end

local function CheckedWatermark(v)
    for _, key in ipairs(ProfileLookStore.WATERMARKS) do if key == v then return v end end
    return ProfileLookStore.WATERMARK
end

--- Geprüfte Kopie, immer vollständig. Schreibt nichts.
function ProfileLookStore.Get()
    local look = TableOf(DB().profileLook)
    local case = TableOf(look.showcase)
    return {
        theme     = type(look.theme) == "string" and look.theme or ProfileLookStore.THEME,
        order     = CheckedOrder(look.order),
        shown     = CheckedShown(look.shown),
        watermark = CheckedWatermark(look.watermark),
        showcase  = {
            kind         = type(case.kind) == "string" and case.kind or ProfileLookStore.KIND,
            trophies     = CopyTable(TableOf(case.trophies)),
            achievements = CopyTable(TableOf(case.achievements)),
            records      = CopyTable(TableOf(case.records)),
            guardian     = type(case.guardian) ~= "table" and case.guardian or nil,
        },
    }
end

--- Eintrag ein- oder ausblenden. Rückgabe: false, wenn es der letzte sichtbare seiner Box ist (der Kopf darf leer sein).
function ProfileLookStore.SetShown(box, entry, on)
    local shown, id = ProfileLookStore.Get().shown, box .. "." .. entry
    if shown[id] == nil then return false end
    if not on and box ~= "hero" then
        local others = 0
        for _, e in ipairs(ProfileLookStore.ENTRIES[box]) do
            if e ~= entry and shown[box .. "." .. e] then others = others + 1 end
        end
        if others == 0 then return false end
    end
    local saved = Sub(Sub(DB(), "profileLook"), "shown")
    shown[id] = on and true or false
    -- Die ganze Box schreiben: Beschädigtes, für das eben noch der Standard galt, zählt sonst wieder mit.
    for _, e in ipairs(ProfileLookStore.ENTRIES[box]) do
        local key = box .. "." .. e
        if shown[key] == not OFF[key] then saved[key] = nil else saved[key] = shown[key] end
    end
    return true
end

--- Zwei Boxen tauschen die Plätze.
function ProfileLookStore.Swap(a, b)
    local order, at = ProfileLookStore.Get().order, {}
    for i, id in ipairs(order) do at[id] = i end
    if not (at[a] and at[b]) or a == b then return false end
    order[at[a]], order[at[b]] = b, a
    Sub(DB(), "profileLook").order = order
    return true
end

--- Theme des Profils (IDs: UI/Core/ProfileThemes.lua). Ein unbekanntes zeigt das Profil als „classic“.
function ProfileLookStore.SetTheme(id)
    Sub(DB(), "profileLook").theme = id ~= ProfileLookStore.THEME and id or nil
end

function ProfileLookStore.SetWatermark(key)
    Sub(DB(), "profileLook").watermark = CheckedWatermark(key)
end

--- Belegung der Präsentationsbox (IDs: Core/ProfileShowcase.lua). Eine unbekannte zeigt das Profil als Titelbox.
function ProfileLookStore.SetShowcase(kind)
    Sub(Sub(DB(), "profileLook"), "showcase").kind = kind ~= ProfileLookStore.KIND and kind or nil
end

--- Gemerkte Auswahl einer Belegung als neue Liste, ohne Doppelte. Ob es die IDs noch gibt, weiß nur die Belegung.
function ProfileLookStore.GetPicks(kind)
    local saved = kind ~= "kind" and TableOf(TableOf(DB().profileLook).showcase)[kind] or nil
    local out, seen = {}, {}
    for _, id in ipairs(type(saved) == "table" and saved or { saved }) do
        if type(id) == "string" and not seen[id] then
            seen[id] = true
            out[#out + 1] = id
        end
    end
    return out
end

--- single: Die Belegung zeigt nur einen Inhalt, gespeichert wird dann die ID selbst.
function ProfileLookStore.SetPicks(kind, ids, single)
    if type(kind) ~= "string" or kind == "kind" then return end
    local case = Sub(Sub(DB(), "profileLook"), "showcase")
    if single then case[kind] = ids[1] else case[kind] = CopyTable(ids) end
end

--- „Standard“: Theme, Anordnung, Einträge, Kopf, Wasserzeichen und Belegung. Die Auswahl der Vitrinen bleibt gemerkt.
function ProfileLookStore.Reset()
    local look = DB().profileLook
    if type(look) ~= "table" then return end
    look.theme, look.order, look.shown, look.watermark = nil, nil, nil, nil
    if type(look.showcase) == "table" then look.showcase.kind = nil end
end

-- ============================================================
-- FAVORITES (Liste)
-- ============================================================

local FavoritesStore = {}
ArcadiaNexus.FavoritesStore = FavoritesStore

function FavoritesStore.GetList()
    local db = DB()
    if type(db.favorites) ~= "table" then
        db.favorites = {}
    end
    return db.favorites
end

function FavoritesStore.IsFavorite(gameId)
    if not gameId then return false end
    for _, id in ipairs(FavoritesStore.GetList()) do
        if id == gameId then return true end
    end
    return false
end

function FavoritesStore.Add(gameId)
    if ArcadiaNexus.RetiredContent and ArcadiaNexus.RetiredContent:IsGame(gameId) then return end
    if not gameId or FavoritesStore.IsFavorite(gameId) then return end
    table.insert(FavoritesStore.GetList(), gameId)
end

function FavoritesStore.Remove(gameId)
    if not gameId then return end
    local list = FavoritesStore.GetList()
    for i, id in ipairs(list) do
        if id == gameId then
            table.remove(list, i)
            return
        end
    end
end

-- ============================================================
-- HIDDEN GAMES (Map id → true)
-- ============================================================

local HiddenGamesStore = {}
ArcadiaNexus.HiddenGamesStore = HiddenGamesStore

function HiddenGamesStore.Get()
    local db = DB()
    if type(db.hiddenGames) ~= "table" then
        db.hiddenGames = {}
    end
    return db.hiddenGames
end

function HiddenGamesStore.IsHidden(gameId)
    if not gameId then return false end
    return HiddenGamesStore.Get()[gameId] and true or false
end

function HiddenGamesStore.Replace(map)
    local copy = {}
    if type(map) == "table" then
        for id, v in pairs(map) do
            if v and not (ArcadiaNexus.RetiredContent and ArcadiaNexus.RetiredContent:IsGame(id)) then copy[id] = true end
        end
    end
    DB().hiddenGames = copy
    return HiddenGamesStore.Get()
end

-- ============================================================
-- RecentGamesStore – zuletzt gespielte Spiele (je Profil)
-- ============================================================
-- Liste von Spiel-IDs, neuestes zuerst, jedes Spiel einmal (PLAN_BIBLIOTHEK_FEINSCHLIFF, E-BF7).
local RecentGamesStore = { MAX = 12 }
ArcadiaNexus.RecentGamesStore = RecentGamesStore

function RecentGamesStore.GetList()
    local db = DB()
    if type(db.recentGames) ~= "table" then db.recentGames = {} end
    return db.recentGames
end

function RecentGamesStore.Note(gameId)
    if type(gameId) ~= "string" then return end
    if ArcadiaNexus.RetiredContent and ArcadiaNexus.RetiredContent:IsGame(gameId) then return end
    local list = RecentGamesStore.GetList()
    for i = #list, 1, -1 do
        if list[i] == gameId then table.remove(list, i) end
    end
    table.insert(list, 1, gameId)
    while #list > RecentGamesStore.MAX do table.remove(list) end
end

-- ============================================================
-- LastPlayedStore – wann welches Spiel zuletzt gestartet wurde (je Profil)
-- ============================================================
-- lastPlayed[id] = Serverzeit des letzten Spielstarts. Spiele, die vor 1.3.1 gespielt wurden, haben kein Datum: Für sie
-- trägt Sync beim ersten Login die aktuelle Zeit ein, ab dann zählt die Ruhezeit. Kein Eintrag heißt: nie gespielt.
local LastPlayedStore = {}
ArcadiaNexus.LastPlayedStore = LastPlayedStore

local function LastPlayedMap()
    local db = DB()
    if type(db.lastPlayed) ~= "table" then db.lastPlayed = {} end
    return db.lastPlayed
end

function LastPlayedStore.Note(gameId)
    if type(gameId) ~= "string" then return end
    if ArcadiaNexus.RetiredContent and ArcadiaNexus.RetiredContent:IsGame(gameId) then return end
    LastPlayedMap()[gameId] = GetServerTime and GetServerTime() or 0
end

--- Serverzeit des letzten Starts oder nil. Liegt sie in der Zukunft (verstellte Uhr), gilt jetzt.
function LastPlayedStore.Get(gameId)
    local t = gameId and LastPlayedMap()[gameId]
    if type(t) ~= "number" then return nil end
    return math.min(t, GetServerTime and GetServerTime() or 0)
end

--- Beim Login: schon gespielte Spiele des aktiven Profils ohne Datum beginnen jetzt. games = { { id }, … }, ohne Dev-Spiele.
function LastPlayedStore.Sync(games)
    local persistence = ArcadiaNexus.Persistence
    if not (persistence and persistence.dbReady) then return end
    local map, played = LastPlayedMap(), {}
    for _, id in ipairs(RecentGamesStore.GetList()) do played[id] = true end
    for id, entry in pairs(StatsStore.GetLeaderboard()) do
        if type(entry) == "table" and next(entry) ~= nil then played[id] = true end
    end
    for _, g in ipairs(games or {}) do
        if played[g.id] and type(map[g.id]) ~= "number" then LastPlayedStore.Note(g.id) end
    end
end

-- ============================================================
-- KnownGamesStore – welche Spiele der Account schon kennt (accountweit)
-- ============================================================
-- knownGames[id] = { since, played }. „Neu“ ist ein Spiel bis zum ersten Start, höchstens NEW_DAYS ab `since`
-- (E-BF8). since = 0 heißt: war schon immer da, nie neu.
local KnownGamesStore = { NEW_DAYS = 30 }
ArcadiaNexus.KnownGamesStore = KnownGamesStore

local function KnownNow()
    return GetServerTime and GetServerTime() or 0
end

--- Hat irgendein Profil einen Bestenlisten-Eintrag? Das aktive liegt an der Wurzel, ruhende unter profiles[id].data.
local function HasScoreAnywhere(db, gameId)
    local function has(area)
        local entry = type(area) == "table" and type(area.leaderboard) == "table" and area.leaderboard[gameId]
        return type(entry) == "table" and next(entry) ~= nil
    end
    if has(db) then return true end
    for _, p in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        if type(p) == "table" and has(p.data) then return true end
    end
    return false
end

function KnownGamesStore.Get()
    local db = DB()
    if type(db.knownGames) ~= "table" then db.knownGames = {} end
    return db.knownGames
end

--- Gleicht die registrierten Spiele ab (beim Login). games = { { id, addedIn } }, ohne Dev-Spiele.
--- Fehlt der Bereich noch, entscheidet `fresh`: Neuinstallation → nichts ist neu; Update → neu sind Spiele mit addedIn.
--- Danach gilt jede unbekannte ID als neu.
function KnownGamesStore.Sync(games, fresh)
    local persistence = ArcadiaNexus.Persistence
    if not (persistence and persistence.dbReady) then return end
    local db = DB()
    local first = type(db.knownGames) ~= "table"
    local known, now = KnownGamesStore.Get(), KnownNow()
    for _, g in ipairs(games or {}) do
        local e = known[g.id]
        if type(e) ~= "table" then
            local isNew = not first or (not fresh and g.addedIn ~= nil)
            e = { since = isNew and now or 0, played = false }
            known[g.id] = e
        end
        -- Auch nach einem Profil-Import: Wer Ergebnisse hat, kennt das Spiel.
        if not e.played and HasScoreAnywhere(db, g.id) then e.played = true end
    end
end

function KnownGamesStore.MarkPlayed(gameId)
    if type(gameId) ~= "string" then return end
    if ArcadiaNexus.RetiredContent and ArcadiaNexus.RetiredContent:IsGame(gameId) then return end
    local known = KnownGamesStore.Get()
    local e = known[gameId]
    if type(e) ~= "table" then
        e = { since = KnownNow() }
        known[gameId] = e
    end
    e.played = true
end

function KnownGamesStore.IsNew(gameId)
    local e = gameId and KnownGamesStore.Get()[gameId]
    if type(e) ~= "table" or e.played then return false end
    return KnownNow() - (tonumber(e.since) or 0) < KnownGamesStore.NEW_DAYS * 86400
end

-- ============================================================
-- GameListStore – benannte Listen ausgeblendeter Spiele
-- ============================================================
-- Roadmap 1.5, Schritt 1: db.gameLists = { [n] = { name = string, hidden = { [gameId] = true } } }.
-- Grenze (R5): MAX_LISTS Listen, Namen getrimmt und auf MAX_NAME Bytes gekürzt (UI: 24 Zeichen).
-- Gleicher Name (ohne Groß/Klein) überschreibt; die Rückfrage stellt die UI.
local GameListStore = {}
ArcadiaNexus.GameListStore = GameListStore
GameListStore.MAX_LISTS = 20
GameListStore.MAX_NAME = 64

local function KnownGame(id)
    if ArcadiaNexus.RetiredContent and ArcadiaNexus.RetiredContent:IsGame(id) then return false end
    local GR = ArcadiaNexus.GameRegistry
    if GR and GR.Exists then return GR.Exists(id) and true or false end
    return true
end

local function CopyGameMap(map)
    local copy = {}
    if type(map) == "table" then
        for id, v in pairs(map) do
            if v and type(id) == "string" and KnownGame(id) then copy[id] = true end
        end
    end
    return copy
end

--- Liste aller gespeicherten Spielelisten (Reihenfolge = Speicherreihenfolge). Defekte Einträge fallen weg.
function GameListStore.List()
    local db = DB()
    if type(db.gameLists) ~= "table" then
        db.gameLists = {}
    end
    local lists = db.gameLists
    for i = #lists, 1, -1 do
        local e = lists[i]
        if type(e) ~= "table" or type(e.name) ~= "string" or type(e.hidden) ~= "table" then
            table.remove(lists, i)
        end
    end
    return lists
end

--- Getrimmter, gekürzter Name; nil wenn leer.
function GameListStore.NormalizeName(name)
    if type(name) ~= "string" then return nil end
    name = name:gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return nil end
    if #name > GameListStore.MAX_NAME then
        name = name:sub(1, GameListStore.MAX_NAME)
        -- Kein abgeschnittenes UTF-8-Zeichen am Ende stehen lassen.
        name = name:gsub("[\192-\255][\128-\191]*$", function(seq)
            local lead = seq:byte(1)
            local need = lead >= 240 and 4 or lead >= 224 and 3 or 2
            return #seq == need and seq or ""
        end)
        name = name:gsub("%s+$", "")
    end
    return name
end

--- Index der Liste mit diesem Namen (ohne Groß/Klein), sonst nil.
function GameListStore.Find(name)
    name = GameListStore.NormalizeName(name)
    if not name then return nil end
    local want = name:lower()
    for i, e in ipairs(GameListStore.List()) do
        if e.name:lower() == want then return i end
    end
    return nil
end

--- Speichert eine Liste. Rückgabe: index oder nil, Grund ("name" | "full").
function GameListStore.Save(name, map)
    name = GameListStore.NormalizeName(name)
    if not name then return nil, "name" end
    local lists = GameListStore.List()
    local idx = GameListStore.Find(name)
    if idx then
        lists[idx] = { name = name, hidden = CopyGameMap(map) }
        return idx
    end
    if #lists >= GameListStore.MAX_LISTS then return nil, "full" end
    lists[#lists + 1] = { name = name, hidden = CopyGameMap(map) }
    return #lists
end

--- Kopie der ausgeblendeten Spiele einer Liste; entfernte oder unbekannte Spiele fallen weg. nil ohne Liste.
function GameListStore.Load(index)
    local e = GameListStore.List()[index]
    if not e then return nil end
    return CopyGameMap(e.hidden)
end

function GameListStore.Delete(index)
    local lists = GameListStore.List()
    if not lists[index] then return false end
    table.remove(lists, index)
    return true
end

-- ============================================================
-- InputBindingStore – Gamepad-Belegung je Spiel (accountweit, E-G2)
-- ============================================================
-- Roadmap 1.5, Schritt 6: db.padBindings[gameId][actionId] = "PAD…" (eigene Belegung) | false (bewusst frei).
-- Ohne Eintrag gilt die Standardbelegung aus RegisterGame{ input }. Zurücksetzen löscht die Überschreibungen.
local InputBindingStore = {}
ArcadiaNexus.InputBindingStore = InputBindingStore

local function PadRoot()
    local db = DB()
    if type(db.padBindings) ~= "table" then db.padBindings = {} end
    return db.padBindings
end

--- Überschreibungen eines Spiels (nur lesen). Leere Tabelle, wenn keine.
function InputBindingStore.Get(gameId)
    local t = gameId and PadRoot()[gameId]
    return type(t) == "table" and t or {}
end

--- button = "PAD…" belegt, false = frei, nil = zurück zur Standardbelegung dieser Aktion.
function InputBindingStore.Set(gameId, actionId, button)
    if type(gameId) ~= "string" or type(actionId) ~= "string" then return false end
    if button ~= nil and button ~= false and not (type(button) == "string" and button:match("^PAD")) then return false end
    local root = PadRoot()
    root[gameId] = type(root[gameId]) == "table" and root[gameId] or {}
    root[gameId][actionId] = button
    if next(root[gameId]) == nil then root[gameId] = nil end
    return true
end

function InputBindingStore.Reset(gameId)
    if gameId then PadRoot()[gameId] = nil end
end

-- ============================================================
-- HistoryStore – Verlauf (Erfolge, Tavern Gold, Daily/Weekly)
-- ============================================================
-- Roadmap 1.5, Schritt 3: db.history = { entries = { { t, k, id, v }, ... }, autoPruneDays = nil|7|30|90 }.
-- Ringpuffer MAX Einträge (R5), älteste zuerst; Texte baut die UI aus k/id und der Sprache (R4).
-- history gehört zu den Sicherungspunkten der Buchungen (LocalResults, GameResultProcessor, AchievementManager).
local HistoryStore = {}
ArcadiaNexus.HistoryStore = HistoryStore
HistoryStore.MAX = 300
HistoryStore.KINDS = { ach = true, gold = true, daily = true, weekly = true }
HistoryStore.PRUNE_DAYS = { 7, 30, 90 }
local PRUNE_OK = { [7] = true, [30] = true, [90] = true }

function HistoryStore.Get()
    local db = DB()
    if type(db.history) ~= "table" then db.history = {} end
    local h = db.history
    if type(h.entries) ~= "table" then h.entries = {} end
    if h.autoPruneDays ~= nil and not PRUNE_OK[h.autoPruneDays] then h.autoPruneDays = nil end
    return h
end

--- Hängt einen Eintrag an. Rückgabe: true oder false (ungültig).
function HistoryStore.Add(kind, id, value, t)
    if not HistoryStore.KINDS[kind] or type(id) ~= "string" then return false end
    local entries = HistoryStore.Get().entries
    entries[#entries + 1] = { t = t or (GetServerTime and GetServerTime() or 0), k = kind, id = id,
        v = type(value) == "number" and value or nil }
    local over = #entries - HistoryStore.MAX
    if over > 0 then
        for i = 1, #entries - over do entries[i] = entries[i + over] end
        for i = #entries, #entries - over + 1, -1 do entries[i] = nil end
    end
    return true
end

--- Einträge, neueste zuerst; kind = nil für alle.
function HistoryStore.List(kind)
    local out, entries = {}, HistoryStore.Get().entries
    for i = #entries, 1, -1 do
        local e = entries[i]
        if type(e) == "table" and HistoryStore.KINDS[e.k] and (kind == nil or e.k == kind) then out[#out + 1] = e end
    end
    return out
end

function HistoryStore.Clear()
    local entries = HistoryStore.Get().entries
    for i = #entries, 1, -1 do entries[i] = nil end
end

function HistoryStore.GetAutoPrune()
    return HistoryStore.Get().autoPruneDays
end

--- days = nil (nie) oder 7 / 30 / 90.
function HistoryStore.SetAutoPrune(days)
    if days ~= nil and not PRUNE_OK[days] then return false end
    HistoryStore.Get().autoPruneDays = days
    return true
end

--- Entfernt Einträge, die älter als autoPruneDays sind. Rückgabe: Anzahl entfernt.
function HistoryStore.Prune(now)
    local h = HistoryStore.Get()
    local days = h.autoPruneDays
    if not days then return 0 end
    now = now or (GetServerTime and GetServerTime() or 0)
    local limit = now - days * 86400
    local keep, removed = {}, 0
    for _, e in ipairs(h.entries) do
        if type(e) == "table" and type(e.t) == "number" and e.t >= limit then keep[#keep + 1] = e
        else removed = removed + 1 end
    end
    if removed > 0 then
        for i = #h.entries, 1, -1 do h.entries[i] = nil end
        for i, e in ipairs(keep) do h.entries[i] = e end
    end
    return removed
end

-- ============================================================
-- CLIENT SETTINGS (Hub: lockUI, uiScale, showGotd, showToast, …)
-- ============================================================

-- ============================================================
-- CharacterStore – bekannte Charaktere (accountweit)
-- ============================================================
-- Vorlauf für Profile (Roadmap 1.5, E-P4): Jeder Charakter wird beim Login vermerkt, damit
-- er beim späteren Umstellen auf Profile dem Default-Profil zugeordnet werden kann.
-- Grenze: ein Eintrag je Charakter des Accounts (durch WoW begrenzt).
local CharacterStore = {}
ArcadiaNexus.CharacterStore = CharacterStore

--- "Name-Realm" des eingeloggten Charakters (Format der Mehrspieler-Buchungen), nil ohne Charakter.
function CharacterStore.CurrentKey()
    local name, realm
    if UnitFullName then name, realm = UnitFullName("player") end
    if realm == nil or realm == "" then realm = GetNormalizedRealmName and GetNormalizedRealmName() end
    -- Sehr früh beim Laden (Profilwahl in InitializeDB) fehlt der normalisierte Realm noch: aus GetRealmName ableiten.
    if (realm == nil or realm == "") and GetRealmName then realm = (GetRealmName() or ""):gsub("[%s%-]", "") end
    realm = realm or ""
    if not name then return nil end
    local cleanRealm = tostring(realm):gsub("%s+", "")
    return name .. "-" .. cleanRealm
end

function CharacterStore.GetAll()
    local db = DB()
    if type(db.knownCharacters) ~= "table" then
        db.knownCharacters = {}
    end
    return db.knownCharacters
end

--- Vermerkt den eingeloggten Charakter (erster und letzter Login). Rückgabe: Schlüssel oder nil.
function CharacterStore.NoteCurrent(now)
    local key = CharacterStore.CurrentKey()
    if not key then return nil end
    now = now or (GetServerTime and GetServerTime() or 0)
    local all = CharacterStore.GetAll()
    local entry = all[key]
    if type(entry) ~= "table" then
        entry = { first = now }
        all[key] = entry
    end
    entry.last = now
    return key
end

-- ============================================================
-- ProfileListStore – Profile verwalten (Schema 11, Roadmap 1.5 Schritt 4)
-- ============================================================
-- Das aktive Profil liegt an der Wurzel (Persistence). Hier: Liste, Neu, Kopieren, Umbenennen, Löschen und die
-- Zuordnung des eingeloggten Charakters. Ein Wechsel wirkt erst nach /reload (R3); die Wurzel wird nie umgehängt.
local ProfileListStore = {}
ArcadiaNexus.ProfileListStore = ProfileListStore

local function Persist() return ArcadiaNexus.Persistence end

local function Profiles()
    local db = DB()
    if type(db.profiles) ~= "table" then db.profiles = {} end
    if type(db.profileOf) ~= "table" then db.profileOf = {} end
    return db.profiles, db.profileOf, db
end

function ProfileListStore.MaxProfiles()
    local P = Persist()
    return P and P.MAX_PROFILES or 10
end

function ProfileListStore.ActiveId()
    return DB().activeProfile
end

--- Profil, das der eingeloggte Charakter beim nächsten Laden bekommt (nach „Wechseln“ ≠ ActiveId).
function ProfileListStore.AssignedId()
    local key = CharacterStore.CurrentKey()
    local _, of = Profiles()
    return key and of[key] or ProfileListStore.ActiveId()
end

function ProfileListStore.Get(id)
    local list = Profiles()
    local e = id and list[id]
    return type(e) == "table" and e or nil
end

--- Charaktere, die einem Profil zugeordnet sind (sortiert).
function ProfileListStore.CharactersOf(id)
    local _, of = Profiles()
    local out = {}
    for char, pid in pairs(of) do if pid == id then out[#out + 1] = char end end
    table.sort(out)
    return out
end

--- { { id, name, created, active, assigned }, ... } nach Anlagezeit, dann Name.
function ProfileListStore.List()
    local list = Profiles()
    local active, assigned = ProfileListStore.ActiveId(), ProfileListStore.AssignedId()
    local out = {}
    for id, e in pairs(list) do
        if type(e) == "table" then
            out[#out + 1] = { id = id, name = tostring(e.name or id), created = tonumber(e.created) or 0,
                active = id == active, assigned = id == assigned }
        end
    end
    table.sort(out, function(a, b)
        if a.created ~= b.created then return a.created < b.created end
        return a.name:lower() < b.name:lower()
    end)
    return out
end

function ProfileListStore.NormalizeName(name)
    return GameListStore.NormalizeName(name)
end

--- Name schon vergeben (ohne Groß/Klein)? exceptId wird ignoriert (Umbenennen).
function ProfileListStore.NameTaken(name, exceptId)
    name = ProfileListStore.NormalizeName(name)
    if not name then return false end
    for id, e in pairs(Profiles()) do
        if id ~= exceptId and type(e) == "table" and type(e.name) == "string" and e.name:lower() == name:lower() then
            return true
        end
    end
    return false
end

local function CountAll()
    local n = 0
    for _, e in pairs(Profiles()) do if type(e) == "table" then n = n + 1 end end
    return n
end

local function NewEntry(name, data)
    local list, _, db = Profiles()
    local P = Persist()
    local id = P and P._NextProfileId and P:_NextProfileId(db) or ("p" .. tostring(GetServerTime and GetServerTime() or 0))
    list[id] = { name = name, created = GetServerTime and GetServerTime() or 0, data = data }
    return id
end

local function CheckNewName(name)
    name = ProfileListStore.NormalizeName(name)
    if not name then return nil, "name" end
    if ProfileListStore.NameTaken(name) then return nil, "taken" end
    if CountAll() >= ProfileListStore.MaxProfiles() then return nil, "full" end
    return name
end

--- Neues, leeres Profil. Rückgabe: id | nil, "name" | "taken" | "full".
function ProfileListStore.Create(name)
    local why
    name, why = CheckNewName(name)
    if not name then return nil, why end
    return NewEntry(name, {})
end

--- Tiefe Kopie eines Profils (aktiv: aus der Wurzel). Rückgabe: id | nil, Grund (+ "missing").
--- Die Kopie ist unabhängig: eigener Fortschritt, eigene Spielstände und Belege.
function ProfileListStore.Copy(srcId, name)
    local src = ProfileListStore.Get(srcId)
    if not src then return nil, "missing" end
    local why
    name, why = CheckNewName(name)
    if not name then return nil, why end
    local db = DB()
    local data = {}
    local P = Persist()
    for _, key in ipairs(P and P.PROFILE_KEYS or {}) do
        if srcId == db.activeProfile then data[key] = CopyTable(db[key])
        elseif type(src.data) == "table" then data[key] = CopyTable(src.data[key]) end
    end
    return NewEntry(name, data)
end

--- Neues Profil aus geprüften Daten (Import, Roadmap 1.5 Schritt 5). Nur Profilbereiche werden übernommen.
--- Rückgabe: id | nil, "name" | "taken" | "full".
function ProfileListStore.CreateFrom(name, areas)
    local why
    name, why = CheckNewName(name)
    if not name then return nil, why end
    local data, P = {}, Persist()
    for _, key in ipairs(P and P.PROFILE_KEYS or {}) do
        if type(areas) == "table" and areas[key] ~= nil then data[key] = CopyTable(areas[key]) end
    end
    return NewEntry(name, data)
end

--- Tiefe Kopien ausgewählter Profilbereiche eines Profils (aktiv: aus der Wurzel), z. B. für den Export.
--- Nur Schlüssel aus PROFILE_KEYS. Rückgabe: { [bereich] = kopie } | nil (unbekanntes Profil).
function ProfileListStore.Snapshot(id, keys)
    local e = ProfileListStore.Get(id)
    if not e then return nil end
    local allowed, P = {}, Persist()
    for _, key in ipairs(P and P.PROFILE_KEYS or {}) do allowed[key] = true end
    local db, out = DB(), {}
    for _, key in ipairs(keys or {}) do
        if allowed[key] then
            if id == db.activeProfile then out[key] = CopyTable(db[key])
            elseif type(e.data) == "table" then out[key] = CopyTable(e.data[key]) end
        end
    end
    return out
end

--- Rückgabe: true | nil, "missing" | "name" | "taken".
function ProfileListStore.Rename(id, name)
    local e = ProfileListStore.Get(id)
    if not e then return nil, "missing" end
    name = ProfileListStore.NormalizeName(name)
    if not name then return nil, "name" end
    if ProfileListStore.NameTaken(name, id) then return nil, "taken" end
    e.name = name
    return true
end

--- Löschen nur, wenn das Profil nicht aktiv ist, keinem Charakter gehört und nicht das letzte ist.
--- Rückgabe: true | false, "missing" | "active" | "assigned" | "last", chars
function ProfileListStore.CanDelete(id)
    if not ProfileListStore.Get(id) then return false, "missing" end
    if id == ProfileListStore.ActiveId() then return false, "active" end
    local chars = ProfileListStore.CharactersOf(id)
    if #chars > 0 then return false, "assigned", chars end
    if CountAll() <= 1 then return false, "last" end
    return true
end

function ProfileListStore.Delete(id)
    local ok, why, chars = ProfileListStore.CanDelete(id)
    if not ok then return false, why, chars end
    Profiles()[id] = nil
    return true
end

--- Ordnet den eingeloggten Charakter einem Profil zu; wirkt beim nächsten Laden (/reload).
function ProfileListStore.AssignCurrent(id)
    local key = CharacterStore.CurrentKey()
    if not key or key:sub(-1) == "-" or not ProfileListStore.Get(id) then return false end
    local _, of = Profiles()
    of[key] = id
    return true
end

local ClientSettingsStore = {}
ArcadiaNexus.ClientSettingsStore = ClientSettingsStore

function ClientSettingsStore.Get()
    local db = DB()
    if type(db.settings) ~= "table" then
        db.settings = {}
    end
    return db.settings
end

--- Zustand der Einführungstour (accountweit, db.guideTour) als Kopie; ohne gespeicherten Stand der default.
--- Ändern nur über SetGuideTour (Audit 1.3.0, U-04).
function ClientSettingsStore.GetGuideTour(default)
    local saved = DB().guideTour
    return CopyTable(type(saved) == "table" and saved or default or {})
end

--- @param state table  { version = Zahl, status = "unseen"|"skipped"|"completed" }
function ClientSettingsStore.SetGuideTour(state)
    if type(state) ~= "table" then return end
    DB().guideTour = CopyTable(state)
end

function ClientSettingsStore.GetFlag(key, default)
    local v = ClientSettingsStore.Get()[key]
    if v == nil then return default end
    return v
end

function ClientSettingsStore.SetFlag(key, value)
    ClientSettingsStore.Get()[key] = value and true or false
end

function ClientSettingsStore.GetNumber(key, default)
    local v = ClientSettingsStore.Get()[key]
    if type(v) ~= "number" then return default end
    return v
end

function ClientSettingsStore.SetNumber(key, value)
    ClientSettingsStore.Get()[key] = value
end

function ClientSettingsStore.GetString(key, default)
    local v = ClientSettingsStore.Get()[key]
    if type(v) ~= "string" then return default end
    return v
end

function ClientSettingsStore.SetString(key, value)
    ClientSettingsStore.Get()[key] = type(value) == "string" and value or nil
end

local ANCHOR_DEFAULTS = {
    toastAnchor = { x = 0, y = -200 },
    gotdAnchor  = { x = 0, y = -220 },
}

function ClientSettingsStore.GetAnchor(key)
    local db = DB()
    local def = ANCHOR_DEFAULTS[key] or { x = 0, y = 0 }
    if type(db[key]) ~= "table" then
        db[key] = { x = def.x, y = def.y }
    end
    local a = db[key]
    if type(a.x) ~= "number" then a.x = def.x end
    if type(a.y) ~= "number" then a.y = def.y end
    return a
end

function ClientSettingsStore.SetAnchor(key, x, y)
    local a = ClientSettingsStore.GetAnchor(key)
    if type(x) == "number" then a.x = x end
    if type(y) == "number" then a.y = y end
    return a
end

function ClientSettingsStore.ResetAnchor(key, x, y)
    local def = ANCHOR_DEFAULTS[key] or { x = 0, y = 0 }
    DB()[key] = { x = x or def.x, y = y or def.y }
    return ClientSettingsStore.GetAnchor(key)
end

function ClientSettingsStore.GetWindowPos()
    local pos = DB().windowPos
    if type(pos) ~= "table" then return nil end
    return pos
end

function ClientSettingsStore.SetWindowPos(pos)
    if type(pos) ~= "table" then
        DB().windowPos = nil
        return
    end
    DB().windowPos = pos
end

function ClientSettingsStore.GetGroupOpen(key, default)
    local db = DB()
    if type(db.categoryGroupState) ~= "table" then
        db.categoryGroupState = {}
    end
    local v = db.categoryGroupState[key]
    if v == nil then
        if default == nil then return true end
        return default
    end
    return v
end

function ClientSettingsStore.SetGroupOpen(key, open)
    local db = DB()
    if type(db.categoryGroupState) ~= "table" then
        db.categoryGroupState = {}
    end
    db.categoryGroupState[key] = open and true or false
end

-- ============================================================
-- STAGE (Sicherungspunkte für Buchungen, Phase 2.2b)
-- Arbeitet bewusst auf der rohen Live-DB, nicht über das dbReady-Gate von DB():
-- Buchungen laufen nur nach erfolgreicher Initialisierung, und die bisherigen
-- Aufrufer (GameResultProcessor, AchievementManager) taten dasselbe.
-- ============================================================

local StageStore = {}
ArcadiaNexus.StageStore = StageStore

local function RawDB(create)
    local db = _G.ArcadiaNexusData
    if type(db) ~= "table" then
        if not create then return nil end
        db = {}
        _G.ArcadiaNexusData = db
    end
    return db
end

--- Bestehende Tabellen bleiben dieselben Objekte. Äußere Handler halten sie bereits.
local function RestoreInPlace(dst, src, skipKey)
    if type(dst) ~= "table" or type(src) ~= "table" then return end
    for k in pairs(dst) do
        if k ~= skipKey and src[k] == nil then dst[k] = nil end
    end
    for k, v in pairs(src) do
        if k ~= skipKey then
            if type(v) == "table" and type(dst[k]) == "table" then RestoreInPlace(dst[k], v)
            else dst[k] = CopyTable(v) end
        end
    end
end

-- ============================================================
-- ERGEBNIS-JOURNAL (Core/LocalResults.lua)
-- Wie StageStore auf der rohen Live-DB: Läufe und Belege gehören zur Buchung.
-- ============================================================

local ResultJournalStore = {}
ArcadiaNexus.ResultJournalStore = ResultJournalStore

--- Journal (db.localResults); fresh() liefert die leere Struktur beim ersten Zugriff.
function ResultJournalStore.Get(fresh)
    local db = RawDB(true)
    if type(db.localResults) ~= "table" then db.localResults = fresh() end
    return db.localResults
end

--- Alle Spiel-Einstellungen nur lesend (Spielstände, die Läufe festhalten).
function ResultJournalStore.AllGameSettings()
    local db = RawDB(false)
    return db and type(db.gameSettings) == "table" and db.gameSettings or {}
end

--- Aktueller Wert eines Felds einer Wurzel, nur lesend (z. B. profile.totalXP).
function ResultJournalStore.Peek(root, field)
    local db = RawDB(false)
    local t = db and db[root]
    return type(t) == "table" and t[field] or nil
end

--- Sicherungspunkt (Match-Schritt, isolierte Achievement-Gruppe): tiefe Kopien der Wurzeln.
function StageStore.Snapshot(keys)
    local db = RawDB(false) or {}
    local snap = {}
    for i = 1, #keys do
        snap[keys[i]] = CopyTable(db[keys[i]])
    end
    return snap
end

--- Sicherungspunkt zurückspielen, an Ort und Stelle. skip = { [wurzel] = feld } bleibt unberührt.
function StageStore.Restore(snap, keys, skip)
    local db = RawDB(false)
    if not db or type(snap) ~= "table" then return end
    for i = 1, #keys do
        local key = keys[i]
        local saved, live = snap[key], db[key]
        local skipField = skip and skip[key] or nil
        if type(live) == "table" and type(saved) == "table" then
            RestoreInPlace(live, saved, skipField)
        elseif type(live) == "table" and saved == nil then
            for field in pairs(live) do
                if field ~= skipField then live[field] = nil end
            end
        elseif saved ~= nil then
            db[key] = CopyTable(saved)
        end
    end
end

--- Achievements lesen, ohne etwas anzulegen oder zu normalisieren.
--- Sicherungspunkt eines einzelnen Untereintrags, z. B. gameSettings[gameId] (nur dieser Teilbaum wird kopiert).
function StageStore.SnapshotEntry(root, key)
    local db = RawDB(false) or {}
    local parent = db[root]
    return { value = CopyTable(type(parent) == "table" and parent[key] or nil) }
end

--- Untereintrag als Tabelle bereitstellen (legt fehlende Ebenen an).
function StageStore.EnsureEntry(root, key)
    local db = RawDB(true)
    if type(db[root]) ~= "table" then db[root] = {} end
    if type(db[root][key]) ~= "table" then db[root][key] = {} end
    return db[root][key]
end

--- Untereintrag zurückspielen, an Ort und Stelle. Gab es ihn vorher nicht, wird er wieder entfernt.
function StageStore.RestoreEntry(snap, root, key)
    local db = RawDB(false)
    if not db or type(snap) ~= "table" then return end
    local parent = db[root]
    if type(parent) ~= "table" then
        if snap.value ~= nil then db[root] = { [key] = CopyTable(snap.value) } end
        return
    end
    local live = parent[key]
    if snap.value == nil then
        parent[key] = nil
    elseif type(live) == "table" and type(snap.value) == "table" then
        RestoreInPlace(live, snap.value)
    else
        parent[key] = CopyTable(snap.value)
    end
end

function StageStore.PeekAchievements()
    local db = RawDB(false)
    local ach = db and db.achievements
    if type(ach) ~= "table" then return nil end
    return ach
end

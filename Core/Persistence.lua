--[[
    ArcadiaNexus – Core/Persistence.lua
    Zentrales Persistence-Management

    Verantwortlichkeiten:
      - DB-Schema-Definition (Defaults) der Live-DB ArcadiaNexusData
      - Strukturprüfung vor dem ersten Schreibzugriff (keine Migrationen: neue DB seit dem Rebuild)
      - Aufruf der einmaligen Fortschritts-Übernahme (Core/LegacyImport.lua)
      - Helper-Funktionen für DB-Zugriff

    API:
      ArcadiaNexus.Persistence:InitializeDB()
      ArcadiaNexus.Persistence:GetSchemaVersion()
      ArcadiaNexus.Persistence:GetGameSettings(gameID)
      ArcadiaNexus.Persistence:SetGameSetting(gameID, key, value)

    Domain-Writes: Core/Stores.lua (ProfileStore, StatsStore,
    GameSettingsStore, MatchStore).
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.Persistence = {}

local P = ArcadiaNexus.Persistence

-- Wird erst am Ende einer vollständig durchlaufenen Initialisierung gesetzt.
P.dbReady = false

-- ============================================================
-- SCHEMA VERSION
-- 10 = Ausgangsformat der Live-DB ArcadiaNexusData (bereits so in Spielständen gespeichert).
-- 11 = Profile (Roadmap 1.5, Schritt 4): benannter Umformungsschritt ToProfiles (10 → 11).
-- Bei einer strukturellen Änderung: Nummer erhöhen und gezielt umformen; andere Werte werden abgelehnt.
-- ============================================================
local CURRENT_SCHEMA = 11
local ACCEPTED_SCHEMA = { [10] = true, [11] = true }

-- ============================================================
-- PROFILE (Schema 11)
-- Das AKTIVE Profil liegt an der Wurzel von ArcadiaNexusData; alle Stores lesen dort wie bisher.
-- Inaktive Profile ruhen unter profiles[id].data. Getauscht wird nur hier beim Laden, bevor
-- irgendein Modul Referenzen hält (R3); ein Wechsel braucht deshalb /reload.
-- Accountweit (Wurzel, nie getauscht): settings, Anker, windowPos, categoryGroupState, guideTour, dev,
-- matchResults/matchTicket/matchSerial, knownCharacters, knownGames, gameLists, legacyImport, profiles, profileOf.
-- ============================================================
P.PROFILE_KEYS = {
    "profile", "achievements", "leaderboard", "challenges", "streak", "tavernGold",
    "gameSettings", "localResults", "favorites", "hiddenGames", "history", "recentGames",
    "lastPlayed", "collection", "mail", "profileLook",
}
P.MAX_PROFILES = 10
P.DEFAULT_PROFILE = "default"

-- Bestenlisten-Formate der Spiele: score.normalize in Games/<Spiel>/Results.lua (Phase 2.4).
-- Achievement-Formate: normalizeProgress an der Gruppe in Games/<Spiel>/<Spiel>_Achievements.lua (Phase 2.6).

-- ============================================================
-- DEFAULT SCHEMA
-- ============================================================
local DB_DEFAULTS = {
    schemaVersion = CURRENT_SCHEMA,
    version       = "1.0.0",
    settings      = {
        soundEnabled      = true,
        animationsEnabled = true,
        showGotd          = true,
        showToast         = true,
        lockUI            = false,
        uiScale           = 1.0,
    },
    gameSettings        = {},
    categoryGroupState  = {},
    leaderboard         = {},
    profile = {
        level         = 1,
        xp            = 0,
        xpRequired    = 93,
        totalXP       = 0,
        totalGames    = 0,
        wins          = 0,
        losses        = 0,
        draws         = 0,
        activeTitle   = nil,   -- nil = höchster verfügbarer Titel (Runtime)
        titleVisible  = true,
    },
    favorites    = {},
    hiddenGames  = {},
    recentGames  = {},    -- zuletzt gespielte Spiele, neuestes zuerst (RecentGamesStore, max. 12)
    lastPlayed   = {},    -- [gameId] = Serverzeit des letzten Spielstarts (LastPlayedStore)
    gameLists    = {},    -- gespeicherte Listen ausgeblendeter Spiele (GameListStore, max. 20)
    history      = {},    -- Verlauf Erfolge/Gold/Daily/Weekly (HistoryStore, max. 300 Einträge)
    achievements = {
        unlocked = {},
        progress = {},
    },
    collection   = { unlocked = {}, revealed = {} }, -- Sammlungen (CollectionStore), Trophäen-ID → Zeit bzw. true
    mail         = {},    -- Arcadia-Postfach (MailStore, max. 30 Briefe); Einstellungen accountweit in settings.mail
    -- profileLook (Aussehen des Profils, ProfileLookStore) steht absichtlich nicht hier: Fehlt es, gilt der Standard.
    streak       = { current = 0, best = 0, lastLogin = 0 },
    challenges   = { daily = {}, weekly = {}, history = { completedTotal = 0, goldEarned = 0 } },
    tavernGold   = { balance = 0, lifetime = 0, lastFirstGameDay = 0 },
    toastAnchor  = { x = 0, y = -200 },
    gotdAnchor   = { x = 0, y = -220 },
    windowPos    = nil,   -- gespeicherte Fensterposition (wird beim Verschieben gefüllt)
    -- knownGames steht absichtlich nicht hier: fehlt der Bereich, legt ihn KnownGamesStore.Sync beim Login an.
    knownCharacters = {}, -- Charaktere des Accounts, beim Login vermerkt (CharacterStore)
    padBindings  = {},    -- Gamepad-Belegung je Spiel, accountweit (InputBindingStore)
    profiles     = {},    -- [id] = { name, created, data = { inaktive Bereiche } } (Schema 11, max. 10)
    profileOf    = {},    -- [Name-Realm] = Profil-ID
}

-- ============================================================
-- INITIALIZE
-- ============================================================

-- Pflichtcontainer, die InitializeDB vor dem ersten Schreibzugriff prüft.
-- Nil bleibt „fehlend“ und wird danach über DB_DEFAULTS ergänzt.
local STRUCTURAL_CONTAINERS = {
    { key = "achievements", path = "achievements" },
    { key = "challenges", path = "challenges" },
    { key = "gameSettings", path = "gameSettings" },
    { key = "leaderboard", path = "leaderboard" },
    { key = "favorites", path = "favorites" },
    { key = "hiddenGames", path = "hiddenGames" },
    { key = "settings", path = "settings" },
    { key = "profiles", path = "profiles" },
    { key = "profileOf", path = "profileOf" },
}

local NESTED_CONTAINERS = {
    { parent = "achievements", key = "unlocked", path = "achievements.unlocked" },
    { parent = "achievements", key = "progress", path = "achievements.progress" },
    { parent = "challenges", key = "history", path = "challenges.history" },
}

local function NoteWrongType(faults, parent, key, path)
    local value = parent[key]
    if value == nil or type(value) == "table" then return end
    faults[#faults + 1] = { path = path, luaType = type(value) }
end

local function CollectStructureFaults(db, storedVersion)
    local faults = {}
    -- Keine Migrationen mehr (neue DB seit dem Rebuild): Nur „neu“ (nil) oder die aktuelle
    -- Version wird akzeptiert. Alles andere bleibt unangetastet und wird abgelehnt.
    if storedVersion ~= nil and not ACCEPTED_SCHEMA[storedVersion] then
        faults[#faults + 1] = { path = "schemaVersion", luaType = type(storedVersion) .. " " .. tostring(storedVersion) }
    end
    for i = 1, #STRUCTURAL_CONTAINERS do
        local spec = STRUCTURAL_CONTAINERS[i]
        NoteWrongType(faults, db, spec.key, spec.path)
    end
    for i = 1, #NESTED_CONTAINERS do
        local spec = NESTED_CONTAINERS[i]
        local parent = db[spec.parent]
        if type(parent) == "table" then
            NoteWrongType(faults, parent, spec.key, spec.path)
        end
    end
    return faults
end

function P:_RejectDB(faults)
    self.dbReady = false
    self.initFault = faults
    local parts = {}
    for i = 1, #faults do
        parts[i] = faults[i].path .. " (" .. faults[i].luaType .. ")"
    end
    GH_LogError("Persistence", "DB-Prüfung abgebrochen, Original bleibt: " .. table.concat(parts, ", "))
end

function P:InitializeDB()
    self.dbReady = false
    self.initFault = nil

    -- Nil ist Erstanlage. Jeder andere Nicht-Tabelle-Wert bleibt unangetastet.
    if ArcadiaNexusData == nil then
        ArcadiaNexusData = {}
    elseif type(ArcadiaNexusData) ~= "table" then
        self:_RejectDB({ { path = "ArcadiaNexusData", luaType = type(ArcadiaNexusData) } })
        return false
    end

    -- Vor den Defaults. Fehlende Angabe = frisch angelegte DB.
    local storedVersion = ArcadiaNexusData.schemaVersion
    local faults = CollectStructureFaults(ArcadiaNexusData, storedVersion)
    if #faults > 0 then
        self:_RejectDB(faults)
        return false
    end

    -- Schema 11: Profile anlegen (ToProfiles, 10 → 11) und das Profil dieses Charakters an die Wurzel holen.
    local profilesOk, profileFaults = self:_PrepareProfiles(ArcadiaNexusData)
    if not profilesOk then
        self:_RejectDB(profileFaults)
        return false
    end

    -- Fehlende Top-Level-Keys auffüllen (idempotent). schemaVersion setzt erst der Abschluss.
    for key, default in pairs(DB_DEFAULTS) do
        if key ~= "schemaVersion" and ArcadiaNexusData[key] == nil then
            if type(default) == "table" then
                ArcadiaNexusData[key] = self:_DeepCopy(default)
            else
                ArcadiaNexusData[key] = default
            end
        end
    end

    -- Sub-Tabellen absichern
    if not ArcadiaNexusData.achievements.unlocked then ArcadiaNexusData.achievements.unlocked = {} end
    if not ArcadiaNexusData.achievements.progress then ArcadiaNexusData.achievements.progress = {} end
    if not ArcadiaNexusData.challenges.history    then ArcadiaNexusData.challenges.history = { completedTotal = 0, goldEarned = 0 } end

    -- Fehlende Sub-Keys in bestehenden Tabellen auffüllen (z.B. profile.titleVisible)
    self:_EnsureNestedDefaults(ArcadiaNexusData.profile,  DB_DEFAULTS.profile)
    self:_EnsureNestedDefaults(ArcadiaNexusData.settings, DB_DEFAULTS.settings)
    -- Schalter der entfernten ConsolePort-Anbindung (bis 1.2.5) ist tot (Siles, 2026-11-15).
    ArcadiaNexusData.settings.consolePortCursor = nil
    -- DevMode-Schalter (bis 1.2.6, `dev.devMode`) liegt im Dev-Addon (PLAN_DEVMODE Schritt 2, E-D1).
    ArcadiaNexusData.dev = nil

    -- Einmalige Fortschritts-Übernahme aus 1.2.4 (vor CleanDB, damit entfernte Spiele rausfallen).
    self:_RunLegacyImport()
    -- Neuinstallation = keine eigene DB und kein alter Spielstand. Nur in dieser Sitzung wahr (KnownGamesStore.Sync).
    self.freshInstall = storedVersion == nil and self.legacyImportResult == "none"
    -- Repeat the scoped cleanup even for restored current-schema backups.
    if ArcadiaNexus.RetiredContent then ArcadiaNexus.RetiredContent:CleanDB(ArcadiaNexusData) end

    -- Schema-Version aktualisieren
    ArcadiaNexusData.schemaVersion = CURRENT_SCHEMA
    self.dbReady = true

    GH_LogInfo("Persistence", "DB initialisiert (Schema v" .. CURRENT_SCHEMA .. ")")
    return true
end

-- ============================================================
-- PROFILE: Umformung 10 → 11 und Auswahl beim Laden
-- ============================================================

local function Now()
    return (GetServerTime and GetServerTime()) or (time and time()) or 0
end

local function Chat(de, en)
    local chat = DEFAULT_CHAT_FRAME
    local text = "|cffffd100Arcadia Nexus:|r " .. ((GetLocale and GetLocale() == "deDE") and de or en)
    GH_LogInfo("Persistence", text)
    if chat and chat.AddMessage then chat:AddMessage(text) end
end

local function CountProfiles(db)
    local n = 0
    for _, e in pairs(db.profiles) do if type(e) == "table" then n = n + 1 end end
    return n
end

--- Neue Profil-ID ("p1", "p2", …), eindeutig auch nach Löschungen.
function P:_NextProfileId(db)
    local serial = tonumber(db.profileSerial) or 0
    repeat serial = serial + 1 until db.profiles["p" .. serial] == nil
    db.profileSerial = serial
    return "p" .. serial
end

--- Eindeutiger Anzeigename: bei Gleichheit (ohne Groß/Klein) „Name (2)“, „Name (3)“ …
function P:_UniqueProfileName(db, name)
    local function taken(n)
        for _, e in pairs(db.profiles) do
            if type(e) == "table" and type(e.name) == "string" and e.name:lower() == n:lower() then return true end
        end
        return false
    end
    if not taken(name) then return name end
    local i = 2
    while taken(name .. " (" .. i .. ")") do i = i + 1 end
    return name .. " (" .. i .. ")"
end

--- Umformungsschritt ToProfiles (Schema 10 → 11, einmalig, idempotent): Die vorhandenen Bereiche an der Wurzel
--- werden zum Profil "default"; der eingeloggte Charakter und alle bekannten Charaktere (knownCharacters,
--- Mehrspieler-Buchungen) werden ihm zugeordnet. Charaktere, die das Addon nicht kennt, starten später leer (E-P2/E-P4).
function P:_ToProfiles(db, char)
    if db.activeProfile ~= nil and type(db.profiles[db.activeProfile]) == "table" then return false end
    local id = self.DEFAULT_PROFILE
    if type(db.profiles[id]) ~= "table" then db.profiles[id] = { name = "Default", created = Now() } end
    db.activeProfile = id
    local function assign(c) if type(c) == "string" and db.profileOf[c] == nil then db.profileOf[c] = id end end
    if type(db.knownCharacters) == "table" then for c in pairs(db.knownCharacters) do assign(c) end end
    if type(db.matchResults) == "table" then for c in pairs(db.matchResults) do assign(c) end end
    assign(char)
    return true
end

--- Profil für einen Charakter ohne Zuordnung: neues, leeres Profil mit dem Charakternamen (E-P2).
--- Bei voller Obergrenze bekommt er das Default-Profil (bzw. das aktive) und einen Hinweis.
function P:_NewProfileFor(db, char)
    local short = char:match("^([^-]+)") or char
    if CountProfiles(db) >= self.MAX_PROFILES then
        local fallback = type(db.profiles[self.DEFAULT_PROFILE]) == "table" and self.DEFAULT_PROFILE or db.activeProfile
        Chat(string.format("Höchstens %d Profile – %s nutzt das Profil „%s“. Ändern unter Einstellungen > Profile.",
                self.MAX_PROFILES, short, tostring(db.profiles[fallback] and db.profiles[fallback].name)),
            string.format("At most %d profiles – %s uses the profile \"%s\". Change it under Settings > Profiles.",
                self.MAX_PROFILES, short, tostring(db.profiles[fallback] and db.profiles[fallback].name)))
        return fallback
    end
    local id = self:_NextProfileId(db)
    local name = self:_UniqueProfileName(db, short)
    db.profiles[id] = { name = name, created = Now() }
    Chat(string.format("Neues leeres Profil „%s“ für diesen Charakter angelegt. Ein anderes Profil wählst du unter Einstellungen > Profile.", name),
        string.format("Created a new empty profile \"%s\" for this character. Choose another profile under Settings > Profiles.", name))
    return id
end

--- Holt das Profil des Charakters an die Wurzel. Nur beim Laden (vor dbReady). Rückgabe: true | false, faults.
function P:_SelectProfile(db, char)
    if not char then return true end
    local want = db.profileOf[char]
    if type(want) ~= "string" or type(db.profiles[want]) ~= "table" then
        want = self:_NewProfileFor(db, char)
        db.profileOf[char] = want
    end
    if want == db.activeProfile then return true end
    local entry = db.profiles[want]
    local target = type(entry.data) == "table" and entry.data or {}
    local faults = CollectStructureFaults(target, nil)
    if #faults > 0 then
        for _, f in ipairs(faults) do f.path = "profiles." .. want .. ".data." .. f.path end
        return false, faults
    end
    local cur = db.profiles[db.activeProfile]
    if type(cur) ~= "table" then
        cur = { name = tostring(db.activeProfile), created = Now() }
        db.profiles[db.activeProfile] = cur
    end
    local stash = {}
    for _, key in ipairs(self.PROFILE_KEYS) do
        stash[key] = db[key]
        db[key] = target[key]
    end
    cur.data = stash
    entry.data = nil
    db.activeProfile = want
    GH_LogInfo("Persistence", "Profil gewechselt: " .. tostring(entry.name) .. " (" .. want .. ")")
    return true
end

function P:_PrepareProfiles(db)
    if db.profiles == nil then db.profiles = {} end
    if db.profileOf == nil then db.profileOf = {} end
    local CS = ArcadiaNexus.CharacterStore
    local char = CS and CS.CurrentKey and CS.CurrentKey() or nil
    -- Ohne Realm keine Zuordnung (sonst entstünde ein zweiter Schlüssel für denselben Charakter).
    if type(char) ~= "string" or char:sub(-1) == "-" then char = nil end
    self:_ToProfiles(db, char)
    return self:_SelectProfile(db, char)
end

function P:_RunLegacyImport()
    local LI = ArcadiaNexus.LegacyImport
    if not LI then return end
    local ok, summary, reason = pcall(LI.Run, LI, ArcadiaNexusData)
    if not ok then
        -- Die neue DB ist unverändert und ohne Vermerk: Solange nichts gespielt wurde, läuft der Import beim nächsten
        -- Start erneut (Audit 1.3.0, N-007).
        GH_LogError("Persistence", "Fortschritts-Import fehlgeschlagen: " .. tostring(summary))
        self.legacyImportResult = "error"
        Chat("Fortschritt aus 1.2.4 konnte nicht übernommen werden. Dein alter Spielstand ist unverändert. Bitte vor dem ersten Spiel /reload eingeben, dann wird es erneut versucht.",
            "Your progress from 1.2.4 could not be imported. Your old save data is unchanged. Please type /reload before your first game to try again.")
        return
    end
    self.legacyImportResult = summary or reason
    if summary then
        local level, skipped = tostring(ArcadiaNexusData.profile.level), summary.skipped
        Chat(string.format("Fortschritt aus 1.2.4 übernommen – Level %s, %d Achievements, %d Gold, Bestenlisten aus %d Spielen%s.",
                level, summary.achievements, summary.gold, summary.games,
                skipped > 0 and (", " .. skipped .. " ungültige Werte übersprungen") or ""),
            string.format("Progress from 1.2.4 imported – level %s, %d achievements, %d gold, leaderboards from %d games%s.",
                level, summary.achievements, summary.gold, summary.games,
                skipped > 0 and (", " .. skipped .. " invalid values skipped") or ""))
    elseif reason == "schema" then
        Chat("Alter Spielstand ist nicht Version 1.2.4 – bitte einmal mit 1.2.4 einloggen, dann wird der Fortschritt übernommen.",
            "Old save data is not from version 1.2.4 – please log in once with 1.2.4, then your progress will be imported.")
    end
end

-- ============================================================
-- HELPER: GAME SETTINGS ACCESS
-- ============================================================

--- Stellt sicher, dass ArcadiaNexusData und gameSettings existieren.
function P:_EnsureDB()
    if not self.dbReady then return end
    if not ArcadiaNexusData then
        ArcadiaNexusData = {}
    end
    if not ArcadiaNexusData.gameSettings then
        ArcadiaNexusData.gameSettings = {}
    end
end

--- Gibt die Settings-Tabelle für ein Spiel zurück (legt sie bei Bedarf an).
--- @param gameID string UPPERCASE Spiel-ID, z.B. "SNAKE"
--- @return table
function P:GetGameSettings(gameID)
    if not self.dbReady then return {} end
    if ArcadiaNexus.RetiredContent and ArcadiaNexus.RetiredContent:IsGame(gameID) then return {} end
    if not gameID then
        GH_LogWarn("Persistence", "GetGameSettings() mit nil gameID")
        return {}
    end
    self:_EnsureDB()
    if not ArcadiaNexusData.gameSettings[gameID] then
        ArcadiaNexusData.gameSettings[gameID] = {}
    end
    return ArcadiaNexusData.gameSettings[gameID]
end

--- Setzt einen einzelnen Settings-Wert für ein Spiel.
--- @param gameID string UPPERCASE Spiel-ID
--- @param key string
--- @param value any nil erlaubt (Key löschen)
function P:SetGameSetting(gameID, key, value)
    if not self.dbReady then return end
    if not gameID or key == nil then
        GH_LogWarn("Persistence", "SetGameSetting() mit nil gameID oder key")
        return
    end
    self:GetGameSettings(gameID)[key] = value
end

function P:GetSchemaVersion()
    return ArcadiaNexusData and ArcadiaNexusData.schemaVersion or 0
end

-- ============================================================
-- UTILITY
-- ============================================================

function P:_DeepCopy(orig)
    if type(orig) ~= "table" then return orig end
    local copy = {}
    for k, v in pairs(orig) do
        copy[k] = self:_DeepCopy(v)
    end
    return copy
end

--- Fehlende Sub-Keys in einer bestehenden Tabelle aus Defaults auffüllen.
function P:_EnsureNestedDefaults(target, defaults)
    if type(target) ~= "table" or type(defaults) ~= "table" then return end
    for key, default in pairs(defaults) do
        if target[key] == nil then
            if type(default) == "table" then
                target[key] = self:_DeepCopy(default)
            else
                target[key] = default
            end
        end
    end
end

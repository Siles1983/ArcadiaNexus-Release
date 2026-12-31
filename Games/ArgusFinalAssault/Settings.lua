local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Einstellungen, Spielstände, offene Ergebnisse (Phase 4.2)
    Games/ArgusFinalAssault/Settings.lua

    gameSettings.ARGUSASSAULT, nur über Persistence (Umsetzungsvertrag §10.1):
        settings        Einstellungen (unten), fehlende/ungültige Werte = Standard
        slots[1…3]      Spielstände (Format SAVE_VERSION, unten); Schwierigkeit beim Anlegen fest (GDD §9.2, O-07)
        pendingResults  { [runId] = data } – gesicherte, noch nicht gebuchte Ergebnisse (Buchung ab Schritt 4.3)
        campaignSeq     laufender Zähler für campaignId (nie wiederverwendet, O-10)

    Einstellungen (GDD §14):
        fireMode       "auto" | "hold" | "toggle"         [E O-21] Standard Auto-Fire
        showHitbox     boolean   Hitbox immer zeigen (sonst nur im Präzisionsflug), Standard aus
        effects        "high" | "medium" | "low"          [E O-20] Standard hoch (wirkt erst mit Phase 3)
        autoEffects    boolean   automatische Absenkung, Standard aus
        shake          boolean   Bildschirmwackeln, Standard an
        pauseOnCombat  boolean                            [E O-15] Standard an
        sound          boolean, soundAmount "all" | "important"   [E O-19]
        soundShots, soundBlasts, soundShip, soundWarnings, soundRadio
                       boolean   Klanggruppen (Remaster, 07_KLANGKONZEPT.md §5), Standard an
        music          boolean   Hintergrund- und Bossmusik (E-10-7), Standard an
        skipBriefings  boolean   Briefings bei Wiederholung überspringen, Standard an
        exarchRemarks  boolean   Bemerkungen des Exarchen im Level (Remaster), Standard an; Warnungen bleiben immer
        cursorOffset   boolean   Schiff 24 WE über dem Zeiger (PR-04, Zusatz zum Vertrag), Standard aus
    Die Schlüssel aus Phase 1b (difficulty, soundEnabled, soundLevel, cursorOffset an der Wurzel) werden nicht
    übernommen, sondern beim ersten Zugriff entfernt (keine Migration, E-P4-3).

    Spielstand (Version SAVE_VERSION): Bei einer Formatänderung vor der Veröffentlichung werden Slots verworfen, nicht
    umgestellt (E-P4-3). Ein beschädigter Slot wird angezeigt und nie automatisch gelöscht; nur der Spieler löscht ihn.
]]

local S = {}
ArcadiaNexus.AFA_Settings = S

local DB_KEY = "ARGUSASSAULT"
local P = ArcadiaNexus.Persistence

S.MAX_SLOTS = 3
S.SAVE_VERSION = 1
S.LEVEL_COUNT = 20
S.APPLIED_MAX = 64                     -- appliedRuns: höchstens so viele, älteste fallen weg (R5)

local DEFAULTS = {
    fireMode      = "auto",
    showHitbox    = false,
    effects       = "high",
    autoEffects   = false,
    shake         = true,
    pauseOnCombat = true,
    sound         = true,
    soundAmount   = "all",
    soundShots    = true,
    soundBlasts   = true,
    soundShip     = true,
    soundWarnings = true,
    soundRadio    = true,
    music         = true,
    skipBriefings = true,
    exarchRemarks = true,
    cursorOffset  = false,
}
local CHOICES = {
    fireMode    = { auto = true, hold = true, toggle = true },
    effects     = { high = true, medium = true, low = true },
    soundAmount = { all = true, important = true },
}
S.DEFAULTS = DEFAULTS
S.DIFFICULTIES = { "easy", "normal", "hard" }
local OLD_KEYS = { "difficulty", "soundEnabled", "soundLevel", "cursorOffset", "fireMode", "pauseOnCombat" }

local function GetDB()
    local db = P:GetGameSettings(DB_KEY)
    if db.settings == nil then
        for _, k in ipairs(OLD_KEYS) do db[k] = nil end                -- Stand Phase 1b, nicht übernommen
        db.settings = {}
    end
    return db
end

local function Settings()
    local db = GetDB()
    if type(db.settings) ~= "table" then return nil end
    return db.settings
end

function S:Get(key)
    local set = Settings()
    local v = set and set[key]
    if v == nil or type(v) ~= type(DEFAULTS[key]) or (CHOICES[key] and not CHOICES[key][v]) then return DEFAULTS[key] end
    return v
end

function S:Set(key, value)
    if DEFAULTS[key] == nil or type(value) ~= type(DEFAULTS[key]) then return false end
    if CHOICES[key] and not CHOICES[key][value] then return false end
    local set = Settings()
    if not set then return false end
    set[key] = value
    if key == "music" and ArcadiaNexus.AFA_Sound then ArcadiaNexus.AFA_Sound:SyncMusic() end   -- auch in der Pause
    return true
end

function S:Reset()
    local set = Settings()
    if set then for k in pairs(DEFAULTS) do set[k] = nil end end
    if ArcadiaNexus.AFA_Sound then ArcadiaNexus.AFA_Sound:SyncMusic() end
end

-- ============================================================
-- Spielstände
-- ============================================================
local function ValidSlot(slot)
    return type(slot) == "number" and slot >= 1 and slot <= S.MAX_SLOTS and slot == math.floor(slot)
end
S.ValidSlot = ValidSlot

local function Int(v, lo, hi)
    return type(v) == "number" and v == math.floor(v) and v >= lo and (hi == nil or v <= hi)
end

local function Contains(list, v)
    for _, x in ipairs(list) do if x == v then return true end end
    return false
end

--- Neuer, leerer Spielstand. campaignId eindeutig je Anlage (O-10: nie wiederverwendet).
function S:NewSave(difficulty)
    local U = ArcadiaNexus.AFA_Data.Upgrades
    if not Contains(S.DIFFICULTIES, difficulty) then return nil end
    local db = GetDB()
    local seq = (Int(db.campaignSeq, 0) and db.campaignSeq or 0) + 1
    db.campaignSeq = seq
    local now = time and time() or 0
    local upgrades = {}
    for _, id in ipairs(U.order) do upgrades[id] = U[id].min end
    local variants = {}
    for _, id in ipairs(U.secondaries) do variants[id] = U[id].variants[1] end
    return {
        version = S.SAVE_VERSION, difficulty = difficulty, createdAt = now,
        campaignId = string.format("%d-%d", now, seq),
        campaign = { campaignVersion = 1, currentLevel = 1, clearedLevel = 0, stars = {} },
        criteria = {}, levels = {},
        argunit = 0, argunitEarned = 0,
        upgrades = upgrades, variants = variants,
        loadout = { ability = U.abilityOrder[1] },
        unlocks = { slot1 = false, slot2 = false, naaru = false, bastion = false },
        bosses = {}, stats = { kills = 0, grazes = 0, playTime = 0, missionsDone = 0 },
        appliedRuns = {}, appliedOrder = {},
    }
end

local function ValidLevelMap(t, check)
    if type(t) ~= "table" then return false end
    for lv, v in pairs(t) do
        if not Int(lv, 1, S.LEVEL_COUNT) or not check(v) then return false end
    end
    return true
end

local function ValidCriteria(c)
    if type(c) ~= "table" then return false end
    for k, v in pairs(c) do
        if (k ~= "clear" and k ~= "score" and k ~= "mission") or type(v) ~= "boolean" then return false end
    end
    return true
end

local function ValidLevelInfo(l)
    if type(l) ~= "table" then return false end
    for _, k in ipairs({ "levelBest", "lbBest", "clears", "bestGraze" }) do
        if l[k] ~= nil and not Int(l[k], 0) then return false end
    end
    for _, k in ipairs({ "missionDone", "noHit" }) do
        if l[k] ~= nil and type(l[k]) ~= "boolean" then return false end
    end
    return true
end

--- Fehlergrund oder nil. Prüft Form und Wertebereiche; ändert nichts.
function S:SaveProblem(save)
    local U = ArcadiaNexus.AFA_Data.Upgrades
    if type(save) ~= "table" then return "type" end
    if save.version ~= S.SAVE_VERSION then return "version" end
    if not Contains(S.DIFFICULTIES, save.difficulty) then return "difficulty" end
    if type(save.campaignId) ~= "string" or save.campaignId == "" then return "campaignId" end
    local c = save.campaign
    if type(c) ~= "table" or type(c.stars) ~= "table" or not Int(c.currentLevel, 1, S.LEVEL_COUNT)
        or not Int(c.clearedLevel, 0, S.LEVEL_COUNT) then return "campaign" end
    if not ValidLevelMap(c.stars, function(v) return Int(v, 0, 3) end) then return "stars" end
    if not ValidLevelMap(save.criteria, ValidCriteria) then return "criteria" end
    if not ValidLevelMap(save.levels, ValidLevelInfo) then return "levels" end
    if not Int(save.argunit, 0) or not Int(save.argunitEarned, 0) then return "argunit" end
    if type(save.upgrades) ~= "table" then return "upgrades" end
    for _, id in ipairs(U.order) do
        if not Int(save.upgrades[id], U[id].min, U[id].max) then return "upgrades" end
    end
    if type(save.variants) ~= "table" then return "variants" end
    for _, id in ipairs(U.secondaries) do
        if not Contains(U[id].variants, save.variants[id]) then return "variants" end
    end
    local lo = save.loadout
    if type(lo) ~= "table" or not U.abilities[lo.ability] then return "loadout" end
    for _, k in ipairs({ "slot1", "slot2" }) do
        if lo[k] ~= nil and not Contains(U.secondaries, lo[k]) then return "loadout" end
    end
    if lo.slot1 ~= nil and lo.slot1 == lo.slot2 then return "loadout" end
    if type(save.unlocks) ~= "table" then return "unlocks" end
    for _, k in ipairs({ "slot1", "slot2", "naaru", "bastion" }) do
        if type(save.unlocks[k]) ~= "boolean" then return "unlocks" end
    end
    if type(save.bosses) ~= "table" or type(save.stats) ~= "table" then return "stats" end
    for _, k in ipairs({ "kills", "grazes", "playTime", "missionsDone" }) do
        if not Int(save.stats[k], 0) then return "stats" end
    end
    if type(save.appliedRuns) ~= "table" or type(save.appliedOrder) ~= "table" then return "appliedRuns" end
    if save.tried ~= nil and not ValidLevelMap(save.tried, function(v) return type(v) == "string" end) then
        return "tried"
    end
    if save.dev ~= nil and save.dev ~= true then return "dev" end
    return nil
end

function S:ValidateSave(save)
    return self:SaveProblem(save) == nil
end

--- Loadout für die Simulation (Player.New) aus einem gültigen Spielstand: Stufen, belegte Sekundärslots,
--- Varianten, Fähigkeit. Immer mit slots (auch leer), damit nur Ausgerüstetes feuert.
function S:BuildLoadout(save)
    local U = ArcadiaNexus.AFA_Data.Upgrades
    local out, slots, variants = {}, {}, {}
    for _, id in ipairs(U.order) do out[id] = save.upgrades[id] end
    local lo = save.loadout
    if lo.slot1 and save.unlocks.slot1 then slots[#slots + 1] = lo.slot1 end
    if lo.slot2 and save.unlocks.slot2 then slots[#slots + 1] = lo.slot2 end
    for _, id in ipairs(U.secondaries) do variants[id] = save.variants[id] end
    local ability = lo.ability
    if (ability == "naaru" and not save.unlocks.naaru) or (ability == "bastion" and not save.unlocks.bastion) then
        ability = U.abilityOrder[1]
    end
    out.slots, out.variants, out.ability = slots, variants, ability
    return out
end

local function Slots(create)
    local db = GetDB()
    if db.slots == nil and create then db.slots = {} end
    if type(db.slots) ~= "table" then return nil end
    return db.slots
end

function S:LoadSlot(slot)
    local slots = ValidSlot(slot) and Slots(false)
    return slots and slots[slot] or nil
end

function S:SaveSlot(slot, save)
    if not ValidSlot(slot) or type(save) ~= "table" then return false end
    local slots = Slots(true)
    if not slots then return false end
    save.timestamp = time and time() or 0 -- Datum im Slot-Menü (Audit 1.3.0, N-034)
    slots[slot] = save
    return true
end

--- Slot leeren (nur auf Wunsch des Spielers, mit Rückfrage im Slot-Menü). Nicht während eines Levels dieses Slots.
function S:DeleteSlot(slot)
    local E = ArcadiaNexus.AFA_Engine
    if not ValidSlot(slot) or (E and E.sim and E.activeSlot == slot) then return false end
    local slots = Slots(false)
    if slots then slots[slot] = nil end
    if ArcadiaNexus.LocalResults then ArcadiaNexus.LocalResults:Prune() end
    return true
end

--- Neuen Slot anlegen (überschreibt; die Rückfrage stellt das Slot-Menü). Rückgabe: Spielstand oder nil.
function S:CreateSlot(slot, difficulty)
    local E = ArcadiaNexus.AFA_Engine
    if not ValidSlot(slot) or (E and E.sim and E.activeSlot == slot) then return nil end
    local save = self:NewSave(difficulty)
    if not save or not self:SaveSlot(slot, save) then return nil end
    if ArcadiaNexus.LocalResults then ArcadiaNexus.LocalResults:Prune() end
    return save
end

--- Allerersten Anflug eines Levels merken (Erfolg AFA_BRIEFED): tried[Level] = runId, wird nie überschrieben. Das Feld
--- fehlt in Spielständen von vor 1.3.2; dort schon gespielte Level bekommen keinen Eintrag.
function S:MarkTried(slot, level, runId)
    local save = self:LoadSlot(slot)
    if not self:ValidateSave(save) or save.levels[level] or (save.tried and save.tried[level]) then return false end
    save.tried = save.tried or {}
    save.tried[level] = runId
    return true
end

--- Doppelbuchungsschutz im Slot: runId merken (höchstens APPLIED_MAX, älteste fallen weg).
function S:MarkApplied(save, runId)
    if save.appliedRuns[runId] then return false end
    save.appliedRuns[runId] = true
    local order = save.appliedOrder
    order[#order + 1] = runId
    while #order > S.APPLIED_MAX do
        save.appliedRuns[table.remove(order, 1)] = nil
    end
    return true
end

-- ============================================================
-- Offene Ergebnisse (Buchung ab Schritt 4.3): bleiben gespeichert, bis sie gebucht sind (Vertrag V4).
-- ============================================================
function S:GetPending()
    local db = GetDB()
    if type(db.pendingResults) ~= "table" then db.pendingResults = {} end
    return db.pendingResults
end

--- Ergebnis sichern. false, wenn der Speicher nicht beschreibbar ist (fremder Wert bleibt unangetastet).
function S:SavePending(data)
    local db = GetDB()
    if db.pendingResults ~= nil and type(db.pendingResults) ~= "table" then return false end
    if type(data) ~= "table" or type(data.runId) ~= "string" then return false end
    db.pendingResults = db.pendingResults or {}
    db.pendingResults[data.runId] = data
    return true
end

function S:ClearPending(runId)
    local db = GetDB()
    if type(db.pendingResults) == "table" then db.pendingResults[runId] = nil end
end

--[[
    ArcadiaNexus – Core/CollectionManager.lua
    Sammlungen: Registry der Trophäen und ihre Prüfung (docs/GDD/Sammlungen/01_KONZEPT.md).

    Verantwortlichkeiten:
      - nimmt Trophäen je Gruppe an (Spiel oder „ARCADIA“ für spielübergreifende) und prüft die Angaben
      - schaltet frei, sobald die gespeicherten Werte reichen: beim Login, nach jeder Buchung, bei später Anmeldung und
        nach jedem Enthüllen. Läuft immer hinter der Buchung; ein Fehler hier kostet nie ein Ergebnis.
      - schreibt ausschließlich über CollectionStore
    Trophäen geben kein Gold und keine XP. Einmal verdient bleibt verdient.

    Trophäe (Games/<Spiel>/Trophies.lua → ArcadiaNexus.RegisterTrophies(gruppe, { … })):
      id      = "AP_T_STEWARD"                         bleibt für immer gleich
      nr      = 4                                      feste Nummer je Gruppe, nie neu vergeben
      rarity  = "common" | "rare" | "epic" | "legendary"
      art     = Bildpfad; optional cheer (gleich groß wie art)
      motion  = "float" | "flicker"                    optional: schwebt mitten im Feld | Licht flackert
      frames  = { Bildpfad, … }                        nur mit "flicker": diese Bilder wechseln sich ab (gleich groß wie art)
      hang    = true                                   optional: hängt oben am Fensterbogen statt auf dem Brett zu stehen
      box     = { Bildbreite, Bildhöhe, links, oben, rechts, unten }   optional: Lage des Motivs in Pixeln, damit es auf dem
                Brett steht. Ohne box zählt das ganze Bild, quadratisch.
      bust    = true                                   optional: Büste, das Tab stellt sie auf einen Sockel
      title_en, hint_en, desc_en (Pflicht), title_de, hint_de, desc_de
      need    = genau eine Quelle, nur dauerhaft gespeicherte Werte:
        { achievement = "AP_WINS_BRONZE" }             Erfolgsstufe erreicht
        { wins = 1 } { losses = 1 } { draws = 1 } { plays = 1 }   Partien dieses Spiels
        { score = 120 }                                bester Highscore
        { stat = "hitRate", at = 45 }                  Bestwert aus customStats
        { entry = "completedLevels", at = 100 }        Bestwert eines eigenen Felds im Bestenlisten-Eintrag (score.aggregate)
          … dazu optional difficulty = "hard" (ein Eintrag) oder "solo_easy_*" (alle mit diesem Anfang)
        { level = 50 }  { games = 1 }                  Profil: Level, Partien
        { gold = 1000 }                                Tavern Gold insgesamt
        { challenges = 50 }                            Herausforderungen insgesamt
        { revealed = 25 }                              enthüllte Trophäen

    API:
      CM:Register(gruppe, liste)  → Anzahl angenommener Trophäen
      CM:GetGroups()              → { { id, trophies = { … } }, … } in Reihenfolge der Anmeldung
      CM:GetTrophy(id)            → trophäe | nil (mit Feld group)
      CM:GetState(id)             → "locked" | "ready" | "revealed"
      CM:GetCounts(gruppe?)       → enthüllt, bereit, gesamt
      CM:Check()                  → Anzahl neu freigeschalteter
      CM:Reveal(id)               → true, wenn sie jetzt enthüllt wurde
    Ereignisse: TROPHIES_UNLOCKED { ids, login }, TROPHY_REVEALED id
]]

local ArcadiaNexus = _G.ArcadiaNexus
local CM = {}
ArcadiaNexus.CollectionManager = CM

local RARITIES = { common = true, rare = true, epic = true, legendary = true }
local MOTIONS = { float = true, flicker = true }
local TEXTS = { "art", "title_en", "hint_en", "desc_en" }

local groups, byGroup, byId = {}, {}, {}

-- ============================================================
-- Quellen
-- ============================================================

local function Matches(key, difficulty)
    if not difficulty then return true end
    local prefix = difficulty:match("^(.*)%*$")
    if prefix then return key:sub(1, #prefix) == prefix end
    return key == difficulty
end

--- Summe (add) oder Bestwert über die passenden Bestenlisten-Einträge des Spiels.
local function OverEntries(trophy, ctx, get, add)
    local n = 0
    for key, entry in pairs(ctx.leaderboard[trophy.group] or {}) do
        if type(entry) == "table" and Matches(tostring(key), trophy.need.difficulty) then
            local v = tonumber(get(entry)) or 0
            n = add and n + v or math.max(n, v)
        end
    end
    return n
end

--- Spielwerte (game = true) brauchen ein Spiel als Gruppe und dürfen auf eine Schwierigkeit begrenzt sein.
local function Total(index)
    return { game = true, value = function(trophy, ctx)
        return OverEntries(trophy, ctx, function(e) return (select(index, ArcadiaNexus.ScoreManager.EntryTotals(e))) end, true)
    end }
end

local SOURCES = {
    achievement = { text = true, value = function(trophy)
        return ArcadiaNexus.AchievementStore.IsUnlocked(trophy.need.achievement) and 1 or 0
    end },
    wins   = Total(1),
    losses = Total(2),
    draws  = Total(3),
    plays  = Total(4),
    score  = { game = true, value = function(trophy, ctx)
        return OverEntries(trophy, ctx, function(e) return (e.highscores or {})[1] end)
    end },
    stat   = { game = true, text = true, at = true, value = function(trophy, ctx)
        return OverEntries(trophy, ctx, function(e) return (e.customStats or {})[trophy.need.stat] end)
    end },
    entry  = { game = true, text = true, at = true, value = function(trophy, ctx)
        return OverEntries(trophy, ctx, function(e) return e[trophy.need.entry] end)
    end },
    level      = { value = function() return ArcadiaNexus.ProfileStore.Get().level end },
    games      = { value = function() return ArcadiaNexus.ProfileStore.Get().totalGames end },
    gold       = { value = function() return ArcadiaNexus.TavernGoldStore.GetLifetime() end },
    challenges = { value = function() return ArcadiaNexus.StatsStore.GetChallenges().history.completedTotal end },
    revealed   = { value = function() return ArcadiaNexus.CollectionStore.CountRevealed() end },
}

-- ============================================================
-- Anmeldung
-- ============================================================

local function Text(v) return type(v) == "string" and v ~= "" end
local function Positive(v) return type(v) == "number" and v > 0 and v < math.huge end

local function IsDevGame(groupId)
    local GR = ArcadiaNexus.GameRegistry
    local info = GR and GR.GetById and GR.GetById(groupId)
    return info ~= nil and info.devOnly == true
end

--- Rückgabe: Name der Quelle | nil, Grund
local function CheckNeed(need)
    if type(need) ~= "table" then return nil, "need fehlt" end
    local found
    for key in pairs(need) do
        if SOURCES[key] then
            if found then return nil, "need nennt mehrere Quellen" end
            found = key
        elseif key ~= "at" and key ~= "difficulty" then
            return nil, "need: unbekanntes Feld " .. tostring(key)
        end
    end
    local source = SOURCES[found]
    if not source then return nil, "need ohne Quelle" end
    if source.text then
        if not Text(need[found]) then return nil, "need." .. found .. " ist kein Text" end
    elseif not Positive(need[found]) then
        return nil, "need." .. found .. " ist keine positive Zahl"
    end
    if source.at and not Positive(need.at) or not source.at and need.at ~= nil then return nil, "need.at passt nicht" end
    if need.difficulty ~= nil and not (source.game and Text(need.difficulty)) then return nil, "need.difficulty passt nicht" end
    return found
end

local function CheckBox(box)
    if type(box) ~= "table" or #box ~= 6 then return false end
    for i = 1, 6 do if type(box[i]) ~= "number" then return false end end
    return box[3] >= 0 and box[4] >= 0 and box[3] < box[5] and box[4] < box[6] and box[5] <= box[1] and box[6] <= box[2]
end

local function CheckFrames(trophy)
    if trophy.motion ~= "flicker" or type(trophy.frames) ~= "table" or #trophy.frames < 2 then return false end
    for _, path in ipairs(trophy.frames) do if not Text(path) then return false end end
    return true
end

local function CheckTrophy(group, trophy)
    if type(trophy) ~= "table" then return "keine Tabelle" end
    if type(trophy.id) ~= "string" or #trophy.id > 64 or not trophy.id:match("^[A-Z0-9_]+$") then return "id ungültig" end
    if byId[trophy.id] then return "id schon vergeben" end
    if trophy.box ~= nil and not CheckBox(trophy.box) then return "box ungültig" end
    if trophy.bust ~= nil and trophy.bust ~= true then return "bust ungültig" end
    if trophy.hang ~= nil and trophy.hang ~= true then return "hang ungültig" end
    if trophy.motion ~= nil and not MOTIONS[trophy.motion] then return "motion ungültig" end
    if trophy.frames ~= nil and not CheckFrames(trophy) then return "frames ungültig" end
    if not Positive(trophy.nr) or trophy.nr % 1 ~= 0 then return "nr ungültig" end
    for _, other in ipairs(group.trophies) do
        if other.nr == trophy.nr then return "nr " .. trophy.nr .. " schon vergeben" end
    end
    if not RARITIES[trophy.rarity] then return "rarity ungültig" end
    for _, field in ipairs(TEXTS) do
        if not Text(trophy[field]) then return field .. " fehlt" end
    end
    local _, why = CheckNeed(trophy.need)
    return why
end

--- Ungültige Trophäen werden gemeldet und übergangen, die übrigen gelten.
function CM:Register(groupId, list)
    if not Text(groupId) or type(list) ~= "table" then
        GH_LogError("CollectionManager", "RegisterTrophies(gruppe, liste)")
        return 0
    end
    if IsDevGame(groupId) then
        GH_LogError("CollectionManager", "Trophäen für Dev-Spiel abgelehnt: " .. groupId)
        return 0
    end
    local group, count = byGroup[groupId] or { id = groupId, trophies = {} }, 0
    for _, trophy in ipairs(list) do
        local why = CheckTrophy(group, trophy)
        if why then
            GH_LogError("CollectionManager", groupId .. " " .. tostring(type(trophy) == "table" and trophy.id) .. ": " .. why)
        else
            trophy.group = groupId
            byId[trophy.id] = trophy
            group.trophies[#group.trophies + 1] = trophy
            count = count + 1
        end
    end
    if count > 0 then
        if not byGroup[groupId] then
            byGroup[groupId] = group
            groups[#groups + 1] = group
        end
        table.sort(group.trophies, function(a, b) return a.nr < b.nr end)
        if self._ready then self:Check() end -- späte Anmeldung (externes Addon)
    end
    return count
end

function CM:GetGroups() return groups end
function CM:GetTrophy(id) return byId[id] end

function CM:GetState(id)
    local CS = ArcadiaNexus.CollectionStore
    if CS.IsRevealed(id) then return "revealed" end
    return CS.IsUnlocked(id) and "ready" or "locked"
end

function CM:GetCounts(groupId)
    local revealed, ready, total = 0, 0, 0
    for _, group in ipairs(groups) do
        if groupId == nil or group.id == groupId then
            for _, trophy in ipairs(group.trophies) do
                local state = self:GetState(trophy.id)
                total = total + 1
                if state == "revealed" then revealed = revealed + 1 elseif state == "ready" then ready = ready + 1 end
            end
        end
    end
    return revealed, ready, total
end

-- ============================================================
-- Prüfung
-- ============================================================

--- Ist die Bedingung erfüllt? Liest nur gespeicherte Werte.
local function IsMet(trophy, ctx)
    local key = CheckNeed(trophy.need)
    local source = SOURCES[key]
    local target = source.at and trophy.need.at or source.text and 1 or trophy.need[key]
    return (tonumber(source.value(trophy, ctx)) or 0) >= target
end

--- Hängt die Trophäe an einem Erfolg, gilt dessen Datum.
local function EarnedAt(trophy)
    local id = trophy.need.achievement
    local at = id and ArcadiaNexus.AchievementStore.GetUnlocked()[id]
    return type(at) == "number" and at > 0 and at or nil
end

--- Prüft alle noch gesperrten Trophäen. Während einer offenen Buchung nie: Ihr Stand kann noch zurückgespielt werden,
--- und ihr Abschluss meldet sich ohnehin (GAME_RESULT, ACHIEVEMENT_UNLOCKED).
function CM:Check(login)
    if not self._ready or ArcadiaNexus.ResultTransaction:IsOpen() then return 0 end
    local CS, ids = ArcadiaNexus.CollectionStore, {}
    local ctx = { leaderboard = ArcadiaNexus.StatsStore.GetLeaderboard() }
    for _, group in ipairs(groups) do
        for _, trophy in ipairs(group.trophies) do
            if not CS.IsUnlocked(trophy.id) then
                local ok, met = pcall(IsMet, trophy, ctx)
                if not ok then
                    ArcadiaNexus.ReportError("Trophäe " .. trophy.id, met)
                elseif met then
                    CS.Unlock(trophy.id, EarnedAt(trophy))
                    ids[#ids + 1] = trophy.id
                end
            end
        end
    end
    if #ids > 0 then ArcadiaNexus.Engine:Emit("TROPHIES_UNLOCKED", { ids = ids, login = login == true }) end
    return #ids
end

--- Enthüllen wird sofort gespeichert, die Animation ist nur Schau. Danach neu prüfen (Quelle „revealed“).
function CM:Reveal(id)
    if not byId[id] or not ArcadiaNexus.CollectionStore.Reveal(id) then return false end
    ArcadiaNexus.Engine:Emit("TROPHY_REVEALED", id)
    self:Check()
    return true
end

--- Startet nach dem GameResultProcessor: Dessen Empfänger für GAME_RESULT läuft dann vor diesem.
function CM:Init()
    self._ready = true
    local function check() CM:Check() end
    -- Erfolge, Level, Serien und Herausforderungen können sich auch ohne Spielergebnis ändern.
    for _, event in ipairs({ "GAME_RESULT", "ACHIEVEMENT_UNLOCKED", "ARCADE_LEVEL_UP", "CHALLENGE_COMPLETE", "STREAK_UPDATED" }) do
        ArcadiaNexus.Engine:On(event, check)
    end
    self:Check(true)
end

-- ArcadiaNexus – Games/Starweaver/Results.lua
-- Ergebnisvertrag von Starweaver für Core/LocalResults.lua (PLAN_STARWEAVER Schritt 5, E-SW2/E-SW3).
-- Jedes gelöste Rätsel ist WIN mit eigener runId. Bestenlisten-Schlüssel: „campaign“ (Kampagne) sowie easy/normal/hard
-- (Chaos). Belohnung, Erfolge und Challenges sehen nur easy/normal/hard (Kampagne nach Seite: 1–3 leicht, 4–7 mittel,
-- 8–10 schwer). Kampagnen-Wiederholungen ohne mehr Sterne zählen nur für die Bestenliste (rewarded = false) und für die
-- Challenges von Starweaver (ownChallenges), sonst wären diese mit allen Sternen nicht mehr zu schaffen.
-- Den Kampagnenfortschritt (Sterne, Freischaltung, Bestwert) schreibt SW_Engine.ApplyBooking innerhalb der Buchung
-- (ownsSettings + apply): Scheitert die Buchung, wird alles zurückgespielt und das Ergebnis bleibt offen.

local ArcadiaNexus = _G.ArcadiaNexus

local CHAOS = { easy = "EASY", normal = "NORMAL", hard = "HARD" }
local STATS = { "solved", "totalStars", "clearedLevel", "perfectLevels", "constellations", "threeStars", "chaosMedium",
    "chaosHard" }

local function int(n, lo, hi)
    return type(n) == "number" and n == math.floor(n) and n >= (lo or 0) and n <= (hi or 2147483647)
end

--- Kampagnenseite → Belohnungsstufe.
local function CampaignReward(level)
    if level <= 30 then return "easy" end
    if level <= 70 then return "normal" end
    return "hard"
end

local function ValidCampaign(data, sw, st)
    local Levels, Logic = ArcadiaNexus.SW_Levels, ArcadiaNexus.SW_Logic
    if data.difficulty ~= "campaign" or not int(sw.level, 1, Levels.COUNT) or not int(sw.slot, 1, 3)
        or type(sw.saveId) ~= "string" then return false end
    local lv = Levels.Get(sw.level)
    if sw.par ~= lv.par or data.moves < lv.lb or sw.stars ~= Logic.Stars(data.moves, lv.par) then return false end
    local count = Levels.COUNT
    return st.totalStars <= count * 3 and int(st.clearedLevel, sw.level, count) and st.perfectLevels <= st.clearedLevel
        and st.constellations <= 10 and st.chaosMedium == 0 and st.chaosHard == 0
        and (st.threeStars == 0 or sw.stars == 3)
end

local function ValidChaos(data, sw, st)
    local tier = CHAOS[data.difficulty]
    if not tier or sw.tier ~= tier or not int(sw.seed, 1, 2147483646) then return false end
    -- Das Rätsel aus Seed und Stufe nachbauen: Knotenzahl und Untergrenze müssen passen.
    local lv = ArcadiaNexus.SW_Logic.ChaosLevel(sw.seed, tier)
    if not lv or lv.n ~= sw.n or data.moves < lv.lb then return false end
    return st.chaosMedium == (tier ~= "EASY" and 1 or 0) and st.chaosHard == (tier == "HARD" and 1 or 0)
        and st.totalStars == 0 and st.threeStars == 0
end

ArcadiaNexus.LocalResults:RegisterContract("STARWEAVER", {
    outcomes = { WIN = true },
    difficulty = function(data) return data.difficulty == "campaign" or CHAOS[data.difficulty] ~= nil end,
    validate = function(data, old)
        local sw, st = data.sw, data.stats
        if data.ruleVersion ~= 1 or data.result ~= "WIN" or data.score ~= 0 or type(sw) ~= "table"
            or type(st) ~= "table" or not int(data.moves, 1) or type(sw.rewarded) ~= "boolean" then
            return false
        end
        for _, key in ipairs(STATS) do if not int(st[key]) then return false end end
        if st.solved ~= 1 then return false end
        -- Seit PLAN_HUB_FEINSCHLIFF Schritt 7; offene Ergebnisse von vorher haben das Feld nicht.
        if st.threeStarSolves ~= nil
            and st.threeStarSolves ~= (sw.mode == "CAMPAIGN" and sw.stars == 3 and 1 or 0) then return false end
        local ok
        if sw.mode == "CAMPAIGN" then ok = ValidCampaign(data, sw, st)
        elseif sw.mode == "CHAOS" then ok = ValidChaos(data, sw, st) and sw.rewarded == true
        else ok = false end
        if not ok then return false end
        -- Nachbuchung desselben Laufs: dieselben Züge.
        if old and old.moves ~= data.moves then return false end
        return true
    end,
    rewarded = function(data) return data.sw.rewarded == true end,
    ownChallenges = function() return true end,
    receipt = { "moves" },
    ownsSettings = true,
    apply = function(work, old)
        if old then return end -- Fortschritt nur bei der ersten Buchung eines Laufs
        ArcadiaNexus.SW_Engine.ApplyBooking(work)
    end,
    rewardDifficulty = function(work)
        if work.difficulty == "campaign" then return CampaignReward(work.sw.level) end
        return work.difficulty
    end,
    score = {
        -- Höchstes gelöstes Kampagnenlevel als bestLevel; Chaos hat keines.
        level = function(data, stats) return data.difficulty == "campaign" and stats.clearedLevel or nil end,
    },
})

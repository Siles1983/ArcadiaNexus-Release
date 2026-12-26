local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/Results.lua
-- Ergebnisvertrag von „Arbeit, Arbeit!“ (02 §5): eine Schicht = ein Ergebnis auf „normal“. WIN = neuer persönlicher
-- Meilenstein, DRAW = fleißige Schicht, STATS = Schicht ohne XP (E-WW21). Keine Highscore-Liste (E-WW22): Summen über
-- score.aggregate, Stände (Lebenszeit, Ertrag, Ausbau) als customStats-Maximum.

local SUMS = { wwSeconds = "seconds", wwStrikes = "strikes", wwWorkpieces = "workpieces", wwRush = "rush",
    wwBuys = "buys", wwMilestones = "milestones", wwRecords = "records", wwEarned = "earned" }
-- Alle Werte, die gebucht werden: Zahlen (endlich, nicht negativ) und davon die Zähler (ganzzahlig).
local FIELDS = { "seconds", "actions", "sessions", "strikes", "workpieces", "rush", "buys", "milestones", "records",
    "earned", "lifetime", "bestRate", "stage", "rank", "stars", "maxLevel" }
local INTS = { "seconds", "actions", "sessions", "strikes", "workpieces", "rush", "buys", "milestones", "records",
    "stage", "rank", "stars", "maxLevel" }

local function Num(v) return type(v) == "number" and v == v and v >= 0 and v < math.huge end

--- Plausibilität einer Schicht (Audit A-07/A-08). Die Grenzen folgen dem Modell der Engine:
--- Schläge: 12/s angerechnete Zeit plus ein voller Eimer je Öffnung (`sessions`); der Bericht nennt volle Sekunden, die
--- Schläge der angebrochenen Sekunde zählen mit (Audit 1.3.0, N-053); Werkstück frühestens nach
--- 30 Schlägen (+1 aus dem Vorlauf); Eilauftrag nur nach einem Kurier (frühestens alle COURIER_FIRST s);
--- Aktionen = Schläge + Eilaufträge + Kaufaktionen, also mindestens Schläge + Eilaufträge und mindestens die Schwelle.
local function ValidShift(data)
    local s = data.stats
    local D = ArcadiaNexus.WW_Data
    if type(s) ~= "table" or data.ruleVersion ~= D.RULE_VERSION or type(data.runId) ~= "string" then return false end
    for _, k in ipairs(FIELDS) do if not Num(s[k]) then return false end end
    for _, k in ipairs(INTS) do if s[k] ~= math.floor(s[k]) then return false end end
    if s.seconds > D.SHIFT_MAX_SECONDS or s.seconds < D.SHIFT_MIN_SECONDS then return false end
    if s.actions < D.SHIFT_MIN_ACTIONS or s.actions < s.strikes + s.rush or s.sessions < 1 then return false end
    if s.strikes > D.STRIKE_RATE * (s.seconds + 1) + D.STRIKE_BURST * s.sessions then return false end
    if s.workpieces > s.strikes / 30 + 1 then return false end
    if s.rush > s.seconds / D.COURIER_FIRST + 1 then return false end
    if s.records > s.milestones or s.stage < 1 or s.stage > #D.STAGES or s.rank > #D.RANKS - 1
        or s.stars > D.MAX_STARS or s.maxLevel > D.MAX_LEVEL then return false end
    if s.earned > s.lifetime + 1e-6 * s.lifetime + 1 then return false end
    local want = (s.records >= 1) and "WIN"
        or ((s.seconds >= 300 and s.strikes >= 150) and "DRAW" or "STATS")
    return data.result == want and data.score == 0
end

ArcadiaNexus.LocalResults:RegisterContract("WORKWORK", {
    outcomes = { WIN = true, DRAW = true, STATS = true },
    difficulty = function(data) return data.difficulty == "normal" end,
    -- Wiederholung: nur genau derselbe Bericht (alle Werte gleich dem Beleg), sonst könnten Rekordfelder wandern (A-08).
    validate = function(data, old)
        if not ValidShift(data) then return false end
        if old then
            local ps = old.personalStats
            if type(ps) ~= "table" then return false end
            for _, k in ipairs(FIELDS) do
                if ps[k] ~= data.stats[k] then return false end
            end
        end
        return true
    end,
    receipt = { "ruleVersion" },
    personalStats = true,
    score = {
        aggregate = function(entry, data)
            if data.recordPlayed == false or data.localReplay or type(data.stats) ~= "table" then return end
            for field, stat in pairs(SUMS) do entry[field] = (entry[field] or 0) + (data.stats[stat] or 0) end
        end,
    },
})

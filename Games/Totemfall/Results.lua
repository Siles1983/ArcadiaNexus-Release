local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Totemfall/Results.lua
-- Ergebnisvertrag (GDD §6). Ein Schlüssel „campaign“; Siege und Niederlagen ab der halben Wellenzahl (Engine:_Finish).
-- Siege ohne mehr Sterne geben keine Belohnung (rewarded = false): Sie zählen in den Summen der Bestenliste und für die
-- Challenges von Totemfall (ownChallenges), sonst wären diese mit allen Sternen nicht mehr zu schaffen.
-- Den Kampagnenfortschritt schreibt TF_Engine.ApplyBooking innerhalb der Buchung: Scheitert sie, wird alles zurückgespielt.

local TOTALS = { kills = "tfKills", eruptions = "tfEruptions", chains = "tfChains" }

local function Int(v, lo, hi) return type(v) == "number" and v == math.floor(v) and v >= lo and v <= hi end

ArcadiaNexus.LocalResults:RegisterContract("TOTEMFALL", {
    difficulty = function(data) return data.difficulty == "campaign" end,
    validate = function(data)
        local D, tf, st = ArcadiaNexus.TF_Levels, data.tf, data.stats
        if data.ruleVersion ~= 1 or data.score ~= 0 or not ArcadiaNexus.TF_Logic.ValidResult(data) then return false end
        if type(tf.rewarded) ~= "boolean" or not ArcadiaNexus.TF_Settings.ValidSlot(tf.slot) or type(tf.saveId) ~= "string" then return false end
        local won = data.result == "WIN"
        local three = tf.stars == 3 and 1 or 0
        -- Offene Ergebnisse von vor PLAN_HUB_FEINSCHLIFF Schritt 7 haben in Kapitel 1 noch threeStars = 0.
        local threeMin = tf.level > D.PER_CHAPTER and three or 0
        return Int(st.totalStars, tf.stars, D.COUNT * 3) and Int(st.clearedLevel, won and tf.level or 0, D.COUNT)
            and Int(st.cleanLevels, tf.portal == 0 and 1 or 0, st.clearedLevel) and st.cleared == (won and 1 or 0)
            and Int(st.threeStars, threeMin, three) and (won or tf.rewarded)
    end,
    rewarded = function(data) return data.tf.rewarded end,
    ownChallenges = function() return true end,
    ownsSettings = true,
    apply = function(work, old)
        if not old then ArcadiaNexus.TF_Engine.ApplyBooking(work) end
    end,
    --- Belohnungsstufe nach Level: 1–4 leicht, 5–8 mittel, 9–12 schwer.
    rewardDifficulty = function(work)
        return work.tf.level <= 4 and "easy" or work.tf.level <= 8 and "normal" or "hard"
    end,
    score = {
        aggregate = function(entry, data)
            if data.localReplay then return end
            for stat, field in pairs(TOTALS) do entry[field] = (entry[field] or 0) + data.stats[stat] end
        end,
        level = function(_, stats) return stats.clearedLevel end,
    },
})

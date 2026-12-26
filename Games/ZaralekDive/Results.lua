local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ZaralekDive/Results.lua
-- Ergebnisvertrag von Zaralek Dive (GDD §7). Jeder Flug endet mit LOSS auf „normal“; die Plausibilität prüft
-- ZD_Logic.ValidResult. Flüge unter 300 m zählen nur für die Bestenliste (E-ZD6).

local SUMS = { zdMeters = "meters", zdCrystals = "crystals", zdSeconds = "seconds" }

ArcadiaNexus.LocalResults:RegisterContract("ZARALEKDIVE", {
    outcomes = { LOSS = true },
    difficulty = function(data) return data.difficulty == "normal" end,
    validate = function(data, old)
        -- Erst beim Prüfen nachschlagen: Werkzeuge laden Ergebnisverträge auch ohne die Spiellogik.
        if not ArcadiaNexus.ZD_Logic.ValidResult(data) then return false end
        if old then
            local ps = old.personalStats or {}
            if old.score ~= data.score then return false end
            for _, stat in ipairs({ "meters", "crystals", "dive", "seconds" }) do
                if ps[stat] ~= data.stats[stat] then return false end
            end
        end
        return true
    end,
    rewarded = function(data) return data.stats.meters >= ArcadiaNexus.ZD_Logic.MIN_REWARD_M end,
    receipt = { "ruleVersion" },
    personalStats = true,
    score = {
        runs = true,
        aggregate = function(entry, data)
            if data.recordPlayed == false or type(data.stats) ~= "table" then return end
            for field, stat in pairs(SUMS) do entry[field] = (entry[field] or 0) + (data.stats[stat] or 0) end
        end,
    },
})

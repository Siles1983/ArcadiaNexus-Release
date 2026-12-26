local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Results.lua
-- Ergebnisvertrag von „Gallywix - Fistful of Fortune“ (02 §6, E-GS6): eine Partie = ein Lauf. STATS-Zwischenstände
-- nach jeder Runde (Werte kumuliert seit Partiebeginn, monoton), belohnt wird erst der Abschluss (WIN/LOSS/DRAW nach
-- Netto). Bestenliste je Einsatz (bet25 … bet200), XP und Challenges unabhängig vom Einsatz auf „normal“.
-- Summen für Erfolge und Statistik laufen über Deltas (progressWork → score.aggregate), Maxima über customStats.

local A = _G.ArcadiaNexus

-- Summenfelder des Bestenlisten-Eintrags ← Zähler in data.stats
local SUMS = { gwsRounds = "rounds", gwsStrikeOk = "strikeOk", gwsBusts = "busts", gwsJackpots = "jackpots",
    gwsJackpotLost = "jackpotLost", gwsX5 = "x5Wins", gwsBonusDyn = "bonusDyn", gwsBonusVault = "bonusVault",
    gwsBonusFree = "bonusFree", gwsFreeSpins = "freeSpins" }
local BET_KEY = { bet25 = true, bet50 = true, bet100 = true, bet200 = true }

A.LocalResults:RegisterContract("GALLYWIXSLOTS", {
    outcomes = { WIN = true, LOSS = true, DRAW = true, STATS = true },
    progress = true,
    difficulty = function(data) return BET_KEY[data.difficulty] == true end,
    validate = function(data, old)
        return A.GWS_Logic.ValidResult(data, old) and data.ruleVersion == A.GWS_Data.RULE_VERSION
    end,
    -- Deltas gegenüber dem letzten Beleg desselben Laufs: jede Runde zählt in den Summen genau einmal.
    progressWork = function(work, data, old)
        local prev = old and old.stats or {}
        local d = {}
        for _, stat in pairs(SUMS) do d[stat] = math.max(0, (data.stats[stat] or 0) - (prev[stat] or 0)) end
        work.gwsDelta = d
    end,
    onProgress = function(work) A.AchievementManager:HandleProgress(work) end,
    rewardDifficulty = function() return "normal" end,
    -- Der Beleg führt den letzten Stand mit (Monotonie-Prüfung der nächsten Buchung, Wiederaufnahme).
    extendReceipt = function(receipt, data)
        receipt.result, receipt.score, receipt.closed = data.result, data.score, data.closed == true
        receipt.runId, receipt.bet, receipt.ruleVersion = data.runId, data.bet, data.ruleVersion
        receipt.startCapital, receipt.finalCapital, receipt.round = data.startCapital, data.finalCapital, data.round
        local st = {}
        for k, v in pairs(data.stats) do st[k] = v end
        receipt.stats = st
    end,
    score = {
        runs = true,
        aggregate = function(entry, data)
            local d = data.gwsDelta
            if type(d) ~= "table" then return end
            for field, stat in pairs(SUMS) do entry[field] = (entry[field] or 0) + (d[stat] or 0) end
        end,
    },
})

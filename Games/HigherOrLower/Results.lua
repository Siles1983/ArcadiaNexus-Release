--[[
    ArcadiaNexus – Games/HigherOrLower/Results.lua
    Ergebnisvertrag von Higher or Lower für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren HIGHERORLOWER-Zweigen von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local REASONS = { LOSS = true, CASHOUT = true, DECK_EMPTY = true }

local function units(n) return type(n) == "number" and n == math.floor(n) and n >= 0 and n <= 2147483647 end

ArcadiaNexus.LocalResults:RegisterContract("HIGHERORLOWER", {
    outcomes = { WIN = true, LOSS = true, DRAW = true },
    difficulty = function(data)
        return data.difficulty == ArcadiaNexus.HOL_Logic.DIFFICULTY
    end,
    validate = function(data, old)
        if data.score ~= 0 or type(data.tableId) ~= "string" or not units(data.roundNo) or data.roundNo < 1
            or not units(data.finalChips2) or not units(data.startChips2) or not units(data.stake2)
            or data.stake2 < 50 or data.stake2 % 50 ~= 0 or not units(data.return2)
            or not units(data.roundBest) or data.roundBest > 53 or type(data.net2) ~= "number"
            or data.net2 ~= data.return2 - data.stake2 or data.finalChips2 ~= data.startChips2 + data.net2
            or type(data.stats) ~= "table" or data.stats.finalChips ~= data.finalChips2 / 2 or data.stats.maxStreak ~= data.roundBest
            or not REASONS[data.reason]
            or data.stats.cashouts ~= (data.reason ~= "LOSS" and data.roundBest > 0 and 1 or 0)
            or data.result ~= (data.net2 > 0 and "WIN" or data.net2 < 0 and "LOSS" or "DRAW") then return false end
        local expected = data.reason == "LOSS" and 0
            or (data.roundBest > 0 and ArcadiaNexus.HOL_Logic:CalcCashOut(data.stake2, data.roundBest) or data.stake2)
        if data.return2 ~= expected or data.reason == "CASHOUT" and data.roundBest == 0 then return false end
        if old and (old.finalChips2 ~= data.finalChips2 or old.net2 ~= data.net2 or old.tableId ~= data.tableId
            or old.roundNo ~= data.roundNo or old.roundBest ~= data.roundBest or old.stake2 ~= data.stake2
            or old.return2 ~= data.return2 or old.startChips2 ~= data.startChips2 or old.reason ~= data.reason) then return false end
        return true
    end,
    receipt = { "tableId", "roundNo", "finalChips2", "net2", "roundBest", "reason", "stake2", "return2", "startChips2" },
    -- Alte Auszahlungs-Schlüssel (heute standard); Punkte dort verfallen, Zähler bleiben.
    -- Der Joker-Modus ist entfernt (GDD §7): seine Werte gehen in standard auf.
    score = { oldScoreKeys = { "easy", "normal", "hard", "default" }, mergeKeys = { joker = "standard" } },
})

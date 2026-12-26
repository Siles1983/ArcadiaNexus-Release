--[[
    ArcadiaNexus – Games/Blackjack/Results.lua
    Ergebnisvertrag von Blackjack für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren BLACKJACK-Zweigen von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STANDARD = { easy = true, normal = true, hard = true }
local CHIP_FIELDS = { "tableId", "roundNo", "finalChips2", "net2", "stake2", "return2", "startChips2" }

local function units(n) return type(n) == "number" and n == math.floor(n) and n >= 0 and n <= 2147483647 end

ArcadiaNexus.LocalResults:RegisterContract("BLACKJACK", {
    outcomes = { WIN = true, LOSS = true, DRAW = true },
    -- Früher: easy/normal/hard oder "table"; gebucht wird nur "table" (validate).
    difficulty = function(data) return STANDARD[data.difficulty] or data.difficulty == "table" end,
    validate = function(data, old)
        if data.difficulty ~= "table" or data.score ~= 0 or type(data.tableId) ~= "string"
            or not units(data.roundNo) or data.roundNo < 1 or not units(data.finalChips2)
            or not units(data.startChips2) or not units(data.stake2) or not units(data.return2)
            or type(data.net2) ~= "number" or data.net2 ~= data.return2 - data.stake2
            or data.finalChips2 ~= data.startChips2 + data.net2 or not data.stats
            or data.stats.finalChips ~= data.finalChips2 / 2 or not units(data.stats.blackjacks) or data.stats.blackjacks > 1
            or data.result ~= (data.net2 > 0 and "WIN" or data.net2 < 0 and "LOSS" or "DRAW") then return false end
        if old and (old.finalChips2 ~= data.finalChips2 or old.net2 ~= data.net2 or old.tableId ~= data.tableId
            or old.roundNo ~= data.roundNo or old.blackjacks ~= data.stats.blackjacks
            or old.stake2 ~= data.stake2 or old.return2 ~= data.return2 or old.startChips2 ~= data.startChips2) then return false end
        return true
    end,
    receipt = CHIP_FIELDS,
    extendReceipt = function(receipt, data, _, old)
        if not old then receipt.blackjacks = data.stats.blackjacks end
    end,
    -- Alte Sitzungs-Schlüssel (heute "table"); Punkte dort verfallen, Zähler bleiben.
    score = { oldScoreKeys = { "easy", "normal", "hard", "default" } },
})

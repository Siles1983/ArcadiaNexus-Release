--[[
    ArcadiaNexus – Games/Nonogram/Results.lua
    Ergebnisvertrag von Nonogram für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren NONOGRAM-Zweigen von LocalResults:Process.
    Prüfung und eigene Buchung liegen in NON_Settings; der Beleg merkt sich XP, Gold und Rekorde.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STANDARD = { easy = true, normal = true, hard = true }

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

ArcadiaNexus.LocalResults:RegisterContract("NONOGRAM", {
    ownsSettings = true,
    difficulty = function(data)
        local d = data.difficulty
        return STANDARD[d] or type(d) == "string" and d:match("^v2_") ~= nil
    end,
    validate = function(data, old) return ArcadiaNexus.NON_Settings:ValidateResult(data, old) and true or false end,
    apply = function(work, old) if not old then ArcadiaNexus.NON_Settings:ApplyResult(work) end end,
    -- Belohnung nach der Rätsel-Schwierigkeit aus den Statistiken.
    rewardDifficulty = function(work) return work.stats.difficulty end,
    extendReceipt = function(receipt, data, work, old, ctx)
        receipt.nonFacts = Copy(data)
        if not old then
            receipt.nonXP = ctx.xpGained(); receipt.nonGold = ctx.goldGained()
            receipt.nonTimeRecord = work.newTimeRecord; receipt.nonHighscore = work.newHighscore
        end
    end,
    readback = function(data, receipt)
        data.newHighscore, data.newTimeRecord = receipt.nonHighscore, receipt.nonTimeRecord
        data.awardedXP, data.awardedGold = receipt.nonXP, receipt.nonGold
    end,
    -- Alte Schlüssel ohne Modus (heute v2_<modus>_<stufe>); Punkte dort verfallen, Zähler bleiben.
    score = { oldScoreKeys = { "easy", "normal", "hard" } },
})

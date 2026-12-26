--[[
    ArcadiaNexus – Games/ShadowsConquest/Results.lua
    Ergebnisvertrag von Shadows Conquest für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren SHADOWSCONQUEST-Zweigen von LocalResults:Process.
    Prüfung und eigene Buchung liegen in SC_Settings; der Beleg merkt sich XP, Gold und Bewertung.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STANDARD = { easy = true, normal = true, hard = true }

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

ArcadiaNexus.LocalResults:RegisterContract("SHADOWSCONQUEST", {
    ownsSettings = true,
    difficulty = function(data)
        local d = data.difficulty
        return STANDARD[d] or type(d) == "string" and d:match("^v2_") ~= nil
    end,
    validate = function(data, old) return ArcadiaNexus.SC_Settings:ValidateResult(data, old) and true or false end,
    apply = function(work, old) if not old then ArcadiaNexus.SC_Settings:ApplyResult(work) end end,
    -- Belohnung nach der Kampagnen-Schwierigkeit aus den Statistiken.
    rewardDifficulty = function(work) return work.stats.difficulty end,
    extendReceipt = function(receipt, data, work, old, ctx)
        receipt.scFacts = Copy(data)
        if not old then
            receipt.scXP = ctx.xpGained(); receipt.scGold = ctx.goldGained()
            receipt.scRating = { bestStars = work.bestStars, starsImproved = work.starsImproved,
                starsGained = work.starsGained, newMoveRecord = work.newMoveRecord,
                campaignCompleted = work.campaignCompleted, newHighscore = work.newHighscore }
        end
    end,
    readback = function(data, receipt)
        data.awardedXP, data.awardedGold = receipt.scXP, receipt.scGold
        for k, v in pairs(receipt.scRating) do data[k] = v end
    end,
    -- Alte Schlüssel ohne Modus (heute v2_<modus>_<stufe>); Punkte dort verfallen, Zähler bleiben.
    score = { oldScoreKeys = { "easy", "normal", "hard" } },
})

--[[
    ArcadiaNexus – Games/SlidingPuzzle/Results.lua
    Ergebnisvertrag von Mosaic of Azeroth (MOSAICOFAZEROTH) für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren MOSAICOFAZEROTH-Zweigen von LocalResults:Process.
    Prüfung und eigene Buchung liegen in SLP_Settings; der Beleg merkt sich XP, Gold und Rekorde.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STANDARD = { easy = true, normal = true, hard = true }
local V2 = { v2_easy = true, v2_medium = true, v2_hard = true }

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

ArcadiaNexus.LocalResults:RegisterContract("MOSAICOFAZEROTH", {
    ownsSettings = true,
    difficulty = function(data) return STANDARD[data.difficulty] or V2[data.difficulty] == true end,
    validate = function(data, old) return ArcadiaNexus.SLP_Settings:ValidateResult(data, old) and true or false end,
    apply = function(work, old) if not old then ArcadiaNexus.SLP_Settings:ApplyResult(work) end end,
    -- Belohnung nach der Rätsel-Schwierigkeit aus den Statistiken.
    rewardDifficulty = function(work) return work.stats.difficulty end,
    extendReceipt = function(receipt, data, work, old, ctx)
        receipt.mosaicFacts = Copy(data)
        receipt.mosaicXP = old and old.mosaicXP or ctx.xpGained()
        receipt.mosaicGold = old and old.mosaicGold or ctx.goldGained()
        if not old then receipt.mosaicRecords = Copy(work.newMetricRecords) end
    end,
    readback = function(data, receipt)
        data.awardedXP, data.awardedGold = receipt.mosaicXP, receipt.mosaicGold
        data.newMetricRecords = Copy(receipt.mosaicRecords)
    end,
    -- Bucht mit skipHighscores (Züge/Zeit statt Punkte): jede Punkteliste ist Altbestand (Zähler bleiben).
    score = { oldScoreKeys = true },
})

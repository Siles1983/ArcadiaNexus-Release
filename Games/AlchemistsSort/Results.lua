--[[
    ArcadiaNexus – Games/AlchemistsSort/Results.lua
    Ergebnisvertrag von Alchemist's Sort für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren ALCHEMISTSSORT-Zweigen von LocalResults:Process.
    Prüfung und eigene Buchung (Sterne, Rekorde) liegen in ALS_Settings; der Beleg merkt sich
    XP, Gold und Bewertung, damit eine erneute Zustellung dieselben Werte zurückgibt.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

ArcadiaNexus.LocalResults:RegisterContract("ALCHEMISTSSORT", {
    ownsSettings = true,
    validate = function(data, old) return ArcadiaNexus.ALS_Settings:ValidateResult(data, old) and true or false end,
    apply = function(work, old) if not old then ArcadiaNexus.ALS_Settings:ApplyResult(work) end end,
    extendReceipt = function(receipt, data, work, old, ctx)
        receipt.alsFacts = Copy(data)
        receipt.alsXP = old and old.alsXP or ctx.xpGained()
        receipt.alsGold = old and old.alsGold or ctx.goldGained()
        if not old then
            receipt.alsRating = { bestStars = work.bestStars, starsImproved = work.starsImproved,
                starsGained = work.starsGained, newMetricRecords = Copy(work.newMetricRecords) }
        end
    end,
    readback = function(data, receipt)
        data.awardedXP, data.awardedGold = receipt.alsXP, receipt.alsGold
        local rating = receipt.alsRating
        data.bestStars, data.starsImproved, data.starsGained = rating.bestStars, rating.starsImproved, rating.starsGained
        data.newMetricRecords = Copy(rating.newMetricRecords)
    end,
    -- Bucht mit skipHighscores (Sterne/Züge/Zeit statt Punkte): jede Punkteliste ist Altbestand (Zähler bleiben).
    score = { oldScoreKeys = true },
})

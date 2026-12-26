--[[
    ArcadiaNexus – Games/Hangman/Results.lua
    Ergebnisvertrag von Hangman für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren HANGMAN-Zweigen von LocalResults:Process.
    Prüfung und eigene Buchung liegen in HGM_Settings; der Beleg merkt sich XP und Gold.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

ArcadiaNexus.LocalResults:RegisterContract("HANGMAN", {
    ownsSettings = true,
    validate = function(data, old) return ArcadiaNexus.HGM_Settings:ValidateResult(data, old) and true or false end,
    apply = function(work, old) if not old then ArcadiaNexus.HGM_Settings:ApplyResult(work) end end,
    extendReceipt = function(receipt, data, _, old, ctx)
        receipt.hgmFacts = Copy(data)
        if not old then receipt.hgmXP = ctx.xpGained(); receipt.hgmGold = ctx.goldGained() end
    end,
    readback = function(data, receipt)
        data.awardedXP, data.awardedGold = receipt.hgmXP, receipt.hgmGold
    end,
})

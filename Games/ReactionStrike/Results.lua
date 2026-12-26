--[[
    ArcadiaNexus – Games/ReactionStrike/Results.lua
    Ergebnisvertrag von Reaction Strike für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus dem früheren REACTIONSTRIKE-Zweig von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.LocalResults:RegisterContract("REACTIONSTRIKE", {
    -- Ergebnisse WIN/LOSS und Schwierigkeiten easy/normal/hard: Standard des Vertrags.
    -- Jeder Versuch ist ein eigenes Ergebnis: Treffer (WIN) oder Fehlstart/Fake angeklickt (LOSS).
    validate = function(data, old)
        local ms = data.reactionMs
        if data.ruleVersion ~= 2 or data.skipHighscores ~= true then return false end
        if data.result == "WIN" then
            if type(ms) ~= "number" or ms ~= math.floor(ms) or ms < 0 or ms > 2147483647
                or data.score ~= ArcadiaNexus.RS_Logic:CalcScore(ms, data.difficulty) or data.reason ~= "STRIKE" then return false end
        elseif ms ~= nil or data.score ~= 0 or data.reason ~= "EARLYCLICK" and data.reason ~= "FAKEOUT" then return false end
        if old and (old.reactionMs ~= ms or old.score ~= data.score or old.reason ~= data.reason) then return false end
        return true
    end,
    receipt = { "reactionMs", "reason" },
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        -- Bucht mit skipHighscores (Bestzeiten statt Punkte): jede Punkteliste ist Altbestand.
        oldScoreKeys = true,
        normalize = function(entry)
            if entry.ruleVersion == 2 then return end
            ArcadiaNexus.ScoreManager.DiscardHighscores(entry); entry.bestTimes = {}; entry.ruleVersion = 2
        end,
    },
})

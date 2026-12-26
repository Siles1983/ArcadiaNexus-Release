--[[
    ArcadiaNexus – Games/Backgammon/Results.lua
    Ergebnisvertrag von Backgammon (gegen KI) für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren BACKGAMMON-Zweigen von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.LocalResults:RegisterContract("BACKGAMMON", {
    -- Ergebnisse WIN/LOSS, Schwierigkeit easy/normal/hard: Standard des Vertrags.
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= 1 or data.score ~= 0 or type(st) ~= "table" or type(st.pointsWon) ~= "number"
            or st.pointsWon % 1 ~= 0 or st.pointsWon < 0 or st.pointsWon > 3
            or data.result == "WIN" and st.pointsWon < 1 or data.result == "LOSS" and st.pointsWon ~= 0
            or old and (old.score ~= data.score or old.personalStats.pointsWon ~= st.pointsWon) then return false end
        data.skipHighscores = true
        return true
    end,
    personalStats = true,
})

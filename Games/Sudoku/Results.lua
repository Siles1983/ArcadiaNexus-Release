--[[
    ArcadiaNexus – Games/Sudoku/Results.lua
    Ergebnisvertrag von Sudoku für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren SUDOKU-Zweigen von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.LocalResults:RegisterContract("SUDOKU", {
    -- Schwierigkeiten easy/normal/hard: Standard des Vertrags. Nur Siege werden gebucht.
    validate = function(data, old)
        if old and old.score ~= data.score then return false end
        if data.result ~= "WIN" or data.score ~= ArcadiaNexus.SDK_Logic:GetScore(data.difficulty) then return false end
        return true
    end,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
        normalize = function(entry)
            if entry.ruleVersion == 2 then return end
            ArcadiaNexus.ScoreManager.DiscardHighscores(entry); entry.ruleVersion = 2
        end,
    },
})

--[[
    ArcadiaNexus – Games/Minesweeper/Results.lua
    Ergebnisvertrag von Minesweeper für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus dem früheren MINESWEEPER-Zweig von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.LocalResults:RegisterContract("MINESWEEPER", {
    -- Ergebnisse WIN/LOSS und Schwierigkeiten easy/normal/hard: Standard des Vertrags.
    validate = function(data, old)
        if type(data.elapsedMs) ~= "number" or data.elapsedMs ~= math.floor(data.elapsedMs)
            or data.elapsedMs < 0 or data.elapsedMs > 2147483647 then return false end
        if old and (old.elapsedMs ~= data.elapsedMs or old.score ~= data.score) then return false end
        return true
    end,
    receipt = { "elapsedMs" },
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
        normalize = function(entry)
            if entry.ruleVersion == 2 then return end
            ArcadiaNexus.ScoreManager.DiscardHighscores(entry); entry.bestTimes = {}; entry.ruleVersion = 2
        end,
    },
})

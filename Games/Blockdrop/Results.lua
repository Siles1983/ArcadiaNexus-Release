--[[
    ArcadiaNexus – Games/Blockdrop/Results.lua
    Ergebnisvertrag von Blockdrop für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren BLOCKDROP-Zweigen von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.LocalResults:RegisterContract("BLOCKDROP", {
    -- Gebucht wird nur das Ende einer Partie (LOSS) auf „normal“.
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= 2 or data.result ~= "LOSS" or data.difficulty ~= "normal" or data.score % 1 ~= 0
            or type(st) ~= "table"
            or type(st.linesCleared) ~= "number" or st.linesCleared < 0 or st.linesCleared >= math.huge
            or st.linesCleared % 1 ~= 0 then return false end
        if old and (old.score ~= data.score or old.personalStats.linesCleared ~= st.linesCleared) then return false end
        return true
    end,
    personalStats = true,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
        normalize = function(entry)
            if entry.bagRuleVersion == 2 then return end
            entry.legacyBestLines = entry.customStats and entry.customStats.linesCleared or 0
            ArcadiaNexus.ScoreManager.DiscardHighscores(entry)
            if entry.customStats then entry.customStats.linesCleared = nil end
            entry.bagRuleVersion = 2
        end,
    },
})

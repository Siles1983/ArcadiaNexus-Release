--[[
    ArcadiaNexus – Games/Solitaire/Results.lua
    Ergebnisvertrag von Solitaire für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren SOLITAIRE-Zweigen von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STANDARD = { easy = true, normal = true, hard = true }

local function Integer(n)
    return type(n) == "number" and n == math.floor(n) and n >= 0 and n <= 2147483647
end

ArcadiaNexus.LocalResults:RegisterContract("SOLITAIRE", {
    -- Schwierigkeit = Spielmodus (draw1/draw3 ...); validate lässt nur Modi zu.
    difficulty = function(data)
        return STANDARD[data.difficulty] or ArcadiaNexus.SOL_Logic:IsMode(data.difficulty)
    end,
    validate = function(data, old)
        if not ArcadiaNexus.SOL_Logic:IsMode(data.difficulty) then return false end
        if not Integer(data.score) or not Integer(data.elapsedMs) or not Integer(data.undoUsed)
            or not Integer(data.wastePass) or data.wastePass < 1
            or data.skipHighscores ~= true or data.scoreVersion ~= 2
            or data.score > 745 or data.newScore ~= data.score then return false end
        if old and (old.score ~= data.score or old.elapsedMs ~= data.elapsedMs or old.undoUsed ~= data.undoUsed
            or old.wastePass ~= data.wastePass or old.scoreVersion ~= data.scoreVersion) then return false end
        return true
    end,
    receipt = { "elapsedMs", "scoreVersion", "undoUsed", "wastePass" },
    -- Bucht mit skipHighscores (Top 3 in winScores): die Liste highscores ist alte Wertung (Zähler bleiben).
    score = { oldScoreKeys = true },
})

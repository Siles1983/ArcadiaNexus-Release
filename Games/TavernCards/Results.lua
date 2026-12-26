--[[
    ArcadiaNexus – Games/TavernCards/Results.lua
    Ergebnisvertrag von Tavern Cards (Solo) für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren TAVERNCARDS-Zweigen von LocalResults:Process.
    MATCH-Ergebnisse (resultId) laufen weiter über GameResultProcessor:_ProcessMatch.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STANDARD = { easy = true, normal = true, hard = true }

ArcadiaNexus.LocalResults:RegisterContract("TAVERNCARDS", {
    -- Bestenlisten-Schlüssel "solo_<schwierigkeit>"; validate lässt nur diese zu.
    difficulty = function(data)
        local d = data.difficulty
        return STANDARD[d] or type(d) == "string" and d:match("^solo_") ~= nil
            and ArcadiaNexus.TC_Logic:IsDifficulty(d:sub(6))
    end,
    validate = function(data, old)
        if not ArcadiaNexus.TC_Logic:IsDifficulty(tostring(data.difficulty):sub(6)) or data.score ~= 0
            or type(data.stats) ~= "table" or data.gameMode ~= "single" and data.gameMode ~= "multi"
            or type(data.roundsPlayed) ~= "number" or data.roundsPlayed < 0
            or data.roundsPlayed ~= math.floor(data.roundsPlayed) then return false end
        for _, key in ipairs({ "unosCalled", "wild4Played", "unosMissed", "unosCaught" }) do
            local n = data.stats[key] or 0
            if type(n) ~= "number" or n < 0 or n ~= math.floor(n) or n > 2147483647
                or old and (old.personalStats[key] or 0) ~= n then return false end
        end
        if old and (old.roundsPlayed ~= data.roundsPlayed or old.gameMode ~= data.gameMode) then return false end
        return true
    end,
    -- Die W/L-Schlüssel ändern weder Spielschwierigkeit noch Belohnung.
    rewardDifficulty = function(work) return work.difficulty:sub(6) end,
    -- MATCH-Ergebnisse (GameResultProcessor) belohnen wie eine normale Partie.
    matchRewardDifficulty = "normal",
    receipt = { "roundsPlayed", "gameMode" },
    personalStats = true,
    -- Bucht mit skipHighscores: jede Punkteliste ist Altbestand (Zähler bleiben).
    score = { oldScoreKeys = true },
})

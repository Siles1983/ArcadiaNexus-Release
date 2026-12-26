--[[
    ArcadiaNexus – Games/TicTacToe/Results.lua
    Ergebnisvertrag von Tic Tac Toe (gegen KI) für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren TICTACTOE-Zweigen von LocalResults:Process.
    MATCH-Ergebnisse (resultId) laufen weiter über GameResultProcessor:_ProcessMatch.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STANDARD = { easy = true, normal = true, hard = true }
local WIN_SCORE = { easy = 100, normal = 150, hard = 200 }

ArcadiaNexus.LocalResults:RegisterContract("TICTACTOE", {
    outcomes = { WIN = true, LOSS = true, DRAW = true },
    -- Bestenlisten-Schlüssel "solo_<kombination>"; validate prüft ihn gegen die Konfiguration.
    difficulty = function(data)
        local d = data.difficulty
        return STANDARD[d] or type(d) == "string" and d:match("^solo_") ~= nil
    end,
    validate = function(data, old)
        local L = ArcadiaNexus.TicTacToeLogic
        local st = data.stats
        if type(st) ~= "table" then return false end
        local cfg = L.NormalizeConfig({ boardSize = st.boardSize, winLength = st.winLength, aiDifficulty = data.aiDifficulty })
        local expected = data.result == "WIN" and WIN_SCORE[data.aiDifficulty] or data.result == "DRAW" and 50 or 0
        if not cfg or data.difficulty ~= L.Variant(cfg) or data.ruleVersion ~= 2
            or data.skipHighscores ~= true or data.score ~= expected or st.vsHuman ~= 0
            or not L.IsInteger(st.moveCount) or st.moveCount < 1 or st.moveCount > st.boardSize ^ 2
            or not L.IsInteger(st.seriesStreak) or st.seriesStreak < 0
            or st.startedAs ~= 1 and st.startedAs ~= 2 or st.seriesWin ~= 0 and st.seriesWin ~= 1
            or st.seriesWin == 1 and data.result ~= "WIN" then return false end
        if old then
            if old.score ~= data.score then return false end
            for _, key in ipairs({ "boardSize", "winLength", "moveCount", "seriesStreak", "seriesWin", "startedAs", "vsHuman" }) do
                if old.personalStats[key] ~= st[key] then return false end
            end
        end
        return true
    end,
    -- Belohnung nach der KI-Stufe, nicht nach dem Varianten-Schlüssel.
    rewardDifficulty = function(work) return work.aiDifficulty end,
    -- MATCH-Ergebnisse (GameResultProcessor) belohnen wie eine normale Partie.
    matchRewardDifficulty = "normal",
    personalStats = true,
    -- Bucht mit skipHighscores: jede Punkteliste ist Altbestand (Zähler bleiben).
    score = { oldScoreKeys = true },
})

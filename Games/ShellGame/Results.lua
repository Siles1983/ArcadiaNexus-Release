--[[
    ArcadiaNexus – Games/ShellGame/Results.lua
    Ergebnisvertrag von Cup Shuffle (ShellGame) für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren SHELLGAME-Zweigen von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STANDARD = { easy = true, normal = true, hard = true }

ArcadiaNexus.LocalResults:RegisterContract("SHELLGAME", {
    -- Ergebnisse WIN/LOSS: Standard des Vertrags. Jede Runde ist ein Ergebnis ("round_<tisch>").
    difficulty = function(data)
        local d = data.difficulty
        return STANDARD[d] or type(d) == "string" and d:match("^round_") ~= nil
            and ArcadiaNexus.SHG_Logic:IsDifficulty(d:sub(7))
    end,
    validate = function(data, old, ctx)
        local L = ArcadiaNexus.SHG_Logic
        -- Regel 2: Auszahlung bis 1.3.0, für dort entschiedene und noch nicht gebuchte Runden. Regel 3: heute, mit Tischlimit.
        local rule = data.ruleVersion
        if rule ~= 2 and rule ~= L.RULE or data.score ~= 0 or not L:IsDifficulty(tostring(data.difficulty):sub(7))
            or type(data.tableId) ~= "string" or not ctx.GetSerial("SHELLGAME", data.tableId)
            or not L:IsUnits(data.roundNo) or data.roundNo < 1 or not L:IsUnits(data.finalChips2)
            or not L:IsUnits(data.startChips2) or not L:IsUnits(data.stake2) or data.stake2 < 50 or data.stake2 % 50 ~= 0
            or data.startChips2 < data.stake2 or not L:IsUnits(data.return2) or data.net2 ~= data.return2 - data.stake2
            or data.finalChips2 ~= data.startChips2 + data.net2 or type(data.stats) ~= "table"
            or data.stats.finalChips ~= data.finalChips2 / 2 or data.stats.roundsPlayed ~= 1
            or data.result ~= (data.net2 > 0 and "WIN" or "LOSS") or data.stats.roundsWon ~= (data.result == "WIN" and 1 or 0)
            or data.stats.roundsLost ~= (data.result == "LOSS" and 1 or 0)
            or data.reason ~= "GUESS" and data.reason ~= "ABORT" then return false end
        local expected = data.result == "WIN" and L:WinReturn2(data.stake2, data.difficulty:sub(7), rule) or 0
        if rule == L.RULE and (data.stake2 > L:Limit2(data.startChips2) or not L:IsUnits(data.stats.winStreak)
            or (data.stats.winStreak > 0) ~= (data.result == "WIN")) then return false end
        if data.return2 ~= expected or data.reason == "ABORT" and data.result ~= "LOSS" then return false end
        if old and (old.tableId ~= data.tableId or old.roundNo ~= data.roundNo or old.finalChips2 ~= data.finalChips2
            or old.startChips2 ~= data.startChips2 or old.stake2 ~= data.stake2 or old.return2 ~= data.return2
            or old.reason ~= data.reason) then return false end
        return true
    end,
    -- Belohnung nach der Tisch-Schwierigkeit, nicht nach dem Runden-Bucket.
    rewardDifficulty = function(work) return work.difficulty:sub(7) end,
    receipt = { "tableId", "roundNo", "finalChips2", "net2", "reason", "stake2", "return2", "startChips2" },
    -- Alte Sitzungs-Schlüssel (heute round_<stufe>); Punkte dort verfallen, Zähler bleiben.
    score = { oldScoreKeys = { "easy", "normal", "hard", "default" } },
})

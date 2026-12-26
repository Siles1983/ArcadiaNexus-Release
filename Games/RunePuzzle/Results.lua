local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/Results.lua
-- Ergebnisvertrag von Rune Puzzle (02 §5). Jede Partie endet mit LOSS auf „normal“ (E-RP3, wie Blockdrop); die
-- Plausibilität prüft RP_Logic:ValidResult. Summen für Erfolge und Bestenliste nur bei der ersten Buchung eines Laufs.

local SUMS = { rpPieces = "pieces", rpCells = "cells", rpLines = "lines", rpBoardClears = "boardClears",
    rpSeconds = "seconds" }

ArcadiaNexus.LocalResults:RegisterContract("RUNEPUZZLE", {
    outcomes = { LOSS = true },
    difficulty = function(data) return data.difficulty == "normal" end,
    validate = function(data, old)
        -- Erst beim Prüfen nachschlagen: Werkzeuge laden Ergebnisverträge auch ohne die Spiellogik.
        if not ArcadiaNexus.RP_Logic:ValidResult(data) then return false end
        if old then
            local ps = old.personalStats or {}
            if old.score ~= data.score or ps.lines ~= data.stats.lines or ps.pieces ~= data.stats.pieces then
                return false
            end
        end
        return true
    end,
    receipt = { "ruleVersion" },
    personalStats = true,
    score = {
        runs = true,
        zeroCounts = function() return true end,
        aggregate = function(entry, data)
            if data.recordPlayed == false or type(data.stats) ~= "table" then return end
            for field, stat in pairs(SUMS) do entry[field] = (entry[field] or 0) + (data.stats[stat] or 0) end
            entry.rpPoints = (entry.rpPoints or 0) + (data.score or 0)
        end,
    },
})

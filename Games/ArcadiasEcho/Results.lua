--[[
    ArcadiaNexus – Games/ArcadiasEcho/Results.lua
    Ergebnisvertrag von Arcadia's Echo für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus dem früheren ARCADIASECHO-Zweig von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local REASONS = { error = true, exit = true, hide = true, restart = true }

ArcadiaNexus.LocalResults:RegisterContract("ARCADIASECHO", {
    -- Schwierigkeiten easy/normal/hard: Standard des Vertrags.
    -- Jeder Lauf endet als LOSS (Fehler oder freiwilliges Beenden); Score = gemeisterte Symbole.
    validate = function(data, old)
        if data.result ~= "LOSS" or data.ruleVersion ~= 2 or data.score ~= math.floor(data.score)
            or type(data.stats) ~= "table" or data.stats.maxSequence ~= data.score
            or not REASONS[data.reason]
            or old and old.score ~= data.score then return false end
        return true
    end,
    -- Nur ein echter Fehler ist eine belohnte Niederlage. Freiwilliges Beenden (exit/hide/restart) trägt nur in die
    -- Bestenliste ein: keine XP, kein Spiele-Zähler, keine Challenges/Achievements (Siles 2026-11-14, gegen XP-Farmen).
    rewarded = function(data) return data.reason == "error" end,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
        normalize = function(entry)
            if entry.ruleVersion == 2 then return end
            ArcadiaNexus.ScoreManager.DiscardHighscores(entry); entry.ruleVersion = 2
            entry.customStats = entry.customStats or {}
            -- Das alte Maximum beschreibt eine begonnene Folge; gemeistert ist sie damit nicht.
            local old = entry.customStats.maxSequence
            if type(old) == "number" then
                entry.customStats.legacyMaxSequence = math.max(entry.customStats.legacyMaxSequence or 0, old)
                entry.customStats.maxSequence = nil
            end
        end,
    },
})

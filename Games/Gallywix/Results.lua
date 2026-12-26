--[[
    ArcadiaNexus – Games/Gallywix/Results.lua
    Ergebnisvertrag von Gallywix (Solo) für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren GALLYWIX-Zweigen von LocalResults:Process.
    MATCH-Ergebnisse (resultId) laufen weiter über GameResultProcessor:_ProcessMatch.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STANDARD = { easy = true, normal = true, hard = true }
local VARIANT = { default = true, gallywix = true }

ArcadiaNexus.LocalResults:RegisterContract("GALLYWIX", {
    outcomes = { WIN = true, LOSS = true, DRAW = true },
    -- Varianten default/gallywix; validate lässt nur diese zu.
    difficulty = function(data) return STANDARD[data.difficulty] or VARIANT[data.difficulty] == true end,
    validate = function(data, old)
        if data.ruleVersion ~= 1 or not VARIANT[data.difficulty] or data.score % 1 ~= 0
            or type(data.stats) ~= "table" then return false end
        if old and old.score ~= data.score then return false end
        for key, value in pairs(data.stats) do
            if type(value) ~= "number" or value < 0 or value % 1 ~= 0 or value > 2147483647
                or old and old.personalStats[key] ~= value then return false end
        end
        if type(data.stats.roundsSolved) ~= "number" or data.stats.roundsSolved > 3 then return false end
        return true
    end,
    personalStats = true,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
        -- Alte MATCH-Sammelvarianten (heute match_2p…); Punkte dort verfallen.
        oldScoreKeys = { "match", "match_gallywix" },
        -- Letzter Spielkontext (Kategorie, Sprache, Format, Startspieler) für die Bestenliste.
        aggregate = function(entry, data)
            if not data.localReplay then
                entry.lastContext = { category = data.category, locale = data.locale, format = data.difficulty,
                    firstStarter = data.firstStarter }
            end
        end,
    },
})

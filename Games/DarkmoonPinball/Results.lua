--[[
    ArcadiaNexus – Games/DarkmoonPinball/Results.lua
    Ergebnisvertrag von Darkmoon Pinball für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren DARKMOON_PINBALL-Zweigen von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local TABLES = { darkmoon_midway = true, darkmoon_carousel = true }
local STATS = { "maxCombo", "bumperHits", "ballSaves", "kickbacks", "tilts", "multiballs",
    "jackpots", "missionsDone", "distinctMissions", "extraBalls", "elapsed" }

local function integer(n) return type(n) == "number" and n >= 0 and n < math.huge and n % 1 == 0 end

ArcadiaNexus.LocalResults:RegisterContract("DARKMOON_PINBALL", {
    -- „Schwierigkeit“ ist der Tisch. Gebucht wird nur das Ende einer Partie (LOSS).
    difficulty = function(data) return TABLES[data.difficulty] == true end,
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= 2 or data.devRun or data.result ~= "LOSS" or not integer(data.score) or type(st) ~= "table" then return false end
        for _, key in ipairs(STATS) do
            if not integer(st[key]) or old and old.personalStats[key] ~= st[key] then return false end
        end
        if st.distinctMissions > 4 or st.distinctMissions > st.missionsDone or st.extraBalls > 1
            or old and old.score ~= data.score then return false end
        return true
    end,
    personalStats = true,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
    },
})

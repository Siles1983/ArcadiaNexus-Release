--[[
    ArcadiaNexus – Games/LudoOfAzeroth/Results.lua
    Ergebnisvertrag von Ludo of Azeroth (LOA) für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren LOA-Zweigen von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STANDARD = { easy = true, normal = true, hard = true }
local AI_COUNT = { ai_1 = true, ai_2 = true, ai_3 = true }

local function Int(v, a, b) return type(v) == "number" and v % 1 == 0 and v >= a and v <= b end

ArcadiaNexus.LocalResults:RegisterContract("LOA", {
    -- Bestenlisten-Schlüssel "ai_<anzahl>"; validate gleicht ihn mit stats.aiCount ab.
    difficulty = function(data) return STANDARD[data.difficulty] or AI_COUNT[data.difficulty] == true end,
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= 2 or data.score ~= 0 or type(st) ~= "table" or not Int(st.aiCount, 1, 3)
            or data.difficulty ~= "ai_" .. st.aiCount or not Int(st.humanColor, 1, 4) or not Int(st.startColor, 1, 4)
            or not Int(st.figuresHome, 0, 4) or (data.result == "WIN") ~= (st.figuresHome == 4) then return false end
        if old then
            for _, k in ipairs({ "aiCount", "humanColor", "startColor", "figuresHome" }) do
                if old.personalStats[k] ~= st[k] then return false end
            end
        end
        data.skipHighscores = true
        return true
    end,
    -- LOA lieferte nie eine Spielschwierigkeit: Belohnungsfaktor 1.0 bleibt.
    rewardDifficulty = function() return nil end,
    personalStats = true,
    -- Bucht mit skipHighscores: jede Punkteliste ist Altbestand (Zähler bleiben).
    score = { oldScoreKeys = true },
})

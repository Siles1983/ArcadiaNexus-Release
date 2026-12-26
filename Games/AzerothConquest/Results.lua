--[[
    ArcadiaNexus – Games/AzerothConquest/Results.lua
    Ergebnisvertrag von Azeroth Conquest für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren AZEROTHCONQUEST-Zweigen von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local WIN_SCORE = { easy = 100, normal = 150, hard = 200 }

local function Int(n) return type(n) == "number" and n % 1 == 0 and n >= 0 and n <= 100 end

-- Trefferquote mit Toleranz vergleichen: Aus der SavedVariable (offene Buchung, Beleg) kann eine Gleitkommazahl leicht
-- gerundet zurückkommen; ein exakter Vergleich ließ RetryPending dann dauerhaft scheitern (PLAN_AUDIT_2026-11-22, G-16).
local function SameRate(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 1e-6 end

ArcadiaNexus.LocalResults:RegisterContract("AZEROTHCONQUEST", {
    -- Ergebnisse WIN/LOSS, Schwierigkeit easy/normal/hard: Standard des Vertrags.
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= 1 or type(st) ~= "table" or not Int(st.shotsTotal) or st.shotsTotal < 1
            or not Int(st.misses) or not Int(st.hits) or st.hits ~= st.shotsTotal - st.misses or st.hits > 17
            or data.result == "WIN" and st.hits ~= 17
            or not SameRate(st.hitRate, st.hits / st.shotsTotal * 100)
            or data.score ~= (data.result == "WIN" and WIN_SCORE[data.difficulty] or 0) then return false end
        if old then
            if old.score ~= data.score then return false end
            for _, key in ipairs({ "shotsTotal", "misses", "hits" }) do
                if old.personalStats[key] ~= st[key] then return false end
            end
            if not SameRate(old.personalStats.hitRate, st.hitRate) then return false end
        end
        data.skipHighscores = true
        return true
    end,
    personalStats = true,
})

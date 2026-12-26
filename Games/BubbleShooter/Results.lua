--[[
    ArcadiaNexus – Games/BubbleShooter/Results.lua
    Ergebnisvertrag von Arcane Barrage (BubbleShooter) für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus den früheren BUBBLESHOOTER-Zweigen von LocalResults:Process.
    Bucht eigene Spieldaten (Sterne/Level) über BS_Settings:ApplyResult.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STANDARD = { easy = true, normal = true, hard = true }
local STAT_KEYS = { "shotsUsed", "maxCombo", "maxDrop", "powerUsed", "overchargeCount" }

local LAYOUT = 5      -- 100 Kampagnenlevel mit Formen; ältere Levelrekorde werden verworfen

local function Integer(n) return type(n) == "number" and n >= 0 and n <= 2147483647 and n == math.floor(n) end

ArcadiaNexus.LocalResults:RegisterContract("BUBBLESHOOTER", {
    ownsSettings = true,
    -- Schlüssel aus Spielmodus und KI-Stufe (BS_Logic.ScoreKey).
    difficulty = function(data)
        return STANDARD[data.difficulty] or type(data.difficulty) == "string"
            and data.difficulty == ArcadiaNexus.BS_Logic.ScoreKey(data.playMode, data.aiDifficulty)
    end,
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= ArcadiaNexus.BS_Settings.RULE_VERSION or data.playMode ~= "shot" and data.playMode ~= "endless" and data.playMode ~= "time"
            or data.difficulty ~= ArcadiaNexus.BS_Logic.ScoreKey(data.playMode, data.aiDifficulty)
            or data.aiDifficulty ~= "easy" and data.aiDifficulty ~= "normal" and data.aiDifficulty ~= "hard"
            or type(st) ~= "table" or not Integer(data.score) or not Integer(st.shotsUsed) or st.shotsUsed < 1
            or not Integer(st.maxCombo) or not Integer(st.maxDrop) or not Integer(st.powerUsed)
            or not Integer(st.overchargeCount) then return false end
        if data.playMode == "shot" and (not Integer(data.slot) or data.slot < 1 or data.slot > 3
            or not Integer(data.levelIndex) or data.levelIndex < 1 or data.levelIndex > 100
            or not Integer(data.stars) or data.result == "WIN" and (data.stars < 1 or data.stars > 3)) then return false end
        if data.result == "LOSS" and data.stars ~= 0 then return false end
        if old then
            if old.score ~= data.score or old.levelIndex ~= data.levelIndex or old.slot ~= data.slot
                or old.stars ~= data.stars then return false end
            for _, key in ipairs(STAT_KEYS) do
                if old.personalStats[key] ~= st[key] then return false end
            end
        end
        return true
    end,
    apply = function(work) ArcadiaNexus.BS_Settings:ApplyResult(work) end,
    -- Belohnung nach der KI-Stufe, nicht nach dem Modus-Schlüssel.
    rewardDifficulty = function(work) return work.aiDifficulty end,
    receipt = { "levelIndex", "slot", "stars" },
    personalStats = true,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
        normalize = function(entry, key)
            if type(key) == "string" and key:match("^shot_") and entry.campaignLayoutVersion ~= LAYOUT then
                ArcadiaNexus.ScoreManager.DiscardHighscores(entry)
                entry.campaignLayoutVersion = LAYOUT
                entry.completedLevels, entry.campaignStars = 0, 0
            end
        end,
        -- Kampagne (Schuss-Modus): Bestwerte pro Level und Sterne statt einer Highscore-Liste.
        aggregate = function(entry, data)
            if data.playMode ~= "shot" then return end
            if entry.campaignLayoutVersion ~= LAYOUT then
                ArcadiaNexus.ScoreManager.DiscardHighscores(entry)
                entry.campaignLayoutVersion = LAYOUT
            end
            entry.levelBests = entry.levelBests or {}; local version = data.ruleVersion
            entry.levelBests[version] = entry.levelBests[version] or {}
            local bests = entry.levelBests[version]
            if data.result == "WIN" then
                local previous = bests[data.levelIndex] or {}
                data.newHighscore = not data.localReplay and data.score > (previous.score or 0)
                previous.score = math.max(previous.score or 0, data.score)
                previous.shots = math.min(previous.shots or data.stats.shotsUsed, data.stats.shotsUsed)
                previous.stars = math.max(previous.stars or 0, data.stars)
                previous.maxCombo = math.max(previous.maxCombo or 1, data.stats.maxCombo)
                previous.maxDrop = math.max(previous.maxDrop or 0, data.stats.maxDrop)
                bests[data.levelIndex] = previous
            end
            entry.completedLevels, entry.campaignStars = 0, 0
            for _, best in pairs(bests) do
                entry.completedLevels = entry.completedLevels + 1; entry.campaignStars = entry.campaignStars + best.stars
            end
            data.skipHighscores = true
        end,
    },
})

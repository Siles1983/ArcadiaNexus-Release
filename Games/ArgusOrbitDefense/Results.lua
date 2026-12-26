--[[
    ArcadiaNexus – Games/ArgusOrbitDefense/Results.lua
    Ergebnisvertrag von Argus Orbit Defense für Core/LocalResults.lua (Phase 2.3, Fortschrittsspiel).
    Übernommen unverändert aus den früheren ARGUSORBDEFENSE-Zweigen von LocalResults:Process.
    STATS = Zwischenstand; belohnt wird erst der Abschluss. Bucht eigene Spieldaten (AOD_Settings:ApplyResult).
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STAT_KEYS = { "meteorsKilled", "huntersKilled", "clearedWave", "clearedLevel", "stagesCleared",
    "hardLevelsCleared", "bombLevelsCleared" }

ArcadiaNexus.LocalResults:RegisterContract("ARGUSORBDEFENSE", {
    outcomes = { WIN = true, LOSS = true, STATS = true },
    progress = true,
    ownsSettings = true,
    -- Schlüssel "<modus>_<ki-stufe>"; die Prüfung steckt vollständig in validate.
    difficulty = function() return true end,
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= 2 or data.gameMode ~= "levels" and data.gameMode ~= "endless"
            or not ArcadiaNexus.AOD_Logic.DIFFICULTY_DEFS[data.aiDifficulty]
            or data.difficulty ~= data.gameMode .. "_" .. data.aiDifficulty or type(st) ~= "table"
            or data.score % 1 ~= 0 or data.closed ~= (data.result ~= "STATS") then return false end
        for _, key in ipairs(STAT_KEYS) do
            local n = st[key]
            if type(n) ~= "number" or n < 0 or n == math.huge or n % 1 ~= 0
                or old and (n < old.personalStats[key] or old.closed and n ~= old.personalStats[key]) then return false end
        end
        if st.clearedLevel > 30 or st.hardLevelsCleared > st.stagesCleared or st.bombLevelsCleared > st.stagesCleared
            or data.gameMode == "levels" and st.clearedWave ~= 0
            or data.gameMode == "endless" and (st.clearedLevel ~= 0 or st.hardLevelsCleared ~= 0 or st.bombLevelsCleared ~= 0)
            or data.result == "WIN" and (data.gameMode ~= "levels" or st.clearedLevel ~= 30)
            or old and (data.score < old.score or old.closed and (not data.closed or data.score ~= old.score)) then return false end
        return true
    end,
    progressWork = function(work, data, old)
        local prev = old and old.personalStats or {}
        work.meteorDelta = data.stats.meteorsKilled - (prev.meteorsKilled or 0)
        work.hunterDelta = data.stats.huntersKilled - (prev.huntersKilled or 0)
        work.stagesDelta = data.stats.stagesCleared - (prev.stagesCleared or 0)
    end,
    apply = function(work) ArcadiaNexus.AOD_Settings:ApplyResult(work) end,
    onProgress = function(work) ArcadiaNexus.AchievementManager:HandleProgress(work) end,
    -- Belohnung nach der KI-Stufe, nicht nach dem Modus-Schlüssel.
    rewardDifficulty = function(work) return work.aiDifficulty end,
    extendReceipt = function(receipt, data, _, _, ctx)
        receipt.result, receipt.score, receipt.closed = data.result, data.score, data.closed
        receipt.personalStats = ctx.Copy(data.stats)
    end,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
        -- Alte gemischte Laufwertung ohne Modus; Punkte dort verfallen.
        oldScoreKeys = { "easy", "normal", "hard" },
        aggregate = function(entry, data)
            entry.clearedStages = (entry.clearedStages or 0) + (data.stagesDelta or 0)
        end,
        -- Bestes Level: im Stufenmodus das Level, im Endlosmodus die Welle.
        level = function(data, stats)
            return tonumber(data.gameMode == "levels" and stats.clearedLevel or stats.clearedWave)
                or tonumber(stats.levelReached) or tonumber(stats.waveReached) or tonumber(stats.level)
        end,
    },
})

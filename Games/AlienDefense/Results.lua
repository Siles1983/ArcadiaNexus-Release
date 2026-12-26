--[[
    ArcadiaNexus – Games/AlienDefense/Results.lua
    Ergebnisvertrag von Alien Defense für Core/LocalResults.lua (Phase 2.3, Fortschrittsspiel).
    Übernommen unverändert aus den früheren ALIENDEFENSE-Zweigen von LocalResults:Process.
    STATS = Zwischenstand (Wellenfortschritt); belohnt wird erst der Abschluss (WIN/LOSS).
]]

local ArcadiaNexus = _G.ArcadiaNexus

local function Integer(n) return type(n) == "number" and n >= 0 and n < math.huge and n == math.floor(n) end

ArcadiaNexus.LocalResults:RegisterContract("ALIENDEFENSE", {
    outcomes = { WIN = true, LOSS = true, STATS = true },
    progress = true,
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= 2 or not Integer(data.score) or type(st) ~= "table"
            or not Integer(st.clearedWave) or not Integer(st.wavesCleared) or not Integer(st.enemiesKilled)
            or data.result == "WIN" and st.clearedWave < 30
            or data.result == "LOSS" and (st.clearedWave >= 30 or data.closed ~= true)
            or old and (data.score < old.score or st.clearedWave < old.clearedWave
                or st.enemiesKilled < old.enemiesKilled
                or st.wavesCleared < old.wavesCleared
                or old.closed and (data.closed ~= true or data.score ~= old.score or st.clearedWave ~= old.clearedWave
                    or st.wavesCleared ~= old.wavesCleared or st.enemiesKilled ~= old.enemiesKilled)) then return false end
        return true
    end,
    progressWork = function(work, data, old)
        work.killDelta = data.stats.enemiesKilled - (old and old.enemiesKilled or 0)
        work.wavesDelta = data.stats.wavesCleared - (old and old.wavesCleared or 0)
    end,
    onProgress = function(work) ArcadiaNexus.AchievementManager:HandleProgress(work) end,
    -- Der Beleg führt den letzten Stand mit (auch bei Zwischenständen).
    extendReceipt = function(receipt, data)
        receipt.result, receipt.score = data.result, data.score
        receipt.clearedWave, receipt.enemiesKilled = data.stats.clearedWave, data.stats.enemiesKilled
        receipt.wavesCleared = data.stats.wavesCleared
        receipt.closed = data.closed == true
    end,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
        -- Alte Statistiken waren kumulative Wellen-Zustellungen, keine Läufe.
        normalize = function(entry)
            if entry.ruleVersion == 2 then return end
            -- Zähler bleiben gesichert, zählen aber nirgends mit (Wellen, keine Partien); Highscores nach alten Regeln nicht.
            local legacy = {}
            for k, v in pairs(entry) do
                if k ~= "highscores" and k ~= "highscoreRuns" then legacy[k] = v end
            end
            entry.legacyStats = legacy
            entry.legacyWaves = entry.wins or 0
            entry.legacyPlayed = entry.gamesPlayed or ((entry.wins or 0) + (entry.losses or 0))
            entry.legacyLosses = entry.losses or 0
            ArcadiaNexus.ScoreManager.DiscardHighscores(entry); entry.ruleVersion = 2
            entry.wins, entry.losses, entry.draws, entry.gamesPlayed = 0, 0, 0, 0
            entry.bestLevel, entry.clearedWaves, entry.customStats = 0, 0, {}
        end,
        aggregate = function(entry, data)
            entry.clearedWaves = (entry.clearedWaves or 0) + (data.wavesDelta or 0)
        end,
    },
})

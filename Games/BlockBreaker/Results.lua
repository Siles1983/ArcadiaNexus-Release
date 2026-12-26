--[[
    ArcadiaNexus – Games/BlockBreaker/Results.lua
    Ergebnisvertrag von BlockBreaker für Core/LocalResults.lua (Phase 2.3, Fortschrittsspiel).
    Übernommen unverändert aus den früheren BLOCKBREAKER-Zweigen von LocalResults:Process.
    STATS = Zwischenstand; belohnt wird erst der Abschluss.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local function Integer(n) return type(n) == "number" and n >= 0 and n < math.huge and n % 1 == 0 end

local RULES = 3     -- neues Feld und 100 neue Level (siebte Runde, docs/GDD/BlockBreaker/01_GDD.md §8)

--- Alte Wertung sichern und neu beginnen. Eine frühere Archivierung (Regelstand 2) wird addiert, nicht überschrieben.
local function Archive(entry)
    local wins, losses, played = entry.legacyWins or 0, entry.legacyLosses or 0, entry.legacyGamesPlayed or 0
    local best, custom = entry.legacyBestLevel or 0, entry.legacyCustomStats
    ArcadiaNexus.ScoreManager.ArchiveRun(entry)
    entry.legacyWins, entry.legacyLosses = entry.legacyWins + wins, entry.legacyLosses + losses
    entry.legacyGamesPlayed = entry.legacyGamesPlayed + played
    entry.legacyBestLevel = math.max(entry.legacyBestLevel, best)
    if type(custom) == "table" then
        local now = type(entry.legacyCustomStats) == "table" and entry.legacyCustomStats or {}
        for key, value in pairs(custom) do if now[key] == nil then now[key] = value end end
        entry.legacyCustomStats = now
    end
    entry.legacyClearedStages, entry.clearedStages = entry.clearedStages, nil
    entry.legacyLevelBests, entry.levelBests = entry.levelBests, nil
    entry.runRuleVersion = RULES
end

ArcadiaNexus.LocalResults:RegisterContract("BLOCKBREAKER", {
    outcomes = { WIN = true, LOSS = true, STATS = true },
    progress = true,
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= RULES or data.layoutVersion ~= RULES or not Integer(data.score) or type(st) ~= "table"
            or type(data.closed) ~= "boolean" then return false end
        for _, key in ipairs({ "levelReached", "maxCombo", "clearedLevel", "stagesCleared", "regularCleared" }) do
            if not Integer(st[key]) or old and (st[key] < old.personalStats[key]
                or old.closed and st[key] ~= old.personalStats[key]) then return false end
        end
        if st.levelReached < 1 or st.clearedLevel > st.levelReached or st.regularCleared > 100
            or st.regularCleared > st.stagesCleared
            or data.result == "WIN" and st.regularCleared ~= 100
            or data.result == "LOSS" and (st.regularCleared == 100 or not data.closed)
            or data.result == "STATS" and data.closed
            or old and (data.score < old.score or old.closed and (not data.closed or data.score ~= old.score)) then return false end
        local perf = data.levelPerformance
        if perf then
            if type(perf) ~= "table" or not Integer(perf.id) or perf.id < 1 or not Integer(perf.level) or perf.level < 1
                or perf.level > st.clearedLevel or not Integer(perf.score) or perf.score > data.score
                or not Integer(perf.elapsedMs) then return false end
            if old and old.levelPerformance then
                local previous = old.levelPerformance
                if perf.id < previous.id or perf.id == previous.id and (perf.score ~= previous.score
                    or perf.level ~= previous.level or perf.elapsedMs ~= previous.elapsedMs) then return false end
            end
        elseif old and old.levelPerformance then return false end
        return true
    end,
    progressWork = function(work, data, old)
        work.stagesDelta = data.stats.stagesCleared - (old and old.personalStats.stagesCleared or 0)
    end,
    onProgress = function(work) ArcadiaNexus.AchievementManager:HandleProgress(work) end,
    extendReceipt = function(receipt, data, _, _, ctx)
        receipt.result, receipt.score, receipt.closed = data.result, data.score, data.closed
        receipt.personalStats = ctx.Copy(data.stats); receipt.levelPerformance = ctx.Copy(data.levelPerformance)
    end,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
        normalize = function(entry)
            if entry.runRuleVersion ~= RULES then Archive(entry) end
        end,
        aggregate = function(entry, data)
            entry.clearedStages = (entry.clearedStages or 0) + (data.stagesDelta or 0)
            local perf = data.levelPerformance
            if perf and perf.level <= 100 then
                entry.levelBests = entry.levelBests or {}
                local previous = entry.levelBests[perf.level]
                if not previous or perf.score > previous.score
                    or perf.score == previous.score and perf.elapsedMs < previous.elapsedMs then
                    entry.levelBests[perf.level] = { score = perf.score, elapsedMs = perf.elapsedMs,
                        runId = data.runId, layoutVersion = RULES }
                end
            end
        end,
    },
})

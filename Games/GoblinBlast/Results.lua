--[[
    ArcadiaNexus – Games/GoblinBlast/Results.lua
    Ergebnisvertrag von Goblin Blast für Core/LocalResults.lua (Phase 2.3, Fortschrittsspiel).
    Übernommen unverändert aus den früheren GOBLINBLAST-Zweigen von LocalResults:Process.
    STATS = Zwischenstand; belohnt wird erst der Abschluss.
    Kampagne (mode = "campaign"): jeder Levelversuch ist ein eigener, sofort abgeschlossener Lauf. Er zählt nicht in die
    Rangliste des Endlos-Modus; dort stehen campaignWins/campaignLosses und je Schwierigkeit
    der beste Platz (campaignStars, campaignPoints). crates zählt gesprengte Kisten beider Modi (Erfolg GB_WALLS).
]]

local ArcadiaNexus = _G.ArcadiaNexus

local function Int(n) return type(n) == "number" and n >= 0 and n < math.huge and n % 1 == 0 end

local function IsCampaign(data) return data.mode == "campaign" end

local function ValidCampaign(data, old)
    local st = data.stats
    if data.ruleVersion ~= 2 or data.closed ~= true or data.result == "STATS" or not Int(data.score)
        or type(st) ~= "table" or data.levelPerformances ~= nil then return false end
    for _, key in ipairs({ "hall", "level", "stars", "timeMs", "hits", "crates", "enemies", "maxChain", "burned", "totalStars", "totalPoints" }) do
        if not Int(st[key]) then return false end
    end
    local win = data.result == "WIN"
    if st.hall < 1 or st.hall > 4 or math.ceil(st.level / 10) ~= st.hall or st.hits > 3
        or win ~= (st.stars > 0) or st.stars > 3 or st.stars == 3 and st.hits > 0 or st.burned > 1 or win and st.burned > 0
        or not win and st.burned == 0 and st.hits < 2
        or st.totalStars < st.stars or st.totalStars > 120 or win and st.totalPoints < data.score then return false end
    -- Ein Beleg ist endgültig: dieselbe runId darf nur unverändert noch einmal kommen.
    if old then
        if old.mode ~= "campaign" or old.score ~= data.score then return false end
        for key, value in pairs(st) do if old.personalStats[key] ~= value then return false end end
    end
    return true
end

ArcadiaNexus.LocalResults:RegisterContract("GOBLINBLAST", {
    outcomes = { WIN = true, LOSS = true, STATS = true },
    progress = true,
    validate = function(data, old)
        if IsCampaign(data) then return ValidCampaign(data, old) end
        if data.mode ~= nil or old and old.mode ~= nil then return false end
        local st = data.stats
        if data.ruleVersion ~= 2 or not Int(data.score) or type(st) ~= "table"
            or data.closed ~= (data.result ~= "STATS") or type(data.levelPerformances) ~= "table" then return false end
        for _, key in ipairs({ "walls", "enemies", "powerups", "maxChain", "levelReached", "clearedLevel", "stagesCleared" }) do
            if not Int(st[key]) or old and (st[key] < old.personalStats[key]
                or old.closed and st[key] ~= old.personalStats[key]) then return false end
        end
        if st.levelReached < 1 or st.levelReached > 12 or st.clearedLevel > st.levelReached or st.stagesCleared > st.clearedLevel
            or st.stagesCleared ~= st.clearedLevel
            or data.result == "STATS" and (st.clearedLevel ~= st.levelReached or st.clearedLevel >= 12)
            or data.result == "WIN" and st.clearedLevel ~= 12 or data.result == "LOSS" and st.clearedLevel >= 12
            or old and (data.score < old.score or old.closed and data.score ~= old.score) then return false end
        if #data.levelPerformances ~= st.stagesCleared then return false end
        for i = 1, st.stagesCleared do if type(data.levelPerformances[i]) ~= "table" then return false end end
        local earnedScore = 0
        for key, perf in pairs(data.levelPerformances) do
            if not Int(key) or key < 1 or key > st.stagesCleared or type(perf) ~= "table" or perf.id ~= key
                or not Int(perf.level) or perf.level < 1 or perf.level > st.clearedLevel
                or perf.level ~= st.clearedLevel - st.stagesCleared + key
                or not Int(perf.score) or perf.score > data.score or not Int(perf.elapsedMs) then return false end
            local prev = old and old.levelPerformances[key]
            if prev and (prev.level ~= perf.level or prev.score ~= perf.score or prev.elapsedMs ~= perf.elapsedMs) then return false end
            earnedScore = earnedScore + perf.score
        end
        if earnedScore > data.score or data.result ~= "LOSS" and earnedScore ~= data.score then return false end
        return true
    end,
    progressWork = function(work, data, old)
        if IsCampaign(data) then
            work.cratesDelta = old and 0 or data.stats.crates
            return
        end
        work.stagesDelta = data.stats.stagesCleared - (old and old.personalStats.stagesCleared or 0)
        work.cratesDelta = data.stats.walls - (old and old.personalStats.walls or 0)
    end,
    onProgress = function(work) ArcadiaNexus.AchievementManager:HandleProgress(work) end,
    extendReceipt = function(receipt, data, _, _, ctx)
        receipt.result, receipt.score, receipt.closed = data.result, data.score, data.closed
        receipt.mode = data.mode
        receipt.personalStats = ctx.Copy(data.stats); receipt.levelPerformances = ctx.Copy(data.levelPerformances)
    end,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
        normalize = function(entry)
            if entry.runRuleVersion == 2 then return end
            ArcadiaNexus.ScoreManager.ArchiveRun(entry); entry.runRuleVersion = 2
        end,
        played = function(entry, data)
            if not IsCampaign(data) then return false end
            local key = data.result == "WIN" and "campaignWins" or "campaignLosses"
            entry[key] = (entry[key] or 0) + 1
            entry.campaignStars = math.max(entry.campaignStars or 0, data.stats.totalStars)
            entry.campaignPoints = math.max(entry.campaignPoints or 0, data.stats.totalPoints)
            return true
        end,
        aggregate = function(entry, data)
            entry.crates = (entry.crates or 0) + (data.cratesDelta or 0)
            if IsCampaign(data) then return true end
            entry.clearedStages = (entry.clearedStages or 0) + (data.stagesDelta or 0)
            entry.levelBests = entry.levelBests or {}
            for _, perf in ipairs(data.levelPerformances) do
                local previous = entry.levelBests[perf.level]
                if not previous or perf.score > previous.score
                    or perf.score == previous.score and perf.elapsedMs < previous.elapsedMs then
                    entry.levelBests[perf.level] = { score = perf.score, elapsedMs = perf.elapsedMs,
                        runId = data.runId, ruleVersion = 2 }
                end
            end
        end,
        level = function(_, stats) return stats.clearedLevel end,
    },
})

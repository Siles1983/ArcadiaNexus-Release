--[[
    ArcadiaNexus – Games/Kegfall/Results.lua
    Ergebnisvertrag von Kegfall für Core/LocalResults.lua.
    Kampagne (mode = "campaign"): jeder Levelversuch ist ein eigener, sofort abgeschlossener Lauf. Er zählt nicht in die Rangliste; dort
    stehen campaignWins/campaignLosses und je Schwierigkeit der beste Platz (campaignStars, campaignPoints).
    Endlos (mode = "endless"): ein Beleg am Ende des Laufs, WIN ab einem geschafften Level. Nur er belegt Ranglistenplätze.
    valves und steered (umgelenkte Fässer, zerschlagen oder verladen) zählen beide Modi zusammen (Erfolge).
]]

local ArcadiaNexus = _G.ArcadiaNexus

local MAX_HITS = { easy = 3, normal = 3, hard = 2 }
local CAUSES = { KEG = true, FALL = true, STEAM = true, PRESSURE = true }
local COUNTS = { "timeMs", "hits", "valves", "hops", "loaded", "jumped", "smashed" }
local function Int(n) return type(n) == "number" and n >= 0 and n < math.huge and n % 1 == 0 end

local function AllInts(st, keys)
    for _, key in ipairs(keys) do if not Int(st[key]) then return false end end
    return true
end

--- Punkte aus den Zählern, ohne die Punkte für geschaffte Level
local function Base(st) return st.valves * 200 + st.hops * 50 + st.loaded * 100 + st.jumped * 100 + st.smashed * 50 end

local function ValidCampaign(data, st, hits)
    if not AllInts(st, { "hall", "level", "stars", "totalStars", "totalPoints" }) then return false end
    local win = data.result == "WIN"
    if st.level < 1 or math.ceil(st.level / 8) ~= st.hall or st.hall > 3 or win ~= (st.stars > 0) or st.stars > 3 or st.stars == 3 and st.hits > 0
        or st.jumped + st.smashed > 10 or st.valves > 4 or st.loaded > 8 or st.totalStars < st.stars or st.totalStars > 72 then return false end
    -- Ein Sieg bringt 500, den Zeitbonus und 300 ohne Treffer.
    if not win then
        return CAUSES[data.cause] == true and data.score == Base(st) and (data.cause == "PRESSURE" and st.hits < hits or st.hits == hits)
    end
    local bonus = data.score - Base(st) - 500 - (st.hits == 0 and 300 or 0)
    return st.hits < hits and st.totalPoints >= data.score and bonus >= 0 and bonus <= 3000 and bonus % 10 == 0
end

local function ValidEndless(data, st, hits)
    if not Int(st.cleared) or (data.result == "WIN") ~= (st.cleared > 0) or st.jumped + st.smashed > 10 * (st.cleared + 1)
        or st.valves > 4 * (st.cleared + 1) or st.loaded > 8 * (st.cleared + 1) then return false end
    if data.cause ~= "QUIT" and (not CAUSES[data.cause] or st.hits < hits) then return false end
    local levels = 0
    for n = 1, math.min(st.cleared, 11) do levels = levels + math.min(1000, 450 + 50 * n) end
    levels = levels + math.max(0, st.cleared - 11) * 1000
    local bonus = data.score - Base(st) - levels
    return bonus >= 0 and bonus <= 3300 * st.cleared and bonus % 10 == 0
end

ArcadiaNexus.LocalResults:RegisterContract("KEGFALL", {
    validate = function(data, old)
        local st, hits = data.stats, MAX_HITS[data.difficulty]
        if data.ruleVersion ~= 1 or data.closed ~= true or not Int(data.score) or type(st) ~= "table" or not AllInts(st, COUNTS) then return false end
        -- Ein Beleg ist endgültig: dieselbe runId darf nur unverändert noch einmal kommen.
        if old then
            for key, value in pairs(old.personalStats) do if st[key] ~= value then return false end end
            return old.score == data.score and old.mode == data.mode
        end
        if data.mode == "campaign" then return ValidCampaign(data, st, hits) end
        return data.mode == "endless" and ValidEndless(data, st, hits)
    end,
    receipt = { "mode", "closed", "cause" },
    personalStats = true,
    score = {
        runs = true,
        played = function(entry, data)
            if data.mode ~= "campaign" then return false end
            local key = data.result == "WIN" and "campaignWins" or "campaignLosses"
            entry[key] = (entry[key] or 0) + 1
            entry.campaignStars = math.max(entry.campaignStars or 0, data.stats.totalStars)
            entry.campaignPoints = math.max(entry.campaignPoints or 0, data.stats.totalPoints)
            return true
        end,
        aggregate = function(entry, data)
            if not data.localReplay then
                entry.valves = (entry.valves or 0) + data.stats.valves
                entry.steered = (entry.steered or 0) + data.stats.smashed + data.stats.loaded
            end
            return data.mode == "campaign"
        end,
        level = function(_, stats) return stats.cleared end,
    },
})

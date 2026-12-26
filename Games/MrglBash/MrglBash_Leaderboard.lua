-- ArcadiaNexus – Games/MrglBash/MrglBash_Leaderboard.lua
-- Bestenliste von Mrgl-Bash: 6 Varianten (Schwierigkeit × Overflow an/aus, GDD 7, E-MB3).

local ArcadiaNexus = _G.ArcadiaNexus
local LR = ArcadiaNexus.LeaderboardRegistry
local S = LR.SECTION

local variants, ids = {}, {}
for _, calm in ipairs({ false, true }) do
    for _, diff in ipairs({ "easy", "normal", "hard" }) do
        local id = diff .. (calm and "_calm" or "")
        ids[#ids + 1] = id
        variants[#variants + 1] = { id = id, labelKey = "lb_mbh_" .. id }
    end
end
local scores = S.TopScores(3); scores.difficulties = ids
local played = S.StatsPlayed(); played.difficulties = ids
ArcadiaNexus.RegisterLeaderboard({ gameId = "MRGLBASH", difficulties = variants, sections = { scores, played } })

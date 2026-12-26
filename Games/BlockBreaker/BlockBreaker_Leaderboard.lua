--[[
    ArcadiaNexus - BlockBreaker Leaderboard-Schema
    Games/BlockBreaker/BlockBreaker_Leaderboard.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local LR = ArcadiaNexus.LeaderboardRegistry
local S  = LR.SECTION

local stats = S.StatsWL()
table.insert(stats.rows,{field="clearedStages",labelKey="lb_bb_cleared"})
table.insert(stats.rows, S.BestLevel())

ArcadiaNexus.RegisterLeaderboard({
    gameId = "BLOCKBREAKER",
    difficulties = { "easy", "normal", "hard" },
    sections = { S.TopScores(3), stats },
})
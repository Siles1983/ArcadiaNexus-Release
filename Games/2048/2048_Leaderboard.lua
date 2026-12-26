--[[
    ArcadiaNexus - 2048 Leaderboard-Schema
    Games/2048/2048_Leaderboard.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local LR = ArcadiaNexus.LeaderboardRegistry
if not LR or not LR.SECTION then return end
local S  = LR.SECTION

ArcadiaNexus.RegisterLeaderboard({
    gameId = "2048",
    difficulties = {
        { id = "easy", labelKey = "size_small" },
        { id = "normal", labelKey = "size_normal" },
        { id = "hard", labelKey = "size_large" },
    },
    sections = { S.TopScores(3), S.StatsPlayed() },
})

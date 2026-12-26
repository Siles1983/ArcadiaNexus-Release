--[[
    ArcadiaNexus - Snake Leaderboard-Schema
    Games/Snake/Snake_Leaderboard.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local LR = ArcadiaNexus.LeaderboardRegistry
if not LR or not LR.SECTION then return end
local S  = LR.SECTION

ArcadiaNexus.RegisterLeaderboard({
    gameId = "SNAKE",
    difficulties = { "easy", "normal", "hard" },
    sections = {
        S.TopScores(3),
        S.StatsPlayed(),
        S.StatBox("lb_snake_food_record", {
            { fromStats = "fruitsEaten", labelKey = "lb_snake_food_record", valueColor = "gold" },
        }),
    },
})

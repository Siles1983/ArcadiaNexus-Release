--[[
    ArcadiaNexus - Sudoku Leaderboard-Schema
    Games/Sudoku/Sudoku_Leaderboard.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local LR = ArcadiaNexus.LeaderboardRegistry
local S  = LR.SECTION

ArcadiaNexus.RegisterLeaderboard({
    gameId = "SUDOKU",
    difficulties = { "easy", "normal", "hard" },
    sections = {
        {type="stats",titleKey="lb_solved",rows={{field="wins",labelKey="lb_solved",valueColor="win"}}},
    },
})

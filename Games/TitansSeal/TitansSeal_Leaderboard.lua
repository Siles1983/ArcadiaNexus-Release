local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/TitansSeal_Leaderboard.lua
-- Bestenliste von Titan's Seal: Top 3 und Siege/Niederlagen je Schwierigkeit.

local LR = ArcadiaNexus.LeaderboardRegistry
local S = LR.SECTION

ArcadiaNexus.RegisterLeaderboard({
    gameId = "TITANSSEAL",
    difficulties = { "easy", "normal", "hard" },
    sections = { S.TopScores(3), S.StatsWL() },
})

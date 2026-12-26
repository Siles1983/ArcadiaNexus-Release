--[[
    ArcadiaNexus - SlidingPuzzle Leaderboard-Schema
    Games/SlidingPuzzle/SlidingPuzzle_Leaderboard.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local LR = ArcadiaNexus.LeaderboardRegistry
if not LR or not LR.SECTION then return end
local S  = LR.SECTION

-- Keine Punkte-Top-3: das Spiel bucht mit skipHighscores.
ArcadiaNexus.RegisterLeaderboard({
    gameId="MOSAICOFAZEROTH",
    difficulties={{id="v2_easy",labelKey="lb_size_easy"},{id="v2_medium",labelKey="lb_size_medium"},{id="v2_hard",labelKey="lb_size_hard"}},
    sections={S.StatsWinsPlayed()},
})

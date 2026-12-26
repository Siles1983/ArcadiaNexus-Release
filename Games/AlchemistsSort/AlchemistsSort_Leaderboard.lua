--[[
    ArcadiaNexus - AlchemistsSort Leaderboard-Schema
    Games/AlchemistsSort/AlchemistsSort_Leaderboard.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local LR = ArcadiaNexus.LeaderboardRegistry
if not LR or not LR.SECTION then return end
local S  = LR.SECTION

-- Die frühere Zeile fromStats="totalStars" wurde nie befüllt und entfällt (PLAN_AUDIT_2026-11-22, G-12).
local stats = S.StatsPlayed()

ArcadiaNexus.RegisterLeaderboard({
    gameId = "ALCHEMISTSSORT",
    difficulties = { "normal" },
    -- Keine Punkte-Top-3: das Spiel bucht mit skipHighscores und wertet über Level und Sterne.
    sections = { stats, S.BestLevelBox() },
})

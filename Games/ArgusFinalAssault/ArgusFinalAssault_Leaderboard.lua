local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Bestenliste (Phase 4.6)
    Games/ArgusFinalAssault/ArgusFinalAssault_Leaderboard.lua

    GDD §10.3, Umsetzungsvertrag §10.3 (O-10): je Schwierigkeit die Top 3 der Kampagnenpunkte (eine Zeile je Kampagne,
    Feld campaignTop aus score.aggregate in Results.lua) und die ergänzende Statistik. Keine Top 3 je Lauf.
]]

local LR = ArcadiaNexus.LeaderboardRegistry
local S = LR.SECTION
local DIFFS = { "easy", "normal", "hard" }

local top = { type = "top_scores", titleKey = "lb_afa_campaign", field = "campaignTop", count = 3,
              difficulties = DIFFS }

local stats = S.StatBox("lb_afa_stats", {
    { field = "bestStars", labelKey = "lb_afa_stars", valueColor = "gold" },
    { field = "levelsCleared", labelKey = "lb_afa_levels" },
    { field = "bossesDefeated", labelKey = "lb_afa_bosses" },
    { field = "campaignsCompleted", labelKey = "lb_afa_campaigns", valueColor = "gold" },
    { field = "kills", labelKey = "lb_afa_kills" },
    { field = "bestGraze", labelKey = "lb_afa_graze" },
    { field = "gamesPlayed", labelKey = "lb_played" },
})
stats.difficulties = DIFFS

ArcadiaNexus.RegisterLeaderboard({
    gameId = "ARGUSASSAULT",
    difficulties = DIFFS,
    sections = { top, stats },
})

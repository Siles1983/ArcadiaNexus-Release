local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Totemfall/Totemfall_Leaderboard.lua
-- Bestenliste (GDD §6): Kampagne (Werte des besten Spielstands als customStats) und Summen aus score.aggregate in Results.lua.

local S = ArcadiaNexus.LeaderboardRegistry.SECTION

ArcadiaNexus.RegisterLeaderboard({
    gameId = "TOTEMFALL",
    difficulties = { { id = "campaign", labelKey = "lb_tf_campaign" } },
    sections = {
        S.StatBox("lb_tf_campaign", {
            { fromStats = "totalStars", labelKey = "lb_tf_stars", valueColor = "gold" },
            { fromStats = "clearedLevel", labelKey = "lb_tf_level", valueColor = "gold" },
            { fromStats = "cleanLevels", labelKey = "lb_tf_clean" },
            { fromStats = "boom", labelKey = "lb_tf_boom" },
        }),
        S.StatsWLD(),
        S.StatBox("lb_tf_totals", {
            { field = "tfKills", labelKey = "lb_tf_kills", format = "score" },
            { field = "tfEruptions", labelKey = "lb_tf_eruptions", format = "score" },
            { field = "tfChains", labelKey = "lb_tf_chains", format = "score" },
        }),
    },
})

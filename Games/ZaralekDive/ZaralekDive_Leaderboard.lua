local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ZaralekDive/ZaralekDive_Leaderboard.lua
-- Bestenliste von Zaralek Dive (GDD §7): Top 3 nach Punkten, Gespielt, Rekorde eines Flugs (customStats) und
-- Gesamtwerte (Summen aus score.aggregate in Results.lua).

local S = ArcadiaNexus.LeaderboardRegistry.SECTION

ArcadiaNexus.RegisterLeaderboard({
    gameId = "ZARALEKDIVE",
    difficulties = { "normal" },
    sections = {
        S.TopScores(3),
        S.StatsPlayed(),
        S.StatBox("lb_zd_records", {
            { fromStats = "meters", labelKey = "lb_zd_best_meters", valueColor = "gold" },
            { fromStats = "dive", labelKey = "lb_zd_best_dive", valueColor = "gold" },
            { fromStats = "crystals", labelKey = "lb_zd_best_crystals" },
        }),
        S.StatBox("lb_zd_totals", {
            { field = "zdMeters", labelKey = "lb_zd_meters", format = "score" },
            { field = "zdCrystals", labelKey = "lb_zd_crystals" },
            { field = "zdSeconds", labelKey = "lb_zd_time", format = "time" },
        }),
    },
})

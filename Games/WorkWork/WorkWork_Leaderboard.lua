local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/WorkWork_Leaderboard.lua
-- Bestenliste von „Arbeit, Arbeit!“ (E-WW22): keine Highscore-Liste, nur Rekorde (customStats-Maximum) und Summen
-- aller Schichten (score.aggregate in Results.lua). Große Zahlen im Format „compact“ (E-WW23).

local LR = ArcadiaNexus.LeaderboardRegistry
local S = LR.SECTION

ArcadiaNexus.RegisterLeaderboard({
    gameId = "WORKWORK",
    difficulties = { "normal" },
    sections = {
        S.StatBox("lb_ww_records", {
            { fromStats = "lifetime", labelKey = "lb_ww_lifetime", format = "compact", valueColor = "gold" },
            { fromStats = "bestRate", labelKey = "lb_ww_rate", format = "compact", valueColor = "gold" },
            { fromStats = "maxLevel", labelKey = "lb_ww_level" },
            { fromStats = "stage", labelKey = "lb_ww_stage" },
            { fromStats = "rank", labelKey = "lb_ww_rank" },
            { fromStats = "stars", labelKey = "lb_ww_stars" },
        }),
        S.StatBox("lb_ww_totals", {
            { field = "gamesPlayed", labelKey = "lb_ww_shifts" },
            { field = "wins", labelKey = "lb_ww_master", valueColor = "gold" },
            { field = "wwStrikes", labelKey = "lb_ww_strikes", format = "compact" },
            { field = "wwWorkpieces", labelKey = "lb_ww_workpieces", format = "compact" },
            { field = "wwRush", labelKey = "lb_ww_rushes" },
            { field = "wwEarned", labelKey = "lb_ww_earned", format = "compact" },
            { field = "wwSeconds", labelKey = "lb_ww_time", format = "time" },
        }),
    },
})

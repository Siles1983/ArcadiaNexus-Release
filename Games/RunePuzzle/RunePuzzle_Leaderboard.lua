local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/RunePuzzle_Leaderboard.lua
-- Bestenliste von Rune Puzzle (GDD §6): Top 3, Gespielt, Rekorde einer Partie (customStats, Max) und Gesamtwerte
-- (Summen aus score.aggregate in Results.lua).

local LR = ArcadiaNexus.LeaderboardRegistry
local S = LR.SECTION

ArcadiaNexus.RegisterLeaderboard({
    gameId = "RUNEPUZZLE",
    difficulties = { "normal" },
    sections = {
        S.TopScores(3),
        S.StatsPlayed(),
        S.StatBox("lb_rp_records", {
            { fromStats = "bestCombo", labelKey = "lb_rp_best_combo", valueColor = "gold" },
            { fromStats = "bestMulti", labelKey = "lb_rp_best_multi", valueColor = "gold" },
            { fromStats = "lines", labelKey = "lb_rp_best_lines" },
        }),
        S.StatBox("lb_rp_totals", {
            { field = "rpLines", labelKey = "lb_rp_lines" },
            { field = "rpPieces", labelKey = "lb_rp_pieces" },
            { field = "rpCells", labelKey = "lb_rp_cells" },
            { field = "rpBoardClears", labelKey = "lb_rp_clears", valueColor = "gold" },
            { field = "rpPoints", labelKey = "lb_rp_points", format = "score" },
            { field = "rpSeconds", labelKey = "lb_rp_time", format = "time" },
        }),
    },
})

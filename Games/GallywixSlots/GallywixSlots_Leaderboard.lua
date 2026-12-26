local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/GallywixSlots_Leaderboard.lua
-- Bestenliste von „Gallywix - Fistful of Fortune“ (GDD §9.1, 02 §7): Vermögensrekord global (Maximum über alle
-- Einsatzstufen), je Einsatz Top 3 der besten abgeschlossenen Partie (Netto > 0), höchste Einzelauszahlung,
-- Partien im Plus/Minus/ausgeglichen und Summen (score.aggregate in Results.lua).

local S = ArcadiaNexus.LeaderboardRegistry.SECTION

ArcadiaNexus.RegisterLeaderboard({
    gameId = "GALLYWIXSLOTS",
    difficulties = {
        { id = "bet25", labelKey = "lb_gws_bet_25" },
        { id = "bet50", labelKey = "lb_gws_bet_50" },
        { id = "bet100", labelKey = "lb_gws_bet_100" },
        { id = "bet200", labelKey = "lb_gws_bet_200" },
    },
    sections = {
        S.GlobalStats("lb_gws_fortune", {
            { fromStats = "peakCapital", labelKey = "lb_gws_peak", valueColor = "gold", format = "score" },
        }),
        S.TopScores(3),
        S.StatBox("lb_gws_records", {
            { fromStats = "bestPayout", labelKey = "lb_gws_best_payout", valueColor = "gold", format = "score" },
        }),
        S.StatsWLD("lb_gws_partien"),
        S.StatBox("lb_gws_totals", {
            { field = "gwsRounds", labelKey = "lb_gws_rounds" },
            { field = "gwsStrikeOk", labelKey = "lb_gws_strikes" },
            { field = "gwsBusts", labelKey = "lb_gws_busts" },
            { field = "gwsJackpots", labelKey = "lb_gws_jackpots", valueColor = "gold" },
            { field = "gwsBonusFree", labelKey = "lb_gws_bonus_free" },
            { field = "gwsBonusVault", labelKey = "lb_gws_bonus_vault" },
            { field = "gwsBonusDyn", labelKey = "lb_gws_bonus_dyn" },
        }),
    },
})

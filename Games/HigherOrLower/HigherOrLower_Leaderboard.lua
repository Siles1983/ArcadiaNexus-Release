-- Rekorde und Runden.
local ArcadiaNexus = _G.ArcadiaNexus
local LR=ArcadiaNexus.LeaderboardRegistry; if not LR or not LR.SECTION then return end
local S=LR.SECTION
local capital=S.StatBox("lb_capital",{{fromStats="finalChips",labelKey="lb_max_capital",format="halfChips",valueColor="gold"}})
ArcadiaNexus.RegisterLeaderboard({gameId="HIGHERORLOWER",difficulties={{id="standard",labelKey="lb_table"}},sections={
    S.StatBox("lb_records",{{fromStats="maxStreak",labelKey="lb_max_streak",valueColor="gold"}}),
    capital,S.StatsWLD("lb_rounds"),
}})

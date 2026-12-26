local ArcadiaNexus = _G.ArcadiaNexus
local S=ArcadiaNexus.LeaderboardRegistry.SECTION
local current={{id="table",labelKey="lb_table"}}
local capital={type="stats",titleKey="lb_capital",difficulties=current,rows={
    {fromStats="finalChips",labelKey="lb_max_capital",valueColor="gold",format="halfChips"}}}
local rounds=S.StatsWLD("lb_rounds"); rounds.difficulties=current
ArcadiaNexus.RegisterLeaderboard({gameId="BLACKJACK",difficulties=current,sections={capital,rounds}})

-- Solo je Schwierigkeit und MATCH getrennt.
local ArcadiaNexus = _G.ArcadiaNexus
local LR=ArcadiaNexus.LeaderboardRegistry; local S=LR.SECTION
local solo=S.StatsWL(); solo.titleKey="lb_solo"; solo.difficulties={
    {id="solo_easy",labelKey="diff_easy"},{id="solo_normal",labelKey="diff_normal"},{id="solo_hard",labelKey="diff_hard"}}
local match=S.StatsWL(); match.titleKey="lb_match"; match.difficulties={"match"}
ArcadiaNexus.RegisterLeaderboard({gameId="TAVERNCARDS",difficulties=solo.difficulties,sections={solo,match}})

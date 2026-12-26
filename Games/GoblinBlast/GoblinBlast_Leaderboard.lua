local ArcadiaNexus = _G.ArcadiaNexus
local LR=ArcadiaNexus.LeaderboardRegistry
if not LR or not LR.SECTION then return end
local S=LR.SECTION
local stats=S.StatsWL()
stats.rows[#stats.rows+1]={field="clearedStages",labelKey="lb_gb_cleared"}
stats.rows[#stats.rows+1]=S.BestLevel()
stats.rows[#stats.rows+1]={field="campaignStars",labelKey="lb_gb_stars",valueColor="gold"}
stats.rows[#stats.rows+1]={field="campaignPoints",labelKey="lb_gb_points",valueColor="gold"}
ArcadiaNexus.RegisterLeaderboard({gameId="GOBLINBLAST",difficulties={"easy","normal","hard"},sections={
    S.TopScores(3),stats,
}})

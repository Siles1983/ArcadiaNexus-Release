-- Top 3 nach Aktionspunkten (nur Siege), getrennt je Modus.
local ArcadiaNexus = _G.ArcadiaNexus
local LR=ArcadiaNexus.LeaderboardRegistry; if not LR or not LR.SECTION then return end
local S=LR.SECTION
local current=S.TopScores(3); current.titleKey="lb_current_scores"; current.field="winScores"
current.resultField="newScore"; current.result="WIN"; current.order="desc"
ArcadiaNexus.RegisterLeaderboard({gameId="SOLITAIRE",difficulties={"1card","3card"},sections={current,S.StatsWL()}})

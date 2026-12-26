-- Kegfall: Bestenliste. Rangliste und Läufe zählen nur den Endlos-Modus; aus der Kampagne kommen Sterne und Punkte des besten Platzes.
local ArcadiaNexus = _G.ArcadiaNexus
local LR = ArcadiaNexus.LeaderboardRegistry
if not LR or not LR.SECTION then return end

local stats = LR.SECTION.StatsWL()
stats.rows = {
    { field = "gamesPlayed", labelKey = "lb_kf_runs" },
    { field = "bestLevel", labelKey = "lb_kf_levels" },
    { field = "campaignStars", labelKey = "lb_kf_stars", valueColor = "gold" },
    { field = "campaignPoints", labelKey = "lb_kf_points", valueColor = "gold" },
}
ArcadiaNexus.RegisterLeaderboard({ gameId = "KEGFALL", difficulties = { "easy", "normal", "hard" }, sections = { LR.SECTION.TopScores(3), stats } })

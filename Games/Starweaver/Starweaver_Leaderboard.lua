-- ArcadiaNexus – Games/Starweaver/Starweaver_Leaderboard.lua
-- Bestenliste von Starweaver (PLAN_STARWEAVER Schritt 5, GDD 9.4): Kampagne (Sterne des besten Spielstands, höchstes
-- Level, Level mit 3 Sternen, Sternbilder, gelöste Level) und Chaos je Stufe (wenigste Züge, aufsteigend; gelöst).

local ArcadiaNexus = _G.ArcadiaNexus
local LR = ArcadiaNexus.LeaderboardRegistry
local S = LR.SECTION

local CHAOS = { "easy", "normal", "hard" }

local fewest = { type = "top_scores", titleKey = "lb_sw_fewest", field = "fewestMoves", resultField = "moves",
    result = "WIN", order = "asc", count = 3, difficulties = CHAOS }

local campaign = S.StatsPlayed("lb_sw_campaign_box")
campaign.difficulties = { "campaign" }
for _, row in ipairs({
    { fromStats = "totalStars", labelKey = "lb_sw_stars", valueColor = "gold" },
    { fromStats = "clearedLevel", labelKey = "lb_sw_level", valueColor = "gold" },
    { fromStats = "perfectLevels", labelKey = "lb_sw_perfect" },
    { fromStats = "constellations", labelKey = "lb_sw_constellations" },
}) do table.insert(campaign.rows, row) end

local played = S.StatsPlayed()
played.difficulties = CHAOS

ArcadiaNexus.RegisterLeaderboard({
    gameId = "STARWEAVER",
    difficulties = {
        { id = "campaign", labelKey = "lb_sw_campaign" },
        { id = "easy", labelKey = "lb_sw_easy" },
        { id = "normal", labelKey = "lb_sw_normal" },
        { id = "hard", labelKey = "lb_sw_hard" },
    },
    sections = { campaign, fewest, played },
})

-- ArcadiaNexus – Games/Starweaver/Challenges.lua
-- Tages-Challenges von Starweaver (PLAN_STARWEAVER Abschnitt 4, E-SW6). Metrik "stat" liest die Werte aus
-- GAME_RESULT.stats (Engine:_BuildResult). Wiederholungen ohne mehr Sterne zählen mit (Results.lua: ownChallenges).

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("STARWEAVER", {
    { id = "d_sw_solve", diff = "EASY", title_de = "Fadenspiel", title_en = "Cat's Cradle",
      desc_de = "Löse heute drei Starweaver-Rätsel", desc_en = "Solve three Starweaver puzzles today",
      goal = 3, metric = "stat", stat = "solved", statMode = "sum", reward = { xp = 25, gold = 2 } },
    { id = "d_sw_chaos", diff = "MEDIUM", title_de = "Ordnung im Chaos", title_en = "Order in Chaos",
      desc_de = "Löse ein Chaos-Rätsel auf Mittel oder Schwer", desc_en = "Solve a Chaos puzzle on Medium or Hard",
      goal = 1, metric = "stat", stat = "chaosMedium", statMode = "sum", reward = { xp = 40, gold = 3 } },
    { id = "d_sw_stars", diff = "MEDIUM", title_de = "Sternenklar", title_en = "Starlit Clarity",
      desc_de = "Löse ein Kampagnenlevel in Starweaver mit drei Sternen",
      desc_en = "Solve a campaign level in Starweaver with three stars",
      goal = 1, metric = "stat", stat = "threeStarSolves", statMode = "sum", reward = { xp = 45, gold = 4 } },
})

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Totemfall/Challenges.lua
-- Tages-Challenges (GDD §6). Metrik "stat" liest GAME_RESULT.stats (Engine:_BuildResult).
-- Es zählen auch Wiederholungen ohne mehr Sterne (Results.lua: ownChallenges).

ArcadiaNexus.ChallengeManager:RegisterChallenges("TOTEMFALL", {
    { id = "d_tf_level", diff = "EASY", title_de = "Riss versiegelt", title_en = "Rift Sealed",
      desc_de = "Schaffe heute ein Level in Totemfall", desc_en = "Clear a level in Totemfall today",
      goal = 1, metric = "stat", stat = "cleared", statMode = "sum", reward = { xp = 25, gold = 2 } },
    { id = "d_tf_eruptions", diff = "MEDIUM", title_de = "Vulkanisch", title_en = "Volcanic",
      desc_de = "Löse heute 40 Eruptionen in Totemfall aus", desc_en = "Trigger 40 eruptions in Totemfall today",
      goal = 40, metric = "stat", stat = "eruptions", statMode = "sum", reward = { xp = 40, gold = 3 } },
    { id = "d_tf_chains", diff = "MEDIUM", title_de = "Unter Strom", title_en = "High Voltage",
      desc_de = "Löse heute 150 Überschläge in Totemfall aus", desc_en = "Trigger 150 chains in Totemfall today",
      goal = 150, metric = "stat", stat = "chains", statMode = "sum", reward = { xp = 40, gold = 3 } },
    { id = "d_tf_stars", diff = "HARD", title_de = "Kein Durchkommen", title_en = "None Shall Pass",
      desc_de = "Schaffe ein Totemfall-Level mit drei Sternen", desc_en = "Clear a Totemfall level with three stars",
      goal = 1, metric = "stat", stat = "threeStars", statMode = "sum", reward = { xp = 60, gold = 5 } },
})

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ZaralekDive/Challenges.lua
-- Tages-Challenges von Zaralek Dive (GDD §7). Metrik "stat" liest GAME_RESULT.stats (Core/ChallengeManager.lua).

ArcadiaNexus.ChallengeManager:RegisterChallenges("ZARALEKDIVE", {
    { id = "d_zd_score", diff = "EASY", title_de = "Höhlentaucher", title_en = "Cave Diver",
      desc_de = "Erreiche 1500 Punkte in einem Flug in Zaralek Dive",
      desc_en = "Score 1500 points in one flight in Zaralek Dive",
      goal = 1500, metric = "score", reward = { xp = 25, gold = 2 } },
    { id = "d_zd_meters", diff = "MEDIUM", title_de = "Langstrecke", title_en = "Long Haul",
      desc_de = "Fliege heute 3000 m in Zaralek Dive", desc_en = "Fly 3000 m in Zaralek Dive today",
      goal = 3000, metric = "stat", stat = "meters", statMode = "sum", reward = { xp = 45, gold = 4 } },
    { id = "d_zd_crystals", diff = "MEDIUM", title_de = "Kristallsammler", title_en = "Crystal Collector",
      desc_de = "Sammle heute 8 Kristalle in Zaralek Dive", desc_en = "Collect 8 crystals in Zaralek Dive today",
      goal = 8, metric = "stat", stat = "crystals", statMode = "sum", reward = { xp = 45, gold = 4 } },
    { id = "d_zd_far", diff = "HARD", title_de = "Bis in den Schlund", title_en = "Into the Maw",
      desc_de = "Fliege 2000 m in einem Flug in Zaralek Dive", desc_en = "Fly 2000 m in one flight in Zaralek Dive",
      goal = 2000, metric = "stat", stat = "meters", reward = { xp = 70, gold = 7 } },
})

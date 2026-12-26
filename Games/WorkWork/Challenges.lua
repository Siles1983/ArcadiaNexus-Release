local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/Challenges.lua
-- Tages- und Wochen-Challenges von „Arbeit, Arbeit!“ (E-WW25). Metrik "stat" summiert die Zähler der verbuchten
-- Schichten (GAME_RESULT.stats); diff "WEEKLY" lost mit dem Wochenpool (Core/ChallengeManager.lua, E-WW24).

ArcadiaNexus.ChallengeManager:RegisterChallenges("WORKWORK", {
    { id = "d_ww_strikes", diff = "EASY", title_de = "Schwielen an den Händen", title_en = "Calloused Hands",
      desc_de = "Schlage heute 250-mal auf den Amboss in „Arbeit, Arbeit!“",
      desc_en = "Strike the anvil 250 times today in Work, Work!",
      goal = 250, metric = "stat", stat = "strikes", statMode = "sum", reward = { xp = 25, gold = 2 } },
    { id = "d_ww_rush", diff = "MEDIUM", title_de = "Eilig, eilig!", title_en = "Rush Job",
      desc_de = "Nimm heute 3 Eilaufträge des Kuriers an", desc_en = "Accept 3 rush orders from the courier today",
      goal = 3, metric = "stat", stat = "rush", statMode = "sum", reward = { xp = 45, gold = 4 } },
    { id = "d_ww_workpieces", diff = "MEDIUM", title_de = "Ware für den Markt", title_en = "Goods for the Market",
      desc_de = "Stelle heute 15 Werkstücke am Amboss fertig", desc_en = "Finish 15 workpieces at the anvil today",
      goal = 15, metric = "stat", stat = "workpieces", statMode = "sum", reward = { xp = 45, gold = 4 } },
    { id = "d_ww_workpieces_hard", diff = "HARD", title_de = "Akkordarbeit", title_en = "Piecework",
      desc_de = "Stelle heute 40 Werkstücke am Amboss fertig", desc_en = "Finish 40 workpieces at the anvil today",
      goal = 40, metric = "stat", stat = "workpieces", statMode = "sum", reward = { xp = 70, gold = 7 } },
    { id = "w_ww_rush", diff = "WEEKLY", title_de = "Stammlieferant", title_en = "Preferred Supplier",
      desc_de = "Nimm diese Woche 25 Eilaufträge in „Arbeit, Arbeit!“ an",
      desc_en = "Accept 25 rush orders in Work, Work! this week",
      goal = 25, metric = "stat", stat = "rush", statMode = "sum", reward = { xp = 180, gold = 28 } },
    { id = "w_ww_workpieces", diff = "WEEKLY", title_de = "Volle Auftragsbücher", title_en = "Full Order Books",
      desc_de = "Stelle diese Woche 200 Werkstücke am Amboss fertig",
      desc_en = "Finish 200 workpieces at the anvil this week",
      goal = 200, metric = "stat", stat = "workpieces", statMode = "sum", reward = { xp = 200, gold = 30 } },
})

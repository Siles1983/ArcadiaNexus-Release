local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Challenges.lua
-- Tages- und Wochen-Challenges von „Gallywix - Fistful of Fortune“ (GDD §9.3). Gezählt wird nur der belohnte
-- Abschluss einer Partie; "stat"-Summen lesen deren kumulierte Werte also genau einmal. Belohnung wie alle Spiele
-- (XP + Tavern Gold, E-GS9); Chips sind nie Belohnung.

ArcadiaNexus.ChallengeManager:RegisterChallenges("GALLYWIXSLOTS", {
    { id = "d_gws_play", diff = "EASY", title_de = "Feierabendrunde", title_en = "After-Hours Round",
      desc_de = "Schließe 1 Partie an Gallywix' Slotmaschine ab",
      desc_en = "Finish 1 game at Gallywix's slot machine",
      goal = 1, metric = "gamesPlayed", reward = { xp = 25, gold = 2 } },
    { id = "d_gws_strikes", diff = "MEDIUM", title_de = "Faust frei!", title_en = "Fist Ready!",
      desc_de = "Lande heute 10 erfolgreiche Schläge an Gallywix' Slotmaschine",
      desc_en = "Land 10 successful punches at Gallywix's slot machine today",
      goal = 10, metric = "stat", stat = "strikeOk", statMode = "sum", reward = { xp = 45, gold = 4 } },
    { id = "d_gws_bonus", diff = "HARD", title_de = "Bonuszeit", title_en = "Bonus Time",
      desc_de = "Löse heute ein Bonusereignis an Gallywix' Slotmaschine aus",
      desc_en = "Trigger a bonus event at Gallywix's slot machine today",
      goal = 1, metric = "stat", stat = "bonuses", statMode = "sum", reward = { xp = 70, gold = 7 } },
    { id = "w_gws_partien", diff = "WEEKLY", title_de = "Stammgast", title_en = "Regular",
      desc_de = "Schließe diese Woche 10 Partien an Gallywix' Slotmaschine ab",
      desc_en = "Finish 10 games at Gallywix's slot machine this week",
      goal = 10, metric = "gamesPlayed", reward = { xp = 180, gold = 28 } },
})

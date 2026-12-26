-- ArcadiaNexus – Games/MrglBash/Challenges.lua
-- Tages-Challenges von Mrgl-Bash (PLAN_MRGLBASH Abschnitt 4). Metrik "stat" liest die Rundenwerte aus
-- GAME_RESULT.stats (Core/ChallengeManager.lua, E-MB1).

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("MRGLBASH", {
    { id = "d_mbh_score", diff = "EASY", title_de = "Höhlenputz", title_en = "Cave Cleaning",
      desc_de = "Erreiche 400 Punkte in einer Runde Mrgl-Bash", desc_en = "Reach 400 points in one round of Mrgl-Bash",
      goal = 400, metric = "score", reward = { xp = 25, gold = 2 } },
    { id = "d_mbh_hard", diff = "MEDIUM", title_de = "Flossen hoch!", title_en = "Fins Up!",
      desc_de = "Spiele eine Runde Mrgl-Bash auf Schwer", desc_en = "Play a round of Mrgl-Bash on Hard",
      goal = 1, metric = "stat", stat = "hardRound", statMode = "sum", reward = { xp = 40, gold = 3 } },
    { id = "d_mbh_combo", diff = "MEDIUM", title_de = "Mrrgl-Rhythmus", title_en = "Mrrgl Rhythm",
      desc_de = "Erreiche in Mrgl-Bash eine Combo von 12", desc_en = "Reach a combo of 12 in Mrgl-Bash",
      goal = 12, metric = "stat", stat = "maxCombo", reward = { xp = 45, gold = 4 } },
    { id = "d_mbh_cookie", diff = "HARD", title_de = "Keks-Kaperung", title_en = "Cookie Heist",
      desc_de = "Triff Captain Cookie heute dreimal", desc_en = "Hit Captain Cookie three times today",
      goal = 3, metric = "stat", stat = "cookieHits", statMode = "sum", reward = { xp = 70, gold = 7 } },
})

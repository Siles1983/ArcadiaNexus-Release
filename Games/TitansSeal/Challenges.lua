local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Challenges.lua
-- Tages-Challenge von Titan's Seal (E-TS26), gleicher Umfang wie zuvor die Tages-Challenge von Codebreaker.

ArcadiaNexus.ChallengeManager:RegisterChallenges("TITANSSEAL", {
    { id = "d_seal_win", diff = "MEDIUM", title_de = "Brich ein Siegel", title_en = "Break a Seal",
      desc_de = "Gewinne 1x Titan's Seal", desc_en = "Win 1 game of Titan's Seal",
      goal = 1, metric = "wins", reward = { xp = 45, gold = 4 } },
})

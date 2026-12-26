--[[
    ArcadiaNexus – Games/2048/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen aus dem früheren DAILY_POOL des Core.
    PLAN_HUB_FEINSCHLIFF Schritt 7: Ziel 5000 statt 2048, passend zur Stufe. Die ID bleibt (Speicherregel).
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("2048", {
    { id="d_2048_500",   diff="EASY",   title_de="Kleine Fusion",        title_en="Small Merge",
      desc_de="Erreiche 500 Punkte in 2048",                  desc_en="Reach 500 points in 2048",
      goal=500, metric="score",       reward={xp=25,  gold=2} },
    { id="d_2048_2k",    diff="HARD",   title_de="Große Fusion",         title_en="Big Merge",
      desc_de="Erreiche 5000 Punkte in 2048",                 desc_en="Reach 5000 points in 2048",
      goal=5000, metric="score",      reward={xp=75,  gold=8} },
})

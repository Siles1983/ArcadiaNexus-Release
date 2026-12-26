--[[
    ArcadiaNexus – Games/Snake/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen aus dem früheren DAILY_POOL des Core.
    PLAN_AUDIT_2026-11-22, G-10 (E-AU2): Ziel 100 statt 500. Seit ruleVersion 2 gibt es +multiplier je Frucht; 500 ging
    nur auf Normal mit fast vollem Feld. 100 = Leicht 100, Normal 50, Schwer 25 Früchte. Die ID bleibt (Speicherregel).
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("SNAKE", {
    { id="d_snake500",   diff="EASY",   title_de="Schlangen-Anfänger",   title_en="Snake Beginner",
      desc_de="Erreiche 100 Punkte in Snake",                 desc_en="Reach 100 points in Snake",
      goal=100, metric="score",       reward={xp=25,  gold=2} },
})

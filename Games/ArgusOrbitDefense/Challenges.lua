--[[
    ArcadiaNexus – Games/ArgusOrbitDefense/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen aus dem früheren DAILY_POOL des Core.
    PLAN_HUB_FEINSCHLIFF Schritt 7: Ziel 5000 statt 2000, passend zur Stufe. Die ID bleibt (Speicherregel).
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("ARGUSORBDEFENSE", {
    { id="d_argus_2k",   diff="HARD",   title_de="Argus-Verteidiger", title_en="Argus Defender",
      desc_de="Erreiche 5000 Punkte in Argus Orbit Defense",  desc_en="Reach 5000 points in Argus Orbit Defense",
      goal=5000, metric="score",      reward={xp=80,  gold=8} },
})

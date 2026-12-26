--[[
    ArcadiaNexus – Games/DarkmoonPinball/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen aus dem früheren DAILY_POOL des Core.
    PLAN_HUB_FEINSCHLIFF Schritt 7: Ziel 10000 statt 2000, passend zur Stufe. Die ID bleibt (Speicherregel).
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("DARKMOON_PINBALL", {
    { id="d_pinball_2k", diff="MEDIUM", title_de="Jahrmarkt",     title_en="Fairground",
      desc_de="Erreiche 10000 Punkte in Darkmoon Pinball",     desc_en="Reach 10000 points in Darkmoon Pinball",
      goal=10000, metric="score",      reward={xp=50,  gold=4} },
})

--[[
    ArcadiaNexus – Games/AlienDefense/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("ALIENDEFENSE", {
    { id="d_alien_2k",   diff="HARD",   title_de="Orbitwache",        title_en="Orbit Guard",
      desc_de="Erreiche 2000 Punkte in Alien Defense",        desc_en="Reach 2000 points in Alien Defense",
      goal=2000, metric="score",      reward={xp=80,  gold=8} },
})

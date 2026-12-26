--[[
    ArcadiaNexus – Games/BubbleShooter/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("BUBBLESHOOTER", {
    { id="d_arcane_2k",  diff="HARD",   title_de="Arkanes Sperrfeuer", title_en="Arcane Barrage",
      desc_de="Erreiche 2000 Punkte in Arcane Barrage",       desc_en="Reach 2000 points in Arcane Barrage",
      goal=2000, metric="score",      reward={xp=80,  gold=8} },
})

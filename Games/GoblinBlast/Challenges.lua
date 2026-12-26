--[[
    ArcadiaNexus – Games/GoblinBlast/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("GOBLINBLAST", {
    { id="d_goblin_2k",  diff="HARD",   title_de="Goblin-Sprenger",    title_en="Goblin Blaster",
      desc_de="Erreiche 2000 Punkte in Goblin Blast",         desc_en="Reach 2000 points in Goblin Blast",
      goal=2000, metric="score",      reward={xp=80,  gold=8} },
})

--[[
    ArcadiaNexus – Games/BlockBreaker/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("BLOCKBREAKER", {
    { id="d_bb_800",     diff="MEDIUM", title_de="Ziegelbrecher",     title_en="Brick Breaker",
      desc_de="Erreiche 800 Punkte in BlockBreaker",          desc_en="Reach 800 points in BlockBreaker",
      goal=800, metric="score",       reward={xp=45,  gold=4} },
})

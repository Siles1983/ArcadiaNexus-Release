--[[
    ArcadiaNexus – Games/Blockdrop/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("BLOCKDROP", {
    { id="d_blockdrop1000", diff="MEDIUM", title_de="Block-Künstler",    title_en="Block Artist",
      desc_de="Erreiche 1000 Punkte in BlockDrop",            desc_en="Reach 1000 points in BlockDrop",
      goal=1000, metric="score",      reward={xp=45,  gold=4} },
})

--[[
    ArcadiaNexus – Games/AzerothConquest/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("AZEROTHCONQUEST", {
    { id="d_acq_win",    diff="HARD",   title_de="Eroberer",       title_en="Conqueror",
      desc_de="Gewinne 1x Azeroth Conquest",                  desc_en="Win 1 game of Azeroth Conquest",
      goal=1,  metric="wins",         reward={xp=70,  gold=8} },
})

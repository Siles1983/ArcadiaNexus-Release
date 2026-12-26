--[[
    ArcadiaNexus – Games/AzerothJewels/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("AZEROTHJEWELS", {
    { id="d_jewels_1200",diff="MEDIUM", title_de="Juwelenjäger",    title_en="Jewel Hunter",
      desc_de="Erreiche 1200 Punkte in Azeroth Jewels",       desc_en="Reach 1200 points in Azeroth Jewels",
      goal=1200, metric="score",      reward={xp=50,  gold=4} },
})

--[[
    ArcadiaNexus – Games/LudoOfAzeroth/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("LOA", {
    { id="d_loa_win",    diff="MEDIUM", title_de="Pfadfinder",           title_en="Pathfinder",
      desc_de="Gewinne 1x Ludo of Azeroth",                   desc_en="Win 1 game of Ludo of Azeroth",
      goal=1,  metric="wins",         reward={xp=45,  gold=4} },
})

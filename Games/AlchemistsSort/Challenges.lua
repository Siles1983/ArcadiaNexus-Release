--[[
    ArcadiaNexus – Games/AlchemistsSort/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("ALCHEMISTSSORT", {
    { id="d_alch_win",   diff="MEDIUM", title_de="Alchemie",        title_en="Alchemy",
      desc_de="Gewinne 1x Alchemist's Sort",                  desc_en="Win 1 game of Alchemist's Sort",
      goal=1,  metric="wins",         reward={xp=45,  gold=4} },
})

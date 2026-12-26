--[[
    ArcadiaNexus – Games/TavernCards/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("TAVERNCARDS", {
    { id="d_cards_win",  diff="MEDIUM", title_de="Kartenhändler",      title_en="Card Trader",
      desc_de="Gewinne 1x Tavern Cards",                      desc_en="Win 1 game of Tavern Cards",
      goal=1,  metric="wins",         reward={xp=45,  gold=4} },
})

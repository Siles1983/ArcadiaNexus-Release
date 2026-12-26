--[[
    ArcadiaNexus – Games/Blackjack/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("BLACKJACK", {
    { id="d_bj_win",     diff="EASY",   title_de="Einundzwanzig",        title_en="Twenty-One",
      desc_de="Gewinne 1x Blackjack",                         desc_en="Win 1 game of Blackjack",
      goal=1,  metric="wins",         reward={xp=25,  gold=2} },
})

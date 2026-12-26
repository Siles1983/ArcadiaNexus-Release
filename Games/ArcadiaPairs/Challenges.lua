--[[
    ArcadiaNexus – Games/ArcadiaPairs/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("ARCADIAPAIRS", {
    { id="d_pairs_win",  diff="EASY",   title_de="Gutes Gedächtnis",   title_en="Good Memory",
      desc_de="Gewinne 1x Arcadia Pairs",                     desc_en="Win 1 game of Arcadia Pairs",
      goal=1,  metric="wins",         reward={xp=25,  gold=2} },
})

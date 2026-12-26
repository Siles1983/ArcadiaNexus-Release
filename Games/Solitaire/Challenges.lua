--[[
    ArcadiaNexus – Games/Solitaire/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("SOLITAIRE", {
    { id="d_soli_win",   diff="EASY",   title_de="Kartenleger",          title_en="Card Layer",
      desc_de="Gewinne 1x Solitaire",                         desc_en="Win 1 game of Solitaire",
      goal=1,  metric="wins",         reward={xp=25,  gold=2} },
})

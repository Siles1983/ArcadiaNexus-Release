--[[
    ArcadiaNexus – Games/SlidingPuzzle/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("MOSAICOFAZEROTH", {
    { id="d_mosaic_win", diff="EASY",   title_de="Schiebemeister", title_en="Slide Master",
      desc_de="Gewinne 1x Mosaic of Azeroth",                desc_en="Win 1 game of Mosaic of Azeroth",
      goal=1,  metric="wins",         reward={xp=25,  gold=2} },
})

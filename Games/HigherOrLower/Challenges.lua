--[[
    ArcadiaNexus – Games/HigherOrLower/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("HIGHERORLOWER", {
    { id="d_hol_win",    diff="MEDIUM", title_de="Höher oder Tiefer", title_en="Higher or Lower",
      desc_de="Gewinne 1x Higher or Lower",                   desc_en="Win 1 game of Higher or Lower",
      goal=1,  metric="wins",         reward={xp=40,  gold=3} },
})

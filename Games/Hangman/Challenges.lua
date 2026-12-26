--[[
    ArcadiaNexus – Games/Hangman/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("HANGMAN", {
    { id="d_hang_win",   diff="EASY",   title_de="Wortfinder",           title_en="Word Finder",
      desc_de="Gewinne 1x Nether Bound",                    desc_en="Win 1 game of Nether Bound",
      goal=1,  metric="wins",         reward={xp=25,  gold=2} },
})

--[[
    ArcadiaNexus – Games/Minesweeper/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("MINESWEEPER", {
    { id="d_mines_win",  diff="EASY",   title_de="Minenräumer",        title_en="Mine Sweeper",
      desc_de="Gewinne 1x Minesweeper",                       desc_en="Win 1 game of Minesweeper",
      goal=1,  metric="wins",         reward={xp=25,  gold=2} },
})

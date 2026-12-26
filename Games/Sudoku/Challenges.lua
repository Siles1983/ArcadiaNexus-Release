--[[
    ArcadiaNexus – Games/Sudoku/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("SUDOKU", {
    { id="d_sudoku_win", diff="EASY",   title_de="Zahlenrätsel",         title_en="Number Puzzle",
      desc_de="Gewinne 1x Sudoku",                            desc_en="Win 1 game of Sudoku",
      goal=1,  metric="wins",         reward={xp=25,  gold=2} },
})

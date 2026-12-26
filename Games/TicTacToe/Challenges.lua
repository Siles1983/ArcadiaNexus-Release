--[[
    ArcadiaNexus – Games/TicTacToe/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("TICTACTOE", {
    { id="d_ttt_win",    diff="EASY",   title_de="Drei in einer Reihe",  title_en="Three in a Row",
      desc_de="Gewinne 1x Tic Tac Toe",                      desc_en="Win 1 game of Tic Tac Toe",
      goal=1,  metric="wins",         reward={xp=25,  gold=2} },
})

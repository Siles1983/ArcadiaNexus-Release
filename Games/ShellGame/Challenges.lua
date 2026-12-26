--[[
    ArcadiaNexus – Games/ShellGame/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("SHELLGAME", {
    { id="d_shell_win",  diff="EASY",   title_de="Scharfes Auge",        title_en="Sharp Eye",
      desc_de="Gewinne 1x Gadgetzan Cup Shuffle",             desc_en="Win 1 game of Gadgetzan Cup Shuffle",
      goal=1,  metric="wins",         reward={xp=25,  gold=2} },
})

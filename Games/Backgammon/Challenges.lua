--[[
    ArcadiaNexus – Games/Backgammon/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("BACKGAMMON", {
    { id="d_bg_win",     diff="MEDIUM", title_de="Würfelglück",        title_en="Dice Luck",
      desc_de="Gewinne 1x Backgammon",                        desc_en="Win 1 game of Backgammon",
      goal=1,  metric="wins",         reward={xp=45,  gold=4} },
})

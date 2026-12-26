--[[
    ArcadiaNexus – Games/Nonogram/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("NONOGRAM", {
    { id="d_nono_win",   diff="MEDIUM", title_de="Pixelrätsel",          title_en="Pixel Puzzle",
      desc_de="Gewinne 1x Nonogram",                          desc_en="Win 1 game of Nonogram",
      goal=1,  metric="wins",         reward={xp=45,  gold=4} },
})

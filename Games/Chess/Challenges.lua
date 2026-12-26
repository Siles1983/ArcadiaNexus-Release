--[[
    ArcadiaNexus – Games/Chess/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("CHESS", {
    { id="d_chess_win",  diff="MEDIUM", title_de="Brettmeister",         title_en="Board Master",
      desc_de="Gewinne 1x Azeroth Gambit",                    desc_en="Win 1 game of Azeroth Gambit",
      goal=1,  metric="wins",         reward={xp=45,  gold=4} },
})

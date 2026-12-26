--[[
    ArcadiaNexus – Games/ReactionStrike/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("REACTIONSTRIKE", {
    { id="d_react_win",  diff="MEDIUM", title_de="Blitzreflex",     title_en="Lightning Reflex",
      desc_de="Gewinne 1x Reaction Strike",                   desc_en="Win 1 game of Reaction Strike",
      goal=1,  metric="wins",         reward={xp=45,  gold=4} },
})

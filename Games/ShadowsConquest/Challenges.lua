--[[
    ArcadiaNexus – Games/ShadowsConquest/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("SHADOWSCONQUEST", {
    { id="d_shadows_win",diff="HARD",   title_de="Schattenfeldzug", title_en="Shadow Campaign",
      desc_de="Gewinne 1x Shadows Conquest",                  desc_en="Win 1 game of Shadows Conquest",
      goal=1,  metric="wins",         reward={xp=70,  gold=8} },
})

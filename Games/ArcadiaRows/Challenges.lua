--[[
    ArcadiaNexus – Games/ArcadiaRows/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("ARCADIAROWS", {
    { id="d_rows_win",   diff="MEDIUM", title_de="Reihenleger",        title_en="Row Builder",
      desc_de="Gewinne 1x Arcadia Rows",                      desc_en="Win 1 game of Arcadia Rows",
      goal=1,  metric="wins",         reward={xp=45,  gold=4} },
})

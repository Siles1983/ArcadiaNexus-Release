--[[
    ArcadiaNexus – Games/ArcadiasEcho/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    Übernommen unverändert aus dem früheren DAILY_POOL des Core.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("ARCADIASECHO", {
    { id="d_echo_win",   diff="HARD",   title_de="Echo",              title_en="Echo",
      desc_de="Meistere eine Sequenz aus 8 Symbolen in einem Lauf", desc_en="Master a sequence of 8 symbols in one run",
      goal=8,  metric="score",        reward={xp=70,  gold=7} },
})

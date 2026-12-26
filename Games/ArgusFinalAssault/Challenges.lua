local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Tages-Challenges (Phase 4.6)
    Games/ArgusFinalAssault/Challenges.lua

    GDD §13 (O-13): nur spielgebundene Tages-Challenges, keine Wochen-Challenges. Metrik "stat" liest GAME_RESULT.stats
    (Engine:_BuildResult); bossKill und noHit sind 0/1. noHit zählt nur bei einem Sieg (bei einer Niederlage gab es
    immer einen Hüllentreffer, Validate prüft noHit = hits == 0).
]]

ArcadiaNexus.ChallengeManager:RegisterChallenges("ARGUSASSAULT", {
    { id = "d_afa_level", diff = "EASY", title_de = "Vorstoß", title_en = "Advance",
      desc_de = "Schließe heute ein Level in Argus – Final Assault ab",
      desc_en = "Complete a level in Argus – Final Assault today",
      goal = 1, metric = "wins", reward = { xp = 25, gold = 2 } },
    { id = "d_afa_boss", diff = "MEDIUM", title_de = "Kopfgeld der Legion", title_en = "Legion Bounty",
      desc_de = "Besiege heute einen Kapitelboss", desc_en = "Defeat a chapter boss today",
      goal = 1, metric = "stat", stat = "bossKill", statMode = "sum", reward = { xp = 40, gold = 3 } },
    { id = "d_afa_nohit", diff = "HARD", title_de = "Unversehrt", title_en = "Unscathed",
      desc_de = "Schließe heute ein Level ohne Hüllentreffer ab", desc_en = "Complete a level today without a hull hit",
      goal = 1, metric = "stat", stat = "noHit", statMode = "max", reward = { xp = 60, gold = 5 } },
})

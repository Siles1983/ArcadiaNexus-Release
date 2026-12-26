-- Kegfall: Tages-Challenge (Core/ChallengeManager.lua). Als Sieg zählt ein Kampagnenlevel oder ein Endlos-Lauf mit einem geschafften Level.
local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("KEGFALL", {
    { id="d_kegfall_3",  diff="HARD",   title_de="Fassmeister",        title_en="Keg Master",
      desc_de="Schaffe 3 Level in Kegfall",                   desc_en="Clear 3 levels in Kegfall",
      goal=3,    metric="wins",       reward={xp=70,  gold=7} },
})

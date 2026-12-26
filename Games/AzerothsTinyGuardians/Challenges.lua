--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Challenges.lua
    Tages-Challenges dieses Spiels für Core/ChallengeManager.lua (Phase 2.5).
    PLAN_HUB_FEINSCHLIFF E-HF4: Pflege statt „1 Sieg“, denn ein Sieg hieß, ein Tier in den Ruhestand zu schicken.
    Zähler care: Engine:_BookCare, nur solange die Challenge offen ist. Pflege selbst bringt keine XP und kein Gold.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.ChallengeManager:RegisterChallenges("AZEROTHTINYGUARDIANS", {
    { id="d_pets_care",  diff="EASY",   title_de="Winzige Wächter", title_en="Tiny Guardians",
      desc_de="Kümmere dich heute 15-mal um dein Tier in Azeroth's Tiny Guardians",
      desc_en="Care for your pet 15 times today in Azeroth's Tiny Guardians",
      goal=15, metric="stat", stat="care", statMode="sum", reward={xp=25,  gold=2} },
})

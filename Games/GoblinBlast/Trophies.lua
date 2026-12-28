--[[
    ArcadiaNexus – Games/GoblinBlast/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §19).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\GoblinBlast\\assets\\"

ArcadiaNexus.RegisterTrophies("GOBLINBLAST", {
    {
        id = "GB_T_GHOST", nr = 1, rarity = "common",
        art = ASSET .. "gb_ghost", box = { 256, 256, 16, 10, 240, 240 },
        motion = "float",
        need = { losses = 5 },
        title_de = "Geist mit Schutzhelm",
        hint_de  = "Der Helm hat ihm nicht geholfen. Er trägt ihn aus Prinzip weiter.",
        desc_de  = "Scheitere 5-mal, in der Kampagne oder im Endlos-Modus.",
        title_en = "Ghost with a Hard Hat",
        hint_en  = "The helmet didn't help him. He keeps wearing it on principle.",
        desc_en  = "Fail 5 times, in the campaign or in endless mode.",
    },
    {
        id = "GB_T_KEG", nr = 2, rarity = "rare",
        art = ASSET .. "gb_keg", box = { 128, 128, 14, 4, 114, 124 },
        need = { achievement = "GB_CHAIN_SILBER" },
        title_de = "Das gesellige Pulverfass",
        hint_de  = "Allein macht es nur Krach. In Gesellschaft wird ein Fest daraus.",
        desc_de  = "Zünde 5 Bomben oder Pulverfässer in einer Kettenreaktion.",
        title_en = "The Sociable Powder Keg",
        hint_en  = "On its own it just makes noise. In company it becomes a party.",
        desc_en  = "Set off 5 bombs or powder kegs in a single chain reaction.",
    },
    {
        id = "GB_T_RATKING", nr = 3, rarity = "rare",
        art = ASSET .. "gb_boss_ratking", box = { 256, 256, 13, 11, 243, 247 },
        need = { achievement = "GB_LEVEL_BRONZE" },
        title_de = "Der Rattenkönig im Exil",
        hint_de  = "Sein Reich war klein, dunkel und voller Kisten. Jetzt hat er wenigstens Aussicht.",
        desc_de  = "Besiege den Rattenkönig (Kampagne, Level 10).",
        title_en = "The Rat King in Exile",
        hint_en  = "His realm was small, dark and full of crates. At least now he has a view.",
        desc_en  = "Defeat the Rat King (campaign, level 10).",
    },
    {
        id = "GB_T_OGRE", nr = 4, rarity = "epic",
        art = ASSET .. "gb_boss_powderogre", box = { 256, 256, 10, 13, 246, 247 },
        need = { achievement = "GB_LEVEL_SILBER" },
        title_de = "Der Oger mit dem heiklen Rucksack",
        hint_de  = "Er trägt den Sprengstoff auf dem Rücken. Das hielt er lange für eine gute Idee.",
        desc_de  = "Besiege den Pulveroger (Kampagne, Level 20).",
        title_en = "The Ogre with the Delicate Backpack",
        hint_en  = "He carries the explosives on his back. For a long time he thought that was clever.",
        desc_en  = "Defeat the Powder Ogre (campaign, level 20).",
    },
    {
        id = "GB_T_OVERSEER", nr = 5, rarity = "legendary",
        art = ASSET .. "gb_boss_overseer", box = { 256, 256, 10, 25, 246, 247 },
        need = { achievement = "GB_LEVEL_GOLD" },
        title_de = "Der Oberaufseher",
        hint_de  = "Er hat jede Schicht überwacht. Nur seine eigene Kündigung kam überraschend.",
        desc_de  = "Besiege den Oberaufseher (Kampagne, Level 40).",
        title_en = "The Overseer",
        hint_en  = "He kept an eye on every shift. Only his own dismissal came as a surprise.",
        desc_en  = "Defeat the Overseer (campaign, level 40).",
    },
})

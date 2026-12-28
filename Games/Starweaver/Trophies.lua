--[[
    ArcadiaNexus – Games/Starweaver/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §23).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Starweaver\\assets\\"

ArcadiaNexus.RegisterTrophies("STARWEAVER", {
    {
        id = "SW_T_STAR", nr = 1, rarity = "common",
        art = ASSET .. "sw_star_solved", box = { 128, 128, 9, 9, 119, 115 },
        need = { achievement = "SW_LEVELS_BRONZE" },
        title_de = "Stern am rechten Fleck",
        hint_de  = "Es gibt unzählige davon. Dieser weiß wenigstens, wo er hingehört.",
        desc_de  = "Löse Level 10 der Kampagne.",
        title_en = "Star in the Right Place",
        hint_en  = "There are countless others. At least this one knows where it belongs.",
        desc_en  = "Solve level 10 of the campaign.",
    },
    {
        id = "SW_T_ORION", nr = 2, rarity = "rare",
        art = ASSET .. "sw_const_orion", box = { 512, 512, 20, 11, 501, 478 },
        need = { stat = "clearedLevel", at = 40, difficulty = "campaign" },
        title_de = "Der Jäger am Faden",
        hint_de  = "Er jagt schon ewig über den Himmel. Eingefangen hat ihn erst ein Stück Garn.",
        desc_de  = "Enthülle das Sternbild Orion (Kampagne, Level 40).",
        title_en = "The Hunter on a Thread",
        hint_en  = "He has been hunting across the sky forever. All it took to catch him was some yarn.",
        desc_en  = "Reveal the constellation Orion (campaign, level 40).",
    },
    {
        id = "SW_T_WEAVER", nr = 3, rarity = "epic",
        art = ASSET .. "sw_weaver_muse", cheer = ASSET .. "sw_weaver_glow", box = { 256, 256, 34, 44, 234, 246 },
        need = { wins = 10, difficulty = "hard" },
        title_de = "Die Sternenweberin",
        hint_de  = "Wo andere einen Knoten sehen, fängt für sie der gemütliche Teil an.",
        desc_de  = "Löse 10 Chaos-Rätsel auf Schwer.",
        title_en = "The Star Weaver",
        hint_en  = "Where others see a knot, she sees the cozy part of the evening.",
        desc_en  = "Solve 10 Chaos puzzles on Hard.",
    },
    {
        id = "SW_T_YSERA", nr = 4, rarity = "legendary",
        art = ASSET .. "sw_const_ysera", box = { 512, 512, 34, 20, 492, 498 },
        motion = "float",
        need = { achievement = "SW_STARS_GOLD" },
        title_de = "Yseras Drache",
        hint_de  = "Er schläft zwischen den Sternen. Wecken kann ihn nur, wer keinen einzigen übersieht.",
        desc_de  = "Sammle alle 300 Sterne in einem Spielstand.",
        title_en = "Ysera's Dragon",
        hint_en  = "It sleeps among the stars. Only someone who misses none of them can wake it.",
        desc_en  = "Collect all 300 stars in one save.",
    },
})

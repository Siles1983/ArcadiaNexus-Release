--[[
    ArcadiaNexus – Games/SlidingPuzzle/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §25).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\SlidingPuzzle\\assets\\"

ArcadiaNexus.RegisterTrophies("MOSAICOFAZEROTH", {
    {
        id = "SLP_T_PUZZLED", nr = 1, rarity = "common",
        art = ASSET .. "moa_mason_puzzled", box = { 256, 256, 54, 43, 213, 246 },
        need = { stat = "moves", at = 250 },
        title_de = "Die ratlose Steinmetzin",
        hint_de  = "Sie hat die Kachel links herum versucht, rechts herum und einmal mit gutem Zureden.",
        desc_de  = "Löse ein Mosaik mit mindestens 250 Zügen.",
        title_en = "The Baffled Stonemason",
        hint_en  = "She tried the tile from the left, from the right and once with kind words.",
        desc_en  = "Solve a mosaic in 250 moves or more.",
    },
    {
        id = "SLP_T_TILE", nr = 2, rarity = "common",
        art = ASSET .. "moa_trophy_tile", box = { 256, 256, 17, 8, 239, 248 },
        need = { achievement = "SLP_EASY_SILBER" },
        title_de = "Die Kachel, die immer im Weg lag",
        hint_de  = "Alle anderen saßen längst. Nur sie wollte noch ein bisschen spazieren gehen.",
        desc_de  = "Löse 5 Mosaike auf Einfach.",
        title_en = "The Tile That Was Always in the Way",
        hint_en  = "All the others were long in place. This one fancied another little walk.",
        desc_en  = "Solve 5 mosaics on Easy.",
    },
    {
        id = "SLP_T_CHISEL", nr = 3, rarity = "rare",
        art = ASSET .. "moa_trophy_chisel", box = { 256, 256, 30, 8, 248, 248 },
        need = { achievement = "SLP_LOW_MOVES_BRONZE" },
        title_de = "Meißel ohne Umwege",
        hint_de  = "Er trifft lieber einmal richtig als dreimal daneben.",
        desc_de  = "Löse ein Mosaik auf Einfach in höchstens 20 Zügen.",
        title_en = "Chisel Without Detours",
        hint_en  = "It would rather strike once and well than three times and wide.",
        desc_en  = "Solve a mosaic on Easy in at most 20 moves.",
    },
    {
        id = "SLP_T_MASON", nr = 4, rarity = "legendary",
        art = ASSET .. "moa_mason_check", cheer = ASSET .. "moa_mason_happy", box = { 256, 256, 28, 44, 217, 246 },
        need = { achievement = "SLP_5X5_MASTER_GOLD" },
        title_de = "Die Steinmetzin",
        hint_de  = "Sie ist selbst aus Stein. Trotzdem hast du sie zum Lächeln gebracht.",
        desc_de  = "Löse 3 Mosaike auf Schwer.",
        title_en = "The Stonemason",
        hint_en  = "She is made of stone herself. You still got a smile out of her.",
        desc_en  = "Solve 3 mosaics on Hard.",
    },
})

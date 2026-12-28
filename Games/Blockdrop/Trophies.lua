--[[
    ArcadiaNexus – Games/Blockdrop/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §5).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Blockdrop\\assets\\"

ArcadiaNexus.RegisterTrophies("BLOCKDROP", {
    {
        id = "BLD_T_FISH", nr = 1, rarity = "common",
        art = ASSET .. "bld_fish", box = { 128, 128, 4, 4, 124, 124 },
        need = { achievement = "BLD_PLAYED_BRONZE" },
        title_de = "Frischer Fisch von vorgestern",
        hint_de  = "Wer oft genug im Hafen aushilft, riecht irgendwann danach.",
        desc_de  = "Spiele 5 Partien.",
        title_en = "Fresh Fish from the Other Day",
        hint_en  = "Help out at the docks often enough and you start to smell of it.",
        desc_en  = "Play 5 games.",
    },
    {
        id = "BLD_T_BOMB", nr = 2, rarity = "rare",
        art = ASSET .. "bld_bomb", box = { 128, 128, 4, 4, 124, 124 },
        need = { achievement = "BLD_LINES_SILBER" },
        title_de = "Vorsicht, zerbrechlich",
        hint_de  = "Wo ständig aufgeräumt wird, fällt eine Kiste Sprengstoff kaum auf.",
        desc_de  = "Räume 60 Reihen in einer Partie.",
        title_en = "Handle with Care",
        hint_en  = "In a tidy hold, nobody notices one more crate of explosives.",
        desc_en  = "Clear 60 rows in a single game.",
    },
    {
        id = "BLD_T_CHEST", nr = 3, rarity = "epic",
        art = ASSET .. "bld_gold", box = { 128, 128, 4, 4, 124, 124 },
        need = { score = 20000 },
        title_de = "Die Truhe ohne Frachtbrief",
        hint_de  = "Niemand fragt, woher sie kommt. Ab einer gewissen Summe ist das höflich.",
        desc_de  = "Erreiche 20.000 Punkte in einer Partie.",
        title_en = "The Chest Without Papers",
        hint_en  = "Nobody asks where it came from. Above a certain sum, that is good manners.",
        desc_en  = "Score 20,000 points in a single game.",
    },
    {
        id = "BLD_T_BOSS", nr = 4, rarity = "legendary",
        art = ASSET .. "bld_boss_happy", cheer = ASSET .. "bld_boss_cheer", box = { 256, 256, 8, 8, 248, 247 },
        bust = true,
        need = { achievement = "BLD_LINES_GOLD" },
        title_de = "Der zufriedene Hafenmeister",
        hint_de  = "Gesehen hat ihn so noch niemand. Es heißt, dafür müsse das Deck sehr lange frei bleiben.",
        desc_de  = "Räume 120 Reihen in einer Partie.",
        title_en = "The Contented Harbormaster",
        hint_en  = "Nobody has ever seen him like this. They say the deck has to stay clear for a very long time.",
        desc_en  = "Clear 120 rows in a single game.",
    },
})

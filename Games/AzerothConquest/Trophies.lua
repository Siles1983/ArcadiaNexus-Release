--[[
    ArcadiaNexus – Games/AzerothConquest/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §11).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\AzerothConquest\\assets\\"

ArcadiaNexus.RegisterTrophies("AZEROTHCONQUEST", {
    {
        id = "AC_T_MURLOC", nr = 1, rarity = "common",
        art = ASSET .. "azc_admiral_easy", box = { 256, 256, 19, 41, 237, 247 },
        bust = true,
        need = { losses = 3 },
        title_de = "Kapitän mit nassen Füßen",
        hint_de  = "Mrglglgl! Frei übersetzt: Dein Boot hat da ein Loch.",
        desc_de  = "Verliere 3 Schlachten.",
        title_en = "Captain with Wet Feet",
        hint_en  = "Mrglglgl! Loosely translated: there is a hole in your boat.",
        desc_en  = "Lose 3 battles.",
    },
    {
        id = "AC_T_ORC", nr = 2, rarity = "rare",
        art = ASSET .. "azc_admiral_normal", box = { 256, 256, 8, 12, 248, 247 },
        bust = true,
        need = { wins = 10, difficulty = "normal" },
        title_de = "Die Veteranin mit dem Zirkel",
        hint_de  = "Sie misst den Abstand zum Feind. Er wird ihr langsam unangenehm klein.",
        desc_de  = "Gewinne 10 Schlachten auf Normal.",
        title_en = "The Veteran with the Compass",
        hint_en  = "She measures the distance to her enemy. It is getting uncomfortably short.",
        desc_en  = "Win 10 battles on Normal.",
    },
    {
        id = "AC_T_ADMIRAL", nr = 3, rarity = "epic",
        art = ASSET .. "azc_admiral_hard", box = { 256, 256, 8, 12, 248, 247 },
        bust = true,
        need = { wins = 10, difficulty = "hard" },
        title_de = "Der Großadmiral a. D.",
        hint_de  = "Er ist schon einmal untergegangen. Wiederholungen findet er geschmacklos.",
        desc_de  = "Gewinne 10 Schlachten auf Schwer.",
        title_en = "The Late Grand Admiral",
        hint_en  = "He has gone down before. He considers repeats to be in poor taste.",
        desc_en  = "Win 10 battles on Hard.",
    },
    {
        id = "AC_T_BOTTLE", nr = 4, rarity = "legendary",
        art = ASSET .. "azc_bottle", box = { 256, 256, 8, 56, 248, 248 },
        need = { stat = "hitRate", at = 45 },
        title_de = "Das Buddelschiff",
        hint_de  = "Das Meer ist groß, die Flasche klein. Wer trotzdem trifft, hat mitgedacht.",
        desc_de  = "Beende eine Schlacht mit mindestens 45 % Treffern.",
        title_en = "The Ship in a Bottle",
        hint_en  = "The sea is wide, the bottle small. If you still hit, you were paying attention.",
        desc_en  = "Finish a battle with at least 45% hits.",
    },
})

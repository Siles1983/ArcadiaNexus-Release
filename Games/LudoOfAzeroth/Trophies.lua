--[[
    ArcadiaNexus – Games/LudoOfAzeroth/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §29).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\LudoOfAzeroth\\assets\\"

ArcadiaNexus.RegisterTrophies("LOA", {
    {
        id = "LOA_T_SAD", nr = 1, rarity = "common",
        art = ASSET .. "loa_host_sad", box = { 256, 256, 14, 19, 242, 248 },
        need = { losses = 3 },
        title_de = "Die mitfühlende Spielzeugmacherin",
        hint_de  = "Kurz vor dem Ziel vom Brett geschubst. Sie reicht dir wortlos ein Taschentuch.",
        desc_de  = "Verliere 3 Partien.",
        title_en = "The Sympathetic Toymaker",
        hint_en  = "Knocked off the board just before the finish. She hands you a handkerchief without a word.",
        desc_en  = "Lose 3 games.",
    },
    {
        id = "LOA_T_LION", nr = 2, rarity = "common",
        art = ASSET .. "loa_piece_1", box = { 128, 128, 8, 4, 122, 122 },
        need = { achievement = "LOA_WINS_BRONZE" },
        title_de = "Löwe auf Holzfuß",
        hint_de  = "Er brüllt nicht. Er wartet nur auf die Sechs.",
        desc_de  = "Gewinne 3 Partien.",
        title_en = "Lion on a Wooden Base",
        hint_en  = "He doesn't roar. He is just waiting for a six.",
        desc_en  = "Win 3 games.",
    },
    {
        id = "LOA_T_FOX", nr = 3, rarity = "rare",
        art = ASSET .. "loa_piece_2", box = { 128, 128, 23, 4, 123, 122 },
        need = { wins = 5, difficulty = "ai_3" },
        title_de = "Fuchs mit Vorfahrt",
        hint_de  = "Drei Gegner hielten ihn für Dekoration. Das war ihm sehr recht.",
        desc_de  = "Gewinne 5 Partien gegen drei Gegner.",
        title_en = "Fox with the Right of Way",
        hint_en  = "Three opponents took him for decoration. He didn't mind at all.",
        desc_en  = "Win 5 games against three opponents.",
    },
    {
        id = "LOA_T_HOST", nr = 4, rarity = "epic",
        art = ASSET .. "loa_host_calm", cheer = ASSET .. "loa_host_cheer", box = { 256, 256, 14, 20, 242, 248 },
        need = { achievement = "LOA_WINS_GOLD" },
        title_de = "Die Spielzeugmacherin",
        hint_de  = "Jede Figur im Laden hat sie selbst bemalt. Die mit dem Farbklecks mag sie am liebsten.",
        desc_de  = "Gewinne 30 Partien.",
        title_en = "The Toymaker",
        hint_en  = "She painted every piece in the shop herself. The one with the smudge is her favorite.",
        desc_en  = "Win 30 games.",
    },
})

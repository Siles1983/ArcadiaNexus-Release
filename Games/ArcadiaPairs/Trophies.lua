--[[
    ArcadiaNexus – Games/ArcadiaPairs/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §1).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArcadiaPairs\\assets\\"

ArcadiaNexus.RegisterTrophies("ARCADIAPAIRS", {
    {
        id = "AP_T_CANDLES", nr = 1, rarity = "common",
        art = ASSET .. "ap_motif_01", box = { 256, 256, 45, 44, 211, 212 },
        need = { achievement = "AP_WINS_BRONZE" },
        title_de = "Leuchter der Stammgäste",
        hint_de  = "Wer öfter zu Besuch kommt, darf irgendwann das Licht anlassen.",
        desc_de  = "Gewinne 5 Partien.",
        title_en = "The Regulars' Candelabra",
        hint_en  = "Drop by often enough and they let you leave the lights on.",
        desc_en  = "Win 5 games.",
    },
    {
        id = "AP_T_HOURGLASS", nr = 2, rarity = "common",
        art = ASSET .. "ap_motif_23", box = { 256, 256, 66, 44, 190, 212 },
        need = { losses = 1 },
        title_de = "Die unbestechliche Sanduhr",
        hint_de  = "Der Sand hat noch jeden Streit gewonnen. Lass ihm die Freude.",
        desc_de  = "Verliere eine Partie, gegen die Uhr oder gegen einen Mitspieler.",
        title_en = "The Incorruptible Hourglass",
        hint_en  = "Sand has never lost an argument. Let it have this one.",
        desc_en  = "Lose a game, against the clock or another player.",
    },
    {
        id = "AP_T_ORB", nr = 3, rarity = "rare",
        art = ASSET .. "ap_motif_09", box = { 256, 256, 60, 44, 196, 212 },
        need = { wins = 1, difficulty = "hard" },
        title_de = "Kugel der Vorahnung",
        hint_de  = "Vierundsechzig Geheimnisse, ein Tisch und kein Spickzettel.",
        desc_de  = "Gewinne eine Partie auf Schwer.",
        title_en = "Orb of Foreboding",
        hint_en  = "Sixty-four secrets, one table and no cheat sheet.",
        desc_en  = "Win a game on Hard.",
    },
    {
        id = "AP_T_STEWARD", nr = 4, rarity = "epic",
        art = ASSET .. "ap_steward_calm", cheer = ASSET .. "ap_steward_cheer", motion = "float",
        box = { 256, 256, 57, 12, 199, 244 },
        need = { achievement = "AP_EFFICIENT_SILBER" },
        title_de = "Der Haushofmeister",
        hint_de  = "Er bedient nur Gäste, die nicht zweimal fragen.",
        desc_de  = "Gewinne mit höchstens 1,5-mal so vielen Zügen wie Paaren.",
        title_en = "The Steward",
        hint_en  = "He only serves guests who never ask twice.",
        desc_en  = "Win using at most 1.5 times as many moves as there are pairs.",
    },
    {
        id = "AP_T_CROWN", nr = 5, rarity = "legendary",
        art = ASSET .. "ap_motif_27", box = { 256, 256, 44, 63, 212, 193 },
        need = { score = 120, difficulty = "hard" },
        title_de = "Krone des Elefanten",
        hint_de  = "Man sagt, graue Riesen vergessen nie. Karazhan hätte gern einen Beweis.",
        desc_de  = "Erreiche auf Schwer 120 Punkte (höchstens 53 Züge).",
        title_en = "Crown of the Elephant",
        hint_en  = "They say gray giants never forget. Karazhan would like some proof.",
        desc_en  = "Score 120 points on Hard (at most 53 moves).",
    },
})

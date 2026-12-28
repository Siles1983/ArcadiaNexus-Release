--[[
    ArcadiaNexus – Games/ZaralekDive/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §13).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ZaralekDive\\assets\\"

ArcadiaNexus.RegisterTrophies("ZARALEKDIVE", {
    {
        id = "ZD_T_CRYSTAL", nr = 1, rarity = "common",
        art = ASSET .. "zd_crystal", box = { 128, 128, 22, 13, 106, 114 },
        need = { achievement = "ZD_CRYSTALS_BRONZE" },
        title_de = "Kristall im Vorbeiflug",
        hint_de  = "Anhalten kann hier niemand. Einstecken schon.",
        desc_de  = "Sammle insgesamt 25 Kristalle.",
        title_en = "Drive-By Crystal",
        hint_en  = "Nobody can stop here. Pocketing things is another matter.",
        desc_en  = "Collect 25 crystals in total.",
    },
    {
        id = "ZD_T_SPIKE", nr = 2, rarity = "rare",
        art = ASSET .. "zd_stalactite_hang", box = { 256, 256, 0, 0, 256, 256 },
        hang = true,
        need = { achievement = "ZD_EARLY_GOLD" },
        title_de = "Stalaktit mit Drachenabdruck",
        hint_de  = "Er hängt seit tausend Jahren da. Man kann ihn eigentlich nicht übersehen.",
        desc_de  = "Stürze auf den ersten 20 Metern ab, nachdem du schon einmal 1.500 Meter geschafft hast.",
        title_en = "Stalactite with a Dragon-Shaped Dent",
        hint_en  = "It has hung there for a thousand years. You can't really miss it.",
        desc_en  = "Crash within the first 20 metres after having reached 1,500 metres before.",
    },
    {
        id = "ZD_T_FLAME", nr = 3, rarity = "epic",
        art = ASSET .. "zd_flame_2", box = { 256, 256, 0, 0, 256, 256 },
        motion = "flicker", frames = { ASSET .. "zd_flame_1", ASSET .. "zd_flame_2", ASSET .. "zd_flame_3" },
        need = { achievement = "ZD_DIVE_GOLD" },
        title_de = "Die gezähmte Schattenflamme",
        hint_de  = "Bremsen gilt in der Höhle als Aberglaube.",
        desc_de  = "Fliege 250 Meter am Stück mit fünffachem Schwung.",
        title_en = "The Tamed Shadowflame",
        hint_en  = "In the cavern, braking is considered a superstition.",
        desc_en  = "Fly 250 metres in a row at ×5.",
    },
    {
        id = "ZD_T_DRAGON", nr = 4, rarity = "legendary",
        art = ASSET .. "zd_trophy_dragon", box = { 256, 256, 24, 45, 232, 164 },
        motion = "float",
        need = { achievement = "ZD_SCORE_GOLD" },
        title_de = "Der Drache mit nur einem Knopf",
        hint_de  = "Andere Drachen brauchen Zügel, Sattel und Ausreden.",
        desc_de  = "Erreiche 10.000 Punkte in einem Flug.",
        title_en = "The One-Button Dragon",
        hint_en  = "Other dragons need reins, a saddle and excuses.",
        desc_en  = "Score 10,000 points in one flight.",
    },
})

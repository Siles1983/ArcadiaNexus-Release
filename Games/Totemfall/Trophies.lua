--[[
    ArcadiaNexus – Games/Totemfall/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §12).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Totemfall\\assets\\"

ArcadiaNexus.RegisterTrophies("TOTEMFALL", {
    {
        id = "TF_T_IMP", nr = 1, rarity = "common",
        art = ASSET .. "tf_enemy_imp", box = { 256, 256, 29, 42, 230, 232 },
        need = { losses = 1 },
        title_de = "Der Wichtel, der durchkam",
        hint_de  = "Alle haben auf den Großen geachtet. Er hat freundlich gewinkt.",
        desc_de  = "Verliere ein Level, nachdem mindestens die Hälfte der Wellen geschafft war.",
        title_en = "The Imp That Got Through",
        hint_en  = "Everyone was watching the big one. He waved politely.",
        desc_en  = "Lose a level after at least half of its waves.",
    },
    {
        id = "TF_T_WATER", nr = 2, rarity = "common",
        art = ASSET .. "tf_totem_water_3", box = { 256, 256, 44, 30, 213, 240 },
        need = { achievement = "TF_LEVELS_BRONZE" },
        title_de = "Totem mit nassen Händen",
        hint_de  = "Vor dem Donner kommt der Regen. Schamanen nennen das Vorbereitung.",
        desc_de  = "Schaffe Level 4.",
        title_en = "Totem with Wet Hands",
        hint_en  = "Before the thunder comes the rain. Shamans call it preparation.",
        desc_en  = "Clear level 4.",
    },
    {
        id = "TF_T_EARTH", nr = 3, rarity = "rare",
        art = ASSET .. "tf_totem_earth_3", box = { 256, 256, 41, 28, 217, 238 },
        need = { achievement = "TF_BOOM_GOLD" },
        title_de = "Das unschuldige Erdtotem",
        hint_de  = "Es hat nichts gehört. Orgrimmar schon.",
        desc_de  = "Triff mit einer einzigen Eruption mindestens acht Dämonen.",
        title_en = "The Innocent Earth Totem",
        hint_en  = "It didn't hear a thing. Orgrimmar did.",
        desc_en  = "Hit at least eight demons with a single eruption.",
    },
    {
        id = "TF_T_LORD", nr = 4, rarity = "epic",
        art = ASSET .. "tf_enemy_boss", box = { 256, 256, 20, 24, 241, 234 },
        need = { achievement = "TF_LEVELS_GOLD" },
        title_de = "Verdammnislord im Ruhestand",
        hint_de  = "Er wollte durch das Portal. Jetzt steht er eben hier.",
        desc_de  = "Schaffe Level 12.",
        title_en = "Retired Doomlord",
        hint_en  = "He wanted to get through the portal. Now he stands here instead.",
        desc_en  = "Clear level 12.",
    },
    {
        id = "TF_T_AIR", nr = 5, rarity = "legendary",
        art = ASSET .. "tf_totem_air_3", box = { 256, 256, 39, 27, 217, 238 },
        motion = "float",
        need = { achievement = "TF_STARS_GOLD" },
        title_de = "Totem des aufgeräumten Himmels",
        hint_de  = "Die Elemente sind selten einer Meinung. Über dich schon.",
        desc_de  = "Sammle alle 36 Sterne in einem Spielstand.",
        title_en = "Totem of the Tidy Sky",
        hint_en  = "The elements rarely agree on anything. They do about you.",
        desc_en  = "Collect all 36 stars in one save.",
    },
})

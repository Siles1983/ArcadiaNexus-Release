--[[
    ArcadiaNexus – Games/AzerothJewels/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §26).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\AzerothJewels\\assets\\"

ArcadiaNexus.RegisterTrophies("AZEROTHJEWELS", {
    {
        id = "AJ_T_SHOCK", nr = 1, rarity = "common",
        art = ASSET .. "aj_jeweler_shocked", box = { 256, 256, 31, 41, 228, 247 },
        need = { losses = 5 },
        title_de = "Der entsetzte Juwelier",
        hint_de  = "Ihm sind die Züge ausgegangen, dann die Worte.",
        desc_de  = "Scheitere 5-mal, in der Kampagne oder im Endlos-Modus.",
        title_en = "The Horrified Jeweler",
        hint_en  = "First he ran out of moves, then out of words.",
        desc_en  = "Fail 5 times, in the campaign or in endless mode.",
    },
    {
        id = "AJ_T_HEART", nr = 2, rarity = "common",
        art = ASSET .. "aj_gem_red", box = { 128, 128, 3, 8, 125, 125 },
        need = { achievement = "AJ_LEVELS_BRONZE" },
        title_de = "Herz aus Rubin",
        hint_de  = "Es ist hart, kalt und trotzdem ein bisschen rührselig.",
        desc_de  = "Schließe 5 Level ab.",
        title_en = "Heart of Ruby",
        hint_en  = "It is hard and cold, and still a little sentimental.",
        desc_en  = "Complete 5 levels.",
    },
    {
        id = "AJ_T_ICE", nr = 3, rarity = "rare",
        art = ASSET .. "aj_ice_cracked", box = { 128, 128, 4, 4, 124, 124 },
        need = { achievement = "AJ_OBSTACLE_SILBER" },
        title_de = "Eis mit Sprung",
        hint_de  = "Es wollte nur seine Ruhe. Nebenan wurde leider gefeiert.",
        desc_de  = "Zerstöre 100 Eisblöcke.",
        title_en = "Ice with a Crack",
        hint_en  = "It only wanted some peace. Unfortunately, there was a party next door.",
        desc_en  = "Destroy 100 ice blocks.",
    },
    {
        id = "AJ_T_JOKER", nr = 4, rarity = "epic",
        art = ASSET .. "aj_gem_wild", box = { 128, 128, 1, 1, 127, 127 },
        need = { achievement = "AJ_ENDLESS_SILBER" },
        title_de = "Der Stein, der zu allem passt",
        hint_de  = "Er hat keine eigene Meinung. Auf langen Reisen ist das sehr angenehm.",
        desc_de  = "Erreiche Endlos-Welle 15.",
        title_en = "The Stone That Goes with Everything",
        hint_en  = "It has no opinion of its own. On long journeys that is rather pleasant.",
        desc_en  = "Reach endless wave 15.",
    },
    {
        id = "AJ_T_JEWELER", nr = 5, rarity = "legendary",
        art = ASSET .. "aj_jeweler_check", cheer = ASSET .. "aj_jeweler_happy", box = { 256, 256, 27, 41, 229, 247 },
        need = { achievement = "AJ_STARS_GOLD" },
        title_de = "Der Juwelier aus Kul Tiras",
        hint_de  = "Hände wie Anker, Pinzette wie eine Nadel. Einen Makel findet er immer, nur bei dir nicht.",
        desc_de  = "Sammle insgesamt 250 Sterne.",
        title_en = "The Jeweler from Kul Tiras",
        hint_en  = "Hands like anchors, tweezers like a needle. He always finds a flaw, just not in your work.",
        desc_en  = "Collect 250 stars in total.",
    },
})

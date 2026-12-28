local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/Trophies.lua
-- Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §42).
-- Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\WorkWork\\assets\\"

ArcadiaNexus.RegisterTrophies("WORKWORK", {
    {
        id = "WW_T_GRUMM", nr = 1, rarity = "common",
        art = ASSET .. "ww_trophy_peon", cheer = ASSET .. "ww_trophy_peon_cheer", box = { 256, 256, 51, 45, 204, 249 },
        need = { achievement = "WW_STRIKES_BRONZE" },
        title_de = "Grumm mit dem Hammer",
        hint_de  = "Er fragt jeden Morgen, ob es Arbeit gibt. Die Antwort freut ihn jedes Mal.",
        desc_de  = "Schlage insgesamt 1.000-mal auf den Amboss.",
        title_en = "Grumm with the Hammer",
        hint_en  = "Every morning he asks if there is work. The answer makes him happy every time.",
        desc_en  = "Strike the anvil 1,000 times in total.",
    },
    {
        id = "WW_T_FLITZ", nr = 2, rarity = "rare",
        art = ASSET .. "ww_trophy_courier", cheer = ASSET .. "ww_trophy_courier_cheer", box = { 256, 256, 85, 86, 190, 249 },
        need = { achievement = "WW_RUSH_SILBER" },
        title_de = "Flitz, der Kurier",
        hint_de  = "Es ist immer eilig, sagt er. Trinkgeld nimmt er trotzdem in aller Ruhe.",
        desc_de  = "Nimm insgesamt 100 Eilaufträge an.",
        title_en = "Flitz, the Courier",
        hint_en  = "It is always urgent, he says. He still takes his time with the tip.",
        desc_en  = "Accept 100 rush orders in total.",
    },
    {
        id = "WW_T_STEAM", nr = 3, rarity = "rare",
        art = ASSET .. "ww_st_steam_2", box = { 256, 256, 25, 26, 231, 249 },
        need = { achievement = "WW_LEVEL_SILBER" },
        title_de = "Dampfhammer unter Hochdruck",
        hint_de  = "Das Pfeifen ist normal. Beim Klappern sollte man einen Schritt zurücktreten.",
        desc_de  = "Bringe eine Station auf Stufe 1.000.",
        title_en = "Steam Hammer Under Pressure",
        hint_en  = "The whistling is normal. Once it starts rattling, take a step back.",
        desc_en  = "Bring a station to level 1,000.",
    },
    {
        id = "WW_T_RACK", nr = 4, rarity = "epic",
        art = ASSET .. "ww_st_rack_2", box = { 256, 256, 16, 25, 240, 248 },
        need = { achievement = "WW_EARN_GOLD" },
        title_de = "Waffenständer der Meisterschmiede",
        hint_de  = "Jedes Stück ist unverkäuflich. Das hat Grumm nur leider zu spät gelesen.",
        desc_de  = "Verdiene 1 Billiarde Schmiedemarken in einer Schmiede.",
        title_en = "Weapon Rack of the Master Forge",
        hint_en  = "None of the pieces are for sale. Sadly, Grumm read the sign too late.",
        desc_en  = "Earn 1 quadrillion Forge Marks in one forge.",
    },
})

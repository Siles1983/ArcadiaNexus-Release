--[[
    ArcadiaNexus – Games/Kegfall/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §28).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Kegfall\\assets\\"

ArcadiaNexus.RegisterTrophies("KEGFALL", {
    {
        id = "KF_T_BROKEN", nr = 1, rarity = "common",
        art = ASSET .. "kf_keg_broken", box = { 128, 128, 0, 0, 128, 128 },
        need = { stat = "hits", at = 2 },
        title_de = "Fass mit Kopfschmerzen",
        hint_de  = "Es kam um die Ecke, und da standest du. Es tat euch beiden leid.",
        desc_de  = "Kassiere in einem Level oder Endlos-Lauf 2 Treffer.",
        title_en = "Barrel with a Headache",
        hint_en  = "It came around the corner, and there you were. You both felt sorry about it.",
        desc_en  = "Take 2 hits in a single level or endless run.",
    },
    {
        id = "KF_T_HOP", nr = 2, rarity = "common",
        art = ASSET .. "kf_hop", box = { 128, 128, 14, 15, 114, 125 },
        need = { achievement = "KF_LEVEL_BRONZE" },
        title_de = "Der entlaufene Hopfensack",
        hint_de  = "Er lag gut sichtbar auf der höchsten Etage. Natürlich lag er dort.",
        desc_de  = "Schaffe die erste Halle der Kampagne.",
        title_en = "The Runaway Sack of Hops",
        hint_en  = "It lay in plain sight on the very top floor. Of course it did.",
        desc_en  = "Complete the first hall of the campaign.",
    },
    {
        id = "KF_T_CART", nr = 3, rarity = "rare",
        art = ASSET .. "kf_cart", box = { 160, 160, 2, 35, 158, 156 },
        need = { achievement = "KF_STEER_SILBER" },
        title_de = "Karren mit fester Route",
        hint_de  = "Er fährt nirgendwohin. Die Fässer kommen von selbst, wenn man sie höflich umleitet.",
        desc_de  = "Zerschlage oder verlade 100 umgelenkte Fässer.",
        title_en = "Cart with a Fixed Route",
        hint_en  = "It goes nowhere at all. The barrels come by themselves if you redirect them politely.",
        desc_en  = "Smash or load 100 redirected barrels.",
    },
    {
        id = "KF_T_GNOME", nr = 4, rarity = "epic",
        art = ASSET .. "kf_gnome_front", box = { 256, 256, 30, 5, 226, 251 },
        need = { achievement = "KF_ENDLESS_SILBER" },
        title_de = "Der Gnom mit dem Kochtopf",
        hint_de  = "Der Topf war fürs Abendessen gedacht. Dann fing es an, Fässer zu regnen.",
        desc_de  = "Schaffe 10 Level in einem Endlos-Lauf.",
        title_en = "The Gnome with the Cooking Pot",
        hint_en  = "The pot was meant for dinner. Then it started raining barrels.",
        desc_en  = "Complete 10 levels in one endless run.",
    },
    {
        id = "KF_T_BREW", nr = 5, rarity = "legendary",
        art = ASSET .. "kf_brewmistress_order", cheer = ASSET .. "kf_brewmistress_joy", box = { 512, 512, 16, 40, 496, 512 },
        need = { achievement = "KF_STARS_GOLD" },
        title_de = "Die Braumeisterin",
        hint_de  = "Ihr Löffel hat schon viele angetrieben. Jetzt rührt sie damit wieder Suppe.",
        desc_de  = "Sammle alle 72 Sterne in einem Spielstand.",
        title_en = "The Brewmistress",
        hint_en  = "Her spoon has driven many to work. Now she stirs soup with it again.",
        desc_en  = "Collect all 72 stars in one save.",
    },
})

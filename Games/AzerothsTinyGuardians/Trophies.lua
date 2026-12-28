--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §48).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\AzerothsTinyGuardians\\assets\\"

ArcadiaNexus.RegisterTrophies("AZEROTHTINYGUARDIANS", {
    {
        id = "ATG_T_BASKET", nr = 1, rarity = "common",
        art = ASSET .. "atg_bed", box = { 560, 240, 12, 60, 548, 224 },
        need = { achievement = "ATG_FIRST_ADOPT_BRONZE" },
        title_de = "Leeres Körbchen, frisch bezogen",
        hint_de  = "Es ist gemütlich, warm und viel zu ordentlich. Da fehlt doch jemand.",
        desc_de  = "Adoptiere ein Tier.",
        title_en = "Empty Basket, Freshly Made",
        hint_en  = "It is cozy, warm and far too tidy. Someone is missing.",
        desc_en  = "Adopt a pet.",
    },
    {
        id = "ATG_T_COLLAR", nr = 2, rarity = "rare",
        art = ASSET .. "atg_trophy_collar", box = { 256, 256, 20, 8, 236, 248 },
        need = { achievement = "ATG_FIRST_ADULT_BRONZE" },
        title_de = "Zu klein gewordenes Halsband",
        hint_de  = "Gestern hat es noch gepasst. Sagt zumindest, wer es nicht hergeben will.",
        desc_de  = "Ziehe ein Tier groß.",
        title_en = "Outgrown Collar",
        hint_en  = "It still fit yesterday. At least that is what someone says who won't part with it.",
        desc_en  = "Raise a pet to adulthood.",
    },
    {
        id = "ATG_T_BLANKET", nr = 3, rarity = "epic",
        art = ASSET .. "atg_trophy_blanket", box = { 256, 256, 9, 8, 246, 248 },
        need = { achievement = "ATG_COLLECTOR_6_BRONZE" },
        title_de = "Flickendecke für sechs",
        hint_de  = "Jeder hat einen Flicken beigesteuert. Der Murloc seinen leider feucht.",
        desc_de  = "Besitze alle sechs Tierarten gleichzeitig.",
        title_en = "Patchwork Blanket for Six",
        hint_en  = "Everyone contributed a patch. Sadly, the murloc's was still wet.",
        desc_en  = "Own all six kinds of pets at the same time.",
    },
    {
        id = "ATG_T_SCALE", nr = 4, rarity = "epic",
        art = ASSET .. "atg_trophy_scale", box = { 256, 256, 8, 8, 247, 248 },
        need = { achievement = "ATG_BALANCED_BRONZE" },
        title_de = "Die Waage der Gelassenheit",
        hint_de  = "Links der Ball, rechts das Kissen. Wer beides gleich gern hat, regt sich über nichts mehr auf.",
        desc_de  = "Ziehe ein Tier mit ausgeglichenem Wesen groß.",
        title_en = "The Scale of Serenity",
        hint_en  = "The ball on the left, the pillow on the right. Those who like both equally no longer get upset about anything.",
        desc_en  = "Raise a pet with a balanced nature to adulthood.",
    },
})

--[[
    ArcadiaNexus – Games/Backgammon/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §32).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Backgammon\\assets\\"

ArcadiaNexus.RegisterTrophies("BACKGAMMON", {
    {
        id = "BGM_T_WINCE", nr = 1, rarity = "common",
        art = ASSET .. "bgm_trader_wince", box = { 512, 512, 19, 93, 493, 492 },
        need = { losses = 3 },
        title_de = "Die Händlerin, die nicht hinsehen kann",
        hint_de  = "Sie hält sich die Augen zu. Durch die Ohren sieht sie es trotzdem.",
        desc_de  = "Verliere 3 Partien.",
        title_en = "The Trader Who Can't Watch",
        hint_en  = "She covers her eyes. Somehow her ears still see it.",
        desc_en  = "Lose 3 games.",
    },
    {
        id = "BGM_T_SUN", nr = 2, rarity = "common",
        art = ASSET .. "bgm_stone_ivory", box = { 128, 128, 4, 4, 124, 124 },
        need = { achievement = "BGM_WINS_BRONZE" },
        title_de = "Sonne aus Elfenbein",
        hint_de  = "Sie wandert jede Nacht über den Teppich. Morgens ist sie dann erstaunlich müde.",
        desc_de  = "Gewinne 3 Partien gegen die KI.",
        title_en = "Sun of Ivory",
        hint_en  = "It wanders across the carpet every night. By morning it is surprisingly tired.",
        desc_en  = "Win 3 games against the AI.",
    },
    {
        id = "BGM_T_DIE", nr = 3, rarity = "rare",
        art = ASSET .. "bgm_die_6", box = { 128, 128, 5, 5, 123, 123 },
        need = { achievement = "BGM_GAMMON_SILBER" },
        title_de = "Der Würfel aus dem Wüstensand",
        hint_de  = "Er schwört, nicht gezinkt zu sein. Dein Gegner packte gerade erst aus, da warst du fertig.",
        desc_de  = "Gewinne 5-mal, bevor dein Gegner einen Stein abgetragen hat.",
        title_en = "The Die from the Desert Sand",
        hint_en  = "It swears it isn't loaded. Your opponent was still unpacking when you were done.",
        desc_en  = "Win 5 games before your opponent has borne off a single checker.",
    },
    {
        id = "BGM_T_MOON", nr = 4, rarity = "epic",
        art = ASSET .. "bgm_stone_obsidian", box = { 128, 128, 5, 5, 123, 123 },
        need = { achievement = "BGM_MASTER_SILBER" },
        title_de = "Mond hinter dem Zelt",
        hint_de  = "Er hat schon viele Meister kommen sehen. Und jetzt auch einige gehen.",
        desc_de  = "Besiege den Meister 10-mal.",
        title_en = "Moon Behind the Tent",
        hint_en  = "It has seen many masters come. And now it has seen some of them go.",
        desc_en  = "Defeat the Master 10 times.",
    },
    {
        id = "BGM_T_TRADER", nr = 5, rarity = "legendary",
        art = ASSET .. "bgm_trader_calm", cheer = ASSET .. "bgm_trader_cheer", box = { 512, 512, 28, 24, 484, 492 },
        need = { achievement = "BGM_MASTER_GOLD" },
        title_de = "Die Händlerin aus Vol'dun",
        hint_de  = "Sie verkauft fast alles, auch gute Ratschläge. Dir hat sie keinen mehr angeboten.",
        desc_de  = "Besiege den Meister 25-mal.",
        title_en = "The Trader from Vol'dun",
        hint_en  = "She sells almost anything, even good advice. She stopped offering you any.",
        desc_en  = "Defeat the Master 25 times.",
    },
})

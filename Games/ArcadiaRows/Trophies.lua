--[[
    ArcadiaNexus – Games/ArcadiaRows/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §4).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArcadiaRows\\assets\\"

ArcadiaNexus.RegisterTrophies("ARCADIAROWS", {
    {
        id = "AR_T_TROGG", nr = 1, rarity = "common",
        art = ASSET .. "ar_foe_trogg", box = { 256, 256, 15, 20, 242, 247 },
        need = { losses = 5 },
        title_de = "Der Trogg mit dem feinen Gaumen",
        hint_de  = "Er prüft jede Münze mit den Zähnen. Deine schmecken ihm besonders.",
        desc_de  = "Verliere 5 Partien.",
        title_en = "The Trogg with the Refined Palate",
        hint_en  = "He tests every coin with his teeth. He is especially fond of yours.",
        desc_en  = "Lose 5 games.",
    },
    {
        id = "AR_T_COIN", nr = 2, rarity = "common",
        art = ASSET .. "ar_coin_gold", box = { 256, 256, 10, 10, 246, 246 },
        need = { achievement = "AR_WINS_BRONZE" },
        title_de = "Die erste ehrliche Münze",
        hint_de  = "In Eisenschmiede zählt nicht, was du einwirfst, sondern wo.",
        desc_de  = "Gewinne 5 Partien.",
        title_en = "The First Honest Coin",
        hint_en  = "In Ironforge it is not what you drop in that counts, but where.",
        desc_en  = "Win 5 games.",
    },
    {
        id = "AR_T_LOCK", nr = 3, rarity = "rare",
        art = ASSET .. "ar_lock_open", box = { 128, 128, 27, 10, 120, 119 },
        need = { achievement = "AR_POP_SILBER" },
        title_de = "Schloss mit Hintertür",
        hint_de  = "Von oben kann jeder. Kenner denken auch an den Keller.",
        desc_de  = "Gewinne 10 Partien, in denen du Pop-out genutzt hast.",
        title_en = "Lock with a Back Door",
        hint_en  = "Anyone can come from above. Experts remember the cellar.",
        desc_en  = "Win 10 games in which you used pop-out.",
    },
    {
        id = "AR_T_GNOME", nr = 4, rarity = "rare",
        art = ASSET .. "ar_foe_gnome", box = { 256, 256, 15, 20, 242, 247 },
        need = { achievement = "AR_PUZZLE_SILBER" },
        title_de = "Der Tüftler im Ruhestand",
        hint_de  = "Er löst Probleme, die ohne ihn niemand hätte. Hilf ihm ein wenig.",
        desc_de  = "Löse 25 Stellungen.",
        title_en = "The Retired Tinkerer",
        hint_en  = "He solves problems nobody would have without him. Lend him a hand.",
        desc_en  = "Solve 25 puzzles.",
    },
    {
        id = "AR_T_DWARF", nr = 5, rarity = "epic",
        art = ASSET .. "ar_foe_dwarf", box = { 256, 256, 15, 20, 242, 247 },
        need = { wins = 10, difficulty = "hard" },
        title_de = "Die Dunkeleisenzwergin",
        hint_de  = "Ihr Blick hat schon Tresore zum Reden gebracht. Dich offenbar nicht.",
        desc_de  = "Gewinne 10 Partien gegen die schwere KI.",
        title_en = "The Dark Iron Dwarf",
        hint_en  = "Her stare has made vaults talk. Apparently not you.",
        desc_en  = "Win 10 games against the hard AI.",
    },
})

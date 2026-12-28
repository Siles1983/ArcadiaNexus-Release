--[[
    ArcadiaNexus – Games/AlchemistsSort/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §16).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\AlchemistsSort\\Assets\\"

ArcadiaNexus.RegisterTrophies("ALCHEMISTSSORT", {
    {
        id = "ALS_T_SHOCK", nr = 1, rarity = "common",
        art = ASSET .. "als_alchemist_shock", box = { 512, 512, 83, 53, 480, 493 },
        need = { stat = "moves", at = 100 },
        title_de = "Die entgeisterte Alchemistin",
        hint_de  = "Umgießen ist erlaubt. Irgendwann fängt sie allerdings an, leise mitzuzählen.",
        desc_de  = "Löse ein Rätsel mit mindestens 100 Zügen.",
        title_en = "The Appalled Alchemist",
        hint_en  = "Pouring back and forth is allowed. At some point she does start counting under her breath.",
        desc_en  = "Solve a puzzle in 100 moves or more.",
    },
    {
        id = "ALS_T_CORK", nr = 2, rarity = "common",
        art = ASSET .. "als_cork", box = { 160, 128, 8, 8, 152, 120 },
        need = { achievement = "ALS_SOLVED_BRONZE" },
        title_de = "Korken mit Vergangenheit",
        hint_de  = "Er hat schon vieles gerochen. Über das meiste schweigt er.",
        desc_de  = "Löse 10 Rätsel.",
        title_en = "Cork with a Past",
        hint_en  = "It has smelled a great many things. It keeps quiet about most of them.",
        desc_en  = "Solve 10 puzzles.",
    },
    {
        id = "ALS_T_BULB", nr = 3, rarity = "rare",
        art = ASSET .. "als_icon_hint", box = { 128, 128, 24, 8, 104, 120 },
        need = { achievement = "ALS_NOHELP_GOLD" },
        title_de = "Die ungefragte Glühbirne",
        hint_de  = "Sie hätte so gern geleuchtet. Du hast sie nie darum gebeten.",
        desc_de  = "Löse 10 Rätsel ohne Tipp, Rückgängig und Zusatzflasche.",
        title_en = "The Unasked Light Bulb",
        hint_en  = "It would have loved to shine. You never asked.",
        desc_en  = "Solve 10 puzzles without a hint, undo or the extra bottle.",
    },
    {
        id = "ALS_T_SPLASH", nr = 4, rarity = "epic",
        art = ASSET .. "als_fx_splash", box = { 128, 128, 4, 12, 124, 116 },
        need = { achievement = "ALS_MOVES_GOLD" },
        title_de = "Krone aus einem Spritzer",
        hint_de  = "Wer keinen Tropfen verschwendet, den krönt die Flüssigkeit selbst.",
        desc_de  = "Löse 10 Rätsel mit der kleinstmöglichen Zugzahl, ohne Zusatzflasche.",
        title_en = "A Crown Made of Splash",
        hint_en  = "Waste not a single drop and the liquid itself will crown you.",
        desc_en  = "Solve 10 puzzles in the minimum number of moves, without the extra bottle.",
    },
    {
        id = "ALS_T_ALCHEMIST", nr = 5, rarity = "legendary",
        art = ASSET .. "als_alchemist_focus", cheer = ASSET .. "als_alchemist_joy", box = { 512, 512, 84, 84, 480, 492 },
        need = { stat = "level", at = 250 },
        title_de = "Die Alchemistin",
        hint_de  = "Sie sortiert schon ihr halbes Leben lang. Endlich hält jemand mit.",
        desc_de  = "Löse Level 250 der Kampagne.",
        title_en = "The Alchemist",
        hint_en  = "She has been sorting for half her life. Finally somebody keeps up.",
        desc_en  = "Solve level 250 of the campaign.",
    },
})

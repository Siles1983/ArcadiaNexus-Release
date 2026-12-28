--[[
    ArcadiaNexus – Games/Solitaire/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §35).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Solitaire\\assets\\"

ArcadiaNexus.RegisterTrophies("SOLITAIRE", {
    {
        id = "SOL_T_RECYCLE", nr = 1, rarity = "common",
        art = ASSET .. "sol_recycle", box = { 128, 128, 15, 11, 113, 117 },
        need = { losses = 5 },
        title_de = "Der Pfeil, der im Kreis läuft",
        hint_de  = "Noch einmal durch den Stapel, vielleicht liegt es ja daran. Es lag nicht daran.",
        desc_de  = "Gib 5 Partien auf.",
        title_en = "The Arrow That Runs in Circles",
        hint_en  = "Once more through the deck, maybe that will help. It did not help.",
        desc_en  = "Give up 5 games.",
    },
    {
        id = "SOL_T_HEART", nr = 2, rarity = "common",
        art = ASSET .. "sol_suit_heart", box = { 128, 128, 13, 18, 115, 115 },
        need = { achievement = "SOL_FIRST_WIN_BRONZE" },
        title_de = "Ein Herz aus Treibholz",
        hint_de  = "Das Meer hat es angespült. Es passt genau auf eine Dame.",
        desc_de  = "Gewinne eine Partie.",
        title_en = "A Heart of Driftwood",
        hint_en  = "The sea washed it ashore. It fits a queen perfectly.",
        desc_en  = "Win a game.",
    },
    {
        id = "SOL_T_SPADE", nr = 3, rarity = "rare",
        art = ASSET .. "sol_suit_spade", box = { 128, 128, 15, 11, 113, 117 },
        need = { achievement = "SOL_WIN_1CARD_SILBER" },
        title_de = "Das geduldige Pik",
        hint_de  = "Karte für Karte, ganz ohne Eile. Draußen schneit es ohnehin.",
        desc_de  = "Gewinne 5 Partien mit einer Karte.",
        title_en = "The Patient Spade",
        hint_en  = "Card by card, no hurry at all. It is snowing outside anyway.",
        desc_en  = "Win 5 games drawing one card.",
    },
    {
        id = "SOL_T_DIAMOND", nr = 4, rarity = "epic",
        art = ASSET .. "sol_suit_diamond", box = { 128, 128, 21, 11, 107, 117 },
        need = { achievement = "SOL_ACTION_SCORE_GOLD" },
        title_de = "Karo mit Feinschliff",
        hint_de  = "Ihm ist Ordnung wichtig. Wer oft zurückrudert, verdirbt ihm die Laune.",
        desc_de  = "Erreiche 650 Aktionspunkte in einer Partie.",
        title_en = "A Polished Diamond",
        hint_en  = "It likes things tidy. Paddle back too often and you spoil its mood.",
        desc_en  = "Reach 650 action points in one game.",
    },
    {
        id = "SOL_T_TUSKARR", nr = 5, rarity = "legendary",
        art = ASSET .. "sol_tuskarr_watch", cheer = ASSET .. "sol_tuskarr_clap", box = { 256, 368, 10, 39, 245, 368 },
        bust = true,
        need = { achievement = "SOL_WIN_3CARD_GOLD" },
        title_de = "Der alte Tuskarr",
        hint_de  = "Er sieht seit Stunden zu und sagt kein Wort. Gerade hat er genickt.",
        desc_de  = "Gewinne 7 Partien mit drei Karten.",
        title_en = "The Old Tuskarr",
        hint_en  = "He has been watching for hours without a word. Just now, he nodded.",
        desc_en  = "Win 7 games drawing three cards.",
    },
})

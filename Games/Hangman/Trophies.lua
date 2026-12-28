local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Hangman/Trophies.lua
-- Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §45).
-- Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Hangman\\assets\\"

ArcadiaNexus.RegisterTrophies("HANGMAN", {
    {
        id = "HGM_T_PORTAL", nr = 1, rarity = "common",
        art = ASSET .. "hgm_trophy_portal", box = { 256, 256, 7, 4, 249, 252 },
        need = { losses = 5 },
        title_de = "Portal, das nicht zugehen wollte",
        hint_de  = "Es zieht ein bisschen. Und es kichert.",
        desc_de  = "Lass das Portal 5-mal aufgehen.",
        title_en = "The Portal That Wouldn't Close",
        hint_en  = "There is a bit of a draft. And some giggling.",
        desc_en  = "Let the portal open 5 times.",
    },
    {
        id = "HGM_T_IMP", nr = 2, rarity = "common",
        art = ASSET .. "hgm_trophy_imp", box = { 256, 256, 24, 8, 232, 248 },
        need = { achievement = "HGM_WINS_BRONZE" },
        title_de = "Wichtel mit Wörterbuch",
        hint_de  = "Er schlägt jedes Wort nach. Meistens schlägt es zurück.",
        desc_de  = "Löse 5 Wörter.",
        title_en = "Imp with a Dictionary",
        hint_en  = "He looks up every word. Most of them look back.",
        desc_en  = "Solve 5 words.",
    },
    {
        id = "HGM_T_SEAL", nr = 3, rarity = "rare",
        art = ASSET .. "hgm_trophy_seal", box = { 256, 256, 4, 4, 251, 252 },
        need = { achievement = "HGM_LAST_GOLD" },
        title_de = "Siegel mit letztem Funken",
        hint_de  = "Ein einziges grünes Licht ist noch an. Es hat vor Aufregung kurz geflackert.",
        desc_de  = "Löse ein Wort, obwohl der nächste Fehler der letzte gewesen wäre.",
        title_en = "Seal with a Last Spark",
        hint_en  = "A single green light is still on. It flickered a little from the excitement.",
        desc_en  = "Solve a word when the next mistake would have been the last.",
    },
    {
        id = "HGM_T_TOME", nr = 4, rarity = "epic",
        art = ASSET .. "hgm_trophy_tome", box = { 256, 256, 13, 8, 243, 248 },
        need = { achievement = "HGM_PERFECT_GOLD" },
        title_de = "Foliant, der sich selbst korrigiert",
        hint_de  = "Er sucht seit Tagen nach einem Tippfehler von dir. Langsam wird er nervös.",
        desc_de  = "Löse 15 Wörter ohne einen Fehler.",
        title_en = "The Tome That Corrects Itself",
        hint_en  = "It has been searching for a typo of yours for days. It is starting to get nervous.",
        desc_en  = "Solve 15 words without a mistake.",
    },
})

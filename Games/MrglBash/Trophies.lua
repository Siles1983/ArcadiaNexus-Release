local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/MrglBash/Trophies.lua
-- Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §41).
-- Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\MrglBash\\assets\\"

ArcadiaNexus.RegisterTrophies("MRGLBASH", {
    {
        id = "MBH_T_BUMP", nr = 1, rarity = "common",
        art = ASSET .. "murloc\\murloc_standard", box = { 256, 256, 12, 4, 244, 252 },
        need = { achievement = "MBH_HITS_BRONZE" },
        title_de = "Murloc mit Beule",
        hint_de  = "Mrgl mrgl, sagt er. Das heißt entweder Aua oder noch mal.",
        desc_de  = "Triff insgesamt 100 Murlocs.",
        title_en = "Murloc with a Bump",
        hint_en  = "Mrgl mrgl, he says. That means either ouch or again.",
        desc_en  = "Hit 100 murlocs in total.",
    },
    {
        id = "MBH_T_COOKIE", nr = 2, rarity = "common",
        art = ASSET .. "murloc\\murloc_cookie", box = { 256, 256, 4, 17, 252, 252 },
        need = { achievement = "MBH_COOKIE_SILBER" },
        title_de = "Captain Cookie",
        hint_de  = "Er hat das Schiff verloren, die Mannschaft und den Überblick. Den Hut hat er noch.",
        desc_de  = "Triff Captain Cookie 15-mal.",
        title_en = "Captain Cookie",
        hint_en  = "He lost his ship, his crew and his bearings. He still has the hat.",
        desc_en  = "Hit Captain Cookie 15 times.",
    },
    {
        id = "MBH_T_FINLEY", nr = 3, rarity = "rare",
        art = ASSET .. "murloc\\murloc_sir", box = { 256, 256, 15, 4, 241, 252 },
        need = { achievement = "MBH_FINLEY_GOLD" },
        title_de = "Ein Gentleman mit Landkarte",
        hint_de  = "Er wollte nur nach dem Weg fragen. Danach war es plötzlich sehr still am Strand.",
        desc_de  = "Triff Sir Finley Mrrgglton.",
        title_en = "A Gentleman with a Map",
        hint_en  = "He only wanted to ask for directions. After that, the beach suddenly went very quiet.",
        desc_en  = "Hit Sir Finley Mrrgglton.",
    },
    {
        id = "MBH_T_DUCK", nr = 4, rarity = "epic",
        art = ASSET .. "murloc\\murloc_fake", box = { 256, 256, 4, 84, 252, 252 },
        need = { achievement = "MBH_FEINT_GOLD" },
        title_de = "Der Murloc, der doch nicht kam",
        hint_de  = "Er schaut nur kurz, ob du noch da bist. Du bist immer noch da.",
        desc_de  = "Triff insgesamt 150 Finten.",
        title_en = "The Murloc Who Didn't Show Up",
        hint_en  = "He is only checking whether you are still there. You are still there.",
        desc_en  = "Hit 150 feints in total.",
    },
    {
        id = "MBH_T_TIMER", nr = 5, rarity = "legendary",
        art = ASSET .. "murloc\\murloc_timer", box = { 256, 256, 4, 13, 252, 252 },
        need = { stat = "maxCombo", at = 40 },
        title_de = "Murloc ohne Mittagspause",
        hint_de  = "Seine Sanduhr läuft, dein Hammer auch. Einer von beiden hätte Luft holen sollen.",
        desc_de  = "Erreiche eine Combo von 40.",
        title_en = "Murloc Without a Lunch Break",
        hint_en  = "His hourglass is running, and so is your hammer. One of them should have stopped for breath.",
        desc_en  = "Reach a combo of 40.",
    },
})

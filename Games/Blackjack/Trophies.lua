--[[
    ArcadiaNexus – Games/Blackjack/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §33).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Blackjack\\assets\\"

ArcadiaNexus.RegisterTrophies("BLACKJACK", {
    {
        id = "BJ_T_SHRUG", nr = 1, rarity = "common",
        art = ASSET .. "bj_dealer_shrug", box = { 256, 256, 3, 13, 256, 256 },
        bust = true,
        need = { losses = 10 },
        title_de = "Der achselzuckende Kartengeber",
        hint_de  = "Eine Karte noch, sagtest du. Er hat dich gewarnt, mit beiden Händen.",
        desc_de  = "Verliere 10 Runden.",
        title_en = "The Shrugging Dealer",
        hint_en  = "Just one more card, you said. He did warn you, with both hands.",
        desc_en  = "Lose 10 rounds.",
    },
    {
        id = "BJ_T_SHOE", nr = 2, rarity = "common",
        art = ASSET .. "bj_shoe", box = { 128, 128, 10, 29, 118, 117 },
        need = { achievement = "BJ_PROFIT_SILBER" },
        title_de = "Kartenschlitten aus Tazavesh",
        hint_de  = "Er gibt immer nur eine Karte heraus. Mehr war im Preis nicht enthalten.",
        desc_de  = "Gewinne 5 Runden.",
        title_en = "Card Shoe from Tazavesh",
        hint_en  = "It only ever hands out one card. More wasn't included in the price.",
        desc_en  = "Win 5 rounds.",
    },
    {
        id = "BJ_T_TORTOLLAN", nr = 3, rarity = "rare",
        art = ASSET .. "bj_guest_tortollan", box = { 128, 128, 10, 12, 117, 128 },
        bust = true,
        need = { achievement = "BJ_BLACKJACK_SILBER" },
        title_de = "Der Gast mit der langen Leitung",
        hint_de  = "Er überlegt seit gestern, ob er noch eine Karte nimmt. Du brauchtest gar keine.",
        desc_de  = "Erhalte 5-mal einen Blackjack.",
        title_en = "The Guest Who Takes His Time",
        hint_en  = "He has been pondering another card since yesterday. You didn't even need one.",
        desc_en  = "Get a blackjack 5 times.",
    },
    {
        id = "BJ_T_DEALER", nr = 4, rarity = "epic",
        art = ASSET .. "bj_dealer_shuffle", cheer = ASSET .. "bj_dealer_bow", box = { 256, 256, 11, 13, 245, 256 },
        bust = true,
        need = { achievement = "BJ_HIGHROLLER_GOLD" },
        title_de = "Der astrale Kartengeber",
        hint_de  = "Unter den Bandagen ist nichts als Licht. Und seit heute ein wenig Respekt.",
        desc_de  = "Erreiche 1.000 Chips.",
        title_en = "The Ethereal Dealer",
        hint_en  = "Under the wrappings there is nothing but light. And, as of today, a little respect.",
        desc_en  = "Reach 1,000 chips.",
    },
})

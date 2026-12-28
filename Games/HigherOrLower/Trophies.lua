--[[
    ArcadiaNexus – Games/HigherOrLower/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §34).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\HigherOrLower\\assets\\"

ArcadiaNexus.RegisterTrophies("HIGHERORLOWER", {
    {
        id = "HOL_T_RUFFLE", nr = 1, rarity = "common",
        art = ASSET .. "hol_seer_ruffle", box = { 256, 256, 10, 10, 246, 256 },
        bust = true,
        need = { losses = 10 },
        title_de = "Der gerupfte Seher",
        hint_de  = "Er hat es kommen sehen. Er wollte dich nur nicht beunruhigen.",
        desc_de  = "Verliere 10 Runden.",
        title_en = "The Ruffled Seer",
        hint_en  = "He saw it coming. He just didn't want to worry you.",
        desc_en  = "Lose 10 rounds.",
    },
    {
        id = "HOL_T_DOWN", nr = 2, rarity = "common",
        art = ASSET .. "hol_arrow_down", box = { 128, 128, 11, 9, 117, 119 },
        need = { achievement = "HOL_CASHOUT_BRONZE" },
        title_de = "Pfeil der Vernunft",
        hint_de  = "Er zeigt zum Ausgang. Kaum jemand hört auf ihn.",
        desc_de  = "Steige einmal rechtzeitig aus und nimm deinen Gewinn mit.",
        title_en = "Arrow of Reason",
        hint_en  = "It points to the exit. Hardly anyone listens.",
        desc_en  = "Cash out once and keep your winnings.",
    },
    {
        id = "HOL_T_UP", nr = 3, rarity = "rare",
        art = ASSET .. "hol_arrow_up", box = { 128, 128, 10, 10, 118, 118 },
        need = { achievement = "HOL_STREAK5_SILBER" },
        title_de = "Pfeil des Übermuts",
        hint_de  = "Er kennt nur eine Richtung. Bisher ging das erstaunlich gut.",
        desc_de  = "Erreiche 3-mal eine Serie von mindestens 5.",
        title_en = "Arrow of Overconfidence",
        hint_en  = "It knows only one direction. So far that has worked surprisingly well.",
        desc_en  = "Reach a streak of at least 5 three times.",
    },
    {
        id = "HOL_T_SEER", nr = 4, rarity = "epic",
        art = ASSET .. "hol_seer_wait", cheer = ASSET .. "hol_seer_nod", box = { 256, 256, 10, 10, 246, 256 },
        bust = true,
        need = { achievement = "HOL_STREAK10_BRONZE" },
        title_de = "Der Seher aus den Wipfeln",
        hint_de  = "Er behauptet, dass er deinen Namen schon immer kannte. Vorhin hat er noch gefragt.",
        desc_de  = "Erreiche eine Serie von mindestens 10.",
        title_en = "The Seer of the Treetops",
        hint_en  = "He claims he has always known your name. He did ask for it earlier.",
        desc_en  = "Reach a streak of at least 10.",
    },
})

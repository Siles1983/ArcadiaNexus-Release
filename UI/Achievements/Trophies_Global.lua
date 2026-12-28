--[[
    ArcadiaNexus – UI/Achievements/Trophies_Global.lua
    Spielübergreifende Trophäen für das Tab „Sammlungen“, Gruppe „Arcadia“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §2).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\UI\\Assets\\Collections\\"

ArcadiaNexus.RegisterTrophies("ARCADIA", {
    {
        id = "ARC_T_TICKET", nr = 1, rarity = "common",
        art = ASSET .. "col_t_ticket", box = { 256, 256, 30, 8, 226, 248 },
        need = { games = 1 },
        title_de = "Die erste Eintrittskarte",
        hint_de  = "Jede große Sammlung beginnt mit einer Kleinigkeit. Meist an der Kasse.",
        desc_de  = "Spiele eine Partie.",
        title_en = "The First Ticket",
        hint_en  = "Every great collection starts small. Usually at the box office.",
        desc_en  = "Play a game.",
    },
    {
        id = "ARC_T_SUITCASE", nr = 2, rarity = "rare",
        art = ASSET .. "col_t_suitcase", box = { 256, 256, 8, 15, 248, 248 },
        need = { achievement = "GLOBAL_VARIETY_SILBER" },
        title_de = "Koffer des Weltenbummlers",
        hint_de  = "Wer immer denselben Tisch nimmt, braucht kein Gepäck.",
        desc_de  = "Spiele 10 verschiedene Spiele.",
        title_en = "The Globetrotter's Suitcase",
        hint_en  = "Always sit at the same table and you won't need luggage.",
        desc_en  = "Play 10 different games.",
    },
    {
        id = "ARC_T_PIGGY", nr = 3, rarity = "rare",
        art = ASSET .. "col_t_piggy", box = { 256, 256, 12, 8, 243, 248 },
        need = { gold = 1000 },
        title_de = "Sparschwein mit Manieren",
        hint_de  = "Es grunzt erst, wenn es wirklich satt ist.",
        desc_de  = "Verdiene insgesamt 1.000 Tavern Gold.",
        title_en = "A Piggy Bank with Manners",
        hint_en  = "It only oinks once it is properly full.",
        desc_en  = "Earn a total of 1,000 Tavern Gold.",
    },
    {
        id = "ARC_T_NOTES", nr = 4, rarity = "rare",
        art = ASSET .. "col_t_notes", box = { 256, 256, 33, 8, 223, 248 },
        need = { challenges = 50 },
        title_de = "Der volle Zettelspieß",
        hint_de  = "Erledigt, erledigt, erledigt. Der Wirt braucht bald einen längeren Nagel.",
        desc_de  = "Schließe 50 Herausforderungen ab, täglich oder wöchentlich.",
        title_en = "The Overloaded Bill Spike",
        hint_en  = "Done, done and done. The innkeeper will need a longer nail.",
        desc_en  = "Complete 50 challenges, daily or weekly.",
    },
    {
        id = "ARC_T_CALENDAR", nr = 5, rarity = "epic",
        art = ASSET .. "col_t_calendar", box = { 256, 256, 18, 8, 238, 248 },
        need = { achievement = "GLOBAL_WEEKLY_STREAK_SILBER" },
        title_de = "Kalender der Unbeirrbaren",
        hint_de  = "Der Dolch hält ihn an der Wand. Dich hält offenbar auch nichts ab.",
        desc_de  = "Schließe in 8 Wochen in Folge eine wöchentliche Herausforderung ab.",
        title_en = "Calendar of the Unwavering",
        hint_en  = "A dagger keeps it on the wall. Nothing seems to keep you away.",
        desc_en  = "Complete a weekly challenge in 8 consecutive weeks.",
    },
    {
        id = "ARC_T_CHAIR", nr = 6, rarity = "epic",
        art = ASSET .. "col_t_chair", box = { 256, 256, 9, 8, 247, 248 },
        need = { achievement = "GLOBAL_GAMES_PLAYED_GOLD" },
        title_de = "Der durchgesessene Sessel",
        hint_de  = "Er kennt deine Form inzwischen besser als dein Schneider.",
        desc_de  = "Spiele 500 Partien.",
        title_en = "The Well-Worn Armchair",
        hint_en  = "By now it knows your shape better than your tailor does.",
        desc_en  = "Play 500 games.",
    },
    {
        id = "ARC_T_DUSTER", nr = 7, rarity = "epic",
        art = ASSET .. "col_t_duster", box = { 256, 256, 10, 8, 246, 248 },
        need = { revealed = 25 },
        title_de = "Staubwedel des Kurators",
        hint_de  = "So viele Vitrinen, und niemand hat an das Putzen gedacht.",
        desc_de  = "Enthülle 25 Trophäen.",
        title_en = "The Curator's Feather Duster",
        hint_en  = "So many display cases, and nobody thought about the dusting.",
        desc_en  = "Reveal 25 trophies.",
    },
    {
        id = "ARC_T_CUP", nr = 8, rarity = "legendary",
        art = ASSET .. "col_t_cup", box = { 256, 256, 8, 19, 248, 248 },
        need = { level = 50 },
        title_de = "Der viel zu große Pokal",
        hint_de  = "Zum Trinken zu groß, zum Angeben genau richtig.",
        desc_de  = "Erreiche Level 50.",
        title_en = "The Far Too Large Cup",
        hint_en  = "Too big to drink from, just right for showing off.",
        desc_en  = "Reach level 50.",
    },
})

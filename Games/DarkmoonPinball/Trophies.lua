--[[
    ArcadiaNexus – Games/DarkmoonPinball/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §24).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\DarkmoonPinball\\assets\\"

ArcadiaNexus.RegisterTrophies("DARKMOON_PINBALL", {
    {
        id = "DMP_T_TILT", nr = 1, rarity = "common",
        art = ASSET .. "dmp_barker_despair", box = { 256, 256, 34, 23, 211, 246 },
        need = { stat = "tilts", at = 1 },
        title_de = "Der Ausrufer ohne Worte",
        hint_de  = "Rütteln am Automaten ist verboten. Einer hat es natürlich trotzdem versucht.",
        desc_de  = "Löse einen Tilt aus.",
        title_en = "The Barker Lost for Words",
        hint_en  = "Shaking the machine is forbidden. Naturally, somebody tried it anyway.",
        desc_en  = "Cause a tilt.",
    },
    {
        id = "DMP_T_BALL", nr = 2, rarity = "rare",
        art = ASSET .. "dmp_ball", box = { 128, 128, 12, 12, 116, 116 },
        need = { achievement = "DMP_EXTRA_BRONZE" },
        title_de = "Die geschenkte Kugel",
        hint_de  = "Auf dem Jahrmarkt ist nichts umsonst. Diese hier ist vom Wagen gerollt.",
        desc_de  = "Verdiene einen Extra Ball.",
        title_en = "The Complimentary Ball",
        hint_en  = "Nothing is free at the faire. This one rolled off a wagon.",
        desc_en  = "Earn an extra ball.",
    },
    {
        id = "DMP_T_BUMPER", nr = 3, rarity = "rare",
        art = ASSET .. "dmp_bumper_idle", box = { 128, 128, 8, 8, 120, 120 },
        need = { achievement = "DMP_COMBO_SILBER" },
        title_de = "Stern mit blauen Flecken",
        hint_de  = "Er wird den ganzen Abend angerempelt und strahlt trotzdem.",
        desc_de  = "Lande 20 Treffer in einer Combo.",
        title_en = "Star with a Few Bruises",
        hint_en  = "It gets bumped into all evening and still keeps beaming.",
        desc_en  = "Land 20 hits in one combo.",
    },
    {
        id = "DMP_T_SHIELD", nr = 4, rarity = "epic",
        art = ASSET .. "dmp_target_active", box = { 128, 128, 25, 22, 103, 106 },
        need = { achievement = "DMP_MISSION_GOLD" },
        title_de = "Wappen der Schausteller",
        hint_de  = "Jede Bude hat eine Aufgabe für dich. Höflich wäre es, keine auszulassen.",
        desc_de  = "Schließe in einer Partie alle vier Missionsarten ab.",
        title_en = "Crest of the Showfolk",
        hint_en  = "Every booth has a task for you. It would be polite not to skip any.",
        desc_en  = "Complete all four mission types in a single game.",
    },
    {
        id = "DMP_T_BARKER", nr = 5, rarity = "legendary",
        art = ASSET .. "dmp_barker_call", cheer = ASSET .. "dmp_barker_cheer", box = { 256, 256, 27, 30, 243, 246 },
        need = { achievement = "DMP_SCORE_GOLD" },
        title_de = "Der Ausrufer",
        hint_de  = "Seit Jahren verspricht er die größte Sensation des Jahrmarkts. Bisher war das geflunkert.",
        desc_de  = "Erreiche 300.000 Punkte in einer Partie.",
        title_en = "The Barker",
        hint_en  = "For years he has promised the greatest sensation of the faire. Until now he was fibbing.",
        desc_en  = "Score 300,000 points in a single game.",
    },
})

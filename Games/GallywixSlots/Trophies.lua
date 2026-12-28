local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Trophies.lua
-- Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §37).
-- Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\GallywixSlots\\assets\\"

ArcadiaNexus.RegisterTrophies("GALLYWIXSLOTS", {
    {
        id = "GWS_T_LAUGH", nr = 1, rarity = "common",
        art = ASSET .. "gws_host_laugh", box = { 292, 408, 11, 12, 280, 401 },
        need = { achievement = "GWS_BROKE_EARLY_GOLD" },
        title_de = "Der Handelsprinz lacht zuletzt",
        hint_de  = "Er hat dir noch einen Kredit angeboten. Zu sehr persönlichen Zinsen.",
        desc_de  = "Beende eine Partie vor Runde 10 mangels Kapital.",
        title_en = "The Trade Prince Laughs Last",
        hint_en  = "He did offer you a loan. At very personal rates.",
        desc_en  = "End a game before round 10 for lack of chips.",
    },
    {
        id = "GWS_T_GEAR", nr = 2, rarity = "common",
        art = ASSET .. "gws_gear_l", box = { 256, 256, 10, 10, 246, 246 },
        need = { achievement = "GWS_BUSTS_BRONZE" },
        title_de = "Zahnrad ohne Anstellung",
        hint_de  = "Vorhin gehörte es noch zum Automaten. Dann kam deine Faust.",
        desc_de  = "Erlebe insgesamt 10 Totalausfälle.",
        title_en = "Gear Without a Job",
        hint_en  = "A moment ago it was part of the machine. Then came your fist.",
        desc_en  = "Suffer 10 busts in total.",
    },
    {
        id = "GWS_T_GAUGE", nr = 3, rarity = "rare",
        art = ASSET .. "gws_gauge", box = { 256, 256, 10, 10, 246, 246 },
        need = { achievement = "GWS_OVERPRESSURE_GOLD" },
        title_de = "Manometer im roten Bereich",
        hint_de  = "Es zittert, es pfeift, es fleht. Ein Schlag geht noch.",
        desc_de  = "Sichere einen Gewinn mit ×5.",
        title_en = "Gauge in the Red",
        hint_en  = "It trembles, it whistles, it begs. One more punch will do.",
        desc_en  = "Secure a win at ×5.",
    },
    {
        id = "GWS_T_GALLYWIX", nr = 4, rarity = "epic",
        art = ASSET .. "gws_host_idle", cheer = ASSET .. "gws_host_rage", box = { 292, 408, 10, 12, 282, 400 },
        need = { achievement = "GWS_FORTUNE_SILBER" },
        title_de = "Der Handelsprinz persönlich",
        hint_de  = "Die Zigarre ist echt, das Lächeln nicht. Klopf ihm besser nicht auf die Schulter.",
        desc_de  = "Erreiche 5.000 Chips in einem Slot.",
        title_en = "The Trade Prince in Person",
        hint_en  = "The cigar is real, the smile is not. Better not pat him on the shoulder.",
        desc_en  = "Reach 5,000 chips in one slot.",
    },
})

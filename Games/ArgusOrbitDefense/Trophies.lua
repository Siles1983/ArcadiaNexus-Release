local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ArgusOrbitDefense/Trophies.lua
-- Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §39).
-- Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusOrbitDefense\\Assets\\"

ArcadiaNexus.RegisterTrophies("ARGUSORBDEFENSE", {
    {
        id = "AOD_T_DENT", nr = 1, rarity = "common",
        art = ASSET .. "aod_ship", box = { 128, 128, 16, 16, 112, 112 },
        motion = "float",
        need = { achievement = "AOD_FIRST_BRONZE" },
        title_de = "Raumschiff mit Beule im Heck",
        hint_de  = "Der Felsen kam von rechts. Oder von links, im All ist das Ansichtssache.",
        desc_de  = "Beende einen Durchgang.",
        title_en = "Spaceship with a Dent in the Rear",
        hint_en  = "The rock came from the right. Or from the left, in space that is a matter of opinion.",
        desc_en  = "Finish a run.",
    },
    {
        id = "AOD_T_HUNTER", nr = 2, rarity = "rare",
        art = ASSET .. "aod_hunter", box = { 128, 128, 9, 24, 119, 103 },
        motion = "float",
        need = { achievement = "AOD_HUNTERS_SILBER" },
        title_de = "Jäger ohne Rückflugschein",
        hint_de  = "Er sollte nur schnell die Exodar erobern. Zum Abendessen wollte er zurück sein.",
        desc_de  = "Schieße insgesamt 50 Legionsschiffe ab.",
        title_en = "Hunter Without a Return Ticket",
        hint_en  = "It was only supposed to conquer the Exodar real quick. It had planned to be back for dinner.",
        desc_en  = "Shoot down 50 Legion ships in total.",
    },
    {
        id = "AOD_T_SHIELD", nr = 3, rarity = "rare",
        art = ASSET .. "aod_boss_1", box = { 256, 256, 10, 8, 246, 244 },
        motion = "float",
        need = { achievement = "AOD_LEVEL_BRONZE" },
        title_de = "Der Schildbrecher",
        hint_de  = "Drei Geschütze, ein Kern und kein bisschen Geduld. Er rast gern mit dem Kopf voran.",
        desc_de  = "Schließe Level 10 ab.",
        title_en = "The Shieldbreaker",
        hint_en  = "Three turrets, one core and no patience at all. It likes to charge head first.",
        desc_en  = "Complete level 10.",
    },
    {
        id = "AOD_T_NAARU", nr = 4, rarity = "epic",
        art = ASSET .. "aod_naaru", box = { 128, 192, 12, 12, 116, 180 },
        motion = "float",
        need = { achievement = "AOD_WAVE_SILBER" },
        title_de = "Funke eines Naaru",
        hint_de  = "Er leuchtet auch dann noch, wenn die Reise kein Ende nimmt. Die Stromrechnung zahlt die Exodar.",
        desc_de  = "Überstehe Welle 15 im Endlos-Modus.",
        title_en = "Spark of a Naaru",
        hint_en  = "It keeps glowing even when the journey never ends. The Exodar pays the electricity bill.",
        desc_en  = "Survive wave 15 in endless mode.",
    },
    {
        id = "AOD_T_WORLD", nr = 5, rarity = "legendary",
        art = ASSET .. "aod_boss_3", box = { 256, 256, 19, 13, 238, 243 },
        motion = "float",
        need = { achievement = "AOD_HARDLEVEL_GOLD" },
        title_de = "Der Weltenspalter",
        hint_de  = "Er hat schon ganze Planeten halbiert. An einem kleinen Schiff ist er dann zerbrochen.",
        desc_de  = "Schließe Level 30 auf Schwer ab.",
        title_en = "The Worldsplitter",
        hint_en  = "It has cut entire planets in half. Then it fell to pieces over one small ship.",
        desc_en  = "Complete level 30 on Hard.",
    },
})

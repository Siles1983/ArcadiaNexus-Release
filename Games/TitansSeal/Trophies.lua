local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Trophies.lua
-- Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §44).
-- Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\TitansSeal\\assets\\"

ArcadiaNexus.RegisterTrophies("TITANSSEAL", {
    {
        id = "TS_T_HALF", nr = 1, rarity = "common",
        art = ASSET .. "ts_trophy_half", box = { 256, 256, 66, 4, 190, 252 },
        need = { losses = 3 },
        title_de = "Halbe Torplatte",
        hint_de  = "Eine Hälfte ging auf. Die andere wollte erst einen Ausweis sehen.",
        desc_de  = "Scheitere an 3 Siegeln.",
        title_en = "Half a Gate Plate",
        hint_en  = "One half opened. The other half asked for some identification first.",
        desc_en  = "Fail to open 3 seals.",
    },
    {
        id = "TS_T_BOLT", nr = 2, rarity = "common",
        art = ASSET .. "scene\\ts_bolt", box = { 256, 256, 104, 58, 152, 198 },
        need = { achievement = "TS_WINS_BRONZE" },
        title_de = "Riegel im Ruhestand",
        hint_de  = "Er hat ein ganzes Zeitalter lang zugehalten. Jetzt darf er endlich loslassen.",
        desc_de  = "Öffne 5 Siegel.",
        title_en = "Bolt in Retirement",
        hint_en  = "It held the door shut for an entire age. Now it may finally let go.",
        desc_en  = "Open 5 seals.",
    },
    {
        id = "TS_T_CORE", nr = 3, rarity = "rare",
        art = ASSET .. "scene\\ts_core", box = { 256, 256, 32, 32, 224, 224 },
        motion = "float",
        need = { achievement = "TS_QUICK_SILBER" },
        title_de = "Kern der Titanen",
        hint_de  = "Er denkt sehr lange nach. Du warst eindeutig schneller.",
        desc_de  = "Öffne ein Siegel in höchstens 4 Versuchen.",
        title_en = "Core of the Titans",
        hint_en  = "It takes a very long time to think. You were clearly faster.",
        desc_en  = "Open a seal in at most 4 attempts.",
    },
    {
        id = "TS_T_HALL", nr = 4, rarity = "epic",
        art = ASSET .. "ts_trophy_hall", box = { 256, 256, 4, 4, 252, 252 },
        need = { achievement = "TS_HARD_GOLD" },
        title_de = "Die Halle hinter dem Tor",
        hint_de  = "Sehr hell, sehr leer, sehr gut gefegt. Jemand hat dich erwartet.",
        desc_de  = "Öffne 25 Siegel auf Schwer.",
        title_en = "The Hall Behind the Gate",
        hint_en  = "Very bright, very empty, very well swept. Somebody was expecting you.",
        desc_en  = "Open 25 seals on Hard.",
    },
})

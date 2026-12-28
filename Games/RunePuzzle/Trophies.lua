local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/Trophies.lua
-- Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §43).
-- Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\RunePuzzle\\assets\\"

ArcadiaNexus.RegisterTrophies("RUNEPUZZLE", {
    {
        id = "RP_T_TILE", nr = 1, rarity = "common",
        art = ASSET .. "rp_trophy_line", box = { 512, 512, 76, 384, 436, 504 },
        need = { achievement = "RP_LINES_BRONZE" },
        title_de = "Drei Runen in einer Reihe",
        hint_de  = "Sie stehen brav an. Worauf sie warten, wissen sie selbst nicht.",
        desc_de  = "Löse insgesamt 100 Reihen oder Spalten auf.",
        title_en = "Three Runes in a Row",
        hint_en  = "They are queuing politely. They have no idea what for.",
        desc_en  = "Clear 100 rows or columns in total.",
    },
    {
        id = "RP_T_CORNER", nr = 2, rarity = "rare",
        art = ASSET .. "rp_trophy_corner", box = { 512, 512, 76, 144, 436, 504 },
        need = { achievement = "RP_CLEAN_BRONZE" },
        title_de = "Eckstein, der überall fehlte",
        hint_de  = "Als er endlich passte, war nichts mehr da, wo er hätte passen können.",
        desc_de  = "Räume die Tafel einmal vollständig leer.",
        title_en = "The Cornerstone That Was Always Missing",
        hint_en  = "When it finally fit, there was nothing left for it to fit into.",
        desc_en  = "Clear the whole board once.",
    },
    {
        id = "RP_T_TEE", nr = 3, rarity = "epic",
        art = ASSET .. "rp_trophy_tee", box = { 512, 512, 76, 264, 436, 504 },
        need = { achievement = "RP_COMBO_GOLD" },
        title_de = "Rubinrune mit langem Atem",
        hint_de  = "Sie summt, solange es weitergeht. Inzwischen kennt sie auch die vierte Strophe.",
        desc_de  = "Erreiche Combo-Stufe 18.",
        title_en = "Ruby Rune with Stamina",
        hint_en  = "It hums for as long as things keep going. By now it even knows the fourth verse.",
        desc_en  = "Reach combo level 18.",
    },
    {
        id = "RP_T_BLOCK", nr = 4, rarity = "legendary",
        art = ASSET .. "rp_trophy_block", box = { 512, 512, 76, 144, 436, 504 },
        need = { achievement = "RP_SCORE_GOLD" },
        title_de = "Der Brocken aus Bernstein",
        hint_de  = "Er braucht immer den meisten Platz und kommt immer zuletzt. Du hattest ihm trotzdem einen Stuhl freigehalten.",
        desc_de  = "Erreiche 6.000 Punkte in einer Partie.",
        title_en = "The Amber Chunk",
        hint_en  = "It always needs the most room and always arrives last. You had saved it a seat anyway.",
        desc_en  = "Score 6,000 points in one game.",
    },
})

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ArgusFinalAssault/Trophies.lua
-- Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §40).
-- Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\"

ArcadiaNexus.RegisterTrophies("ARGUSASSAULT", {
    {
        id = "AFA_T_FRIGATE", nr = 1, rarity = "common",
        art = ASSET .. "afa_trophy_frigate", box = { 256, 160, 4, 7, 252, 156 },
        motion = "float",
        need = { losses = 5 },
        title_de = "Garothis im Rückspiegel",
        hint_de  = "Die Fregatte fährt ganz dicht auf. Hupen kann sie auch.",
        desc_de  = "Scheitere 5-mal in einem Level.",
        title_en = "Garothis in the Rear-View Mirror",
        hint_en  = "The frigate is tailgating you. It can honk, too.",
        desc_en  = "Fail a level 5 times.",
    },
    {
        id = "AFA_T_HAMMER", nr = 2, rarity = "common",
        art = ASSET .. "boss2\\afa_b2_arm", box = { 256, 256, 54, 15, 202, 245 },
        need = { entry = "bestChapters", at = 2 },
        title_de = "Hammer des Schmiedekolosses",
        hint_de  = "Er schlug damit Nägel ein, so groß wie Türme. Dann kam deine Vindikaar dazwischen.",
        desc_de  = "Schließe 2 Kapitel in einem Feldzug ab.",
        title_en = "Hammer of the Forge Colossus",
        hint_en  = "It used to drive in nails the size of towers. Then your Vindicaar got in the way.",
        desc_en  = "Complete 2 chapters in one campaign.",
    },
    {
        id = "AFA_T_WARDEN", nr = 3, rarity = "rare",
        art = ASSET .. "afa_trophy_warden", box = { 256, 256, 31, 4, 225, 252 },
        motion = "float",
        need = { achievement = "AFA_CHAPTERS_SILBER" },
        title_de = "Der Wächter, der sein Auge verlor",
        hint_de  = "Er sucht es noch immer. Bitte vorsichtig auftreten.",
        desc_de  = "Schließe 3 Kapitel in einem Feldzug ab.",
        title_en = "The Warden Who Lost His Eye",
        hint_en  = "He is still looking for it. Please watch your step.",
        desc_en  = "Complete 3 chapters in one campaign.",
    },
    {
        id = "AFA_T_ARGUS", nr = 4, rarity = "epic",
        art = ASSET .. "afa_trophy_argus", box = { 256, 256, 5, 5, 251, 251 },
        motion = "float",
        need = { achievement = "AFA_CAMPAIGN_SILBER" },
        title_de = "Argus für die Vitrine",
        hint_de  = "Aus der Nähe war er deutlich größer. Und schlechter gelaunt.",
        desc_de  = "Schließe Level 20 auf Normal oder schwerer ab.",
        title_en = "Argus for the Display Case",
        hint_en  = "It was a lot bigger up close. And in a worse mood.",
        desc_en  = "Complete level 20 on Normal or harder.",
    },
    {
        id = "AFA_T_VINDICAAR", nr = 5, rarity = "legendary",
        art = ASSET .. "afa_trophy_vindicaar", box = { 256, 256, 12, 4, 243, 252 },
        motion = "float",
        need = { achievement = "AFA_STARS_GOLD" },
        title_de = "Die Vindikaar",
        hint_de  = "Frisch poliert, bis in die letzte Düse. Jetzt spiegeln sich alle Sterne darin.",
        desc_de  = "Sammle alle 60 Sterne in einem Feldzug.",
        title_en = "The Vindicaar",
        hint_en  = "Freshly polished, right down to the last thruster. Now every star is reflected in it.",
        desc_en  = "Collect all 60 stars in one campaign.",
    },
})

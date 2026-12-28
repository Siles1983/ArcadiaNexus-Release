--[[
    ArcadiaNexus – Games/BlockBreaker/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §31).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\BlockBreaker\\assets\\"

ArcadiaNexus.RegisterTrophies("BLOCKBREAKER", {
    {
        id = "BB_T_GEODE", nr = 1, rarity = "common",
        art = ASSET .. "blb_geode", box = { 128, 64, 16, 4, 112, 60 },
        need = { achievement = "BB_LEVEL_BRONZE" },
        title_de = "Geode mit Überraschung",
        hint_de  = "Von außen ein Stein, von innen auch. Aber ein schönerer.",
        desc_de  = "Erreiche Level 10.",
        title_en = "Geode with a Surprise",
        hint_en  = "A rock on the outside and a rock on the inside. But a prettier one.",
        desc_en  = "Reach level 10.",
    },
    {
        id = "BB_T_BLAST", nr = 2, rarity = "rare",
        art = ASSET .. "blb_blast", box = { 128, 64, 10, 2, 118, 62 },
        need = { achievement = "BB_COMBO_GOLD" },
        title_de = "Kristall mit kurzer Lunte",
        hint_de  = "Er hat nichts gegen Nachbarn. Er hat nur gleich keine mehr.",
        desc_de  = "Zerstöre 20 Blöcke, ohne dass der Ball das Paddle berührt.",
        title_en = "Crystal with a Short Fuse",
        hint_en  = "It has nothing against neighbors. It just won't have any in a moment.",
        desc_en  = "Destroy 20 blocks without the ball touching the paddle.",
    },
    {
        id = "BB_T_SEAL", nr = 3, rarity = "epic",
        art = ASSET .. "blb_seal", box = { 128, 64, 12, 4, 116, 60 },
        need = { stat = "clearedLevel", at = 25, difficulty = "hard" },
        title_de = "Siegel eines sturen Tores",
        hint_de  = "Das Tor ließ niemanden durch. Der Ball hat nicht gefragt.",
        desc_de  = "Schließe Level 25 auf Schwer ab.",
        title_en = "Seal of a Stubborn Gate",
        hint_en  = "The gate let nobody through. The ball didn't ask.",
        desc_en  = "Complete level 25 on Hard.",
    },
    {
        id = "BB_T_FOREMAN", nr = 4, rarity = "legendary",
        art = ASSET .. "blb_foreman_work", cheer = ASSET .. "blb_foreman_cheer", box = { 512, 512, 20, 20, 492, 492 },
        need = { wins = 1 },
        title_de = "Der Vorarbeiter vom Hochberg",
        hint_de  = "Er sagt, der Steinbruch sei leer. Dann hat er gelacht und dir seine Lampe geliehen.",
        desc_de  = "Schließe alle 100 Level ab.",
        title_en = "The Highmountain Foreman",
        hint_en  = "He says the quarry is empty. Then he laughed and lent you his lamp.",
        desc_en  = "Complete all 100 levels.",
    },
})

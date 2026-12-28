--[[
    ArcadiaNexus – Games/2048/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §18).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\2048\\assets\\"

ArcadiaNexus.RegisterTrophies("2048", {
    {
        id = "TDG_T_BREWER", nr = 1, rarity = "common",
        art = ASSET .. "tdg_brewer_shock", box = { 256, 256, 32, 45, 221, 248 },
        need = { losses = 5 },
        title_de = "Der fassungslose Braumeister",
        hint_de  = "Der Keller ist voll, und das letzte Fass steht noch vor der Tür.",
        desc_de  = "Beende 5 Partien, ohne die 2048-Kachel zu erreichen.",
        title_en = "The Speechless Brewmaster",
        hint_en  = "The cellar is full, and the last barrel is still waiting outside.",
        desc_en  = "Finish 5 games without reaching the 2048 tile.",
    },
    {
        id = "TDG_T_FOAM", nr = 2, rarity = "rare",
        art = ASSET .. "tdg_v1024", box = { 256, 256, 10, 27, 246, 247 },
        need = { achievement = "TDG_TILE_SILBER" },
        title_de = "Das überschäumende Fass",
        hint_de  = "Zwei halbe Fässer ergeben ein ganzes. Und eine nasse Schürze.",
        desc_de  = "Erreiche die 1024-Kachel.",
        title_en = "The Overflowing Barrel",
        hint_en  = "Two half barrels make a whole one. And a wet apron.",
        desc_en  = "Reach the 1024 tile.",
    },
    {
        id = "TDG_T_KETTLE", nr = 3, rarity = "epic",
        art = ASSET .. "tdg_v2048", box = { 256, 256, 10, 15, 246, 247 },
        need = { wins = 1, difficulty = "normal" },
        title_de = "Der goldene Braukessel",
        hint_de  = "In Pandaria sagt man: Verdopple, was du liebst, bis es glänzt.",
        desc_de  = "Erreiche die 2048-Kachel auf dem 4×4-Brett.",
        title_en = "The Golden Brew Kettle",
        hint_en  = "In Pandaria they say: double what you love until it shines.",
        desc_en  = "Reach the 2048 tile on the 4×4 board.",
    },
    {
        id = "TDG_T_CLOSET", nr = 4, rarity = "legendary",
        art = ASSET .. "tdg_v0256", box = { 256, 256, 12, 82, 244, 247 },
        need = { stat = "highestTile", at = 256, difficulty = "easy" },
        title_de = "Fass aus der Abstellkammer",
        hint_de  = "In dieser Kammer kann man sich kaum umdrehen. Gebraut wird trotzdem.",
        desc_de  = "Erreiche die 256-Kachel auf dem 3×3-Brett.",
        title_en = "Barrel from the Broom Closet",
        hint_en  = "There is hardly room to turn around in here. They brew anyway.",
        desc_en  = "Reach the 256 tile on the 3×3 board.",
    },
})

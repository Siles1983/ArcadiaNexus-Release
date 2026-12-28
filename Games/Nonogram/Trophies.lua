--[[
    ArcadiaNexus – Games/Nonogram/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §10).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Nonogram\\assets\\"

ArcadiaNexus.RegisterTrophies("NONOGRAM", {
    {
        id = "NON_T_FLAG", nr = 1, rarity = "common",
        art = ASSET .. "non_flag", box = { 128, 128, 23, 14, 105, 114 },
        need = { achievement = "NON_WINS_BRONZE" },
        title_de = "Fähnchen im Sand",
        hint_de  = "Hier ist nichts. Das zu wissen, ist die halbe Archäologie.",
        desc_de  = "Löse 5 Rätsel.",
        title_en = "Little Flag in the Sand",
        hint_en  = "There is nothing here. Knowing that is half of archaeology.",
        desc_en  = "Solve 5 puzzles.",
    },
    {
        id = "NON_T_CRACK", nr = 2, rarity = "common",
        art = ASSET .. "non_crack", box = { 128, 128, 4, 4, 124, 124 },
        need = { losses = 1 },
        title_de = "Die gesprungene Kachel",
        hint_de  = "Jahrtausendelang heil geblieben. Dann kamst du mit dem Meißel.",
        desc_de  = "Scheitere einmal im strengen Modus.",
        title_en = "The Cracked Tile",
        hint_en  = "Intact for thousands of years. Then you came along with a chisel.",
        desc_en  = "Fail once in Strict mode.",
    },
    {
        id = "NON_T_DWARF", nr = 3, rarity = "epic",
        art = ASSET .. "non_dwarf_look", cheer = ASSET .. "non_dwarf_cheer", box = { 512, 512, 82, 127, 445, 496 },
        need = { achievement = "NON_HARD_SILBER" },
        title_de = "Die Archäologin",
        hint_de  = "Je größer das Loch, desto besser ihre Laune.",
        desc_de  = "Löse 10 schwere Rätsel.",
        title_en = "The Archaeologist",
        hint_en  = "The bigger the hole, the better her mood.",
        desc_en  = "Solve 10 hard puzzles.",
    },
    {
        id = "NON_T_TILE", nr = 4, rarity = "legendary",
        art = ASSET .. "non_tile", box = { 128, 128, 4, 4, 124, 124 },
        need = { achievement = "NON_SCORE_GOLD" },
        title_de = "Die makellose Kachel",
        hint_de  = "Kein Kratzer, kein Sprung, kein „Ups“. Uldum ist misstrauisch.",
        desc_de  = "Erreiche 1.200 Punkte: ein schweres Rätsel im strengen Modus ohne Fehler.",
        title_en = "The Flawless Tile",
        hint_en  = "No scratch, no crack, no \"oops\". Uldum is suspicious.",
        desc_en  = "Score 1,200 points: a hard puzzle in Strict mode without a mistake.",
    },
})

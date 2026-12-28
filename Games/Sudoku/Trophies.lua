--[[
    ArcadiaNexus – Games/Sudoku/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §21).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Sudoku\\assets\\"

ArcadiaNexus.RegisterTrophies("SUDOKU", {
    {
        id = "SDK_T_BLOT", nr = 1, rarity = "common",
        art = ASSET .. "sdk_trophy_ink", box = { 256, 256, 8, 8, 248, 248 },
        need = { stat = "mistakes", at = 10 },
        title_de = "Ein Klecks mit Charakter",
        hint_de  = "Im Archiv wird nichts weggeworfen. Auch nicht das, was danebenging.",
        desc_de  = "Löse ein Sudoku trotz mindestens 10 falscher Einträge.",
        title_en = "A Blot with Character",
        hint_en  = "The archive never throws anything away. Not even the things that went wrong.",
        desc_en  = "Solve a Sudoku despite at least 10 wrong entries.",
    },
    {
        id = "SDK_T_SCROLL", nr = 2, rarity = "common",
        art = ASSET .. "sdk_trophy_scroll", box = { 256, 256, 8, 10, 248, 248 },
        need = { achievement = "SDK_WINS_BRONZE" },
        title_de = "Das geduldige Pergament",
        hint_de  = "Es nimmt alles hin. Nur Wiederholungen kann es nicht leiden.",
        desc_de  = "Löse 5 Sudokus.",
        title_en = "The Patient Parchment",
        hint_en  = "It puts up with anything. It just can't stand repetition.",
        desc_en  = "Solve 5 Sudokus.",
    },
    {
        id = "SDK_T_SEAL", nr = 3, rarity = "epic",
        art = ASSET .. "sdk_trophy_seal", box = { 256, 256, 15, 8, 241, 248 },
        need = { achievement = "SDK_HARD_SILBER" },
        title_de = "Siegel der letzten Lücke",
        hint_de  = "Wachs härtet schnell. Vorher sollte man sich sicher sein.",
        desc_de  = "Löse 5 Sudokus auf Schwer.",
        title_en = "Seal of the Last Gap",
        hint_en  = "Wax sets quickly. Better be sure before it does.",
        desc_en  = "Solve 5 Sudokus on Hard.",
    },
    {
        id = "SDK_T_ARCHIVIST", nr = 4, rarity = "legendary",
        art = ASSET .. "sdk_archivist_focus", cheer = ASSET .. "sdk_archivist_happy", box = { 256, 256, 65, 45, 200, 246 },
        need = { achievement = "SDK_HARD_GOLD" },
        title_de = "Die Archivarin",
        hint_de  = "Sie hat jedes Buch im Haus gelesen. Bei dir ist sie noch im spannenden Teil.",
        desc_de  = "Löse 15 Sudokus auf Schwer.",
        title_en = "The Archivist",
        hint_en  = "She has read every book in the house. With you, she is still at the exciting part.",
        desc_en  = "Solve 15 Sudokus on Hard.",
    },
})

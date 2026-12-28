--[[
    ArcadiaNexus – Games/Minesweeper/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §17).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Minesweeper\\assets\\"

ArcadiaNexus.RegisterTrophies("MINESWEEPER", {
    {
        id = "MS_T_SOOT", nr = 1, rarity = "common",
        art = ASSET .. "ms_gnome_soot", box = { 256, 256, 47, 6, 219, 246 },
        need = { losses = 5 },
        title_de = "Gnom mit Rußmaske",
        hint_de  = "Er schwört, das sei Absicht gewesen. Augenbrauen wachsen ja nach.",
        desc_de  = "Tritt auf 5 Minen.",
        title_en = "Gnome with a Mask of Soot",
        hint_en  = "He swears he meant to do that. Eyebrows grow back, after all.",
        desc_en  = "Step on 5 mines.",
    },
    {
        id = "MS_T_FLAG", nr = 2, rarity = "common",
        art = ASSET .. "ms_flag", box = { 128, 128, 22, 12, 106, 103 },
        need = { achievement = "MS_WINS_BRONZE" },
        title_de = "Das misstrauische Fähnchen",
        hint_de  = "Es warnt lieber einmal zu viel, als selbst nachzusehen.",
        desc_de  = "Räume 5 Minenfelder.",
        title_en = "The Suspicious Little Flag",
        hint_en  = "It would rather warn you once too often than check for itself.",
        desc_en  = "Clear 5 minefields.",
    },
    {
        id = "MS_T_GNOME", nr = 3, rarity = "epic",
        art = ASSET .. "ms_gnome_focus", cheer = ASSET .. "ms_gnome_cheer", box = { 256, 256, 29, 44, 219, 246 },
        need = { achievement = "MS_HARD_SILBER" },
        title_de = "Gnom mit Hörrohr",
        hint_de  = "Er lauscht in den Schnee. Solange nichts tickt, hat er gute Laune.",
        desc_de  = "Räume 5 Minenfelder auf Schwer.",
        title_en = "Gnome with an Ear Trumpet",
        hint_en  = "He listens to the snow. As long as nothing ticks, he is in a good mood.",
        desc_en  = "Clear 5 minefields on Hard.",
    },
    {
        id = "MS_T_MINE", nr = 4, rarity = "legendary",
        art = ASSET .. "ms_mine", box = { 128, 128, 14, 10, 114, 118 },
        need = { achievement = "MS_HARD_GOLD" },
        title_de = "Die Mine, die nie dran war",
        hint_de  = "Sie hat so lange auf ihren großen Auftritt gewartet. Du kamst ihr jedes Mal zuvor.",
        desc_de  = "Räume 20 Minenfelder auf Schwer.",
        title_en = "The Mine That Never Got Its Turn",
        hint_en  = "It waited so long for its big moment. You beat it to it every time.",
        desc_en  = "Clear 20 minefields on Hard.",
    },
})

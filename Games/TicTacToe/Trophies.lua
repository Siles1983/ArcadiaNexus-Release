--[[
    ArcadiaNexus – Games/TicTacToe/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §3).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\TicTacToe\\assets\\"

ArcadiaNexus.RegisterTrophies("TICTACTOE", {
    {
        id = "TTT_T_KOBOLD", nr = 1, rarity = "common",
        art = ASSET .. "ttt_foe_kobold", box = { 256, 256, 16, 11, 242, 246 },
        need = { losses = 1, difficulty = "solo_easy_*" },
        title_de = "Der Kobold mit dem Geistesblitz",
        hint_de  = "Er trägt eine Kerze auf dem Kopf. Irgendwann geht auch ihm ein Licht auf.",
        desc_de  = "Verliere eine Partie gegen die leichte KI.",
        title_en = "The Kobold with the Bright Idea",
        hint_en  = "He wears a candle on his head. Sooner or later something had to light up.",
        desc_en  = "Lose a game against the easy AI.",
    },
    {
        id = "TTT_T_MUG", nr = 2, rarity = "common",
        art = ASSET .. "ttt_seal_won", box = { 128, 128, 12, 12, 118, 118 },
        need = { achievement = "TTT_SERIES_BRONZE" },
        title_de = "Der geprägte Bierkrug",
        hint_de  = "Der Wirt schenkt erst aus, wenn die Sache wirklich entschieden ist.",
        desc_de  = "Gewinne eine Serie (Best of 3) gegen die KI.",
        title_en = "The Minted Mug",
        hint_en  = "The innkeeper only pours once the matter is truly settled.",
        desc_en  = "Win a best-of-3 series against the AI.",
    },
    {
        id = "TTT_T_GOBLIN", nr = 3, rarity = "rare",
        art = ASSET .. "ttt_foe_goblin", box = { 256, 256, 16, 20, 242, 246 },
        need = { wins = 10, difficulty = "solo_normal_*" },
        title_de = "Goblin mit Monokel",
        hint_de  = "Er hat alles durchgerechnet. Nur dich nicht.",
        desc_de  = "Gewinne 10 Partien gegen die normale KI.",
        title_en = "Goblin with a Monocle",
        hint_en  = "He calculated everything. Except you.",
        desc_en  = "Win 10 games against the normal AI.",
    },
    {
        id = "TTT_T_MAGE", nr = 4, rarity = "rare",
        art = ASSET .. "ttt_foe_mage", box = { 256, 256, 16, 12, 242, 246 },
        need = { draws = 1, difficulty = "solo_hard_3_3" },
        title_de = "Die ungerührte Magierin",
        hint_de  = "Sie macht keine Fehler. Mach einfach auch keine.",
        desc_de  = "Spiele auf dem klassischen 3×3-Brett unentschieden gegen die schwere KI.",
        title_en = "The Unimpressed Mage",
        hint_en  = "She makes no mistakes. Simply don't make any either.",
        desc_en  = "Draw against the hard AI on the classic 3×3 board.",
    },
    {
        id = "TTT_T_SWORDS", nr = 5, rarity = "epic",
        art = ASSET .. "ttt_stone_swords", box = { 256, 256, 20, 20, 239, 240 },
        need = { achievement = "TTT_STREAK_GOLD" },
        title_de = "Klingen ohne Kratzer",
        hint_de  = "Stahl rostet, wenn man ihn einmal ruhen lässt. Dieser kam nie dazu.",
        desc_de  = "Gewinne 8 Serien in Folge gegen die KI, ohne Niederlage, Remis oder Abbruch.",
        title_en = "Blades Without a Scratch",
        hint_en  = "Steel rusts when it rests. This pair never got the chance.",
        desc_en  = "Win 8 series in a row against the AI without a loss, draw or abandonment.",
    },
})

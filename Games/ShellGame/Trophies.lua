--[[
    ArcadiaNexus – Games/ShellGame/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §22 und §47).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ShellGame\\Assets\\"

ArcadiaNexus.RegisterTrophies("SHELLGAME", {
    {
        id = "SHG_T_GRIN", nr = 1, rarity = "common",
        art = ASSET .. "gcs_dealer_gloat", box = { 256, 256, 35, 27, 239, 251 },
        bust = true,
        need = { losses = 10, difficulty = "round_*" },
        title_de = "Der Händler mit dem breiten Grinsen",
        hint_de  = "Er nimmt dein Gold nur in Verwahrung. Für immer, aber sehr sorgfältig.",
        desc_de  = "Verliere 10 Runden.",
        title_en = "The Dealer with the Broad Grin",
        hint_en  = "He is only keeping your gold safe. Forever, but very carefully.",
        desc_en  = "Lose 10 rounds.",
    },
    {
        id = "SHG_T_CUP", nr = 2, rarity = "common",
        art = ASSET .. "gcs_trophy_cup", box = { 256, 256, 33, 50, 222, 210 },
        need = { achievement = "SHG_PROFIT_SILBER" },
        title_de = "Becher ohne doppelten Boden",
        hint_de  = "Er wurde gründlich untersucht. Der Trick steckt leider woanders.",
        desc_de  = "Gewinne 10 Runden.",
        title_en = "Cup Without a False Bottom",
        hint_en  = "It has been thoroughly inspected. Sadly, the trick is somewhere else.",
        desc_en  = "Win 10 rounds.",
    },
    {
        id = "SHG_T_BALL", nr = 3, rarity = "rare",
        art = ASSET .. "gcs_ball_yellow", box = { 128, 128, 9, 9, 119, 119 },
        need = { wins = 10, difficulty = "round_hard" },
        title_de = "Kugel auf der Flucht",
        hint_de  = "Sie ist nie dort, wo man sie zuletzt gesehen hat. Es sei denn, man hat wirklich hingesehen.",
        desc_de  = "Gewinne 10 Runden auf Schwer.",
        title_en = "Ball on the Run",
        hint_en  = "It is never where you last saw it. Unless you were really looking.",
        desc_en  = "Win 10 rounds on Hard.",
    },
    {
        id = "SHG_T_ANGRY", nr = 4, rarity = "epic",
        art = ASSET .. "gcs_dealer_angry", box = { 256, 256, 16, 13, 239, 251 },
        bust = true,
        need = { achievement = "SHG_HIGHROLLER_GOLD" },
        title_de = "Der Händler ohne Wechselgeld",
        hint_de  = "Er behauptet, die Bank habe heute früher geschlossen. Deinetwegen.",
        desc_de  = "Erreiche 1.000 Gold Kapital.",
        title_en = "The Dealer Without Change",
        hint_en  = "He claims the bank closed early today. Because of you.",
        desc_en  = "Reach a capital of 1,000 gold.",
    },
    {
        id = "SHG_T_LURK", nr = 5, rarity = "epic",
        art = ASSET .. "gcs_dealer_lurk", box = { 256, 256, 17, 27, 239, 251 },
        bust = true,
        need = { stat = "winStreak", at = 5, difficulty = "round_hard" },
        title_de = "Der Händler, der genauer hinsieht",
        hint_de  = "Er sucht nach deinem Trick. Dass du einfach nur hinschaust, glaubt er nicht.",
        desc_de  = "Gewinne 5 Runden in Folge auf Schwer.",
        title_en = "The Dealer Who Looks More Closely",
        hint_en  = "He is trying to find your trick. He won't believe that you are simply watching.",
        desc_en  = "Win 5 rounds in a row on Hard.",
    },
})

--[[
    ArcadiaNexus – Games/BubbleShooter/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §27).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\BubbleShooter\\assets\\"

ArcadiaNexus.RegisterTrophies("BUBBLESHOOTER", {
    {
        id = "BS_T_SHOCK", nr = 1, rarity = "common",
        art = ASSET .. "ab_arcanist_shocked", box = { 512, 512, 161, 90, 387, 496 },
        need = { losses = 5 },
        title_de = "Die Arkanistin im Sperrfeuer",
        hint_de  = "Sie hatte alles berechnet. Bis auf die Decke.",
        desc_de  = "Scheitere 5-mal.",
        title_en = "The Arcanist Under Fire",
        hint_en  = "She had calculated everything. Except for the ceiling.",
        desc_en  = "Fail 5 times.",
    },
    {
        id = "BS_T_EYE", nr = 2, rarity = "common",
        art = ASSET .. "ab_orb_void", box = { 128, 128, 1, 1, 127, 127 },
        motion = "float",
        need = { achievement = "BS_DROP_SILBER" },
        title_de = "Das Auge, das alles fallen sieht",
        hint_de  = "Es blinzelt nie. Es könnte ja gerade etwas herunterkommen.",
        desc_de  = "Lass 10 Kugeln auf einmal fallen.",
        title_en = "The Eye That Sees Everything Fall",
        hint_en  = "It never blinks. Something might be coming down right now.",
        desc_en  = "Drop 10 orbs at once.",
    },
    {
        id = "BS_T_BOLT", nr = 3, rarity = "rare",
        art = ASSET .. "ab_power_lightning", box = { 128, 128, 16, 8, 112, 120 },
        need = { achievement = "BS_OVERCHARGE_SILBER" },
        title_de = "Blitz mit Überstunden",
        hint_de  = "Er sollte nur kurz vorbeischauen. Dann wurde es gerade spannend.",
        desc_de  = "Löse 10-mal Overcharge aus.",
        title_en = "Lightning on Overtime",
        hint_en  = "It only meant to drop by. Then things got exciting.",
        desc_en  = "Trigger Overcharge 10 times.",
    },
    {
        id = "BS_T_DRAGON", nr = 4, rarity = "epic",
        art = ASSET .. "ab_power_dragonfire", box = { 128, 128, 9, 8, 119, 120 },
        need = { achievement = "BS_COMBO_GOLD" },
        title_de = "Der Drache in der Kanone",
        hint_de  = "Er schläft im Rohr. Wer ohne Pause trifft, weckt ihn.",
        desc_de  = "Erreiche eine Kombo von 12.",
        title_en = "The Dragon in the Cannon",
        hint_en  = "It sleeps in the barrel. Keep hitting without a pause and it wakes up.",
        desc_en  = "Reach a combo of 12.",
    },
    {
        id = "BS_T_ARCANIST", nr = 5, rarity = "legendary",
        art = ASSET .. "ab_arcanist_aim", cheer = ASSET .. "ab_arcanist_cheer", box = { 512, 512, 96, 90, 383, 496 },
        need = { entry = "completedLevels", at = 100, difficulty = "shot_*" },
        title_de = "Die Arkanistin",
        hint_de  = "Die Halle ist leer, die Decke auch. Jetzt sieht sie zum ersten Mal, wie hübsch es hier ist.",
        desc_de  = "Schließe alle 100 Level der Kampagne auf derselben Schwierigkeit ab.",
        title_en = "The Arcanist",
        hint_en  = "The hall is clear, and so is the ceiling. Only now does she notice how pretty it is in here.",
        desc_en  = "Complete all 100 campaign levels on the same difficulty.",
    },
})

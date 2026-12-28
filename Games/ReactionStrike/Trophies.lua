--[[
    ArcadiaNexus – Games/ReactionStrike/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §8).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ReactionStrike\\assets\\"

ArcadiaNexus.RegisterTrophies("REACTIONSTRIKE", {
    {
        id = "RS_T_STAR", nr = 1, rarity = "common",
        art = ASSET .. "rs_star", box = { 256, 256, 16, 17, 240, 240 },
        need = { achievement = "RS_STRIKES_BRONZE" },
        title_de = "Stern mit kurzer Lebensdauer",
        hint_de  = "Er leuchtet nur, bis jemand wach genug ist.",
        desc_de  = "Lande 10 gültige Treffer.",
        title_en = "Short-Lived Star",
        hint_en  = "It only shines until somebody is awake enough.",
        desc_en  = "Land 10 valid strikes.",
    },
    {
        id = "RS_T_IMP", nr = 2, rarity = "common",
        art = ASSET .. "rs_imp_wait", cheer = ASSET .. "rs_imp_laugh", box = { 256, 256, 11, 25, 247, 248 },
        need = { losses = 10 },
        title_de = "Wichtel mit Trillerpfeife",
        hint_de  = "Er pfeift jeden zurück, der es eilig hat. Seine Backen tun schon weh.",
        desc_de  = "Leiste dir 10 Fehlversuche (Fehlstart oder Täuschung).",
        title_en = "Imp with a Whistle",
        hint_en  = "He blows the whistle on anyone in a hurry. His cheeks are sore already.",
        desc_en  = "Rack up 10 failed attempts (false starts or fakes).",
    },
    {
        id = "RS_T_SKULL", nr = 3, rarity = "rare",
        art = ASSET .. "rs_skull", box = { 256, 256, 60, 16, 197, 240 },
        motion = "flicker",
        need = { achievement = "RS_FAKEOUT_SILBER" },
        title_de = "Der ignorierte Schädel",
        hint_de  = "Er brennt vor Aufmerksamkeit. Gönn sie ihm nicht.",
        desc_de  = "Falle 20-mal nicht auf den Flammenschädel herein.",
        title_en = "The Ignored Skull",
        hint_en  = "It burns for attention. Don't give it any.",
        desc_en  = "Resist the flaming skull 20 times.",
    },
    {
        id = "RS_T_FLAG", nr = 4, rarity = "legendary",
        art = ASSET .. "rs_imp_cheer", box = { 256, 256, 9, 8, 242, 248 },
        need = { achievement = "RS_SPEED_SILBER" },
        title_de = "Die karierte Fahne",
        hint_de  = "Wer das hier zu Ende liest, war schon zu langsam.",
        desc_de  = "Reagiere in unter 200 ms.",
        title_en = "The Checkered Flag",
        hint_en  = "If you are still reading this, you were already too slow.",
        desc_en  = "React in under 200 ms.",
    },
})

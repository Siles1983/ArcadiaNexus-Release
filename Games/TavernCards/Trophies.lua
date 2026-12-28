--[[
    ArcadiaNexus – Games/TavernCards/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §36).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\TavernCards\\assets\\"

ArcadiaNexus.RegisterTrophies("TAVERNCARDS", {
    {
        id = "TC_T_BELL", nr = 1, rarity = "common",
        art = ASSET .. "tc_bell", box = { 128, 128, 18, 8, 110, 120 },
        need = { stat = "unosMissed", at = 1 },
        title_de = "Die Glocke, die niemand läutete",
        hint_de  = "Sie hing die ganze Zeit direkt neben dir.",
        desc_de  = "Lass dich erwischen, wenn du „Letzte Runde!“ vergisst.",
        title_en = "The Bell Nobody Rang",
        hint_en  = "It was hanging right next to you the whole time.",
        desc_en  = "Get caught forgetting your Last Call.",
    },
    {
        id = "TC_T_COOK", nr = 2, rarity = "common",
        art = ASSET .. "tc_guest_cook", box = { 256, 256, 10, 10, 246, 256 },
        bust = true,
        need = { achievement = "TC_WINS_BRONZE" },
        title_de = "Die Köchin mit dem Löffel",
        hint_de  = "Heute gibt es Eintopf. Gestern auch, und morgen steht er schon auf der Tafel.",
        desc_de  = "Gewinne eine Partie.",
        title_en = "The Cook with the Spoon",
        hint_en  = "It is stew today. It was stew yesterday, and tomorrow's is already on the board.",
        desc_en  = "Win a game.",
    },
    {
        id = "TC_T_TINKER", nr = 3, rarity = "rare",
        art = ASSET .. "tc_guest_tinker", box = { 256, 256, 10, 10, 246, 256 },
        bust = true,
        need = { stat = "unosCaught", at = 1 },
        title_de = "Die Tüftlerin mit der Lupe",
        hint_de  = "Ihr entgeht nichts, und deinen Mitspielern jetzt auch nichts mehr.",
        desc_de  = "Ertappe einen Mitspieler, der „Letzte Runde!“ vergessen hat.",
        title_en = "The Tinker with the Magnifier",
        hint_en  = "Nothing escapes her, and from now on nothing escapes you either.",
        desc_en  = "Catch a player who forgot their Last Call.",
    },
    {
        id = "TC_T_INNKEEPER", nr = 4, rarity = "epic",
        art = ASSET .. "tc_guest_innkeeper", box = { 256, 256, 11, 12, 245, 256 },
        bust = true,
        need = { wins = 10, difficulty = "solo_hard" },
        title_de = "Die Wirtin mit dem Zinnkrug",
        hint_de  = "Sie kennt jeden Trick im Haus. Deinen schreibt sie sich gerade auf.",
        desc_de  = "Gewinne 10 Partien auf Schwer.",
        title_en = "The Innkeeper with the Tin Mug",
        hint_en  = "She knows every trick in the house. She is just writing yours down.",
        desc_en  = "Win 10 games on Hard.",
    },
})

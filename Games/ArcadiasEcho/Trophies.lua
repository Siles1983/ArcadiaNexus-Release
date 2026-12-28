--[[
    ArcadiaNexus – Games/ArcadiasEcho/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §7).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArcadiasEcho\\assets\\"

ArcadiaNexus.RegisterTrophies("ARCADIASECHO", {
    {
        id = "AE_T_MOON", nr = 1, rarity = "common",
        art = ASSET .. "ae_rune_07", box = { 256, 256, 62, 53, 194, 203 },
        need = { achievement = "AE_SEQUENCE_BRONZE" },
        title_de = "Der nachgesprochene Mond",
        hint_de  = "Ein gutes Echo fängt klein an und hört dann einfach nicht auf.",
        desc_de  = "Merke dir eine Folge von 8 Runen.",
        title_en = "The Repeated Moon",
        hint_en  = "A good echo starts small and then simply refuses to stop.",
        desc_en  = "Remember a sequence of 8 runes.",
    },
    {
        id = "AE_T_OGRE", nr = 2, rarity = "common",
        art = ASSET .. "ae_ogre_wait", cheer = ASSET .. "ae_ogre_laugh", box = { 256, 256, 11, 50, 243, 256 },
        bust = true,
        need = { losses = 10 },
        title_de = "Oger mit zwei Meinungen",
        hint_de  = "Der eine Kopf lacht über dich. Der andere hat den Witz vergessen.",
        desc_de  = "Beende 10 Folgen mit einem Fehler.",
        title_en = "Ogre of Two Minds",
        hint_en  = "One head laughs at you. The other forgot the joke.",
        desc_en  = "End 10 sequences with a mistake.",
    },
    {
        id = "AE_T_KEY", nr = 3, rarity = "epic",
        art = ASSET .. "ae_rune_13", box = { 256, 256, 82, 53, 174, 203 },
        need = { achievement = "AE_SEQUENCE_SILBER" },
        title_de = "Schlüssel zum Hinterstübchen",
        hint_de  = "Ganz hinten im Kopf ist noch Platz. Man muss nur aufschließen.",
        desc_de  = "Merke dir eine Folge von 15 Runen.",
        title_en = "Key to the Back of the Mind",
        hint_en  = "There is still room at the very back of your head. You just have to unlock it.",
        desc_en  = "Remember a sequence of 15 runes.",
    },
    {
        id = "AE_T_CROWN", nr = 4, rarity = "legendary",
        art = ASSET .. "ae_rune_10", box = { 256, 256, 53, 62, 203, 194 },
        need = { achievement = "AE_SEQUENCE_GOLD" },
        title_de = "Krone des dritten Kopfes",
        hint_de  = "Zwei Köpfe reichen dafür nicht. Das haben die Oger selbst ausprobiert.",
        desc_de  = "Merke dir eine Folge von 25 Runen.",
        title_en = "Crown of the Third Head",
        hint_en  = "Two heads are not enough for this. The ogres have tried.",
        desc_en  = "Remember a sequence of 25 runes.",
    },
})

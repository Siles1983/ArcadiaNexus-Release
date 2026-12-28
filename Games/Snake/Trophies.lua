--[[
    ArcadiaNexus – Games/Snake/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §6).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Snake\\assets\\"

ArcadiaNexus.RegisterTrophies("SNAKE", {
    {
        id = "SNK_T_DIZZY", nr = 1, rarity = "common",
        art = ASSET .. "snk_head_dizzy", box = { 256, 256, 28, 17, 228, 220 },
        need = { losses = 10 },
        title_de = "Die Kopfwehkobra",
        hint_de  = "Die Wand war gestern auch schon da. Und vorgestern.",
        desc_de  = "Verliere 10 Partien.",
        title_en = "The Headache Cobra",
        hint_en  = "That wall was there yesterday too. And the day before.",
        desc_en  = "Lose 10 games.",
    },
    {
        id = "SNK_T_MOUSE", nr = 2, rarity = "common",
        art = ASSET .. "snk_mouse", box = { 128, 128, 10, 11, 118, 117 },
        need = { achievement = "SNK_LENGTH_BRONZE" },
        title_de = "Maus mit schlechtem Timing",
        hint_de  = "Sie wollte nur kurz über den Platz. Das wollten die anderen auch.",
        desc_de  = "Werde 15 Felder lang.",
        title_en = "Mouse with Bad Timing",
        hint_en  = "She only wanted to cross the square. So did all the others.",
        desc_en  = "Reach a length of 15.",
    },
    {
        id = "SNK_T_FROG", nr = 3, rarity = "rare",
        art = ASSET .. "snk_frog", box = { 128, 128, 10, 18, 118, 110 },
        need = { achievement = "SNK_LENGTH_SILBER" },
        title_de = "Der blaue Nachtisch",
        hint_de  = "Giftig, sagen die einen. Köstlich, sagt der lange Rest.",
        desc_de  = "Werde 30 Felder lang.",
        title_en = "The Blue Dessert",
        hint_en  = "Poisonous, some say. Delicious, says the long remainder.",
        desc_en  = "Reach a length of 30.",
    },
    {
        id = "SNK_T_EGG", nr = 4, rarity = "epic",
        art = ASSET .. "snk_egg", box = { 128, 128, 20, 10, 108, 118 },
        need = { achievement = "SNK_LENGTH_GOLD" },
        title_de = "Das Ei des Anstoßes",
        hint_de  = "Irgendwann passt der eigene Schwanz nicht mehr aus dem Weg. Dann wird es interessant.",
        desc_de  = "Werde 50 Felder lang.",
        title_en = "The Last Egg on the Menu",
        hint_en  = "At some point your own tail no longer fits out of the way. That is when it gets interesting.",
        desc_en  = "Reach a length of 50.",
    },
    {
        id = "SNK_T_PRIEST", nr = 5, rarity = "legendary",
        art = ASSET .. "snk_priest_calm", cheer = ASSET .. "snk_priest_cheer", box = { 256, 256, 14, 13, 243, 246 },
        bust = true,
        need = { score = 240, difficulty = "hard" },
        title_de = "Der Priester der vollen Schüssel",
        hint_de  = "Kleiner Tempel, großer Hunger. Er betet, dass du beides unterbringst.",
        desc_de  = "Erreiche auf Schwer 240 Punkte (60 Beutetiere).",
        title_en = "Priest of the Full Bowl",
        hint_en  = "Small temple, big appetite. He prays you can fit in both.",
        desc_en  = "Score 240 points on Hard (60 catches).",
    },
})

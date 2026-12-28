--[[
    ArcadiaNexus – Games/ShadowsConquest/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §9).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ShadowsConquest\\assets\\"

ArcadiaNexus.RegisterTrophies("SHADOWSCONQUEST", {
    {
        id = "SC_T_DARK", nr = 1, rarity = "common",
        art = ASSET .. "shc_lantern_off", box = { 256, 256, 26, 12, 230, 244 },
        need = { achievement = "SC_WINS_BRONZE" },
        title_de = "Laterne nach Feierabend",
        hint_de  = "Auch Licht braucht einmal Schlaf. Jemand muss es nur ins Bett bringen.",
        desc_de  = "Löse 5 Rätsel.",
        title_en = "Lantern After Hours",
        hint_en  = "Even light needs some sleep. Somebody just has to tuck it in.",
        desc_en  = "Solve 5 puzzles.",
    },
    {
        id = "SC_T_BRIGHT", nr = 2, rarity = "common",
        art = ASSET .. "shc_lantern_on", box = { 256, 256, 26, 37, 230, 244 },
        motion = "flicker",
        need = { losses = 1 },
        title_de = "Die letzte brennende Laterne",
        hint_de  = "Eine bleibt immer an. Meistens die, auf die du gerade nicht geschaut hast.",
        desc_de  = "Scheitere einmal am Zuglimit.",
        title_en = "The Last Burning Lantern",
        hint_en  = "There is always one left. Usually the one you weren't looking at.",
        desc_en  = "Run out of moves once with the move limit on.",
    },
    {
        id = "SC_T_SNUFFER", nr = 3, rarity = "rare",
        art = ASSET .. "shc_snuffer", box = { 256, 256, 8, 22, 248, 248 },
        need = { achievement = "SC_HARD_SILBER" },
        title_de = "Das silberne Löschhütchen",
        hint_de  = "Für kleine Lichter reicht ein Atemzug. Für große braucht man Werkzeug.",
        desc_de  = "Löse 10 schwere Rätsel.",
        title_en = "The Silver Snuffer",
        hint_en  = "For small lights, a breath will do. For big ones you need a tool.",
        desc_en  = "Solve 10 hard puzzles.",
    },
    {
        id = "SC_T_WARDEN", nr = 4, rarity = "legendary",
        art = ASSET .. "shc_warden_calm", cheer = ASSET .. "shc_warden_happy", box = { 512, 512, 132, 50, 417, 496 },
        need = { achievement = "SC_OPTIMAL_GOLD" },
        title_de = "Die Laternenwächterin",
        hint_de  = "Sie geht jeden Abend dieselbe Runde. Keinen Schritt zu viel.",
        desc_de  = "Löse 30 verschiedene Rätsel mit der kleinstmöglichen Zugzahl.",
        title_en = "The Lantern Keeper",
        hint_en  = "She walks the same round every night. Not one step too many.",
        desc_en  = "Solve 30 different puzzles in the minimum number of moves.",
    },
})

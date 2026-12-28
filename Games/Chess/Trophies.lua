--[[
    ArcadiaNexus – Games/Chess/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §20).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Chess\\assets\\"

ArcadiaNexus.RegisterTrophies("CHESS", {
    {
        id = "CHE_T_SHOCK", nr = 1, rarity = "common",
        art = ASSET .. "che_general_shock", box = { 256, 256, 34, 19, 220, 246 },
        need = { losses = 3 },
        title_de = "Der überrumpelte General",
        hint_de  = "Er hatte einen Plan. Der Gegner leider auch.",
        desc_de  = "Verliere 3 Partien.",
        title_en = "The Blindsided General",
        hint_en  = "He had a plan. Unfortunately, so did the enemy.",
        desc_en  = "Lose 3 games.",
    },
    {
        id = "CHE_T_PAWN", nr = 2, rarity = "common",
        art = ASSET .. "che_pawn_w", box = { 128, 128, 29, 40, 99, 120 },
        need = { achievement = "CHE_WINS_BRONZE" },
        title_de = "Bauer mit Ambitionen",
        hint_de  = "Er geht nur vorwärts. Umkehren hat ihm nie jemand beigebracht.",
        desc_de  = "Gewinne 5 Partien.",
        title_en = "Pawn with Ambitions",
        hint_en  = "He only walks forward. Nobody ever taught him to turn around.",
        desc_en  = "Win 5 games.",
    },
    {
        id = "CHE_T_KING", nr = 3, rarity = "rare",
        art = ASSET .. "che_king_b", box = { 128, 128, 24, 10, 104, 120 },
        need = { draws = 1 },
        title_de = "König mit offenem Ausgang",
        hint_de  = "Beide Seiten behaupten, es sei genau so geplant gewesen.",
        desc_de  = "Beende eine Partie unentschieden.",
        title_en = "King with an Open Ending",
        hint_en  = "Both sides claim it was planned exactly this way.",
        desc_en  = "Finish a game in a draw.",
    },
    {
        id = "CHE_T_KNIGHT", nr = 4, rarity = "rare",
        art = ASSET .. "che_knight_w", box = { 128, 128, 12, 16, 98, 120 },
        need = { achievement = "CHE_QUICK_SILBER" },
        title_de = "Das Pferd, das um die Ecke denkt",
        hint_de  = "Geradeaus wäre der kürzeste Weg. Es ist trotzdem früher da.",
        desc_de  = "Setze deinen Gegner in höchstens 12 Zügen matt.",
        title_en = "The Horse That Thinks Around Corners",
        hint_en  = "Straight ahead would be the shortest way. It still gets there first.",
        desc_en  = "Checkmate your opponent in at most 12 moves.",
    },
    {
        id = "CHE_T_GENERAL", nr = 5, rarity = "legendary",
        art = ASSET .. "che_general_think", cheer = ASSET .. "che_general_happy", box = { 256, 256, 36, 44, 220, 246 },
        need = { wins = 10, difficulty = "hard" },
        title_de = "Der General auf dem Hocker",
        hint_de  = "Früher führte er Armeen. Heute genügt ihm ein kleines Brett und ein ausgeschlafener Gegner.",
        desc_de  = "Gewinne 10 Partien gegen die schwere KI.",
        title_en = "The General on the Stool",
        hint_en  = "He used to lead armies. These days a small board and a well-rested opponent will do.",
        desc_en  = "Win 10 games against the hard AI.",
    },
})

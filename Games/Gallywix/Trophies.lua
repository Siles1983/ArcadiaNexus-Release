local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Gallywix/Trophies.lua
-- Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §46).
-- Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Gallywix\\assets\\"

ArcadiaNexus.RegisterTrophies("GALLYWIX", {
    {
        id = "GWX_T_PIG", nr = 1, rarity = "common",
        art = ASSET .. "gwx_trophy_pig", box = { 256, 256, 8, 8, 247, 248 },
        need = { losses = 3 },
        title_de = "Sparschwein mit Loch",
        hint_de  = "Es hat alles gegeben. Danach kam noch die Bearbeitungsgebühr.",
        desc_de  = "Verliere 3 Partien.",
        title_en = "Piggy Bank with a Hole",
        hint_en  = "It gave everything it had. Then came the processing fee.",
        desc_en  = "Lose 3 games.",
    },
    {
        id = "GWX_T_POINTER", nr = 2, rarity = "common",
        art = ASSET .. "pointer\\pointer_gallywix", box = { 256, 256, 35, 68, 221, 238 },
        need = { achievement = "GWX_ROUNDS_BRONZE" },
        title_de = "Der unbestechliche Zeiger",
        hint_de  = "Er zeigt immer die Wahrheit. Der Handelsprinz sucht schon Ersatz.",
        desc_de  = "Entscheide 10 Rätselrunden für dich.",
        title_en = "The Incorruptible Pointer",
        hint_en  = "It always points to the truth. The Trade Prince is already looking for a replacement.",
        desc_en  = "Win 10 puzzle rounds.",
    },
    {
        id = "GWX_T_SPIN", nr = 3, rarity = "rare",
        art = ASSET .. "symbol\\extra_spin_neutral", box = { 128, 128, 9, 3, 119, 124 },
        need = { achievement = "GWX_INSURED_GOLD" },
        title_de = "Police für ein halbes Unglück",
        hint_de  = "Der Zug ist versichert, das Geld nicht. Das stand auf der Rückseite, ganz unten.",
        desc_de  = "Bleibe nach einem Bankrott durch einen Extradreh am Zug.",
        title_en = "Policy for Half a Disaster",
        hint_en  = "Your turn is insured, your money is not. It said so on the back, at the very bottom.",
        desc_en  = "Keep your turn after a bankruptcy by using an extra spin.",
    },
    {
        id = "GWX_T_WHEEL", nr = 4, rarity = "epic",
        art = ASSET .. "gwx_trophy_wheel", box = { 256, 256, 4, 4, 252, 252 },
        need = { achievement = "GWX_SWEEP_GOLD" },
        title_de = "Das Rad des Handelsprinzen",
        hint_de  = "Es wurde sorgfältig ausgewuchtet, zu seinen Gunsten. Heute hat es sich verrechnet.",
        desc_de  = "Entscheide alle drei Rätselrunden einer Partie für dich.",
        title_en = "The Trade Prince's Wheel",
        hint_en  = "It was carefully balanced, in his favor. Today it miscalculated.",
        desc_en  = "Win all three puzzle rounds of a game.",
    },
})

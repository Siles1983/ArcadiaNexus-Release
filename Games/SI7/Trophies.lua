--[[
    ArcadiaNexus – Games/SI7/Trophies.lua
    Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §30).
    Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\SI7\\assets\\"

ArcadiaNexus.RegisterTrophies("SI7", {
    {
        id = "SI7_T_NOTES", nr = 1, rarity = "common",
        art = ASSET .. "si7_role_agent_blue", box = { 256, 256, 14, 9, 242, 250 },
        need = { achievement = "SI7_MISSIONS_BRONZE" },
        title_de = "Die Agentin mit dem Notizblock",
        hint_de  = "Sie schreibt alles mit. Sogar, dass sie gerade mitschreibt.",
        desc_de  = "Schließe einen Einsatz im Mehrspieler ab.",
        title_en = "The Agent with the Notepad",
        hint_en  = "She writes everything down. Even that she is writing it down.",
        desc_en  = "Complete a multiplayer mission.",
    },
    {
        id = "SI7_T_HAT", nr = 2, rarity = "common",
        art = ASSET .. "si7_seal_civil", box = { 128, 128, 7, 7, 121, 121 },
        need = { losses = 3 },
        title_de = "Hut eines Unbeteiligten",
        hint_de  = "Er wollte nur Brot kaufen. Jetzt steht er in drei Akten.",
        desc_de  = "Verliere 3 Einsätze im Mehrspieler.",
        title_en = "Hat of an Innocent Bystander",
        hint_en  = "He only wanted to buy bread. Now he appears in three files.",
        desc_en  = "Lose 3 multiplayer missions.",
    },
    {
        id = "SI7_T_DAGGER", nr = 3, rarity = "rare",
        art = ASSET .. "si7_seal_kill", box = { 128, 128, 2, 2, 126, 126 },
        need = { achievement = "SI7_ASSASSIN_BRONZE" },
        title_de = "Das Siegel, das keiner anfassen wollte",
        hint_de  = "Alle wussten, dass es irgendwo liegt. Die Gegenseite weiß es jetzt genauer.",
        desc_de  = "Gewinne im Mehrspieler, weil die Gegenseite den Assassinen aufdeckt.",
        title_en = "The Seal Nobody Wanted to Touch",
        hint_en  = "Everybody knew it was out there somewhere. The other side now knows exactly where.",
        desc_en  = "Win in multiplayer because the other side reveals the assassin.",
    },
    {
        id = "SI7_T_SPY", nr = 4, rarity = "epic",
        art = ASSET .. "si7_role_spy_red", box = { 256, 256, 14, 9, 242, 250 },
        need = { achievement = "SI7_CLEARED_SILBER" },
        title_de = "Die Spionin mit der Kapuze",
        hint_de  = "Ein einziges Wort genügt ihr. Leider versteht es meistens nur sie selbst.",
        desc_de  = "Finde in 5 gewonnenen Mehrspieler-Einsätzen alle Agenten deines Teams.",
        title_en = "The Spy in the Hood",
        hint_en  = "A single word is all she needs. Sadly, she is usually the only one who gets it.",
        desc_en  = "Find all agents of your team in 5 multiplayer victories.",
    },
})

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/AlienDefense/Trophies.lua
-- Trophäen für das Tab „Sammlungen“ (Texte: docs/GDD/Sammlungen/02_TROPHAEENLISTE.md §38).
-- Felder und Bedingungen: Kopf von Core/CollectionManager.lua. `id` und `nr` bleiben für immer gleich.

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\AlienDefense\\assets\\"

ArcadiaNexus.RegisterTrophies("ALIENDEFENSE", {
    {
        id = "AD_T_SAUCER", nr = 1, rarity = "common",
        art = ASSET .. "ad_scout", box = { 180, 120, 8, 8, 172, 112 },
        motion = "float",
        need = { achievement = "AD_KILLS_BRONZE" },
        title_de = "Verbeulte Untertasse",
        hint_de  = "Der Pilot schwört, die Beule sei schon vorher da gewesen. Welche davon, sagt er nicht.",
        desc_de  = "Besiege insgesamt 50 Aliens.",
        title_en = "Dented Saucer",
        hint_en  = "The pilot swears the dent was already there. He won't say which one.",
        desc_en  = "Defeat 50 aliens in total.",
    },
    {
        id = "AD_T_HEALER", nr = 2, rarity = "common",
        art = ASSET .. "ad_healer", box = { 168, 168, 11, 11, 157, 157 },
        motion = "float",
        need = { losses = 3 },
        title_de = "Der Heiler mit dem flauen Magen",
        hint_de  = "Er kann alle verarzten, nur sich selbst nicht. Deine Basis hatte leider auch keinen Termin mehr.",
        desc_de  = "Verliere 3 Durchgänge.",
        title_en = "The Healer with the Queasy Stomach",
        hint_en  = "He can patch up anyone but himself. Sadly, your base couldn't get an appointment either.",
        desc_en  = "Lose 3 runs.",
    },
    {
        id = "AD_T_HOOK", nr = 3, rarity = "rare",
        art = ASSET .. "ad_hook_arm", box = { 156, 204, 11, 11, 145, 193 },
        hang = true,
        need = { achievement = "AD_WAVES_SILBER" },
        title_de = "Haken des Abschleppers",
        hint_de  = "Du standest im Parkverbot, sagt er. Mit dem ganzen Haus.",
        desc_de  = "Überstehe Welle 10.",
        title_en = "The Tower's Hook",
        hint_en  = "You were parked illegally, he says. With the entire house.",
        desc_en  = "Survive wave 10.",
    },
    {
        id = "AD_T_SHEEP", nr = 4, rarity = "epic",
        art = ASSET .. "ad_sheep", box = { 420, 300, 8, 8, 412, 292 },
        motion = "float",
        need = { achievement = "AD_WAVES_GOLD" },
        title_de = "Das Mutterschaf",
        hint_de  = "Jemand hat beim Bauplan ein Wort falsch gelesen. Geflogen ist es trotzdem.",
        desc_de  = "Überstehe Welle 20.",
        title_en = "The Mother Sheep",
        hint_en  = "Somebody misread a word on the blueprint. It flew anyway.",
        desc_en  = "Survive wave 20.",
    },
    {
        id = "AD_T_CLAIM", nr = 5, rarity = "legendary",
        art = ASSET .. "ad_claim", box = { 720, 360, 12, 11, 708, 321 },
        motion = "float",
        need = { wins = 1, difficulty = "hard" },
        title_de = "Der Oberreklamator",
        hint_de  = "Er wollte die Erde umtauschen, wegen kleiner Mängel. Du hast den Kassenzettel nicht anerkannt.",
        desc_de  = "Überstehe alle 30 Wellen auf Schwer.",
        title_en = "The Grand Claimant",
        hint_en  = "He wanted to return the Earth because of minor defects. You refused to accept the receipt.",
        desc_en  = "Survive all 30 waves on Hard.",
    },
})

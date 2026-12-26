local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Totemfall/Levels.lua
-- Karten und Wellen der Kampagne, nur Daten. Regeln: Logic.lua. Balance: _tools/test_tf_logic.py --report

local D = {}
ArcadiaNexus.TF_Levels = D

D.VERSION = 1      -- erhöhen, wenn sich Karten oder Wellen ändern: unterbrochene Partien beginnen dann neu

-- paths: Wege als Ecken in Feldern (nur gerade Strecken), alle enden am Riss. Feld 0, 15 oder 11 liegt außerhalb.
-- from: Name des Eingangs je Weg (Language.lua: from_…)
D.MAPS = {
    barrens = {
        rift = { 10, 8 },
        from = { "top_left", "bottom_left" },
        paths = {
            { { 0, 2 }, { 5, 2 }, { 5, 5 }, { 9, 5 }, { 9, 2 }, { 12, 2 }, { 12, 8 }, { 10, 8 } },
            { { 0, 9 }, { 3, 9 }, { 3, 7 }, { 7, 7 }, { 7, 5 }, { 9, 5 }, { 9, 2 }, { 12, 2 }, { 12, 8 }, { 10, 8 } },
        },
    },
    felwood = {
        rift = { 13, 5 },
        from = { "left", "top" },
        paths = {
            { { 0, 8 }, { 4, 8 }, { 4, 3 }, { 8, 3 }, { 8, 8 }, { 13, 8 }, { 13, 5 } },
            { { 11, 0 }, { 11, 3 }, { 8, 3 }, { 8, 8 }, { 13, 8 }, { 13, 5 } },
        },
    },
    blackrock = {
        rift = { 9, 5 },
        from = { "left", "bottom", "right" },
        paths = {
            { { 0, 3 }, { 3, 3 }, { 3, 8 }, { 7, 8 }, { 7, 2 }, { 11, 2 }, { 11, 5 }, { 9, 5 } },
            { { 10, 11 }, { 10, 8 }, { 7, 8 }, { 7, 2 }, { 11, 2 }, { 11, 5 }, { 9, 5 } },
            { { 15, 9 }, { 13, 9 }, { 13, 2 }, { 11, 2 }, { 11, 5 }, { 9, 5 } },
        },
    },
    blasted = {
        rift = { 12, 3 },
        from = { "left", "top", "right" },
        paths = {
            { { 0, 5 }, { 3, 5 }, { 3, 9 }, { 6, 9 }, { 6, 4 }, { 9, 4 }, { 9, 8 }, { 12, 8 }, { 12, 3 } },
            { { 6, 0 }, { 6, 4 }, { 9, 4 }, { 9, 8 }, { 12, 8 }, { 12, 3 } },
            { { 15, 10 }, { 9, 10 }, { 9, 8 }, { 12, 8 }, { 12, 3 } },
        },
    },
}

-- lanes = offene Eingänge, totems = erlaubte Totems (ohne Angabe alle), mana = Startmana, hard = Faktor auf alle Lebenspunkte.
-- Gruppe einer Welle: Gegner, Anzahl, Weg (0 = reihum über alle offenen), Abstand in s, Beginn in s. hp = Faktor auf die Lebenspunkte.
D.LEVELS = {
    -- Kapitel 1: Brachland
    { map = "barrens", lanes = { 1 }, mana = 190, hard = 1.2, totems = { "water", "air" }, waves = {
        { hp = 1.0, { "void", 6, 0, 1.5, 0 } },
        { hp = 1.1, { "imp", 10, 0, 0.7, 0 } },
        { hp = 1.3, { "void", 10, 0, 1.1, 0 } },
        { hp = 1.5, { "void", 8, 0, 1.2, 0 }, { "imp", 12, 0, 0.6, 4 } },
        { hp = 1.8, { "void", 18, 0, 0.7, 0 } },
    } },
    { map = "barrens", lanes = { 1 }, mana = 200, hard = 1.3, totems = { "fire", "earth" }, waves = {
        { hp = 1.0, { "void", 8, 0, 1.3, 0 } },
        { hp = 1.1, { "imp", 14, 0, 0.6, 0 } },
        { hp = 1.2, { "guard", 2, 0, 3.0, 0 }, { "void", 6, 0, 1.2, 3 } },
        { hp = 1.4, { "void", 14, 0, 0.8, 0 } },
        { hp = 1.6, { "imp", 26, 0, 0.35, 0 } },
        { hp = 1.8, { "guard", 4, 0, 2.5, 0 }, { "void", 12, 0, 0.8, 3 } },
    } },
    { map = "barrens", lanes = { 1, 2 }, mana = 190, hard = 1.6, waves = {
        { hp = 1.00, { "void", 8, 1, 1.3, 0 } },
        { hp = 1.10, { "imp", 14, 2, 0.6, 0 } },
        { hp = 1.20, { "void", 8, 1, 1.1, 0 }, { "void", 6, 2, 1.1, 3 } },
        { hp = 1.40, { "guard", 3, 1, 3.0, 0 }, { "imp", 12, 2, 0.6, 4 } },
        { hp = 1.60, { "void", 18, 0, 0.7, 0 }, { "guard", 2, 2, 3.0, 5 } },
        { hp = 1.80, { "imp", 32, 0, 0.35, 0 } },
        { hp = 2.00, { "guard", 5, 0, 2.2, 0 }, { "void", 10, 0, 0.9, 3 } },
        { hp = 2.30, { "guard", 5, 0, 2.0, 0 }, { "void", 14, 0, 0.8, 2 }, { "imp", 16, 0, 0.5, 8 } },
    } },
    -- Kapitel 2: Teufelswald
    { map = "felwood", lanes = { 1 }, mana = 190, hard = 1.15, waves = {
        { hp = 1.0, { "void", 9, 0, 1.2, 0 } },
        { hp = 1.1, { "infernal", 2, 0, 3.0, 0 }, { "void", 5, 0, 1.2, 3 } },
        { hp = 1.3, { "imp", 20, 0, 0.45, 0 } },
        { hp = 1.5, { "infernal", 4, 0, 2.2, 0 }, { "void", 8, 0, 1.0, 2 } },
        { hp = 1.7, { "guard", 5, 0, 2.2, 0 }, { "imp", 12, 0, 0.5, 4 } },
        { hp = 1.9, { "void", 22, 0, 0.55, 0 } },
        { hp = 2.1, { "infernal", 7, 0, 1.8, 0 }, { "guard", 2, 0, 3.0, 4 } },
        { hp = 2.4, { "infernal", 6, 0, 1.8, 0 }, { "imp", 24, 0, 0.4, 3 }, { "guard", 4, 0, 2.5, 6 } },
    } },
    { map = "felwood", lanes = { 1, 2 }, mana = 200, hard = 1.2, waves = {
        { hp = 1.0, { "void", 9, 1, 1.2, 0 } },
        { hp = 1.1, { "hunter", 5, 1, 1.6, 0 } },
        { hp = 1.2, { "void", 8, 1, 1.1, 0 }, { "imp", 8, 2, 0.7, 5 } },
        { hp = 1.4, { "hunter", 7, 0, 1.3, 0 }, { "void", 6, 2, 1.1, 3 } },
        { hp = 1.6, { "guard", 4, 1, 2.4, 0 }, { "imp", 14, 2, 0.5, 4 } },
        { hp = 1.8, { "hunter", 8, 1, 1.0, 0 }, { "infernal", 3, 2, 2.4, 3 } },
        { hp = 2.0, { "void", 24, 0, 0.5, 0 } },
        { hp = 2.2, { "hunter", 10, 0, 0.9, 0 }, { "infernal", 8, 0, 1.8, 3 }, { "imp", 10, 0, 0.5, 8 } },
    } },
    { map = "felwood", lanes = { 1, 2 }, mana = 200, hard = 1, waves = {
        { hp = 1.0, { "void", 10, 0, 1.1, 0 } },
        { hp = 1.1, { "imp", 18, 0, 0.5, 0 } },
        { hp = 1.2, { "guard", 3, 1, 2.8, 0 }, { "hunter", 4, 2, 1.5, 4 } },
        { hp = 1.4, { "infernal", 5, 0, 2.0, 0 }, { "void", 8, 0, 1.0, 2 } },
        { hp = 1.5, { "hunter", 10, 0, 0.9, 0 } },
        { hp = 1.7, { "imp", 34, 0, 0.32, 0 } },
        { hp = 1.9, { "guard", 6, 0, 2.0, 0 }, { "void", 12, 0, 0.8, 3 } },
        { hp = 2.1, { "infernal", 7, 0, 1.6, 0 }, { "hunter", 7, 0, 1.1, 4 } },
        { hp = 2.3, { "void", 18, 0, 0.6, 0 }, { "guard", 5, 1, 2.4, 3 }, { "imp", 16, 2, 0.5, 6 } },
        { hp = 2.4, { "boss", 1, 1, 1, 0 }, { "void", 12, 0, 1.0, 3 }, { "hunter", 8, 0, 1.2, 12 } },
    } },
    -- Kapitel 3: Schwarzfels
    { map = "blackrock", lanes = { 1, 2 }, mana = 200, hard = 1.2, waves = {
        { hp = 1.0, { "void", 10, 1, 1.1, 0 } },
        { hp = 1.1, { "void", 8, 1, 0.9, 0 }, { "warlock", 1, 1, 1, 3 } },
        { hp = 1.2, { "imp", 18, 0, 0.5, 0 } },
        { hp = 1.4, { "guard", 3, 1, 2.2, 0 }, { "warlock", 1, 1, 1, 3 }, { "void", 6, 2, 1.1, 5 } },
        { hp = 1.6, { "hunter", 9, 0, 1.0, 0 } },
        { hp = 1.7, { "infernal", 5, 0, 1.8, 0 }, { "warlock", 2, 0, 3.0, 2 } },
        { hp = 1.9, { "void", 22, 0, 0.5, 0 }, { "warlock", 2, 0, 4.0, 3 } },
        { hp = 2.1, { "guard", 6, 0, 1.8, 0 }, { "warlock", 2, 0, 3.0, 3 } },
        { hp = 2.2, { "imp", 36, 0, 0.3, 0 }, { "hunter", 5, 1, 1.4, 4 } },
        { hp = 2.4, { "guard", 5, 0, 2.0, 0 }, { "void", 14, 0, 0.7, 2 }, { "warlock", 3, 0, 3.0, 3 } },
    } },
    { map = "blackrock", lanes = { 1, 2 }, mana = 200, hard = 1.15, waves = {
        { hp = 1.0, { "imp", 14, 0, 0.6, 0 } },
        { hp = 1.1, { "void", 12, 0, 0.9, 0 } },
        { hp = 1.3, { "hunter", 5, 1, 1.4, 0 }, { "guard", 2, 2, 3.0, 2 } },
        { hp = 1.5, { "infernal", 4, 0, 2.0, 0 }, { "imp", 14, 0, 0.5, 3 } },
        { hp = 1.6, { "guard", 4, 1, 2.0, 0 }, { "void", 10, 2, 0.8, 2 }, { "warlock", 1, 1, 1, 4 } },
        { hp = 1.8, { "hunter", 12, 0, 0.8, 0 } },
        { hp = 2.0, { "infernal", 6, 1, 1.8, 0 }, { "guard", 3, 2, 2.6, 3 } },
        { hp = 2.2, { "void", 26, 0, 0.45, 0 }, { "warlock", 2, 0, 4.0, 3 } },
        { hp = 2.3, { "guard", 5, 0, 2.0, 0 }, { "imp", 24, 0, 0.4, 3 } },
        { hp = 2.5, { "infernal", 5, 0, 2.0, 0 }, { "guard", 4, 0, 2.4, 2 }, { "hunter", 8, 0, 1.0, 7 }, { "warlock", 2, 1, 4.0, 4 } },
    } },
    { map = "blackrock", lanes = { 1, 2, 3 }, mana = 220, hard = 1.1, waves = {
        { hp = 1.0, { "void", 9, 1, 1.1, 0 } },
        { hp = 1.1, { "imp", 8, 2, 0.6, 0 }, { "imp", 6, 3, 0.8, 4 } },
        { hp = 1.2, { "void", 14, 0, 0.8, 0 } },
        { hp = 1.4, { "guard", 3, 1, 2.6, 0 }, { "hunter", 5, 2, 1.3, 4 } },
        { hp = 1.5, { "imp", 30, 0, 0.35, 0 } },
        { hp = 1.7, { "infernal", 5, 1, 1.8, 0 }, { "void", 8, 3, 1.0, 5 } },
        { hp = 1.8, { "void", 18, 0, 0.6, 0 }, { "warlock", 2, 1, 4.0, 3 } },
        { hp = 2.0, { "hunter", 12, 0, 0.8, 0 }, { "guard", 3, 1, 2.5, 2 } },
        { hp = 2.1, { "guard", 6, 0, 2.0, 0 }, { "imp", 18, 0, 0.5, 4 } },
        { hp = 2.3, { "boss", 1, 1, 1, 0 }, { "imp", 18, 0, 0.6, 3 }, { "void", 9, 2, 1.0, 8 }, { "warlock", 1, 1, 1, 2 } },
    } },
    -- Kapitel 4: Verwüstete Lande
    { map = "blasted", lanes = { 1, 2 }, mana = 200, hard = 1.2, waves = {
        { hp = 1.0, { "void", 10, 1, 1.0, 0 } },
        { hp = 1.1, { "hunter", 6, 0, 1.3, 0 } },
        { hp = 1.3, { "guard", 3, 1, 2.4, 0 }, { "imp", 10, 2, 0.6, 4 } },
        { hp = 1.5, { "void", 18, 0, 0.6, 0 }, { "warlock", 1, 1, 1, 3 } },
        { hp = 1.6, { "infernal", 6, 0, 1.7, 0 } },
        { hp = 1.8, { "imp", 36, 0, 0.3, 0 } },
        { hp = 2.0, { "guard", 6, 0, 1.8, 0 }, { "hunter", 6, 0, 1.1, 4 } },
        { hp = 2.2, { "void", 22, 0, 0.5, 0 }, { "warlock", 3, 0, 3.0, 2 } },
        { hp = 2.4, { "infernal", 7, 0, 1.5, 0 }, { "imp", 20, 0, 0.45, 4 } },
        { hp = 2.6, { "guard", 7, 0, 1.7, 0 }, { "hunter", 8, 0, 1.0, 4 }, { "warlock", 2, 0, 3.0, 3 } },
    } },
    { map = "blasted", lanes = { 1, 2, 3 }, mana = 220, hard = 1.15, waves = {
        { hp = 1.0, { "void", 9, 1, 1.1, 0 } },
        { hp = 1.1, { "imp", 14, 0, 0.6, 0 } },
        { hp = 1.2, { "hunter", 6, 0, 1.3, 0 }, { "void", 6, 1, 1.1, 2 } },
        { hp = 1.4, { "guard", 4, 0, 2.2, 0 }, { "void", 6, 3, 1.1, 3 } },
        { hp = 1.6, { "infernal", 6, 0, 1.7, 0 }, { "warlock", 1, 1, 1, 2 } },
        { hp = 1.8, { "void", 24, 0, 0.5, 0 } },
        { hp = 2.0, { "hunter", 12, 0, 0.8, 0 }, { "guard", 3, 1, 2.4, 2 } },
        { hp = 2.1, { "imp", 40, 0, 0.28, 0 } },
        { hp = 2.3, { "guard", 6, 0, 1.8, 0 }, { "infernal", 4, 0, 2.2, 4 }, { "warlock", 2, 0, 3.0, 4 } },
        { hp = 2.5, { "boss", 1, 1, 1, 0 }, { "hunter", 9, 0, 1.1, 4 }, { "void", 15, 0, 0.8, 8 } },
    } },
    { map = "blasted", lanes = { 1, 2, 3 }, mana = 220, hard = 1.15, waves = {
        { hp = 1.0, { "void", 10, 0, 1.0, 0 } },
        { hp = 1.1, { "imp", 18, 0, 0.5, 0 } },
        { hp = 1.2, { "guard", 3, 1, 2.4, 0 }, { "hunter", 4, 2, 1.4, 4 } },
        { hp = 1.4, { "void", 16, 0, 0.7, 0 }, { "warlock", 1, 1, 1, 3 } },
        { hp = 1.5, { "infernal", 6, 0, 1.7, 0 }, { "imp", 10, 3, 0.6, 4 } },
        { hp = 1.7, { "hunter", 12, 0, 0.8, 0 } },
        { hp = 1.8, { "guard", 6, 0, 1.8, 0 }, { "warlock", 2, 0, 3.0, 2 } },
        { hp = 2.0, { "void", 26, 0, 0.45, 0 } },
        { hp = 2.1, { "infernal", 7, 0, 1.5, 0 }, { "hunter", 7, 0, 1.1, 3 } },
        { hp = 2.2, { "imp", 42, 0, 0.27, 0 }, { "guard", 3, 1, 2.5, 3 } },
        { hp = 2.4, { "guard", 6, 0, 1.8, 0 }, { "void", 16, 0, 0.6, 3 }, { "warlock", 3, 0, 3.0, 3 } },
        { hp = 2.5, { "pit", 1, 1, 1, 0 }, { "void", 12, 0, 1.0, 4 }, { "hunter", 6, 0, 1.5, 14 } },
    } },
}

D.COUNT = #D.LEVELS
D.PER_CHAPTER = 3
D.CHAPTERS = { "barrens", "felwood", "blackrock", "blasted" }

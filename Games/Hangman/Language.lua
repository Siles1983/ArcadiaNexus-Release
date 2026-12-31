-- Hangman UI localization.
-- Puzzle content is intentionally kept in Words_deDE.lua and Words_enUS.lua.

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("HANGMAN", "deDE", {
    btn_book = "Ergebnis verbuchen",
    msg_pending = "Ergebnis noch offen",
    msg_invalid_save = "Speicherstand nicht kompatibel",
    pending_detail = "Die Partie ist beendet. Die Buchung kann sicher wiederholt werden.",
    errors_label = "Fehler",
    wrong_label = "Falsch",
    sealed = "Portal versiegelt!",
    opened = "Portal geöffnet!",
    perfect_count = "Perfekte Lösungen seit dem Umbau: %d",
    box_theme = "Dämon",
    pet_choice = "Pet für die nächste Runde",
    pet_preview = "Idle-Vorschau",
    reduced_motion = "Reduzierte Bewegung",
    pet_footer = "Die Auswahl gilt ab der nächsten Runde. Die aktuelle Runde behält ihr Pet.",
    lb_perfect = "Perfekte Lösungen seit dem Umbau",







    -- Dropdowns (Renderer)
    diff_easy       = "Einfach",
    diff_normal     = "Normal",
    diff_hard       = "Schwer",

    -- Buttons (Renderer)
    btn_exit        = "Beenden",
    btn_start       = "Spiel starten",

    -- GameOver-Panel (Renderer)
    go_word         = "Das gesuchte Wort: |cff%s%s|r",
    go_stats        = "|cff88ff88Gewonnen: %d|r   |cffff6666Verloren: %d|r",
    go_errors       = "Fehler: %d / %d · Übrige Fehlversuche: %d",
    btn_retry       = "Nochmal",
    btn_menu        = "Beenden",

    -- Settings-Panel: Box-Titel
    box_sounds      = "Sound",
    box_guide       = "Anleitung",

    -- Settings-Panel: Sounds
    sound_enabled   = "Soundeffekte",
    sound_start     = "Rundenstart",
    sound_hit       = "Richtiger Buchstabe",
    sound_error     = "Falscher Buchstabe",
    sound_win       = "Sieg",
    sound_lose      = "Niederlage",


    -- Settings-Panel: Spielanleitung
    guide_goal      = "|cffffff00Ziel:|r Versiegle das Portal: Errate das verborgene WoW-Lore-Wort, einen Buchstaben nach dem anderen.",
    guide_input     = "|cffffff00Eingabe:|r Klicke auf einen Buchstaben-Button oder tippe direkt auf der Tastatur.",
    guide_error     = "|cffffff00Fehler:|r Jeder Fehlversuch aktiviert ein Runensegment des Dunklen Portals.",
    guide_lose      = "|cffffff00Zu viele Fehler:|r Das Portal öffnet sich vollständig – Spiel verloren!",
    guide_hint      = "|cffaaaaaa Kategorie und Schwierigkeit vor dem Rundenstart wählen. Beenden verwirft die laufende Runde. Umlaute werden als AE/OE/UE geschrieben. Leicht=8 | Normal=6 | Schwer=4 Versuche.|r",
})
-- ============================================================
ArcadiaNexus.RegisterLocale("HANGMAN", "enUS", {
    btn_book = "Book result",
    msg_pending = "Result pending",
    msg_invalid_save = "Incompatible save",
    pending_detail = "The round has ended. Result booking can be retried safely.",
    errors_label = "Errors",
    wrong_label = "Wrong",
    sealed = "Portal sealed!",
    opened = "Portal opened!",
    perfect_count = "Perfect solutions since the update: %d",
    box_theme = "Demon",
    pet_choice = "Pet for the next round",
    pet_preview = "Idle preview",
    reduced_motion = "Reduced motion",
    pet_footer = "Selection applies to the next round. The current round keeps its pet.",
    lb_perfect = "Perfect solutions since the update",







    -- Dropdowns
    diff_easy       = "Easy",
    diff_normal     = "Normal",
    diff_hard       = "Hard",

    -- Buttons
    btn_exit        = "Exit",
    btn_start       = "Start Game",

    -- GameOver panel
    go_word         = "The word was: |cff%s%s|r",
    go_stats        = "|cff88ff88Won: %d|r   |cffff6666Lost: %d|r",
    go_errors       = "Errors: %d / %d · Remaining attempts: %d",
    btn_retry       = "Play again",
    btn_menu        = "Exit",

    -- Settings boxes
    box_sounds      = "Sound",
    box_guide       = "Guide",

    -- Sounds
    sound_enabled   = "Sound effects",
    sound_start     = "Round start",
    sound_hit       = "Correct letter",
    sound_error     = "Wrong letter",
    sound_win       = "Victory",
    sound_lose      = "Defeat",


    -- Guide
    guide_goal      = "|cffffff00Goal:|r Guess the hidden WoW-lore word, one letter at a time.",
    guide_input     = "|cffffff00Input:|r Click a letter button or type directly on the keyboard.",
    guide_error     = "|cffffff00Errors:|r Each wrong guess lights up a rune segment of the Dark Portal.",
    guide_lose      = "|cffffff00Too many errors:|r The portal fully opens – game lost!",
    guide_hint      = "|cffaaaaaa Choose category and difficulty before starting a round. Exit discards the current round. Umlauts use AE/OE/UE. Easy=8 | Normal=6 | Hard=4 attempts.|r",
})

-- Category labels are UI localization; puzzle answers and clues live in Words_*.lua.
ArcadiaNexus.RegisterLocale("HANGMAN_CATEGORIES", "deDE", {
    cat_all="Alle", cat_chars="Charaktere", cat_places="Orte",
    cat_weapons="Waffen", cat_raids="Schlachtzüge", cat_dungeons="Dungeons",
    cat_classes="Klassen", cat_races="Völker", cat_bosses="Bosse",
    cat_factions="Fraktionen", cat_creatures="Kreaturen", cat_professions="Berufe",
})

ArcadiaNexus.RegisterLocale("HANGMAN_CATEGORIES", "enUS", {
    cat_all="All", cat_chars="Characters", cat_places="Places",
    cat_weapons="Weapons", cat_raids="Raids", cat_dungeons="Dungeons",
    cat_classes="Classes", cat_races="Races", cat_bosses="Bosses",
    cat_factions="Factions", cat_creatures="Creatures", cat_professions="Professions",
})

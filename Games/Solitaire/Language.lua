-- ============================================================
--  Solitaire – Language.lua
--  Lokalisierung: deDE + enUS
--  catID: "SOLITAIRE"
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.RegisterLocale("SOLITAIRE", "deDE", {
    game_title          = "Solitaire",

    -- HUD / Labels
    lbl_score           = "Punkte",
    lbl_time            = "Zeit",
    lbl_pass            = "Durchlauf",
    lbl_theme           = "Kartenrückseite",
    lbl_card_backs      = "Kartenrückseiten:",

    -- Buttons
    btn_start           = "Spiel starten",
    btn_new_game        = "Neues Spiel",
    btn_exit            = "Beenden",
    btn_undo            = "Rückgängig",
    btn_auto_complete   = "Automatisch abschließen",
    btn_continue        = "Fortfahren",

    -- Modi
    mode_1card          = "1 Karte",
    mode_3card          = "3 Karten",

    -- Zustände
    state_win           = "Gewonnen!",
    state_gameover      = "Aufgegeben",

    -- Save-Slots
    menu_title          = "Solitaire",
    slot_info           = "%s · %s",
    slot_paused         = "läuft",
    confirm_overwrite   = "Spielstand überschreiben?",
    confirm_overwrite_body = "Slot %d enthält einen Spielstand.",
    confirm_delete      = "Spielstand wirklich löschen?",
    confirm_delete_body = "Slot %d wird geleert.",

    -- Themes
    theme_neutral       = "Neutral",
    theme_alliance      = "Allianz",
    theme_horde         = "Horde",

    -- Sound-Labels
    sound_enabled       = "Sound aktiv",
    sound_deal          = "Karte ziehen",
    sound_place         = "Karte ablegen",
    sound_foundation    = "Karte auf die Ablage",
    sound_invalid       = "Ungültiger Zug",
    sound_win           = "Sieg",
    sound_undo          = "Rückgängig",

    -- Settings-Boxen
    box_theme           = "Theme",
    box_sounds          = "Sound",
    box_guide           = "Anleitung",

    -- Spielanleitung
    guide_1             = "Ziel: alle 52 Karten auf die vier Ablagen legen.",
    guide_2             = "Ablagen: Ass bis König. Jede Ablage gehört fest zu einer Farbe, von links Kreuz, Karo, Herz und Pik. Eine passende Karte darfst du über jeder Ablage loslassen, sie geht auf die richtige.",
    guide_3             = "Spalten: abwechselnd Rot und Schwarz, absteigend.",
    guide_4             = "Leere Spalte: nur ein König, allein oder mit den Karten auf ihm.",
    guide_5             = "Doppelklick legt automatisch ab (Ablage bevorzugt). Karten lassen sich auch ziehen, aufliegende Karten kommen mit. Einfacher Klick: wählen, zweiter Klick: Ziel. Leertaste zieht vom Stapel, Strg+Z nimmt zurück, Esc hebt Auswahl auf.",
    guide_6             = "Rückgängig: bis zu 20 letzte Aktionen zurücknehmen. Jede Rücknahme kostet dauerhaft 15 Punkte; die Spielzeit läuft weiter.",
    guide_7             = "3-Karten-Modus: Ist der Stapel leer, werden die offenen Karten wieder zum Stapel. Ab Durchlauf 4 kostet das jeweils 20 Punkte, der erste Stapel zählt als Durchlauf 1. Im 1-Karten-Modus ist es kostenlos.",
    guide_8             = "Automatisch abschließen: nur wenn Stapel und offene Karten leer sind und in den Spalten alle Karten offen liegen. Manuelle Züge sind dabei gesperrt; Beenden pausiert.",

    guide_9 = "Aktionspunkte: Karte auf die Ablage +10, offene Karte in eine Spalte +5, Aufdecken +5, von der Ablage zurück -15. Kein Zeitbonus; Punkte mindestens 0.",
    guide_10 = "Top 3 zählen nur Siege nach Aktionspunkten, getrennt nach Modus.",
    guide_11 = "Kein legaler Zug beendet die Partie nicht automatisch. Aufgeben zählt nach Bestätigung als Niederlage; Beenden speichert ohne Ergebnis.",
    btn_forfeit = "Aufgeben", btn_cancel = "Abbrechen", btn_retry = "Erneut versuchen",
    confirm_forfeit = "Partie aufgeben?", confirm_forfeit_body = "Die Partie wird als Niederlage gewertet und kann danach nicht fortgesetzt werden.",
    result_pending = "Ergebnis konnte nicht gespeichert werden",
    slot_completed = "abgeschlossen",
    lb_current_scores = "Top 3 – Aktionspunkte (nur Siege)",
})

ArcadiaNexus.RegisterLocale("SOLITAIRE", "enUS", {
    game_title          = "Solitaire",

    lbl_score           = "Score",
    lbl_time            = "Time",
    lbl_pass            = "Pass",
    lbl_theme           = "Card back",
    lbl_card_backs      = "Card Backs:",

    btn_start           = "Start Game",
    btn_new_game        = "New Game",
    btn_exit            = "Exit",
    btn_undo            = "Undo",
    btn_auto_complete   = "Finish automatically",
    btn_continue        = "Continue",

    mode_1card          = "1 Card",
    mode_3card          = "3 Cards",

    state_win           = "You Win!",
    state_gameover      = "Given up",

    -- Save slots
    menu_title          = "Solitaire",
    slot_info           = "%s · %s",
    slot_paused         = "in progress",
    confirm_overwrite   = "Overwrite save?",
    confirm_overwrite_body = "Slot %d already has a save.",
    confirm_delete      = "Delete this save?",
    confirm_delete_body = "Slot %d will be cleared.",

    theme_neutral       = "Neutral",
    theme_alliance      = "Alliance",
    theme_horde         = "Horde",

    sound_enabled       = "Sound enabled",
    sound_deal          = "Draw card",
    sound_place         = "Place card",
    sound_foundation    = "Foundation",
    sound_invalid       = "Invalid move",
    sound_win           = "Win",
    sound_undo          = "Undo",

    box_theme           = "Theme",
    box_sounds          = "Sound",
    box_guide           = "Guide",

    guide_1             = "Goal: move all 52 cards to the 4 foundation piles.",
    guide_2             = "Foundations: Ace to King. Each foundation belongs to one suit, from the left Clubs, Diamonds, Hearts and Spades. You can drop a matching card on any foundation; it goes to the right one.",
    guide_3             = "Tableau: alternating Red/Black, descending.",
    guide_4             = "Empty tableau: only Kings allowed.",
    guide_5             = "Double-click auto-places a card (foundation first). You can also drag cards – the stack follows the cursor. Single click selects, second click chooses the target. Space draws, Ctrl+Z undoes, Esc cancels selection.",
    guide_6             = "Undo: revert up to 20 recent actions. Each undo permanently costs 15 points; elapsed time is never rewound.",
    guide_7             = "Draw-three: each recycle from pass 4 costs a flat 20 points. The initial stock is pass 1. Draw-one recycling is free.",
    guide_8             = "Finish automatically: available with empty stock/waste and all cards face-up and clearable. Manual moves are locked; Exit pauses the game.",

    guide_9 = "Action score: foundation +10, waste to tableau +5, reveal +5, foundation back -15. No time bonus; score cannot fall below 0.",
    guide_10 = "Top 3 include only wins by action score, separately per mode.",
    guide_11 = "No legal move never ends the game automatically. Confirmed Give up counts as a loss; Exit saves without a result.",
    btn_forfeit = "Give up", btn_cancel = "Cancel", btn_retry = "Try again",
    confirm_forfeit = "Give up this game?", confirm_forfeit_body = "This counts as a loss. The completed game cannot be resumed.",
    result_pending = "Could not save the result",
    slot_completed = "completed",
    lb_current_scores = "Top 3 – action score (wins only)",
})

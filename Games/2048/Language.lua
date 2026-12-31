--[[
    Gaming Hub
    Games/2048/Language.lua
    Version: 1.0.0

    Alle lokalisierbaren Strings fuer 2048.
    Zugriff: local L = ArcadiaNexus.GetLocaleTable("2048")
]]

-- ============================================================
-- DEUTSCH (deDE)
-- ============================================================
local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("2048", "deDE", {

    -- Score-Bar
    score_label     = "PUNKTE",
    best_label      = "Highscore",

    -- Größen-Auswahl (Spielfeld-Buttons)
    size_small      = "3 × 3",
    size_normal     = "4 × 4",
    size_large      = "5 × 5",
    btn_pause       = "Speichern & zurück",
    btn_continue    = "Fortfahren",
    btn_keep_playing = "Weiterspielen",
    btn_finish      = "Partie abschließen",
    btn_slots       = "Spielstände",
    win_title       = "2048 erreicht!",
    highest_tile    = "Höchstes Gefäß: %s",
    win_already_recorded = "Der Sieg wurde bereits gewertet. Keine erneute Belohnung.",
    slot_info       = "%d × %d · %s Punkte",
    slot_finished   = "Abgeschlossen",
    slot_invalid    = "Ungültiger Spielstand",
    result_pending  = "Ergebnis noch offen",
    result_retry_hint = "Dein Brett ist gespeichert. Die Wertung kann erneut versucht werden.",
    btn_retry_result = "Wertung wiederholen",
    reduced_motion  = "Bewegung reduzieren",

    -- Kopfzeile: Schwierigkeit der Brettgröße
    diff_easy       = "Leicht",
    diff_normal     = "Normal",
    diff_hard       = "Schwer",

    -- Buttons
    btn_exit        = "Beenden",
    btn_new_game    = "Neues Spiel",
    btn_start       = "Spiel starten",

    -- Starthinweis
    hint_start      = "Wähle eine Brettgröße und starte das Spiel",

    -- Game Over
    go_title        = "Spiel vorbei!",

    -- Settings-Panel: Box-Titel
    box_theme       = "Aussehen",
    box_sounds      = "Sound",
    box_guide       = "Anleitung",

    -- Settings-Panel: Thema
    theme_preview   = "Vorschau:",
    theme_hint      = "|cff888888Ohne Gleiten, Schaum und Leuchten.|r",

    -- Settings-Panel: Sounds
    sound_enabled   = "Sounds aktiviert",
    sound_slide     = "Schieben",
    sound_merge     = "Verschmelzen",
    sound_goal      = "2048 erreicht",
    sound_loss      = "Niederlage",
    sound_hint      = "|cff888888Sounds werden nur abgespielt wenn\ndein Spiel-Sound aktiv ist.|r",

    -- Anleitung
    guide_1 = "Verschiebe alle Gefäße mit WASD oder den Pfeiltasten.",
    guide_2 = "Zwei Gefäße mit gleicher Zahl verschmelzen zum nächstgrößeren mit der doppelten Zahl.",
    guide_3 = "Nach jedem wirksamen Zug erscheint ein neues Gefäß mit einer 2 oder 4.",
    guide_4 = "2048 zählt einmal als Sieg. Danach kannst du in derselben Partie weiterspielen.",
    guide_5 = "Neue Partien und Fortfahren über Spielstände. Speichern & zurück erhält dein Brett.",
    guide_6 = "Die Brettgröße bleibt während der Partie fest. Die Bewegung lässt sich jederzeit reduzieren.",
})

-- ============================================================
-- ENGLISCH (enUS) – Fallback
-- ============================================================
ArcadiaNexus.RegisterLocale("2048", "enUS", {

    -- Score-Bar
    score_label     = "SCORE",
    best_label      = "Highscore",

    -- Größen-Auswahl
    size_small      = "3 × 3",
    size_normal     = "4 × 4",
    size_large      = "5 × 5",
    btn_pause       = "Save & back",
    btn_continue    = "Continue",
    btn_keep_playing = "Keep playing",
    btn_finish      = "Finish run",
    btn_slots       = "Save slots",
    win_title       = "2048 reached!",
    highest_tile    = "Largest vessel: %s",
    win_already_recorded = "This win has already been recorded. No additional reward.",
    slot_info       = "%d × %d · %s points",
    slot_finished   = "Finished",
    slot_invalid    = "Invalid save",
    result_pending  = "Result pending",
    result_retry_hint = "Your board is saved. Result processing can be retried.",
    btn_retry_result = "Retry result",
    reduced_motion  = "Reduce motion",

    -- Header: difficulty of the board size
    diff_easy       = "Easy",
    diff_normal     = "Normal",
    diff_hard       = "Hard",

    -- Buttons
    btn_exit        = "Exit",
    btn_new_game    = "New Game",
    btn_start       = "Start Game",

    -- Starthinweis
    hint_start      = "Choose a board size and start the game",

    -- Game Over
    go_title        = "Game Over!",

    -- Settings-Panel: Box-Titel
    box_theme       = "Appearance",
    box_sounds      = "Sound",
    box_guide       = "Guide",

    -- Settings-Panel: Thema
    theme_preview   = "Preview:",
    theme_hint      = "|cff888888No sliding, foam or glow.|r",

    -- Settings-Panel: Sounds
    sound_enabled   = "Sounds enabled",
    sound_slide     = "Sliding",
    sound_merge     = "Merging",
    sound_goal      = "2048 reached",
    sound_loss      = "Defeat",
    sound_hint      = "|cff888888Sounds only play if your in-game sound is active.|r",

    -- Guide
    guide_1 = "Move all vessels with WASD or the arrow keys.",
    guide_2 = "Two vessels with the same number merge into the next larger one with double the number.",
    guide_3 = "After each effective move a new vessel with a 2 or 4 appears.",
    guide_4 = "2048 counts as one win. You can then keep playing the same run.",
    guide_5 = "Use save slots for new games and resuming. Save & back preserves your board.",
    guide_6 = "Board size stays fixed during a run. Motion can be reduced at any time.",
})

--[[
    ArcadiaNexus
    Games/Blockdrop/Language.lua

    Alle lokalisierbaren Strings fuer BlockDrop.
    Zugriff: local L = ArcadiaNexus.GetLocaleTable("BLOCKDROP")
    WICHTIG: Der sichtbare Name ist immer "BlockDrop" (Ordner und Dateien heißen Blockdrop).
]]

-- ============================================================
-- DEUTSCH (deDE)
-- ============================================================
local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("BLOCKDROP", "deDE", {

    -- Buttons (Renderer)
    btn_start       = "Spiel starten",
    btn_exit        = "Beenden",
    btn_pause       = "Pause",
    btn_resume      = "Weiter",

    -- Save-Slots
    menu_title      = "BlockDrop",
    slot_info       = "Level %d · %s",
    slot_paused     = "läuft",
    confirm_overwrite = "Spielstand überschreiben?",
    confirm_overwrite_body = "Slot %d enthält einen Spielstand.",
    confirm_delete  = "Spielstand wirklich löschen?",
    confirm_delete_body = "Slot %d wird geleert.",

    -- Hint (Renderer – Idle-State)
    hint_start      = "|cffaaaaaa Drücke \"Spiel starten\" um zu beginnen.|r",

    -- Side-Panel Labels (Renderer)
    label_score     = "Punkte",
    label_level     = "Level",
    label_lines     = "Reihen",
    label_best      = "Highscore",

    -- Pause-Overlay (Renderer)
    pause_text      = "|cffffff00PAUSE|r",

    -- Game-Over-Panel (Renderer)
    gameover_title  = "|cffFF4444Spiel vorbei|r",
    gameover_lines  = "Reihen: ",
    btn_retry       = "Nochmal!",
    btn_menu        = "Menü",

    -- Settings-Panel: Box-Titel
    box_theme       = "Theme",
    box_sounds      = "Sound",
    box_guide       = "Anleitung",


    -- Settings-Panel: Vorschau-Hint
    theme_cargo     = "Fracht",
    theme_colors    = "Bunte Kisten",
    hint_blocks     = "|cffaaaaaaJede Form hat ihre eigene Fracht oder Farbe.|r",

    -- Settings-Panel: Sounds
    sound_enabled     = "Sounds aktiviert",
    snd_move          = "Block bewegen",
    snd_rotate        = "Block rotieren",
    snd_land          = "Block aufsetzen",
    snd_line          = "Reihe gelöscht",
    snd_blockdrop     = "BlockDrop! (4 Reihen)",
    snd_levelup       = "Level Up",
    snd_gameover      = "Spiel vorbei",

    -- Settings-Panel: Spielanleitung
    guide_controls  = "|cffffff00Steuerung:|r",
    guide_keys      = "  W / Pfeil hoch / Rechtsklick: Block rotieren     |    A / Linkspfeil: Links     |    D / Rechtspfeil: Rechts",
    guide_drop      = "  S / Pfeil runter: Softdrop halten (schneller fallen)      |    Leertaste: Harddrop (sofort sperren)",
    guide_empty     = "",
    guide_scoring   = "|cffffff00Punktesystem:|r",
    guide_score1    = "  1 Reihe = 40 x (Level+1)    |    2 Reihen = 100 x (Level+1)",
    guide_score2    = "  3 Reihen = 300 x (Level+1)  |    4 Reihen = 1200 x (Level+1): BlockDrop!",
    guide_mult      = "  Multiplikator: (Level+1). Level beginnt bei 0 und zählt als x1; jedes weitere Level erhöht den Faktor um 1.",
    guide_empty2    = "",
    guide_levelup   = "|cffffff00Level-Up:|r  Alle 10 gelöschten Reihen. Blöcke fallen schneller!",
    guide_highscore = "|cffffff00Highscore:|r  Top 3, wird je Profil gespeichert.",
    guide_sizes     = "  10 x 20 Blöcke – Klassisches Format. Siebener-Beutel: jede Form einmal, dann neu mischen.",
    guide_pause="  P: Pause und Fortsetzen. Escape: speichern und verlassen. Links/Rechts halten für Wiederholung.",
    guide_lock="  Kurze Einrastzeit am Boden; Bewegungen/Rotationen können sie nur begrenzt verlängern. Harddrop sperrt sofort, ohne Zusatzpunkte.",
    guide_harbor="  Der Hafenmeister bekommt Panik, sobald der Stapel bis in die obersten sechs Reihen reicht.",
    invalid_save="Spielstand kann nicht fortgesetzt werden",
    invalid_save_body="Ungültige oder unvollständige Brett-/Stein-/Restzeitdaten. Der gespeicherte Stand wurde nicht verändert.",


    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_bld_best_lines   = "Beste Reihen in einer Partie",
})

-- ============================================================
-- ENGLISCH (enUS) – Fallback
-- ============================================================
ArcadiaNexus.RegisterLocale("BLOCKDROP", "enUS", {

    -- Buttons
    btn_start       = "Start Game",
    btn_exit        = "Exit",
    btn_pause       = "Pause",
    btn_resume      = "Resume",

    -- Save slots
    menu_title      = "BlockDrop",
    slot_info       = "Level %d · %s",
    slot_paused     = "in progress",
    confirm_overwrite = "Overwrite save?",
    confirm_overwrite_body = "Slot %d already has a save.",
    confirm_delete  = "Delete this save?",
    confirm_delete_body = "Slot %d will be cleared.",

    -- Hint
    hint_start      = "|cffaaaaaa Press \"Start Game\" to begin.|r",

    -- Side-Panel Labels
    label_score     = "Score",
    label_level     = "Level",
    label_lines     = "Lines",
    label_best      = "Highscore",

    -- Pause
    pause_text      = "|cffffff00PAUSE|r",

    -- Game-Over
    gameover_title  = "|cffFF4444Game Over|r",
    gameover_lines  = "Lines: ",
    btn_retry       = "Retry!",
    btn_menu        = "Menu",

    -- Settings boxes
    box_theme       = "Theme",
    box_sounds      = "Sound",
    box_guide       = "Guide",


    -- Preview hint
    theme_cargo     = "Cargo",
    theme_colors    = "Colored Crates",
    hint_blocks     = "|cffaaaaaaEvery shape has its own cargo or color.|r",

    -- Settings-Panel: Sounds
    sound_enabled     = "Sounds enabled",
    snd_move          = "Move block",
    snd_rotate        = "Rotate block",
    snd_land          = "Land block",
    snd_line          = "Line cleared",
    snd_blockdrop     = "BlockDrop! (4 lines)",
    snd_levelup       = "Level Up",
    snd_gameover      = "Game over",

    -- Guide
    guide_controls  = "|cffffff00Controls:|r",
    guide_keys      = "  W / Up Arrow / Right-click: Rotate block     |    A / Left Arrow: Left     |    D / Right Arrow: Right",
    guide_drop      = "  S / Down Arrow: Hold soft drop (faster fall)        |    Space: Hard drop (lock immediately)",
    guide_empty     = "",
    guide_scoring   = "|cffffff00Scoring:|r",
    guide_score1    = "  1 line = 40 x (Level+1)    |    2 lines = 100 x (Level+1)",
    guide_score2    = "  3 lines = 300 x (Level+1)  |    4 lines = 1200 x (Level+1): BlockDrop!",
    guide_mult      = "  Multiplier: (Level+1). Level starts at 0 and counts as x1; each further level raises the factor by 1.",
    guide_empty2    = "",
    guide_levelup   = "|cffffff00Level-Up:|r  Every 10 cleared lines. Blocks fall faster!",
    guide_highscore = "|cffffff00Highscore:|r  Top 3, saved per profile.",
    guide_sizes     = "  10 x 20 blocks – classic format. Seven-piece bag: every shape once, then reshuffle.",
    guide_pause="  P: pause and resume. Escape: save and exit. Hold Left/Right for repeat movement.",
    guide_lock="  Brief lock delay on ground; moves/rotations can extend it a limited number of times. Hard drop locks immediately, no bonus points.",
    guide_harbor="  The harbormaster panics as soon as the stack reaches the top six rows.",
    invalid_save="Unable to continue this save",
    invalid_save_body="Invalid or incomplete board/piece/clock data. The stored save has not been changed.",


    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_bld_best_lines   = "Best lines in one game",
})

--[[
    Gaming Hub
    Games/Snake/Language.lua
    Version: 1.0.0

    Alle lokalisierbaren Strings fuer Snake.
    Zugriff: local L = ArcadiaNexus.GetLocaleTable("SNAKE")
]]

-- ============================================================
-- DEUTSCH (deDE)
-- ============================================================
local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("SNAKE", "deDE", {

    -- Schwierigkeits-Buttons (Renderer)
    diff_easy       = "Einfach",
    diff_normal     = "Normal",
    diff_hard       = "Schwer",

    -- Buttons (Renderer)
    btn_start       = "Spiel starten",
    btn_exit        = "Beenden",
    btn_new_game    = "Neues Spiel",
    btn_new_game_ov = "Neues Spiel",

    -- Hint (Renderer)
    hint_start      = "Wähle eine Schwierigkeit und starte das Spiel. WASD oder Pfeiltasten",

    -- HUD-Labels
    lbl_score       = "Punkte",
    lbl_highscore   = "Highscore",
    lbl_length      = "Länge",

    -- Overlay: Sieg (Renderer)
    result_win_title  = "|cffffd700Gewonnen!|r",
    -- Overlay: Verloren (Renderer)
    result_loss_title = "|cffff4444Spiel vorbei!|r",
    -- Overlay: gemeinsam (Renderer)
    result_new_hs     = "|cffffd700Neuer Highscore!|r",

    -- Settings-Panel: Box-Titel
    box_theme       = "Theme",
    box_sounds      = "Sound",
    box_guide       = "Anleitung",

    -- Settings-Panel: Sounds
    sound_enabled   = "Sounds aktiviert",
    sound_eat       = "Fressen",
    sound_die       = "Spiel vorbei",
    sound_start     = "Spielstart",

    -- Settings-Panel: Darstellung
    box_display     = "Darstellung",
    opt_glide       = "Schlange gleitet",
    opt_glide_hint  = "Ausgeschaltet springt die Schlange von Feld zu Feld. Tempo und Punkte bleiben gleich.",

    -- Settings-Panel: Spielanleitung
    guide_goal      = "|cffffff00Ziel:|r Fülle das gesamte Feld, ohne dich selbst zu beißen – das ist der Sieg!",
    guide_controls  = "|cffffff00Steuerung:|r WASD oder Pfeiltasten. Zwei gültige Kurven werden gepuffert. P pausiert; ESC speichert und beendet.",
    guide_wrap      = "|cffffff00Rand:|r Die Schlange erscheint am gegenüberliegenden Rand wieder (Wrap-Around).",
    guide_score     = "|cffffff00Punkte:|r Einfach x1 · Normal x2 · Schwer x4 Punkte pro Beute. Maus, Frosch, Ei und Käfer zählen gleich viel.",
    guide_diff      = "|cffffff00Schwierigkeit:|r Einfach=20x20 (langsam), Normal=16x16 (mittel), Schwer=10x10 (schnell).",
    guide_hint      = "|cffaaaaaa Start > Slot > Weiter setzt Körper, Futter und Tickrest fort. Highscore je Schwierigkeit; Früchterekord = meistes Futter in einer Partie. Längere Client-Stalls pausieren automatisch.|r",

    -- Reset
    btn_pause="Pause", btn_resume="Weiter", pause_hint="Pause – P / Weiter",
    pause_stall="Client-Unterbrechung: pausiert ohne Nachholschritte. P / Weiter setzt fort.",
    pause_focus="Textfeld aktiv: pausiert. Fokus verlassen, dann P / Weiter.",
    menu_title="Snake", slot_info="%s · %d Punkte", slot_paused="in Bearbeitung",
    confirm_overwrite="Spielstand überschreiben?",confirm_overwrite_body="Slot %d enthält einen Spielstand.",
    confirm_delete="Spielstand löschen?",confirm_delete_body="Slot %d wird geleert.",
    invalid_save_title="Spielstand nicht ladbar",invalid_save_body="Dieser Spielstand ist beschädigt oder nicht kompatibel. Er bleibt erhalten; wähle einen anderen Slot oder ein neues Spiel.",
    win_explanation="Das gesamte Feld ist gefüllt – gewonnen!",loss_explanation="Die Schlange hat ihren Körper getroffen.",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_snake_food_record = "Früchterekord pro Partie",
})

-- ============================================================
-- ENGLISCH (enUS) – Fallback
-- ============================================================
ArcadiaNexus.RegisterLocale("SNAKE", "enUS", {

    -- Difficulty buttons
    diff_easy       = "Easy",
    diff_normal     = "Normal",
    diff_hard       = "Hard",

    -- Buttons
    btn_start       = "Start Game",
    btn_exit        = "Exit",
    btn_new_game    = "New Game",
    btn_new_game_ov = "New Game",

    -- Hint
    hint_start      = "Choose a difficulty and start the game. WASD or arrow keys",

    -- HUD labels
    lbl_score       = "Score",
    lbl_highscore   = "Highscore",
    lbl_length      = "Length",

    -- Overlay
    result_win_title  = "|cffffd700You won!|r",
    result_loss_title = "|cffff4444Game Over!|r",
    result_new_hs     = "|cffffd700New Highscore!|r",

    -- Settings boxes
    box_theme       = "Theme",
    box_sounds      = "Sound",
    box_guide       = "Guide",

    -- Sounds
    sound_enabled   = "Sounds enabled",
    sound_eat       = "Eating",
    sound_die       = "Game Over",
    sound_start     = "Game start",

    -- Display
    box_display     = "Display",
    opt_glide       = "Snake glides",
    opt_glide_hint  = "When off, the snake jumps from cell to cell. Speed and score stay the same.",

    -- Guide
    guide_goal      = "|cffffff00Goal:|r Fill the entire grid without biting yourself – that is the win condition!",
    guide_controls  = "|cffffff00Controls:|r WASD or Arrow Keys. Two valid turns are buffered. P pauses; ESC saves and exits.",
    guide_wrap      = "|cffffff00Borders:|r The snake reappears on the opposite side (wrap-around).",
    guide_score     = "|cffffff00Score:|r Easy x1 · Normal x2 · Hard x4 points per prey. Mouse, frog, egg and beetle all count the same.",
    guide_diff      = "|cffffff00Difficulty:|r Easy=20x20 (slow), Normal=16x16 (medium), Hard=10x10 (fast).",
    guide_hint      = "|cffaaaaaa Start > slot > Continue preserves body, food and tick remainder. Highscores per difficulty; food record means most food in one party. Longer client stalls pause automatically.|r",

    -- Reset
    btn_pause="Pause", btn_resume="Continue", pause_hint="Paused – P / Continue",
    pause_stall="Client interruption: paused without catch-up steps. P / Continue resumes.",
    pause_focus="Text field active: paused. Leave the field, then P / Continue.",
    menu_title="Snake", slot_info="%s · %d points", slot_paused="in progress",
    confirm_overwrite="Overwrite save?",confirm_overwrite_body="Slot %d already has a save.",
    confirm_delete="Delete this save?",confirm_delete_body="Slot %d will be cleared.",
    invalid_save_title="Cannot load save",invalid_save_body="This save is damaged or incompatible. It remains intact; choose another slot or a new game.",
    win_explanation="The entire grid is filled – you win!",loss_explanation="The snake hit its own body.",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_snake_food_record = "Food record per party",
})

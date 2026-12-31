-- ============================================================
--  BlockBreaker – Language.lua
--  Lokalisierung: deDE + enUS
--  catID: "BLOCKBREAKER"
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("BLOCKBREAKER", "deDE", {
    -- Saved run overview. Cleared stages can be replayed; the scored run stays parked.
    map_title = "Laufübersicht · Level %d–%d",
    map_summary = "%s · Level %d · Punkte %s · Leben %d",
    map_current = "Hier",
    map_resume = "Fortsetzen",
    map_help = "Geschaffte Level können wiederholt werden. Fortsetzen lädt die gespeicherte Partie.",
    result_practice = "Wiederholung. Punkte und die Partie bleiben unverändert.",

    -- HUD
    lbl_score         = "Punkte",
    lbl_level         = "Level",
    lbl_lives         = "Leben",
    lbl_time          = "Zeit",
    lbl_endless       = "Endlos",
    level_name_field  = "name_de",
    lbl_combo         = "Combo",
    hint_serve        = "Leertaste",

    -- Buttons
    btn_start         = "Spiel starten",
    btn_new_game      = "Neues Spiel",
    btn_exit          = "Beenden",
    btn_pause         = "Pause",
    btn_continue      = "Weiter",
    btn_next_level    = "Nächstes Level",
    btn_level_select  = "Levelauswahl",
    btn_repeat_level  = "Level wiederholen",

    -- Schwierigkeiten
    diff_easy         = "Einfach",
    diff_normal       = "Normal",
    diff_hard         = "Schwer",

    -- Zustände
    state_paused      = "Pause",
    state_win         = "Level geschafft!",
    state_gameover    = "Spiel vorbei!",

    -- Save-Slots
    menu_title        = "BlockBreaker",
    slot_info         = "Level %d · %s",
    slot_old          = "Alter Stand, bitte neu beginnen",
    slot_paused       = "läuft",
    confirm_overwrite = "Spielstand überschreiben?",
    confirm_overwrite_body = "Slot %d enthält einen Spielstand.",
    confirm_delete    = "Spielstand wirklich löschen?",
    confirm_delete_body = "Slot %d wird geleert.",

    -- Power-Ups
    pu_lives          = "+1 Leben!",
    pu_score250       = "+250 Punkte!",
    pu_score500       = "+500 Punkte!",
    pu_big            = "Paddle x2!",
    pu_bullet         = "Extra-Ball!",
    pu_fast           = "Turbo!",
    pu_slow           = "Zeitlupe!",
    pu_small          = "Paddle schmaler!",
    pu_strength       = "Stärke!",

    -- Sound-Labels (SettingsPanel)
    sound_bounce      = "Abprall",
    sound_break       = "Block zerstört",
    sound_damage      = "Block beschädigt",
    sound_blast       = "Sprengung",
    sound_gate        = "Tor öffnet sich",
    sound_powerup     = "Power-Up",
    sound_lifelost    = "Leben verloren",
    sound_win         = "Sieg",
    sound_lose        = "Niederlage",
    lbl_screen_flash  = "Screen-Flash",
    lbl_reduced_motion = "Weniger Bewegung",

    -- Spielanleitung
    guide_1           = "A / Linkspfeil: Paddle nach links",
    guide_2           = "D / Rechtspfeil: Paddle nach rechts",
    guide_3           = "Leertaste: Ball starten, danach Pause. P: Pause / Fortsetzen",
    guide_4           = "Zerstöre alle Blöcke. Grauer Fels ist unzerstörbar und zählt nicht mit.",
    guide_5           = "Blöcke im Eisenrahmen brauchen 2 Treffer.",
    guide_6           = "Goldene Geoden lassen immer eine Kapsel fallen, andere Blöcke mit 8% Chance.",
    guide_7           = "Maximal 3 Bälle und 5 Leben. Ein Leben geht erst verloren, wenn der letzte Ball fällt. Ist das letzte Leben weg, startet das Level neu mit 1 Leben; die Punkte dieses Versuchs verfallen.",
    guide_8           = "Nach Start, Levelwechsel und Lebenverlust klebt der Ball am Paddle, bis du ihn mit Leertaste startest.",

    guide_9="100 reguläre Level gewinnen den Lauf einmal. Danach optional Endlos; keine zweite Belohnung. Escape: speichern und verlassen.",
    guide_10="Combo zählt zerstörte Blöcke ohne Paddlekontakt: 5 Treffer = Faktor 1,4. Stärke durchschlägt zerstörbare Blöcke, keinen Fels und kein Tor.",
    guide_11="Turbo/Zeitlupe ändern Ball UND Paddle um ±50%. Klein halbiert die Basisbreite bis mindestens 26 Pixel. Groß 10 s, andere zeitliche Power-Ups 8 s.",
    guide_12="Rote Sprengkristalle reißen alle Nachbarblöcke mit, auch Eisen; das zählt als ein Combo-Treffer. Wanderblöcke gleiten hin und her. Tore verschwinden, sobald alle Siegel des Levels gebrochen sind.",
    lbl_balls="Bälle", lbl_level_score="Levelpunkte", btn_endless="Endlos fortsetzen",
    state_campaign_win="100 Level geschafft!", state_run_ended="Erfolgreicher Lauf beendet",
    level_no_reward="Etappenleistung – Partiebelohnung nach 100 Leveln",
    combo_help="Trefferkette ohne Paddlekontakt. Punktefaktor: 1 + 0,1 × (Combo − 1).",
    powerup_help="Stärke durchschlägt zerstörbare Blöcke, keinen Fels und kein Tor. Turbo/Zeitlupe beeinflussen Ball und Paddle. Klein: halbe Basisbreite, mindestens 26 Pixel.",

    dev_test_hint     = "Test: ohne Wertung",

    -- Settings-Boxen
    box_sounds        = "Sound",
    box_visuals       = "Visuelles",
    sound_enabled     = "Sound aktiviert",
    box_guide         = "Anleitung",

    -- Overlay
    popup_play_again  = "Nochmal",
    popup_resume      = "Weiterspielen",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_bb_cleared      = "Abgeschlossene Etappen",
})

ArcadiaNexus.RegisterLocale("BLOCKBREAKER", "enUS", {
    -- Saved run overview. Cleared stages can be replayed; the scored run stays parked.
    map_title = "Run overview · Levels %d–%d",
    map_summary = "%s · Level %d · Score %s · Lives %d",
    map_current = "Here",
    map_resume = "Continue",
    map_help = "Cleared levels can be replayed. Continue loads the saved run.",
    result_practice = "Replay. Score and the saved run stay unchanged.",

    -- HUD
    lbl_score         = "Score",
    lbl_level         = "Level",
    lbl_lives         = "Lives",
    lbl_time          = "Time",
    lbl_endless       = "Endless",
    level_name_field  = "name_en",
    lbl_combo         = "Combo",
    hint_serve        = "Space",

    -- Buttons
    btn_start         = "Start Game",
    btn_new_game      = "New Game",
    btn_exit          = "Exit",
    btn_pause         = "Pause",
    btn_continue      = "Continue",
    btn_next_level    = "Next Level",
    btn_level_select  = "Level Select",
    btn_repeat_level  = "Replay Level",

    -- Schwierigkeiten
    diff_easy         = "Easy",
    diff_normal       = "Normal",
    diff_hard         = "Hard",

    -- Zustände
    state_paused      = "Paused",
    state_win         = "Level Complete!",
    state_gameover    = "Game Over!",

    -- Save slots
    menu_title        = "BlockBreaker",
    slot_info         = "Level %d · %s",
    slot_old          = "Old save, please start over",
    slot_paused       = "in progress",
    confirm_overwrite = "Overwrite save?",
    confirm_overwrite_body = "Slot %d already has a save.",
    confirm_delete    = "Delete this save?",
    confirm_delete_body = "Slot %d will be cleared.",

    -- Power-Ups
    pu_lives          = "+1 Life!",
    pu_score250       = "+250 Points!",
    pu_score500       = "+500 Points!",
    pu_big            = "Paddle x2!",
    pu_bullet         = "Extra Ball!",
    pu_fast           = "Turbo!",
    pu_slow           = "Slow-Mo!",
    pu_small          = "Narrow Paddle!",
    pu_strength       = "Strength!",

    -- Sound-Labels
    sound_bounce      = "Bounce",
    sound_break       = "Block Break",
    sound_damage      = "Block Damaged",
    sound_blast       = "Blast",
    sound_gate        = "Gate Opens",
    sound_powerup     = "Power-Up",
    sound_lifelost    = "Life Lost",
    sound_win         = "Victory",
    sound_lose        = "Defeat",
    lbl_screen_flash  = "Screen Flash",
    lbl_reduced_motion = "Reduce motion",

    -- Spielanleitung
    guide_1           = "A / Left Arrow: Move paddle left",
    guide_2           = "D / Right Arrow: Move paddle right",
    guide_3           = "Space: serve the ball, then Pause. P: Pause / Resume",
    guide_4           = "Destroy all blocks. Grey rock is indestructible and does not count.",
    guide_5           = "Blocks in an iron frame take 2 hits.",
    guide_6           = "Golden geodes always drop a power-up; other blocks have an 8% chance.",
    guide_7           = "Maximum 3 balls and 5 lives. A life is lost only when the last ball falls. Losing your last life restarts the level with 1 life; points from that attempt are lost.",
    guide_8           = "After start, next level, or a lost life the ball sticks to the paddle until you serve with Space.",

    guide_9="Complete 100 regular levels to win once, then optionally continue endless without another reward. Escape: save and exit.",
    guide_10="Combo counts destroyed blocks without paddle contact: 5 hits = factor 1.4. Strength pierces breakable blocks, never rock or gates.",
    guide_11="Fast/slow change BOTH ball and paddle speed by ±50%. Small halves base width down to 26 pixels. Big lasts 10 s; other timed power-ups last 8 s.",
    guide_12="Red blast crystals take all neighboring blocks with them, even iron; that counts as one combo hit. Gliders move back and forth. Gates vanish once every seal in the level is broken.",
    lbl_balls="Balls", lbl_level_score="Level score", btn_endless="Continue endless",
    state_campaign_win="100 levels completed!", state_run_ended="Successful run ended",
    level_no_reward="Stage performance – run reward after 100 levels",
    combo_help="Block chain without paddle contact. Score factor: 1 + 0.1 × (Combo − 1).",
    powerup_help="Strength pierces breakable blocks, never rock or gates. Fast/slow affect ball and paddle. Small: half base width, at least 26 pixels.",

    dev_test_hint     = "Test: unranked",

    -- Settings-Boxen
    box_sounds        = "Sound",
    box_visuals       = "Visuals",
    sound_enabled     = "Sound enabled",
    box_guide         = "Guide",

    -- Overlay
    popup_play_again  = "Play Again",
    popup_resume      = "Resume",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_bb_cleared      = "Completed stages",
})

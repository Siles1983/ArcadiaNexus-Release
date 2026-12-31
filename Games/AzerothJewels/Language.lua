-- ============================================================
--  Azeroth Jewels – Language.lua
--  Lokalisierung: deDE + enUS
--  catID: "AZEROTHJEWELS"
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("AZEROTHJEWELS", "deDE", {

    -- HUD
    lbl_score           = "Punkte",
    lbl_moves           = "Züge",
    lbl_time            = "Zeit",
    lbl_level           = "Level",
    lbl_endless         = "Endlos",
    lbl_highscore       = "Highscore",
    goal_score          = "Punkte: %s / %s",

    -- Slot-Menü
    menu_title          = "Azeroth Jewels",
    slot_label          = "Slot %d",
    slot_empty          = "— Leer —",
    slot_info           = "Level %d · %s Punkte",
    slot_stars          = "%d |TInterface\\AddOns\\ArcadiaNexus\\Shared\\Lives\\an_star:14:14|t",
    slot_endless        = "Endlos %d",
    slot_paused         = "Level %d läuft",
    slot_paused_endless = "Endlos %d läuft",
    btn_new_game        = "Neues Spiel",
    btn_continue        = "Fortfahren",
    confirm_overwrite   = "Spielstand überschreiben?",
    confirm_overwrite_body = "Slot %d enthält einen Spielstand.",
    confirm_delete      = "Spielstand wirklich löschen?",
    confirm_delete_body = "Slot %d wird geleert.",
    btn_yes             = "Ja",
    btn_no              = "Abbrechen",
    hint_select_slot    = "Wähle einen Speicherslot",
    map_title           = "Level %d–%d",
    map_stars_total     = "Sterne: %d / %d",
    map_locked          = "—",

    -- Buttons
    btn_start           = "Spiel starten",
    btn_exit            = "Beenden",
    btn_next_level      = "Nächstes Level",
    btn_endless         = "Endlos",
    btn_level_select    = "Levelauswahl",
    popup_play_again    = "Nochmal",

    -- Zustände / Hinweise
    hint_start          = "Schwierigkeit wählen und starten",
    hint_select         = "Klicke oder ziehe einen Juwel",
    hint_swap           = "Klicke oder ziehe auf einen Nachbarn",
    hint_invalid        = "Kein Match! Tausch rückgängig.",
    hint_shuffle        = "Keine Züge möglich – Board wird gemischt...",
    hint_targeting      = "Zielfeld wählen – Rechtsklick/ESC bricht ab",
    hint_targeting_frost = "Klick = Reihe · Shift-Klick = Spalte · Rechtsklick bricht ab",
    combo_prefix        = "Kombo x",

    -- Result-Dialoge
    result_level_win_title = "Level geschafft!",
    result_final_win_title = "Alle Level geschafft!",
    result_endless_win_title = "Welle geschafft!",
    result_loss_title   = "Spiel vorbei!",
    state_timeout       = "Zeit abgelaufen!",
    result_level        = "Level: %d",
    result_endless_wave = "Welle: %d",
    result_endless_run  = "Run: %s",
    result_level_score  = "Level-Punkte: %s",
    result_total_score  = "Gesamtpunkte: %s",
    result_max_combo    = "Beste Kombo: x%d",
    result_powerups     = "PowerUps eingesetzt: %d",
    result_stars        = "Sterne: %d (Best %d)",

    -- PowerUps
    powerup_fire        = "Feuernova",
    powerup_frost       = "Frost Nova",
    powerup_chain       = "Kettenblitz",
    powerup_bomb        = "Goblin-Bombe",
    powerup_holy        = "Heiliger Strahl",
    powerup_fire_desc   = "Zerstört ein Kreuz aus 5 Feldern.",
    powerup_frost_desc  = "Leert eine ganze Reihe oder Spalte.",
    powerup_chain_desc  = "Zerstört alle Juwelen einer Farbe.",
    powerup_bomb_desc   = "3x3-Explosion um das Zielfeld.",
    powerup_holy_desc   = "Wandelt 3 zufällige Juwelen in Wildcards.",
    powerup_ready       = "Bereit zum Einsetzen!",
    powerup_inv         = "Vorrat: %d/3",
    powerup_full        = "Vorrat voll (3/3).",
    powerup_charge_combo = "Kombo-Ladung (ab ×2): %d / %d",
    powerup_charge_score = "Punkte-Ladung: %s / %s",
    powerup_until_combo = "Noch %d Kombo bis %s",
    powerup_until_score = "Noch %s Punkte bis %s",
    powerup_use_target  = "Klicken, dann Ziel wählen.",
    powerup_use_instant = "Klicken zum Einsetzen.",

    -- Schwierigkeiten
    diff_easy           = "Einfach",
    diff_normal         = "Normal",
    diff_hard           = "Schwer",

    -- Settings Panel
    box_sounds          = "Sound",
    box_guide           = "Anleitung",
    lbl_timer_on        = "Zeitmodus",
    box_visuals         = "Hilfe",
    lbl_hint_sparkle    = "Zug-Hilfe (Funkeln nach 5 s)",
    lbl_reduced_motion  = "Weniger Bewegung",
    lbl_impact_fx       = "Fliegende Punkte und Bildruck",
    sound_enabled       = "Sound aktiviert",
    sound_match         = "Juwelen auflösen",
    sound_powerup       = "PowerUp einsetzen",
    sound_gameover      = "Sieg und Niederlage",
    sound_lowmoves      = "Nur noch wenige Züge",

    -- Spielanleitung
    guide_1             = "Ziel: Erfülle das Level-Ziel (Punkte oder Juwelen sammeln) bevor die Züge ausgehen. Sammelziele zeigen Fortschritt als Balken; hinterherhinkende Zielfarben erscheinen etwas häufiger.",
    guide_2             = "Tausche benachbarte Juwelen per Klick oder Ziehen für Reihen/Spalten aus 3+, oder bilde ein 2x2-Quadrat.",
    guide_3             = "4er-Match: +50% Punkte · 2x2: +25% · 5er+: +100% und alle laden PowerUps auf.",
    guide_4             = "PowerUps: Hover zeigt Ladestand. Kombos (ab ×2) laden Feuernova/Frost/Blitz, Punkte laden Bombe/Strahl – max. 3 pro Typ.",
    guide_5             = "Ab Level 21: Eis (bricht durch einen Match daneben oder ein PowerUp), Runenblöcke (nur PowerUps zerstören sie) und vergitterte Felder (bleiben gesperrt).",
    guide_6             = "Zeitmodus: Zeitlimit statt Entspannung – dafür Punkte x 1,5.",
    guide_7             = "3 Speicherslots · Auto-Save nach jedem Level · Tab schließen pausiert das Level.",
    guide_8             = "Ohne Eingabe funkeln nach 5 Sekunden gültige Farbkombinationen (abschaltbar unter Hilfe).",
    guide_9             = "Nach Level 100: Endlos-Wellen (8×8, steigender Malus). Einstieg über die Karte oder den Abschluss-Dialog.",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_stars = "Sterne",
})

ArcadiaNexus.RegisterLocale("AZEROTHJEWELS", "enUS", {

    -- HUD
    lbl_score           = "Score",
    lbl_moves           = "Moves",
    lbl_time            = "Time",
    lbl_level           = "Level",
    lbl_endless         = "Endless",
    lbl_highscore       = "Highscore",
    goal_score          = "Score: %s / %s",

    -- Slot menu
    menu_title          = "Azeroth Jewels",
    slot_label          = "Slot %d",
    slot_empty          = "— Empty —",
    slot_info           = "Level %d · %s points",
    slot_stars          = "%d |TInterface\\AddOns\\ArcadiaNexus\\Shared\\Lives\\an_star:14:14|t",
    slot_endless        = "Endless %d",
    slot_paused         = "Level %d in progress",
    slot_paused_endless = "Endless %d in progress",
    btn_new_game        = "New Game",
    btn_continue        = "Continue",
    confirm_overwrite   = "Overwrite save?",
    confirm_overwrite_body = "Slot %d contains a save.",
    confirm_delete      = "Really delete save?",
    confirm_delete_body = "Slot %d will be cleared.",
    btn_yes             = "Yes",
    btn_no              = "Cancel",
    hint_select_slot    = "Choose a save slot",
    map_title           = "Level %d–%d",
    map_stars_total     = "Stars: %d / %d",
    map_locked          = "—",

    -- Buttons
    btn_start           = "Start Game",
    btn_exit            = "Exit",
    btn_next_level      = "Next Level",
    btn_endless         = "Endless",
    btn_level_select    = "Level Select",
    popup_play_again    = "Play Again",

    -- States / hints
    hint_start          = "Choose a difficulty and start",
    hint_select         = "Click or drag a jewel",
    hint_swap           = "Click or drag onto a neighbor",
    hint_invalid        = "No match! Swap undone.",
    hint_shuffle        = "No moves available – shuffling board...",
    hint_targeting      = "Choose a target – right-click/ESC cancels",
    hint_targeting_frost = "Click = row · Shift-click = column · right-click cancels",
    combo_prefix        = "Combo x",

    -- Result dialogs
    result_level_win_title = "Level complete!",
    result_final_win_title = "All levels complete!",
    result_endless_win_title = "Wave complete!",
    result_loss_title   = "Game Over!",
    state_timeout       = "Time's up!",
    result_level        = "Level: %d",
    result_endless_wave = "Wave: %d",
    result_endless_run  = "Run: %s",
    result_level_score  = "Level score: %s",
    result_total_score  = "Total score: %s",
    result_max_combo    = "Best combo: x%d",
    result_powerups     = "PowerUps used: %d",
    result_stars        = "Stars: %d (best %d)",

    -- PowerUps
    powerup_fire        = "Fire Nova",
    powerup_frost       = "Frost Nova",
    powerup_chain       = "Chain Lightning",
    powerup_bomb        = "Goblin Bomb",
    powerup_holy        = "Holy Beam",
    powerup_fire_desc   = "Destroys a cross of 5 tiles.",
    powerup_frost_desc  = "Clears an entire row or column.",
    powerup_chain_desc  = "Destroys all jewels of one color.",
    powerup_bomb_desc   = "3x3 explosion around the target.",
    powerup_holy_desc   = "Turns 3 random jewels into wildcards.",
    powerup_ready       = "Ready to use!",
    powerup_inv         = "Stock: %d/3",
    powerup_full        = "Inventory full (3/3).",
    powerup_charge_combo = "Combo charge (from ×2): %d / %d",
    powerup_charge_score = "Score charge: %s / %s",
    powerup_until_combo = "%d combo(s) until %s",
    powerup_until_score = "%s points until %s",
    powerup_use_target  = "Click, then choose a target.",
    powerup_use_instant = "Click to use.",

    -- Difficulties
    diff_easy           = "Easy",
    diff_normal         = "Normal",
    diff_hard           = "Hard",

    -- Settings panel
    box_sounds          = "Sound",
    box_guide           = "Guide",
    lbl_timer_on        = "Time mode",
    box_visuals         = "Help",
    lbl_hint_sparkle    = "Move hint (sparkle after 5s)",
    lbl_reduced_motion  = "Reduce motion",
    lbl_impact_fx       = "Flying scores and screen shake",
    sound_enabled       = "Sound enabled",
    sound_match         = "Clearing jewels",
    sound_powerup       = "Using a PowerUp",
    sound_gameover      = "Victory and defeat",
    sound_lowmoves      = "Few moves left",

    -- How to play
    guide_1             = "Goal: Meet the level goal (score or collect jewels) before you run out of moves. Collect goals show a progress bar; lagging target colors spawn a bit more often.",
    guide_2             = "Swap adjacent jewels by click or drag to form rows/columns of 3+, or make a 2x2 square.",
    guide_3             = "4-match: +50% points · 2x2: +25% · 5+: +100%, and all charge PowerUps.",
    guide_4             = "PowerUps: hover shows charge. Combos (from ×2) fill Fire/Frost/Chain, score fills Bomb/Beam – max. 3 per type.",
    guide_5             = "From level 21: ice (breaks with a match next to it or a PowerUp), rune blocks (only PowerUps destroy them) and barred tiles (stay locked).",
    guide_6             = "Time mode: a time limit instead of comfort – but score x 1.5.",
    guide_7             = "3 save slots · auto-save after each level · closing the tab pauses the level.",
    guide_8             = "After 5 seconds without input, valid color matches sparkle (toggle under Help).",
    guide_9             = "After level 100: Endless waves (8×8, rising malus). Start from the map or the completion dialog.",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_stars = "Stars",
})

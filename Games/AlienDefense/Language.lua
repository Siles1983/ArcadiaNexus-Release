-- ============================================================
--  AlienDefense – Language.lua
--  Lokalisierung: deDE + enUS
--  catID: "ALIENDEFENSE"
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("ALIENDEFENSE", "deDE", {

    -- HUD
    lbl_score           = "Punkte",
    lbl_wave            = "Welle",
    lbl_time            = "Zeit",
    lbl_highscore       = "Highscore",
    lbl_endless         = "Endlos",
    lbl_weapon          = "Waffe",

    -- Buttons
    btn_start           = "Spiel starten",
    btn_new_game        = "Neues Spiel",
    btn_exit            = "Beenden",
    btn_pause           = "Pause",
    btn_resume_game     = "Fortsetzen",
    btn_next_wave       = "Nächste Welle",
    btn_continue        = "Weiter",

    -- Schwierigkeiten
    diff_easy           = "Einfach",
    diff_normal         = "Normal",
    diff_hard           = "Schwer",

    -- Zustände
    state_paused        = "Pause",
    state_win           = "Welle überstanden!",
    state_gameover      = "Spiel vorbei!",
    state_invaded       = "Invasion! Die Aliens haben die Basis erreicht!",

    -- Save-Slots
    menu_title          = "Alien Defense",
    slot_info           = "Welle %d · %s",
    slot_paused         = "läuft",
    confirm_overwrite   = "Spielstand überschreiben?",
    confirm_overwrite_body = "Slot %d enthält einen Spielstand.",
    confirm_delete      = "Spielstand wirklich löschen?",
    confirm_delete_body = "Slot %d wird geleert.",

    -- Waffen
    weapon_single       = "Einzelschuss",
    weapon_double       = "Doppelschuss",
    weapon_laser        = "Laser",

    -- Sound-Labels
    sound_shoot         = "Schuss",
    sound_alienshoot    = "Alien-Schuss",
    sound_aliendeath    = "Alien besiegt",
    sound_playerhit     = "Spieler getroffen",
    sound_weapondrop    = "Waffen-Drop",
    sound_win           = "Sieg",
    sound_lose          = "Niederlage",
    lbl_screen_flash    = "Screen-Flash",

    -- Spielanleitung
    guide_1             = "A / Linkspfeil: Schiff nach links",
    guide_2             = "D / Rechtspfeil: Schiff nach rechts",
    guide_3             = "Leertaste (halten): Feuer",
    guide_4             = "W / S: Einzelschuss / zuletzt eingesammelte Waffe umschalten",
    guide_5             = "P: Pause / Fortsetzen",
    guide_6             = "Besiege alle Aliens bevor sie die Basis erreichen.",
    guide_7             = "Eingesammelte Waffendrops sind 15 Sekunden aktiv.",

    -- Settings-Boxen
    box_sounds          = "Sound",
    box_visuals         = "Visuelles",
    box_guide           = "Anleitung",

    -- Overlay
    popup_wave          = "Welle:",
    popup_bonus         = "Wellen-Bonus:",
    popup_play_again    = "Nochmal",

    btn_endless         = "Endlos weiterspielen",
    state_victory       = "Alle 30 Wellen überstanden!",
    state_endless_end   = "Endloslauf beendet – Sieg bleibt erhalten",
    guide_8             = "Startleben: Einfach 5 / Normal 3 / Schwer 1.",
    guide_9             = "Schadensfreie Welle: +500 Punkte. Invasion beendet den Lauf sofort.",
    guide_10            = "Nach 30 Wellen: Sieg; Endlos nur als bewusste Fortsetzung, ohne zweite Belohnung.",
    guide_11            = "Pause/Beenden speichert den Lauf. Alte Teilstände starten die ausgewiesene Welle neu.",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_ad_cleared      = "Abgeschlossene Wellen",
    lb_ad_best         = "Höchste überstandene Welle",
})

ArcadiaNexus.RegisterLocale("ALIENDEFENSE", "enUS", {

    -- HUD
    lbl_score           = "Score",
    lbl_wave            = "Wave",
    lbl_time            = "Time",
    lbl_highscore       = "Highscore",
    lbl_endless         = "Endless",
    lbl_weapon          = "Weapon",

    -- Buttons
    btn_start           = "Start Game",
    btn_new_game        = "New Game",
    btn_exit            = "Exit",
    btn_pause           = "Pause",
    btn_resume_game     = "Resume",
    btn_next_wave       = "Next Wave",
    btn_continue        = "Continue",

    -- Schwierigkeiten
    diff_easy           = "Easy",
    diff_normal         = "Normal",
    diff_hard           = "Hard",

    -- Zustände
    state_paused        = "Paused",
    state_win           = "Wave Cleared!",
    state_gameover      = "Game Over!",
    state_invaded       = "Invaded! The aliens reached the base!",

    -- Save slots
    menu_title          = "Alien Defense",
    slot_info           = "Wave %d · %s",
    slot_paused         = "in progress",
    confirm_overwrite   = "Overwrite save?",
    confirm_overwrite_body = "Slot %d already has a save.",
    confirm_delete      = "Delete this save?",
    confirm_delete_body = "Slot %d will be cleared.",

    -- Waffen
    weapon_single       = "Single",
    weapon_double       = "Double Shot",
    weapon_laser        = "Laser",

    -- Sound-Labels
    sound_shoot         = "Shot Fired",
    sound_alienshoot    = "Alien Shot",
    sound_aliendeath    = "Alien Killed",
    sound_playerhit     = "Player Hit",
    sound_weapondrop    = "Weapon Drop",
    sound_win           = "Victory",
    sound_lose          = "Defeat",
    lbl_screen_flash    = "Screen Flash",

    -- Spielanleitung
    guide_1             = "A / Left Arrow: Move ship left",
    guide_2             = "D / Right Arrow: Move ship right",
    guide_3             = "Space (hold): Fire",
    guide_4             = "W / S: Toggle single / last collected weapon",
    guide_5             = "P: Pause / Resume",
    guide_6             = "Defeat all aliens before they reach the base.",
    guide_7             = "Collected weapon drops are active for 15 seconds.",

    -- Settings-Boxen
    box_sounds          = "Sound",
    box_visuals         = "Visuals",
    box_guide           = "Guide",

    -- Overlay
    popup_wave          = "Wave:",
    popup_bonus         = "Wave Bonus:",
    popup_play_again    = "Play Again",

    btn_endless         = "Continue in endless mode",
    state_victory       = "All 30 waves survived!",
    state_endless_end   = "Endless run ended – victory retained",
    guide_8             = "Starting lives: Easy 5 / Normal 3 / Hard 1.",
    guide_9             = "Damage-free wave: +500 points. Invasion ends the run immediately.",
    guide_10            = "After 30 waves: victory; choose endless continuation without a second reward.",
    guide_11            = "Pause/exit saves the run. Legacy partial saves restart the displayed wave.",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_ad_cleared      = "Waves cleared",
    lb_ad_best         = "Highest wave survived",
})

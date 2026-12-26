-- ============================================================
--  ArgusOrbitDefense – Language.lua
--  Lokalisierung: deDE + enUS
--  catID: "ARGUSORBDEFENSE"
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.RegisterLocale("ARGUSORBDEFENSE", "deDE", {
    hud_level = "Level %d/30",
    pu_shield="Schild", pu_rapid="Schnellfeuer", pu_spread="Streuschuss", pu_bomb="Naaru-Bombe", pu_life="Extraleben",
    tip_bomb="B: Naaru-Bombe. Zerstört Gegner im Umkreis von 120 Pixeln ohne Meteorsplits.",
    tip_life="+: Ein Extraleben, höchstens 5 Leben.",
    tip_shield = "S: Schild. 6 s je Fund; Stapelgrenze 12 s.",
    tip_rapid = "R: Schnellfeuer. 8 s je Fund; Stapelgrenze 16 s.",
    tip_spread = "3: Streuschuss. 8 s je Fund; Stapelgrenze 16 s.",
    tip_lives = "+: Extraleben. Höchstens 5 Leben.",

    -- HUD
    lbl_score         = "Punkte",
    lbl_lives         = "Leben",

    -- Buttons
    btn_resume        = "Weiterspielen",
    btn_new_game      = "Neues Spiel",
    btn_exit          = "Beenden",
    btn_pause         = "Pause",
    btn_continue      = "Weiter",
    btn_start         = "Spiel starten",

    -- Modi
    mode_endless      = "Endlos",
    mode_levels       = "Level-Modus",

    -- Schwierigkeiten (Dropdown)
    diff_easy         = "Einfach",
    diff_normal       = "Normal",
    diff_hard         = "Schwer",

    -- Zustände
    state_paused      = "Pause",
    state_wave_clear  = "Level geschafft!",
    state_victory     = "Argus verteidigt!",
    state_gameover    = "Schiff zerstört!",

    -- Save-Slots
    menu_title        = "Argus Orbit Defense",
    slot_paused       = "läuft",
    confirm_overwrite = "Spielstand überschreiben?",
    confirm_overwrite_body = "Slot %d enthält einen Spielstand.",
    confirm_delete    = "Spielstand wirklich löschen?",
    confirm_delete_body = "Slot %d wird geleert.",

    -- Sound-Labels (SettingsPanel)
    sound_master         = "Sound aktiviert",
    sound_shoot          = "Schuss",
    sound_explode        = "Explosion",
    sound_powerup_bomb   = "Power-Up: Bombe",
    sound_powerup_life   = "Power-Up: Leben",
    sound_powerup_shield = "Power-Up: Schild",
    sound_engine         = "Triebwerk",
    sound_waveclear      = "Welle geschafft",
    sound_win            = "Sieg",
    sound_lose           = "Niederlage",
    lbl_screen_flash     = "Screen-Flash",
    lbl_ship_parallax    = "Flug-Parallax (Sterne folgen dem Schiff)",
    overlay_wave         = "Welle %d",
    overlay_level        = "Level %d",
    overlay_hunters      = "Fel Hunter im Anflug!",

    -- Spielanleitung
    guide_1           = "W / Pfeil oben: Schub",
    guide_2           = "A / Pfeil links: Links drehen",
    guide_3           = "D / Pfeil rechts: Rechts drehen",
    guide_4           = "Leertaste: Schießen",
    guide_5           = "ESC: Pause / Fortsetzen",
    guide_6           = "Meteore teilen sich: Groß -> 2 Mittel -> 2 Klein -> zerstört.",
    guide_7           = "Fel Hunter verfolgen dich – schieß sie zuerst ab!",
    guide_8           = "Power-Ups stapeln sich bis zur doppelten Laufzeit (SHIELD/RAPID/SPREAD). Die Bombe zerstört alle Objekte im Umkreis.",
    guide_9           = "Power-Up-Symbole: S=Schild, R=Schnellfeuer, 3=Streuschuss, B=Bombe, +=Leben. Schild stapelt bis 12 s, Waffen bis 16 s; höchstens 5 Leben.",

    -- Settings-Boxen
    box_sounds        = "Sound",
    box_visuals       = "Visuelles",
    box_guide         = "Anleitung",

    -- Overlay
    popup_wave        = "Welle:",
    popup_level       = "Level:",
    popup_play_again  = "Nochmal",
    popup_exit        = "Beenden",
    popup_resume      = "Weiterspielen",

    -- Endlosmodus-Checkbox
    lbl_endless       = "Endlos",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_aod_levels_easy    = "Level – Einfach",
    lb_aod_levels_normal  = "Level – Normal",
    lb_aod_levels_hard    = "Level – Schwer",
    lb_aod_endless_easy   = "Endlos – Einfach",
    lb_aod_endless_normal = "Endlos – Normal",
    lb_aod_endless_hard   = "Endlos – Schwer",
    lb_aod_stages         = "Abgeschlossene Etappen",
})

ArcadiaNexus.RegisterLocale("ARGUSORBDEFENSE", "enUS", {
    hud_level = "Level %d/30",
    pu_shield="Shield", pu_rapid="Rapid fire", pu_spread="Spread shot", pu_bomb="Naaru Bomb", pu_life="Extra life",
    tip_bomb="B: Naaru Bomb. Destroys enemies within 120 pixels without meteor splits.",
    tip_life="+: One extra life, maximum 5 lives.",
    tip_shield = "S: Shield. 6 s per pickup; stacks up to 12 s.",
    tip_rapid = "R: Rapid fire. 8 s per pickup; stacks up to 16 s.",
    tip_spread = "3: Spread shot. 8 s per pickup; stacks up to 16 s.",
    tip_lives = "+: Extra life. Maximum 5 lives.",

    -- HUD
    lbl_score         = "Score",
    lbl_lives         = "Lives",

    -- Buttons
    btn_resume        = "Resume",
    btn_new_game      = "New Game",
    btn_exit          = "Exit",
    btn_pause         = "Pause",
    btn_continue      = "Continue",
    btn_start         = "Start Game",

    -- Modi
    mode_endless      = "Endless",
    mode_levels       = "Level Mode",

    -- Schwierigkeiten
    diff_easy         = "Easy",
    diff_normal       = "Normal",
    diff_hard         = "Hard",

    -- Zustände
    state_paused      = "Paused",
    state_wave_clear  = "Level Clear!",
    state_victory     = "Argus Defended!",
    state_gameover    = "Ship Destroyed!",

    -- Save slots
    menu_title        = "Argus Orbit Defense",
    slot_paused       = "in progress",
    confirm_overwrite = "Overwrite save?",
    confirm_overwrite_body = "Slot %d already has a save.",
    confirm_delete    = "Delete this save?",
    confirm_delete_body = "Slot %d will be cleared.",

    -- Sound-Labels
    sound_master         = "Sound enabled",
    sound_shoot          = "Shoot",
    sound_explode        = "Explosion",
    sound_powerup_bomb   = "Power-Up: Bomb",
    sound_powerup_life   = "Power-Up: Life",
    sound_powerup_shield = "Power-Up: Shield",
    sound_engine         = "Engine",
    sound_waveclear      = "Wave Clear",
    sound_win            = "Victory",
    sound_lose           = "Defeat",
    lbl_screen_flash     = "Screen Flash",
    lbl_ship_parallax    = "Flight parallax (stars follow the ship)",
    overlay_wave         = "Wave %d",
    overlay_level        = "Level %d",
    overlay_hunters      = "Fel Hunters incoming!",

    -- Spielanleitung
    guide_1           = "W / Arrow Up: Thrust",
    guide_2           = "A / Arrow Left: Rotate Left",
    guide_3           = "D / Arrow Right: Rotate Right",
    guide_4           = "Space: Shoot",
    guide_5           = "ESC: Pause / Resume",
    guide_6           = "Meteors split: Large -> 2 Medium -> 2 Small -> destroyed.",
    guide_7           = "Fel Hunters track you - shoot them first!",
    guide_8           = "Power-Ups stack up to double duration (SHIELD/RAPID/SPREAD). Bomb destroys all objects in range.",
    guide_9           = "Power-Up symbols: S=Shield, R=Rapid, 3=Spread, B=Bomb, +=Life. Shield stacks to 12 s, weapons to 16 s; maximum 5 lives.",

    -- Settings-Boxen
    box_sounds        = "Sound",
    box_visuals       = "Visuals",
    box_guide         = "Guide",

    -- Overlay
    popup_wave        = "Wave:",
    popup_level       = "Level:",
    popup_play_again  = "Play Again",
    popup_exit        = "Exit",
    popup_resume      = "Resume",

    -- Endlosmodus-Checkbox
    lbl_endless       = "Endless",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_aod_levels_easy    = "Levels – Easy",
    lb_aod_levels_normal  = "Levels – Normal",
    lb_aod_levels_hard    = "Levels – Hard",
    lb_aod_endless_easy   = "Endless – Easy",
    lb_aod_endless_normal = "Endless – Normal",
    lb_aod_endless_hard   = "Endless – Hard",
    lb_aod_stages         = "Cleared stages",
})

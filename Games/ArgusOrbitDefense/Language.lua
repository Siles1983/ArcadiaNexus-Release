-- ============================================================
--  ArgusOrbitDefense – Language.lua
--  Lokalisierung: deDE + enUS
--  catID: "ARGUSORBDEFENSE"
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.RegisterLocale("ARGUSORBDEFENSE", "deDE", {
    hud_level = "Level %d/30",

    -- Aufträge: Kopfzeile, Einblendung zu Beginn, gescheitert
    hud_clear   = "Feld räumen: noch %d",
    hud_protect = "Naaru-Kristall beschützen: Welle %d von %d",
    hud_collect = "Kristalle bergen: %d von %d",
    hud_survive = "Überstehen: %d s",
    hud_convoy  = "Konvoi begleiten: %d von %d Schiffen",
    hint_clear   = "Zerstöre alle Felsen und Gegner.",
    hint_protect = "Halte Felsen vom Naaru-Kristall in der Mitte fern. Er hält fünf Treffer aus.",
    hint_collect = "Zerschieße Felsen mit leuchtendem Kern und sammle die Kristalle ein.",
    hint_survive = "Halte durch, bis die Zeit abgelaufen ist.",
    hint_convoy  = "Bring mindestens zwei der drei Schiffe sicher nach rechts.",
    fail_title   = "Auftrag gescheitert!",
    fail_protect = "Der Naaru-Kristall ist zerstört. Du verlierst ein Leben, das Level beginnt neu.",
    fail_convoy  = "Zwei Schiffe sind verloren. Du verlierst ein Leben, das Level beginnt neu.",
    boss_1 = "Der Schildbrecher",
    boss_2 = "Die Frostmatriarchin",
    boss_3 = "Der Weltenspalter",
    boss_1_hint = "Der Schildbrecher: Zerstöre die drei Geschütze, dann den Kern. Rote Linien zeigen, wohin er rast.",
    boss_2_hint = "Die Frostmatriarchin: Schieß durch die Lücken zwischen den Eisplatten.",
    boss_3_hint = "Der Weltenspalter: Räum die Minen weg und weich dem drehenden Strahl aus.",

    -- Verbesserungen
    up_title     = "Wähle eine Verbesserung",
    up_sub       = "Sie gilt bis zum Ende dieses Durchgangs.",
    up_sub_more  = "Du darfst noch %d-mal wählen.",
    up_step      = "Stufe %d von %d",
    up_always    = "immer möglich",
    up_empty     = "Freier Platz",
    up_empty_tip = "Nach jedem dritten Level wählst du eine Verbesserung.",
    up_RATE   = "Schnelle Kristalle", up_RATE_tip   = "Du schießt 10 % schneller.",
    up_RANGE  = "Weitschuss",         up_RANGE_tip  = "Deine Schüsse fliegen 25 % weiter.",
    up_PIERCE = "Durchschlag",        up_PIERCE_tip = "Deine Schüsse durchdringen kleine Felsen.",
    up_TWIN   = "Zwillingsrohr",      up_TWIN_tip   = "Du feuerst zwei Schüsse nebeneinander.",
    up_SHIELD = "Schildspeicher",     up_SHIELD_tip = "Das Schild-Power-up hält 2 s länger.",
    up_START  = "Startschild",        up_START_tip  = "Du beginnst jedes Level mit 4 s Schild.",
    up_MAGNET = "Bergungsmagnet",     up_MAGNET_tip = "Zieht Kristalle und Power-ups in der Nähe an.",
    up_BOMB   = "Naaru-Segen",        up_BOMB_tip   = "Die Naaru-Bombe reicht weiter.",
    up_LUCK   = "Glückssplitter",     up_LUCK_tip   = "Felsen lassen öfter Power-ups fallen.",
    up_HULL   = "Ersatzrumpf",        up_HULL_tip   = "Sofort ein Leben, höchstens fünf.",

    pu_shield="Schild", pu_rapid="Schnellfeuer", pu_spread="Streuschuss", pu_bomb="Naaru-Bombe", pu_life="Extraleben",
    tip_bomb="B: Naaru-Bombe. Zerstört Felsen und Gegner in der Nähe, ohne dass Felsen zerfallen.",
    tip_life="+: Ein Extraleben, höchstens 5 Leben.",
    tip_shield = "S: Schild. 6 s je Fund, höchstens das Doppelte.",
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
    sound_warn           = "Boss-Warnung",
    sound_powerup_bomb   = "Power-Up: Bombe",
    sound_powerup_life   = "Power-Up: Leben",
    sound_powerup_shield = "Power-Up: Schild",
    sound_engine         = "Triebwerk",
    sound_life_lost      = "Leben verloren",
    sound_waveclear      = "Welle geschafft",
    sound_win            = "Sieg",
    sound_lose           = "Niederlage",
    lbl_screen_flash     = "Screen-Flash",
    lbl_ship_parallax    = "Flug-Parallax (Sterne folgen dem Schiff)",
    overlay_wave         = "Welle %d",
    overlay_level        = "Level %d",
    overlay_hunters      = "Die Legion greift an!",

    -- Spielanleitung
    guide_1           = "W / Pfeil oben: Schub",
    guide_2           = "A / Pfeil links: Links drehen",
    guide_3           = "D / Pfeil rechts: Rechts drehen",
    guide_4           = "Leertaste: Schießen",
    guide_5           = "ESC: Pause / Fortsetzen",
    guide_6           = "Große Felsen zerfallen in zwei mittlere, mittlere in zwei kleine. Eis zerfällt in mehr und schnellere Splitter. Teufelsgestein glüht nach einem Treffer auf und explodiert.",
    guide_7           = "Level-Modus: Jedes Level hat einen Auftrag. Er steht oben in der Mitte. Scheitert er, kostet das ein Leben und das Level beginnt neu. In Level 10, 20 und 30 wartet ein Boss.",
    guide_8           = "Nach jedem dritten Level wählst du eine Verbesserung. Sie gilt bis zum Ende des Durchgangs. Im Endlos-Modus gibt es keine Aufträge, Bosse und Verbesserungen.",
    guide_9           = "Power-ups: S = Schild, R = Schnellfeuer, 3 = Streuschuss, B = Bombe, + = Leben. Gleiche Power-ups verlängern sich bis zur doppelten Dauer. Höchstens 5 Leben.",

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

    -- Missions: header, banner at the start, failed
    hud_clear   = "Clear the field: %d left",
    hud_protect = "Protect the naaru crystal: wave %d of %d",
    hud_collect = "Recover crystals: %d of %d",
    hud_survive = "Survive: %d s",
    hud_convoy  = "Escort the convoy: %d of %d ships",
    hint_clear   = "Destroy all rocks and enemies.",
    hint_protect = "Keep rocks away from the naaru crystal in the center. It can take five hits.",
    hint_collect = "Shoot rocks with a glowing core and pick up the crystals.",
    hint_survive = "Hold out until the time runs out.",
    hint_convoy  = "Get at least two of the three ships safely to the right.",
    fail_title   = "Mission failed!",
    fail_protect = "The naaru crystal is destroyed. You lose a life and the level starts over.",
    fail_convoy  = "Two ships are lost. You lose a life and the level starts over.",
    boss_1 = "The Shieldbreaker",
    boss_2 = "The Frost Matriarch",
    boss_3 = "The Worldsplitter",
    boss_1_hint = "The Shieldbreaker: destroy the three turrets, then the core. Red lines show where it will charge.",
    boss_2_hint = "The Frost Matriarch: shoot through the gaps between the ice plates.",
    boss_3_hint = "The Worldsplitter: clear the mines and dodge the rotating beam.",

    -- Upgrades
    up_title     = "Choose an upgrade",
    up_sub       = "It lasts until the end of this run.",
    up_sub_more  = "You can still choose %d times.",
    up_step      = "Rank %d of %d",
    up_always    = "always available",
    up_empty     = "Free slot",
    up_empty_tip = "After every third level you choose an upgrade.",
    up_RATE   = "Quick Crystals", up_RATE_tip   = "You shoot 10% faster.",
    up_RANGE  = "Long Shot",      up_RANGE_tip  = "Your shots fly 25% farther.",
    up_PIERCE = "Piercing Shot",  up_PIERCE_tip = "Your shots pass through small rocks.",
    up_TWIN   = "Twin Barrel",    up_TWIN_tip   = "You fire two shots side by side.",
    up_SHIELD = "Shield Battery", up_SHIELD_tip = "The shield power-up lasts 2 s longer.",
    up_START  = "Opening Shield", up_START_tip  = "You start every level with a 4 s shield.",
    up_MAGNET = "Salvage Magnet", up_MAGNET_tip = "Pulls in nearby crystals and power-ups.",
    up_BOMB   = "Naaru Blessing", up_BOMB_tip   = "The Naaru Bomb reaches farther.",
    up_LUCK   = "Lucky Shards",   up_LUCK_tip   = "Rocks drop power-ups more often.",
    up_HULL   = "Spare Hull",     up_HULL_tip   = "One life at once, maximum five.",

    pu_shield="Shield", pu_rapid="Rapid fire", pu_spread="Spread shot", pu_bomb="Naaru Bomb", pu_life="Extra life",
    tip_bomb="B: Naaru Bomb. Destroys nearby rocks and enemies, and rocks do not split.",
    tip_life="+: One extra life, maximum 5 lives.",
    tip_shield = "S: Shield. 6 s per pickup, up to twice that.",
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
    sound_warn           = "Boss warning",
    sound_powerup_bomb   = "Power-Up: Bomb",
    sound_powerup_life   = "Power-Up: Life",
    sound_powerup_shield = "Power-Up: Shield",
    sound_engine         = "Engine",
    sound_life_lost      = "Life lost",
    sound_waveclear      = "Wave Clear",
    sound_win            = "Victory",
    sound_lose           = "Defeat",
    lbl_screen_flash     = "Screen Flash",
    lbl_ship_parallax    = "Flight parallax (stars follow the ship)",
    overlay_wave         = "Wave %d",
    overlay_level        = "Level %d",
    overlay_hunters      = "The Legion attacks!",

    -- Spielanleitung
    guide_1           = "W / Arrow Up: Thrust",
    guide_2           = "A / Arrow Left: Rotate Left",
    guide_3           = "D / Arrow Right: Rotate Right",
    guide_4           = "Space: Shoot",
    guide_5           = "ESC: Pause / Resume",
    guide_6           = "Large rocks split into two medium ones, medium ones into two small ones. Ice breaks into more and faster shards. Fel rock glows when hit and then explodes.",
    guide_7           = "Level Mode: every level has a mission, shown at the top. If it fails, you lose a life and the level starts over. A boss waits in levels 10, 20 and 30.",
    guide_8           = "After every third level you choose an upgrade. It lasts until the end of the run. Endless mode has no missions, bosses or upgrades.",
    guide_9           = "Power-ups: S = shield, R = rapid fire, 3 = spread shot, B = bomb, + = life. The same power-up extends up to twice its duration. Maximum 5 lives.",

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

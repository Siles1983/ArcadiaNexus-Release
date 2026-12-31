--[[
    ArcadiaNexus – Goblin Blast
    Games/GoblinBlast/Language.lua
    Version: 1.0.0

    Alle lokalisierbaren Strings fuer Goblin Blast.
    Zugriff: local L = ArcadiaNexus.GetLocaleTable("GOBLINBLAST")
]]

-- ============================================================
-- DEUTSCH (deDE)
-- ============================================================
local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("GOBLINBLAST", "deDE", {

    -- Schwierigkeits-Buttons (Renderer)
    diff_easy       = "Einfach",
    diff_normal     = "Normal",
    diff_hard       = "Schwer",

    -- Buttons (Renderer)
    btn_start        = "Spiel starten",
    btn_exit         = "Beenden",
    btn_new_game     = "Neues Spiel",
    btn_resume       = "Weiterspielen",
    btn_next_level   = "Nächstes Level",
    btn_level_select = "Levelauswahl",

    -- Hint (Renderer)

    -- Save-Slots
    menu_title        = "Goblin Blast",
    slot_info         = "Level %d · %d",
    confirm_overwrite = "Kampagne neu beginnen?",
    confirm_overwrite_body = "Die Kampagne in Slot %d beginnt von vorn, ihre Sterne gehen verloren. Ein Endlos-Lauf bleibt erhalten.",
    confirm_delete    = "Spielstand wirklich löschen?",
    confirm_delete_body = "Slot %d wird geleert: Kampagne und Endlos-Lauf.",

    -- HUD-Labels
    lbl_score       = "Punkte",
    lbl_highscore   = "Highscore",
    lbl_lives       = "Leben",
    lbl_enemies     = "Gegner",
    lbl_walls       = "Wände",
    lbl_level       = "Level",
    lbl_time        = "Zeit",
    lbl_bombs       = "Bomben",
    lbl_radius      = "Radius",

    -- Overlay: Level geschafft / Finale / Niederlage (Renderer)
    result_level_win_title = "|cff40ff40Level geschafft!|r",
    result_final_win_title = "|cffffd700Alle Level geschafft!|r",
    result_loss_title      = "|cffff4444Spiel vorbei!|r",
    result_level           = "|cffaaaaaa Level:|r |cffffff00%d|r",
    result_walls           = "|cffaaaaaa Wände zerstört:|r |cffffff00%d|r",
    result_enemies         = "|cffaaaaaa Gegner besiegt:|r |cffffff00%d|r",
    result_time            = "|cffaaaaaa Zeit:|r |cffffff00%s|r",
    result_time_bonus      = "|cffaaaaaa Zeitbonus:|r |cff40ff40+%d|r",

    -- Kampagne
    btn_continue    = "Fortfahren",
    btn_endless     = "Endlos",
    btn_restart     = "Neu beginnen",
    btn_yes         = "Ja",
    btn_no          = "Abbrechen",
    btn_slots       = "Speicherplätze",
    btn_map         = "Zur Karte",
    btn_repeat_level= "Wiederholen",
    btn_resume_level= "Level %d fortsetzen",
    slot_endless    = "Endlos %d",
    endless_title   = "Endlos-Lauf",
    endless_body    = "In Slot %d läuft noch ein Endlos-Durchlauf.",
    head_campaign   = "Halle %d · Level %d · %s",
    head_endless    = "Endlos · Level %d",
    hall_1          = "Halle 1: Lagerhalle",
    hall_2          = "Halle 2: Pulverkammer",
    hall_3          = "Halle 3: Förderhalle",
    hall_4          = "Halle 4: Kesselhaus",
    map_progress    = "%d / %d Sterne · %s",
    map_best        = "Bestwert: %d Punkte, schnellste Zeit %s",
    goal_enemies    = "Gegner besiegen",
    goal_exit       = "Ausgang finden",
    goal_target     = "Ziele sprengen",
    goal_escape     = "Flucht",
    goal_boss       = "Boss besiegen",
    brief_title     = "Level %d: %s",
    brief_enemies   = "Besiege alle Gegner.",
    brief_exit      = "Finde den Ausgang.",
    brief_target    = "Sprenge alle Tresore und Kessel.",
    brief_escape    = "Raus, bevor die Zündschnur abbrennt!",
    brief_ratking   = "Besiege den Rattenkönig.",
    brief_powderogre = "Besiege den Pulveroger.",
    brief_cartbaron = "Besiege den Lorenbaron.",
    brief_overseer  = "Besiege den Oberaufseher.",
    brief_par       = "Zielzeit: %s",
    brief_continue  = "Klick oder Leertaste: Los!",
    lbl_speed       = "Tempo",
    lbl_boss        = "Boss",
    lbl_exit        = "Ausgang",
    lbl_target      = "Gesprengt",
    lbl_fuse        = "Zündschnur",
    lbl_gear        = "Extras",
    gear_kick       = "|cffffe64dK|r",
    gear_remote     = "|cffff5959E|r",
    gear_shield     = "|cffbfd9ffS|r",
    gear_tooltip    = "K: Bomben treten. E: Fernzünder (Taste E). S: Schild.",
    result_burned   = "Die Zündschnur ist abgebrannt.",
    exit_hidden     = "gesucht",
    exit_open       = "offen",
    star_done       = "Level geschafft",
    star_time       = "Zielzeit: %s von %s",
    star_clean      = "Ohne Treffer",
    new_best        = "Neuer Bestwert!",
    result_boss_title= "|cffffd700Boss besiegt!|r",
    result_level_loss_title= "|cffff4444Level verloren!|r",
    result_crates   = "|cffaaaaaa Kisten gesprengt:|r |cffffff00%d|r",

    -- Settings-Panel: Box-Titel
    box_sounds      = "Sound",
    box_guide       = "Anleitung",

    -- Settings-Panel: Sounds
    sound_enabled   = "Sounds aktiviert",
    sound_start     = "Spielstart",
    sound_bomb      = "Bombe legen",
    sound_explode   = "Explosion",
    sound_powerup   = "Power-up",
    sound_shield    = "Schild hält",
    sound_die       = "Leben verloren",
    sound_win       = "Sieg",
    sound_lose      = "Niederlage",

    -- Settings-Panel: Spielanleitung
    guide_goal      = "|cffffff00Ziel:|r Die Kampagne hat vier Hallen mit je zehn Leveln. Jedes Level hat einen Auftrag: alle Gegner besiegen, den Ausgang finden, Tresore und Kessel sprengen, vor der Zündschnur fliehen oder den Boss besiegen. Im Endlos-Modus räumst du 12 Stufen mit Zufallsfeldern in einem Durchlauf.",
    guide_controls  = "|cffffff00Steuerung:|r WASD oder Pfeiltasten bewegen. Leertaste legt eine Bombe und beendet die Einsatzbesprechung. E zündet mit dem Fernzünder die älteste Bombe. P pausiert. ESC unterbricht (Fortschritt wird gespeichert).",
    guide_bombs     = "|cffffff00Bomben:|r Explodieren nach 2,5 Sekunden im Kreuz. Explosionen zünden andere Bomben (Kettenreaktion!).",
    guide_powerups  = "|cffffff00Verbesserungen:|r Liegen in manchen Kisten: |cffff8800R|r = größerer Radius, |cff4db8ffB|r = mehr Bomben. Nur in der Kampagne: |cff59ff66T|r = mehr Tempo, |cffffe64dK|r = Bomben treten, |cffff5959E|r = Fernzünder, |cffbfd9ffS|r = Schild gegen einen Treffer. Dort liegen sie immer an derselben Stelle.",
    guide_levels    = "|cffffff00Gegner:|r Kobolde laufen ziellos, Ratten schnell und geradeaus. Oger halten zwei Treffer aus und bleiben vor Bomben stehen. Geister gehen durch Kisten und jagen dich in der Nähe. Bombengoblins legen selbst Bomben. Im Endlos-Modus legen Gegner ab Stufe 4 Bomben.",
    guide_blocks    = "|cffffff00Fabrik:|r Eisenkisten brauchen zwei Treffer, Tresore drei, Kessel zwei. Pulverfässer explodieren mit. Förderbänder schieben dich, Gegner und Bomben. Loren kosten ein Leben und nehmen Bomben auf der Schiene mit.",
    guide_timer     = "|cffffff00Sterne:|r Einen für das geschaffte Level, einen für die Zielzeit, einen ohne Treffer. Jedes geschaffte Level kannst du auf der Karte wiederholen. Dein bestes Ergebnis zählt.",
    guide_score     = "|cffffff00Punkte:|r Holzkiste 10 · Eisenkiste 20 · Kobold, Ratte 100 · Geist, Bombengoblin 150 · Oger 200 · Boss 1000 · Level 500 + Zeitbonus (Einfach x1 · Normal x2 · Schwer x4). Vom Boss gerufene Gegner geben keine Punkte.",
    guide_diff      = "|cffffff00Schwierigkeit:|r Gilt für den ganzen Speicherplatz. Normal und Schwer bringen in vielen Leveln weitere Gegner und mehr Tempo. Auf Schwer hast du nur 2 Leben.",
    guide_hint      = "|cffaaaaaa Ein unterbrochenes Level setzt du im Speichermenü mit Fortfahren oder auf der Karte fort.|r",

    -- Reset
    btn_pause="Pause", pause_hint="Pause – P / Weiter",
    lbl_level_time="Levelzeit", lbl_total_time="Gesamtzeit",
    hud_tooltip="Bomben: verfügbar / Maximum. R: Reichweite (max. 6). B: Bombenbudget (max. 5). T: Tempo in Kacheln je Sekunde (max. 6). Levelzeit bestimmt den Zeitbonus; Gesamtzeit zählt den Lauf.",
    invalid_save_title="Spielstand nicht ladbar", invalid_save_body="Dieser Spielstand ist beschädigt oder nicht kompatibel. Er bleibt erhalten; wähle einen anderen Slot oder ein neues Spiel.",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_gb_cleared      = "Endlos: geschaffte Level",
    lb_gb_stars        = "Kampagne: Sterne",
    lb_gb_points       = "Kampagne: Punkte",
})

-- ============================================================
-- ENGLISCH (enUS) – Fallback
-- ============================================================
ArcadiaNexus.RegisterLocale("GOBLINBLAST", "enUS", {

    -- Difficulty buttons
    diff_easy       = "Easy",
    diff_normal     = "Normal",
    diff_hard       = "Hard",

    -- Buttons
    btn_start        = "Start Game",
    btn_exit         = "Exit",
    btn_new_game     = "New Game",
    btn_resume       = "Continue",
    btn_next_level   = "Next Level",
    btn_level_select = "Level Select",

    -- Hint

    -- Save slots
    menu_title        = "Goblin Blast",
    slot_info         = "Level %d · %d",
    confirm_overwrite = "Restart campaign?",
    confirm_overwrite_body = "The campaign in slot %d starts over and its stars are lost. An endless run is kept.",
    confirm_delete    = "Delete this save?",
    confirm_delete_body = "Slot %d will be cleared: campaign and endless run.",

    -- HUD labels
    lbl_score       = "Score",
    lbl_highscore   = "Highscore",
    lbl_lives       = "Lives",
    lbl_enemies     = "Enemies",
    lbl_walls       = "Walls",
    lbl_level       = "Level",
    lbl_time        = "Time",
    lbl_bombs       = "Bombs",
    lbl_radius      = "Radius",

    -- Overlay
    result_level_win_title = "|cff40ff40Level cleared!|r",
    result_final_win_title = "|cffffd700All levels cleared!|r",
    result_loss_title      = "|cffff4444Game Over!|r",
    result_level           = "|cffaaaaaa Level:|r |cffffff00%d|r",
    result_walls           = "|cffaaaaaa Walls destroyed:|r |cffffff00%d|r",
    result_enemies         = "|cffaaaaaa Enemies defeated:|r |cffffff00%d|r",
    result_time            = "|cffaaaaaa Time:|r |cffffff00%s|r",
    result_time_bonus      = "|cffaaaaaa Time bonus:|r |cff40ff40+%d|r",

    -- Kampagne
    btn_continue    = "Continue",
    btn_endless     = "Endless",
    btn_restart     = "Start Over",
    btn_yes         = "Yes",
    btn_no          = "Cancel",
    btn_slots       = "Save Slots",
    btn_map         = "Back to Map",
    btn_repeat_level= "Retry Level",
    btn_resume_level= "Resume Level %d",
    slot_endless    = "Endless %d",
    endless_title   = "Endless run",
    endless_body    = "Slot %d still has an endless run in progress.",
    head_campaign   = "Hall %d · Level %d · %s",
    head_endless    = "Endless · Level %d",
    hall_1          = "Hall 1: The Warehouse",
    hall_2          = "Hall 2: The Powder Room",
    hall_3          = "Hall 3: The Conveyor Hall",
    hall_4          = "Hall 4: The Boiler House",
    map_progress    = "%d / %d stars · %s",
    map_best        = "Best: %d points, fastest time %s",
    goal_enemies    = "Defeat all enemies",
    goal_exit       = "Find the exit",
    goal_target     = "Blow up the targets",
    goal_escape     = "Escape",
    goal_boss       = "Beat the boss",
    brief_title     = "Level %d: %s",
    brief_enemies   = "Defeat all enemies.",
    brief_exit      = "Find the exit.",
    brief_target    = "Blow up every safe and boiler.",
    brief_escape    = "Get out before the fuse burns down!",
    brief_ratking   = "Defeat the Rat King.",
    brief_powderogre = "Defeat the Powder Ogre.",
    brief_cartbaron = "Defeat the Cart Baron.",
    brief_overseer  = "Defeat the Overseer.",
    brief_par       = "Target time: %s",
    brief_continue  = "Click or press Space to go!",
    lbl_speed       = "Speed",
    lbl_boss        = "Boss",
    lbl_exit        = "Exit",
    lbl_target      = "Blown up",
    lbl_fuse        = "Fuse",
    lbl_gear        = "Extras",
    gear_kick       = "|cffffe64dK|r",
    gear_remote     = "|cffff5959E|r",
    gear_shield     = "|cffbfd9ffS|r",
    gear_tooltip    = "K: kick bombs. E: detonator (E key). S: shield.",
    result_burned   = "The fuse burned down.",
    exit_hidden     = "hidden",
    exit_open       = "open",
    star_done       = "Level cleared",
    star_time       = "Target time: %s of %s",
    star_clean      = "No hits taken",
    new_best        = "New best!",
    result_boss_title= "|cffffd700Boss defeated!|r",
    result_level_loss_title= "|cffff4444Level failed!|r",
    result_crates   = "|cffaaaaaa Crates blasted:|r |cffffff00%d|r",

    -- Settings boxes
    box_sounds      = "Sound",
    box_guide       = "Guide",

    -- Sounds
    sound_enabled   = "Sounds enabled",
    sound_start     = "Game start",
    sound_bomb      = "Drop a bomb",
    sound_explode   = "Explosion",
    sound_powerup   = "Power-up",
    sound_shield    = "Shield holds",
    sound_die       = "Life lost",
    sound_win       = "Victory",
    sound_lose      = "Defeat",

    -- Guide
    guide_goal      = "|cffffff00Goal:|r The campaign has four halls of ten levels each. Every level has a job: defeat all enemies, find the exit, blow up safes and boilers, outrun the fuse or beat the boss. Endless mode is a single run through 12 stages with random layouts.",
    guide_controls  = "|cffffff00Controls:|r Move with WASD or Arrow Keys. Spacebar drops a bomb and skips the briefing. E sets off your oldest bomb once you have the detonator. P pauses. ESC interrupts (progress is saved).",
    guide_bombs     = "|cffffff00Bombs:|r Explode after 2.5 seconds in a cross shape. Explosions ignite other bombs (chain reaction!).",
    guide_powerups  = "|cffffff00Upgrades:|r Hidden in some crates: |cffff8800R|r = bigger radius, |cff4db8ffB|r = more bombs. Campaign only: |cff59ff66T|r = more speed, |cffffe64dK|r = kick bombs, |cffff5959E|r = detonator, |cffbfd9ffS|r = shield against one hit. In the campaign they are always in the same place.",
    guide_levels    = "|cffffff00Enemies:|r Kobolds wander about, rats run fast and straight. Ogres take two hits and stop in front of bombs. Ghosts pass through crates and hunt you when close. Bomber goblins drop bombs of their own. In endless mode, enemies drop bombs from stage 4.",
    guide_blocks    = "|cffffff00Factory:|r Iron crates take two hits, safes three, boilers two. Powder kegs join any blast. Belts carry you, enemies and bombs. Carts cost you a life and pick up bombs left on the rails.",
    guide_timer     = "|cffffff00Stars:|r One for clearing the level, one for beating the target time, one for taking no hits. You can replay any cleared level from the map. Your best result counts.",
    guide_score     = "|cffffff00Score:|r Wooden crate 10 · iron crate 20 · kobold, rat 100 · ghost, bomber goblin 150 · ogre 200 · boss 1000 · level 500 + time bonus (Easy x1 · Normal x2 · Hard x4). Enemies called by a boss give no points.",
    guide_diff      = "|cffffff00Difficulty:|r Applies to the whole save slot. Normal and Hard add enemies in many levels and raise their speed. On Hard you only have 2 lives.",
    guide_hint      = "|cffaaaaaa Resume an interrupted level with Continue in the save menu or from the map.|r",

    -- Reset
    btn_pause="Pause", pause_hint="Paused – P / Continue",
    lbl_level_time="Level time", lbl_total_time="Total time",
    hud_tooltip="Bombs: available / maximum. R: range (max. 6). B: bomb capacity (max. 5). T: speed in tiles per second (max. 6). Level time determines the bonus; total time tracks the run.",
    invalid_save_title="Cannot load save", invalid_save_body="This save is damaged or incompatible. It remains intact; choose another slot or a new game.",

    -- Bestenliste (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 in UI/Core/Language.lua)
    lb_gb_cleared      = "Endless: levels cleared",
    lb_gb_stars        = "Campaign: stars",
    lb_gb_points       = "Campaign: points",
})

--[[
    Gaming Hub
    Games/ArcadiasEcho/Language.lua
    Version: 1.0.0

    Alle lokalisierbaren Strings fuer Simon Says (Oger-Runen Edition).
    Zugriff: local L = ArcadiaNexus.GetLocaleTable("ARCADIASECHO")
]]

-- ============================================================
-- DEUTSCH (deDE)
-- ============================================================
local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("ARCADIASECHO", "deDE", {

    -- Schwierigkeits-Buttons (Renderer)
    diff_easy       = "Einfach",
    diff_normal     = "Normal",
    diff_hard       = "Schwer",

    -- Buttons (Renderer)
    btn_start       = "Spiel starten",
    btn_exit        = "Beenden",
    msg_pending     = "Ergebnis noch nicht verbucht – bitte erneut versuchen.",
    btn_new_game    = "Neues Spiel",
    btn_new_game_ov = "Neues Spiel",

    -- Hint (Renderer)
    hint_start      = "|cffaaaaaa Wähle eine Schwierigkeit um zu starten.|r",

    -- Overlay: Gewonnen (kein echtes Ende, aber ShowOverlay(true) kann vorkommen)
    result_win_title = "|cffffd700Sequenz gemeistert!|r",

    -- Overlay: Verloren (Renderer)
    result_loss_title = "|cffff4444Falsch!|r",

    -- Settings-Panel: Box-Titel
    box_theme       = "Theme",
    box_sounds      = "Sound",
    box_guide       = "Anleitung",

    -- Settings-Panel: Sounds
    sound_enabled   = "Sounds aktiviert",
    sound_flash     = "Sequenz-Flash",
    sound_input     = "Eingabe",
    sound_win       = "Sieg",
    sound_lose      = "Niederlage",

    -- Settings-Panel: Spielanleitung
    guide_goal      = "|cffffff00Ziel:|r Der Ogermagier lässt Runen nacheinander aufleuchten. Merke dir die Folge und tippe sie nach.",
    guide_flow      = "|cffffff00Ablauf:|r Erst siehst du die Folge, dann klickst du die Runen in derselben Reihenfolge. Jede Rune hat einen eigenen Ton. Tastatur: Pfeiltasten wählen, Leertaste bestätigt.",
    guide_diff      = "|cffffff00Schwierigkeit:|r Einfach=2x2 (4 Runen), Normal=3x3 (9), Schwer=4x4 (16 Runen).",
    guide_seq       = "|cffffff00Folge:|r Start mit 1 Rune bei 0,85 s; jede Runde +1 und 0,04 s schneller. Eingabe ohne Zeitlimit. Punkte zählen nur vollständig gemeisterte Folgen, auch beim Beenden.",
    guide_fail      = "|cffff4444Fehler:|r Ein falscher Klick beendet das Spiel sofort. Wie weit kommst du?",
    guide_tip       = "|cffaaaaaa Tipp: Sag die Namen der Runen laut mit oder merk dir die Melodie!|r",

    -- Kopfzeile, Schilder und Runen (Ruine der Ogermagi)
    lbl_mastered    = "Gemeistert",
    lbl_highscore   = "Highscore",
    head_showing    = "Merken · %d Runen",
    head_showing_one = "Merken · 1 Rune",
    head_input      = "Dein Zug · %d / %d",
    head_complete   = "|cffffd700Gemeistert!|r",
    sound_tones     = "Eigener Ton je Rune",
    rune_sun = "Sonne", rune_bolt = "Blitz", rune_eye = "Auge", rune_tree = "Baum",
    rune_wave = "Welle", rune_flame = "Flamme", rune_moon = "Mond", rune_hammer = "Hammer",
    rune_skull = "Schädel", rune_crown = "Krone", rune_spiral = "Spirale", rune_claw = "Kralle",
    rune_key = "Schlüssel", rune_star = "Stern", rune_arrow = "Pfeil", rune_hourglass = "Sanduhr",
    -- Reset
    result_exit_title = "Lauf beendet",
    result_mastered = "Längste gemeisterte Sequenz: %d",
    error_symbols = "|cffff4444Gewählt: %s|r · |cff33ff33Erwartet: %s|r",
})

-- ============================================================
-- ENGLISCH (enUS) – Fallback
-- ============================================================
ArcadiaNexus.RegisterLocale("ARCADIASECHO", "enUS", {

    -- Difficulty buttons
    diff_easy       = "Easy",
    diff_normal     = "Normal",
    diff_hard       = "Hard",

    -- Buttons
    btn_start       = "Start Game",
    btn_exit        = "Exit",
    msg_pending     = "Result not recorded yet – please try again.",
    btn_new_game    = "New Game",
    btn_new_game_ov = "New Game",

    -- Hint
    hint_start      = "|cffaaaaaa Choose a difficulty to start.|r",

    -- Overlay: Win
    result_win_title = "|cffffd700Sequence mastered!|r",

    -- Overlay: Loss
    result_loss_title = "|cffff4444Wrong!|r",

    -- Settings boxes
    box_theme       = "Theme",
    box_sounds      = "Sound",
    box_guide       = "Guide",

    -- Sounds
    sound_enabled   = "Sounds enabled",
    sound_flash     = "Sequence flash",
    sound_input     = "Input",
    sound_win       = "Victory",
    sound_lose      = "Defeat",

    -- Guide
    guide_goal      = "|cffffff00Goal:|r The ogre mage lights up runes one after another. Memorize the sequence and repeat it.",
    guide_flow      = "|cffffff00Flow:|r First you see the sequence, then you click the runes in the same order. Each rune has its own tone. Keyboard: arrows select, Space confirms.",
    guide_diff      = "|cffffff00Difficulty:|r Easy=2x2 (4 runes), Normal=3x3 (9), Hard=4x4 (16 runes).",
    guide_seq       = "|cffffff00Sequence:|r Start with 1 rune at 0.85 s; +1 rune and 0.04 s faster each round. No input time limit. Only fully mastered sequences score, including when ending a run.",
    guide_fail      = "|cffff4444Error:|r One wrong click ends the game immediately. How far can you go?",
    guide_tip       = "|cffaaaaaa Tip: Say the rune names out loud or remember the melody!|r",

    -- Header, plaques and runes (Ruin of the Ogre Magi)
    lbl_mastered    = "Mastered",
    lbl_highscore   = "Highscore",
    head_showing    = "Memorize · %d runes",
    head_showing_one = "Memorize · 1 rune",
    head_input      = "Your turn · %d / %d",
    head_complete   = "|cffffd700Mastered!|r",
    sound_tones     = "Own tone for each rune",
    rune_sun = "Sun", rune_bolt = "Bolt", rune_eye = "Eye", rune_tree = "Tree",
    rune_wave = "Wave", rune_flame = "Flame", rune_moon = "Moon", rune_hammer = "Hammer",
    rune_skull = "Skull", rune_crown = "Crown", rune_spiral = "Spiral", rune_claw = "Claw",
    rune_key = "Key", rune_star = "Star", rune_arrow = "Arrow", rune_hourglass = "Hourglass",
    -- Reset
    result_exit_title = "Run ended",
    result_mastered = "Longest mastered sequence: %d",
    error_symbols = "|cffff4444Chosen: %s|r · |cff33ff33Expected: %s|r",
})

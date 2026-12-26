--[[
    Gaming Hub
    Games/Memory/Language.lua
    Version: 1.0.0

    Alle lokalisierbaren Strings fuer Memory (Pairs).
    Zugriff: local L = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")
]]

-- ============================================================
-- DEUTSCH (deDE)
-- ============================================================
local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("ARCADIAPAIRS", "deDE", {

    -- Schwierigkeits-Buttons (Renderer)
    diff_easy       = "Einfach",
    diff_normal     = "Normal",
    diff_hard       = "Schwer",

    -- Timer-Checkbox (Renderer)
    timer_label     = "Timer",

    -- Buttons (Renderer)
    btn_start       = "Spiel starten",
    btn_exit        = "Beenden",
    btn_new_game    = "Neues Spiel",
    btn_new_game_ov = "Neues Spiel",

    -- HUD-Labels
    lbl_moves       = "Züge",
    lbl_pairs       = "Paare",
    lbl_time        = "Zeit",
    lbl_best        = "Bestwert",

    -- Kopfzeile des Rahmens
    head_pairs      = "Paare %d / %d",
    head_mp         = "Du %d : %d Gegner",
    head_turn_me    = "Du bist dran",
    head_turn_opp   = "Gegner ist dran",

    hud_streak      = "Serie ×%d",
    hud_win_float   = "Alle Paare!",
    hud_lose_float  = "Zeit abgelaufen!",
    hud_mp_win_float  = "Sieg!",
    hud_mp_loss_float = "Niederlage!",
    hud_mp_draw_float = "Unentschieden!",

    -- Hint (Renderer)
    hint_start      = "|cffaaaaaa Wähle eine Schwierigkeit um zu starten.|r",

    -- Overlay: Sieg (Renderer)
    result_win_title    = "|cffffd700Alle Paare gefunden!|r",
    result_win_sub      = "|cffaaaaaa Züge:|r |cffffff00%d|r    |cffaaaaaa Paare:|r |cffffff00%d|r",
    result_win_time     = "\n|cffaaaaaa Verbleibende Zeit:|r |cffffff00%s|r",

    -- Overlay: Verloren (Renderer)
    result_lose_title   = "|cffff4444Zeit abgelaufen!|r",
    result_lose_sub     = "|cffaaaaaa Paare gefunden:|r |cffffff00%d / %d|r\n|cffaaaaaa Züge:|r |cffffff00%d|r",
    result_mp_win       = "|cffffd700Sieg!|r",
    result_mp_loss      = "|cffff4444Niederlage!|r",
    result_mp_draw      = "Unentschieden!",
    result_mp_sub       = "Paare: %d–%d  Züge: %d",

    -- Settings-Panel: Box-Titel
    box_theme       = "Theme",
    box_sounds      = "Sound",
    box_guide       = "Anleitung",

    -- Settings-Panel: Dropdown-Labels
    label_theme_deck  = "Themen-Deck:",
    label_card_back   = "Kartenrückseite:",
    label_back_prev   = "|cffaaaaaa Vorschau Rückseite:|r",
    label_theme_prev  = "|cffaaaaaa Themen-Vorschau:|r",

    -- Settings-Panel: Sounds
    sound_enabled   = "Sounds aktiviert",
    sound_flip      = "Karte aufdecken",
    sound_match     = "Paar gefunden",
    sound_mismatch  = "Kein Treffer",
    sound_win       = "Sieg",
    sound_lose      = "Zeit abgelaufen",

    -- Settings-Panel: Spielanleitung
    guide_goal      = "|cffffff00Ziel:|r Finde alle Kartenpaare.",
    guide_click     = "|cffffff00Linksklick:|r Karte aufdecken. Zwei aufgedeckte Karten werden auf Übereinstimmung geprüft.",
    guide_match     = "|cffffff00Treffer:|r Beide Karten bleiben sichtbar (abgedunkelt) und werden aus dem Spiel genommen.",
    guide_miss      = "|cffffff00Kein Treffer:|r Beide Karten werden kurz angezeigt, dann wieder umgedreht.",
    guide_timer     = "|cffffff00Timer:|r Optional aktivierbar. Bei Ablauf: Spiel verloren. Die Restzeit steht auf dem unteren Schild, ohne Timer dein Bestwert.",
    guide_hint      = "|cffaaaaaa Schwierigkeit und Timer im Spielfeld wählbar. Deck & Rückseite hier in den Einstellungen.|r",
    guide_mp        = "|cffffff00Mehrspieler:|r Duell 4×4 gegen einen Menschen. Treffer = nochmal. Verdeckte Karten bleiben geheim.",

    -- Audit 2026-11-22 G-50: früher fest im Code
    deck_karazhan = "Karazhan",
    deck_allstars = "Arcadia-Allstars",

    -- Kartenrückseite (bis 1.2.7 fest in SR:GetModeList)
    back_auto     = "Automatisch (Fraktion)",
    back_alliance = "Allianz",
    back_horde    = "Horde",
    back_neutral  = "Neutral (Karazhan)",
})

-- ============================================================
-- ENGLISCH (enUS) – Fallback
-- ============================================================
ArcadiaNexus.RegisterLocale("ARCADIAPAIRS", "enUS", {

    -- Difficulty buttons
    diff_easy       = "Easy",
    diff_normal     = "Normal",
    diff_hard       = "Hard",

    -- Timer checkbox
    timer_label     = "Timer",

    -- Buttons
    btn_start       = "Start Game",
    btn_exit        = "Exit",
    btn_new_game    = "New Game",
    btn_new_game_ov = "New Game",

    -- HUD labels
    lbl_moves       = "Moves",
    lbl_pairs       = "Pairs",
    lbl_time        = "Time",
    lbl_best        = "Best score",

    -- Header of the frame
    head_pairs      = "Pairs %d / %d",
    head_mp         = "You %d : %d Opponent",
    head_turn_me    = "Your turn",
    head_turn_opp   = "Opponent's turn",

    hud_streak      = "Streak ×%d",
    hud_win_float   = "All pairs!",
    hud_lose_float  = "Time's up!",
    hud_mp_win_float  = "Victory!",
    hud_mp_loss_float = "Defeat!",
    hud_mp_draw_float = "Draw!",

    -- Hint
    hint_start      = "|cffaaaaaa Choose a difficulty to start.|r",

    -- Overlay: Win
    result_win_title    = "|cffffd700All pairs found!|r",
    result_win_sub      = "|cffaaaaaa Moves:|r |cffffff00%d|r    |cffaaaaaa Pairs:|r |cffffff00%d|r",
    result_win_time     = "\n|cffaaaaaa Time remaining:|r |cffffff00%s|r",

    -- Overlay: Lost
    result_lose_title   = "|cffff4444Time's up!|r",
    result_lose_sub     = "|cffaaaaaa Pairs found:|r |cffffff00%d / %d|r\n|cffaaaaaa Moves:|r |cffffff00%d|r",
    result_mp_win       = "|cffffd700Victory!|r",
    result_mp_loss      = "|cffff4444Defeat!|r",
    result_mp_draw      = "Draw!",
    result_mp_sub       = "Pairs: %d–%d  Moves: %d",

    -- Settings boxes
    box_theme       = "Theme",
    box_sounds      = "Sound",
    box_guide       = "Guide",

    -- Dropdown labels
    label_theme_deck  = "Theme Deck:",
    label_card_back   = "Card Back:",
    label_back_prev   = "|cffaaaaaa Back Preview:|r",
    label_theme_prev  = "|cffaaaaaa Theme Preview:|r",

    -- Sounds
    sound_enabled   = "Sounds enabled",
    sound_flip      = "Card revealed",
    sound_match     = "Pair found",
    sound_mismatch  = "No match",
    sound_win       = "Victory",
    sound_lose      = "Time's up",

    -- Guide
    guide_goal      = "|cffffff00Goal:|r Find all matching pairs.",
    guide_click     = "|cffffff00Left-click:|r Reveal a card. Two revealed cards are checked for a match.",
    guide_match     = "|cffffff00Match:|r Both cards stay visible (dimmed) and are removed from play.",
    guide_miss      = "|cffffff00No match:|r Both cards are shown briefly, then flipped back.",
    guide_timer     = "|cffffff00Timer:|r Optional. When it runs out: game lost. The lower sign shows the time left, or your best score without a timer.",
    guide_hint      = "|cffaaaaaa Difficulty and timer chosen in the game area. Deck & card back set here.|r",
    guide_mp        = "|cffffff00Multiplayer:|r 4×4 duel vs another player. A match keeps your turn. Hidden cards stay secret.",

    -- Audit 2026-11-22 G-50: früher fest im Code
    deck_karazhan = "Karazhan",
    deck_allstars = "Arcadia All-Stars",

    -- Card back (until 1.2.7 hard-coded in SR:GetModeList)
    back_auto     = "Automatic (faction)",
    back_alliance = "Alliance",
    back_horde    = "Horde",
    back_neutral  = "Neutral (Karazhan)",
})

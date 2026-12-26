-- ArcadiaNexus – Games/MrglBash/Language.lua
-- Texte von Mrgl-Bash. Zugriff: ArcadiaNexus.GetLocaleTable("MRGLBASH")

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.RegisterLocale("MRGLBASH", "deDE", {
    diff_easy       = "Leicht",
    diff_normal     = "Normal",
    diff_hard       = "Schwer",
    tip_format      = "%d s Runde · %.2f s sichtbar · bis zu %d Murlocs · %d Punkte",

    btn_start       = "Spiel starten",
    btn_exit        = "Beenden",

    hint_start      = "|cffaaaaaaWähle eine Schwierigkeit und hau die Murlocs zurück in ihre Höhlen!|r",

    lbl_score       = "Punkte",
    lbl_time        = "Zeit",
    lbl_combo       = "Combo",
    lbl_overflow_on = "Overflow an",
    lbl_overflow_off = "Overflow aus",

    countdown_go    = "Mrglglgl!",
    go_title        = "|cffffff00Runde vorbei!|r",
    go_finley       = "|cffffd100Sir Finley erwischt!|r",
    go_max_combo    = "Höchste Combo: ",
    go_variant      = "Variante: ",
    go_pending      = "|cffff9900Wertung steht noch aus – sie wird beim nächsten Start nachgeholt.|r",
    go_dev          = "|cffff9900[DEV] Testrunde – keine Wertung|r",

    combo_text      = "%dx COMBO!",
    fail_text       = "FAIL",
    overflow_text   = "OVERFLOW!",

    -- Bestenliste (6 Varianten, E-MB3)
    lb_mbh_easy        = "Leicht",
    lb_mbh_normal      = "Normal",
    lb_mbh_hard        = "Schwer",
    lb_mbh_easy_calm   = "Leicht – ohne Overflow",
    lb_mbh_normal_calm = "Normal – ohne Overflow",
    lb_mbh_hard_calm   = "Schwer – ohne Overflow",

    -- Settings-Panel
    box_rules       = "Regeln",
    opt_overflow    = "Overflow",
    opt_overflow_hint = "Kurz vor Schluss tauchen mehr Murlocs schneller auf, Timer-Murlocs bleiben weg. "
        .. "Bestwerte werden mit und ohne Overflow getrennt geführt.",
    sound_enabled   = "Soundeffekte aktiv",
    sound_start     = "Murloc-Ruf beim Rundenstart",
    sound_hit       = "Treffer: Murloc",
    sound_timer     = "Treffer: Sanduhr-Murloc",
    sound_bomb      = "Treffer: Bomben-Murloc",
    sound_special   = "Treffer: Captain Cookie und Sir Finley",
    sound_fail      = "FAIL",
    sound_event     = "Auftauchen von Cookie und Finley, Overflow",
    sound_round     = "Countdown und Rundenende",

    guide_goal      = "|cffaaaaaaZiel:|r Triff so viele Murlocs wie möglich, bevor die Zeit abläuft.",
    guide_click     = "|cffaaaaaaKlicken:|r Daneben oder in eine leere Höhle = FAIL, die Combo ist weg. Klicks neben die Höhlen zählen nicht.",
    guide_combo     = "|cffaaaaaaCombo:|r Ab 3 Treffern in Folge x1,25, ab 5 x1,5, ab 8 x1,75, ab 12 x2.",
    guide_timer     = "|cffaaaaaaSanduhr-Murloc:|r bringt Zeit (höchstens 8 s je Runde).",
    guide_bomb      = "|cffff4444Bomben-Murloc:|r kostet Punkte und Zeit und setzt die Combo zurück.",
    guide_feint     = "|cffaaaaaaFinte:|r nur der Kopf schaut kurz heraus. Wer ihn trifft, bekommt das 1,5-Fache.",
    guide_cookie    = "|cffaaaaaaCaptain Cookie:|r kommt einmal je Runde und bringt das 5-Fache.",
    guide_finley    = "|cffffd100Sir Finley Mrrgglton:|r selten und golden umrandet. Ein Treffer beendet die Runde, die Punkte bleiben.",
    guide_overflow  = "|cffaaaaaaOverflow:|r in den letzten Sekunden schneller und dichter (abschaltbar).",
})

ArcadiaNexus.RegisterLocale("MRGLBASH", "enUS", {
    diff_easy       = "Easy",
    diff_normal     = "Normal",
    diff_hard       = "Hard",
    tip_format      = "%d s round · %.2f s visible · up to %d murlocs · %d points",

    btn_start       = "Start Game",
    btn_exit        = "Exit",

    hint_start      = "|cffaaaaaaChoose a difficulty and bash the murlocs back into their caves!|r",

    lbl_score       = "Score",
    lbl_time        = "Time",
    lbl_combo       = "Combo",
    lbl_overflow_on = "Overflow on",
    lbl_overflow_off = "Overflow off",

    countdown_go    = "Mrglglgl!",
    go_title        = "|cffffff00Round over!|r",
    go_finley       = "|cffffd100Caught Sir Finley!|r",
    go_max_combo    = "Best combo: ",
    go_variant      = "Variant: ",
    go_pending      = "|cffff9900Scoring is still pending – it will be retried on the next start.|r",
    go_dev          = "|cffff9900[DEV] Test round – not scored|r",

    combo_text      = "%dx COMBO!",
    fail_text       = "FAIL",
    overflow_text   = "OVERFLOW!",

    lb_mbh_easy        = "Easy",
    lb_mbh_normal      = "Normal",
    lb_mbh_hard        = "Hard",
    lb_mbh_easy_calm   = "Easy – no overflow",
    lb_mbh_normal_calm = "Normal – no overflow",
    lb_mbh_hard_calm   = "Hard – no overflow",

    box_rules       = "Rules",
    opt_overflow    = "Overflow",
    opt_overflow_hint = "Near the end, more murlocs appear faster and timer murlocs stay away. "
        .. "Best scores are kept separately with and without overflow.",
    sound_enabled   = "Sound effects active",
    sound_start     = "Murloc call at round start",
    sound_hit       = "Hit: murloc",
    sound_timer     = "Hit: hourglass murloc",
    sound_bomb      = "Hit: bomb murloc",
    sound_special   = "Hit: Captain Cookie and Sir Finley",
    sound_fail      = "FAIL",
    sound_event     = "Cookie and Finley appearing, Overflow",
    sound_round     = "Countdown and round end",

    guide_goal      = "|cffaaaaaaGoal:|r Hit as many murlocs as you can before time runs out.",
    guide_click     = "|cffaaaaaaClicking:|r A miss or an empty cave is a FAIL and breaks your combo. Clicks outside the caves don't count.",
    guide_combo     = "|cffaaaaaaCombo:|r From 3 hits in a row x1.25, from 5 x1.5, from 8 x1.75, from 12 x2.",
    guide_timer     = "|cffaaaaaaHourglass murloc:|r adds time (at most 8 s per round).",
    guide_bomb      = "|cffff4444Bomb murloc:|r costs points and time and resets your combo.",
    guide_feint     = "|cffaaaaaaFeint:|r only the head peeks out briefly. Hitting it pays 1.5 times.",
    guide_cookie    = "|cffaaaaaaCaptain Cookie:|r appears once per round and pays 5 times.",
    guide_finley    = "|cffffd100Sir Finley Mrrgglton:|r rare, with a golden glow. Hitting him ends the round; your points stay.",
    guide_overflow  = "|cffaaaaaaOverflow:|r faster and busier in the last seconds (can be turned off).",
})

-- Games/ReactionStrike/Language.lua

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("REACTIONSTRIKE", "deDE", {

    diff_easy          = "Einfach",
    diff_normal        = "Normal",
    diff_hard          = "Schwer",

    lbl_besttime       = "Bestzeit",
    lbl_lasttime       = "Letzter Versuch",
    lbl_score          = "Punkte",
    lbl_ms             = "ms",

    state_waiting      = "Warten – erst beim SIGNAL reagieren!",
    state_signal       = "SIGNAL – jetzt reagieren!",
    state_fakeout_hint = "TÄUSCHUNG – nicht reagieren!",
    result_pending    = "Ergebnis noch nicht verbucht",
    state_idle         = "Schwierigkeit wählen und starten",

    result_great       = "Ausgezeichnet!",   -- < 200ms
    result_good        = "Gut!",             -- < 350ms
    result_ok          = "Geht so.",         -- < 500ms
    result_slow        = "Gültiger Treffer", -- kein Zeitlimit

    penalty_early      = "Zu früh!",
    penalty_fakeout    = "Reingefallen!",
    penalty_wait       = "Warte",
    decimal_sep        = ",",

    btn_start          = "Spiel starten",
    btn_retry          = "Nochmal",
    btn_exit           = "Beenden",

    fakeout_survived   = "Nicht getäuscht!",

    guide_1            = "Warte auf den arkanen Stern und den Text SIGNAL.",
    guide_2            = "Klick irgendwo auf dem Platz oder Leertaste reagieren gleichberechtigt.",
    guide_3            = "Flammenschädel und TÄUSCHUNG: Nicht reagieren. Beide Signale haben denselben Ton.",
    guide_4            = "Klick vor dem Signal = Fehlstart und Strafe.",
    guide_5            = "Normal/Schwer bewegen sich Stern und Schädel nur zur Darstellung. Gültige Treffer haben kein Zeitlimit; Top 3 und Bestzeit verwenden aufgerundete echte Millisekunden. Beenden verwirft offene Versuche, ohne Saves.",

    box_sounds         = "Sound",
    box_guide          = "Anleitung",
    sound_enabled      = "Sound aktiviert",
    sound_signal       = "Stern oder Schädel erscheint",
    sound_strike       = "Treffer",
    sound_penalty      = "Fehlstart / Fakeout",
    sound_result       = "Ergebnis",

})

ArcadiaNexus.RegisterLocale("REACTIONSTRIKE", "enUS", {

    diff_easy          = "Easy",
    diff_normal        = "Normal",
    diff_hard          = "Hard",

    lbl_besttime       = "Best Time",
    lbl_lasttime       = "Last Attempt",
    lbl_score          = "Score",
    lbl_ms             = "ms",

    state_waiting      = "Wait – react only to SIGNAL!",
    state_signal       = "SIGNAL – react now!",
    state_fakeout_hint = "FAKE – do not react!",
    result_pending    = "Result not recorded yet",
    state_idle         = "Choose difficulty and start",

    result_great       = "Excellent!",
    result_good        = "Good!",
    result_ok          = "Average.",
    result_slow        = "Valid strike",

    penalty_early      = "Too early!",
    penalty_fakeout    = "Fooled!",
    penalty_wait       = "Wait",
    decimal_sep        = ".",

    btn_start          = "Start Game",
    btn_retry          = "Retry",
    btn_exit           = "Exit",

    fakeout_survived   = "Not fooled!",

    guide_1            = "Wait for the arcane star and the SIGNAL text.",
    guide_2            = "Click anywhere on the dueling ground or press Space; both inputs are equivalent.",
    guide_3            = "Flaming skull and FAKE: Do not react. Both signals use the same sound.",
    guide_4            = "Click before signal = false start penalty.",
    guide_5            = "On Normal/Hard the movement of star and skull is visual only. Valid strikes have no time limit; Top 3 and best time use rounded-up measured milliseconds. Leaving discards open attempts, with no saves.",

    box_sounds         = "Sound",
    box_guide          = "Guide",
    sound_enabled      = "Sound enabled",
    sound_signal       = "Star or skull appears",
    sound_strike       = "Strike",
    sound_penalty      = "False start / Fakeout",
    sound_result       = "Result",

})

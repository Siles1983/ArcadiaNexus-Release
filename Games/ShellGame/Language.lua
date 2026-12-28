-- ============================================================
--  ShellGame – Language.lua
--  Lokalisierung: deDE / enUS
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.RegisterLocale("SHELLGAME", "deDE", {
    lbl_capital         = "Kapital",
    lbl_bet             = "Einsatz",
    box_theme           = "Theme",
    box_sounds          = "Sound",
    box_guide           = "Anleitung",

    btn_new_round       = "Neue Runde",
    btn_exit            = "Beenden",
    btn_start           = "Spiel starten",
    btn_continue        = "Weiter spielen",
    btn_stop            = "Spiel beenden",

    diff_easy           = "Einfach",
    diff_normal         = "Normal",
    diff_hard           = "Schwer",

    -- Theme-Gruppen
    theme_group_alliance = "Allianz",
    theme_group_horde    = "Horde",
    theme_group_neutral  = "Neutral",

    -- Ball-Optionen
    ball_random          = "Zufällig",
    ball_blue            = "Blaue Kugel",
    ball_green           = "Grüne Kugel",
    ball_red             = "Rote Kugel",
    ball_violett         = "Violette Kugel",
    ball_yellow          = "Gelbe Kugel",

    -- Theme-Zufallsoption
    theme_random         = "Zufällig",

    state_account       = "Konto %s · Kapital %s",
    state_account_new   = "Neues Konto %s · Kapital %s",
    btn_bet_last        = "Letzter Einsatz",
    btn_bet_half        = "Hälfte",
    btn_bet_max         = "Maximum",
    lbl_limit           = "Tischlimit",
    lbl_streak          = "Serie %d",
    box_bet             = "Einsatz",
    opt_repeat_bet      = "Letzten Einsatz gleich wieder setzen",
    opt_repeat_bet_hint = "Der Einsatz liegt zu Beginn jeder Runde schon auf dem Tisch. Los geht es erst mit „Neue Runde“.",
    state_betting       = "Einsatz setzen",
    state_reveal        = "Merke dir den Becher!",
    state_shuffle       = "Folge der Kugel...",
    state_guessing      = "Wo ist die Kugel?",
    state_gameover      = "Bankrott!",

    result_win          = "Richtig! +{0} Gold",
    result_lose         = "Falsch! -{0} Gold",

    sound_enabled       = "Sound aktiv",
    sound_reveal        = "Kugel zeigen",
    sound_shuffle       = "Mischen",
    sound_lift          = "Becher anheben",
    sound_win           = "Gewonnen",
    sound_lose          = "Verloren",
    sound_bankrupt      = "Bankrott",

    guide_1             = "Merke dir unter welchem Becher die Kugel liegt.",
    guide_2             = "Verfolge die Kugel während die Becher gemischt werden.",
    guide_3             = "Klicke auf den Becher unter dem du die Kugel vermutest.",
    guide_4             = "Schwer: Fake-Moves täuschen dich — Vorsicht!",
    guide_5             = "Unter 25 Kapital: Bankrott. Jede Schwierigkeit hat ein eigenes Konto mit eigenem Kapital. Beenden/Hide während einer gestarteten Runde verliert den bereits gesetzten Einsatz und zählt einmal als Niederlage; Fortsetzen wiederholt keine Mischsequenz.",
    guide_6             = "Das Tischlimit liegt bei einem Viertel deines Kapitals, mindestens 25. „Hälfte“ setzt die Hälfte davon, „Maximum“ alles.",
    guide_7             = "Mit jedem Sieg in Folge mischen die Goblins etwas schneller und öfter, bis zum sechsten. Nach einer Niederlage geht es wieder normal los.",
    guide_info_1        = "Einfach / Normal: 3 Becher  |  Schwer: 4 Becher",
    guide_info_2        = "Nettogewinn: Einsatz × 0,6 / 1 / 1,5 (Einfach / Normal / Schwer), zusätzlich Einsatz zurück. Halbchips werden exakt abgerechnet.",
    lbl_return="Auszahlung", lbl_net="Nettogewinn", profit_factor="Gewinn: Einsatz × %g + Einsatz zurück",
    confirm_exit="Runde abbrechen?", confirm_exit_body="Der gesetzte Einsatz geht verloren. Diese Runde zählt als Niederlage; danach wird die Kapitalpartie gespeichert.",
    btn_cancel="Abbrechen", btn_retry="Erneut buchen", result_pending="Ergebnisbuchung ausstehend",
    result_aborted="Runde abgebrochen",
    cup_slot="Becher %d", chosen_correct="Gewählt: %d · Richtig: %d",
})

ArcadiaNexus.RegisterLocale("SHELLGAME", "enUS", {
    lbl_capital         = "Capital",
    lbl_bet             = "Bet",
    box_theme           = "Theme",
    box_sounds          = "Sound",
    box_guide           = "Guide",

    btn_new_round       = "New Round",
    btn_exit            = "Exit",
    btn_start           = "Start Game",
    btn_continue        = "Keep Playing",
    btn_stop            = "End Game",

    diff_easy           = "Easy",
    diff_normal         = "Normal",
    diff_hard           = "Hard",

    theme_group_alliance = "Alliance",
    theme_group_horde    = "Horde",
    theme_group_neutral  = "Neutral",

    ball_random          = "Random",
    ball_blue            = "Blue Ball",
    ball_green           = "Green Ball",
    ball_red             = "Red Ball",
    ball_violett         = "Violet Ball",
    ball_yellow          = "Yellow Ball",

    theme_random         = "Random",

    state_account       = "%s account · Capital %s",
    state_account_new   = "New %s account · Capital %s",
    btn_bet_last        = "Last bet",
    btn_bet_half        = "Half",
    btn_bet_max         = "Maximum",
    lbl_limit           = "Table limit",
    lbl_streak          = "Streak %d",
    box_bet             = "Bet",
    opt_repeat_bet      = "Place the last bet again",
    opt_repeat_bet_hint = "Your bet is already on the table when a round begins. Nothing starts until you press “New Round”.",
    state_betting       = "Place your bet",
    state_reveal        = "Remember the cup!",
    state_shuffle       = "Follow the ball...",
    state_guessing      = "Where is the ball?",
    state_gameover      = "Bankrupt!",

    result_win          = "Correct! +{0} Gold",
    result_lose         = "Wrong! -{0} Gold",

    sound_enabled       = "Sound enabled",
    sound_reveal        = "Reveal ball",
    sound_shuffle       = "Shuffle",
    sound_lift          = "Lift cup",
    sound_win           = "Win",
    sound_lose          = "Lose",
    sound_bankrupt      = "Bankrupt",

    guide_1             = "Remember which cup hides the ball.",
    guide_2             = "Track the ball while the cups are shuffled.",
    guide_3             = "Click the cup you think hides the ball.",
    guide_4             = "Hard: Fake moves will deceive you — watch out!",
    guide_5             = "Below 25 capital: bankrupt. Every difficulty has its own account with its own capital. Ending/hiding a started round loses its existing stake and counts once as a loss; resume never replays a shuffle.",
    guide_6             = "The table limit is a quarter of your capital, at least 25. “Half” bets half of it, “Maximum” all of it.",
    guide_7             = "With every win in a row the goblins shuffle a little faster and more often, up to the sixth. After a loss they start over at normal speed.",
    guide_info_1        = "Easy / Normal: 3 cups  |  Hard: 4 cups",
    guide_info_2        = "Net profit: stake × 0.6 / 1 / 1.5 (Easy / Normal / Hard), plus stake returned. Half chips are settled exactly.",
    lbl_return="Return", lbl_net="Net profit", profit_factor="Profit: stake × %g + stake returned",
    confirm_exit="Abort round?", confirm_exit_body="Your stake will be lost. This round counts as a loss, then the capital game is saved.",
    btn_cancel="Cancel", btn_retry="Retry booking", result_pending="Result booking pending",
    result_aborted="Round aborted",
    cup_slot="Cup %d", chosen_correct="Chosen: %d · Correct: %d",
})

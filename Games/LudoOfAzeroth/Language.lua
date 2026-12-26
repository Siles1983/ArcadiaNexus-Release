--[[
    Ludo of Azeroth – Language.lua
    Zugriff: local L = ArcadiaNexus.GetLocaleTable("LOA")
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("LOA", "deDE", {
    capture_arrived="Gegner zurück in der Basis",
    btn_back = "Zurück",
    slot_info = "%d KI · %d/4 im Ziel",
    status_rolling = "Würfel läuft …",
    status_moving = "Figur unterwegs …",
    status_pending = "Zugwechsel …",
    sign_you = "Du",
    sign_ai = "KI",
    attempts_line = "Versuch %d/%d",
    sixes_line = "Sechser %d/3",
    target_capture = "Ziel: Gegner schlagen",
    target_move = "Ziel: markiertes Feld",
    bad_save_title = "Spielstand nicht ladbar",
    bad_save_body = "Ungültige oder bereits beendete Partie. Der gespeicherte Stand bleibt erhalten.",

    btn_exit        = "Beenden",
    btn_new_game    = "Neues Spiel",
    btn_new_game_ov = "Neues Spiel",


    status_roll     = "|cff00ff00Dein Zug – Würfeln!|r",
    status_pick     = "|cffffff00Figur wählen|r",
    status_ai_think = "|cffaaaaaa KI denkt...|r",
    status_no_move  = "|cffff8800Kein Zug möglich!|r",
    status_reroll   = "|cffff8800Keine 6 – nochmal würfeln (%d/%d)|r",

    result_win_title  = "|cffffd700Sieg! Für den Ruhm Azeroths!|r",
    result_win_sub    = "|cff00ff00Du hast alle Figuren ins Ziel gebracht!|r",
    result_loss_title = "|cffff4444Niederlage!|r",
    result_loss_sub   = "|cffaaaaaa Die KI hat alle Figuren ins Ziel gebracht.|r",

    box_sounds      = "Sound",
    box_guide       = "Anleitung",

    faction_stormwind    = "Stormwind",
    faction_orgrimmar    = "Orgrimmar",
    faction_thunder_bluff = "Thunder Bluff",
    faction_ironforge    = "Ironforge",

    btn_start       = "Spiel starten",

    players_1       = "Du + 1 KI",
    players_2       = "Du + 2 KI",
    players_3       = "Du + 3 KI",


    sound_enabled   = "Sounds aktiviert",
    sound_roll      = "Würfeln",
    sound_move      = "Figur ziehen",
    sound_capture   = "Schlagen",
    sound_home      = "Einlaufen",
    sound_win       = "Sieg",

    guide_goal      = "|cffffff00Ziel:|r Bringe alle 4 Figuren ins Ziel.",
    guide_dice      = "|cffffff00Würfeln:|r Klicke auf den Holzwürfel, sobald er leuchtet.",
    guide_six       = "|cffffff00Würfeln:|r Keine Figur auf dem Feld: bis zu 3 Würfe, bis eine 6 fällt. Sonst nur 1 Wurf. Eine 6: nochmals würfeln.",
    guide_move      = "|cffffff00Figur ziehen:|r Ziehbare Figuren tragen einen goldenen Ring. Fährst du darüber, zeigt ein Pfeil das Zielfeld; rot und gezackt heißt: Dort schlägst du einen Gegner.",
    guide_capture   = "|cffffff00Schlagen:|r Landest du auf einer gegnerischen Figur, muss sie zurück ins Haus (auch das Startfeld). Eigene Figuren werden nie geschlagen und dürfen sich stapeln.",
    guide_safe      = "|cffffff00Stapeln:|r Mehrere Figuren derselben Farbe dürfen auf einem Feld stehen. Sie rücken dort zusammen und lassen sich einzeln anklicken.",
    guide_home = "Ziel: Exakte Zahl bis Feld 44, kein belegtes eigenes Zielfeld als Landepunkt. Überspringen ist erlaubt. Vier Figuren auf den vier Zielfeldern gewinnen; der erste KI-Sieg beendet deine Partie.",
    guide_ai        = "|cffffff00KI:|r Schlägt bevorzugt, sonst vorderste Figur.",
    guide_hint = "Reihenfolge Rot > Gelb > Grün > Blau; die erste vorhandene Farbe beginnt. Drei vollständige Slots speichern Wurf, Bewegung und Zugwechsel mit Restzeit. Fraktion und KI-Anzahl bleiben während der Partie fest.",

})

ArcadiaNexus.RegisterLocale("LOA", "enUS", {
    capture_arrived="Opponent returned to base",
    btn_back = "Back",
    slot_info = "%d AI · %d/4 home",
    status_rolling = "Dice rolling …",
    status_moving = "Piece moving …",
    status_pending = "Changing turn …",
    sign_you = "You",
    sign_ai = "AI",
    attempts_line = "Attempt %d/%d",
    sixes_line = "Sixes %d/3",
    target_capture = "Destination: capture opponent",
    target_move = "Destination: highlighted square",
    bad_save_title = "Cannot load save",
    bad_save_body = "Invalid or already completed game. The stored save is preserved.",

    btn_exit        = "Exit",
    btn_new_game    = "New Game",
    btn_new_game_ov = "New Game",


    status_roll     = "|cff00ff00Your turn – Roll!|r",
    status_pick     = "|cffffff00Choose a piece|r",
    status_ai_think = "|cffaaaaaa AI thinking...|r",
    status_no_move  = "|cffff8800No move possible!|r",
    status_reroll   = "|cffff8800No 6 – roll again (%d/%d)|r",

    result_win_title  = "|cffffd700Victory! For the glory of Azeroth!|r",
    result_win_sub    = "|cff00ff00You moved all pieces to the goal!|r",
    result_loss_title = "|cffff4444Defeat!|r",
    result_loss_sub   = "|cffaaaaaa The AI moved all pieces to the goal.|r",

    box_sounds      = "Sound",
    box_guide       = "Guide",

    faction_stormwind     = "Stormwind",
    faction_orgrimmar     = "Orgrimmar",
    faction_thunder_bluff = "Thunder Bluff",
    faction_ironforge     = "Ironforge",

    btn_start       = "Start Game",

    players_1       = "You + 1 AI",
    players_2       = "You + 2 AI",
    players_3       = "You + 3 AI",


    sound_enabled   = "Sounds enabled",
    sound_roll      = "Roll dice",
    sound_move      = "Move piece",
    sound_capture   = "Capture",
    sound_home      = "Reach home",
    sound_win       = "Victory",

    guide_goal      = "|cffffff00Goal:|r Move all 4 pieces to the goal.",
    guide_dice      = "|cffffff00Dice:|r Click the wooden die when it glows.",
    guide_six       = "|cffffff00Rolling:|r No piece on the board: up to 3 rolls until a 6. Otherwise only 1 roll. A 6: roll again.",
    guide_move      = "|cffffff00Move:|r Movable pieces wear a golden ring. Hover one and an arrow marks its destination; a red jagged arrow means you capture an opponent there.",
    guide_capture   = "|cffffff00Capture:|r Landing on an opponent sends them back to base (including the start square). Your own pieces are never captured and may stack.",
    guide_safe      = "|cffffff00Stacking:|r Several pieces of the same color may share a square. They move closer together and can still be clicked one by one.",
    guide_home = "Home: exact number up to square 44, no landing on an occupied own home square. Jumping over is allowed. Four pieces on the four home squares win; the first AI win ends your game.",
    guide_ai        = "|cffffff00AI:|r Prefers captures, else leading piece.",
    guide_hint = "Order Red > Yellow > Green > Blue; the first participating color starts. Three complete slots retain dice, movement and turn transitions with remaining time. Faction and AI count stay fixed during the game.",

})

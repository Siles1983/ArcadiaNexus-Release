--[[
    Gaming Hub
    Games/Chess/Language.lua
    Version: 1.0.0

    Alle lokalisierbaren Strings für Azeroth Gambit.
    Zugriff: local L = ArcadiaNexus.GetLocaleTable("CHESS")
]]

-- ============================================================
-- DEUTSCH (deDE)
-- ============================================================
local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterLocale("CHESS", "deDE", {

    -- Figurennamen (Renderer: Tooltip, SettingsPanel)
    piece_king      = "König",
    piece_queen     = "Dame",
    piece_rook      = "Turm",
    piece_knight    = "Springer",
    piece_pawn      = "Bauer",

    -- Schwierigkeits-Buttons (Renderer)
    diff_easy       = "Einfach",
    diff_normal     = "Normal",
    diff_hard       = "Schwer",

    -- Buttons (Renderer)
    btn_exit        = "Beenden",
    btn_new_game    = "Neues Spiel",
    btn_start       = "Spiel starten",

    -- Spielstand (Slot-Menü, Roadmap 1.25)
    menu_title      = "Azeroth Gambit",
    slot_info       = "Zug %d · %s",
    slot_turn_ai    = "KI am Zug",
    slot_invalid    = "Ungültiger Spielstand",

    -- Schild und Kopfzeile (Renderer)
    status_move          = "Zug %d",
    status_your_turn     = "Du bist am Zug",
    status_ai_turn       = "Der Feldherr denkt …",
    status_check         = "|cffff6a4aSchach!|r Du bist am Zug",
    status_checkmate     = "|cffff6a4aSchachmatt!|r",
    status_stalemate     = "Patt",
    status_material      = "Remis",
    status_resigned      = "Die Partie ist aufgegeben",
    status_versus        = "Gegen %s: Du bist am Zug",
    status_opponent_turn = "%s ist am Zug",
    opponent             = "Dein Gegner",
    hint_start           = "Schwierigkeit wählen und starten",

    -- Game Over Overlay (Renderer)
    result_win      = "|cffffd700Sieg!|r",
    result_win_sub  = "Der dunkle König fällt!\nZüge: ",
    result_loss     = "Niederlage!",
    result_loss_sub = "Dein König ist gefallen.\nZüge: ",
    result_draw     = "|cffaaaaaa Patt!|r",
    result_draw_sub = "Unentschieden – kein legaler Zug möglich.",
    result_material     = "|cffaaaaaaRemis!|r",
    result_material_sub = "Unentschieden – mit diesen Figuren ist kein Matt mehr möglich.",
    result_repetition_sub = "Dreimal dieselbe Stellung.",
    result_fifty_sub    = "50 Züge ohne Schlagen und Bauernzug.",
    result_mp_win      = "|cffffd700Sieg!|r",
    result_mp_win_sub  = "Schachmatt – dein Gegner ist besiegt.\nZüge: ",
    result_mp_win_resign = "Dein Gegner hat aufgegeben.\nZüge: ",
    result_mp_loss     = "Niederlage!",
    result_mp_loss_sub = "Schachmatt – dein König ist gefallen.\nZüge: ",
    result_mp_loss_resign = "Du hast aufgegeben.\nZüge: ",

    -- Settings-Panel: Box-Titel
    box_legend      = "Figuren-Übersicht",
    box_sounds      = "Sound",
    box_guide       = "Anleitung",
    box_ki          = "KI",

    -- Settings-Panel: Figuren-Beschreibungen
    piece_king_desc   = "1 Feld in alle Richtungen.\nMuss geschützt werden.",
    piece_queen_desc  = "Beliebig weit: gerade + diagonal.\nMächtigste Figur.",
    piece_rook_desc   = "Beliebig weit: nur gerade\n(horizontal / vertikal).",
    piece_knight_desc = "L-Form: 2+1 Felder. Einzige\nFigur die überspringen kann.",
    piece_pawn_desc   = "1 Feld vorwärts. Schlägt\nnur diagonal. Wird zur Dame (letzte Reihe).",

    -- Settings-Panel: KI-Info
    info_classic_title = "|cffffd700Classic:|r",
    info_classic_text  = "Zufällige Züge.",
    info_classic_text2 = "Gut zum Kennenlernen.",
    info_pro_title     = "|cffffd700Pro:|r",
    info_pro_text1     = "Greedy – schlägt immer",
    info_pro_text2     = "wenn möglich, meidet Fallen.",
    info_insane_title  = "|cffffd700Insane:|r",
    info_insane_text1  = "Minimax (Tiefe 3) mit",
    info_insane_text2  = "Alpha-Beta. Denkt 3 Züge voraus.",
    info_diff_hint     = "|cffaaaaaa Schwierigkeit direkt im Spielfeld\nwählbar.|r",

    -- Settings-Panel: Sound
    sound_enabled        = "Sounds aktiviert",
    sound_capture_enemy  = "Gegner-Figur schlagen",
    sound_capture_own    = "Spieler-Figur schlagen",
    sound_win            = "Spiel gewonnen",
    sound_loss           = "Spiel verloren",

    -- Settings-Panel: Anleitung
    guide_1 = "Du führst das helle Heer (unten). Der Feldherr führt das dunkle Heer (oben).",
    guide_2 = "Klicke eine eigene Figur an, danach ein Feld mit Messingknopf zum Ziehen.",
    guide_3 = "Schlagen: ziehe auf eine gegnerische Figur mit roten Ecken.",
    guide_4 = "Schachmatt gewinnt. Patt endet unentschieden, ebenso wenn nur noch die Könige und höchstens ein Springer übrig sind. Auch dreimal dieselbe Stellung oder 50 Züge ohne Schlagen und Bauernzug sind Remis.",
    guide_5 = "Im Mehrspieler-Tab spielst du gegen einen Menschen: Sitz 1 führt das helle Heer und beginnt, Sitz 2 das dunkle. Dein Heer steht immer unten. Keine KI.",

})

-- ============================================================
-- ENGLISCH (enUS) – Fallback
-- ============================================================
ArcadiaNexus.RegisterLocale("CHESS", "enUS", {

    -- Piece names
    piece_king      = "King",
    piece_queen     = "Queen",
    piece_rook      = "Rook",
    piece_knight    = "Knight",
    piece_pawn      = "Pawn",

    -- Difficulty buttons
    diff_easy       = "Easy",
    diff_normal     = "Normal",
    diff_hard       = "Hard",

    -- Buttons
    btn_exit        = "Exit",
    btn_new_game    = "New Game",
    btn_start       = "Start Game",

    -- Save slot (slot menu, roadmap 1.25)
    menu_title      = "Azeroth Gambit",
    slot_info       = "Move %d · %s",
    slot_turn_ai    = "AI to move",
    slot_invalid    = "Invalid save",

    -- Sign and header (Renderer)
    status_move          = "Move %d",
    status_your_turn     = "Your move",
    status_ai_turn       = "The general is thinking …",
    status_check         = "|cffff6a4aCheck!|r Your move",
    status_checkmate     = "|cffff6a4aCheckmate!|r",
    status_stalemate     = "Stalemate",
    status_material      = "Draw",
    status_resigned      = "The game was resigned",
    status_versus        = "Against %s: your move",
    status_opponent_turn = "%s to move",
    opponent             = "Your opponent",
    hint_start           = "Choose a difficulty and start",

    -- Game Over
    result_win      = "|cffffd700Victory!|r",
    result_win_sub  = "The dark king falls!\nMoves: ",
    result_loss     = "Defeat!",
    result_loss_sub = "Your king has fallen.\nMoves: ",
    result_draw     = "|cffaaaaaa Draw!|r",
    result_draw_sub = "Stalemate – no legal move possible.",
    result_material     = "|cffaaaaaaDraw!|r",
    result_material_sub = "Neither side has enough pieces left for checkmate.",
    result_repetition_sub = "The same position occurred three times.",
    result_fifty_sub    = "50 moves without a capture or pawn move.",
    result_mp_win      = "|cffffd700Victory!|r",
    result_mp_win_sub  = "Checkmate – your opponent is defeated.\nMoves: ",
    result_mp_win_resign = "Your opponent resigned.\nMoves: ",
    result_mp_loss     = "Defeat!",
    result_mp_loss_sub = "Checkmate – your king has fallen.\nMoves: ",
    result_mp_loss_resign = "You resigned.\nMoves: ",

    -- Settings boxes
    box_legend      = "Piece Overview",
    box_sounds      = "Sound",
    box_guide       = "Guide",
    box_ki          = "AI",

    -- Piece descriptions
    piece_king_desc   = "1 square in any direction.\nMust be protected.",
    piece_queen_desc  = "Any distance: straight + diagonal.\nMost powerful piece.",
    piece_rook_desc   = "Any distance: straight only\n(horizontal / vertical).",
    piece_knight_desc = "L-shape: 2+1 squares. Only\npiece that can jump over others.",
    piece_pawn_desc   = "1 square forward. Captures\ndiagonally only. Becomes Queen (last rank).",

    -- AI info
    info_classic_title = "|cffffd700Classic:|r",
    info_classic_text  = "Random moves.",
    info_classic_text2 = "Good for learning the game.",
    info_pro_title     = "|cffffd700Pro:|r",
    info_pro_text1     = "Greedy – always captures",
    info_pro_text2     = "when possible, avoids traps.",
    info_insane_title  = "|cffffd700Insane:|r",
    info_insane_text1  = "Minimax (depth 3) with",
    info_insane_text2  = "Alpha-Beta. Looks 3 moves ahead.",
    info_diff_hint     = "|cffaaaaaa Difficulty chosen directly in the game area.|r",

    -- Sound
    sound_enabled        = "Sounds enabled",
    sound_capture_enemy  = "Capture enemy piece",
    sound_capture_own    = "Your piece captured",
    sound_win            = "Game won",
    sound_loss           = "Game lost",

    -- Guide
    guide_1 = "You lead the light army (bottom). The general leads the dark army (top).",
    guide_2 = "Click one of your pieces, then a square with a brass knob to move.",
    guide_3 = "Captures: move onto an enemy piece with red corners.",
    guide_4 = "Checkmate wins. Stalemate is a draw, and so is a board with only the kings and at most one knight left. The same position three times or 50 moves without a capture or pawn move is a draw as well.",
    guide_5 = "On the Multiplayer tab you face another player: seat 1 leads the light army and moves first, seat 2 leads the dark one. Your army is always at the bottom. No AI.",

})

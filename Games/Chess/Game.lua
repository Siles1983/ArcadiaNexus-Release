--[[
    Gaming Hub
    Games/Chess/Game.lua
    Version: 1.0.0

    Phasen:
      "PLAYING"   – Spiel läuft
      "CHECKMATE" – Schachmatt
      "STALEMATE" – Patt
      "MATERIAL"  – Remis, kein Matt mehr möglich
      "REPETITION" – Remis, dreimal dieselbe Stellung
      "FIFTY"     – Remis, 50 Züge je Seite ohne Schlagen und Bauernzug
      "RESIGNED"  – Spieler hat aufgegeben

    Spieler = weiß (helles Heer), zieht zuerst
    KI      = schwarz (dunkles Heer)

    API:
      Game:Init(config)
      Game:SelectPiece(r, c)    → "selected" | "deselected" | "invalid"
      Game:MoveSelected(r, c)   → "moved" | "captured" | "invalid" | "check" | "checkmate" | "stalemate" | "material"
                                  | "repetition" | "fifty"
      Game:Resign()
      Game:GetBoardState()
]]

local ArcadiaNexus = _G.ArcadiaNexus

local ChessGame = {}
ChessGame.__index = ChessGame
ArcadiaNexus.Chess_Game = ChessGame

function ChessGame:New()
    return setmetatable({}, self)
end

-- ============================================================
-- Init
-- ============================================================

function ChessGame:Init(config)
    self.config      = config or {}
    self.logic       = ArcadiaNexus.Chess_Logic
    self.ai          = ArcadiaNexus.Chess_AI
    self.difficulty  = self.config.difficulty or "easy"

    self.board       = self.logic:NewBoard()
    self.turn        = "white"   -- Weiß beginnt
    self.phase       = "PLAYING"
    self.result      = nil       -- "white_wins" | "black_wins" | "stalemate" | "material" | "repetition" | "fifty"

    self.selected    = nil       -- { r, c } aktuell ausgewählte Figur
    self.legalMoves  = {}        -- Züge für ausgewählte Figur
    self.lastMove    = nil       -- { fromR, fromC, toR, toC } letzter Zug
    self.inCheck     = false     -- steht Weiß gerade im Schach?
    self.moveCount   = 0
    self.capturedByWhite = {}    -- geschlagene schwarze Figuren
    self.capturedByBlack = {}    -- geschlagene weiße Figuren
    self.trail       = self.logic.ValidTrail(nil, self.board, self.turn) -- Stellungen seit dem letzten Schlagen oder Bauernzug
end

--- Nach Matt, totem Material und Patt: Remis durch Wiederholung oder 50 Züge?
function ChessGame:_DrawByTrail(reason)
    if not reason then return nil end
    self.phase, self.result = string.upper(reason), reason
    return reason
end

-- ============================================================
-- SelectPiece – Spieler klickt eine Figur an
-- ============================================================

function ChessGame:SelectPiece(r, c)
    if self.phase ~= "PLAYING" or self.turn ~= "white" then
        return "invalid"
    end

    local piece = self.logic:GetPieceAt(self.board, r, c)

    -- Klick auf eigene Figur
    if piece and piece.color == "white" then
        if self.selected and self.selected.r == r and self.selected.c == c then
            -- Dieselbe Figur nochmal → Auswahl aufheben
            self.selected   = nil
            self.legalMoves = {}
            return "deselected"
        end
        self.selected   = { r = r, c = c }
        self.legalMoves = self.logic:GetLegalMoves(self.board, r, c)
        return "selected"
    end

    -- Klick auf leeres Feld oder Gegner ohne Auswahl
    return "invalid"
end

-- ============================================================
-- MoveSelected – Spieler zieht auf Zielfeld
-- ============================================================

function ChessGame:MoveSelected(r, c)
    if self.phase ~= "PLAYING" or self.turn ~= "white" then return "invalid" end
    if not self.selected then return "invalid" end

    -- Ist (r,c) ein legaler Zug?
    local move = nil
    for _, m in ipairs(self.legalMoves) do
        if m.toR == r and m.toC == c then
            move = m; break
        end
    end

    if not move then
        -- Klick auf eigene andere Figur → neu auswählen
        local piece = self.logic:GetPieceAt(self.board, r, c)
        if piece and piece.color == "white" then
            self.selected   = { r = r, c = c }
            self.legalMoves = self.logic:GetLegalMoves(self.board, r, c)
            return "selected"
        end
        self.selected   = nil
        self.legalMoves = {}
        return "invalid"
    end

    -- Zug ausführen
    local captured = self.board[r][c]
    local before, drawn = self.board, nil
    self.board     = self.logic:ApplyMove(self.board, move)
    self.trail, drawn = self.logic:ExtendTrail(self.trail, before, self.board, move)
    self.lastMove  = move
    self.selected  = nil
    self.legalMoves= {}
    self.moveCount = self.moveCount + 1

    if captured then
        self.capturedByWhite[#self.capturedByWhite+1] = captured
    end

    self.turn = "black"

    -- Spielende prüfen für Schwarz nach Weißem Zug
    if self.logic:IsCheckmate(self.board, "black") then
        self.phase  = "CHECKMATE"
        self.result = "white_wins"
        return "checkmate"
    end
    if self.logic:IsDeadMaterial(self.board) then
        self.phase  = "MATERIAL"
        self.result = "material"
        return "material"
    end
    if self.logic:IsStalemate(self.board, "black") then
        self.phase  = "STALEMATE"
        self.result = "stalemate"
        return "stalemate"
    end

    if self:_DrawByTrail(drawn) then return drawn end

    self.inCheck = self.logic:IsInCheck(self.board, "black")
    return captured and "captured" or (self.inCheck and "check" or "moved")
end

-- ============================================================
-- DoAIMove – KI führt ihren Zug aus
-- ============================================================

function ChessGame:DoAIMove()
    if self.phase ~= "PLAYING" or self.turn ~= "black" then return "invalid" end

    local move = self.ai:GetMove(self.board, self.difficulty)
    if not move then
        -- KI hat keine Züge (sollte durch vorherige Schachmatt-Prüfung abgefangen sein)
        self.phase  = "STALEMATE"
        self.result = "stalemate"
        return "stalemate"
    end

    local captured = self.board[move.toR][move.toC]
    local before, drawn = self.board, nil
    self.board     = self.logic:ApplyMove(self.board, move)
    self.trail, drawn = self.logic:ExtendTrail(self.trail, before, self.board, move)
    self.lastMove  = move

    if captured then
        self.capturedByBlack[#self.capturedByBlack+1] = captured
    end

    self.turn = "white"

    -- Spielende prüfen für Weiß nach KI-Zug
    if self.logic:IsCheckmate(self.board, "white") then
        self.phase  = "CHECKMATE"
        self.result = "black_wins"
        return "checkmate"
    end
    if self.logic:IsDeadMaterial(self.board) then
        self.phase  = "MATERIAL"
        self.result = "material"
        return "material"
    end
    if self.logic:IsStalemate(self.board, "white") then
        self.phase  = "STALEMATE"
        self.result = "stalemate"
        return "stalemate"
    end

    if self:_DrawByTrail(drawn) then return drawn end

    self.inCheck = self.logic:IsInCheck(self.board, "white")
    return captured and "captured" or (self.inCheck and "check" or "moved")
end

-- ============================================================
-- Resign
-- ============================================================

function ChessGame:Resign()
    self.phase  = "RESIGNED"
    self.result = "black_wins"
end

-- ============================================================
-- Spielstand (Roadmap 1.25, Schritt 5)
-- ============================================================

local SAVE_VERSION = 1
local DIFFICULTIES = { easy = true, normal = true, hard = true }
local PIECE_TYPES = { PAWN = true, ROOK = true, KNIGHT = true, QUEEN = true, KING = true }

local function CopyTypes(list)
    local out = {}
    for i, p in ipairs(list or {}) do out[i] = p.type end
    return out
end

--- Speicherbarer Stand einer laufenden Partie (nur während "PLAYING").
function ChessGame:Snapshot()
    if self.phase ~= "PLAYING" then return nil end
    local lm = self.lastMove
    return {
        saveVersion = SAVE_VERSION,
        board       = self.logic.PackBoard(self.board),
        turn        = self.turn,
        moveCount   = self.moveCount,
        difficulty  = self.difficulty,
        lastMove    = lm and { fromR = lm.fromR, fromC = lm.fromC, toR = lm.toR, toC = lm.toC } or nil,
        capturedByWhite = CopyTypes(self.capturedByWhite),
        capturedByBlack = CopyTypes(self.capturedByBlack),
        trail       = self.trail,   -- SaveSlot kopiert
    }
end

local function ValidCaptured(list, color)
    if type(list) ~= "table" or #list > 16 then return nil end
    local out = {}
    for i = 1, #list do
        if not PIECE_TYPES[list[i]] then return nil end
        out[i] = { type = list[i], color = color }
    end
    return out
end

local function ValidCell(n) return type(n) == "number" and n >= 1 and n <= 6 and n % 1 == 0 end

--- Prüft einen Spielstand ohne ihn zu verändern. Rückgabe: true/false.
--- Eine fehlende oder unlesbare Spur macht ihn nicht ungültig, die Remis-Zählung beginnt dann neu (FromSave).
function ChessGame.ValidateSave(save)
    if type(save) ~= "table" or save.saveVersion ~= SAVE_VERSION then return false end
    if type(save.board) ~= "string" or #save.board ~= 36 or save.board:find("[^%.PRNQKprnqk]") then return false end
    local _, white = save.board:gsub("K", "")
    local _, black = save.board:gsub("k", "")
    if white ~= 1 or black ~= 1 then return false end
    if save.turn ~= "white" and save.turn ~= "black" then return false end
    if not DIFFICULTIES[save.difficulty] then return false end
    if type(save.moveCount) ~= "number" or save.moveCount < 0 or save.moveCount % 1 ~= 0 then return false end
    local lm = save.lastMove
    if lm ~= nil and not (type(lm) == "table" and ValidCell(lm.fromR) and ValidCell(lm.fromC)
        and ValidCell(lm.toR) and ValidCell(lm.toC)) then return false end
    if not ValidCaptured(save.capturedByWhite, "black") or not ValidCaptured(save.capturedByBlack, "white") then
        return false
    end
    return true
end

--- Neue Partie aus einem geprüften Spielstand; nil, wenn er ungültig ist.
function ChessGame:FromSave(save)
    if not ChessGame.ValidateSave(save) then return nil end
    local game = self:New()
    game:Init({ difficulty = save.difficulty })
    game.board = game.logic.UnpackBoard(save.board)
    game.turn = save.turn
    game.moveCount = save.moveCount
    local lm = save.lastMove
    game.lastMove = lm and { fromR = lm.fromR, fromC = lm.fromC, toR = lm.toR, toC = lm.toC } or nil
    game.capturedByWhite = ValidCaptured(save.capturedByWhite, "black")
    game.capturedByBlack = ValidCaptured(save.capturedByBlack, "white")
    game.trail = game.logic.ValidTrail(save.trail, game.board, game.turn)
    game.inCheck = game.logic:IsInCheck(game.board, game.turn)  -- wie im Spiel: die Seite am Zug
    return game
end

-- ============================================================
-- GetBoardState
-- ============================================================

function ChessGame:GetBoardState()
    return {
        board            = self.board,
        turn             = self.turn,
        phase            = self.phase,
        result           = self.result,
        selected         = self.selected,
        legalMoves       = self.legalMoves,
        lastMove         = self.lastMove,
        inCheck          = self.inCheck,
        moveCount        = self.moveCount,
        capturedByWhite  = self.capturedByWhite,
        capturedByBlack  = self.capturedByBlack,
        difficulty       = self.difficulty,
    }
end

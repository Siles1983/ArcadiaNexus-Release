--[[
    Gaming Hub
    Games/Chess/AI.lua
    Version: 1.0.0

    Drei KI-Modi:
      Classic (easy)   – Zufälliger legaler Zug
      Pro     (normal) – Greedy: wählt den Zug mit bestem Material-Gewinn,
                         schlägt immer wenn möglich, vermeidet Selbstverlust
      Insane  (hard)   – Minimax mit Alpha-Beta-Pruning, Tiefe 3
                         Bewertet Board nach Material + Position
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.Chess_AI = {}
local AI = ArcadiaNexus.Chess_AI

-- ============================================================
-- Classic – Zufall
-- ============================================================

function AI:GetMoveClassic(board)
    local Logic = ArcadiaNexus.Chess_Logic
    local moves = Logic:GetAllLegalMoves(board, "black")
    if #moves == 0 then return nil end
    return moves[math.random(1, #moves)]
end

-- ============================================================
-- Pro – Greedy (1-Ply mit Heuristiken)
-- Priorität: (1) Schachmatt, (2) Schlagen, (3) Schach geben, (4) Zufall
-- ============================================================

function AI:GetMovePro(board)
    local Logic = ArcadiaNexus.Chess_Logic
    local moves = Logic:GetAllLegalMoves(board, "black")
    if #moves == 0 then return nil end

    local best      = nil
    local bestScore = -math.huge

    for _, move in ipairs(moves) do
        local newBoard = Logic:ApplyMove(board, move)
        local score    = 0

        -- Schachmatt sofort gewinnen
        if Logic:IsCheckmate(newBoard, "white") then
            return move
        end

        -- Schlagen
        local target = board[move.toR][move.toC]
        if target then
            score = score + Logic:GetPieceValue(target.type)
        end

        -- Schach geben (kleiner Bonus)
        if Logic:IsInCheck(newBoard, "white") then
            score = score + 50
        end

        -- Eigene Figur in Gefahr vermeiden
        local piece = board[move.fromR][move.fromC]
        local enemyMoves = Logic:GetAllLegalMoves(newBoard, "white")
        for _, em in ipairs(enemyMoves) do
            if em.toR == move.toR and em.toC == move.toC then
                score = score - Logic:GetPieceValue(piece.type) * 0.8
                break
            end
        end

        -- Bauern vorwärts bevorzugen
        if piece.type == "PAWN" then
            score = score + (move.toR - move.fromR) * 10
        end

        if score > bestScore then
            bestScore = score
            best      = move
        end
    end

    return best or moves[math.random(1, #moves)]
end

-- ============================================================
-- Insane – Minimax mit Alpha-Beta (Tiefe 3)
-- PLAN_AUDIT_2026-11-22 Paket 10 (G-40): Die Suche arbeitet auf einem Arbeitsbrett aus Zahlen und nimmt jeden
-- Zug wieder zurück. Schach prüft sie direkt vom Königsfeld aus, jede Zugliste entsteht nur einmal je Stellung.
-- Zugreihenfolge, Sortierung, Bewertung, Matt/Patt und Abbruch sind unverändert: dieselben Züge wie bis 1.2.7
-- (Suite chess_ai prüft das gegen die alte Fassung).
-- ============================================================

local MAX_DEPTH = 3
local HUGE = math.huge

-- Figuren: Weiß positiv, Schwarz negativ. Werte und Bauernboni wie Logic:EvaluateBoard.
local PAWN, KNIGHT, ROOK, QUEEN, KING = 1, 2, 3, 4, 5
local TYPE_CODE = { PAWN = PAWN, KNIGHT = KNIGHT, ROOK = ROOK, QUEEN = QUEEN, KING = KING }
local VALUE = { 100, 300, 500, 900, 10000 }
local PAWN_BONUS_WHITE = { 60, 50, 30, 20, 10, 0 }
local PAWN_BONUS_BLACK = { 0, 10, 20, 30, 50, 60 }
-- Richtungen in der Reihenfolge von Logic:GetRawMoves
local ROOK_DIRS   = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local ROYAL_DIRS  = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
local DIAG_DIRS   = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
local KNIGHT_JUMP = { { 2, 1 }, { 2, -1 }, { -2, 1 }, { -2, -1 }, { 1, 2 }, { 1, -2 }, { -1, 2 }, { -1, -2 } }

-- Arbeitsbrett: Feld (r, c) = B[(r - 1) * 6 + c], 0 = leer. kingAt[1] Weiß, kingAt[-1] Schwarz (0 = geschlagen).
local B = {}
local kingAt = { [1] = 0, [-1] = 0 }
local moveBuf, scratch, rootBuf = {}, {}, {}   -- Züge als from * 64 + to

local function At(r, c)
    if r < 1 or r > 6 or c < 1 or c > 6 then return nil end
    return B[(r - 1) * 6 + c]
end

--- Greift die Seite s das Feld (r, c) an? Entspricht „ein Rohzug einer Figur von s endet dort“.
local function Attacked(r, c, s)
    local dir = (s == 1) and -1 or 1                 -- Zugrichtung der Bauern von s
    if At(r - dir, c - 1) == s * PAWN or At(r - dir, c + 1) == s * PAWN then return true end
    for i = 1, 8 do
        local d = KNIGHT_JUMP[i]
        if At(r + d[1], c + d[2]) == s * KNIGHT then return true end
        local k = ROYAL_DIRS[i]
        if At(r + k[1], c + k[2]) == s * KING then return true end
    end
    for i = 1, 4 do
        local d = ROOK_DIRS[i]
        local nr, nc = r + d[1], c + d[2]
        local v = At(nr, nc)
        while v == 0 do nr, nc = nr + d[1], nc + d[2]; v = At(nr, nc) end
        if v == s * ROOK or v == s * QUEEN then return true end
        d = DIAG_DIRS[i]
        nr, nc = r + d[1], c + d[2]
        v = At(nr, nc)
        while v == 0 do nr, nc = nr + d[1], nc + d[2]; v = At(nr, nc) end
        if v == s * QUEEN then return true end
    end
    return false
end

local function InCheck(s)
    local k = kingAt[s]
    if k == 0 then return true end                    -- kein König = verloren (wie Logic:IsInCheck)
    return Attacked(math.floor((k - 1) / 6) + 1, (k - 1) % 6 + 1, -s)
end

local function Make(from, to)
    local moving, captured = B[from], B[to]
    B[to], B[from] = moving, 0
    local toRow = math.floor((to - 1) / 6) + 1
    if moving == PAWN and toRow == 1 then B[to] = QUEEN
    elseif moving == -PAWN and toRow == 6 then B[to] = -QUEEN end
    if moving == KING then kingAt[1] = to elseif moving == -KING then kingAt[-1] = to end
    if captured == KING then kingAt[1] = 0 elseif captured == -KING then kingAt[-1] = 0 end
    return moving, captured
end

local function Unmake(from, to, moving, captured)
    B[from], B[to] = moving, captured
    if moving == KING then kingAt[1] = from elseif moving == -KING then kingAt[-1] = from end
    if captured == KING then kingAt[1] = to elseif captured == -KING then kingAt[-1] = to end
end

local function Legal(from, to, s)
    local moving, captured = Make(from, to)
    local ok = not InCheck(s)
    Unmake(from, to, moving, captured)
    return ok
end

--- Legale Züge von s in buf, Reihenfolge wie Logic:GetAllLegalMoves. Mit first nur bis zum ersten Zug.
local function Generate(s, buf, first)
    local n = 0
    for r = 1, 6 do
        for c = 1, 6 do
            local from = (r - 1) * 6 + c
            local t = B[from] * s
            if t > 0 then
                if t == PAWN then
                    local nr = r + ((s == 1) and -1 or 1)
                    if nr >= 1 and nr <= 6 then
                        local to = (nr - 1) * 6 + c
                        if B[to] == 0 and Legal(from, to, s) then
                            n = n + 1; buf[n] = from * 64 + to
                            if first then return n end
                        end
                        for dc = -1, 1, 2 do
                            local nc = c + dc
                            if nc >= 1 and nc <= 6 then
                                to = (nr - 1) * 6 + nc
                                if B[to] * s < 0 and Legal(from, to, s) then
                                    n = n + 1; buf[n] = from * 64 + to
                                    if first then return n end
                                end
                            end
                        end
                    end
                elseif t == KNIGHT or t == KING then
                    local offsets = (t == KNIGHT) and KNIGHT_JUMP or ROYAL_DIRS
                    for i = 1, 8 do
                        local nr, nc = r + offsets[i][1], c + offsets[i][2]
                        if nr >= 1 and nr <= 6 and nc >= 1 and nc <= 6 then
                            local to = (nr - 1) * 6 + nc
                            if B[to] * s <= 0 and Legal(from, to, s) then
                                n = n + 1; buf[n] = from * 64 + to
                                if first then return n end
                            end
                        end
                    end
                else
                    local dirs = (t == ROOK) and ROOK_DIRS or ROYAL_DIRS
                    for i = 1, #dirs do
                        local dr, dc = dirs[i][1], dirs[i][2]
                        local nr, nc = r + dr, c + dc
                        while nr >= 1 and nr <= 6 and nc >= 1 and nc <= 6 do
                            local to = (nr - 1) * 6 + nc
                            local target = B[to] * s
                            if target > 0 then break end
                            if Legal(from, to, s) then
                                n = n + 1; buf[n] = from * 64 + to
                                if first then return n end
                            end
                            if target < 0 then break end
                            nr, nc = nr + dr, nc + dc
                        end
                    end
                end
            end
        end
    end
    return n
end

local function HasLegal(s)
    return Generate(s, scratch, true) > 0
end

--- Wie Logic:EvaluateBoard (positiv = gut für Weiß).
local function Evaluate()
    local score = 0
    for r = 1, 6 do
        for c = 1, 6 do
            local v = B[(r - 1) * 6 + c]
            if v ~= 0 then
                local t = v > 0 and v or -v
                local val = VALUE[t]
                if t == PAWN then
                    val = val + (v > 0 and PAWN_BONUS_WHITE[r] or PAWN_BONUS_BLACK[r])
                end
                if (c == 3 or c == 4) and (r == 3 or r == 4) then val = val + 15 end
                if v > 0 then score = score + val else score = score - val end
            end
        end
    end
    return score
end

local function CaptureValue(code)
    local v = B[code % 64]
    if v == 0 then return 0 end
    return VALUE[v > 0 and v or -v]
end

local function ByCapture(a, b)
    return CaptureValue(a) > CaptureValue(b)
end

local function minimax(depth, alpha, beta, maximizing)
    local s = maximizing and -1 or 1                  -- am Zug: Schwarz (-1) maximiert
    if depth == 0 then return -Evaluate(), nil end

    local buf = moveBuf[depth]
    if not buf then buf = {}; moveBuf[depth] = buf end
    local n = Generate(s, buf, false)
    for i = n + 1, #buf do buf[i] = nil end

    -- Matt/Patt in derselben Reihenfolge wie bisher (Weiß matt, Schwarz matt, Patt der Seite am Zug)
    local whiteInCheck, blackInCheck = InCheck(1), InCheck(-1)
    if whiteInCheck and not ((s == 1) and n > 0 or (s == -1) and HasLegal(1)) then
        return 1000000 - (MAX_DEPTH - depth) * 10, nil
    end
    if blackInCheck and not ((s == -1) and n > 0 or (s == 1) and HasLegal(-1)) then
        return -1000000 + (MAX_DEPTH - depth) * 10, nil
    end
    local ownCheck = (s == 1) and whiteInCheck or (s == -1) and blackInCheck
    if not ownCheck and n == 0 then return 0, nil end
    if n == 0 then return -Evaluate(), nil end

    -- Züge nach Material-Gewinn vorsortieren (verbessert Alpha-Beta-Schnitte)
    table.sort(buf, ByCapture)

    local bestMove = buf[1]
    if maximizing then
        local maxEval = -HUGE
        for i = 1, n do
            local code = buf[i]
            local from, to = math.floor(code / 64), code % 64
            local moving, captured = Make(from, to)
            local eval = minimax(depth - 1, alpha, beta, false)
            Unmake(from, to, moving, captured)
            if eval > maxEval then maxEval, bestMove = eval, code end
            if eval > alpha then alpha = eval end
            if beta <= alpha then break end
        end
        return maxEval, bestMove
    else
        local minEval = HUGE
        for i = 1, n do
            local code = buf[i]
            local from, to = math.floor(code / 64), code % 64
            local moving, captured = Make(from, to)
            local eval = minimax(depth - 1, alpha, beta, true)
            Unmake(from, to, moving, captured)
            if eval < minEval then minEval, bestMove = eval, code end
            if eval < beta then beta = eval end
            if beta <= alpha then break end
        end
        return minEval, bestMove
    end
end

local function LoadBoard(board)
    kingAt[1], kingAt[-1] = 0, 0
    for r = 1, 6 do
        for c = 1, 6 do
            local idx = (r - 1) * 6 + c
            local p = board[r][c]
            local code = p and TYPE_CODE[p.type]
            if code then
                local s = (p.color == "white") and 1 or -1
                B[idx] = code * s
                if code == KING then kingAt[s] = idx end
            else
                B[idx] = 0
            end
        end
    end
end

local function Decode(code)
    local from, to = math.floor(code / 64), code % 64
    return { fromR = math.floor((from - 1) / 6) + 1, fromC = (from - 1) % 6 + 1,
             toR = math.floor((to - 1) / 6) + 1, toC = (to - 1) % 6 + 1 }
end

function AI:GetMoveInsane(board)
    LoadBoard(board)
    local n = Generate(-1, rootBuf, false)
    if n == 0 then return nil end
    local first = rootBuf[1]
    local _, best = minimax(MAX_DEPTH, -HUGE, HUGE, true)
    return Decode(best or first)
end

-- ============================================================
-- Haupt-Einstieg
-- ============================================================

function AI:GetMove(board, difficulty)
    if difficulty == "easy"   then return self:GetMoveClassic(board) end
    if difficulty == "normal" then return self:GetMovePro(board)     end
    if difficulty == "hard"   then return self:GetMoveInsane(board)  end
    return self:GetMoveClassic(board)
end

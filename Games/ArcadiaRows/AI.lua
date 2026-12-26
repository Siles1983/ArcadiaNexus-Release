--[[
    Gaming Hub
    Games/ArcadiaRows/AI.lua
    Version: 1.0.0

    KI-Stufen:
      Classic (easy)  – zufällige Spalte aus verfügbaren
      Pro (normal)    – Win-Check → Block-Check → Heuristik
      Insane (hard)   – Negamax mit Alpha-Beta (Tiefe 6), Bedrohungsanalyse

    Alle Methoden arbeiten spaltenbasiert:
      GetBestMove(board, player, difficulty, allowPop) → col, pop
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AR_AI = {}

local AI    = ArcadiaNexus.AR_AI
local Logic = nil  -- wird lazy gesetzt (nach Logic.lua geladen)

local function GetLogic()
    if not Logic then Logic = ArcadiaNexus.AR_Logic end
    return Logic
end

local function ApplyAction(L, board, player, col, pop)
    if pop then
        return L:ApplyPopOut(board, col, player)
    end
    return L:ApplyMove(board, col, player)
end

local function FirstWinningAction(board, player, allowPop)
    local L = GetLogic()
    local cols = L:GetAvailableColumns(board)
    for i = 1, #cols do
        local clone = L:CloneBoard(board)
        local row = L:ApplyMove(clone, cols[i], player)
        if row and L:CheckWin(clone, cols[i], row, player) == "WIN" then
            return cols[i], false
        end
    end
    if allowPop then
        local pops = L:GetPopColumns(board, player)
        for i = 1, #pops do
            local clone = L:CloneBoard(board)
            if L:ApplyPopOut(clone, pops[i], player) and L:CheckAnyWin(clone, player) == "WIN" then
                return pops[i], true
            end
        end
    end
    return nil
end

function AI:GetBestMove(board, player, difficulty, allowPop)
    difficulty = difficulty or "normal"
    allowPop = allowPop and true or false

    if difficulty == "easy" then
        local col, pop = FirstWinningAction(board, player, allowPop)
        if col then return col, pop end
        return self:RandomMove(board, player, allowPop)
    elseif difficulty == "hard" then
        return self:NegamaxMove(board, player, allowPop)
    else
        return self:StrategicMove(board, player, allowPop)
    end
end

function AI:RandomMove(board, player, allowPop)
    local L = GetLogic()
    local drops = L:GetAvailableColumns(board)
    if #drops > 0 then
        return drops[math.random(1, #drops)], false
    end
    -- Pop nur wenn kein Wurf mehr möglich ist. Sonst nimmt Easy nach einem
    -- Spieler-Pop oft denselben Stein der KI wieder vom Brett.
    if not allowPop or not player then return nil end
    local pops = L:GetPopColumns(board, player)
    if #pops == 0 then return nil end
    return pops[math.random(1, #pops)], true
end

-- ============================================================
-- PRO – Win + Block + Mitte bevorzugen
-- ============================================================

function AI:StrategicMove(board, player, allowPop)
    local L        = GetLogic()
    local opponent = (player == 1) and 2 or 1
    local cols     = L:GetAvailableColumns(board)
    local pops     = allowPop and L:GetPopColumns(board, player) or {}

    local col, pop = FirstWinningAction(board, player, allowPop)
    if col then return col, pop end

    for i = 1, #cols do
        local clone = L:CloneBoard(board)
        local row   = L:ApplyMove(clone, cols[i], opponent)
        if row and L:CheckWin(clone, cols[i], row, opponent) == "WIN" then
            return cols[i], false
        end
    end

    if #cols == 0 then
        if #pops == 0 then return nil end
        return pops[1], true
    end

    local center = math.ceil(board.cols / 2)
    table.sort(cols, function(a, b)
        return math.abs(a - center) < math.abs(b - center)
    end)

    local roll = math.random()
    if roll > 0.90 and cols[3] then
        return cols[3], false
    elseif roll > 0.70 and cols[2] then
        return cols[2], false
    end
    return cols[1], false
end

-- ============================================================
-- INSANE – Negamax mit Alpha-Beta, Tiefe 6
-- PLAN_AUDIT_2026-11-22 Paket 10 (G-40): Die Suche arbeitet auf einem einzigen Arbeitsbrett und nimmt jeden
-- Zug wieder zurück, statt für jede Stellung das Brett zu kopieren. Bewertung und Siegprüfung legen keine
-- Tabellen mehr an. Reihenfolge, Bewertung und Abbruch sind unverändert: dieselben Züge wie bis 1.2.7
-- (Suite arcadiarows_ai prüft das gegen die alte Fassung).
-- Voraussetzung wie bisher: Auf dem Brett hat noch niemand gewonnen.
-- ============================================================

local MAX_DEPTH = 6
local HUGE = math.huge

-- Suchzustand eines NegamaxMove-Aufrufs. Das Arbeitsbrett F ist flach: Feld (row, col) = F[(row - 1) * COLS + col].
local F = {}
local ROWS, COLS, W, ALLOW_POP
local BOTTOM                          -- Index vor der untersten Zeile: (ROWS - 1) * COLS
local colBuf, popBuf, saveBuf = {}, {}, {}   -- je Suchtiefe wiederverwendet
-- Fenster der Länge W (waagrecht, senkrecht, beide Diagonalen) und Mittelspalte, je Brettgröße einmal angelegt
local WIN, NWIN, MID, sizeKey = {}, 0, {}, nil
local CENTER = 1

local function ByCenter(a, b)
    local da, db = a - CENTER, b - CENTER
    if da < 0 then da = -da end
    if db < 0 then db = -db end
    return da < db
end

local function BuildWindows()
    local key = ROWS .. "x" .. COLS .. "x" .. W
    if key == sizeKey then return end
    sizeKey = key
    WIN, NWIN, MID = {}, 0, {}
    local n = 0
    local function Add(row, col, dr, dc)
        for k = 0, W - 1 do
            n = n + 1
            WIN[n] = (row + k * dr - 1) * COLS + col + k * dc
        end
        NWIN = NWIN + 1
    end
    for row = 1, ROWS do for col = 1, COLS - W + 1 do Add(row, col, 0, 1) end end
    for col = 1, COLS do for row = 1, ROWS - W + 1 do Add(row, col, 1, 0) end end
    for row = 1, ROWS - W + 1 do for col = 1, COLS - W + 1 do Add(row, col, 1, 1) end end
    for row = W, ROWS do for col = 1, COLS - W + 1 do Add(row, col, -1, 1) end end
    for row = 1, ROWS do MID[row] = (row - 1) * COLS + CENTER end
end

local function LowestIndex(col)
    for idx = BOTTOM + col, 1, -COLS do
        if F[idx] == 0 then return idx end
    end
end

local function Count(row, col, dr, dc, p)
    local n = 0
    local r, c = row + dr, col + dc
    while r >= 1 and r <= ROWS and c >= 1 and c <= COLS and F[(r - 1) * COLS + c] == p do
        n = n + 1
        r, c = r + dr, c + dc
    end
    return n
end

--- Liegt der Stein von p auf (row, col) in einer Reihe der Länge W? (wie Logic:CheckWin)
local function WinsAt(row, col, p)
    return 1 + Count(row, col, 0, 1, p) + Count(row, col, 0, -1, p) >= W
        or 1 + Count(row, col, 1, 0, p) + Count(row, col, -1, 0, p) >= W
        or 1 + Count(row, col, 1, 1, p) + Count(row, col, -1, -1, p) >= W
        or 1 + Count(row, col, -1, 1, p) + Count(row, col, 1, -1, p) >= W
end

--- Sieg von p nach einem Pop-out in col. Ohne vorherigen Sieg muss jede neue Reihe ein Feld dieser Spalte
--- enthalten; das entspricht Logic:CheckAnyWin auf dem ganzen Brett.
local function ColumnWins(col, p)
    for row = 1, ROWS do
        if F[(row - 1) * COLS + col] == p and WinsAt(row, col, p) then return true end
    end
    return false
end

local function PopOut(col, depth)
    local save = saveBuf[depth]
    if not save then save = {}; saveBuf[depth] = save end
    local n = 0
    for idx = col, BOTTOM + col, COLS do n = n + 1; save[n] = F[idx] end
    for idx = BOTTOM + col, col + COLS, -COLS do F[idx] = F[idx - COLS] end
    F[col] = 0
end

local function RestoreColumn(col, depth)
    local save, n = saveBuf[depth], 0
    for idx = col, BOTTOM + col, COLS do n = n + 1; F[idx] = save[n] end
end

--- Bewertung aus Sicht von p minus Sicht des Gegners, wie bis 1.2.7 HeuristicScore(p) - HeuristicScore(o):
--- Mittelspalte je Stein 3; je Fenster 4 = 100, 3 + 1 frei = 5, 2 + 2 frei = 2, gegnerische 3 + 1 frei = -4.
local function Heuristic(p)
    local o = (p == 1) and 2 or 1
    local score = 0
    for row = 1, ROWS do
        local v = F[MID[row]]
        if v == p then score = score + 3 elseif v == o then score = score - 3 end
    end
    local n = 0
    for _ = 1, NWIN do
        local cp, co = 0, 0
        for _ = 1, W do
            n = n + 1
            local v = F[WIN[n]]
            if v == p then cp = cp + 1 elseif v == o then co = co + 1 end
        end
        local empty = W - cp - co
        if cp == 4 then score = score + 100
        elseif cp == 3 and empty == 1 then score = score + 9      -- +5 eigene Drei, +4 aus Sicht des Gegners
        elseif cp == 2 and empty == 2 then score = score + 2 end
        if co == 4 then score = score - 100
        elseif co == 3 and empty == 1 then score = score - 9
        elseif co == 2 and empty == 2 then score = score - 2 end
    end
    return score
end

local function Negamax(depth, alpha, beta, player)
    local opponent = (player == 1) and 2 or 1
    local cols = colBuf[depth]
    if not cols then cols = {}; colBuf[depth] = cols end
    local pops = popBuf[depth]
    if not pops then pops = {}; popBuf[depth] = pops end

    local nc, np = 0, 0
    for col = 1, COLS do
        if F[col] == 0 then nc = nc + 1; cols[nc] = col end
    end
    for i = nc + 1, #cols do cols[i] = nil end
    if ALLOW_POP then
        for col = 1, COLS do
            if F[BOTTOM + col] == player then np = np + 1; pops[np] = col end
        end
    end
    for i = np + 1, #pops do pops[i] = nil end

    if nc == 0 and np == 0 then return 0, nil, false end
    if depth == 0 then return Heuristic(player), nil, false end

    -- Sofortsieg: erst Würfe (Spalten aufsteigend), dann Pop-outs
    for i = 1, nc do
        local col = cols[i]
        local idx = LowestIndex(col)
        F[idx] = player
        local win = WinsAt((idx - col) / COLS + 1, col, player)
        F[idx] = 0
        if win then return 1000 + depth, col, false end
    end
    for i = 1, np do
        local col = pops[i]
        PopOut(col, depth)
        local win = ColumnWins(col, player)
        RestoreColumn(col, depth)
        if win then return 1000 + depth, col, true end
    end

    if nc > 1 then table.sort(cols, ByCenter) end

    local bestScore = -HUGE
    local bestCol   = cols[1] or pops[1]
    local bestPop   = not cols[1] and pops[1] ~= nil

    -- Nach einem Wurf gewinnt niemand: eigener Sofortsieg ist oben ausgeschlossen, Gegnersteine bleiben gleich.
    for i = 1, nc do
        local col = cols[i]
        local idx = LowestIndex(col)
        F[idx] = player
        local score = -Negamax(depth - 1, -beta, -alpha, opponent)
        F[idx] = 0
        if score > bestScore then bestScore, bestCol, bestPop = score, col, false end
        if bestScore > alpha then alpha = bestScore end
        if alpha >= beta then return bestScore, bestCol, bestPop end
    end
    -- Ein Pop-out kann eine Reihe des Gegners schließen; ein eigener Sieg ist oben ausgeschlossen.
    for i = 1, np do
        local col = pops[i]
        PopOut(col, depth)
        local score
        if ColumnWins(col, opponent) then
            score = -1000 - depth
        else
            score = -Negamax(depth - 1, -beta, -alpha, opponent)
        end
        RestoreColumn(col, depth)
        if score > bestScore then bestScore, bestCol, bestPop = score, col, true end
        if bestScore > alpha then alpha = bestScore end
        if alpha >= beta then break end
    end

    return bestScore, bestCol, bestPop
end

function AI:NegamaxMove(board, player, allowPop)
    ROWS, COLS, W = board.rows, board.cols, board.winLength
    BOTTOM = (ROWS - 1) * COLS
    CENTER = math.ceil(COLS / 2)
    ALLOW_POP = allowPop and true or false
    BuildWindows()
    local n = 0
    for row = 1, ROWS do
        local src = board.cells[row]
        for col = 1, COLS do n = n + 1; F[n] = src[col] end
    end
    for i = n + 1, #F do F[i] = nil end
    local _, col, pop = Negamax(MAX_DEPTH, -HUGE, HUGE, player)
    if col then return col, pop end
    return self:RandomMove(board, player, allowPop)
end
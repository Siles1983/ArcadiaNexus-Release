local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Logic.lua
-- Reine Spiellogik von Titan's Seal (docs/GDD/TitansSeal/02_GDD.md §3), kein UI, kein Zustand außer dem Board.
--
-- Begriffe:
--   codeLength  Positionen im Code (easy 4, normal 5, hard 6)
--   runeCount   Anzahl Runen (8), Wiederholungen im Code erlaubt (E-TS4)
--   marks[i]    Auswertung je Position: GREEN (2) richtige Rune an richtiger Position, YELLOW (1) Rune an einer
--               anderen, noch nicht verbrauchten Position, RED (0) sonst. Überzählige Wiederholungen: die
--               niedrigste Position bekommt GELB (E-TS3).
--   gesperrt    Eine einmal grüne Position bleibt bis Laufende belegt und gesperrt (E-TS6). Die Sperre wird aus den
--               Versuchen abgeleitet, nie gespeichert.

local L = {}
ArcadiaNexus.TS_Logic = L

L.RUNE_COUNT = 8
L.RULE_VERSION = 1
L.SAVE_VERSION = 1
L.RED, L.YELLOW, L.GREEN = 0, 1, 2

-- Versuche aus Codebreaker übernommen (E-TS5), Basispunkte unverändert (E-TS7).
L.CONFIGS = {
    easy   = { positions = 4, attempts = 10, base = 50 },
    normal = { positions = 5, attempts = 8,  base = 100 },
    hard   = { positions = 6, attempts = 6,  base = 200 },
}

local function Integer(v, lo, hi)
    return type(v) == "number" and v == math.floor(v) and v >= lo and v <= hi
end

local function Copy(t)
    local r = {}
    for i, v in ipairs(t) do r[i] = v end
    return r
end

function L:GenerateCode(len)
    local code = {}
    for i = 1, len do code[i] = math.random(1, self.RUNE_COUNT) end
    return code
end

function L:NewBoard(difficulty)
    local cfg = self.CONFIGS[difficulty]
    if not cfg then return nil end
    local guess = {}
    for i = 1, cfg.positions do guess[i] = 0 end
    return {
        ruleVersion  = self.RULE_VERSION,
        difficulty   = difficulty,
        codeLength   = cfg.positions,
        maxAttempts  = cfg.attempts,
        runeCount    = self.RUNE_COUNT,
        duplicates   = true,
        secretCode   = self:GenerateCode(cfg.positions),
        attempts     = {},
        currentGuess = guess,
        phase        = "PLAYING",
    }
end

--- Auswertung je Position in zwei Durchläufen (02 §3.3).
function L:EvaluatePositions(secret, guess, len)
    local marks, rest = {}, {}
    for i = 1, len do
        if guess[i] == secret[i] then
            marks[i] = self.GREEN
        else
            marks[i] = self.RED
            rest[secret[i]] = (rest[secret[i]] or 0) + 1
        end
    end
    for i = 1, len do
        if marks[i] ~= self.GREEN and (rest[guess[i]] or 0) > 0 then
            marks[i] = self.YELLOW
            rest[guess[i]] = rest[guess[i]] - 1
        end
    end
    return marks
end

--- Anzahl grüner und gelber Marken (entspricht exact/partial der klassischen Zählung).
function L:CountMarks(marks)
    local green, yellow = 0, 0
    for _, m in ipairs(marks) do
        if m == self.GREEN then green = green + 1 elseif m == self.YELLOW then yellow = yellow + 1 end
    end
    return green, yellow
end

--- Gesperrte Rune an Position i (aus den Versuchen abgeleitet) oder nil.
function L:LockedRune(board, i)
    for _, attempt in ipairs(board.attempts) do
        if attempt.marks[i] == self.GREEN then return attempt.guess[i] end
    end
    return nil
end

function L:IsLocked(board, i)
    return self:LockedRune(board, i) ~= nil
end

function L:SetSlot(board, slotIdx, rune)
    if board.phase ~= "PLAYING" then return "game_over" end
    if not Integer(slotIdx, 1, board.codeLength) or not Integer(rune, 1, board.runeCount) then return "invalid" end
    if self:IsLocked(board, slotIdx) then return "locked" end
    board.currentGuess[slotIdx] = rune
    return "ok"
end

function L:ClearSlot(board, slotIdx)
    if board.phase ~= "PLAYING" then return "game_over" end
    if not Integer(slotIdx, 1, board.codeLength) then return "invalid" end
    if self:IsLocked(board, slotIdx) then return "locked" end
    board.currentGuess[slotIdx] = 0
    return "ok"
end

function L:IsGuessComplete(board)
    for i = 1, board.codeLength do
        if (board.currentGuess[i] or 0) == 0 then return false end
    end
    return true
end

--- Neue Eingabe nach einer Prüfung: gesperrte Positionen vorbelegt, übrige leer (02 §3.4).
function L:_ResetGuess(board)
    for i = 1, board.codeLength do board.currentGuess[i] = self:LockedRune(board, i) or 0 end
end

--- "incomplete", "game_over", "won", "lost" oder "continue".
function L:SubmitGuess(board)
    if board.phase ~= "PLAYING" then return "game_over" end
    if not self:IsGuessComplete(board) then return "incomplete" end
    local guess = Copy(board.currentGuess)
    local marks = self:EvaluatePositions(board.secretCode, guess, board.codeLength)
    board.attempts[#board.attempts + 1] = { guess = guess, marks = marks }
    self:_ResetGuess(board)
    local green = self:CountMarks(marks)
    if green == board.codeLength then
        board.phase = "WON"
        for i = 1, board.codeLength do board.currentGuess[i] = 0 end
        return "won"
    end
    if #board.attempts >= board.maxAttempts then
        board.phase = "LOST"
        for i = 1, board.codeLength do board.currentGuess[i] = 0 end
        return "lost"
    end
    return "continue"
end

-- Komfortaktionen kosten keinen Versuch und lassen gesperrte Positionen stehen.
function L:ClearGuess(board)
    if board.phase ~= "PLAYING" then return "game_over" end
    self:_ResetGuess(board)
    return "ok"
end

function L:CopyPrevious(board)
    if board.phase ~= "PLAYING" then return "game_over" end
    local last = board.attempts[#board.attempts]
    if not last then return "invalid" end
    for i = 1, board.codeLength do
        if not self:IsLocked(board, i) then board.currentGuess[i] = last.guess[i] end
    end
    return "ok"
end

--- Punkte: Verloren 0, sonst max(1, floor(base * (max - used + 1) / max)); im Spiel = mögliche Punkte.
function L:GetScore(board)
    if board.phase == "LOST" then return 0 end
    local used = #board.attempts + (board.phase == "PLAYING" and 1 or 0)
    local cfg = self.CONFIGS[board.difficulty]
    return math.max(1, math.floor(cfg.base * (board.maxAttempts - used + 1) / board.maxAttempts))
end

function L:GetBoardState(board)
    local attempts = {}
    for i, a in ipairs(board.attempts) do attempts[i] = { guess = Copy(a.guess), marks = Copy(a.marks) } end
    local guess = {}
    for i = 1, board.codeLength do guess[i] = board.currentGuess[i] or 0 end
    return {
        ruleVersion       = board.ruleVersion,
        score             = self:GetScore(board),
        difficulty        = board.difficulty,
        codeLength        = board.codeLength,
        maxAttempts       = board.maxAttempts,
        runeCount         = board.runeCount,
        duplicates        = board.duplicates,
        secretCode        = Copy(board.secretCode),
        attempts          = attempts,
        currentGuess      = guess,
        phase             = board.phase,
        attemptCount      = #board.attempts,
        remainingAttempts = board.maxAttempts - #board.attempts,
    }
end

--- Prüft einen Spielstand vollständig: Marken und Phase werden neu berechnet, gespeicherten Ergebnisfeldern wird
--- nicht vertraut. Grüne Positionen müssen in allen späteren Versuchen und in der Eingabe stehen bleiben.
function L:ValidateSave(s)
    if type(s) ~= "table" or s.saveVersion ~= self.SAVE_VERSION or s.ruleVersion ~= self.RULE_VERSION
        or type(s.runId) ~= "string" or not self.CONFIGS[s.difficulty] then return false end
    local cfg = self.CONFIGS[s.difficulty]
    if s.codeLength ~= cfg.positions or s.maxAttempts ~= cfg.attempts or s.runeCount ~= self.RUNE_COUNT
        or s.duplicates ~= true or type(s.attempts) ~= "table" or #s.attempts > s.maxAttempts then return false end
    local function Runes(t, empty)
        if type(t) ~= "table" or #t ~= s.codeLength then return false end
        for k, v in pairs(t) do
            if not Integer(k, 1, s.codeLength) or not Integer(v, empty and 0 or 1, self.RUNE_COUNT) then return false end
        end
        return true
    end
    if not Runes(s.secretCode, false) or not Runes(s.currentGuess, true) then return false end
    for k, a in pairs(s.attempts) do
        if not Integer(k, 1, #s.attempts) or type(a) ~= "table" or type(a.marks) ~= "table" then return false end
    end
    local phase, locked = "PLAYING", {}
    for i, a in ipairs(s.attempts) do
        if phase ~= "PLAYING" or not Runes(a.guess, false) or #a.marks ~= s.codeLength then return false end
        for pos, rune in pairs(locked) do if a.guess[pos] ~= rune then return false end end
        local marks = self:EvaluatePositions(s.secretCode, a.guess, s.codeLength)
        for pos = 1, s.codeLength do
            if a.marks[pos] ~= marks[pos] then return false end
            if marks[pos] == self.GREEN then locked[pos] = a.guess[pos] end
        end
        if self:CountMarks(marks) == s.codeLength then phase = "WON" elseif i == s.maxAttempts then phase = "LOST" end
    end
    if s.phase ~= phase or (s.resultPending ~= nil and type(s.resultPending) ~= "boolean")
        or (s.devTouched ~= nil and s.devTouched ~= true) then return false end
    for pos = 1, s.codeLength do
        local v = s.currentGuess[pos]
        if phase ~= "PLAYING" and v ~= 0 then return false end
        if phase == "PLAYING" and locked[pos] and v ~= locked[pos] then return false end
    end
    return true
end

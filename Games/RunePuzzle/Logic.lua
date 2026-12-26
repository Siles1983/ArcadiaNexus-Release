local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/Logic.lua
-- Reine Spielregeln von Rune Puzzle (docs/GDD/RunePuzzle/01_GDD.md §3, 02 §2): Formenpool, eigener Zufall, Angebot,
-- Platzieren, Auflösen, Punkte, Combo, Vorschau, Spielstand. Kein UI, kein Timer, keine Locale.
-- Spiegelt _tools/runepuzzle_core.py 1:1; die Suite runepuzzle_logic vergleicht beide. Änderungen immer an beiden Stellen.

local Lg = {}
ArcadiaNexus.RP_Logic = Lg

Lg.SIZE = 8
Lg.SAVE_VERSION = 1
Lg.RULE_VERSION = 1
Lg.MOD = 2147483647       -- Park–Miller, 2^31 - 1 (E-RP5)
Lg.MUL = 48271
Lg.PLACE_POINTS = 1
Lg.CLEAR_BASE = 10
Lg.COMBO_CAP = 9          -- Multiplikator 1 + 0,5·(c−1) höchstens × 5
Lg.COMBO_GRACE = 3        -- das 3. Teil in Folge ohne Auflösung beendet die Combo
Lg.BOARD_CLEAR_BONUS = 300
Lg.MAX_CLEAR_PER_LINE = 175 -- 5 · 10 · (6 + 1) / 2: höchster Wert je aufgelöster Linie (Vertragsprüfung)

-- Familien (GDD §3.2): Name, Gewicht, Grundform {zeile, spalte}, Spiegelvarianten
Lg.FAMILIES = {
    { key = "MONO",   weight = 5,  base = { { 0, 0 } } },
    { key = "LINE2",  weight = 9,  base = { { 0, 0 }, { 0, 1 } } },
    { key = "LINE3",  weight = 9,  base = { { 0, 0 }, { 0, 1 }, { 0, 2 } } },
    { key = "LINE4",  weight = 8,  base = { { 0, 0 }, { 0, 1 }, { 0, 2 }, { 0, 3 } } },
    { key = "LINE5",  weight = 5,  base = { { 0, 0 }, { 0, 1 }, { 0, 2 }, { 0, 3 }, { 0, 4 } }, heavy = true },
    { key = "SQ2",    weight = 10, base = { { 0, 0 }, { 0, 1 }, { 1, 0 }, { 1, 1 } } },
    { key = "SQ3",    weight = 4,  base = { { 0, 0 }, { 0, 1 }, { 0, 2 }, { 1, 0 }, { 1, 1 }, { 1, 2 }, { 2, 0 }, { 2, 1 }, { 2, 2 } }, heavy = true },
    { key = "LSMALL", weight = 10, base = { { 0, 0 }, { 1, 0 }, { 1, 1 } } },
    { key = "LBIG",   weight = 10, base = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 2, 1 } }, mirror = true },
    { key = "T",      weight = 9,  base = { { 0, 0 }, { 0, 1 }, { 0, 2 }, { 1, 1 } } },
    { key = "S",      weight = 6,  base = { { 0, 1 }, { 0, 2 }, { 1, 0 }, { 1, 1 } } },
    { key = "Z",      weight = 6,  base = { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 1, 2 } } },
}

-- ============================================================
-- Formenpool
-- ============================================================
local function Normalize(cells)
    local r0, c0 = math.huge, math.huge
    for _, p in ipairs(cells) do
        if p[1] < r0 then r0 = p[1] end
        if p[2] < c0 then c0 = p[2] end
    end
    local out = {}
    for i, p in ipairs(cells) do out[i] = { p[1] - r0, p[2] - c0 } end
    table.sort(out, function(a, b) return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]) end)
    return out
end

local function Rotate(cells)
    local out = {}
    for i, p in ipairs(cells) do out[i] = { p[2], -p[1] } end
    return Normalize(out)
end

local function Mirror(cells)
    local out = {}
    for i, p in ipairs(cells) do out[i] = { p[1], -p[2] } end
    return Normalize(out)
end

local function Key(cells)
    local parts = {}
    for i, p in ipairs(cells) do parts[i] = p[1] .. ":" .. p[2] end
    return table.concat(parts, ",")
end

local function Variants(fam)
    local shapes = { Normalize(fam.base) }
    for i = 1, 3 do shapes[#shapes + 1] = Rotate(shapes[i]) end
    if fam.mirror then
        for i = 1, 4 do shapes[#shapes + 1] = Mirror(shapes[i]) end
    end
    local out, seen = {}, {}
    for _, s in ipairs(shapes) do
        local k = Key(s)
        if not seen[k] then seen[k] = true; out[#out + 1] = s end
    end
    return out
end

Lg.PIECES, Lg.FAMILY_VARIANTS, Lg.TOTAL_WEIGHT = {}, {}, 0
for fi, fam in ipairs(Lg.FAMILIES) do
    Lg.TOTAL_WEIGHT = Lg.TOTAL_WEIGHT + fam.weight
    Lg.FAMILY_VARIANTS[fi] = {}
    for _, cells in ipairs(Variants(fam)) do
        local w, h = 0, 0
        for _, p in ipairs(cells) do
            if p[1] + 1 > h then h = p[1] + 1 end
            if p[2] + 1 > w then w = p[2] + 1 end
        end
        local id = #Lg.PIECES + 1
        Lg.PIECES[id] = { id = id, family = fi, cells = cells, w = w, h = h }
        table.insert(Lg.FAMILY_VARIANTS[fi], id)
    end
end
Lg.PIECE_COUNT = #Lg.PIECES

-- ============================================================
-- Zufall (Park–Miller, ganzzahlig exakt in Lua-5.1-Doubles)
-- ============================================================
function Lg.Seed(seed)
    local s = math.floor(tonumber(seed) or 1) % Lg.MOD
    if s <= 0 then s = 1 end
    return s
end

local function RngInt(state, n)
    state.rng = (state.rng * Lg.MUL) % Lg.MOD
    return state.rng % n + 1
end

local function DrawPiece(state)
    local roll = RngInt(state, Lg.TOTAL_WEIGHT)
    local fam = #Lg.FAMILIES
    for fi, f in ipairs(Lg.FAMILIES) do
        roll = roll - f.weight
        if roll <= 0 then fam = fi; break end
    end
    local vars = Lg.FAMILY_VARIANTS[fam]
    return vars[RngInt(state, #vars)]
end

--- Neues Angebot aus drei Formen; höchstens eine schwere Form (5er-Linie, 3×3), GDD §3.2.
function Lg:DrawOffer(state)
    local offer, heavy = {}, false
    for i = 1, 3 do
        local id
        for _ = 1, 16 do
            id = DrawPiece(state)
            local isHeavy = Lg.FAMILIES[Lg.PIECES[id].family].heavy == true
            if not (isHeavy and heavy) then
                heavy = heavy or isHeavy
                break
            end
        end
        offer[i] = id
    end
    state.offer = offer
    return offer
end

-- ============================================================
-- Zustand
-- ============================================================
local function EmptyCells()
    local cells = {}
    for r = 1, Lg.SIZE do
        cells[r] = {}
        for c = 1, Lg.SIZE do cells[r][c] = 0 end
    end
    return cells
end

function Lg:NewStats()
    return { pieces = 0, cells = 0, lines = 0, bestMulti = 0, bestCombo = 0, boardClears = 0 }
end

--- Neue Partie mit Startwert `seed`.
function Lg:NewRun(seed)
    local state = { cells = EmptyCells(), rng = Lg.Seed(seed), offer = { 0, 0, 0 }, score = 0, combo = 0, comboMiss = 0,
        stats = self:NewStats(), over = false }
    self:DrawOffer(state)
    state.over = not self:HasMove(state)
    return state
end

function Lg:CanPlace(state, id, row, col)
    local piece = Lg.PIECES[id]
    if not piece or type(row) ~= "number" or type(col) ~= "number" then return false end
    local cells = state.cells
    for _, p in ipairs(piece.cells) do
        local r, c = row + p[1], col + p[2]
        if r < 1 or c < 1 or r > Lg.SIZE or c > Lg.SIZE or cells[r][c] ~= 0 then return false end
    end
    return true
end

function Lg:FitsAnywhere(state, id)
    local piece = Lg.PIECES[id]
    if not piece then return false end
    for r = 1, Lg.SIZE - piece.h + 1 do
        for c = 1, Lg.SIZE - piece.w + 1 do
            if self:CanPlace(state, id, r, c) then return true end
        end
    end
    return false
end

--- Passt mindestens eine verbleibende Form irgendwo hin?
function Lg:HasMove(state)
    for i = 1, 3 do
        local id = state.offer[i]
        if id and id > 0 and self:FitsAnywhere(state, id) then return true end
    end
    return false
end

--- Für jede Angebotsform: passt sie noch? (Anzeige: unpassende Formen ausgrauen)
function Lg:Playable(state)
    local out = {}
    for i = 1, 3 do
        local id = state.offer[i]
        out[i] = id ~= nil and id > 0 and self:FitsAnywhere(state, id)
    end
    return out
end

local function FullLines(cells)
    local rows, cols = {}, {}
    for r = 1, Lg.SIZE do
        local full = true
        for c = 1, Lg.SIZE do if cells[r][c] == 0 then full = false; break end end
        if full then rows[#rows + 1] = r end
    end
    for c = 1, Lg.SIZE do
        local full = true
        for r = 1, Lg.SIZE do if cells[r][c] == 0 then full = false; break end end
        if full then cols[#cols + 1] = c end
    end
    return rows, cols
end

function Lg.ClearPoints(k)
    return Lg.CLEAR_BASE * k * (k + 1) / 2
end

--- Multiplikator × 2 für Combo-Stufe c (ganzzahlig: 2 + (min(c, 9) − 1)).
function Lg.ComboMult2(c)
    if c < 1 then return 2 end
    return 1 + math.min(c, Lg.COMBO_CAP)
end

--- Vorschau ohne Veränderung (02 §2): Felder der Form (mit inside), gültig, und Reihen/Spalten, die sich auflösen würden.
function Lg:Preview(state, slot, row, col)
    local id = state.offer[slot]
    local piece = Lg.PIECES[id or 0]
    local out = { valid = false, cells = {}, rows = {}, cols = {} }
    if not piece then return out end
    for i, p in ipairs(piece.cells) do
        local r, c = row + p[1], col + p[2]
        out.cells[i] = { r, c, r >= 1 and c >= 1 and r <= Lg.SIZE and c <= Lg.SIZE }
    end
    out.valid = self:CanPlace(state, id, row, col)
    if not out.valid then return out end
    local cells = state.cells
    local mark = {}
    for _, p in ipairs(piece.cells) do mark[(row + p[1]) * 16 + col + p[2]] = true end
    for r = 1, Lg.SIZE do
        local full = true
        for c = 1, Lg.SIZE do
            if cells[r][c] == 0 and not mark[r * 16 + c] then full = false; break end
        end
        if full then out.rows[#out.rows + 1] = r end
    end
    for c = 1, Lg.SIZE do
        local full = true
        for r = 1, Lg.SIZE do
            if cells[r][c] == 0 and not mark[r * 16 + c] then full = false; break end
        end
        if full then out.cols[#out.cols + 1] = c end
    end
    return out
end

--- Form aus `slot` an (row, col) legen. nil = ungültig. Sonst Ereignis; der Zustand ist danach final (Auflösung,
--- Combo, Nachziehen, Spielende geprüft).
function Lg:Place(state, slot, row, col)
    if state.over or type(slot) ~= "number" then return nil end
    local id = state.offer[slot]
    if not id or id == 0 or not self:CanPlace(state, id, row, col) then return nil end
    local piece = Lg.PIECES[id]
    local cells = state.cells
    local ev = { slot = slot, id = id, family = piece.family, row = row, col = col, placed = {}, cleared = {} }
    for i, p in ipairs(piece.cells) do
        cells[row + p[1]][col + p[2]] = piece.family
        ev.placed[i] = { row + p[1], col + p[2] }
    end
    state.offer[slot] = 0
    local rows, cols = FullLines(cells)
    local k = #rows + #cols
    ev.rows, ev.cols, ev.k = rows, cols, k
    -- Kreuzungsfelder einmal leeren, Farbe für die Effekte merken.
    local seen = {}
    local function clear(r, c)
        local key = r * 16 + c
        if not seen[key] then
            seen[key] = true
            ev.cleared[#ev.cleared + 1] = { r, c, cells[r][c] }
        end
    end
    for _, r in ipairs(rows) do for c = 1, Lg.SIZE do clear(r, c) end end
    for _, c in ipairs(cols) do for r = 1, Lg.SIZE do clear(r, c) end end
    for _, p in ipairs(ev.cleared) do cells[p[1]][p[2]] = 0 end

    local placePts = #piece.cells * Lg.PLACE_POINTS
    local clearPts, bonus, mult2 = 0, 0, 2
    local empty = false
    if k > 0 then
        state.combo = state.combo > 0 and state.combo + 1 or 1
        state.comboMiss = 0
        mult2 = Lg.ComboMult2(state.combo)
        clearPts = Lg.ClearPoints(k) * mult2 / 2
        empty = true
        for r = 1, Lg.SIZE do
            for c = 1, Lg.SIZE do if cells[r][c] ~= 0 then empty = false; break end end
            if not empty then break end
        end
        if empty then bonus = Lg.BOARD_CLEAR_BONUS end
    elseif state.combo > 0 then
        state.comboMiss = state.comboMiss + 1
        if state.comboMiss >= Lg.COMBO_GRACE then
            ev.comboBroken = state.combo
            state.combo, state.comboMiss = 0, 0
        end
    end
    local gained = placePts + clearPts + bonus
    state.score = state.score + gained
    local st = state.stats
    st.pieces = st.pieces + 1
    st.cells = st.cells + #piece.cells
    st.lines = st.lines + k
    if k > st.bestMulti then st.bestMulti = k end
    if state.combo > st.bestCombo then st.bestCombo = state.combo end
    if empty then st.boardClears = st.boardClears + 1 end

    ev.gained, ev.empty, ev.combo, ev.comboMiss = gained, empty, state.combo, state.comboMiss
    ev.parts = { place = placePts, clear = clearPts, mult2 = mult2, bonus = bonus }
    if state.offer[1] == 0 and state.offer[2] == 0 and state.offer[3] == 0 then
        self:DrawOffer(state)
        ev.refilled = true
    end
    state.over = not self:HasMove(state)
    ev.over = state.over
    return ev
end

-- ============================================================
-- Spielstand (02 §4)
-- ============================================================
local DIGITS = "0123456789abc"

local function EncodeRow(row)
    local t = {}
    for c = 1, Lg.SIZE do t[c] = DIGITS:sub(row[c] + 1, row[c] + 1) end
    return table.concat(t)
end

local function DecodeRow(s)
    if type(s) ~= "string" or #s ~= Lg.SIZE then return nil end
    local row = {}
    for c = 1, Lg.SIZE do
        local v = DIGITS:find(s:sub(c, c), 1, true)
        if not v then return nil end
        row[c] = v - 1
    end
    return row
end

local function Int(v, lo, hi)
    return type(v) == "number" and v == math.floor(v) and v >= (lo or 0) and v <= (hi or 2147483647)
end

local STAT_KEYS = { "pieces", "cells", "lines", "bestMulti", "bestCombo", "boardClears" }
Lg.STAT_KEYS = STAT_KEYS

function Lg:Snapshot(state)
    local rows = {}
    for r = 1, Lg.SIZE do rows[r] = EncodeRow(state.cells[r]) end
    local stats = {}
    for _, k in ipairs(STAT_KEYS) do stats[k] = state.stats[k] end
    return { saveVersion = Lg.SAVE_VERSION, rng = state.rng, cells = rows,
        offer = { state.offer[1], state.offer[2], state.offer[3] }, score = state.score, combo = state.combo,
        comboMiss = state.comboMiss, stats = stats }
end

--- Prüft die Form eines Spielstands (ohne Journal/Beleg; das prüft die Engine).
function Lg:ValidateSave(save)
    if type(save) ~= "table" or save.saveVersion ~= Lg.SAVE_VERSION then return false end
    if not Int(save.rng, 1, Lg.MOD - 1) or not Int(save.score) or not Int(save.combo) or not Int(save.comboMiss, 0, Lg.COMBO_GRACE - 1)
        or (save.combo == 0 and save.comboMiss ~= 0) then return false end
    if save.seconds ~= nil and not Int(save.seconds) then return false end
    if type(save.cells) ~= "table" or type(save.offer) ~= "table" or type(save.stats) ~= "table" then return false end
    for r = 1, Lg.SIZE do
        local row = DecodeRow(save.cells[r])
        if not row then return false end
        for c = 1, Lg.SIZE do if row[c] > #Lg.FAMILIES then return false end end
    end
    local any = false
    for i = 1, 3 do
        local id = save.offer[i]
        if not Int(id, 0, Lg.PIECE_COUNT) then return false end
        if id > 0 then any = true end
    end
    if not any then return false end
    for _, k in ipairs(STAT_KEYS) do if not Int(save.stats[k]) then return false end end
    return true
end

function Lg:Restore(save)
    if not self:ValidateSave(save) then return nil end
    local cells = {}
    for r = 1, Lg.SIZE do cells[r] = DecodeRow(save.cells[r]) end
    local stats = {}
    for _, k in ipairs(STAT_KEYS) do stats[k] = save.stats[k] end
    local state = { cells = cells, rng = save.rng, offer = { save.offer[1], save.offer[2], save.offer[3] },
        score = save.score, combo = save.combo, comboMiss = save.comboMiss, stats = stats, over = false }
    state.over = not self:HasMove(state)
    return state
end

--- GAME_RESULT-Daten einer beendeten Partie (GDD §6.1).
function Lg:ResultData(state, runId, seconds)
    local stats = {}
    for _, k in ipairs(STAT_KEYS) do stats[k] = state.stats[k] end
    stats.seconds = math.max(0, math.floor(seconds or 0))
    return { gameId = "RUNEPUZZLE", runId = runId, ruleVersion = Lg.RULE_VERSION, difficulty = "normal",
        result = "LOSS", score = state.score, stats = stats }
end

--- Plausibilität eines Ergebnisses (Vertrag, 02 §5).
function Lg:ValidResult(data)
    local st = type(data) == "table" and data.stats
    if type(st) ~= "table" or data.ruleVersion ~= Lg.RULE_VERSION or data.result ~= "LOSS"
        or data.difficulty ~= "normal" or not Int(data.score) then return false end
    for _, k in ipairs(STAT_KEYS) do if not Int(st[k]) then return false end end
    if not Int(st.seconds) then return false end
    if st.pieces < 1 or st.cells < st.pieces or st.cells > 9 * st.pieces or st.lines > 6 * st.pieces
        or st.bestMulti > 6 or st.bestMulti > st.lines or st.bestCombo > st.lines or st.boardClears > st.pieces
        or st.boardClears > st.lines then return false end
    if data.score < st.cells or data.score > st.cells + st.lines * Lg.MAX_CLEAR_PER_LINE
        + st.boardClears * Lg.BOARD_CLEAR_BONUS then return false end
    if st.lines == 0 and data.score ~= st.cells then return false end
    return true
end

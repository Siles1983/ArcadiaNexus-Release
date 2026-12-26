-- ============================================================
--  Azeroth Jewels – Renderer.lua
--  Juwelierstube in Boralus (docs/GDD/AzerothJewels/01_GDD.md).
--  UI, Input, Animationen, Slot-Menü, Leiste der Kräfte, Dialoge. KEINE Spielregeln (Logic), KEIN Lifecycle (Engine).
--
--  Aufbau von hinten nach vorn: Werkstatt mit Kästchen, Zielleiste und Schildern (aj_workshop), Mulden mit Klickfläche,
--  Juwelen, Hindernisse und Markierungen, Wirkungen, fliegende Punkte, Rahmen mit Kopfzeile. Dialoge liegen darüber.
--  Feld und Stein sind getrennt: Der Knopf mit der Mulde bleibt liegen, nur das Bild des Steins bewegt sich um seine Mitte.
--
--  Zeit: Die Engine wartet auf den Rückruf jedes Schritts und nimmt so lange keine Eingabe an, im Zeitmodus läuft die Uhr
--  dabei weiter. Schritte laufen darum über StartStep und dürfen nicht länger werden. Alles andere (Splitter, Wirkung der
--  Kräfte, Nachfedern) läuft daneben und bekommt nie einen Rückruf der Engine. _ClearBoard räumt alles ab.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AJ_Renderer = {}
local R = ArcadiaNexus.AJ_Renderer

local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\AzerothJewels\\assets\\"
local LOGO   = ASSETS .. "aj_logo"
local WHITE  = "Interface\\Buttons\\WHITE8X8"
local FONT   = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- ============================================================
-- CFG – alle Maße in Spiel-px. Lagen im Fenster gelten ab der Ecke oben links der Öffnung (560 × 436).
-- ============================================================
local CFG = {
    canvas_w = 600, canvas_h = 498,
    field_x  = 20,  field_y  = 36, field_w = 560, field_h = 436,
    frame_w  = 620, frame_h  = 514,
    head_y   = 243, hint_y   = 226,      -- Kopfzeile, ab Mitte der Leinwand

    board_x  = 8,   board_y  = 36, board = 392,
    gem      = 0.92,                     -- Anteil des Felds
    logo     = 340,

    goal_x   = 8,   goal_y   = 3,  goal_w = 392, goal_h = 25,
    goal_icon = 20, goal_item = 78,      -- breitestes Sammelziel; sieben Ziele bekommen je 56 px

    sign_x   = 485,                      -- Schilder, Kombo: Mitte
    moves_lbl_y = 15, moves_y = 38, score_y = 79, time_y = 115, combo_y = 272,

    power    = 44, power_glow = 64,
    powers   = { { 414, 142 }, { 463, 142 }, { 512, 142 }, { 438, 192 }, { 487, 192 } },

    figure_x = 425, figure_y = 312, figure = 120,

    -- Zeiten der Schritte, auf die die Engine wartet (Konzept §6)
    swap_t   = 0.20, invalid_t = 0.18, fade_t = 0.18, wild_t = 0.50, fall_t = 0.22,
    -- Zeiten daneben
    shard_t  = 0.45, power_t = 0.50, bounce_t = 0.14, gather_t = 0.75, spread_t = 0.25,
    cheer_t  = 1.5,  result_t = 0.8,

    dd_w = 120, chk_size = 26, btn_w = 144, btn_h = 32,
}

local GEM_ART = { "aj_gem_red", "aj_gem_green", "aj_gem_blue", "aj_gem_yellow", "aj_gem_purple", "aj_gem_white", "aj_gem_cyan" }
local OB_ART  = { ICE = "aj_ice", STONE = "aj_stone", LOCKED = "aj_cage" }

-- Splitter tragen die Farbe ihres Steins
local SHARD_COLOR = {
    { 0.95, 0.22, 0.25 }, { 0.25, 0.80, 0.38 }, { 0.30, 0.48, 1.00 }, { 1.00, 0.80, 0.22 },
    { 0.70, 0.35, 0.92 }, { 1.00, 0.95, 0.90 }, { 0.20, 0.72, 0.74 },
    WILD = { 1.00, 0.88, 0.55 }, ICE = { 0.80, 0.95, 1.00 }, STONE = { 0.50, 0.53, 0.60 },
}
-- Eckwinkel beim Zielen
local TARGET_COLOR = {
    fire = { 1.00, 0.55, 0.24 }, frost = { 0.47, 0.82, 1.00 }, chain = { 1.00, 0.92, 0.43 }, bomb = { 1.00, 0.75, 0.35 },
}
local DRAG_COLOR = { 0.45, 1.00, 0.55 }

-- Wirkungen: Bild, Überblendung, höchstens so viele zugleich
local FX = {
    shard = { "aj_fx_shard", "BLEND", 36 },
    fire  = { "aj_fx_fire",  "ADD",   5 },
    frost = { "aj_fx_frost", "ADD",   1 },
    bolt  = { "aj_fx_bolt",  "ADD",   12 },
    blast = { "aj_fx_blast", "BLEND", 1 },
    beam  = { "aj_fx_beam",  "ADD",   3 },
}
local PRELOAD = { "aj_jeweler_happy", "aj_jeweler_shocked", "aj_ice", "aj_ice_cracked", "aj_stone", "aj_cage", "aj_gem_wild",
    "aj_select", "aj_target", "aj_sparkle" }

-- ============================================================
-- STATE
-- ============================================================
R.frame          = nil
R._canvas        = nil
R._fieldFrame    = nil
R._controlsFrame = nil
R._logoTex       = nil
R._timerCheckbox = nil
R._startBtn      = nil
R._exitBtn       = nil
R.state          = "IDLE"

R._board         = nil
R._slots         = {}     -- fester Vorrat, höchstens 64 Felder
R._cells         = {}     -- [Zeile][Spalte] → Eintrag aus _slots
R._cellSize      = 49
R._cols          = 0
R._rows          = 0
R._selected      = nil
R._drag          = nil
R._gsRef         = nil

R._targeting     = nil    -- gewählte Kraft beim Zielen
R._aim           = nil    -- Kraft, Feld und Achse, nur während der Engine-Aufruf läuft
R._highlighted   = {}
R._hintCells     = {}     -- Zug-Hilfe: funkelnde Felder

R._puButtons     = {}
R._slotMenu      = nil
R._fxPool        = {}
R._fxLive        = {}

local _fxGuard     = ArcadiaNexus.TimerGuard.New()
local _resultGuard = ArcadiaNexus.TimerGuard.New()
local _moodGuard   = ArcadiaNexus.TimerGuard.New()
local _stepLoop    = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_AJ_Renderer_AnimLoop")
local _settleLoop  = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_AJ_Renderer_SettleLoop")
local _hintLoop    = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_AJ_Renderer_HintLoop")
local _dragLoop    = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_AJ_Renderer_DragLoop")

local function Loc()
    return ArcadiaNexus.GetLocaleTable("AZEROTHJEWELS")
end

local function Logic()
    return ArcadiaNexus.AJ_Logic
end

local function SetArt(tex, name) tex:SetTexture(ASSETS .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

local function Label(parent, size, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetFont(FONT, size, flags or "")
    return fs
end

local function GemArt(gemType)
    return gemType == Logic().WILD and "aj_gem_wild" or GEM_ART[gemType]
end

local function ParseKey(key)
    local r, c = key:match("(%d+),(%d+)")
    return tonumber(r), tonumber(c)
end

function R:_CellAt(r, c) return self._cells[r] and self._cells[r][c] end

function R:_ReducedMotion()
    local S = ArcadiaNexus.AJ_Settings
    return S and S:Get("reducedMotion") == true
end

function R:_ImpactFxEnabled()
    if self:_ReducedMotion() then return false end
    local S = ArcadiaNexus.AJ_Settings
    return not S or S:Get("impactFx") ~= false
end

-- ============================================================
-- FLIEGENDE PUNKTE UND BILDRUCK
-- ============================================================
function R:_PlaceArea(ox, oy)
    local area = self._boardArea
    if not area then return end
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", self._fieldFrame, "TOPLEFT", CFG.board_x + (ox or 0), -CFG.board_y + (oy or 0))
end

function R:_StopImpactFx()
    self._shakeT = 0
    self._shakeAmp = 0
    self:_PlaceArea()
    for _, fs in ipairs(self._floatPool or {}) do
        fs:Hide()
        fs._live = false
    end
    if self._impactWatch then
        ArcadiaNexus.GameLoop.StopAnimation(self._impactWatch)
    end
end

function R:_EnsureImpactWatch()
    local board = self._board
    if not board then return end
    if not self._impactWatch then
        self._impactWatch = CreateFrame("Frame", nil, board)
    else
        self._impactWatch:SetParent(board)
    end
    -- Takt über GameLoop.Animate (PLAN_AUDIT_2026-11-22, G-06); _TickImpact stoppt ihn, wenn nichts mehr läuft.
    ArcadiaNexus.GameLoop.Animate(self._impactWatch, function(dt)
        R:_TickImpact(dt or 0.016)
    end, { maxDt = 0.25 })
end

function R:_TickImpact(dt)
    local active = false
    if (self._shakeT or 0) > 0 then
        active = true
        self._shakeT = self._shakeT - dt
        if self._shakeT <= 0 then
            self._shakeT = 0
            self._shakeAmp = 0
            self:_PlaceArea()
        else
            local t = self._shakeT
            local amp = (self._shakeAmp or 0) * (t / 0.16)
            local ox = math.sin(t * 62) * amp
            local oy = math.cos(t * 51) * amp * 0.55
            self:_PlaceArea(ox, oy)
        end
    end
    for _, fs in ipairs(self._floatPool or {}) do
        if fs._live then
            active = true
            fs._t = (fs._t or 0) + dt
            local u = fs._t / 0.70
            if u >= 1 then
                fs._live = false
                fs:Hide()
            else
                local rise = 28 * u
                fs:ClearAllPoints()
                fs:SetPoint("CENTER", self._board, "TOPLEFT", fs._x, fs._y + rise)
                fs:SetAlpha(1 - u * u)
            end
        end
    end
    if not active and self._impactWatch then
        ArcadiaNexus.GameLoop.StopAnimation(self._impactWatch)
        self:_PlaceArea()
    end
end

function R:_MatchCentroid(keys)
    local n, sr, sc = 0, 0, 0
    if keys then
        for key in pairs(keys) do
            local r, c = ParseKey(key)
            if r and c then
                sr, sc, n = sr + r, sc + c, n + 1
            end
        end
    end
    if n == 0 then return self._board:GetWidth() / 2, -self._board:GetHeight() / 2 end
    return self:_CellCenter(sr / n, sc / n)
end

function R:_SpawnFloatScore(gained, combo, keys)
    if not self._board or not gained or gained <= 0 then return end
    self._floatPool = self._floatPool or {}
    local fs
    for i = 1, #self._floatPool do
        if not self._floatPool[i]._live then
            fs = self._floatPool[i]
            break
        end
    end
    if not fs then
        if #self._floatPool >= 8 then
            fs = self._floatPool[1]
        else
            fs = self._textFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            self._floatPool[#self._floatPool + 1] = fs
        end
    end
    local Format = ArcadiaNexus.Format
    local x, y = self:_MatchCentroid(keys)
    fs._live, fs._t, fs._x, fs._y = true, 0, x, y
    fs:SetText("+" .. (Format and Format.Score(gained) or tostring(gained)))
    if (combo or 1) >= 3 then
        fs:SetTextColor(1, 0.55, 0.15)
    else
        fs:SetTextColor(1, 0.85, 0.25)
    end
    fs:SetAlpha(1)
    fs:ClearAllPoints()
    fs:SetPoint("CENTER", self._board, "TOPLEFT", x, y)
    fs:Show()
end

function R:_ShakeBoard(amp)
    self._shakeAmp = math.max(self._shakeAmp or 0, amp or 2)
    self._shakeT = 0.16
end

function R:ShowImpactFx(gained, combo, keys)
    if not self:_ImpactFxEnabled() then return end
    if (gained or 0) > 0 then
        self:_SpawnFloatScore(gained, combo, keys)
    end
    if (combo or 1) >= 2 or (gained or 0) >= 400 then
        self:_ShakeBoard(2 + math.min(4, combo or 1))
    end
    self:_EnsureImpactWatch()
end

-- ============================================================
-- WIRKUNGEN – laufen neben den Schritten, sperren nichts
-- ============================================================
--- Legt ein Bild aus dem Vorrat an und zeichnet es über draw(tex, u) mit u von 0 bis 1. Ist der Vorrat leer, entfällt es.
function R:_StartFx(kind, delay, dur, draw)
    local def, pool = FX[kind], self._fxPool[kind] or {}
    self._fxPool[kind] = pool
    local tex
    for _, t in ipairs(pool) do
        if not t._live then tex = t; break end
    end
    if not tex then
        if #pool >= def[3] then return false end
        if kind == "bolt" then
            tex = self._fxFrame:CreateLine(nil, "ARTWORK")
            SetArt(tex, def[1])
        else
            tex = Art(self._fxFrame, "ARTWORK", def[1])
        end
        tex:SetBlendMode(def[2])
        pool[#pool + 1] = tex
    end
    tex._live = true
    tex:Hide()
    self._fxLive[#self._fxLive + 1] = { tex = tex, t = -delay, dur = dur, draw = draw }
    if #self._fxLive == 1 then
        ArcadiaNexus.GameLoop.Animate(self._fxFrame, function(dt) return R:_TickFx(dt) end)
    end
    return true
end

function R:_TickFx(dt)
    local live = self._fxLive
    for i = #live, 1, -1 do
        local fx = live[i]
        fx.t = fx.t + dt
        if fx.t >= fx.dur then
            fx.tex:Hide()
            fx.tex._live = false
            table.remove(live, i)
        elseif fx.t >= 0 then
            fx.draw(fx.tex, fx.t / fx.dur)
            fx.tex:Show()
        end
    end
    return #live > 0
end

function R:_StopFx()
    for _, fx in ipairs(self._fxLive) do
        fx.tex:Hide()
        fx.tex._live = false
    end
    self._fxLive = {}
    if self._fxFrame then ArcadiaNexus.GameLoop.StopAnimation(self._fxFrame) end
end

--- Mitte eines Felds, ab der Ecke oben links des Bretts
function R:_CellCenter(r, c)
    local cs = self._cellSize
    return (c - 0.5) * cs, -(r - 0.5) * cs
end

--- Drei Splitter in der Farbe des Steins. Sind schon zu viele unterwegs, springt er ohne Splitter.
function R:_SpawnShards(cell, color)
    local free = FX.shard[3]
    for _, tex in ipairs(self._fxPool.shard or {}) do
        if tex._live then free = free - 1 end
    end
    if free < 3 or not color then return end
    local board, cs = self._board, self._cellSize
    local x, y = self:_CellCenter(cell._row, cell._col)
    self._shardTurn = ((self._shardTurn or 0) + 1.7) % (2 * math.pi)
    for i = 1, 3 do
        local a = self._shardTurn + i * 2 * math.pi / 3
        local speed = cs * (1.7 + 0.35 * i)
        local vx, vy, size = math.cos(a) * speed, math.sin(a) * speed + cs, cs * (0.30 + 0.05 * i)
        self:_StartFx("shard", 0, CFG.shard_t, function(tex, u)
            local t = u * CFG.shard_t
            tex:SetSize(size, size)
            tex:SetVertexColor(color[1], color[2], color[3])
            tex:SetRotation(a + 6 * t)
            tex:SetAlpha(1 - u * u)
            tex:SetPoint("CENTER", board, "TOPLEFT", x + vx * t, y + vy * t - 9 * cs * t * t)
        end)
    end
end

--- Ein Bild, das an einer Stelle aufgeht und verblasst
function R:_Burst(kind, x, y, size, delay)
    self:_StartFx(kind, delay, CFG.power_t - delay, function(tex, u)
        local px = size * (0.55 + 0.45 * u * (2 - u))
        tex:SetSize(px, px)
        tex:SetAlpha(u < 0.35 and 1 or (1 - u) / 0.65)
        tex:SetPoint("CENTER", self._board, "TOPLEFT", x, y)
    end)
end

local POWER_FX = {}

function POWER_FX.fire(self, aim)
    for i, d in ipairs({ { 0, 0 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
        if self:_CellAt(aim.row + d[1], aim.col + d[2]) then
            local x, y = self:_CellCenter(aim.row + d[1], aim.col + d[2])
            self:_Burst("fire", x, y, self._cellSize * 1.4, i == 1 and 0 or 0.05)
        end
    end
end

function POWER_FX.bomb(self, aim)
    local x, y = self:_CellCenter(aim.row, aim.col)
    self:_Burst("blast", x, y, self._cellSize * 4, 0)
end

-- Der Reifstreifen läuft von links nach rechts (bei Spalten von oben nach unten) auf und verblasst dann.
function POWER_FX.frost(self, aim)
    local cs, board = self._cellSize, self._board
    local column = aim.axis == "col"
    local long, wide = cs * (column and self._rows or self._cols), cs * 1.6
    local x, y = self:_CellCenter(aim.row, aim.col)
    self:_StartFx("frost", 0, CFG.power_t, function(tex, u)
        local run = math.min(1, math.max(0.05, u / 0.4))
        if column then
            tex:SetTexCoord(0, 1, run, 1, 0, 0, run, 0)          -- Bild um 90 Grad gedreht: links liegt oben
            tex:SetSize(wide, long * run)
            tex:SetPoint("TOPLEFT", board, "TOPLEFT", x - wide / 2, 0)
        else
            tex:SetTexCoord(0, run, 0, 1)
            tex:SetSize(long * run, wide)
            tex:SetPoint("TOPLEFT", board, "TOPLEFT", 0, y + wide / 2)
        end
        tex:SetAlpha(u < 0.45 and 1 or (1 - u) / 0.55)
    end)
end

-- Der Blitz springt vom gewählten Stein immer zum nächstgelegenen, der noch fehlt.
function POWER_FX.chain(self, aim, keys)
    local open = {}
    for key in pairs(keys) do
        local r, c = ParseKey(key)
        if not (r == aim.row and c == aim.col) then open[#open + 1] = { r, c } end
    end
    table.sort(open, function(a, b)
        if a[1] ~= b[1] then return a[1] < b[1] end
        return a[2] < b[2]
    end)
    local hops, r, c = math.min(#open, FX.bolt[3]), aim.row, aim.col
    for i = 1, hops do
        local best, dist
        for k, rc in ipairs(open) do
            local d = (rc[1] - r) ^ 2 + (rc[2] - c) ^ 2
            if not dist or d < dist then best, dist = k, d end
        end
        local nextCell = table.remove(open, best)
        local x1, y1 = self:_CellCenter(r, c)
        local x2, y2 = self:_CellCenter(nextCell[1], nextCell[2])
        local delay = 0.2 * (i - 1) / hops
        self:_StartFx("bolt", delay, CFG.power_t - delay, function(line, u)
            line:SetThickness(self._cellSize * 0.9)
            line:SetStartPoint("TOPLEFT", self._board, x1, y1)
            line:SetEndPoint("TOPLEFT", self._board, x2, y2)
            line:SetAlpha(1 - u * u)
        end)
        r, c = nextCell[1], nextCell[2]
    end
end

--- Lichtstrahl vom oberen Rand der Öffnung bis zum Feld
function R:_Beam(r, c)
    local cs, x, y = self._cellSize, self:_CellCenter(r, c)
    local top, bottom = CFG.board_y, y - cs / 2
    self:_StartFx("beam", 0, CFG.power_t, function(tex, u)
        tex:SetSize(cs * 1.3 * (0.4 + 0.6 * math.sin(math.min(1, u * 2.5) * math.pi / 2)), top - bottom)
        tex:SetPoint("TOP", self._board, "TOPLEFT", x, top)
        tex:SetAlpha(u < 0.5 and 1 or (1 - u) * 2)
    end)
end

-- ============================================================
-- FELDER
-- ============================================================
--- Stein im Feld: Versatz ab der Mulde und Größe um die eigene Mitte
function R:_PlaceGem(cell, dx, dy, scale)
    local x, y = self:_CellCenter(cell._row, cell._col)
    local size = self._cellSize * CFG.gem * (scale or 1)
    cell._gem:SetSize(size, size)
    cell._gem:SetPoint("CENTER", self._board, "TOPLEFT", x + (dx or 0), y + (dy or 0))
end

local function SetGem(cell, gemType)
    cell._type = gemType
    if not gemType then
        cell._gem:Hide()
        cell._flash:Hide()
        return
    end
    local art = GemArt(gemType)
    if cell._art ~= art then
        cell._art = art
        SetArt(cell._gem, art)
        SetArt(cell._flash, art)
    end
    cell._gem:SetAlpha(1)
    cell._gem:Show()
end

local function SetCover(cell, ob)
    cell._ob = ob
    if ob then
        SetArt(cell._cover, OB_ART[ob])
        cell._cover:SetAlpha(1)
    end
    cell._cover:SetShown(ob ~= nil)
    cell._gem:SetDrawLayer("ARTWORK", ob == "ICE" and 1 or 0)     -- fallende Steine gleiten hinter dem eingefrorenen durch
end

--- Alle Steine genau in ihre Mulde, auch wenn ein Wackeln oder Nachfedern mittendrin endet
function R:_SettleGems()
    for r = 1, self._rows do
        for c = 1, self._cols do
            local cell = self:_CellAt(r, c)
            if cell then
                self:_PlaceGem(cell)
                cell._gem:SetAlpha(1)
                cell._gem:SetDrawLayer("ARTWORK", cell._ob == "ICE" and 1 or 0)
                cell._flash:Hide()
            end
        end
    end
end

--- Ein Schritt, auf den die Engine wartet. Ein laufender wird vorher sauber beendet.
local function StartStep(tickFn)
    _stepLoop:Stop()
    _settleLoop:Stop()
    R:_SettleGems()
    _stepLoop:Start(tickFn, { maxDt = 0.1 })
end

function R:_MakeSlot()
    local board = self._board
    local cell = CreateFrame("Button", nil, board)
    cell:SetFrameLevel(board:GetFrameLevel() + 1)
    cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cell:RegisterForDrag("LeftButton")
    Art(cell, "BACKGROUND", "aj_cell"):SetAllPoints(cell)

    cell._gem = Art(self._gemLayer, "ARTWORK")
    cell._flash = Art(self._gemLayer, "OVERLAY")
    cell._flash:SetAllPoints(cell._gem)
    cell._flash:SetBlendMode("ADD")
    cell._cover = Art(self._markLayer, "ARTWORK", nil, 0)
    cell._select = Art(self._markLayer, "ARTWORK", "aj_select", 1)
    cell._target = Art(self._markLayer, "ARTWORK", "aj_target", 2)
    cell._target:SetBlendMode("ADD")
    for _, tex in ipairs({ cell._cover, cell._select, cell._target }) do tex:SetAllPoints(cell) end
    cell._spark = Art(self._markLayer, "OVERLAY", "aj_sparkle")
    cell._spark:SetBlendMode("ADD")

    cell:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "LeftButton" then R._skipClick = false end
    end)
    cell:SetScript("OnDragStart", function(btn)
        if R._targeting then return end
        R:_BeginGemDrag(btn._row, btn._col)
    end)
    cell:SetScript("OnDragStop", function() R:_FinishGemDrag() end)
    cell:SetScript("OnClick", function(btn, mouseButton)
        if R._skipClick then
            R._skipClick = false
            return
        end
        if R._drag then return end
        local E = ArcadiaNexus.AJ_Engine
        if not E then return end
        local shift = IsShiftKeyDown()
        -- Die Engine nennt beim Entfernen die Kraft nicht. Sie ruft AnimatePowerUpRemoval noch in diesem Aufruf auf.
        if R._targeting and mouseButton ~= "RightButton" then
            R._aim = { id = R._targeting, row = btn._row, col = btn._col, axis = shift and "col" or "row" }
        end
        E:OnCellClick(btn._row, btn._col, mouseButton, shift)
        R._aim = nil
    end)
    cell:SetScript("OnEnter", function(btn)
        if R._drag then
            R:_ShowDragHover(btn._row, btn._col)
            return
        end
        R:_ShowTargetPreview(btn._row, btn._col)
    end)
    cell:SetScript("OnLeave", function()
        if R._targeting then R:_ClearHighlights() end
    end)
    return cell
end

local function HideSlot(cell)
    cell:Hide()
    SetGem(cell, nil)
    SetCover(cell, nil)
    cell._select:Hide()
    cell._target:Hide()
    cell._spark:Hide()
end

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    if not self.frame then return end
    self:_CreateFieldFrame()
    self:_CreateBoard()
    self:_CreateBorder()
    self:_CreateHUD()
    self:_CreatePowerUpBar()
    self:_CreateFigure()
    self:_CreateSlotMenu()
    self:_CreateLevelMap()
    self:_CreateControls()
    self:_CreateKeyFrame()
    self:EnterIdleState()
end

function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end

    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_AJ_Container",
        designW   = CFG.canvas_w,
        designH   = CFG.canvas_h,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    ArcadiaNexus._ajContainer = f

    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide("AZEROTHJEWELS", ArcadiaNexus.AJ_Engine, function(E)
            if E.state ~= "IDLE" then
                return E:SaveAndPause()
            end
        end)
        if R.state == "MENU" or R.state == "MAP" then
            R:EnterIdleState()
        end
        if R.state == "IDLE" then R:_ResetMood() end
    end)
end

function R:_CreateFieldFrame()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    -- Vorab laden: Die Bilder liegen einmal verdeckt hinter der deckenden Werkstatt, so wartet kein Wechsel auf eine Datei.
    local names = {}
    for _, name in ipairs(PRELOAD) do names[#names + 1] = name end
    for _, name in ipairs(GEM_ART) do names[#names + 1] = name end
    for _, def in pairs(FX) do names[#names + 1] = def[1] end
    for _, name in ipairs(names) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "aj_workshop", 0):SetAllPoints(field)

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.board_x + CFG.board / 2 - CFG.field_w / 2,
        y = CFG.field_h / 2 - CFG.board_y - CFG.board / 2,
    })
end

--- Das Kästchen schneidet am Rand ab, neue Steine kommen darum unter der Kante hervor. Beschnitten werden nur Kind-Rahmen.
function R:_CreateBoard()
    if self._board then return end
    local field = self._fieldFrame
    local level = field:GetFrameLevel()
    local function Layer(parent, lift)
        local f = CreateFrame("Frame", nil, parent)
        f:SetFrameLevel(level + lift)
        return f
    end

    local area = Layer(field, 1)
    area:SetSize(CFG.board, CFG.board)
    self._boardArea = area
    self:_PlaceArea()

    local clip = Layer(area, 1)
    clip:SetAllPoints(area)
    clip:SetClipsChildren(true)

    local board = Layer(clip, 2)
    board:SetSize(CFG.board, CFG.board)
    board:SetPoint("CENTER", area, "CENTER", 0, 0)
    self._board = board
    self._gemLayer = Layer(board, 4)
    self._gemLayer:SetAllPoints(board)
    self._markLayer = Layer(board, 5)
    self._markLayer:SetAllPoints(board)

    -- Wirkungen und fliegende Punkte dürfen über das Kästchen hinaus
    self._fxFrame = Layer(field, 8)
    self._fxFrame:SetAllPoints(field)
    self._textFrame = Layer(field, 9)
    self._textFrame:SetAllPoints(field)
end

--- Gemalter Rahmen um das ganze Fenster. Die zweizeilige Kopfzeile steht auf dem dunklen Feld im oberen Band.
function R:_CreateBorder()
    if self._borderFrame then return end
    local canvas = self._canvas
    local bf = CreateFrame("Frame", nil, canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 12)
    self._borderFrame = bf

    Art(bf, "ARTWORK", "aj_frame"):SetAllPoints(bf)

    self._headFS = Label(bf, 13)
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetTextColor(0.941, 0.851, 0.627)
    self._hintFS = Label(bf, 11)
    self._hintFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.hint_y)
    self._hintFS:SetTextColor(0.80, 0.77, 0.68)
    for _, fs in ipairs({ self._headFS, self._hintFS }) do fs:SetWidth(CFG.field_w) end
end

-- ESC bricht Targeting ab (nur im Targeting-Modus aktiv)
function R:_CreateKeyFrame()
    local kf = CreateFrame("Frame", nil, self._canvas)
    kf:SetAllPoints(self._canvas)
    kf:EnableKeyboard(false)
    ArcadiaNexus.UI.SetKeyPropagation(kf, true)   -- gleich beim Kampfwächter anmelden (N-041)
    kf:SetScript("OnKeyDown", function(frame, key)
        if ArcadiaNexus.UI.DialogTakesKey(frame, key) then return end
        if key == "ESCAPE" and R._targeting then
            ArcadiaNexus.UI.SetKeyPropagation(frame, false)
            local E = ArcadiaNexus.AJ_Engine
            if E then E:CancelTargeting() end
        else
            ArcadiaNexus.UI.SetKeyPropagation(frame, true)
        end
    end)
    self._keyFrame = kf
end

-- ============================================================
-- JUWELIER
-- ============================================================
function R:_CreateFigure()
    if self._figureFrame then return end
    local field = self._fieldFrame
    local f = CreateFrame("Frame", nil, field)
    f:SetSize(CFG.figure, CFG.figure)
    f:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.figure_x, -CFG.figure_y)
    f:SetFrameLevel(field:GetFrameLevel() + 2)
    self._figureFrame = f
    self._figure = Art(f, "ARTWORK")
    self._figure:SetAllPoints(f)
    self:_UpdateMood()
end

--- Ausgang des Levels vor Begeisterung über eine Kombo vor knappen Zügen oder knapper Zeit, sonst prüfend.
function R:_UpdateMood()
    local mood = self._endMood or self._cheer and "happy" or self._late and "shocked" or "check"
    if not self._figure or mood == self._mood then return end
    self._mood = mood
    SetArt(self._figure, "aj_jeweler_" .. mood)
end

function R:_ResetMood()
    _moodGuard:Cancel()
    self._endMood, self._cheer, self._late = nil, nil, nil
    self:_UpdateMood()
end

function R:_Cheer()
    _moodGuard:Cancel()
    self._cheer = true
    self:_UpdateMood()
    _moodGuard:After(CFG.cheer_t, function()
        R._cheer = nil
        R:_UpdateMood()
    end)
end

-- ============================================================
-- KOPFZEILE, SCHILDER, ZIELLEISTE
-- ============================================================
local SIGN = { 0.941, 0.851, 0.627 }

function R:_CreateHUD()
    local field = self._fieldFrame
    if self._goalFrame then return end

    -- Schilder und Zielleiste sind in der Werkstatt gemalt, hier kommt nur die Schrift darauf.
    local function Sign(y, size)
        local fs = Label(field, size)
        fs:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -y)
        fs:SetTextColor(SIGN[1], SIGN[2], SIGN[3])
        fs:Hide()
        return fs
    end
    self._movesLbl = Sign(CFG.moves_lbl_y, 11)
    self._movesFS  = Sign(CFG.moves_y, 24)
    self._scoreFS  = Sign(CFG.score_y, 13)
    self._timeFS   = Sign(CFG.time_y, 13)

    local goal = CreateFrame("Frame", nil, field)
    goal:SetSize(CFG.goal_w, CFG.goal_h)
    goal:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.goal_x, -CFG.goal_y)
    goal:SetFrameLevel(field:GetFrameLevel() + 1)
    goal:Hide()
    self._goalFrame = goal

    local function Meter(parent, inset)
        local bg = parent:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture(WHITE)
        bg:SetVertexColor(0.07, 0.05, 0.05, 0.9)
        bg:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", inset, 3)
        bg:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, 3)
        bg:SetHeight(2)
        local bar = parent:CreateTexture(nil, "ARTWORK")
        bar:SetTexture(WHITE)
        bar:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT", 0, 0)
        bar:SetHeight(2)
        return bar
    end

    -- Punkteziel
    local score = CreateFrame("Frame", nil, goal)
    score:SetAllPoints(goal)
    score._fs = Label(score, 12)
    score._fs:SetPoint("CENTER", score, "CENTER", 0, 2)
    score._fs:SetTextColor(SIGN[1], SIGN[2], SIGN[3])
    score._bar = Meter(score, 5)
    self._goalScore = score

    -- Sammelziele: Stein, Zähler, Balken
    self._goalItems = {}
    for i = 1, 7 do
        local item = CreateFrame("Frame", nil, goal)
        item._tex = Art(item, "ARTWORK")
        item._tex:SetSize(CFG.goal_icon, CFG.goal_icon)
        item._tex:SetPoint("LEFT", item, "LEFT", 4, 2)
        item._flash = Art(item, "OVERLAY")
        item._flash:SetAllPoints(item._tex)
        item._flash:SetBlendMode("ADD")
        item._flash:SetAlpha(0)
        item._fs = Label(item, 11)
        item._fs:SetPoint("CENTER", item, "CENTER", 11, 2)
        item._fs:SetTextColor(SIGN[1], SIGN[2], SIGN[3])
        item._bar = Meter(item, 5)
        item:Hide()
        self._goalItems[i] = item
    end

    local comboFS = Label(self._textFrame, 20, "OUTLINE")
    comboFS:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -CFG.combo_y)
    comboFS:SetTextColor(1, 0.84, 0.35)
    comboFS:Hide()
    self._comboFS = comboFS
end

function R:_SetHudShown(shown)
    for _, w in ipairs({ self._movesLbl, self._movesFS, self._scoreFS, self._timeFS, self._goalFrame }) do
        w:SetShown(shown)
    end
    if not shown then self:HideCombo() end
end

function R:_SetHead(text)
    if self._headFS then self._headFS:SetText(text or "") end
end

function R:UpdateHUD(gs)
    if not gs then return end
    local L      = Loc()
    local Format = ArcadiaNexus.Format

    local head
    if gs.endless then
        head = L["lbl_endless"] .. ": " .. tostring(gs.endlessWave or 1)
    else
        head = L["lbl_level"] .. " " .. gs.level .. "/" .. ArcadiaNexus.AJ_Levels.COUNT
        if (gs.mapBestStars or 0) > 0 then
            head = head .. " " .. string.format(L["slot_stars"], gs.mapBestStars)
        end
    end
    self:_SetHead(head .. " · " .. (L["diff_" .. (gs.difficulty or "easy")] or "") .. " · "
        .. L["lbl_highscore"] .. " " .. Format.Score(gs.highScore or 0))

    local moves = gs.movesLeft
    self._movesLbl:SetText(L["lbl_moves"])
    self._movesFS:SetText(tostring(moves))
    if moves <= 3 then self._movesFS:SetTextColor(1, 0.27, 0.27)
    elseif moves <= 7 then self._movesFS:SetTextColor(1, 1, 0)
    else self._movesFS:SetTextColor(1, 0.914, 0.69) end

    self._scoreFS:SetText(L["lbl_score"] .. " " .. Format.Score(gs.score))

    local time = "--"
    if gs.timerActive then
        local level, r, g, b
        time, level, r, g, b = Format.SecondsWithUrgency(math.ceil(gs.timeLeft), { warn = 20, crit = 10, padMinutes = false })
        if level ~= "normal" then
            time = string.format("|cff%02x%02x%02x%s|r",
                math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), time)
        end
    end
    self._timeFS:SetText(L["lbl_time"] .. " " .. time)

    self._late = moves <= 3 or (gs.timerActive and math.ceil(gs.timeLeft) <= 10) or nil
    self:_UpdateMood()
    self:_UpdateGoalDisplay(gs)
end

local function SetMeter(bar, width, frac)
    bar:SetWidth(math.max(1, width * frac))
    if frac >= 1 then bar:SetVertexColor(0.30, 0.85, 0.40, 1)
    else bar:SetVertexColor(0.87, 0.70, 0.24, 1) end
end

function R:_UpdateGoalDisplay(gs)
    local Format = ArcadiaNexus.Format
    for _, item in ipairs(self._goalItems) do item:Hide() end
    self._goalScore:SetShown(gs.goalType == "SCORE")

    if gs.goalType == "SCORE" then
        local goal = gs.goalScore or 0
        self._goalScore._fs:SetText(string.format(Loc()["goal_score"], Format.Score(gs.score), Format.Score(goal)))
        SetMeter(self._goalScore._bar, CFG.goal_w - 10, goal > 0 and math.min(1, gs.score / goal) or 1)
        return
    end

    local goals = gs.goalCollect or {}
    local n = math.min(#goals, #self._goalItems)
    if n == 0 then return end
    local w = math.min(CFG.goal_item, math.floor(CFG.goal_w / n))
    local left = math.floor((CFG.goal_w - n * w) / 2)
    local prev, shown = self._collectShown or {}, {}
    for i = 1, n do
        local g, item = goals[i], self._goalItems[i]
        local raw = gs.collected[g.gemType] or 0
        local have = math.min(raw, g.amount)
        item:SetSize(w, CFG.goal_h)
        item:SetPoint("TOPLEFT", self._goalFrame, "TOPLEFT", left + (i - 1) * w, 0)
        SetArt(item._tex, GemArt(g.gemType))
        SetArt(item._flash, GemArt(g.gemType))
        item._fs:SetFont(FONT, w >= 65 and 11 or 9, "")
        item._fs:SetText(have >= g.amount and ("|cff44ff44" .. have .. "/" .. g.amount .. "|r") or (have .. "/" .. g.amount))
        SetMeter(item._bar, w - 10, g.amount > 0 and have / g.amount or 1)
        item:Show()
        shown[g.gemType] = raw
        if raw > (prev[g.gemType] or 0) then self:_PulseGoalItem(item) end
    end
    self._collectShown = shown
end

function R:_PulseGoalItem(item)
    if self:_ReducedMotion() then return end
    local t = 0
    -- Ein neuer Puls ersetzt den laufenden.
    ArcadiaNexus.GameLoop.Animate(item, function(dt)
        t = t + dt / 0.40
        item._flash:SetAlpha(t < 1 and 0.9 * (1 - t) or 0)
        return t < 1
    end)
end

-- ============================================================
-- LEISTE DER KRÄFTE
-- ============================================================
function R:_CreatePowerUpBar()
    if self._puBar then return end
    local field = self._fieldFrame
    local bar = CreateFrame("Frame", nil, field)
    bar:SetAllPoints(field)
    bar:SetFrameLevel(field:GetFrameLevel() + 2)
    bar:Hide()
    self._puBar = bar

    self._puButtons = {}
    for i, id in ipairs(ArcadiaNexus.AJ_PowerUps.ORDER) do
        local btn = CreateFrame("Button", nil, bar)
        btn:SetSize(CFG.power, CFG.power)
        btn:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.powers[i][1], -CFG.powers[i][2])
        btn._puId = id

        btn._glow = Art(btn, "BACKGROUND", "aj_power_glow")
        btn._glow:SetSize(CFG.power_glow, CFG.power_glow)
        btn._glow:SetPoint("CENTER", btn, "CENTER", 0, 0)
        btn._glow:SetBlendMode("ADD")
        btn._icon = Art(btn, "ARTWORK", "aj_power_" .. id)
        btn._icon:SetAllPoints(btn)

        -- Ladering: Ein angehaltener Cooldown zeigt den geladenen Teil des Messingrings
        local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
        cd:SetAllPoints(btn)
        cd:SetSwipeTexture(ASSETS .. "aj_power_ring", 1, 1, 1, 1)
        cd:SetReverse(true)
        cd:SetDrawEdge(false)
        cd:SetDrawBling(false)
        cd:SetHideCountdownNumbers(true)
        cd:EnableMouse(false)
        btn._cd = cd

        local top = CreateFrame("Frame", nil, btn)
        top:SetAllPoints(btn)
        top:SetFrameLevel(cd:GetFrameLevel() + 1)
        btn._rim = Art(top, "ARTWORK", "aj_power_ring")            -- grüner Rand: Diese Kraft zielt gerade
        btn._rim:SetAllPoints(btn)
        btn._rim:SetVertexColor(0.30, 1, 0.35)
        btn._rim:Hide()
        btn._count = Label(top, 14, "OUTLINE")
        btn._count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
        btn._count:SetTextColor(1, 0.84, 0)

        btn:SetScript("OnClick", function(b)
            local E = ArcadiaNexus.AJ_Engine
            if E then E:OnPowerUpClick(b._puId) end
        end)
        btn:SetScript("OnEnter", function(b)
            b._tipOn = true
            R:_ShowPowerUpTip(b)
        end)
        btn:SetScript("OnLeave", function(b)
            b._tipOn = false
            GameTooltip:Hide()
        end)
        self._puButtons[id] = btn
    end
end

function R:_ShowPowerUpTip(btn)
    if not btn or not GameTooltip then return end
    local loc = Loc()
    local id = btn._puId
    local name = loc["powerup_" .. id] or id
    GameTooltip:SetOwner(btn, "ANCHOR_TOP")
    GameTooltip:SetText(name, 1, 0.82, 0)
    GameTooltip:AddLine(loc["powerup_" .. id .. "_desc"] or "", 0.9, 0.9, 0.9, true)

    local PU = ArcadiaNexus.AJ_PowerUps
    local E  = ArcadiaNexus.AJ_Engine
    local info = PU and E and E.powerUps and PU:GetChargeInfo(E.powerUps, id)
    if info then
        local Format = ArcadiaNexus.Format
        if info.chargeType == "combo" then
            GameTooltip:AddLine(string.format(loc["powerup_charge_combo"],
                info.progress, info.target), 0.75, 0.75, 0.70)
        else
            GameTooltip:AddLine(string.format(loc["powerup_charge_score"],
                Format.Score(info.progress), Format.Score(info.target)), 0.75, 0.75, 0.70)
        end
        if info.full then
            GameTooltip:AddLine(loc["powerup_full"], 1, 0.82, 0.2)
        elseif info.chargeType == "combo" then
            GameTooltip:AddLine(string.format(loc["powerup_until_combo"], info.remain, name),
                0.45, 0.85, 1)
        else
            GameTooltip:AddLine(string.format(loc["powerup_until_score"],
                Format.Score(info.remain), name), 0.45, 0.85, 1)
        end
        GameTooltip:AddLine(string.format(loc["powerup_inv"], info.inv), 0.7, 0.7, 0.7)
        if info.inv > 0 then
            GameTooltip:AddLine(loc["powerup_ready"], 0.3, 1, 0.3)
            if info.needsTarget then
                GameTooltip:AddLine(loc["powerup_use_target"], 0.55, 0.9, 0.55)
            else
                GameTooltip:AddLine(loc["powerup_use_instant"], 0.55, 0.9, 0.55)
            end
        end
    end
    GameTooltip:Show()
end

local RING_DUR = 100
local function SetRingFraction(cd, frac)
    if frac <= 0 or frac >= 1 then
        cd:Clear()
        return
    end
    cd:SetCooldown(GetTime() - frac * RING_DUR, RING_DUR)
    cd:Pause()
end

function R:UpdatePowerUpBar(pu)
    if not pu then return end
    local PU = ArcadiaNexus.AJ_PowerUps
    for id, btn in pairs(self._puButtons) do
        local inv = pu.inv[id] or 0
        btn._icon:SetDesaturated(inv == 0)
        btn._glow:SetShown(inv > 0)
        btn._count:SetText(inv > 0 and tostring(inv) or "")
        btn._rim:SetShown(self._targeting == id)
        if inv >= PU.MAX_INVENTORY then
            btn._cd:Clear()
        else
            SetRingFraction(btn._cd, PU:GetProgressFraction(pu, id))
        end
        if btn._tipOn then
            self:_ShowPowerUpTip(btn)
        end
    end
end

--- Der Schein hinter dem Knopf pulst einmal, wenn eine Kraft voll geladen ist.
function R:OnPowerUpCharged(id)
    local btn = self._puButtons[id]
    if not btn or self:_ReducedMotion() then return end
    local t = 0
    ArcadiaNexus.GameLoop.Animate(btn, function(dt)
        t = math.min(1, t + dt / 0.5)
        local size = CFG.power_glow * (1 + 0.35 * math.sin(t * math.pi))
        btn._glow:SetSize(size, size)
        return t < 1
    end)
end

-- ============================================================
-- ZIELEN
-- ============================================================
function R:EnterTargetingMode(id)
    self._targeting = id
    self:_ClearHighlights()
    local L = Loc()
    self:ShowHint(id == "frost" and L["hint_targeting_frost"] or L["hint_targeting"])
    if self._keyFrame then self._keyFrame:EnableKeyboard(true) end
    for key, btn in pairs(self._puButtons) do btn._rim:SetShown(key == id) end
end

function R:ExitTargetingMode()
    self._targeting = nil
    self:_ClearHighlights()
    if self._keyFrame then self._keyFrame:EnableKeyboard(false) end
    local E = ArcadiaNexus.AJ_Engine
    if E then self:UpdatePowerUpBar(E.powerUps) end
    self:ShowHint(Loc()["hint_select"])
end

function R:_ClearHighlights()
    for _, cell in ipairs(self._highlighted) do cell._target:Hide() end
    self._highlighted = {}
end

local function MarkTarget(cell, color)
    cell._target:SetVertexColor(color[1], color[2], color[3])
    cell._target:Show()
end

function R:_ClearDragHover()
    local cell = self._dragHover
    self._dragHover = nil
    if cell then cell._target:Hide() end
end

function R:_ShowDragHover(row, col)
    local d = self._drag
    if not d then return end
    local cell = self:_CellAt(row, col)
    if cell and self._dragHover == cell then return end
    self:_ClearDragHover()
    if not cell or not Logic():IsAdjacent(d.row, d.col, row, col) then return end
    MarkTarget(cell, DRAG_COLOR)
    self._dragHover = cell
end

function R:_StopDragWatch()
    _dragLoop:Stop()
end

-- Nachbarzelle unter dem Cursor. Nicht btn._row: WoW liefert MouseUp
-- an die Startzelle (Capture), nicht an das Ziel.
function R:CellAtCursor()
    local board, cs = self._board, self._cellSize
    if not board or not cs or cs <= 0 then return nil end
    local scale = board:GetEffectiveScale()
    if not scale or scale == 0 then return nil end
    local x, y = GetCursorPosition()
    x, y = x / scale, y / scale
    local left, top = board:GetLeft(), board:GetTop()
    if not left or not top then return nil end
    local col = math.floor((x - left) / cs) + 1
    local row = math.floor((top - y) / cs) + 1
    if row < 1 or row > (self._rows or 0) or col < 1 or col > (self._cols or 0) then
        return nil
    end
    return row, col
end

function R:_FinishGemDrag()
    local d = self._drag
    if not d then return end
    self._drag = nil
    self:_StopDragWatch()
    self:_ClearDragHover()
    local r2, c2 = self:CellAtCursor()
    if not r2 or (r2 == d.row and c2 == d.col) then return end
    self._skipClick = true
    local E = ArcadiaNexus.AJ_Engine
    if E and E.OnCellDrag then
        E:OnCellDrag(d.row, d.col, r2, c2)
    end
end

function R:_BeginGemDrag(row, col)
    self._drag = { row = row, col = col }
    local E = ArcadiaNexus.AJ_Engine
    if E and E._CancelIdleHint then E:_CancelIdleHint() end
    _dragLoop:Start(function()
        local d = R._drag
        if not d then
            R:_StopDragWatch()
            return
        end
        if IsMouseButtonDown and IsMouseButtonDown("LeftButton") then
            local r, c = R:CellAtCursor()
            if r then R:_ShowDragHover(r, c) else R:_ClearDragHover() end
            return
        end
        R:_FinishGemDrag()
    end)
end

function R:_ShowTargetPreview(row, col)
    if not self._targeting then return end
    local E = ArcadiaNexus.AJ_Engine
    if not E then return end
    self:_ClearHighlights()
    for _, rc in ipairs(E:GetPowerUpPreview(row, col, IsShiftKeyDown()) or {}) do
        local cell = self:_CellAt(rc[1], rc[2])
        if cell then
            MarkTarget(cell, TARGET_COLOR[self._targeting])
            self._highlighted[#self._highlighted + 1] = cell
        end
    end
end

-- ============================================================
-- BRETT
-- ============================================================
function R:_BuildBoard(gs)
    self:_ClearBoard()
    self._cols, self._rows = gs.cols, gs.rows
    local cs = math.floor(CFG.board / math.max(gs.cols, gs.rows))
    self._cellSize = cs
    self._board:SetSize(cs * gs.cols, cs * gs.rows)

    for r = 1, gs.rows do
        self._cells[r] = {}
        for c = 1, gs.cols do
            local i = (r - 1) * gs.cols + c
            local cell = self._slots[i] or self:_MakeSlot()
            self._slots[i] = cell
            cell._row, cell._col = r, c
            cell:SetSize(cs, cs)
            cell:SetPoint("TOPLEFT", self._board, "TOPLEFT", (c - 1) * cs, -(r - 1) * cs)
            cell._select:Hide()
            cell._target:Hide()
            cell._spark:Hide()
            cell:Show()
            self._cells[r][c] = cell
        end
    end
    self:DrawGrid(gs)
end

--- Leert das Brett und bricht alles ab, was noch läuft: Schritte, Wirkungen, Punkte und einen wartenden Ergebnisdialog.
function R:_ClearBoard()
    _stepLoop:Stop()
    _settleLoop:Stop()
    _hintLoop:Stop()
    _resultGuard:Cancel()
    _moodGuard:Cancel()
    self._cheer, self._gathered, self._aim = nil, nil, nil
    self:_StopFx()
    self:_StopImpactFx()
    for _, cell in ipairs(self._slots) do HideSlot(cell) end
    self._cells = {}
    self._cols, self._rows = 0, 0
    self._highlighted, self._hintCells = {}, {}
    self._drag, self._dragHover = nil, nil
    self:_StopDragWatch()
end

function R:DrawGrid(gs)
    if not gs then return end
    _settleLoop:Stop()
    for r = 1, gs.rows do
        for c = 1, gs.cols do
            local cell = self:_CellAt(r, c)
            if cell then
                local ob = gs.obstacles[r] and gs.obstacles[r][c]
                local gemType = gs.board[r] and gs.board[r][c] or 0
                SetCover(cell, ob or nil)
                SetGem(cell, ob ~= "STONE" and ob ~= "LOCKED" and gemType > 0 and gemType or nil)
            end
        end
    end
    self:_SettleGems()
    if self._gathered then
        self._gathered = nil
        _stepLoop:Stop()
        self:_SlideFromCenter(CFG.spread_t, function(u) return (1 - u) * (1 - u) end)
    end
end

-- ============================================================
-- AUSWAHL / HINWEIS / KOMBO
-- ============================================================
function R:SetSelection(row, col)
    self:ClearSelection()
    self._selected = { row = row, col = col }
    local cell = self:_CellAt(row, col)
    if cell then cell._select:Show() end
end

function R:ClearSelection()
    local s = self._selected
    self._selected = nil
    local cell = s and self:_CellAt(s.row, s.col)
    if cell then cell._select:Hide() end
end

function R:ShowHint(text)
    if self._hintFS then self._hintFS:SetText(text or "") end
    -- Das Mischen meldet die Engine nur über diesen Hinweis; 0,8 s später zeichnet sie das gemischte Brett.
    if text and self._gsRef and text == Loc()["hint_shuffle"] then self:_GatherGems() end
end

--- Freie Steine zwischen Mulde und Brettmitte: curve(u) = 0 in der Mulde, 1 in der Mitte
function R:_SlideFromCenter(dur, curve, loop)
    local t = 0
    local function Draw(u)
        local k = 0.8 * curve(u)
        local mx, my = self._board:GetWidth() / 2, -self._board:GetHeight() / 2
        for r = 1, self._rows do
            for c = 1, self._cols do
                local cell = self:_CellAt(r, c)
                if cell._type and not cell._ob then
                    local x, y = self:_CellCenter(r, c)
                    self:_PlaceGem(cell, (mx - x) * k, (my - y) * k, 1 - 0.35 * k)
                end
            end
        end
    end
    loop = loop or _settleLoop
    Draw(0)
    loop:Start(function(dt)
        t = math.min(1, t + dt / dur)
        Draw(t)
        if t >= 1 then loop:Stop() end
    end, { maxDt = 0.1 })
end

function R:_GatherGems()
    if self:_ReducedMotion() then return end
    self._gathered = true
    _settleLoop:Stop()
    self:_SlideFromCenter(CFG.gather_t, function(u) return u * u * (3 - 2 * u) end, _stepLoop)
end

function R:ClearMoveHint()
    _hintLoop:Stop()
    for _, cell in ipairs(self._hintCells) do cell._spark:Hide() end
    self._hintCells = {}
end

function R:ShowMoveHint(hint)
    self:ClearMoveHint()
    if not hint then return end
    local keys = { [hint.r1 .. "," .. hint.c1] = true, [hint.r2 .. "," .. hint.c2] = true }
    for _, rc in ipairs(hint.matchCells or {}) do keys[rc[1] .. "," .. rc[2]] = true end
    local cs = self._cellSize
    for key in pairs(keys) do
        local cell = self:_CellAt(ParseKey(key))
        if cell then
            cell._spark:SetSize(cs * 0.55, cs * 0.55)
            cell._spark:SetPoint("CENTER", cell, "CENTER", cs * 0.27, cs * 0.27)
            cell._spark:SetAlpha(1)
            cell._spark:Show()
            self._hintCells[#self._hintCells + 1] = cell
        end
    end
    if self:_ReducedMotion() then return end
    local t = 0
    _hintLoop:Start(function(dt)
        t = t + dt
        for _, cell in ipairs(R._hintCells) do
            local a = 0.5 + 0.5 * math.sin(t * 6 + cell._row + cell._col * 2)
            local size = cs * (0.35 + 0.30 * a)
            cell._spark:SetSize(size, size)
            cell._spark:SetAlpha(0.25 + 0.75 * a)
        end
    end, { maxDt = 0.1 })
end

function R:ShowCombo(count)
    if not self._comboFS then return end
    count = count or 1
    if count >= 3 then self:_Cheer() end
    local reduced = self:_ReducedMotion()
    self._comboFS:SetText(Loc()["combo_prefix"] .. tostring(count))
    self._comboFS:SetAlpha(1)
    self._comboFS:SetFont(FONT, reduced and 18 or 18 + math.min(8, count * 2), "OUTLINE")
    self._comboFS:Show()
    local tok = {}
    self._comboToken = tok
    _fxGuard:After(reduced and 0.8 or 1.5, function()
        if R._comboToken ~= tok then return end
        if reduced then R:HideCombo(); return end
        UIFrameFadeOut(R._comboFS, 0.5, 1, 0)
        _fxGuard:After(0.5, function()
            if R._comboToken == tok then R:HideCombo() end
        end)
    end)
end

function R:HideCombo()
    self._comboToken = nil
    if self._comboFS then self._comboFS:Hide() end
end

-- ============================================================
-- SLOT-MENÜ (nach „Spiel starten“) – gemeinsamer Helper
-- ============================================================
function R:_CreateSlotMenu()
    local UI = ArcadiaNexus.UI
    local L  = Loc()
    local S  = ArcadiaNexus.AJ_Settings
    if not UI or not UI.CreateSaveSlotMenu or not self._fieldFrame then return end

    self._slotMenu = UI.CreateSaveSlotMenu({
        parent        = self._fieldFrame,
        confirmParent = self._fieldFrame,
        maxSlots      = (S and S.MAX_SLOTS) or 3,
        L             = L,
        title         = L and L.menu_title,
        loadSlot      = function(slot) return S and S:LoadSlot(slot) end,
        deleteSlot    = function(slot) if S then S:DeleteSlot(slot) end end,
        formatInfo    = function(save, loc)
            local diffLabel = loc["diff_" .. (save.difficulty or "easy")] or ""
            local score = (ArcadiaNexus.Format and ArcadiaNexus.Format.Score(save.totalScore or 0))
                or tostring(save.totalScore or 0)
            local stars = (S and S:SumStars(save)) or 0
            local info = string.format(loc.slot_info or "Level %d · %s", save.level or 1, score)
            if (save.clearedLevel or 0) >= 100 and (save.endlessWave or 0) > 0 then
                info = info .. " · " .. string.format(loc.slot_endless or "Endlos %d", save.endlessWave)
            end
            if stars > 0 then
                info = info .. " · " .. string.format(loc.slot_stars or "%d★", stars)
            end
            if diffLabel ~= "" then
                info = info .. " · " .. diffLabel
            end
            return info
        end,
        isPaused      = function(save) return save.midLevel ~= nil end,
        formatPaused  = function(save, loc)
            local logic = save.midLevel and save.midLevel.logic
            if logic and logic.endless then
                return string.format(loc.slot_paused_endless or "Endlos %d läuft", logic.endlessWave or save.endlessWave or 1)
            end
            local lvl = logic and logic.level
                or save.level or 1
            return string.format(loc.slot_paused or "Level %d läuft", lvl)
        end,
        onNewGame     = function(slot)
            local E = ArcadiaNexus.AJ_Engine
            if E then E:StartGame({ slot = slot, mode = "new" }) end
        end,
        onContinue    = function(slot)
            local E = ArcadiaNexus.AJ_Engine
            local save = S and S:LoadSlot(slot)
            if save and save.midLevel then
                if E then E:StartGame({ slot = slot, mode = "continue" }) end
            elseif E then
                E:OpenMap(slot)
            end
        end,
    })
end

function R:_CreateLevelMap()
    if self._campaignMap or not self._canvas then return end
    self._campaignMap = ArcadiaNexus.UI.CreateCampaignMap({
        parent = self._canvas,
        getPage = ArcadiaNexus.AJ_CampaignMap.GetPage,
        getView = function()
            local S = ArcadiaNexus.AJ_Settings
            local count = ArcadiaNexus.AJ_Levels.COUNT
            local save = R._mapSave
            local L = Loc()
            return {
                levelCount = count,
                currentLevel = save and save.level or 1,
                titleFormat = L["map_title"],
                subtitle = string.format(L["map_stars_total"] or "%d / %d", S:SumStars(save), count * 3),
                lockedText = L["map_locked"],
                actionLabel = save and (save.clearedLevel or 0) >= count and (L["btn_endless"] or "Endlos") or nil,
                getLevel = function(level)
                    return {
                        unlocked = S:IsLevelUnlocked(save, level, count),
                        stars = S:GetStar(save, level),
                    }
                end,
            }
        end,
        onSelect = function(level) ArcadiaNexus.AJ_Engine:SelectMapLevel(level) end,
        onAction = function() ArcadiaNexus.AJ_Engine:SelectEndless() end,
    })
end

function R:_HideLevelMap()
    if self._campaignMap then self._campaignMap:Hide() end
end

function R:ShowLevelMap(save, focusLevel)
    self:_ClearBoard()
    self:_SetHudShown(false)
    if self._puBar then self._puBar:Hide() end
    if self._slotMenu then self._slotMenu:Hide() end
    if self._logoTex then self._logoTex:Hide() end
    if self._figureFrame then self._figureFrame:Hide() end
    if self._startBtn then self._startBtn:Hide() end
    if self._exitBtn then self._exitBtn:Show() end
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self.state = "MAP"
    self._gsRef = nil
    self._mapSave = save
    local Levels = ArcadiaNexus.AJ_Levels
    local count = (Levels and Levels.COUNT) or 100
    local focus = math.max(1, math.min(focusLevel or (save and save.level) or 1, count))
    if self._campaignMap then self._campaignMap:Show(focus) end
    self:_SyncRules()
    -- Die Karte verdeckt die Kopfzeile
    self:_SetHead()
    self:ShowHint()
end

-- ============================================================
-- CONTROLS (untere gemeinsame Leiste)
-- Links: Schwierigkeits-Dropdown · Mitte: Spiel starten / Beenden ·
-- Rechts: Zeitmodus-Checkbox. Dropdown/Checkbox gelten für
-- NEUE Spielstände (Schwierigkeit ist pro Slot fixiert). Auf der
-- Karte und im Level sind beide grau und zeigen den Spielstand.
-- ============================================================
--- Schwierigkeit oder Zeitmodus: im Level und auf der Karte vom Spielstand, sonst die Auswahl für neue Spielstände.
function R:_ShownRule(key)
    local S = ArcadiaNexus.AJ_Settings
    local save = self.state == "MAP" and self._mapSave or self._gsRef
    if save and save[key] ~= nil then return save[key] end
    return S and S:Get(key)
end

function R:_SyncRules()
    if not self._diffDropdown then return end
    local open = self.state == "IDLE" or self.state == "MENU"
    self._diffDropdown:SetEnabled(open)
    self._diffDropdown:RefreshDisplay()
    self._timerCheckbox:SetChecked(self:_ShownRule("timerActive") and true or false)
    self._timerCheckbox:SetEnabled(open)
    self._timerHolder:SetAlpha(open and 1 or 0.45)
end

function R:_CreateControls()
    local UI = ArcadiaNexus.UI
    local L  = Loc()
    local S  = ArcadiaNexus.AJ_Settings
    if not self.frame or not UI then return end

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)

    self._diffDropdown = UI.CreateSimpleDropdown(
        ddAnchor,
        0, 0,
        CFG.dd_w,
        "",
        {
            { key = "easy",   label = L["diff_easy"]   },
            { key = "normal", label = L["diff_normal"] },
            { key = "hard",   label = L["diff_hard"]   },
        },
        function()
            return R:_ShownRule("difficulty") or "easy"
        end,
        function(key)
            if S then S:Set("difficulty", key) end
        end
    )

    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"], CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        R:EnterSlotMenu()
    end)
    self._startBtn = startBtn

    local exitBtn = UI.CreateArcadiaButton(cf, L["btn_exit"], CFG.btn_w, CFG.btn_h)
    exitBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    exitBtn:SetScript("OnClick", function()
        if R.state == "MENU" then
            R:EnterIdleState()
            return
        end
        if R.state == "MAP" then
            local E = ArcadiaNexus.AJ_Engine
            if E and E.MapBackToSlots then E:MapBackToSlots() else R:EnterSlotMenu() end
            return
        end
        local E = ArcadiaNexus.AJ_Engine
        if not E then return end
        if E.state ~= "IDLE" then
            if E.gameState and not E.gameState.gameOver then
                E:SaveAndPause()
                R:EnterIdleState()
            else
                E:StopGame()
            end
        end
    end)
    exitBtn:Hide()
    self._exitBtn = exitBtn

    local chkSize = CFG.chk_size or 20
    local chkHolder = CreateFrame("Frame", nil, cf)
    chkHolder:SetSize(chkSize + 8 + 80, math.max(32, chkSize))
    chkHolder:SetPoint("CENTER", cf, "CENTER", bar.segX[3], 0)

    local cb = CreateFrame("CheckButton", nil, chkHolder, "UICheckButtonTemplate")
    cb:SetSize(chkSize, chkSize)
    cb:SetPoint("LEFT", chkHolder, "LEFT", 0, 0)
    cb:SetScript("OnShow", function()
        cb:SetChecked(R:_ShownRule("timerActive") and true or false)
    end)
    cb:SetScript("OnClick", function()
        if S then S:Set("timerActive", cb:GetChecked()) end
    end)
    self._timerHolder, self._timerCheckbox = chkHolder, cb

    local chkLabel = chkHolder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    chkLabel:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    chkLabel:SetJustifyH("LEFT")
    chkLabel:SetText(L["lbl_timer_on"] or "Zeitmodus")
end

-- ============================================================
-- LEERLAUF, SPIELSTÄNDE, SPIELSTART
-- ============================================================
function R:EnterIdleState()
    self.state     = "IDLE"
    self._gsRef    = nil
    self._selected = nil
    self._targeting = nil
    _fxGuard:Cancel()
    self:_ClearBoard()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    ArcadiaNexus.UI.HideChoicePopup(self._fieldFrame)

    self:_SetHudShown(false)
    self._puBar:Hide()
    if self._slotMenu then self._slotMenu:Hide() end
    self:_HideLevelMap()
    self._exitBtn:Hide()
    self._startBtn:Show()
    self._logoTex:Show()
    self._keyFrame:EnableKeyboard(false)

    -- Nach einem geschafften Level freut er sich bis zum nächsten Start, sonst prüft er wieder.
    self._late = nil
    if self._endMood ~= "happy" then self._endMood = nil end
    self:_UpdateMood()
    self._figureFrame:Show()
    self:_SetHead(Loc()["hint_start"])
    self:ShowHint()
    self:_SyncRules()
end

function R:EnterSlotMenu()
    self.state = "MENU"
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    ArcadiaNexus.UI.HideChoicePopup(self._fieldFrame)
    self._logoTex:Hide()
    self._figureFrame:Hide()
    self._startBtn:Hide()
    self._exitBtn:Show()
    if self._slotMenu then self._slotMenu:Show() end
    self:_HideLevelMap()
    self:_SetHead()
    self:ShowHint(Loc()["hint_select_slot"])
    self:_SyncRules()
end

function R:OnGameStarted(gs)
    self.state  = "PLAYING"
    self._gsRef = gs
    self._selected = nil
    self._targeting = nil
    self._collectShown = {}
    for k, v in pairs(gs.collected or {}) do self._collectShown[k] = v end

    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    ArcadiaNexus.UI.HideChoicePopup(self._fieldFrame)
    if self._slotMenu then self._slotMenu:Hide() end
    self:_HideLevelMap()
    self:HideCombo()
    self._keyFrame:EnableKeyboard(false)
    self:_SetHudShown(true)
    self._puBar:Show()
    self._startBtn:Hide()
    self._exitBtn:Show()
    self._logoTex:Hide()
    self._figureFrame:Show()

    self:_BuildBoard(gs)
    self:_ResetMood()
    self:UpdateHUD(gs)
    local E = ArcadiaNexus.AJ_Engine
    if E then self:UpdatePowerUpBar(E.powerUps) end
    self:ShowHint(Loc()["hint_select"])
    self:_SyncRules()
end

-- ============================================================
-- RESULT-DIALOGE
-- ============================================================
local function ResultLines(gs, totalScore)
    local L      = Loc()
    local Format = ArcadiaNexus.Format
    local lines = {}
    if gs.endless then
        table.insert(lines, string.format(L["result_endless_wave"], gs.endlessWave or 1))
        table.insert(lines, string.format(L["result_endless_run"], Format.Score(gs.endlessRunScore or gs.score)))
    else
        table.insert(lines, string.format(L["result_level"], gs.level))
    end
    table.insert(lines, string.format(L["result_level_score"], Format.Score(gs.score)))
    table.insert(lines, string.format(L["result_total_score"], Format.Score(totalScore)))
    if (gs.lastStars or 0) > 0 then
        table.insert(lines, string.format(L["result_stars"], gs.lastStars, gs.bestStars or gs.lastStars))
    end
    if (gs.maxCombo or 0) > 1 then
        table.insert(lines, string.format(L["result_max_combo"], gs.maxCombo))
    end
    if (gs.stats.powerUpsUsed or 0) > 0 then
        table.insert(lines, string.format(L["result_powerups"], gs.stats.powerUpsUsed))
    end
    return lines
end

local function CampaignButtons(L, onNext, nextLabel)
    local E = ArcadiaNexus.AJ_Engine
    return ArcadiaNexus.UI.ResultDialogButtons.Campaign(L, onNext,
        function() E:OpenMap(E.activeSlot) end,
        function() E:RestartLevel() end,
        function() E:StopGame() end,
        nextLabel)
end

--- Ergebnisdialog etwas später, damit man den letzten Treffer und den Juwelier sieht. Gebucht hat die Engine schon.
function R:_ShowResultLater(opts)
    self._endMood = opts.result == "WIN" and "happy" or "shocked"
    self:_UpdateMood()
    local function Show() ArcadiaNexus.UI.ShowArcadeResult(R._fieldFrame, opts) end
    _resultGuard:Cancel()
    local function Held() return ArcadiaNexus.AJ_Engine:DialogOpen() end
    local instant = self:_ReducedMotion()
    if instant and not Held() then Show() else _resultGuard:AfterHold(instant and 0 or CFG.result_t, Held, Show) end
end

--- Level 1–99 geschafft
function R:ShowLevelWin(gs, totalScore)
    local L  = Loc()
    self.state = "LEVELWIN"

    self:_ShowResultLater({
        title      = L["result_level_win_title"],
        titleColor = { 0.3, 1, 0.3 },
        score      = gs.score,
        gameId     = "AZEROTHJEWELS",
        difficulty = gs.difficulty,
        result     = "WIN",
        lines      = ResultLines(gs, totalScore),
        L          = L,
        buttons    = CampaignButtons(L, function() ArcadiaNexus.AJ_Engine:ContinueToNextLevel() end),
    })
end

--- Letztes Kampagnenlevel: Endlos ersetzt Nächstes Level
function R:ShowFinalWin(gs, totalScore)
    local L  = Loc()
    self.state = "WON"

    self:_ShowResultLater({
        title      = L["result_final_win_title"],
        titleColor = { 1, 0.84, 0 },
        score      = gs.score,
        gameId     = "AZEROTHJEWELS",
        difficulty = gs.difficulty,
        result     = "WIN",
        lines      = ResultLines(gs, totalScore),
        L          = L,
        buttons    = CampaignButtons(L, function()
            -- Wie der Knopf auf der Karte: Ein begonnener Endlos-Lauf geht weiter (Audit 1.3.0, N-064).
            ArcadiaNexus.AJ_Engine:StartEndless({ skipMid = true })
        end, L["btn_endless"] or "Endlos"),
    })
end

--- Endlos-Welle geschafft
function R:ShowEndlessWaveWin(gs, totalScore)
    local L  = Loc()
    self.state = "LEVELWIN"

    self:_ShowResultLater({
        title      = L["result_endless_win_title"] or L["result_level_win_title"],
        titleColor = { 0.45, 0.85, 1 },
        score      = gs.score,
        gameId     = "AZEROTHJEWELS",
        difficulty = gs.difficulty,
        result     = "WIN",
        lines      = ResultLines(gs, totalScore),
        L          = L,
        buttons    = CampaignButtons(L, function() ArcadiaNexus.AJ_Engine:ContinueToNextLevel() end),
    })
end

--- Niederlage: Levelauswahl, Level wiederholen, Beenden
function R:ShowGameOver(gs)
    local L  = Loc()
    local E  = ArcadiaNexus.AJ_Engine
    self.state = "GAMEOVER"

    local opts = {
        gameId     = "AZEROTHJEWELS",
        difficulty = gs.difficulty,
        result     = "LOSS",
        score      = gs.score,
        lines      = ResultLines(gs, (E and E.totalScore or 0)),
        L          = L,
        buttons    = CampaignButtons(L, nil),
    }
    if gs.timedOut then
        opts.title      = L["state_timeout"]
        opts.titleColor = { 1, 0.4, 0 }
    end
    self:_ShowResultLater(opts)
end

-- ============================================================
-- SCHRITTE – die Engine wartet auf onDone
-- ============================================================
local function EaseInOut(t)
    return t < 0.5 and (2 * t * t) or (1 - (-2 * t + 2) ^ 2 / 2)
end

--- Das Brett ist schon getauscht: Jeder Stein kommt aus dem Feld des anderen in seine neue Mulde. Der gezogene läuft vorn.
function R:AnimateSwap(r1, c1, r2, c2, gs, onDone)
    _stepLoop:Stop()
    self:DrawGrid(gs)
    local cell1, cell2 = self:_CellAt(r1, c1), self:_CellAt(r2, c2)
    if not cell1 or not cell2 or self:_ReducedMotion() then
        if onDone then onDone() end
        return
    end
    local cs = self._cellSize
    local dx, dy = (c2 - c1) * cs, -(r2 - r1) * cs
    local elapsed = 0
    local function Draw(t)
        local rest, lift = 1 - EaseInOut(t), 0.08 * math.sin(t * math.pi)
        R:_PlaceGem(cell1, dx * rest, dy * rest, 1 - lift)
        R:_PlaceGem(cell2, -dx * rest, -dy * rest, 1 + lift)
    end
    StartStep(function(dt)
        elapsed = elapsed + dt
        local t = math.min(elapsed / CFG.swap_t, 1)
        Draw(t)
        if t >= 1 then
            _stepLoop:Stop()
            R:_SettleGems()
            if onDone then onDone() end
        end
    end)
    cell2._gem:SetDrawLayer("ARTWORK", 3)
    Draw(0)
end

--- Sperrt nichts: Die Engine nimmt währenddessen den nächsten Zug an, StartStep legt die Steine dann zurück.
function R:AnimateInvalidSwap(r1, c1, r2, c2, onDone)
    local cell1, cell2 = self:_CellAt(r1, c1), self:_CellAt(r2, c2)
    if not cell1 or not cell2 or self:_ReducedMotion() then
        if onDone then onDone() end
        return
    end
    local elapsed = 0
    StartStep(function(dt)
        elapsed = elapsed + dt
        local t = math.min(elapsed / CFG.invalid_t, 1)
        local shake = math.sin(t * math.pi * 6) * (1 - t) * R._cellSize * 0.18
        R:_PlaceGem(cell1, shake)
        R:_PlaceGem(cell2, -shake)
        if t >= 1 then
            _stepLoop:Stop()
            R:_SettleGems()
            if onDone then onDone() end
        end
    end)
end

--- Treffer und Kräfte: Stein blitzt auf (0,14 bis 0,22 s), zerspringt und verblasst (0,18 s). Eis und Blöcke brechen mit.
--- keys = { ["r,c"] = beliebig }, fx = { iceKeys, combo }
function R:_AnimateRemoval(keys, onDone, fx)
    fx = fx or {}
    local gems, covers = {}, {}
    for key in pairs(keys) do
        local cell = self:_CellAt(ParseKey(key))
        if cell then
            if cell._type then gems[#gems + 1] = cell end
            if cell._ob and cell._ob ~= "LOCKED" then covers[#covers + 1] = cell end
        end
    end
    for key in pairs(fx.iceKeys or {}) do
        local cell = self:_CellAt(ParseKey(key))
        if cell and cell._ob == "ICE" and not keys[key] then covers[#covers + 1] = cell end
    end
    if #gems == 0 and #covers == 0 then
        if onDone then onDone() end
        return
    end
    local function finish()
        _stepLoop:Stop()
        for _, cell in ipairs(gems) do SetGem(cell, nil) end
        for _, cell in ipairs(covers) do SetCover(cell, nil) end
        if onDone then onDone() end
    end
    if self:_ReducedMotion() then
        finish()
        return
    end

    local combo = math.max(1, fx.combo or 1)
    local amp   = 0.10 + math.min(0.12, (combo - 1) * 0.03)
    local pulse = 0.12 + math.min(0.10, combo * 0.02)
    local elapsed, broken = 0, false
    StartStep(function(dt)
        elapsed = elapsed + dt
        if elapsed < pulse then
            local s = math.sin(elapsed / pulse * math.pi / 2)
            for _, cell in ipairs(gems) do
                R:_PlaceGem(cell, 0, 0, 1 + amp * s)
                cell._flash:SetAlpha(0.8 * s)
            end
            return
        end
        if not broken then
            broken = true
            for _, cell in ipairs(gems) do
                R:_SpawnShards(cell, SHARD_COLOR[cell._type == Logic().WILD and "WILD" or cell._type])
            end
            for _, cell in ipairs(covers) do R:_SpawnShards(cell, SHARD_COLOR[cell._ob]) end
        end
        local t = math.min((elapsed - pulse) / CFG.fade_t, 1)
        for _, cell in ipairs(gems) do
            R:_PlaceGem(cell, 0, 0, (1 + amp) * (1 - 0.5 * t))
            cell._gem:SetAlpha((1 - t) * (1 - t))
            cell._flash:SetAlpha(0.8 * (1 - t) * (1 - t))
        end
        for _, cell in ipairs(covers) do cell._cover:SetAlpha(1 - t) end
        if t >= 1 then finish() end
    end)
    for _, cell in ipairs(gems) do
        cell._flash:SetAlpha(0)
        cell._flash:Show()
    end
    for _, cell in ipairs(covers) do
        if cell._ob == "ICE" then SetArt(cell._cover, "aj_ice_cracked") end
    end
end

function R:AnimatePulseAndFade(matches, _, onDone, fx)
    self:_AnimateRemoval(matches, onDone, fx)
end

function R:AnimatePowerUpRemoval(removedKeys, _, onDone)
    local aim = self._aim
    if aim and POWER_FX[aim.id] and not self:_ReducedMotion() then POWER_FX[aim.id](self, aim, removedKeys) end
    self:_AnimateRemoval(removedKeys, onDone)
end

--- Heiliger Strahl: Licht fällt auf die gewählten Steine, auf halbem Weg werden sie zum Joker.
function R:AnimateWildcardConversion(cellList, gs, onDone)
    local cells = {}
    for _, rc in ipairs(cellList) do cells[#cells + 1] = self:_CellAt(rc[1], rc[2]) end
    if #cells == 0 or self:_ReducedMotion() then
        self:DrawGrid(gs)
        if onDone then onDone() end
        return
    end
    local elapsed, turned = 0, false
    StartStep(function(dt)
        elapsed = elapsed + dt
        local t = math.min(elapsed / CFG.wild_t, 1)
        if t >= 0.4 and not turned then
            turned = true
            for _, cell in ipairs(cells) do SetGem(cell, Logic().WILD) end
        end
        for _, cell in ipairs(cells) do
            cell._flash:SetAlpha(math.sin(t * math.pi))
            R:_PlaceGem(cell, 0, 0, 1 + 0.12 * math.sin(t * math.pi))
        end
        if t >= 1 then
            _stepLoop:Stop()
            R:DrawGrid(gs)
            if onDone then onDone() end
        end
    end)
    for _, cell in ipairs(cells) do
        cell._flash:SetAlpha(0)
        cell._flash:Show()
        self:_Beam(cell._row, cell._col)
    end
end

--- Neue Steine starten über dem Brett (fromRow <= 0) und kommen unter der Kante des Kästchens hervor.
function R:AnimateFall(fallInfo, gs, onDone)
    if not fallInfo or not gs or self:_ReducedMotion() then
        self:DrawGrid(gs)
        if onDone then onDone() end
        return
    end
    local cs, fallers, maxDist = self._cellSize, {}, 0
    for c = 1, gs.cols do
        for _, info in ipairs(fallInfo[c] or {}) do
            local cell = self:_CellAt(info.toRow, c)
            if cell then
                SetGem(cell, info.gemType)
                local dist = (info.toRow - info.fromRow) * cs
                if dist > 0 then
                    maxDist = math.max(maxDist, dist)
                    fallers[#fallers + 1] = { cell = cell, dist = dist, delay = (gs.rows - info.toRow) * 0.012 }
                end
            end
        end
    end
    if #fallers == 0 then
        self:DrawGrid(gs)
        if onDone then onDone() end
        return
    end

    local elapsed = 0
    StartStep(function(dt)
        elapsed = elapsed + dt
        local allDone = true
        for _, fl in ipairs(fallers) do
            local dur = CFG.fall_t * math.max(0.3, fl.dist / maxDist)
            local t = math.max(0, math.min((elapsed - fl.delay) / dur, 1))
            R:_PlaceGem(fl.cell, 0, fl.dist * (1 - t * t))
            if t < 1 then allDone = false end
        end
        if allDone then
            _stepLoop:Stop()
            R:DrawGrid(gs)
            R:_Bounce(fallers)
            if onDone then onDone() end
        end
    end)
    for _, fl in ipairs(fallers) do self:_PlaceGem(fl.cell, 0, fl.dist) end
end

--- Kurzes Nachfedern, sperrt nichts: Der nächste Schritt beendet es.
function R:_Bounce(fallers)
    local t = 0
    _settleLoop:Start(function(dt)
        t = math.min(1, t + dt / CFG.bounce_t)
        for _, fl in ipairs(fallers) do
            R:_PlaceGem(fl.cell, 0, R._cellSize * 0.07 * math.sin(t * math.pi) * (1 - t))
        end
        if t >= 1 then _settleLoop:Stop() end
    end, { maxDt = 0.1 })
end

--- Settings-Panel (Reset): Timer-Haken an die gespeicherte Einstellung angleichen (PLAN_ARCHITEKTUR_PAKET9 6b, U-09).
function R:RefreshTimerOption()
    self:_SyncRules()
end

-- ============================================================
-- REGISTRIERUNG (Datei-Ebene)
-- ============================================================
-- [GAMEHUB_REGISTERED]
ArcadiaNexus.RegisterGame({ save = { slots = 3 }, slash = { "/azerothjewels", "/ajewels" },
    id        = "AZEROTHJEWELS",
    label     = "Azeroth Jewels",
    category  = "DENKSPIELE",
    renderer  = "AJ_Renderer",
    engine    = "AJ_Engine",
    container = "_ajContainer",
    logo      = LOGO,
    xp        = 10,
})

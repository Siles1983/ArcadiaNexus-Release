--[[
    ArcadiaNexus
    Games/Blockdrop/Renderer.lua
    Version: 4.0.0 (Goblinhafen von Beutebucht, docs/GDD/Blockdrop/01_GDD.md)

    Aufbau von hinten nach vorn: Hafen (bld_harbor) mit Schildern, Hafenmeister und Kran, Laderaum mit gekacheltem Feld,
    Landeschatten, Fracht, Effekte, Rahmen (bld_frame) mit der Kopfzeile. Der Laderaum ist nur während einer Partie sichtbar.
    Effekte laufen neben dem Spiel her und halten es nie an.
    Regeln und Takt liegen in Logic und Engine; der Renderer zeichnet nur den Stand des Bretts.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BLD_Renderer = {}
local R = ArcadiaNexus.BLD_Renderer

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x     = 20,
    field_y     = 36,
    field_w     = 560,
    field_h     = 436,
    cols        = 10,
    rows        = 20,
    cell        = 21,
    hold_x      = 175,
    hold_y      = 8,
    cargo       = 22.4,          -- Bild 128 px mit 120 px Fracht: so füllt die Fracht das Feld von 21 px ganz
    sign_x      = 84,            -- Schilder: Mitte
    level_y     = 50,
    lines_y     = 118,
    crane_x     = 476,
    crane_y     = 124,
    best_y      = 270,
    sign_label  = 11,            -- Beschriftung über, Wert unter der Mitte des Schilds
    sign_value  = -7,
    head_y      = 235,           -- Mitte der Kopfzeile, ab Mitte der Leinwand
    head_info_x = 240,
    info_time   = 1.2,
    logo        = 320,
    frame_w     = 620,           -- Rahmen um das ganze Fenster
    frame_h     = 514,
    hook_w      = 48,
    hook_h      = 96,
    boss_y      = 320,           -- Hafenmeister im Bullauge, x wie die Schilder
    boss        = 120,
    panic_rows  = 6,             -- Fracht in so vielen obersten Reihen macht ihn panisch
    cheer_time  = 1.2,
    cheer_four  = 2,
    dust_time   = 0.35,
    row_time    = 0.3,
    row_w       = 234,
    row_h       = 29,
    splinters   = 6,             -- je verladener Reihe
    coins       = 18,
    sign_time   = 0.9,
    dd_w        = 120,
    btn_w       = 144,
    btn_h       = 32,
}

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Blockdrop\\assets\\"
local LOGO = ASSET .. "bld_logo"

local function Art(parent, layer, name)
    local tex = parent:CreateTexture(nil, layer)
    tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR")
    return tex
end

local function Number(value)
    return ArcadiaNexus.Format.Score(value or 0)
end

R.state = "IDLE"
R._fxLive, R._fxFree = {}, {}   -- laufende Effekte; freie Bilder je Sorte

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    local E = ArcadiaNexus.BLD_Engine
    if E and E.Init then E:Init() end
    self:_CreateMainFrame()
    -- Schon hier statt beim ersten Start: Im Kampf angelegt, ließe sich die Weitergabe nicht mehr einschalten (N-041).
    if self.frame then self:SetupKeyFrame() end
    self:_CreatePlayfield()
    self:_CreateSigns()
    self:_CreateHeader()
    self:_CreateControls()
    self:_CreateSlotMenu()
    self:_CreateOverlay()
    self:EnterIdleState()
end

-- ============================================================
-- FRAME-AUFBAU
-- ============================================================
function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end

    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_BLD_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    if _G.ArcadiaNexus then _G.ArcadiaNexus._tetContainer = f end

    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide("BLOCKDROP", ArcadiaNexus.BLD_Engine, function(E)
            if E._board or E.state == "PLAYING" or E.state == "PAUSED" then
                E:SaveAndPause()
            end
        end)
        if ArcadiaNexus.BLD_Engine.state=="IDLE" or R.state == "MENU" then
            R:EnterIdleState()
        end
    end)
end

function R:_CreatePlayfield()
    if self._fieldFrame then return end
    local canvas = self._canvas
    local pf = CreateFrame("Frame", nil, canvas)
    pf:SetSize(CFG.field_w, CFG.field_h)
    pf:SetPoint("TOPLEFT", canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    Art(pf, "BACKGROUND", "bld_harbor"):SetAllPoints(pf)
    self._fieldFrame = pf

    local hold = CreateFrame("Frame", nil, pf)
    hold:SetSize(CFG.cols * CFG.cell, CFG.rows * CFG.cell)
    hold:SetPoint("TOPLEFT", pf, "TOPLEFT", CFG.hold_x, -CFG.hold_y)
    hold:SetFrameLevel(pf:GetFrameLevel() + 2)
    hold:EnableMouse(true)
    hold:SetScript("OnMouseDown", function(_, btn)
        local E = ArcadiaNexus.BLD_Engine
        if btn == "RightButton" and E.state == "PLAYING" and not E:DialogOpen() then E:Rotate() end
    end)
    hold:Hide()
    self._hold = hold

    -- Ein gekacheltes Bild statt 200 Texturen: keine Haarlinien zwischen den Feldern bei krummer Skalierung
    local floor = hold:CreateTexture(nil, "BACKGROUND")
    floor:SetTexture(ASSET .. "bld_cell", "REPEAT", "REPEAT", "TRILINEAR")
    floor:SetTexCoord(0, CFG.cols, 0, CFG.rows)
    floor:SetAllPoints(hold)

    self._ghosts = {}
    for i = 1, 4 do
        local tex = Art(hold, "BORDER", "bld_ghost")
        tex:SetSize(CFG.cargo, CFG.cargo)
        tex:Hide()
        self._ghosts[i] = tex
    end

    local cargo = CreateFrame("Frame", nil, hold)
    cargo:SetAllPoints(hold)
    cargo:SetFrameLevel(hold:GetFrameLevel() + 1)
    self._cargo = cargo
    self._cells = {}
    for r = 1, CFG.rows do
        self._cells[r] = {}
        for c = 1, CFG.cols do
            local tex = cargo:CreateTexture(nil, "ARTWORK")
            tex:SetSize(CFG.cargo, CFG.cargo)
            self:_PlaceInHold(tex, r, c)
            tex:Hide()
            self._cells[r][c] = tex
        end
    end

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(pf, LOGO, { w = CFG.logo, h = CFG.logo })

    local fx = CreateFrame("Frame", nil, hold)
    fx:SetAllPoints(hold)
    fx:SetFrameLevel(hold:GetFrameLevel() + 4)
    self._fx = fx

    local border = CreateFrame("Frame", nil, canvas)
    border:SetSize(CFG.frame_w, CFG.frame_h)
    border:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    border:SetFrameLevel(pf:GetFrameLevel() + 40)
    Art(border, "ARTWORK", "bld_frame"):SetAllPoints(border)
    self._borderFrame = border
end

function R:_PlaceInHold(tex, row, col)
    tex:SetPoint("CENTER", self._hold, "TOPLEFT", (col - 0.5) * CFG.cell, -(row - 0.5) * CFG.cell)
end

--- Schilder links und rechts, Hafenmeister im Bullauge, nächstes Teil unter dem Kranhaken.
function R:_CreateSigns()
    local L = ArcadiaNexus.GetLocaleTable("BLOCKDROP")
    local side = CreateFrame("Frame", nil, self._fieldFrame)
    side:SetAllPoints(self._fieldFrame)
    side:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 2)
    self._side = side

    local function Sign(x, y, text)
        local label = side:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("CENTER", side, "TOPLEFT", x, -y + CFG.sign_label)
        label:SetText(text)
        local value = side:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        value:SetPoint("CENTER", side, "TOPLEFT", x, -y + CFG.sign_value)
        return value
    end
    self._levelFS = Sign(CFG.sign_x, CFG.level_y, L.label_level)
    self._linesFS = Sign(CFG.sign_x, CFG.lines_y, L.label_lines)
    self._highFS  = Sign(CFG.crane_x, CFG.best_y, L.label_best)

    local boss = CreateFrame("Frame", nil, side)
    boss:SetSize(CFG.boss, CFG.boss)
    boss.tex = boss:CreateTexture(nil, "ARTWORK")
    boss.tex:SetAllPoints(boss)
    self._boss = boss

    local hook = Art(side, "BORDER", "bld_hook")
    hook:SetSize(CFG.hook_w, CFG.hook_h)
    hook:SetPoint("TOP", side, "TOPLEFT", CFG.crane_x, 0)

    self._next = {}
    for i = 1, 4 do
        local tex = side:CreateTexture(nil, "ARTWORK")
        tex:SetSize(CFG.cargo, CFG.cargo)
        tex:Hide()
        self._next[i] = tex
    end
end

--- Kopfzeile: Punkte in der Partie, sonst der Hinweis zum Start; rechts kurz die verladenen Reihen.
function R:_CreateHeader()
    local head = CreateFrame("Frame", nil, self._canvas)
    head:SetAllPoints(self._canvas)
    head:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 41)
    local function Text(font, point, x)
        local fs = head:CreateFontString(nil, "OVERLAY", font)
        fs:SetPoint(point, self._canvas, "CENTER", x, CFG.head_y)
        return fs
    end
    self._scoreFS = Text("GameFontNormalLarge", "CENTER", 0)
    self._hintFS  = Text("GameFontNormal", "CENTER", 0)
    self._lineFeedback = Text("GameFontHighlight", "RIGHT", CFG.head_info_x)
    self._lineFeedback:Hide()
end

-- ============================================================
-- CONTROLS (Snake-Blueprint)
-- Pause-Button an Dropdown-Position (links)
-- Start/Beenden-Button an CENTER (mitte)
-- ============================================================
function R:_CreateControls()
    local _L = ArcadiaNexus.GetLocaleTable("BLOCKDROP")
    local UI = ArcadiaNexus.UI

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    -- Pause-Button: Segment 1
    local pauseBtn = UI.CreateArcadiaButton(cf, _L["btn_pause"], CFG.dd_w, CFG.btn_h)
    pauseBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[1], bar.y.button)
    pauseBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.BLD_Engine
        if not E then return end
        E:TogglePause()
    end)
    pauseBtn:Hide()
    self._pauseBtn = pauseBtn

    -- Start (IDLE) / Beenden (Menü + Spiel)
    local startBtn = UI.CreateArcadiaButton(cf, _L["btn_start"], CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        R:EnterSlotMenu()
    end)
    self._startBtn = startBtn

    local exitBtn = UI.CreateArcadiaButton(cf, _L["btn_exit"], CFG.btn_w, CFG.btn_h)
    exitBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    exitBtn:SetScript("OnClick", function()
        if R.state == "MENU" then
            R:EnterIdleState()
            return
        end
        local E = ArcadiaNexus.BLD_Engine
        if E and E.state ~= "IDLE" then
            if E.state == "GAMEOVER" then
                E:StopGame()
            else
                E:SaveAndPause()
            end
            R:EnterIdleState()
        end
    end)
    exitBtn:Hide()
    self._exitBtn = exitBtn
end

function R:_CreateSlotMenu()
    local UI = ArcadiaNexus.UI
    local L  = ArcadiaNexus.GetLocaleTable("BLOCKDROP")
    local S  = ArcadiaNexus.BLD_Settings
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
            local score = (ArcadiaNexus.Format and ArcadiaNexus.Format.Score(save.score or 0))
                or tostring(save.score or 0)
            return string.format(loc.slot_info or "Level %d · %s", save.level or 0, score)
        end,
        isPaused      = function(save) return save.midGame ~= nil end,
        onNewGame     = function(slot)
            local E = ArcadiaNexus.BLD_Engine
            if E then E:StartGame({ slot = slot, mode = "new" }) end
        end,
        onContinue    = function(slot)
            local E = ArcadiaNexus.BLD_Engine
            if E then E:StartGame({ slot = slot, mode = "continue" }) end
        end,
    })
end

-- ============================================================
-- OVERLAY (Pause) über dem Laderaum
-- ============================================================
function R:_CreateOverlay()
    if self.overlay then return end
    local ov = CreateFrame("Frame", nil, self._hold)
    ov:SetAllPoints(self._hold)
    ov:SetFrameLevel(self._hold:GetFrameLevel() + 8)
    local shade = ov:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints(ov)
    shade:SetColorTexture(0, 0, 0, 0.72)
    ov._pauseFS = ov:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    ov._pauseFS:SetPoint("CENTER")
    ov:Hide()
    self.overlay = ov
end

-- ============================================================
-- TASTATUR
-- ============================================================
-- G-53: Der Tastatur-Frame lag bis 1.2.7 in der Engine. Er gibt Spieltasten nur im Spiel ohne Texteingabe nicht weiter.
local MAPPED_KEYS = { A=true, LEFT=true, D=true, RIGHT=true, W=true, UP=true, S=true, DOWN=true, SPACE=true, P=true, ESCAPE=true }
function R:SetupKeyFrame()
    if self._keyFrame then return end
    local parent = self.frame or UIParent
    local k = CreateFrame("Frame", nil, parent)
    k:SetAllPoints(parent); k:EnableKeyboard(false); ArcadiaNexus.UI.SetKeyPropagation(k, true)
    k:SetScript("OnKeyDown", function(f, key)
        local E = ArcadiaNexus.BLD_Engine
        local mapped = MAPPED_KEYS[key]
        local focused = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or E:DialogOpen()
        ArcadiaNexus.UI.SetKeyPropagation(f, not (mapped and not focused and (E.state == "PLAYING" or E.state == "PAUSED")))
        if mapped then E:HandlePlayKey(key) end
    end)
    k:SetScript("OnKeyUp", function(_, key) ArcadiaNexus.BLD_Engine:HandleKeyUp(key) end)
    self._keyFrame = k
end

function R:EnableKeys(on)
    if self._keyFrame then self._keyFrame:EnableKeyboard(on) end
end

--- Gemeinsam für Startansicht, Speichermenü und Partie: Was der Zustand nicht zeigt, ist aus.
function R:_SetView(state)
    self.state = state
    local playing = state == "PLAYING"
    self:_ClearFx()
    self._cheerLeft, self._panic = 0, false
    self:_RefreshMood()
    self._cargo:SetAlpha(1)
    self._lineFeedbackT = nil
    self._lineFeedback:Hide()
    self.overlay:Hide()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self._hold:SetShown(playing)
    for _, tex in ipairs(self._next) do tex:SetShown(playing) end
    self._scoreFS:SetShown(playing)
    self._hintFS:SetShown(state == "IDLE")
    self._logoTex:SetShown(state == "IDLE")
    self._startBtn:SetShown(state == "IDLE")
    self._exitBtn:SetShown(state ~= "IDLE")
    self._pauseBtn:SetShown(playing)
    if self._slotMenu then
        if state == "MENU" then self._slotMenu:Show() else self._slotMenu:Hide() end
    end
end

function R:EnterSlotMenu()
    self:_SetView("MENU")
end

function R:EnterIdleState()
    local L = ArcadiaNexus.GetLocaleTable("BLOCKDROP")
    self:_SetView("IDLE")
    self._startBtn:SetLabel(L.btn_start)
    self._hintFS:SetText(L.hint_start)
    self:_UpdateSigns({})
end

function R:EnterPlayState()
    self:_SetView("PLAYING")
    self._pauseBtn:SetLabel(ArcadiaNexus.GetLocaleTable("BLOCKDROP").btn_pause)
end

-- ============================================================
-- ZEICHNEN
-- ============================================================
local function Theme()
    return ArcadiaNexus.BLD_Themes:Get(ArcadiaNexus.BLD_Settings:Get("theme"))
end

local function Paint(tex, entry)
    if tex._entry ~= entry then
        tex._entry = entry
        if entry then
            tex:SetTexture(entry.path, "CLAMP", "CLAMP", "TRILINEAR")
            if entry.tint then tex:SetVertexColor(entry.r, entry.g, entry.b) else tex:SetVertexColor(1, 1, 1) end
        end
    end
    tex:SetShown(entry ~= nil)
end

--- Felder einer Form als Liste { Zeile, Spalte }, gezählt ab 1 in der Form.
local function ShapeCells(piece)
    local list = {}
    for r, line in ipairs(ArcadiaNexus.BLD_Logic:GetShape(piece)) do
        for c, on in ipairs(line) do
            if on == 1 then list[#list + 1] = { r, c } end
        end
    end
    return list
end

function R:FullRedraw(board)
    if not board then return end
    local theme = Theme()
    local panic = false
    for r = 1, CFG.rows do
        for c = 1, CFG.cols do
            local typ = board.cells[r][c]
            if typ and r <= CFG.panic_rows then panic = true end
            Paint(self._cells[r][c], theme[typ])
        end
    end
    self._panic = panic
    self:_RefreshMood()
    local p = board.piece
    if p then
        local entry = theme[p.type]
        local shape = ShapeCells(p)
        for _, pos in ipairs(shape) do
            local line = self._cells[p.row + pos[1] - 1]
            local tex = line and line[p.col + pos[2] - 1]
            if tex then Paint(tex, entry) end
        end
        -- Der Landeschatten liegt unter der Fracht und bleibt frei, wo schon etwas liegt
        local ghostRow = ArcadiaNexus.BLD_Logic:GetGhostRow(board)
        for i, tex in ipairs(self._ghosts) do
            local row, col = ghostRow + shape[i][1] - 1, p.col + shape[i][2] - 1
            self:_PlaceInHold(tex, row, col)
            tex:SetVertexColor(entry.r, entry.g, entry.b)
            tex:SetShown(not board.terminal and not self._cells[row][col]:IsShown())
        end
    end
    self:_UpdateSigns(board)
    self:_UpdateNext(board, theme)
end

function R:UpdatePiece(board)
    self:FullRedraw(board)
end

function R:_UpdateSigns(board)
    local L = ArcadiaNexus.GetLocaleTable("BLOCKDROP")
    self._scoreFS:SetText(L.label_score .. "  |cffffffff" .. Number(board.score) .. "|r")
    self._levelFS:SetText(Number(board.level))
    self._linesFS:SetText(Number(board.lines))
    self._highFS:SetText(Number(ArcadiaNexus.ScoreManager:GetScores("BLOCKDROP", "normal").highscores[1]))
end

--- Nächstes Teil in voller Feldgröße, mittig nach den belegten Feldern.
function R:_UpdateNext(board, theme)
    local piece = board.nextPiece
    if not piece then return end
    local shape = ShapeCells(piece)
    local top, bottom, left, right = 9, 0, 9, 0
    for _, pos in ipairs(shape) do
        top, bottom = math.min(top, pos[1]), math.max(bottom, pos[1])
        left, right = math.min(left, pos[2]), math.max(right, pos[2])
    end
    for i, tex in ipairs(self._next) do
        tex:SetPoint("CENTER", self._side, "TOPLEFT",
            CFG.crane_x + (shape[i][2] - (left + right) / 2) * CFG.cell,
            -(CFG.crane_y + (shape[i][1] - (top + bottom) / 2) * CFG.cell))
        Paint(tex, theme[piece.type])
    end
end

-- ============================================================
-- HAFENMEISTER
-- ============================================================
local HOP = { cheer = { 5, 9 }, panic = { 2, 16 } }   -- Höhe in px und Tempo des Wippens

--- Jubel geht vor Panik. In Pause, Menü und Startansicht ist er zufrieden.
function R:_RefreshMood()
    local mood = "happy"
    if self.state == "PLAYING" then
        if self._cheerLeft > 0 then mood = "cheer" elseif self._panic then mood = "panic" end
    end
    if self._mood == mood then return end
    self._mood = mood
    local boss, hop, elapsed = self._boss, HOP[mood], 0
    boss.tex:SetTexture(ASSET .. "bld_boss_" .. mood, "CLAMP", "CLAMP", "TRILINEAR")
    local function Place(y)
        boss:SetPoint("CENTER", self._side, "TOPLEFT", CFG.sign_x, -CFG.boss_y + y)
    end
    Place(0)
    if not hop then
        ArcadiaNexus.GameLoop.StopAnimation(boss)
        return
    end
    ArcadiaNexus.GameLoop.Animate(boss, function(dt)
        elapsed = elapsed + dt
        Place(hop[1] * math.abs(math.sin(elapsed * hop[2])))
        if mood == "cheer" then
            self._cheerLeft = self._cheerLeft - dt
            -- Der Wechsel startet oder beendet die Animation selbst; diese hier ist danach schon ersetzt
            if self._cheerLeft <= 0 then self:_RefreshMood() end
        end
        return true
    end)
end

-- ============================================================
-- EFFEKTE
-- ============================================================
local function NotPaused() return R.state ~= "PAUSED" end

--- Startet ein Effektbild am Rahmen parent; jeder Rahmen hat seinen eigenen Vorrat. draw(tex, p) zeichnet es für p von 0 bis 1; delay verzögert den Beginn. Bilder werden wiederverwendet.
function R:_AddFx(name, parent, life, delay, draw)
    local key = name .. (parent == self._side and ":side" or "")
    local free = self._fxFree[key] or {}
    self._fxFree[key] = free
    local tex = table.remove(free) or Art(parent, "ARTWORK", name)
    tex:Hide()
    local live = self._fxLive
    live[#live + 1] = { tex = tex, free = free, t = -(delay or 0), life = life, draw = draw }
    if #live > 1 then return end
    ArcadiaNexus.GameLoop.Animate(self._fx, function(dt)
        for i = #live, 1, -1 do
            local item = live[i]
            item.t = item.t + dt
            if item.t >= item.life then
                item.tex:Hide()
                item.free[#item.free + 1] = item.tex
                table.remove(live, i)
            elseif item.t >= 0 then
                item.draw(item.tex, item.t / item.life)
                item.tex:Show()
            end
        end
        return #live > 0
    end, { stateCheck = NotPaused })
end

function R:_ClearFx()
    ArcadiaNexus.GameLoop.StopAnimation(self._fx)
    for i = #self._fxLive, 1, -1 do
        local item = table.remove(self._fxLive, i)
        item.tex:Hide()
        item.free[#item.free + 1] = item.tex
    end
end

--- Staub links und rechts der Unterkante; die Standlinie liegt im Bild bei y = 116 von 128.
function R:_PlayDust(piece, hard)
    local bottom, left, right = 0, CFG.cols, 1
    for _, pos in ipairs(ShapeCells(piece)) do
        local col = piece.col + pos[2] - 1
        bottom = math.max(bottom, piece.row + pos[1] - 1)
        left, right = math.min(left, col), math.max(right, col)
    end
    local x, y = (left + right - 1) / 2 * CFG.cell, bottom * CFG.cell
    local width, power = (right - left + 3) * CFG.cell, hard and 1 or 0.6
    self:_AddFx("bld_fx_dust", self._fx, CFG.dust_time, 0, function(tex, p)
        local w = width * (0.75 + 0.25 * p) * (0.8 + 0.2 * power)
        local h = w / 2
        tex:SetSize(w, h)
        tex:SetPoint("CENTER", self._hold, "TOPLEFT", x, -(y - h * 52 / 128))
        tex:SetAlpha(power * (1 - p * p))
    end)
end

--- Lichtband und Splitter dort, wo die verladene Reihe lag. Das Spiel läuft darunter weiter.
function R:_PlayRow(row)
    local y = (row - 0.5) * CFG.cell
    self:_AddFx("bld_fx_row", self._fx, CFG.row_time, 0, function(tex, p)
        tex:SetVertexColor(1, 0.86, 0.45)
        tex:SetSize(CFG.row_w, CFG.row_h * (1 + 0.25 * p))
        tex:SetPoint("CENTER", self._hold, "TOPLEFT", CFG.cols * CFG.cell / 2, -y)
        tex:SetAlpha(1 - p * p)
    end)
    for i = 1, CFG.splinters do
        local x = (i - 0.5 + (math.random() - 0.5) * 0.8) * CFG.cols * CFG.cell / CFG.splinters
        local vx, up = (math.random() - 0.5) * 70, 18 + math.random() * 22
        local size, spin = 10 + math.random() * 6, (math.random() - 0.5) * 14
        self:_AddFx("bld_fx_splinter", self._fx, 0.55, 0, function(tex, p)
            tex:SetVertexColor(0.86, 0.62, 0.36)
            tex:SetSize(size, size)
            tex:SetRotation(spin * p)
            tex:SetPoint("CENTER", self._hold, "TOPLEFT", x + vx * p, -(y - up * p + 90 * p * p))
            tex:SetAlpha(1 - p * p)
        end)
    end
end

--- Vier Reihen: Goldmünzen regnen durch den Laderaum. Sie starten verdeckt hinter der Kopfzeile.
function R:_PlayCoins()
    local height = CFG.rows * CFG.cell
    for i = 1, CFG.coins do
        local x = (i - 0.5) * CFG.cols * CFG.cell / CFG.coins
        local size, turn, phase = 16 + math.random() * 6, 8 + math.random() * 6, math.random() * 3
        self:_AddFx("bld_fx_coin", self._fx, 0.9 + math.random() * 0.4, math.random() * 0.7, function(tex, p)
            tex:SetSize(size * (0.25 + 0.75 * math.abs(math.cos(phase + turn * p))), size)
            tex:SetPoint("CENTER", self._hold, "TOPLEFT", x, 24 - (height + 14) * p * (0.4 + 0.6 * p))
            tex:SetAlpha(math.min(1, (1 - p) * 6))
        end)
    end
end

function R:_PlayLevelUp()
    self:_AddFx("bld_fx_row", self._side, CFG.sign_time, 0, function(tex, p)
        tex:SetVertexColor(1, 0.78, 0.25)
        tex:SetSize(124, 52)
        tex:SetPoint("CENTER", self._side, "TOPLEFT", CFG.sign_x, -CFG.level_y)
        tex:SetAlpha(math.sin(p * math.pi))
    end)
end

--- Von der Engine nach jedem Aufsetzen: rows sind die Nummern der verladenen Reihen, wie sie vorher lagen.
function R:ShowLanding(piece, hard, rows, levelUp)
    self:_PlayDust(piece, hard)
    for _, row in ipairs(rows) do self:_PlayRow(row) end
    if #rows > 0 then
        self._cheerLeft = #rows == 4 and CFG.cheer_four or CFG.cheer_time
        self:_RefreshMood()
    end
    if #rows == 4 then self:_PlayCoins() end
    if levelUp then self:_PlayLevelUp() end
end

-- ============================================================
-- PAUSE
-- ============================================================
function R:ShowPause()
    local L = ArcadiaNexus.GetLocaleTable("BLOCKDROP")
    self.overlay._pauseFS:SetText(L.pause_text)
    self.overlay:Show()
    self._pauseBtn:SetLabel(L.btn_resume)
    self.state = "PAUSED"
    self:_RefreshMood()
end

function R:HidePause()
    self.overlay:Hide()
    self._pauseBtn:SetLabel(ArcadiaNexus.GetLocaleTable("BLOCKDROP").btn_pause)
    self.state = "PLAYING"
    self:_RefreshMood()
end

-- ============================================================
-- GAME-OVER-PANEL
-- ============================================================
function R:ShowGameOver(board)
    local _L = ArcadiaNexus.GetLocaleTable("BLOCKDROP")
    local UI = ArcadiaNexus.UI

    if self._pauseBtn then self._pauseBtn:Hide() end
    if self._startBtn then self._startBtn:Hide() end
    if self._exitBtn  then self._exitBtn:Show()  end

    self._cargo:SetAlpha(0.45)
    local E=ArcadiaNexus.BLD_Engine
    local data=board.resultData or {}
    UI.ShowArcadeResult(self._fieldFrame, {
        title      = _L["gameover_title"],
        titleColor = { 1, 0.3, 0.3 },
        score      = board.score,
        gameId     = "BLOCKDROP",
        difficulty = "normal",
        xp=data.awardedXP or 0, gold=data.awardedGold or 0,
        isCurrent=function() return E._board==board and E.state=="GAMEOVER" end,
        result     = "LOSS",
        lines      = { _L["gameover_lines"] .. (board.lines or 0) },
        L          = _L,
        onRetry    = function()
            local E = ArcadiaNexus.BLD_Engine
            if E then E:StartGame({ mode = "new",slot=E.activeSlot }) end
        end,
        onExit     = function()
            local E = ArcadiaNexus.BLD_Engine
            if E then E:StopGame() end
            R:EnterIdleState()
        end,
    })
end

-- ============================================================
-- RefreshTheme (vom Settings-Panel)
-- ============================================================
function R:RefreshTheme()
    local E = ArcadiaNexus.BLD_Engine
    if E and (E.state == "PLAYING" or E.state == "PAUSED") and E._board then
        self:FullRedraw(E._board)
    end
end

-- ============================================================
-- REGISTRIERUNG (Datei-Ebene)
-- ============================================================
-- [GAMEHUB_REGISTERED]
ArcadiaNexus.RegisterGame({ save = { slots = 3 },
    id        = "BLOCKDROP",
    label     = "BlockDrop",
    renderer  = "BLD_Renderer",
    engine    = "BLD_Engine",
    container = "_tetContainer",
    category  = "ARCADE",
    logo      = LOGO,
    xp        = 10,
    -- Gamepad (Roadmap 1.5, Schritt 6): Aktionen lösen denselben Weg aus wie die Tastatur (gehalten = Wiederholung).
    -- Harter Fall bewusst nicht auf Steuerkreuz oben: der linke Stick würde ihn sonst versehentlich auslösen.
    input = {
        actions = {
            { id = "LEFT",   key = "LEFT",  pad = "PADDLEFT",   hold = true, labelKey = "pad_action_left" },
            { id = "RIGHT",  key = "RIGHT", pad = "PADDRIGHT",  hold = true, labelKey = "pad_action_right" },
            { id = "DOWN",   key = "DOWN",  pad = "PADDDOWN",   hold = true, labelKey = "pad_action_softdrop" },
            { id = "ROTATE", key = "UP",    pad = "PAD1",       labelKey = "pad_action_rotate" },
            { id = "DROP",   key = "SPACE", pad = "PAD2",       labelKey = "pad_action_harddrop" },
            { id = "PAUSE",  key = "P",     pad = "PADFORWARD", labelKey = "pad_action_pause" },
        },
        send = function(key, down)
            local E = ArcadiaNexus.BLD_Engine
            if down then E:HandlePlayKey(key) else E:HandleKeyUp(key) end
        end,
    },
})

function R:ShowInvalidSave()
    local L=ArcadiaNexus.GetLocaleTable("BLOCKDROP")
    local UI=ArcadiaNexus.UI
    if UI.ShowChoicePopup then
        UI.ShowChoicePopup({parent=self.frame,title=L.invalid_save,body=L.invalid_save_body,
            buttons={{label=L.btn_menu,onClick=function() UI.HideChoicePopup(self.frame) end}}})
    end
end

--- "+2 Reihen" rechts in der Kopfzeile; die Engine zählt die Zeit mit dem Spieltakt herunter.
function R:ShowLineFeedback(lines)
    local L = ArcadiaNexus.GetLocaleTable("BLOCKDROP")
    self._lineFeedback:SetText("+" .. lines .. " " .. L.label_lines)
    self._lineFeedback:Show()
    self._lineFeedbackT = CFG.info_time
end

function R:UpdateFeedback(dt)
    if not self._lineFeedbackT then return end
    self._lineFeedbackT = self._lineFeedbackT - dt
    if self._lineFeedbackT <= 0 then
        self._lineFeedbackT = nil
        self._lineFeedback:Hide()
    end
end

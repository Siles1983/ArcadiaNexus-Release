--[[
    ArcadiaNexus
    Games/Sudoku/Renderer.lua
    Archiv der Kirin Tor (docs/GDD/Sudoku/01_GDD.md)

    Aufbau von hinten nach vorn: Archiv (sdk_archive), Felder aus Stein und Pergament mit Runenkreis, Klecks, Schein und Ziffer,
    Messingstege, Auswahl- und Mausrahmen, Archivarin, Rahmen mit Kopfzeile. Zahlenauswahl, Speichermenü und Dialoge liegen darüber.

    Die Engine meldet nur den neuen Stand. Gezeichnet wird immer gleich der Endstand; der Renderer merkt sich die zuletzt
    gezeichnete Tafel (_shown) und legt nur auf den Unterschied eine Bewegung. Beim Start und Fortsetzen gibt es keine.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.SDK_Renderer = {}
local Renderer = ArcadiaNexus.SDK_Renderer

local Animate, StopAnimation = ArcadiaNexus.GameLoop.Animate, ArcadiaNexus.GameLoop.StopAnimation
local _dialogGuard = ArcadiaNexus.TimerGuard.New()

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    canvas_w    = 600,
    canvas_h    = 498,
    field_x     = 20,
    field_y     = 36,
    field_w     = 560,
    field_h     = 436,
    board_x     = 9,             -- Tafel samt Außenstegen
    board_y     = 9,
    board       = 418,
    cell_size   = 44,
    thin_gap    = 1,
    bar         = 4,             -- Messingsteg
    digit       = 26,
    note        = 12,
    mark        = 48,            -- Auswahl- und Mausrahmen
    rune        = 40,
    blot        = 36,
    sign_x      = 498,           -- Schilder: Mitte
    sign_w      = 116,
    sign_h      = 40,
    diff_y      = 30,
    solved_y    = 76,
    mistakes_y  = 122,
    figure_x    = 495,           -- Archivarin: Mitte und Unterkante des Bilds, die Füße stehen bei y 324
    figure_y    = 329,
    figure      = 130,
    breath      = 0.02,
    breath_time = 3.2,
    ink_time    = 0.12,          -- Ziffer setzen
    ink_scale   = 1.25,
    blot_time   = 0.15,          -- Fehler
    shake       = 2,
    shake_time  = 0.25,
    brow_time   = 1.5,
    unit_run    = 0.16,          -- Schein über eine fertige Einheit: Laufzeit und Dauer je Feld, zusammen 0,4 s
    unit_pulse  = 0.24,
    all_run     = 0.35,          -- Schein über die gelöste Tafel, zusammen 0,6 s
    all_pulse   = 0.25,
    dialog_in   = 0.8,           -- so viel später kommt der Ergebnisdialog; gebucht ist dann längst
    head_y      = 235,           -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo        = 340,
    frame_w     = 620,
    frame_h     = 514,
    pick_w      = 132,           -- Zahlenauswahl; das Blatt ragt rundum etwas über den Frame
    pick_h      = 186,
    pick_art_w  = 148,
    pick_art_h  = 204,
    seal        = 38,
    seal_gap    = 2,
    seal_x      = 7,
    seal_y      = 26,
    pick_btn_w  = 58,
    pick_btn_h  = 26,
    dd_w        = 120,
    btn_w       = 144,
    btn_h       = 32,
}

local ASSET      = "Interface\\AddOns\\ArcadiaNexus\\Games\\Sudoku\\assets\\"
local LOGO       = ASSET .. "sdk_logo"
local FONT       = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local FONT_STONE = "Fonts\\MORPHEUS.TTF"
local PRELOAD    = { "sdk_archivist_happy", "sdk_archivist_brow", "sdk_blot", "sdk_rune", "sdk_fx_glow", "sdk_select", "sdk_hover",
    "sdk_picker", "sdk_seal" }

-- Kontraste im Konzept §2 und an der Stilprobe gemessen
local INK_STONE  = { 0.141, 0.118, 0.173 }      -- 241E2C
local INK_OWN    = { 0.110, 0.227, 0.525 }      -- 1C3A86
local INK_WRONG  = { 0.180, 0.024, 0.024 }      -- 2E0606
local INK_NOTE   = { 0.369, 0.286, 0.196 }      -- 5E4932
local STONE_EDGE = { 0.808, 0.780, 0.839 }      -- CEC7D6, helle Unterkante der gemeißelten Ziffer
local WARM       = { 1.00, 0.94, 0.80 }         -- Zeile, Spalte und Block der Auswahl

Renderer.frame          = nil
Renderer._canvas        = nil
Renderer._controlsFrame = nil
Renderer._fieldFrame    = nil
Renderer._borderFrame   = nil
Renderer._logoTex       = nil
Renderer.state          = "IDLE"
Renderer.cells          = {}
Renderer.gridHolder     = nil
Renderer.popup          = nil
Renderer.popupOpen      = false
Renderer.popupTargetR   = nil
Renderer.popupTargetC   = nil
Renderer._startBtn      = nil
Renderer._shown         = nil    -- zuletzt gezeichnete Tafel
Renderer._fx            = {}     -- laufende Bewegungen, je Schlüssel höchstens eine

local function Text() return ArcadiaNexus.GetLocaleTable("SUDOKU") end

local function SetArt(tex, name) tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

--- Linke bzw. obere Kante der Spalte oder Zeile i in der Tafel.
local function CellEdge(i)
    return CFG.bar + (i - 1) * (CFG.cell_size + CFG.thin_gap) + math.floor((i - 1) / 3) * (CFG.bar - CFG.thin_gap)
end

local function Ring(r, c, at) return math.max(math.abs(r - at.r), math.abs(c - at.c)) end

-- Alle 27 Einheiten als Feldlisten: 9 Zeilen, 9 Spalten, 9 Blöcke
local UNITS = {}
for i = 1, 9 do
    local row, col, box = {}, {}, {}
    for k = 1, 9 do
        row[k] = { r = i, c = k }
        col[k] = { r = k, c = i }
        box[k] = { r = math.floor((i - 1) / 3) * 3 + math.floor((k - 1) / 3) + 1, c = (i - 1) % 3 * 3 + (k - 1) % 3 + 1 }
    end
    UNITS[i], UNITS[9 + i], UNITS[18 + i] = row, col, box
end

-- ============================================================
-- INIT
-- ============================================================
function Renderer:Init()
    self:_CreateMainFrame()
    self:_CreateFieldFrame()
    self:_CreateGrid()
    self:_CreateBorderFrame()
    self:_CreateSigns()
    self:_CreateFigure()
    self:_CreatePopup()
    self:_CreateControls()
    self:_CreateSlotMenu()
    self:EnterIdleState()

    local Engine = ArcadiaNexus.Engine
    Engine:On("SDK_GAME_STARTED",  function(s) Renderer:OnGameStarted(s)  end)
    Engine:On("SDK_CELL_SELECTED", function(s) Renderer:OnCellSelected(s) end)
    Engine:On("SDK_BOARD_UPDATED", function(s, keep) Renderer:OnBoardUpdated(s, keep) end)
    Engine:On("SDK_CELL_CLEARED",  function(s) Renderer:OnBoardUpdated(s) end)
    Engine:On("SDK_GAME_COMPLETE", function(s, data) Renderer:OnGameComplete(s, data) end)
    Engine:On("SDK_RESULT_FAILED", function(s) Renderer:OnResultFailed(s) end)
    Engine:On("SDK_GAME_STOPPED",  function() Renderer:EnterIdleState() end)
end

function Renderer:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end

    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_SDK_Container",
        designW   = CFG.canvas_w,
        designH   = CFG.canvas_h,
    })
    local container = viewport.outer
    container:Hide()
    self.frame = container
    self._canvas = viewport.canvas
    _G.ArcadiaNexus._sdkContainer = container

    container:SetScript("OnHide", function()
        Renderer:_StopEffects()
        ArcadiaNexus.GameSession:HandleRendererHide("SUDOKU", ArcadiaNexus.SDK_Engine, function(E)
            if E.activeGame then
                return E:StopGame()
            end
        end)
    end)

    -- Tastatur: nur im laufenden Spiel und ohne offenen Fremddialog. Das eigene
    -- Zahlenpopup meldet sich nicht als Overlay an, es nimmt die Ziffern selbst.
    container:EnableKeyboard(true); ArcadiaNexus.UI.SetKeyPropagation(container, true)
    container:SetScript("OnKeyDown", function(frame, key)
        ArcadiaNexus.UI.SetKeyPropagation(frame, true)
        local E = ArcadiaNexus.SDK_Engine
        if not E or E.state ~= "PLAYING" or not ArcadiaNexus.GameSession:IsCurrent("SUDOKU", E._sessionId) then return end
        if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
        if IsAltKeyDown and IsAltKeyDown() or IsShiftKeyDown and IsShiftKeyDown() then return end
        local UI = ArcadiaNexus.UI
        if UI.IsInputOverlayOpen and UI.IsInputOverlayOpen() then return end
        if E:HandleKey(key, IsControlKeyDown and IsControlKeyDown()) then ArcadiaNexus.UI.SetKeyPropagation(frame, false) end
    end)
end

-- ============================================================
-- ARCHIV, LOGO, RAHMEN
-- ============================================================
function Renderer:_CreateFieldFrame()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    -- Vorab laden: Alle Bilder liegen einmal verdeckt hinter dem deckenden Archiv, so wartet kein Wechsel auf eine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "sdk_archive", 0):SetAllPoints(field)

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.board_x + CFG.board / 2 - CFG.field_w / 2,
        y = CFG.field_h / 2 - CFG.board_y - CFG.board / 2,
    })
end

--- Rahmen um das ganze Fenster: außerhalb der Öffnung deckend, die Kopfzeile steht im oberen Band.
function Renderer:_CreateBorderFrame()
    if self._borderFrame then return end
    local canvas = self._canvas
    local bf = CreateFrame("Frame", nil, canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 10)
    self._borderFrame = bf
    Art(bf, "ARTWORK", "sdk_frame"):SetAllPoints(bf)

    self._headFS = bf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w)
end

-- ============================================================
-- TAFEL
-- ============================================================
function Renderer:_CreateGrid()
    if self.gridHolder then return end
    local field = self._fieldFrame
    local holder = CreateFrame("Frame", nil, field)
    holder:SetSize(CFG.board, CFG.board)
    holder:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.board_x, -CFG.board_y)
    holder:SetFrameLevel(field:GetFrameLevel() + 1)
    self.gridHolder = holder

    for r = 1, 9 do
        self.cells[r] = {}
        for c = 1, 9 do self.cells[r][c] = self:_CreateCell(r, c) end
    end

    -- Stege und Rahmen liegen über den Feldern und fangen keine Maus
    local top = CreateFrame("Frame", nil, holder)
    top:SetAllPoints(holder)
    top:SetFrameLevel(field:GetFrameLevel() + 4)
    self._topFrame = top
    for i = 0, 3 do
        local at = i * (3 * CFG.cell_size + 2 * CFG.thin_gap + CFG.bar)
        local down = Art(top, "BORDER", "sdk_bar_brass")
        down:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)     -- um 90° gegen den Uhrzeigersinn, Lichtkante links
        down:SetSize(CFG.bar, CFG.board)
        down:SetPoint("TOPLEFT", top, "TOPLEFT", at, 0)
        local across = Art(top, "ARTWORK", "sdk_bar_brass")
        across:SetSize(CFG.board, CFG.bar)
        across:SetPoint("TOPLEFT", top, "TOPLEFT", 0, -at)
    end
    self._selectTex = Art(top, "OVERLAY", "sdk_select", 1)
    self._hoverTex = Art(top, "OVERLAY", "sdk_hover", 2)
    for _, tex in ipairs({ self._selectTex, self._hoverTex }) do
        tex:SetSize(CFG.mark, CFG.mark)
        tex:Hide()
    end
end

function Renderer:_CreateCell(r, c)
    local size = CFG.cell_size
    local tf = CreateFrame("Button", nil, self.gridHolder)
    tf:SetSize(size, size)
    tf:SetFrameLevel(self.gridHolder:GetFrameLevel() + 1)
    tf:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    tf:EnableMouse(true)

    local cd = { r = r, c = c, frame = tf, notes = {} }
    cd.bg = Art(tf, "BACKGROUND")
    cd.bg:SetAllPoints(tf)
    local function Mark(layer, name, px)
        local tex = Art(tf, layer, name)
        tex:SetSize(px, px)
        tex:SetPoint("CENTER", tf, "CENTER", 0, 0)
        tex:Hide()
        return tex
    end
    cd.rune = Mark("BORDER", "sdk_rune", CFG.rune)
    cd.rune:SetVertexColor(0.416, 0.247, 0.659, 0.8)
    cd.blot = Mark("ARTWORK", "sdk_blot", CFG.blot)
    -- Bewusst ohne ADD: auf dem hellen Pergament wäre der Schein sonst nicht zu sehen
    cd.glow = Mark("ARTWORK", "sdk_fx_glow", size)
    cd.glow:SetVertexColor(1, 0.690, 0.125, 1)

    cd.label = tf:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    cd.label:SetPoint("CENTER", tf, "CENTER", 0, 0)
    for n = 1, 9 do
        local fs = tf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetFont(FONT, CFG.note, "")
        fs:SetShadowOffset(0, 0)
        fs:SetTextColor(INK_NOTE[1], INK_NOTE[2], INK_NOTE[3], 1)
        fs:SetPoint("CENTER", tf, "TOPLEFT", ((n - 1) % 3 + 0.5) * size / 3, -(math.floor((n - 1) / 3) + 0.5) * size / 3)
        cd.notes[n] = fs
    end
    self:_PlaceCell(cd, 0)

    tf:SetScript("OnClick", function(_, btn) Renderer:_OnCellClick(r, c, btn) end)
    tf:SetScript("OnEnter", function()
        if ArcadiaNexus.SDK_Engine.state ~= "PLAYING" then return end
        Renderer:_MarkCell(Renderer._hoverTex, r, c)
    end)
    tf:SetScript("OnLeave", function() Renderer._hoverTex:Hide() end)
    return cd
end

function Renderer:_PlaceCell(cd, dx)
    cd.frame:ClearAllPoints()
    cd.frame:SetPoint("TOPLEFT", self.gridHolder, "TOPLEFT", CellEdge(cd.c) + dx, -CellEdge(cd.r))
end

function Renderer:_MarkCell(tex, r, c)
    local over = (CFG.mark - CFG.cell_size) / 2
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", self._topFrame, "TOPLEFT", CellEdge(c) - over, -(CellEdge(r) - over))
    tex:Show()
end

function Renderer:_OnCellClick(r, c, btn)
    if btn == "RightButton" then
        self:ClosePopup()
        ArcadiaNexus.SDK_Engine:HandleCellRightClick(r, c)
    elseif self.popupOpen and self.popupTargetR == r and self.popupTargetC == c then
        self:ClosePopup()
    else
        ArcadiaNexus.SDK_Engine:HandleCellClick(r, c)
    end
end

-- ============================================================
-- SCHILDER, KOPFZEILE
-- ============================================================
function Renderer:_CreateSigns()
    if self._signs then return end
    local field, UI = self._fieldFrame, ArcadiaNexus.UI
    self._signs = {}
    local function Sign(y)
        local box, fs = UI.CreateHudStatBox(field, {
            w = CFG.sign_w, h = CFG.sign_h, point = "CENTER", relativePoint = "TOPLEFT",
            x = CFG.sign_x, y = -y, alpha = 0.75, shown = false,
        })
        self._signs[#self._signs + 1] = box
        return fs
    end
    self._diffFS = Sign(CFG.diff_y)
    self._solvedFS = Sign(CFG.solved_y)
    self._mistakesFS = Sign(CFG.mistakes_y)
end

function Renderer:_ShowSigns(on)
    for _, box in ipairs(self._signs) do
        if on then box:Show() else box:Hide() end
    end
end

--- „Gelöst“ steht in der Bestenliste und ändert sich nur beim Start und beim Lösen.
function Renderer:_UpdateSolved(difficulty)
    local entry = ArcadiaNexus.ScoreManager:GetScores("SUDOKU", difficulty)
    self._solvedFS:SetText(Text().hud_highscore .. " " .. (entry and entry.wins or 0))
end

function Renderer:_UpdateTexts(state)
    local L = Text()
    local diff = L["diff_" .. state.difficulty]
    self._diffFS:SetText(diff .. " · " .. state.score)
    self._mistakesFS:SetText(L.hud_mistakes .. " " .. state.mistakes)
    self._headFS:SetText(state.notesMode and state.phase == "PLAYING" and L.btn_notes or string.format(L.slot_info, diff, state.moves))
end

-- ============================================================
-- ARCHIVARIN
-- ============================================================
function Renderer:_CreateFigure()
    if self._figureFrame then return end
    local f = CreateFrame("Frame", nil, self._fieldFrame)
    f:SetSize(CFG.figure, CFG.figure)
    f:SetPoint("BOTTOM", self._fieldFrame, "TOPLEFT", CFG.figure_x, -CFG.figure_y)
    f:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 5)
    self._figureFrame = f
    self._figure = Art(f, "ARTWORK")
    self._figure:SetSize(CFG.figure, CFG.figure)
    self._figure:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
end

function Renderer:_SetMood(mood)
    if mood == self._mood then return end
    self._mood = mood
    SetArt(self._figure, "sdk_archivist_" .. mood)
end

--- Atmen in der Startansicht: Das Bild hängt an der Unterkante, darum stehen die Füße fest.
function Renderer:_SetBreath(on)
    StopAnimation(self._figureFrame)
    self._figure:SetHeight(CFG.figure)
    if not on then return end
    local t = 0
    Animate(self._figureFrame, function(dt)
        t = (t + dt) % CFG.breath_time
        self._figure:SetHeight(CFG.figure * (1 + CFG.breath * (1 - math.cos(t / CFG.breath_time * 2 * math.pi)) / 2))
    end)
end

-- ============================================================
-- ZAHLENAUSWAHL (Pergamentblatt mit Wachssiegeln)
-- ============================================================
function Renderer:_CreatePopup()
    if self.popup then return end
    local L, UI = Text(), ArcadiaNexus.UI
    local pop = CreateFrame("Frame", nil, self._canvas)
    pop:SetSize(CFG.pick_w, CFG.pick_h)
    pop:SetFrameStrata("DIALOG")
    -- Der Hub selbst beginnt bei Ebene 100, die Auswahl bleibt darüber
    pop:SetFrameLevel(self._canvas:GetFrameLevel() + 100)
    pop:Hide()
    pop:EnableMouse(true)
    local sheet = Art(pop, "BACKGROUND", "sdk_picker")
    sheet:SetSize(CFG.pick_art_w, CFG.pick_art_h)
    sheet:SetPoint("CENTER", pop, "CENTER", 0, 0)

    pop.title = pop:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pop.title:SetPoint("TOP", pop, "TOP", 0, -8)
    pop.title:SetTextColor(0.227, 0.141, 0.078, 1)
    pop.title:SetShadowOffset(0, 0)
    pop.numBtns, pop.menuButtons = {}, {}
    for n = 1, 9 do
        local btn = self:_CreateSeal(pop, n)
        pop.numBtns[n], pop.menuButtons[n] = btn, btn
    end

    pop.clearBtn = UI.CreateArcadiaButton(pop, L.btn_clear, CFG.pick_btn_w, CFG.pick_btn_h)
    pop.clearBtn:SetPoint("BOTTOMLEFT", pop, "BOTTOMLEFT", CFG.seal_x, 8)
    pop.clearBtn:SetScript("OnClick", function()
        ArcadiaNexus.SDK_Engine:HandleCellRightClick(Renderer.popupTargetR, Renderer.popupTargetC)
    end)
    pop.undoBtn = UI.CreateArcadiaButton(pop, L.btn_undo, CFG.pick_btn_w, CFG.pick_btn_h)
    pop.undoBtn:SetPoint("BOTTOMRIGHT", pop, "BOTTOMRIGHT", -CFG.seal_x, 8)
    pop.undoBtn:SetScript("OnClick", function() ArcadiaNexus.SDK_Engine:HandleUndo() end)
    pop.menuButtons[10], pop.menuButtons[11] = pop.clearBtn, pop.undoBtn
    self.popup = pop
end

function Renderer:_CreateSeal(pop, n)
    local step = CFG.seal + CFG.seal_gap
    local btn = CreateFrame("Button", nil, pop)
    btn:SetSize(CFG.seal, CFG.seal)
    btn:SetPoint("TOPLEFT", pop, "TOPLEFT", CFG.seal_x + (n - 1) % 3 * step, -(CFG.seal_y + math.floor((n - 1) / 3) * step))
    local wax = Art(btn, "ARTWORK", "sdk_seal")
    wax:SetAllPoints(btn)
    local shine = Art(btn, "HIGHLIGHT", "sdk_seal")
    shine:SetAllPoints(btn)
    shine:SetBlendMode("ADD")
    shine:SetAlpha(0.35)
    btn.digit = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    btn.digit:SetPoint("CENTER", btn, "CENTER", 0, 0)
    btn.digit:SetTextColor(1, 0.949, 0.8, 1)
    btn.digit:SetText(tostring(n))
    btn:SetScript("OnMouseDown", function() wax:SetVertexColor(0.7, 0.7, 0.7, 1) end)
    btn:SetScript("OnMouseUp", function() wax:SetVertexColor(1, 1, 1, 1) end)
    -- Schließt der Klick die Auswahl, kommt kein OnMouseUp mehr
    btn:SetScript("OnHide", function() wax:SetVertexColor(1, 1, 1, 1) end)
    btn:SetScript("OnClick", function() ArcadiaNexus.SDK_Engine:HandleNumberInput(n) end)
    return btn
end

function Renderer:OpenPopup(r, c)
    local cd = self.cells[r] and self.cells[r][c]
    if not cd then return end
    self._padCell     = cd.frame -- Gamepad-Fokus: nach dem Schließen zurück auf diese Zelle
    self.popupOpen    = true
    self.popupTargetR = r
    self.popupTargetC = c
    local L, pop = Text(), self.popup
    local state = ArcadiaNexus.SDK_Engine.activeGame:GetBoardState()
    local x = CFG.field_x + CFG.board_x + CellEdge(c) + CFG.cell_size + 12
    local y = CFG.field_y + CFG.board_y + CellEdge(r)
    x = math.max(8, math.min(x, CFG.canvas_w - CFG.pick_w - 8))
    y = math.max(8, math.min(y, CFG.canvas_h - CFG.pick_h - 8))
    pop:ClearAllPoints()
    pop:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", x, -y)
    pop.title:SetText(state.notesMode and L.picker_notes or L.picker_number)
    -- Neunmal gesetzte Ziffern werden blasser, bleiben aber wählbar
    for n = 1, 9 do
        pop.numBtns[n]:SetAlpha(#ArcadiaNexus.SDK_Logic:GetHighlightCells(state.grid, n) >= 9 and 0.45 or 1)
    end
    if state.canUndo then pop.undoBtn:Enable() else pop.undoBtn:Disable() end
    pop:SetFrameLevel(self._canvas:GetFrameLevel() + 100)
    pop:Show()
    pop:Raise()
end

function Renderer:ClosePopup()
    self.popupOpen    = false
    self.popupTargetR = nil
    self.popupTargetC = nil
    if self.popup then self.popup:Hide() end
end

-- ============================================================
-- STEUERLEISTE, SPEICHERMENÜ
-- ============================================================
function Renderer:_CreateControls()
    local L, UI, S = Text(), ArcadiaNexus.UI, ArcadiaNexus.SDK_Settings
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    local anchor = CreateFrame("Frame", nil, cf)
    anchor:SetSize(CFG.dd_w, CFG.btn_h)
    anchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._diffDropdown = UI.CreateSimpleDropdown(anchor, 0, 0, CFG.dd_w, "", {
        { key = "easy", label = L.diff_easy }, { key = "normal", label = L.diff_normal }, { key = "hard", label = L.diff_hard },
    }, function() return S:Get("difficulty") or "normal" end, function(key) S:Set("difficulty", key) end)

    self._startBtn = UI.CreateArcadiaButton(cf, L.btn_start, CFG.btn_w, CFG.btn_h)
    self._startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    self._startBtn:SetScript("OnClick", function()
        if Renderer.state == "SLOT_MENU" then Renderer:EnterIdleState()
        elseif ArcadiaNexus.SDK_Engine.activeGame then ArcadiaNexus.SDK_Engine:SaveAndPause()
        else Renderer:ShowSlots() end
    end)

    self._notesCheckbox, self._notesCheck = UI.CreateBarCheckbox(cf, L.btn_notes, { chkY = 0 })
    self._notesCheck:SetScript("OnClick", function(chk) ArcadiaNexus.SDK_Engine:ToggleNotesMode(chk:GetChecked()) end)
    self._notesCheckbox:SetPoint("CENTER", cf, "CENTER", bar.segX[3], 0)
    self._notesCheckbox:Hide()
end

function Renderer:_CreateSlotMenu()
    local A=ArcadiaNexus; local S,E,L=A.SDK_Settings,A.SDK_Engine,A.GetLocaleTable("SUDOKU")
    self._slotMenu=A.UI.CreateSaveSlotMenu({
        parent=self._canvas,maxSlots=S.MAX_SLOTS,L=L,
        prepare=function() S:CleanSlots() end,
        loadSlot=function(slot) return S:LoadSlot(slot) end,
        deleteSlot=function(slot) return S:DeleteSlot(slot) end,
        canContinue=function(save) return E:CanContinueSave(save) end,
        formatInfo=function(save)
            if not A.SDK_Logic:ValidateSave(save) then return L.slot_invalid end
            return string.format(L.slot_info,L["diff_"..save.difficulty],save.moves)
                .. (save.resultPending and (" · "..L.result_pending) or (save.phase=="COMPLETE" and (" · "..L.slot_finished) or ""))
        end,
        isPaused=function(save) return save.phase=="PLAYING" or save.resultPending end,
        onNewGame=function(slot) E:StartGame({slot=slot,overwrite=true}) end,
        onContinue=function(slot) E:StartGame({slot=slot,mode="continue"}) end,
    })
end

--- Speichermenü: nur das Archiv mit der leeren Tafel bleibt dahinter stehen.
function Renderer:ShowSlots()
    ArcadiaNexus.SDK_Engine:SaveAndPause()
    self:EnterIdleState()
    self.state = "SLOT_MENU"
    self._logoTex:Hide()
    self:_SetBreath(false)
    self._figureFrame:Hide()
    self._headFS:SetText("")
    self._slotMenu:Show()
    self._startBtn:SetLabel(Text().btn_back)
end

-- ============================================================
-- TAFEL ZEICHNEN
-- ============================================================
--- Bild und Schrift des Felds wechseln nur, wenn sich die Art der Ziffer ändert.
function Renderer:_SetInk(cd, kind)
    if cd.ink == kind then return end
    cd.ink = kind
    local stone = kind == "stone" or kind == "stone_wrong"
    -- Pergamentvariante fest je Feld, damit beim Neuzeichnen nichts springt
    SetArt(cd.bg, stone and "sdk_cell_stone" or "sdk_cell_paper_" .. (1 + math.floor((cd.r * 5 + cd.c * 3 + cd.r * cd.c) / 2) % 2))
    if not stone or cd.label:SetFont(FONT_STONE, CFG.digit, "") == false then cd.label:SetFont(FONT, CFG.digit, "") end
    local ink = kind == "stone" and INK_STONE or kind == "own" and INK_OWN or INK_WRONG
    cd.label:SetTextColor(ink[1], ink[2], ink[3], 1)
    cd.label:SetShadowColor(STONE_EDGE[1], STONE_EDGE[2], STONE_EDGE[3], 1)
    cd.label:SetShadowOffset(0, kind == "stone" and -1 or 0)
end

--- Zeigt den Stand sofort und ohne Bewegung.
function Renderer:RenderBoard(state)
    self._logoTex:Hide()
    self.gridHolder:Show()
    local Logic = ArcadiaNexus.SDK_Logic
    local playing = state.phase == "PLAYING"
    local sel = playing and state.selected or nil
    local same = playing and state.highlightNum
    local shown = { grid = {}, errors = {}, mistakes = state.mistakes, units = {} }

    for r = 1, 9 do
        shown.grid[r], shown.errors[r] = {}, {}
        for c = 1, 9 do
            local cd, num, wrong = self.cells[r][c], state.grid[r][c], state.errors[r][c]
            shown.grid[r][c], shown.errors[r][c] = num, wrong
            self:_SetInk(cd, (state.fixed[r][c] and "stone" or "own") .. (wrong and "_wrong" or ""))
            local lit = sel and (r == sel.r or c == sel.c or Logic:GetBoxIndex(r, c) == Logic:GetBoxIndex(sel.r, sel.c))
            if lit then cd.bg:SetVertexColor(WARM[1], WARM[2], WARM[3], 1) else cd.bg:SetVertexColor(1, 1, 1, 1) end
            if same and num == same and not wrong then cd.rune:Show() else cd.rune:Hide() end
            if wrong then cd.blot:Show() else cd.blot:Hide() end
            cd.label:SetText(num ~= 0 and tostring(num) or "")
            for n = 1, 9 do cd.notes[n]:SetText(num == 0 and state.notes[r][c][n] and tostring(n) or "") end
            -- Vorgaben bleiben zur Orientierung wählbar, vor Änderungen schützt das Spiel
            if playing then cd.frame:Enable() else cd.frame:Disable() end
        end
    end
    for i, unit in ipairs(UNITS) do
        local done = true
        for _, at in ipairs(unit) do
            if shown.grid[at.r][at.c] == 0 or shown.errors[at.r][at.c] then done = false; break end
        end
        shown.units[i] = done
    end

    if sel then self:_MarkCell(self._selectTex, sel.r, sel.c) else self._selectTex:Hide() end
    if not playing then self._hoverTex:Hide() end
    self:_UpdateTexts(state)
    self._shown = shown
end

--- Zeichnet den Stand und bewegt, was sich seit dem letzten Mal geändert hat.
function Renderer:_Update(state)
    local old = self._shown
    self:RenderBoard(state)
    local new, from = self._shown, nil
    for r = 1, 9 do
        for c = 1, 9 do
            local cd = self.cells[r][c]
            local changed = new.grid[r][c] ~= old.grid[r][c]
            if changed then from = cd end
            if changed and new.grid[r][c] ~= 0 then self:_PlayInk(cd) end
            if new.errors[r][c] and (changed or not old.errors[r][c]) then self:_PlayBlot(cd) end
        end
    end
    if not from then return end
    if state.phase ~= "PLAYING" then
        self:_PlaySolved(state, from)
        return
    end
    if new.mistakes > old.mistakes then self:_PlayMistake(from) end
    -- Nur Einheiten der gesetzten Ziffer: Ein berichtigter Fehler gibt auch andere, längst fertige Einheiten wieder frei
    local box = 18 + ArcadiaNexus.SDK_Logic:GetBoxIndex(from.r, from.c)
    for _, i in ipairs({ from.r, 9 + from.c, box }) do
        local unit = UNITS[i]
        if new.units[i] and not old.units[i] then
            for _, at in ipairs(unit) do
                self:_PlayGlow(self.cells[at.r][at.c], Ring(at.r, at.c, from) / 8 * CFG.unit_run, CFG.unit_pulse, 0.7)
            end
        end
    end
end

-- ============================================================
-- BEWEGUNG
-- Ein Taktgeber (_topFrame) für alles. Jede Bewegung liegt nur auf dem fertigen Bild: done() stellt den Endstand her.
-- ============================================================
function Renderer:_AddFx(key, time, delay, draw, done)
    self:_DropFx(key)
    self._fx[#self._fx + 1] = { key = key, t = -delay, time = time, draw = draw, done = done }
    if #self._fx > 1 then return end
    Animate(self._topFrame, function(dt)
        for i = #self._fx, 1, -1 do
            local fx = self._fx[i]
            fx.t = fx.t + dt
            if fx.t >= fx.time then
                table.remove(self._fx, i)
                fx.done()
            elseif fx.t >= 0 and fx.draw then
                fx.draw(fx.t / fx.time)
            end
        end
        if #self._fx == 0 then return false end
    end)
end

function Renderer:_DropFx(key)
    for i = #self._fx, 1, -1 do
        local fx = self._fx[i]
        if fx.key == key then
            table.remove(self._fx, i)
            fx.done()
        end
    end
end

--- Bricht alles ab: Bewegungen und den verzögerten Dialog.
function Renderer:_StopEffects()
    _dialogGuard:Cancel()
    if not self._topFrame then return end
    StopAnimation(self._topFrame)
    local list = self._fx
    self._fx = {}
    for _, fx in ipairs(list) do fx.done() end
end

local function Key(name, cd) return name .. (cd.r * 10 + cd.c) end

function Renderer:_PlayInk(cd)
    cd.label:SetScale(CFG.ink_scale)
    self:_AddFx(Key("ink", cd), CFG.ink_time, 0, function(u) cd.label:SetScale(CFG.ink_scale + (1 - CFG.ink_scale) * u) end,
        function() cd.label:SetScale(1) end)
end

function Renderer:_PlayBlot(cd)
    local function Size(px) cd.blot:SetSize(px, px) end
    Size(CFG.blot * 0.3)
    self:_AddFx(Key("blot", cd), CFG.blot_time, 0, function(u) Size(CFG.blot * (0.3 + 0.7 * u)) end, function() Size(CFG.blot) end)
end

function Renderer:_PlayMistake(cd)
    self:_AddFx(Key("shake", cd), CFG.shake_time, 0, function(u) self:_PlaceCell(cd, CFG.shake * math.sin(u * 6 * math.pi) * (1 - u)) end,
        function() self:_PlaceCell(cd, 0) end)
    self:_AddFx("mood", CFG.brow_time, 0, nil, function() self:_SetMood("focus") end)
    self:_SetMood("brow")
end

function Renderer:_PlayGlow(cd, delay, time, strength)
    self:_AddFx(Key("glow", cd), time, delay, function(u)
        cd.glow:SetAlpha(strength * math.sin(u * math.pi))
        cd.glow:Show()
    end, function() cd.glow:Hide() end)
end

--- Der Schein läuft von der letzten Ziffer über die ganze Tafel, die Steinplatten leuchten stärker.
function Renderer:_PlaySolved(state, from)
    for r = 1, 9 do
        for c = 1, 9 do
            self:_PlayGlow(self.cells[r][c], Ring(r, c, from) / 8 * CFG.all_run, CFG.all_pulse, state.fixed[r][c] and 1 or 0.6)
        end
    end
end

-- ============================================================
-- ANSICHTEN
-- ============================================================
function Renderer:EnterIdleState()
    local L = Text()
    self:_StopEffects()
    self.state = "IDLE"
    self:ClosePopup()
    self._slotMenu:Hide()
    self._notesCheckbox:Hide()
    self._diffDropdown:SetEnabled(true)
    self._diffDropdown:RefreshDisplay()
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self.gridHolder:Hide()
    self._hoverTex:Hide()
    self:_ShowSigns(false)
    self._logoTex:Show()
    self:_SetMood("focus")
    self._figureFrame:Show()
    self:_SetBreath(true)
    self._headFS:SetText(L.hint_start)
    self._startBtn:SetLabel(L.btn_start)
end

function Renderer:OnGameStarted(state)
    self:_StopEffects()
    -- Ein gelöstes Rätsel mit offener Buchung zeigt sein Ergebnis gleich, ohne Bewegung
    self.state = state.phase == "PLAYING" and "PLAYING" or "RESULT_PENDING"
    self:ClosePopup()
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self._slotMenu:Hide()
    self._diffDropdown:SetEnabled(false)
    self._diffDropdown:RefreshDisplay()
    self._notesCheckbox:Show()
    self._notesCheck:SetChecked(state.notesMode)
    self._startBtn:SetLabel(Text().btn_exit)
    self:_SetBreath(false)
    self:_SetMood("focus")
    self._figureFrame:Show()
    self:_ShowSigns(true)
    self:_UpdateSolved(state.difficulty)
    self:RenderBoard(state)
end

function Renderer:OnCellSelected(state)
    self:_Update(state)
    if state.selected then self:OpenPopup(state.selected.r, state.selected.c) end
end

function Renderer:OnBoardUpdated(state, keep)
    if not keep then self:ClosePopup() end
    self._notesCheck:SetChecked(state.notesMode)
    self:_Update(state)
    if keep and self.popupOpen and state.selected then self:OpenPopup(state.selected.r, state.selected.c) end
end

--- Aus dem laufenden Spiel heraus mit Bewegung und späterem Dialog, nach einer nachgeholten Buchung sofort.
function Renderer:OnGameComplete(state, data)
    local live = self.state == "PLAYING"
    self.state = "COMPLETE"
    self:ClosePopup()
    self:_StopEffects()
    self:_SetMood("happy")
    self:_UpdateSolved(state.difficulty)
    if not live then
        self:RenderBoard(state)
        self:_ShowResult(state, data)
        return
    end
    self:_Update(state)
    _dialogGuard:After(CFG.dialog_in, function()
        if self.state == "COMPLETE" then self:_ShowResult(state, data) end
    end)
end

function Renderer:OnResultFailed(state)
    local L = Text()
    self:_StopEffects()
    self.state = "RESULT_PENDING"
    self:ClosePopup()
    self:_SetMood("happy")
    self:RenderBoard(state)
    ArcadiaNexus.UI.ShowArcadeResult(self._canvas, {
        title = L.result_pending, gameId = "SUDOKU", difficulty = state.difficulty, result = "WIN", hideHighscore = true, score = 0,
        onRetry = function() ArcadiaNexus.SDK_Engine:RetryResult() end,
        onExit = function() ArcadiaNexus.SDK_Engine:SaveAndPause() end,
    })
end

function Renderer:_ShowResult(state, data)
    local L = Text()
    ArcadiaNexus.UI.ShowArcadeResult(self._canvas, {
        title      = L.result_title,
        titleColor = { 1, 0.84, 0 },
        subtitle   = string.format(L.result_sub, state.moves, state.mistakes, L["diff_" .. state.difficulty]),
        gameId     = "SUDOKU",
        difficulty = state.difficulty,
        result     = "WIN",
        score      = state.score,
        hideHighscore = true,
        xp         = data and data.awardedXP or 0,
        gold       = data and data.awardedGold or 0,
        L          = L,
        onRetry    = function() Renderer:ShowSlots() end,
        onExit     = function() ArcadiaNexus.SDK_Engine:StopGame() end,
    })
end

-- ============================================================
-- REGISTRIERUNG
-- ============================================================

-- [GAMEHUB_REGISTERED]
-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    leave = "SaveAndPause",
    -- Abgeschlossenes Rätsel ohne Session: Verlassen bringt die Ergebnisansicht in den Leerlauf.
    terminal = function(eng, rnd)
        if eng._sessionId or eng.state ~= "COMPLETE" or not eng.activeGame then return nil end
        if not rnd or rnd.state ~= "COMPLETE" then return false end
        return true
    end,
    clearTerminal = function(eng)
        if not eng._sessionId and eng.state == "COMPLETE" then
            eng.state = "IDLE"
            eng.activeGame = nil
        end
    end,
}
ArcadiaNexus.RegisterGame({ save = { slots = 3 }, lifecycle = LIFECYCLE,
    id        = "SUDOKU",
    label     = "Sudoku",
    renderer  = "SDK_Renderer",
    engine    = "SDK_Engine",
    container = "_sdkContainer",
    category  = "DENKSPIELE",
    logo      = LOGO,
    xp        = 18,
    -- Gamepad-Fokus (Roadmap 1.5, 6.6.3): Offenes Ziffernfeld ist eigener Bereich (Rahmen startet auf der 5),
    -- Kreis schließt es; danach steht der Rahmen wieder auf der Zelle.
    input = {
        focus = {
            root = function()
                local R = ArcadiaNexus.SDK_Renderer
                return R.popupOpen and R.popup or nil
            end,
            preferred = function()
                local R = ArcadiaNexus.SDK_Renderer
                if R.popupOpen and R.popup then return R.popup.numBtns[5] end
                return R._padCell
            end,
            back = function()
                local R = ArcadiaNexus.SDK_Renderer
                if R.popupOpen then R:ClosePopup() end
            end,
        },
    },
})

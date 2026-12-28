--[[
    ArcadiaNexus
    Games/Nonogram/Renderer.lua
    Ausgrabung in Uldum (docs/GDD/Nonogram/01_GDD.md)

    Aufbau von hinten nach vorn: Grabungsstätte (non_site) mit Steintafel und drei Schildern, Sand und Mosaiksteine,
    Rasterlinien, Fehlerstein und Staub, Zeiger, Lichtband, Zwergin, Rahmen, Kopfzeile. Speichermenü und Dialoge liegen darüber.

    Die Engine meldet Fehler und gefüllte Felder nicht eigens: UpdateBoard vergleicht mit dem zuletzt gezeigten Stand.
    Nach dem Laden gibt es keinen, darum löst ein Spielstand nie Effekte aus.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local R = {}
ArcadiaNexus.NON_Renderer = R

local Animate, StopAnimation = ArcadiaNexus.GameLoop.Animate, ArcadiaNexus.GameLoop.StopAnimation
local _dialogGuard = ArcadiaNexus.TimerGuard.New()
local _errorGuard  = ArcadiaNexus.TimerGuard.New()

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x     = 20,
    field_y     = 36,
    field_w     = 560,
    field_h     = 436,
    board_x     = 8,             -- Steintafel mit Zahlen und Raster
    board_y     = 8,
    board       = 420,
    clue_pad    = 5,             -- Abstand der Zahlen zum Raster, links und oben
    clue_pad_y  = 3,
    sign_x      = 496,           -- Schilder: Mitte
    time_y      = 30,
    errors_y    = 76,
    tool_y      = 122,
    tool_icon_x = 464,
    tool_text_x = 504,
    tool_icon   = 18,
    tool_text_y = 5,             -- Werkzeugname über, Taste unter der Mitte des Schilds
    tool_key_y  = -7,
    dwarf_x     = 494,           -- Zwergin: Mitte und Unterkante des Bilds, so stehen die Füße bei y 310 auf der Kiste
    dwarf_y     = 314,
    dwarf       = 142,
    breath      = 0.02,          -- so viel höher wird sie beim Einatmen, die Füße bleiben stehen
    breath_time = 3.2,
    crack_time  = 0.6,           -- Fehlerstein, danach sieht das Feld aus wie vorher
    shock_time  = 1.0,
    dust        = 6,             -- so viele Staubwolken gibt es höchstens zugleich
    dust_time   = 0.25,
    win_in      = 0.8,           -- so viel später kommt der Ergebnisdialog; gebucht ist dann längst
    loss_in     = 0.6,
    shine       = 520,           -- Lichtband: Größe, Neigung, Deckung
    shine_turn  = -25,
    shine_alpha = 0.5,
    sparks      = 12,
    spark_time  = 1.2,
    help_x      = 8,             -- Lernrätsel: Texttafel unter dem Feld
    help_y      = 332,
    help_w      = 544,
    help_h      = 96,
    head_y      = 235,           -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo        = 300,
    frame_w     = 620,           -- Rahmen um das ganze Fenster
    frame_h     = 514,
    dd_w        = 120,
    btn_w       = 144,
    btn_h       = 32,
    chk_size    = 20,
}

-- Raster: Feld mit Linie, Rand für die Zahlen, Schriftgröße, Zeilenhöhe oben, Lücke links
local GRID = {
    [5]      = { step = 68, edge = 76, font = 16, line = 18,   gap = 6 },
    [10]     = { step = 34, edge = 76, font = 13, line = 14,   gap = 5 },
    [15]     = { step = 22, edge = 84, font = 11, line = 11.5, gap = 4 },
    TUTORIAL = { step = 52, edge = 56, font = 14, line = 16,   gap = 6, top = 0 },
}

local CLR_CLUE   = { 0.94, 0.90, 0.81 }
local CLR_SOLVED = { 0.41, 0.59, 0.36 }
local CLR_KEY    = { 0.75, 0.67, 0.55 }
local CLR_BRASS  = { 0.54, 0.37, 0.13 }
local CLR_LINE   = { 0.66, 0.54, 0.35 }
local CLR_HEAD   = { 1.00, 0.91, 0.69 }
local CLR_GOOD   = { 0.40, 1.00, 0.55 }
local CLR_BAD    = { 1.00, 0.45, 0.35 }

local ADDON_PATH = "Interface\\AddOns\\ArcadiaNexus\\"
local ASSET      = ADDON_PATH .. "Games\\Nonogram\\assets\\"
local FONT       = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local LOGO       = ASSET .. "non_logo"
local PRELOAD    = { "non_tile", "non_flag", "non_crack", "non_cursor", "non_sand", "non_fx_dust", "non_fx_shine", "non_fx_spark",
    "non_dwarf_look", "non_dwarf_cheer", "non_dwarf_shock" }

-- State-Felder
R.frame          = nil
R.state          = "IDLE"
R._fieldFrame    = nil
R._borderFrame   = nil
R._logo          = nil
R._controlsFrame = nil
R._startBtn      = nil
R._resumeBtn     = nil
R._strictChk     = nil
R._cells         = {}
R._boardHolder   = nil
R._rowClues      = {}
R._colClues      = {}
R._cellPool      = nil
R._clueWraps     = { {}, {} }   -- je Zeile und Spalte ein fester Rahmen mit seinen Zahlen

local function Text() return ArcadiaNexus.GetLocaleTable("NONOGRAM") end

local function SetArt(tex, name) tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

local function Label(parent, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetFont(FONT, size, "")
    fs:SetTextColor(color[1], color[2], color[3])
    return fs
end

local function CreateCellPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "Nonogram.Cells",
        create = function(poolParent)
            poolParentRef = poolParent
            local cell = CreateFrame("Button", nil, poolParent)
            cell._tile = Art(cell, "ARTWORK", "non_tile")
            cell._tile:SetPoint("CENTER", cell, "CENTER", 0, 0)
            cell._flag = Art(cell, "ARTWORK", "non_flag")
            cell._flag:SetPoint("CENTER", cell, "CENTER", 0, 0)
            return cell
        end,
        onRelease = function(cell)
            cell:Hide()
            cell:ClearAllPoints()
            cell:SetScript("OnMouseDown", nil)
            cell:SetScript("OnEnter", nil)
            cell:SetScript("OnLeave", nil)
            cell._gridR = nil
            cell._gridC = nil
            cell._tile:Hide()
            cell._flag:Hide()
            if poolParentRef then cell:SetParent(poolParentRef) end
        end,
    })
end

-- ============================================================
-- REGISTRIERUNG
-- ============================================================
ArcadiaNexus.RegisterGame({ save = { slots = 3 },
    id        = "NONOGRAM",
    label     = "Nonogram",
    category  = "RAETSEL",
    renderer  = "NON_Renderer",
    engine    = "NON_Engine",
    container = "_nonContainer",
    logo      = LOGO,
    xp        = 16,
    -- Gamepad (Roadmap 1.5, Schritt 6): dieselben Befehle wie die Tastatur (Cursor, Füllen, Markieren, Modus).
    input = {
        actions = {
            { id = "UP",    key = "UP",    pad = "PADDUP",    labelKey = "pad_action_up" },
            { id = "DOWN",  key = "DOWN",  pad = "PADDDOWN",  labelKey = "pad_action_down" },
            { id = "LEFT",  key = "LEFT",  pad = "PADDLEFT",  labelKey = "pad_action_left" },
            { id = "RIGHT", key = "RIGHT", pad = "PADDRIGHT", labelKey = "pad_action_right" },
            { id = "FILL",  key = "SPACE", pad = "PAD1",      labelKey = "pad_action_fill" },
            { id = "MARK",  key = "M",     pad = "PAD2",      labelKey = "pad_action_mark" },
            { id = "MODE",  key = "TAB",   pad = "PAD3",      labelKey = "pad_action_mode" },
        },
        send = function(key, down)
            local E = ArcadiaNexus.NON_Engine
            if not down or not E or (E.state ~= "PLAYING" and E.state ~= "TUTORIAL") then return end
            local move = ({ UP = { -1, 0 }, DOWN = { 1, 0 }, LEFT = { 0, -1 }, RIGHT = { 0, 1 } })[key]
            if move then E:MoveCursor(move[1], move[2]); return end
            local action = ({ SPACE = "FILL", M = "MARK", TAB = "TOGGLE_MODE" })[key]
            if action then E:HandleKeyAction(action) end
        end,
    },
})

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    self:_CreateFieldFrame()
    self:_CreateBorderFrame()
    self:_CreateSigns()
    self:_CreateDwarf()
    self:_CreateBoardArea()
    self:_CreateControls()
    self:EnterIdleState()
end

-- ============================================================
-- MAIN FRAME
-- ============================================================
function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_NON_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    _G.ArcadiaNexus._nonContainer = f

    f:EnableKeyboard(false)
    ArcadiaNexus.UI.SetKeyPropagation(f, true)   -- gleich beim Kampfwächter anmelden (N-041)
    f:SetScript("OnKeyDown", function(frame, key)
        local E=ArcadiaNexus.NON_Engine
        if not E or E.state~="PLAYING" and E.state~="TUTORIAL" then ArcadiaNexus.UI.SetKeyPropagation(frame, true); return end
        local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        if focus and focus~=frame then ArcadiaNexus.UI.SetKeyPropagation(frame, true); return end
        -- Offener Dialog (Ergebnis, Rückfrage): Spieltasten ruhen (PLAN_AUDIT_2026-11-22, G-07; UIHelpers.lua).
        local UI=ArcadiaNexus.UI
        if UI.DialogTakesKey(frame, key) then return end
        local recognized=key=="UP" or key=="DOWN" or key=="LEFT" or key=="RIGHT" or key=="SPACE" or key=="M" or key=="TAB"
        ArcadiaNexus.UI.SetKeyPropagation(frame, not recognized)
        if     key == "UP"    then E:MoveCursor(-1,  0)
        elseif key == "DOWN"  then E:MoveCursor( 1,  0)
        elseif key == "LEFT"  then E:MoveCursor( 0, -1)
        elseif key == "RIGHT" then E:MoveCursor( 0,  1)
        elseif key == "SPACE" then E:HandleKeyAction("FILL")
        elseif key == "M"     then E:HandleKeyAction("MARK")
        elseif key == "TAB"   then E:HandleKeyAction("TOGGLE_MODE")
        end
    end)

    f:SetScript("OnHide", function()
        local E=ArcadiaNexus.NON_Engine
        ArcadiaNexus.GameSession:HandleRendererHide("NONOGRAM", ArcadiaNexus.NON_Engine, function(E)
            E:SaveAndPause()
        end)
        if not E._sessionId and E.state~="IDLE" then E:StopGame() end
        R:EnterIdleState()
    end)
end

-- ============================================================
-- GRABUNGSSTÄTTE, LOGO, RAHMEN
-- ============================================================
function R:_CreateFieldFrame()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    -- Vorab laden: Alle Bilder liegen einmal verdeckt hinter der deckenden Grabungsstätte, so wartet kein Wechsel auf eine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "non_site", 0):SetAllPoints(field)

    self._logo = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.board_x + CFG.board / 2 - CFG.field_w / 2,
        y = CFG.field_h / 2 - CFG.board_y - CFG.board / 2,
    })
end

function R:_CreateBorderFrame()
    if self._borderFrame then return end
    local bf = CreateFrame("Frame", nil, self._canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 10)
    Art(bf, "ARTWORK", "non_frame"):SetAllPoints(bf)
    self._borderFrame = bf
end

-- ============================================================
-- SCHILDER, KOPFZEILE
-- ============================================================
function R:_CreateSigns()
    if self._headFS then return end
    local field = self._fieldFrame
    local signs = CreateFrame("Frame", nil, field)
    signs:SetAllPoints(field)
    signs:SetFrameLevel(field:GetFrameLevel() + 2)
    local function Sign(x, y, size, color)
        local fs = Label(signs, size, color)
        fs:SetPoint("CENTER", field, "TOPLEFT", x, -y)
        return fs
    end
    self.timerFS     = Sign(CFG.sign_x, CFG.time_y, 14, CLR_CLUE)
    self.errorsFS    = Sign(CFG.sign_x, CFG.errors_y, 12, CLR_CLUE)
    self.inputModeFS = Sign(CFG.tool_text_x, CFG.tool_y - CFG.tool_text_y, 12, CLR_CLUE)
    self._toolKeyFS  = Sign(CFG.tool_text_x, CFG.tool_y - CFG.tool_key_y, 9, CLR_KEY)
    self._toolIcon = Art(signs, "ARTWORK")
    self._toolIcon:SetSize(CFG.tool_icon, CFG.tool_icon)
    self._toolIcon:SetPoint("CENTER", field, "TOPLEFT", CFG.tool_icon_x, -CFG.tool_y)

    local head = CreateFrame("Frame", nil, self._canvas)
    head:SetAllPoints(self._canvas)
    head:SetFrameLevel(field:GetFrameLevel() + 11)
    self._headFS = head:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self._headFS:SetPoint("CENTER", self._canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w)
end

function R:_Head(text, color)
    color = color or CLR_HEAD
    self._headFS:SetText(text)
    self._headFS:SetTextColor(color[1], color[2], color[3])
end

--- Schilder ohne Spiel: Striche in der Startansicht, leer hinter dem Speichermenü.
function R:_SetSignsIdle(mark)
    self.timerFS:SetText(mark)
    self.errorsFS:SetText(mark)
    self.inputModeFS:SetText("")
    self._toolKeyFS:SetText("")
    self._toolIcon:Hide()
end

-- ============================================================
-- ZWERGIN
-- ============================================================
function R:_CreateDwarf()
    if self._dwarfFrame then return end
    local f = CreateFrame("Frame", nil, self._fieldFrame)
    f:SetSize(CFG.dwarf, CFG.dwarf)
    f:SetPoint("BOTTOM", self._fieldFrame, "TOPLEFT", CFG.dwarf_x, -CFG.dwarf_y)
    f:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 7)
    self._dwarfFrame = f
    self._dwarf = Art(f, "ARTWORK")
    self._dwarf:SetSize(CFG.dwarf, CFG.dwarf)
    self._dwarf:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
end

function R:_SetMood(mood)
    if mood == self._mood then return end
    self._mood = mood
    SetArt(self._dwarf, "non_dwarf_" .. mood)
end

--- Atmen in der Startansicht: Das Bild hängt an der Unterkante, darum stehen die Füße fest auf der Kiste.
function R:_SetBreath(on)
    StopAnimation(self._dwarfFrame)
    self._dwarf:SetHeight(CFG.dwarf)
    if not on then return end
    local t = 0
    Animate(self._dwarfFrame, function(dt)
        t = (t + dt) % CFG.breath_time
        self._dwarf:SetHeight(CFG.dwarf * (1 + CFG.breath * (1 - math.cos(t / CFG.breath_time * 2 * math.pi)) / 2))
    end)
end

-- ============================================================
-- STEINTAFEL: Sand, Linien, Zeiger, Effekte
-- ============================================================
function R:_CreateBoardArea()
    if self._boardHolder then return end
    local field = self._fieldFrame
    local holder = CreateFrame("Frame", nil, field)
    holder:SetSize(CFG.board, CFG.board)
    holder:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.board_x, -CFG.board_y)
    holder:SetFrameLevel(field:GetFrameLevel() + 2)
    holder:Hide()
    self._boardHolder = holder

    self._sand = Art(holder, "BACKGROUND", "non_sand")
    self._focus = {}
    for axis = 1, 2 do
        local t = holder:CreateTexture(nil, "BORDER")
        t:SetColorTexture(1.00, 0.84, 0.55, 0.14)
        t:SetBlendMode("ADD")
        self._focus[axis] = t
    end

    local function Layer(level)
        local f = CreateFrame("Frame", nil, holder)
        f:SetAllPoints(holder)
        f:SetFrameLevel(field:GetFrameLevel() + level)
        return f
    end
    self._lineFrame = Layer(4)
    self._lines = {}

    self._fxFrame = Layer(5)
    self._crack = Art(self._fxFrame, "ARTWORK", "non_crack")
    self._crack:Hide()
    self._dust, self._dustNext = {}, 1
    for i = 1, CFG.dust do
        local tex = Art(self._fxFrame, "OVERLAY", "non_fx_dust")
        tex:Hide()
        self._dust[i] = tex
    end

    self._cursor = Art(Layer(6), "ARTWORK", "non_cursor")
    self._cursor:Hide()

    -- Lichtband und Funken: am Rand des Mosaiks abgeschnitten. Beschnitten werden nur Kind-Rahmen.
    self._shineClip = CreateFrame("Frame", nil, holder)
    self._shineClip:SetFrameLevel(field:GetFrameLevel() + 6)
    self._shineClip:SetClipsChildren(true)
    self._shineFrame = CreateFrame("Frame", nil, self._shineClip)
    self._shineFrame:SetAllPoints(self._shineClip)
    self._shineFrame:Hide()
    self._shine = Art(self._shineFrame, "ARTWORK", "non_fx_shine")
    self._shine:SetBlendMode("ADD")
    self._shine:SetSize(CFG.shine, CFG.shine)
    self._shine:SetRotation(math.rad(CFG.shine_turn))
    self._shine:SetAlpha(CFG.shine_alpha)
    self._sparks = {}
    for i = 1, CFG.sparks do
        local spark = Art(self._shineFrame, "OVERLAY", "non_fx_spark")
        spark:SetBlendMode("ADD")
        self._sparks[i] = spark
    end
end

-- ============================================================
-- CONTROLS – CreateGameControlsBar "wide"
-- ============================================================
function R:_CreateControls()
    if self._controlsFrame then return end
    local L  = ArcadiaNexus.GetLocaleTable("NONOGRAM")
    local UI = ArcadiaNexus.UI
    local S  = ArcadiaNexus.NON_Settings

    local bar = UI.CreateGameControlsBar(self.frame, "wide")
    local cf = bar.frame
    self._controlsFrame = cf

    -- Segment 1: Dropdown Schwierigkeit (x = -195)
    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)

    local diffOptions = {
        { label = L["diff_easy"]   or "Einfach", key = "easy"   },
        { label = L["diff_normal"] or "Normal",  key = "normal" },
        { label = L["diff_hard"]   or "Schwer",  key = "hard"   },
    }
    self._diffDropdown=UI.CreateSimpleDropdown(ddAnchor, 0, 0, CFG.dd_w, "",
        diffOptions,
        function()
            local gs=ArcadiaNexus.NON_Engine._gameState
            return gs and gs.difficulty or S and S:Get("difficulty") or "easy"
        end,
        function(val)
            if S then S:Set("difficulty", val) end
        end
    )

    -- Segment 2: Start/Beenden Toggle-Button (x = 0)
    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"] or "Spiel starten", CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local E=ArcadiaNexus.NON_Engine
        if E.state=="IDLE" or E.state=="SLOT_MENU" then E:ShowSlots() else E:SaveAndPause() end
    end)
    self._startBtn = startBtn

    -- Segment 3: Weiterspielen/Neues Puzzle Toggle-Button (x = +170)
    local resumeBtn = UI.CreateArcadiaButton(cf, L["btn_resume"] or "Weiterspielen", CFG.btn_w, CFG.btn_h)
    resumeBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    resumeBtn:SetScript("OnClick", function() ArcadiaNexus.NON_Engine:StartTutorial() end)
    resumeBtn:Hide()
    self._resumeBtn = resumeBtn

    -- Segment 4: Strenger Modus Checkbox
    local chkHolder, chk = UI.CreateBarCheckbox(cf, L["mode_strict"] or "Streng", { w = 120, h = 36, size = CFG.chk_size })
    chkHolder:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[4], bar.y.checkbox)
    chk:SetScript("OnShow", function()
        chk:SetChecked(S and (S:Get("defaultMode") == "strict") or false)
    end)
    chk:SetScript("OnClick", function()
        local val = chk:GetChecked() and "strict" or "free"
        if S then S:Set("defaultMode", val) end
    end)
    self._strictChk = chk
end

-- ============================================================
-- TOGGLE-BUTTON LABELS
-- ============================================================
function R:_UpdateControlLabels()
    local loc=ArcadiaNexus.GetLocaleTable("NONOGRAM"); local E=ArcadiaNexus.NON_Engine
    local locked=E:IsConfigLocked()
    if self._startBtn then self._startBtn:SetLabel(locked and loc.btn_stop or loc.btn_start) end
    if self._resumeBtn then self._resumeBtn:SetLabel(loc.btn_learn); self._resumeBtn:SetEnabled(E.state~="RESULT_PENDING"); self._resumeBtn:Show() end
    if self._diffDropdown then self._diffDropdown:SetEnabled(not locked); self._diffDropdown:RefreshDisplay() end
    if self._strictChk then self._strictChk:SetEnabled(not locked); local gs=E._gameState; self._strictChk:SetChecked((gs and gs.mode or ArcadiaNexus.NON_Settings:Get("defaultMode"))=="strict") end
end

-- ============================================================
-- BOARD AUFBAUEN
-- ============================================================
--- Mitte eines Felds, ab der linken oberen Ecke der Steintafel (y nach unten).
function R:_CellCenter(r, c)
    local lay = self._layout
    return lay.x + (c - 0.5) * lay.step, lay.y + (r - 0.5) * lay.step
end

function R:BuildBoard(gs)
    self:_ClearBoard()
    if not self._cellPool then self._cellPool = CreateCellPool() end
    local holder, n = self._boardHolder, gs.gridSize
    local grid = ArcadiaNexus.NON_Engine.state == "TUTORIAL" and GRID.TUTORIAL or GRID[n]
    local step, size = grid.step, n * grid.step
    local left = math.floor((CFG.board - size - grid.edge) / 2)
    local x, y = left + grid.edge, (grid.top or left) + grid.edge
    self._layout = { x = x, y = y, step = step, size = size, edge = grid.edge }

    self._sand:ClearAllPoints()
    self._sand:SetPoint("TOPLEFT", holder, "TOPLEFT", x, -y)
    self._sand:SetSize(size, size)
    self._shineClip:ClearAllPoints()
    self._shineClip:SetPoint("TOPLEFT", holder, "TOPLEFT", x, -y)
    self._shineClip:SetSize(size, size)
    self._cursor:SetSize(step + 4, step + 4)
    self._crack:SetSize(step - 2, step - 2)

    for r = 1, n do
        self._cells[r] = {}
        for c = 1, n do
            local cell = self._cellPool:Acquire({})
            cell:SetParent(holder)
            cell:SetFrameLevel(holder:GetFrameLevel() + 1)
            cell:SetSize(step, step)
            cell:SetPoint("TOPLEFT", holder, "TOPLEFT", x + (c - 1) * step, -(y + (r - 1) * step))
            cell._tile:SetSize(step - 2, step - 2)
            cell._flag:SetSize(step - 2, step - 2)
            cell._tile:Hide()
            cell._flag:Hide()
            cell._gridR = r
            cell._gridC = c
            cell:SetScript("OnMouseDown", function(s, btn)
                if btn == "LeftButton" then
                    ArcadiaNexus.NON_Engine:HandleClick(s._gridR, s._gridC, "PRIMARY")
                elseif btn == "RightButton" then
                    ArcadiaNexus.NON_Engine:HandleClick(s._gridR, s._gridC, "MARK")
                end
            end)
            cell:SetScript("OnEnter", function(s)
                local E = ArcadiaNexus.NON_Engine
                if E.state == "PLAYING" or E.state == "TUTORIAL" then
                    E._gameState.cursorR = s._gridR
                    E._gameState.cursorC = s._gridC
                    R:UpdateCursor(E._gameState)
                end
                R:ShowClueTooltip(s)
            end)
            cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
            cell:Show()
            self._cells[r][c] = { frame = cell }
        end
    end

    self:_LayLines(n)
    for i = 1, n do
        self._rowClues[i] = self:_LayClue(gs.rowClues[i], grid, i, true)
        self._colClues[i] = self:_LayClue(gs.colClues[i], grid, i, false)
    end
    holder:Show()
    self._errors = gs.errors
    self:UpdateBoard(gs)
end

--- Rasterlinien über Sand und Steinen: fein, jede fünfte und der Rand in Messing.
function R:_LayLines(n)
    local lay, count = self._layout, 0
    for i = 0, n do
        local strong = i % 5 == 0
        local width, color = strong and 3 or 1, strong and CLR_BRASS or CLR_LINE
        for axis = 1, 2 do
            count = count + 1
            local t = self._lines[count]
            if not t then
                t = self._lineFrame:CreateTexture(nil, "ARTWORK")
                self._lines[count] = t
            end
            t:SetDrawLayer(strong and "OVERLAY" or "ARTWORK")
            t:SetColorTexture(color[1], color[2], color[3], 1)
            t:ClearAllPoints()
            local along, across = lay.size + 3, i * lay.step - width / 2
            if axis == 1 then
                t:SetSize(width, along)
                t:SetPoint("TOPLEFT", self._boardHolder, "TOPLEFT", lay.x + across, -(lay.y - 1.5))
            else
                t:SetSize(along, width)
                t:SetPoint("TOPLEFT", self._boardHolder, "TOPLEFT", lay.x - 1.5, -(lay.y + across))
            end
            t:Show()
        end
    end
    for i = count + 1, #self._lines do self._lines[i]:Hide() end
end

--- Zahlen einer Zeile (von rechts nach links) oder Spalte (von unten nach oben) an das Raster setzen.
function R:_LayClue(clue, grid, index, isRow)
    local lay, holder = self._layout, self._boardHolder
    local wraps = self._clueWraps[isRow and 1 or 2]
    local wrap = wraps[index]
    if not wrap then
        wrap = CreateFrame("Frame", nil, holder)
        wrap:SetFrameLevel(holder:GetFrameLevel() + 1)
        wrap:SetSize(1, 1)
        wrap:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
        wrap._nums = {}
        wraps[index] = wrap
    end
    local count, total = #clue, 0
    wrap._count = count
    for i = 1, count do
        local fs = wrap._nums[i]
        if not fs then
            fs = Label(wrap, grid.font, CLR_CLUE)
            wrap._nums[i] = fs
        end
        fs:SetFont(FONT, grid.font, "")
        fs:SetText(tostring(clue[i]))
        fs:Show()
        total = total + fs:GetStringWidth()
    end
    for i = count + 1, #wrap._nums do wrap._nums[i]:Hide() end
    -- Breitere Spielschrift: Die Lücken geben nach, bevor eine Zahl über den Rand läuft.
    local gap = count > 1 and math.min(grid.gap, (grid.edge - CFG.clue_pad - 1 - total) / (count - 1)) or 0
    local along, pos = isRow and CFG.clue_pad or CFG.clue_pad_y, (index - 0.5) * lay.step
    for i = count, 1, -1 do
        local fs = wrap._nums[i]
        fs:ClearAllPoints()
        if isRow then
            fs:SetPoint("RIGHT", holder, "TOPLEFT", lay.x - along, -(lay.y + pos))
            along = along + fs:GetStringWidth() + gap
        else
            fs:SetPoint("CENTER", holder, "TOPLEFT", lay.x + pos, -(lay.y - along - grid.line / 2))
            along = along + grid.line
        end
    end
    wrap:Show()
    return wrap
end

--- Räumt die Tafel ab, samt laufenden Effekten und einem noch ausstehenden Ergebnisdialog.
function R:_ClearBoard()
    _dialogGuard:Cancel()
    _errorGuard:Cancel()
    self:_StopEffects()
    if self._cellPool then self._cellPool:ReleaseAll() end
    for _, wraps in ipairs(self._clueWraps) do
        for _, wrap in ipairs(wraps) do wrap:Hide() end
    end
    self._cells, self._rowClues, self._colClues = {}, {}, {}
    self:_HideCursor()
    self._boardHolder:Hide()
    if self._helpFrame then self._helpFrame:Hide() end
end

-- ============================================================
-- BOARD UPDATE
-- ============================================================
local function TintClue(wrap, solved)
    local color = solved and CLR_SOLVED or CLR_CLUE
    for i = 1, wrap._count do wrap._nums[i]:SetTextColor(color[1], color[2], color[3]) end
end

function R:UpdateBoard(gs)
    local Logic = ArcadiaNexus.NON_Logic
    if not gs or not self._cells[1] then return end
    for r, row in ipairs(self._cells) do
        for c, cell in ipairs(row) do
            local val, before = gs.grid[r][c], cell.val
            if val ~= before then
                cell.val = val
                cell.frame._tile:SetShown(val == Logic.CELL_FILLED)
                cell.frame._flag:SetShown(val == Logic.CELL_MARKED)
                if before and val == Logic.CELL_FILLED then self:_PlayDust(r, c) end
            end
        end
    end
    local rowSolved, colSolved = Logic:CalcSolved(gs)
    for i = 1, gs.gridSize do
        TintClue(self._rowClues[i], rowSolved[i])
        TintClue(self._colClues[i], colSolved[i])
    end
    self:UpdateCursor(gs)
    if gs.errors > self._errors then self:_PlayError(gs) end
    self._errors = gs.errors
end

-- ============================================================
-- ZEIGER
-- ============================================================
function R:UpdateCursor(gs)
    if not gs or not self._cells[gs.cursorR] then return end
    local lay, holder = self._layout, self._boardHolder
    local x, y = self:_CellCenter(gs.cursorR, gs.cursorC)
    self._cursor:ClearAllPoints()
    self._cursor:SetPoint("CENTER", holder, "TOPLEFT", x, -y)
    self._cursor:Show()
    for axis, t in ipairs(self._focus) do
        t:ClearAllPoints()
        if axis == 1 then
            t:SetSize(lay.edge + lay.size, lay.step)
            t:SetPoint("TOPLEFT", holder, "TOPLEFT", lay.x - lay.edge, -(y - lay.step / 2))
        else
            t:SetSize(lay.step, lay.edge + lay.size)
            t:SetPoint("TOPLEFT", holder, "TOPLEFT", x - lay.step / 2, -(lay.y - lay.edge))
        end
        t:Show()
    end
end

function R:_HideCursor()
    self._cursor:Hide()
    for _, t in ipairs(self._focus) do t:Hide() end
end

-- ============================================================
-- EFFEKTE
-- ============================================================
function R:_StopEffects()
    StopAnimation(self._fxFrame)
    StopAnimation(self._shineFrame)
    self._crack:Hide()
    for _, tex in ipairs(self._dust) do
        tex._t = nil
        tex:Hide()
    end
    self._shineFrame:Hide()
end

--- Füllen: kurzer Staub. Die älteste Wolke wird weiterverwendet.
function R:_PlayDust(r, c)
    local tex = self._dust[self._dustNext]
    self._dustNext = self._dustNext % CFG.dust + 1
    local x, y = self:_CellCenter(r, c)
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", self._boardHolder, "TOPLEFT", x, -y)
    tex._t = 0
    local function Draw(tx)
        local u = tx._t / CFG.dust_time
        local size = math.max(30, math.min(80, self._layout.step * 1.5)) * (0.7 + 0.4 * u)
        tx:SetSize(size, size)
        tx:SetAlpha(0.9 * (1 - u))
    end
    Draw(tex)
    tex:Show()
    Animate(self._fxFrame, function(dt)
        local busy = false
        for _, tx in ipairs(self._dust) do
            if tx._t then
                tx._t = tx._t + dt
                if tx._t >= CFG.dust_time then
                    tx._t = nil
                    tx:Hide()
                else
                    busy = true
                    Draw(tx)
                end
            end
        end
        if not busy then return false end
    end)
end

function R:_ShowCrack(gs)
    local x, y = self:_CellCenter(gs.cursorR, gs.cursorC)
    self._crack:ClearAllPoints()
    self._crack:SetPoint("CENTER", self._boardHolder, "TOPLEFT", x, -y)
    self._crack:Show()
end

--- Fehler im strengen Modus: gesprungener Stein über dem Feld, das darunter bleibt, wie es war.
function R:_PlayError(gs)
    _errorGuard:Cancel()
    self:_ShowCrack(gs)
    self:_SetMood("shock")
    _errorGuard:After(CFG.crack_time, function() self._crack:Hide() end)
    _errorGuard:After(CFG.shock_time, function() self:_SetMood("look") end)
end

--- Gelöst: Ein Lichtband läuft schräg über das Mosaik, dazu blitzen Funken auf.
function R:_PlayShine()
    local size = self._layout.size
    for _, spark in ipairs(self._sparks) do
        local s = math.random(14, 22)
        spark:SetSize(s, s)
        spark:SetAlpha(0)
        local x = size * (0.05 + 0.90 * math.random())
        spark:ClearAllPoints()
        spark:SetPoint("CENTER", self._shineFrame, "TOPLEFT", x, -size * (0.05 + 0.90 * math.random()))
        spark._from = 0.1 + 0.6 * x / size
    end
    local t = 0
    local function Draw()
        local u = math.min(1, t / CFG.win_in)
        self._shine:ClearAllPoints()
        self._shine:SetPoint("CENTER", self._shineFrame, "TOPLEFT", -220 + (size + 440) * u, -size / 2)
        for _, spark in ipairs(self._sparks) do
            local v = (t - spark._from) / 0.4
            spark:SetAlpha(v > 0 and v < 1 and math.sin(v * math.pi) or 0)
        end
    end
    Draw()
    self._shineFrame:Show()
    Animate(self._shineFrame, function(dt)
        t = t + dt
        if t >= CFG.spark_time then
            self._shineFrame:Hide()
            return false
        end
        Draw()
    end)
end

-- ============================================================
-- HUD UPDATE
-- ============================================================
--- Anzeigename ohne die interne Endziffer des Katalogs („Auge15“, „Schild15b“).
local function PuzzleName(L, gs)
    local name = gs.puzzleName or ""
    return ((rawget(L, "puzzle_name_" .. name) or name):gsub("%d+%l?$", ""))
end

function R:UpdateHUD(gs)
    if not gs then return end
    local L = Text()
    self.timerFS:SetText(ArcadiaNexus.Format.SecondsMMSS(math.floor((gs.elapsedMs or 0) / 1000)))
    self.errorsFS:SetText(gs.mode == "strict" and string.format("%s %d / %d", L.lbl_errors, gs.errors, gs.errorLimit) or L.sign_free)
    if (gs.puzzleIndex or 0) == 0 then
        self:_Head(L.btn_learn)
    else
        local name = PuzzleName(L, gs)
        self:_Head(L.lbl_puzzle .. " " .. gs.puzzleIndex .. (name ~= "" and " · " .. name or "") .. " · " .. L["mode_" .. gs.mode])
    end
end

function R:UpdateInputModeLabel(gs)
    if not gs then return end
    local L, fill = Text(), gs.inputMode == "fill"
    SetArt(self._toolIcon, fill and "non_tile" or "non_flag")
    self._toolIcon:Show()
    self.inputModeFS:SetText(fill and L.lbl_input_fill or L.lbl_input_mark)
    self._toolKeyFS:SetText("[Tab]")
end

-- ============================================================
-- ANSICHTEN
-- ============================================================
function R:EnterIdleState()
    self.state = "IDLE"
    if self.frame then self.frame:EnableKeyboard(false) end
    self:_ClearBoard()
    self:HideSlotMenu()
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self:_SetSignsIdle("--")
    self:_Head(Text().state_idle)
    self:_SetMood("look")
    self._dwarfFrame:Show()
    self:_SetBreath(true)
    if self._logo then self._logo:Show() end
    self:_UpdateControlLabels()
end

function R:ShowPlaying(gs)
    self.state = "PLAYING"
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    if self._logo then self._logo:Hide() end
    self:_SetBreath(false)
    self:_SetMood("look")
    self._dwarfFrame:Show()
    if self.frame then self.frame:EnableKeyboard(true) end
    self:BuildBoard(gs)
    self:UpdateHUD(gs)
    self:UpdateInputModeLabel(gs)
    self:_UpdateControlLabels()
end

--- Speichermenü: nur die leere Grabungsstätte bleibt dahinter stehen.
function R:_ShowBackdrop()
    self:_ClearBoard()
    self:_SetBreath(false)
    self._dwarfFrame:Hide()
    self:_SetSignsIdle("")
    self:_Head("")
    if self._logo then self._logo:Hide() end
end

function R:ShowClueTooltip(cell)
    local gs=ArcadiaNexus.NON_Engine._gameState; if not gs then return end
    local loc=ArcadiaNexus.GetLocaleTable('NONOGRAM')
    GameTooltip:SetOwner(cell,'ANCHOR_RIGHT'); GameTooltip:SetText(loc.clue_title)
    GameTooltip:AddLine(loc.clue_row..': '..table.concat(gs.rowClues[cell._gridR],' '),1,1,1,true)
    GameTooltip:AddLine(loc.clue_col..': '..table.concat(gs.colClues[cell._gridC],' '),1,1,1,true); GameTooltip:Show()
end
function R:ShowSlotMenu()
    local A=ArcadiaNexus; local S=A.NON_Settings; local loc=A.GetLocaleTable('NONOGRAM')
    self:_ShowBackdrop()
    if not self._slotMenu then self._slotMenu=A.UI.CreateSaveSlotMenu({parent=self._canvas,maxSlots=3,L=loc,
        prepare=function() S:CleanSlots() end,
        loadSlot=function(slot)
            local raw=S:LoadSlot(slot); if not raw then return end
            if type(raw)~='table' then return {invalid=true} end local copy=A.NON_Logic:Copy(raw)
            if not A.NON_Logic:Int(copy.timestamp,2147483647) then copy.timestamp=nil end return copy
        end,
        deleteSlot=function(slot) S:DeleteSlot(slot) end,
        isPaused=function(save) return not save.completed end,canContinue=function(save) return not save.completed end,
        formatInfo=function(save)
            local gs=save.gameState
            if type(gs)~='table' or not A.NON_Logic.DiffConfig[gs.difficulty] or gs.mode~='free' and gs.mode~='strict' then return loc.msg_invalid_save end
            return loc['diff_'..gs.difficulty]..' / '..loc['mode_'..gs.mode]
        end,
        formatPaused=function(save) local gs=save.gameState; return type(gs)=='table' and A.NON_Logic:Int(gs.elapsedMs) and A.Format.SecondsMMSS(math.floor(gs.elapsedMs/1000)) or loc.msg_invalid_save end,
        onNewGame=function(slot) A.NON_Engine:StartGame({slot=slot,action='new'}) end,
        onContinue=function(slot) A.NON_Engine:StartGame({slot=slot,action='continue'}) end}) end
    self._slotMenu:Show()
end
function R:HideSlotMenu() if self._slotMenu then self._slotMenu:Hide() end end
function R:ShowFeedback(key) self:_Head(Text()[key], CLR_BAD) end

--- Lernrätsel: Das Feld ist kleiner, der Text steht auf einer eigenen Tafel darunter.
function R:ShowTutorial()
    local f = self._helpFrame
    if not f then
        f = CreateFrame("Frame", nil, self._fieldFrame)
        f:SetSize(CFG.help_w, CFG.help_h)
        f:SetPoint("TOPLEFT", self._fieldFrame, "TOPLEFT", CFG.help_x, -CFG.help_y)
        f:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 8)
        local edge = f:CreateTexture(nil, "BACKGROUND")
        edge:SetAllPoints(f)
        edge:SetColorTexture(CLR_BRASS[1], CLR_BRASS[2], CLR_BRASS[3], 1)
        local slab = f:CreateTexture(nil, "BORDER")
        slab:SetPoint("TOPLEFT", f, "TOPLEFT", 1.5, -1.5)
        slab:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1.5, 1.5)
        slab:SetColorTexture(0.17, 0.14, 0.13, 1)
        self._helpFS = Label(f, 11, CLR_CLUE)
        self._helpFS:SetPoint("CENTER", f, "CENTER", 0, 0)
        self._helpFS:SetWidth(CFG.help_w - 24)
        self._helpFrame = f
    end
    self._helpFS:SetText(Text().tutorial_text)
    f:Show()
end

-- ============================================================
-- ERGEBNIS
-- ============================================================
--- Endstand zeigen. Die Engine zeichnet nicht in jedem Fall neu, sonst fehlte der letzte Stein, bis der Dialog kommt.
function R:_ShowFinalBoard(gs)
    self:_UpdateControlLabels()
    if self.frame then self.frame:EnableKeyboard(false) end
    self:UpdateBoard(gs)
    self:UpdateHUD(gs)
    self:_HideCursor()
end

--- Gelöst: Fähnchen weg, Jubel und Lichtband sofort; der Dialog kommt etwas später, damit man das Mosaik sieht.
function R:_Celebrate()
    _errorGuard:Cancel()
    self._crack:Hide()
    for _, row in ipairs(self._cells) do
        for _, cell in ipairs(row) do cell.frame._flag:Hide() end
    end
    self:_Head(Text().state_win, CLR_GOOD)
    self:_SetMood("cheer")
    if self._cells[1] then self:_PlayShine() end
end

local function ShowLater(delay, isCurrent, show)
    _dialogGuard:Cancel()
    ArcadiaNexus.UI.HideResultDialog(R._canvas)          -- „Ergebnis ausstehend“ nach einer geglückten Wiederholung
    _dialogGuard:AfterHold(delay, function() return ArcadiaNexus.NON_Engine:DialogOpen() end, function()
        if isCurrent() then show() end
    end)
end

function R:ShowTutorialDone(gs)
    local A = ArcadiaNexus
    local E, loc = A.NON_Engine, Text()
    self:_ShowFinalBoard(gs)
    self:_Celebrate()
    local function owned() return E.state == "TUTORIAL_DONE" and E._gameState == gs end
    ShowLater(CFG.win_in, owned, function()
        A.UI.ShowArcadeResult(self._canvas, {
            title = loc.tutorial_done, subtitle = loc.tutorial_unrated, result = "WIN", xp = 0, hideHighscore = true, L = loc,
            onRetry = function() E:StartTutorial() end, onExit = function() E:StopGame() end, isCurrent = owned,
        })
    end)
end

function R:ShowPending(data)
    local A = ArcadiaNexus
    local E, loc = A.NON_Engine, Text()
    self:_ShowFinalBoard(data.gameState)
    A.UI.ShowArcadeResult(self._canvas, {
        title = loc.msg_pending, result = "LOSS", xp = 0, hideHighscore = true, L = loc,
        onRetry = function() E:RetryResult() end, onExit = function() E:StopGame() end,
        isCurrent = function() return E._runId == data.runId and E.state == "RESULT_PENDING" end,
    })
end

function R:ShowResult(data)
    local E = ArcadiaNexus.NON_Engine
    self.state = E.state
    self:_ShowFinalBoard(data.gameState)
    local won = data.result == "WIN"
    if won then
        self:_Celebrate()
    else
        _errorGuard:Cancel()
        if self._cells[1] then self:_ShowCrack(data.gameState) end
        self:_SetMood("shock")
        self:_Head(Text().state_gameover, CLR_BAD)
    end
    local function owned() return E._runId == data.runId and (E.state == "WIN" or E.state == "GAMEOVER") end
    ShowLater(won and CFG.win_in or CFG.loss_in, owned, function() self:_ShowResultDialog(data, owned) end)
end

function R:_ShowResultDialog(data, owned)
    local A = ArcadiaNexus
    local E, loc = A.NON_Engine, Text()
    local function Clock(ms) return A.Format.SecondsMMSS(math.floor(ms / 1000)) end
    local lines = { loc["mode_" .. data.stats.mode], string.format(loc.result_time, Clock(data.stats.elapsedMs)) }
    local best = A.NON_Settings:GetBest(data.gameState.puzzleId, data.stats.mode)
    if best then lines[#lines + 1] = string.format(loc.result_best, Clock(best.elapsedMs)) end
    A.UI.ShowArcadeResult(self._canvas, {
        gameId = "NONOGRAM", difficulty = data.difficulty, result = data.result, score = data.score, xp = data.awardedXP,
        gold = data.awardedGold, newHighscore = data.newHighscore, lines = lines, L = loc, isCurrent = owned,
        buttons = {
            { label = loc.btn_retry, onClick = function() E:RetryPuzzle() end },
            { label = loc.btn_next, onClick = function() E:RetryPuzzle(true) end },
            { label = loc.btn_stop, onClick = function() E:StopGame() end },
        },
    })
end

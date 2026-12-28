--[[
    ArcadiaNexus
    Games/Minesweeper/Renderer.lua
    Schneefeld vor Gnomeregan (docs/GDD/Minesweeper/01_GDD.md)

    Aufbau von hinten nach vorn: Schneefeld (ms_field), gefrorener Boden (ms_ground), Felder mit Scholle, Zeichen und Zahl,
    Effekte, Sprengmeister, Rahmen, Kopfzeile. Speichermenü und Dialoge liegen darüber.

    Die Engine meldet nur den neuen Stand. Der Renderer merkt sich je Feld, was er zuletzt gezeigt hat (cd.kind), und bewegt
    nur den Unterschied. Beim Start und Fortsetzen (MS_GAME_STARTED) wird ohne Bewegung gezeichnet.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.MS_Renderer = {}
local R = ArcadiaNexus.MS_Renderer

local Animate, StopAnimation = ArcadiaNexus.GameLoop.Animate, ArcadiaNexus.GameLoop.StopAnimation
local _dialogGuard = ArcadiaNexus.TimerGuard.New()

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x     = 20,
    field_y     = 36,
    field_w     = 560,
    field_h     = 436,
    board_x     = 8,             -- Boden unter dem Raster
    board_y     = 10,
    board       = 416,
    sign_x      = 492,           -- Schilder: Mitte
    sign_w      = 116,
    sign_h      = 40,
    mines_y     = 30,
    flags_y     = 76,
    time_y      = 122,
    gnome_x     = 494,           -- Sprengmeister: Mitte und Unterkante des Bilds, so stehen die Füße bei y 310 auf der Kiste
    gnome_y     = 315,
    gnome       = 130,
    breath      = 0.02,
    breath_time = 3.2,
    wave_step   = 0.02,          -- Welle beim Aufdecken: je Ring, höchstens wave_max
    wave_max    = 0.3,
    dust        = 8,             -- so viele Staubwolken gibt es höchstens zugleich
    dust_time   = 0.25,
    flag_time   = 0.15,
    blast_time  = 0.5,
    shake       = 4,
    shake_time  = 0.4,
    mines_from  = 0.3,           -- Niederlage: die übrigen Minen nacheinander, vom Treffer aus
    mine_step   = 0.03,
    mines_max   = 0.8,
    flags_in    = 0.15,          -- Sieg: Fähnchen auf allen Minen, dann Funkeln
    sparks      = 12,
    spark_run   = 0.35,
    spark_time  = 0.25,
    win_in      = 0.8,           -- so viel später kommt der Ergebnisdialog; gebucht ist dann längst
    loss_in     = 1.2,
    head_y      = 235,           -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo        = 300,
    frame_w     = 620,
    frame_h     = 514,
    dd_w        = 120,
    btn_w       = 144,
    btn_h       = 32,
}

local FONT_SIZE = { [9] = 26, [12] = 20, [16] = 16 }

-- Dunkle Töne für den hellen Boden, Kontrast mindestens 4,8 : 1 (Konzept §2)
local NUMBER_COLORS = {
    { 0.122, 0.310, 0.710 },     -- 1F4FB5
    { 0.090, 0.376, 0.122 },     -- 17601F
    { 0.627, 0.122, 0.094 },     -- A01F18
    { 0.227, 0.165, 0.549 },     -- 3A2A8C
    { 0.478, 0.231, 0.071 },     -- 7A3B12
    { 0.051, 0.353, 0.353 },     -- 0D5A5A
    { 0.165, 0.165, 0.165 },     -- 2A2A2A
    { 0.290, 0.310, 0.337 },     -- 4A4F56
}

local ASSET   = "Interface\\AddOns\\ArcadiaNexus\\Games\\Minesweeper\\assets\\"
local LOGO    = ASSET .. "ms_logo"
local FONT    = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local PRELOAD = { "ms_snow_1", "ms_snow_2", "ms_snow_3", "ms_flag", "ms_flag_wrong", "ms_mine", "ms_mine_hit", "ms_hover",
    "ms_fx_blast", "ms_fx_snow", "ms_fx_sparkle", "ms_gnome_focus", "ms_gnome_cheer", "ms_gnome_soot" }

-- Zustand eines Felds → Bild auf der Scholle bzw. auf dem Boden; covered: die Scholle liegt noch
local MARKS   = { flag = "ms_flag", wrong = "ms_flag_wrong", mine = "ms_mine", hit = "ms_mine_hit" }
local COVERED = { snow = true, flag = true, wrong = true }

R.frame          = nil
R._canvas        = nil
R._controlsFrame = nil
R._fieldFrame    = nil
R._borderFrame   = nil
R._logoTex       = nil
R.state          = "IDLE"
R.cells          = {}
R.boardHolder    = nil
R.currentSize    = 0
R._cellPool      = nil
R._startBtn      = nil
R._queue         = {}            -- Felder, die noch auf ihren Auftritt warten, nach Zeit sortiert
R._fx            = {}            -- laufende Effekte

local function Text() return ArcadiaNexus.GetLocaleTable("MINESWEEPER") end

local function SetArt(tex, name) tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

local function Ring(a, b) return math.max(math.abs(a.r - b.r), math.abs(a.c - b.c)) end

local function CreateCellPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "Minesweeper.Cells",
        create = function(poolParent)
            poolParentRef = poolParent
            local tf = CreateFrame("Button", nil, poolParent)
            tf:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            tf:EnableMouse(true)
            tf._snow = Art(tf, "BACKGROUND")
            tf._snow:SetAllPoints(tf)
            tf._mark = Art(tf, "ARTWORK")
            tf._hover = Art(tf, "HIGHLIGHT", "ms_hover")
            tf._hover:SetAllPoints(tf)
            tf._label = tf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            tf._label:SetPoint("CENTER", tf, "CENTER", 0, 0)
            tf._label:SetShadowOffset(0, 0)
            return tf
        end,
        onRelease = function(tf)
            tf:Hide()
            tf:ClearAllPoints()
            tf:SetScript("OnClick", nil)
            tf._gridR = nil
            tf._gridC = nil
            tf._label:SetText("")
            tf._mark:Hide()
            if poolParentRef then tf:SetParent(poolParentRef) end
        end,
    })
end

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    self:_CreateFieldFrame()
    self:_CreateBoardArea()
    self:_CreateBorderFrame()
    self:_CreateSigns()
    self:_CreateGnome()
    self:_CreateControls()
    self:EnterIdleState()

    local Engine = ArcadiaNexus.Engine
    Engine:On("MS_GAME_STARTED",  function(s) R:OnGameStarted(s)  end)
    Engine:On("MS_CELL_REVEALED", function(s) R:OnBoardUpdated(s) end)
    Engine:On("MS_FLAG_TOGGLED",  function(s) R:OnBoardUpdated(s) end)
    Engine:On("MS_GAME_WON",      function(s, d) R:OnGameWon(s, d) end)
    Engine:On("MS_GAME_LOST",     function(s, d) R:OnGameLost(s, d) end)
    Engine:On("MS_GAME_STOPPED",  function() R:EnterIdleState() end)
    Engine:On("MS_TIME_UPDATED",  function(ms) R:UpdateTime(ms) end)
    Engine:On("MS_RESULT_FAILED", function(s) R:OnResultFailed(s) end)
end

function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_MS_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    _G.ArcadiaNexus._msContainer = f

    f:SetScript("OnHide", function()
        R:_StopEffects()
        ArcadiaNexus.GameSession:HandleRendererHide("MINESWEEPER", ArcadiaNexus.MS_Engine, function(E)
            if E.activeGame then
                return E:SaveAndPause()
            end
        end)
    end)
end

-- ============================================================
-- SCHNEEFELD, LOGO, BODEN, RAHMEN
-- ============================================================
function R:_CreateFieldFrame()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    -- Vorab laden: Alle Bilder liegen einmal verdeckt hinter dem deckenden Schneefeld, so wartet kein Wechsel auf eine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "ms_field", 0):SetAllPoints(field)

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.board_x + CFG.board / 2 - CFG.field_w / 2,
        y = CFG.field_h / 2 - CFG.board_y - CFG.board / 2,
    })
end

function R:_CreateBoardArea()
    if self._board then return end
    local field = self._fieldFrame
    local board = CreateFrame("Frame", nil, field)
    board:SetSize(CFG.board, CFG.board)
    board:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.board_x, -CFG.board_y)
    board:SetFrameLevel(field:GetFrameLevel() + 1)
    board:Hide()
    self._board = board
    Art(board, "BACKGROUND", "ms_ground"):SetAllPoints(board)

    local holder = CreateFrame("Frame", nil, board)
    holder:SetFrameLevel(field:GetFrameLevel() + 2)
    self.boardHolder = holder

    local fx = CreateFrame("Frame", nil, board)
    fx:SetAllPoints(board)
    fx:SetFrameLevel(field:GetFrameLevel() + 6)
    self._fxFrame = fx
    self._blast = Art(fx, "ARTWORK", "ms_fx_blast")
    self._blast:Hide()
    local function Pool(count, name)
        local list = { next = 1 }
        for i = 1, count do
            list[i] = Art(fx, "OVERLAY", name)
            list[i]:Hide()
        end
        return list
    end
    self._dust = Pool(CFG.dust, "ms_fx_snow")
    self._sparks = Pool(CFG.sparks, "ms_fx_sparkle")
end

--- Rahmen um das ganze Fenster: außerhalb der Öffnung deckend, die Kopfzeile steht im oberen Band.
function R:_CreateBorderFrame()
    if self._borderFrame then return end
    local canvas = self._canvas
    local bf = CreateFrame("Frame", nil, canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 10)
    self._borderFrame = bf
    Art(bf, "ARTWORK", "ms_frame"):SetAllPoints(bf)

    self._headFS = bf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w)
end

-- ============================================================
-- SCHILDER
-- ============================================================
function R:_CreateSigns()
    if self._mineBox then return end
    local field, UI = self._fieldFrame, ArcadiaNexus.UI
    local function Sign(y)
        return UI.CreateHudStatBox(field, {
            w = CFG.sign_w, h = CFG.sign_h, point = "CENTER", relativePoint = "TOPLEFT",
            x = CFG.sign_x, y = -y, alpha = 0.75, shown = false,
        })
    end
    self._mineBox, self._mineCountFS = Sign(CFG.mines_y)
    self._flagBox, self._flagCountFS = Sign(CFG.flags_y)
    self._timeBox, self._timeFS = Sign(CFG.time_y)
end

function R:_ShowSigns(on)
    for _, box in ipairs({ self._mineBox, self._flagBox, self._timeBox }) do
        if on then box:Show() else box:Hide() end
    end
end

function R:UpdateStatusBar(state)
    local L = Text()
    self._mineCountFS:SetText(L.hud_mines .. ": " .. state.mineCount)
    self._flagCountFS:SetText(L.hud_flags .. ": " .. state.flagCount .. "/" .. state.mineCount)
    self:UpdateTime(state.elapsedMs or 0)
end

function R:UpdateTime(ms)
    if self._timeFS then self._timeFS:SetText(Text().hud_time .. ": " .. ArcadiaNexus.Format.SecondsMMSS(ms / 1000)) end
end

-- ============================================================
-- SPRENGMEISTER
-- ============================================================
function R:_CreateGnome()
    if self._gnomeFrame then return end
    local f = CreateFrame("Frame", nil, self._fieldFrame)
    f:SetSize(CFG.gnome, CFG.gnome)
    f:SetPoint("BOTTOM", self._fieldFrame, "TOPLEFT", CFG.gnome_x, -CFG.gnome_y)
    f:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 5)
    self._gnomeFrame = f
    self._gnome = Art(f, "ARTWORK")
    self._gnome:SetSize(CFG.gnome, CFG.gnome)
    self._gnome:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
end

function R:_SetMood(mood)
    if mood == self._mood then return end
    self._mood = mood
    SetArt(self._gnome, "ms_gnome_" .. mood)
end

--- Atmen in der Startansicht: Das Bild hängt an der Unterkante, darum stehen die Füße fest auf der Kiste.
function R:_SetBreath(on)
    StopAnimation(self._gnomeFrame)
    self._gnome:SetHeight(CFG.gnome)
    if not on then return end
    local t = 0
    Animate(self._gnomeFrame, function(dt)
        t = (t + dt) % CFG.breath_time
        self._gnome:SetHeight(CFG.gnome * (1 + CFG.breath * (1 - math.cos(t / CFG.breath_time * 2 * math.pi)) / 2))
    end)
end

-- ============================================================
-- STEUERLEISTE, SPEICHERMENÜ
-- ============================================================
function R:_CreateControls()
    local L, UI, S = Text(), ArcadiaNexus.UI, ArcadiaNexus.MS_Settings
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    self._controlsFrame = bar.frame
    local anchor = CreateFrame("Frame", nil, bar.frame)
    anchor:SetSize(CFG.dd_w, CFG.btn_h)
    anchor:SetPoint("CENTER", bar.frame, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._diffDropdown = UI.CreateSimpleDropdown(anchor, 0, 0, CFG.dd_w, "", {
        { key = "easy", label = L.diff_easy }, { key = "normal", label = L.diff_normal }, { key = "hard", label = L.diff_hard },
    }, function()
        local E = ArcadiaNexus.MS_Engine
        return E.activeConfig and E.activeConfig.difficulty or S:Get("difficulty")
    end, function(key) S:Set("difficulty", key) end)
    self._startBtn = UI.CreateArcadiaButton(bar.frame, L.btn_start, CFG.btn_w, CFG.btn_h)
    self._startBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    self._startBtn:SetScript("OnClick", function()
        if ArcadiaNexus.MS_Engine.activeGame then ArcadiaNexus.MS_Engine:SaveAndPause()
        elseif R.state == "SLOT_MENU" then R:EnterIdleState()
        else R:ShowSlotMenu() end
    end)
    self._slotMenu = UI.CreateSaveSlotMenu({
        parent = self._canvas, maxSlots = S.MAX_SLOTS, L = L,
        prepare = function() S:CleanSlots() end,
        loadSlot = function(slot) return S:LoadSlot(slot) end,
        deleteSlot = function(slot) S:DeleteSlot(slot) end,
        canContinue = function(save) return ArcadiaNexus.MS_Engine:CanContinueSave(save) end,
        formatInfo = function(save)
            if not ArcadiaNexus.MS_Logic:ValidateSave(save) then return L.slot_invalid end
            return L["diff_" .. save.difficulty] .. " · " .. ArcadiaNexus.Format.SecondsMMSS(save.elapsedMs / 1000)
                .. (save.resultPending and (" · " .. L.result_pending) or (save.phase ~= "PLAYING" and (" · " .. L.slot_finished) or ""))
        end,
        isPaused = function(save) return save.phase == "PLAYING" or save.resultPending end,
        onNewGame = function(slot) ArcadiaNexus.MS_Engine:StartGame({ slot = slot, overwrite = true }) end,
        onContinue = function(slot) ArcadiaNexus.MS_Engine:StartGame({ slot = slot, mode = "continue" }) end,
    })
end

--- Speichermenü: nur das leere Schneefeld bleibt dahinter stehen.
function R:ShowSlotMenu()
    if ArcadiaNexus.MS_Engine.activeGame then ArcadiaNexus.MS_Engine:SaveAndPause() end
    self.state = "SLOT_MENU"
    self._logoTex:Hide()
    self:_SetBreath(false)
    self._gnomeFrame:Hide()
    self._headFS:SetText("")
    self._slotMenu:Show()
    self._startBtn:SetLabel(Text().btn_back)
end

-- ============================================================
-- RASTER
-- ============================================================
function R:BuildBoard(size)
    self:ClearBoard()
    self.currentSize = size
    local cellSize = math.floor(CFG.board / size)
    local holder = self.boardHolder
    holder:SetSize(cellSize * size, cellSize * size)
    self._cellSize = cellSize
    self:_PlaceHolder(0, 0)
    self._board:Show()
    if not self._cellPool then self._cellPool = CreateCellPool() end

    for r = 1, size do
        self.cells[r] = {}
        for c = 1, size do
            local tf = self._cellPool:Acquire({})
            tf:SetParent(holder)
            tf:SetFrameLevel(holder:GetFrameLevel() + 1)
            tf:SetSize(cellSize, cellSize)
            tf:SetPoint("TOPLEFT", holder, "TOPLEFT", (c - 1) * cellSize, -(r - 1) * cellSize)
            -- Schollenvariante fest je Feld, damit beim Neuzeichnen nichts springt
            SetArt(tf._snow, "ms_snow_" .. ((r * 7 + c * 5 + r * c) % 3 + 1))
            tf._mark:SetSize(cellSize, cellSize)
            tf._label:SetFont(FONT, FONT_SIZE[size] or math.floor(cellSize * 0.6), "")
            tf._gridR, tf._gridC = r, c
            tf:SetScript("OnClick", function(btn, button) R:_OnCellClick(btn._gridR, btn._gridC, button) end)
            tf:Show()
            self.cells[r][c] = { r = r, c = c, frame = tf, snow = tf._snow, mark = tf._mark, hover = tf._hover, label = tf._label }
        end
    end
end

function R:_PlaceHolder(dx, dy)
    self.boardHolder:ClearAllPoints()
    self.boardHolder:SetPoint("CENTER", self._board, "CENTER", dx, dy)
end

function R:ClearBoard()
    self:_StopEffects()
    if self._cellPool then self._cellPool:ReleaseAll() end
    self.cells = {}
    self.currentSize = 0
    self._board:Hide()
end

function R:_OnCellClick(r, c, button)
    self:_FinishMotion()         -- der nächste Klick beendet die Welle: gezeigt wird immer der wahre Stand
    if button == "RightButton" then
        ArcadiaNexus.MS_Engine:HandleFlag(r, c)
        return
    end
    self._click = self.cells[r][c]
    ArcadiaNexus.MS_Engine:HandleReveal(r, c)
    self._click = nil
end

-- ============================================================
-- FELD ZEICHNEN
-- ============================================================
local function KindOf(state, cell, r, c)
    if state.phase == "LOST" and cell.flagged and not cell.isMine then return "wrong" end
    if state.exploded and state.exploded.r == r and state.exploded.c == c then return "hit" end
    -- Nach dem Sieg liegt unter jeder übrigen Scholle eine Mine: Fähnchen nur in der Anzeige
    if not cell.revealed then return (cell.flagged or state.phase == "WON") and "flag" or "snow" end
    return cell.isMine and "mine" or "open"
end

function R:_Apply(cd, kind, neighbors)
    cd.kind = kind
    if COVERED[kind] then cd.snow:Show() else cd.snow:Hide() end
    if kind == "snow" or kind == "flag" then cd.hover:Show() else cd.hover:Hide() end
    local art = MARKS[kind]
    if art then
        SetArt(cd.mark, art)
        self:_PlaceMark(cd, 0, 0)
        cd.mark:Show()
    else
        cd.mark:Hide()
    end
    local color = kind == "open" and NUMBER_COLORS[neighbors]
    cd.label:SetText(color and tostring(neighbors) or "")
    if color then cd.label:SetTextColor(color[1], color[2], color[3], 1) end
end

function R:_PlaceMark(cd, y, turn)
    cd.mark:ClearAllPoints()
    cd.mark:SetPoint("CENTER", cd.frame, "CENTER", 0, y)
    cd.mark:SetRotation(turn)
end

--- Alle Felder, deren Anzeige nicht mehr stimmt: { cd =, kind =, n = }.
function R:_Changes(state)
    local list = {}
    for r = 1, state.size do
        for c = 1, state.size do
            local cd, cell = self.cells[r][c], state.cells[r][c]
            local kind = KindOf(state, cell, r, c)
            if cd.kind ~= kind then list[#list + 1] = { cd = cd, kind = kind, n = cell.neighbors, at = 0 } end
        end
    end
    return list
end

--- Schilder und Bedienbarkeit; ohne Spiel lässt sich kein Feld anklicken.
function R:_Sync(state)
    self:UpdateStatusBar(state)
    local playing = ArcadiaNexus.MS_Engine.state == "PLAYING"
    for r = 1, state.size do
        for c = 1, state.size do
            local cd = self.cells[r][c]
            if playing then cd.frame:Enable() else cd.frame:Disable(); cd.hover:Hide() end
        end
    end
end

--- Zeigt den Stand sofort und ohne Bewegung.
function R:RenderAll(state)
    self:_FinishMotion()
    for r = 1, state.size do
        for c = 1, state.size do
            local cell = state.cells[r][c]
            self:_Apply(self.cells[r][c], KindOf(state, cell, r, c), cell.neighbors)
        end
    end
    self:_Sync(state)
end

-- ============================================================
-- BEWEGUNG
-- Ein Taktgeber (_fxFrame) für alles: Warteschlange der Felder und laufende Effekte.
-- ============================================================
function R:_Run()
    Animate(self._fxFrame, function(dt)
        self._time = self._time + dt
        while self._queue[1] and self._queue[1].at <= self._time do self:_ShowNext() end
        for i = #self._fx, 1, -1 do
            local fx = self._fx[i]
            fx.t = fx.t + dt
            if fx.t >= fx.time then
                table.remove(self._fx, i)
                fx.done()
            elseif fx.t >= 0 then
                fx.draw(fx.t / fx.time)
            end
        end
        if not self._queue[1] and #self._fx == 0 then return false end
    end)
end

function R:_ShowNext(quiet)
    local e = table.remove(self._queue, 1)
    self:_Apply(e.cd, e.kind, e.n)
    if ArcadiaNexus.MS_Engine.state ~= "PLAYING" then e.cd.hover:Hide() end
    if quiet then return end
    if e.dust then self:_PlayDust(e.cd) end
    if e.kind == "flag" or e.kind == "wrong" then self:_PlayFlag(e.cd) end
end

--- Felder nach ihrer Zeit zeigen. Was sofort dran ist, erscheint noch in diesem Bild.
function R:_Queue(list)
    table.sort(list, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        if a.cd.r ~= b.cd.r then return a.cd.r < b.cd.r end
        return a.cd.c < b.cd.c
    end)
    self._queue, self._time = list, 0
    while self._queue[1] and self._queue[1].at <= 0 do self:_ShowNext() end
    self:_Run()
end

--- Beendet Welle und Wippen: Jedes Feld zeigt danach seinen Endstand. Staub darf ausklingen.
function R:_FinishMotion()
    while self._queue[1] do self:_ShowNext(true) end
    for i = #self._fx, 1, -1 do
        local fx = self._fx[i]
        if fx.mark then
            table.remove(self._fx, i)
            fx.done()
        end
    end
end

--- Bricht alles ab: Bewegungen, Effekte und den verzögerten Dialog.
function R:_StopEffects()
    _dialogGuard:Cancel()
    if not self._fxFrame then return end
    StopAnimation(self._fxFrame)
    self:_FinishMotion()
    for i = #self._fx, 1, -1 do self._fx[i].done() end
    self._fx = {}
end

function R:_AddFx(time, delay, draw, done, mark)
    self._fx[#self._fx + 1] = { t = -delay, time = time, draw = draw, done = done, mark = mark }
end

function R:_AtCell(tex, cd)
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", self.boardHolder, "TOPLEFT", (cd.c - 0.5) * self._cellSize, -(cd.r - 0.5) * self._cellSize)
end

--- Nächstes Bild aus einem festen Vorrat. Läuft es noch, übernimmt der neue Effekt es.
function R:_TakeTex(pool)
    local tex = pool[pool.next]
    pool.next = pool.next % #pool + 1
    for i = #self._fx, 1, -1 do
        if self._fx[i].tex == tex then table.remove(self._fx, i) end
    end
    return tex
end

function R:_PlayTex(tex, cd, time, delay, size, draw)
    self:_AtCell(tex, cd)
    tex:Hide()
    self:_AddFx(time, delay, function(u)
        local scale, alpha = draw(u)
        tex:SetSize(size * scale, size * scale)
        tex:SetAlpha(alpha)
        tex:Show()
    end, function() tex:Hide() end)
    self._fx[#self._fx].tex = tex
end

function R:_PlayDust(cd)
    self:_PlayTex(self:_TakeTex(self._dust), cd, CFG.dust_time, 0, self._cellSize * 1.4,
        function(u) return 0.6 + 0.5 * u, 0.9 * (1 - u) end)
end

function R:_PlayFlag(cd)
    local drop = self._cellSize * 0.2
    self:_AddFx(CFG.flag_time, 0, function(u)
        self:_PlaceMark(cd, drop * (1 - u) ^ 2, 0.22 * math.sin(u * 2 * math.pi) * (1 - u))
    end, function() self:_PlaceMark(cd, 0, 0) end, true)
end

function R:_PlayBlast(cd)
    self:_PlayTex(self._blast, cd, CFG.blast_time, 0, math.max(80, self._cellSize * 3),
        function(u) return 0.45 + 0.55 * math.min(1, u * 2.5), math.min(1, (1 - u) * 2) end)
    self:_AddFx(CFG.shake_time, 0, function(u)
        local swing = CFG.shake * (1 - u)
        self:_PlaceHolder(math.sin(u * 40) * swing, math.cos(u * 33) * swing * 0.6)
    end, function() self:_PlaceHolder(0, 0) end)
end

--- Funkeln läuft von links nach rechts über die übrigen Schollen.
function R:_PlaySparks()
    local spots = {}
    for c = 1, self.currentSize do
        for r = 1, self.currentSize do
            if self.cells[r][c].kind ~= "open" then spots[#spots + 1] = self.cells[r][c] end
        end
    end
    local count = math.min(#spots, CFG.sparks)
    for i = 1, count do
        local cd = spots[math.ceil(i * #spots / count)]
        self:_PlayTex(self:_TakeTex(self._sparks), cd, CFG.spark_time, (cd.c - 1) / self.currentSize * CFG.spark_run,
            self._cellSize * 0.8, function(u) return 0.5 + 0.5 * math.sin(u * math.pi), math.sin(u * math.pi) end)
    end
end

--- Zeiten der Welle: geöffnete Felder vom Klick nach außen, Staub nur an wenigen Stellen.
function R:_Wave(list)
    local opened, far = {}, 0
    for _, e in ipairs(list) do if e.kind == "open" then opened[#opened + 1] = e end end
    if #opened == 0 then return end
    local from = self._click or opened[1].cd
    for _, e in ipairs(opened) do
        e.ring = Ring(e.cd, from)
        far = math.max(far, e.ring)
    end
    local step = math.min(CFG.wave_step, CFG.wave_max / math.max(1, far))
    local every = math.ceil(#opened / CFG.dust)
    for i, e in ipairs(opened) do
        e.at = e.ring * step
        e.dust = (i - 1) % every == 0
    end
end

-- ============================================================
-- ANSICHTEN
-- ============================================================
function R:EnterIdleState()
    local L = Text()
    self.state = "IDLE"
    self:ClearBoard()
    self._slotMenu:Hide()
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self._diffDropdown:SetEnabled(true)
    self._diffDropdown:RefreshDisplay()
    self:_ShowSigns(false)
    self._logoTex:Show()
    self:_SetMood("focus")
    self._gnomeFrame:Show()
    self:_SetBreath(true)
    self._headFS:SetText(L.hint_start)
    self._startBtn:SetLabel(L.btn_start)
end

function R:OnGameStarted(state)
    local L = Text()
    self.state = state.phase
    self._slotMenu:Hide()
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self._diffDropdown:SetEnabled(false)
    self._diffDropdown:RefreshDisplay()
    self._logoTex:Hide()
    self:_ShowSigns(true)
    self:_SetBreath(false)
    self:_SetMood("focus")
    self._gnomeFrame:Show()
    self._headFS:SetText(L["diff_" .. state.difficulty] .. " · " .. state.size .. " × " .. state.size)
    self._startBtn:SetLabel(L.btn_pause)
    self:BuildBoard(state.size)
    self:RenderAll(state)
end

function R:OnBoardUpdated(state)
    self:_FinishMotion()
    local list = self:_Changes(state)
    self:_Wave(list)
    self:_Sync(state)
    self:_Queue(list)
end

--- Aus dem laufenden Spiel heraus mit Bewegung und späterem Dialog, nach einer nachgeholten Buchung sofort.
function R:_Finish(state, data, mood, delay, play)
    local live = self.state == "PLAYING"
    self.state = state.phase
    self:_SetMood(mood)
    if not live then
        self:RenderAll(state)
        self:ShowResult(state, data)
        return
    end
    self:_FinishMotion()
    local list = self:_Changes(state)
    self:_Sync(state)
    play(list)
    local E = ArcadiaNexus.MS_Engine
    local runId = E.activeGame and E.activeGame.runId
    _dialogGuard:Cancel()
    _dialogGuard:AfterHold(delay, function() return E:DialogOpen() end, function()
        if E.activeGame and E.activeGame.runId == runId and self.state == state.phase then self:ShowResult(state, data) end
    end)
end

function R:OnGameWon(state, data)
    self:_Finish(state, data, "cheer", CFG.win_in, function(list)
        self:_Wave(list)
        for _, e in ipairs(list) do if e.kind == "flag" then e.at = CFG.flags_in end end
        self:_PlaySparksLater()
        self:_Queue(list)
    end)
end

function R:_PlaySparksLater()
    self:_AddFx(CFG.flags_in, 0, function() end, function() self:_PlaySparks() end)
end

function R:OnGameLost(state, data)
    self:_Finish(state, data, "soot", CFG.loss_in, function(list)
        local hit, late = self.cells[state.exploded.r][state.exploded.c], {}
        for _, e in ipairs(list) do if e.kind == "mine" or e.kind == "wrong" then late[#late + 1] = e end end
        table.sort(late, function(a, b)
            local x, y = Ring(a.cd, hit), Ring(b.cd, hit)
            if x ~= y then return x < y end
            if a.cd.r ~= b.cd.r then return a.cd.r < b.cd.r end
            return a.cd.c < b.cd.c
        end)
        local step = math.min(CFG.mine_step, CFG.mines_max / math.max(1, #late))
        for i, e in ipairs(late) do e.at = CFG.mines_from + (i - 1) * step end
        self:_PlayBlast(hit)
        self:_Queue(list)
    end)
end

function R:OnResultFailed(state)
    local L = Text()
    self:_StopEffects()
    self.state = "RESULT_PENDING"
    self:_SetMood(state.phase == "WON" and "cheer" or "soot")
    self:RenderAll(state)
    ArcadiaNexus.UI.ShowArcadeResult(self._canvas, {
        title = L.result_pending, subtitle = L.result_retry, hideHighscore = true,
        buttons = {
            { label = L.btn_retry_result, onClick = function() ArcadiaNexus.MS_Engine:RetryResult() end },
            { label = L.btn_pause, onClick = function() ArcadiaNexus.MS_Engine:SaveAndPause() end },
        },
    })
end

function R:ShowResult(state, data)
    local UI, L = ArcadiaNexus.UI, Text()
    local won = state.phase == "WON"
    local lines = { L.hud_time .. ": " .. ArcadiaNexus.Format.Milliseconds(state.elapsedMs) }
    if won and data and data.newMetricRecords and data.newMetricRecords.bestTimes then
        lines[#lines + 1] = L.result_time_record
    end
    UI.ShowArcadeResult(self._canvas, {
        title = won and L.result_win_title or L.result_loss_title,
        subtitle = won and string.format(L.result_win_sub, state.revealCount) or
            string.format(L.result_loss_sub, state.revealCount, state.size * state.size - state.mineCount),
        gameId = "MINESWEEPER", difficulty = state.difficulty, result = won and "WIN" or "LOSS",
        score = state.score, xp = data and data.awardedXP or 0, gold = data and data.awardedGold or 0,
        hideHighscore = true, lines = lines, L = L,
        onRetry = function() R:ShowSlotMenu() end,
        onExit = function() ArcadiaNexus.MS_Engine:SaveAndPause() end,
    })
end

-- ============================================================
-- REGISTRIERUNG (Datei-Ebene)
-- ============================================================
-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    leave = "SaveAndPause",
}
ArcadiaNexus.RegisterGame({ save = { slots = 3 }, lifecycle = LIFECYCLE,
    id        = "MINESWEEPER",
    label     = "Minesweeper",
    renderer  = "MS_Renderer",
    engine    = "MS_Engine",
    container = "_msContainer",
    category  = "DENKSPIELE",
    logo      = LOGO,
    xp        = 10,
})

--[[
    ArcadiaNexus
    Games/ArcadiaRows/Renderer.lua
    Version: 4.0.0 (Schatzkammer, docs/GDD/ArcadiaRows/01_GDD.md)

    Aufbau von hinten nach vorn: Tresor (ar_vault), Münzen im Schacht, Frontplatte (ar_plate), Markierungen,
    Funken und Lichtstreif, Rahmen (ar_frame) mit der Zuganzeige. Neben der Platte: eigene Münze, Gegner und Schlösser der Serie.
    Der Schacht beschneidet seine Kinder: Münzen kommen oben unter der Kopfzeile hervor und fallen bei Pop-out unten heraus.
    MATCH: nur Public-lastMove animieren; keine KI, kein Best-of-3.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AR_Renderer = {}

local Renderer = ArcadiaNexus.AR_Renderer

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x      = 20,
    field_y      = 36,
    field_w      = 560,
    field_h      = 436,
    board_cols   = 7,
    board_rows   = 6,
    grid_x       = 63,
    grid_y       = 30,
    cell         = 62,           -- Feld der Frontplatte
    mark         = 84,           -- Schein und Glutring um ein Fenster (Fenster 56)
    coin         = 56,           -- Texturgröße, die Münze selbst misst 52
    shaft_h      = 402,          -- Schacht ab Oberkante der Öffnung
    num_y        = 419,          -- Spaltenzahlen, Mitte der Messingleiste
    dd_w         = 120,
    btn_w        = 144,
    btn_h        = 32,
    sound_win    = 888,
    sound_draw   = 8959,
    sound_loss   = 847,
    sound_drop   = 856,
    sound_pop    = 863,
    drop_bounce    = 0.14,
    drop_bounce_px = 8,
    flap_w       = 60,
    flap_h       = 30,
    spark        = 90,
    spark_time   = 0.35,
    win_step     = 0.12,         -- Abstand, in dem die Münzen der Gewinnreihe aufleuchten
    beam_h       = 28,
    frame_w      = 620,          -- Rahmen um das ganze Fenster
    frame_h      = 514,
    -- Seitenstreifen, Lage in der Öffnung
    side_you_x   = 28,
    side_foe_x   = 532,
    side_y       = 170,
    lock_y       = 225,
    lock_dx      = 14,
    lock_size    = 26,
    foe_size     = 54,
    hud_y        = 235,          -- Mitte der Kopfzeile, ab Mitte der Leinwand
    hud_goal_x   = 240,
    logo_w       = 320,
    logo_h       = 320,
    logo_ofs_x   = 0,
    logo_ofs_y   = 0,
    drop_base      = 0.10,
    drop_per_row   = 0.055,
    pop_slide      = 0.22,
}

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArcadiaRows\\assets\\"
local LOGO = ASSET .. "ar_logo"
local FOE = { easy = "ar_foe_trogg", normal = "ar_foe_gnome", hard = "ar_foe_dwarf" }

-- Markierungen um ein Fenster (GDD §6): Farbe und Deckung des Scheins; "warn" ist ein eigenes, gezacktes Bild
local MARKS = {
    own   = { 1, 0.82, 0.35, 1 },
    warn  = { 1, 1, 1, 1 },
    hint  = { 0.35, 1, 0.45, 1 },
    last  = { 0.62, 0.88, 1, 1 },
    pop   = { 1, 0.55, 0.15, 1 },
    slide = { 1, 0.55, 0.15, 0.45 },
    hover = { 0.75, 0.85, 1, 0.35 },
    WIN   = { 1, 0.82, 0.35, 1 },
    LOSS  = { 1, 0.28, 0.18, 1 },
}

local function ChipTopLeft(offX, offY, cellW, cellH, col, row, size)
    local cx = offX + (col - 0.5) * cellW
    local cy = offY + (row - 0.5) * cellH
    return cx - size / 2, cy - size / 2
end

local function Art(parent, layer, name)
    local tex = parent:CreateTexture(nil, layer)
    tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR")
    return tex
end

local function SetMark(row, col, kind)
    local tex, look = Renderer._marks[row][col], MARKS[kind]
    tex:SetShown(look ~= nil)
    if not look then return end
    tex:SetTexture(ASSET .. (kind == "warn" and "ar_fx_warn" or "ar_fx_glow"), "CLAMP", "CLAMP", "TRILINEAR")
    tex:SetVertexColor(look[1], look[2], look[3])
    tex:SetAlpha(look[4])
end

local function DropLoop()
    if not Renderer._dropLoop and ArcadiaNexus.GameLoop then
        Renderer._dropLoop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_AR_DropLoop")
    end
    return Renderer._dropLoop
end

local function MoveKey(move, board)
    if not move or not move.col then return "" end
    if move.pop then
        return "p:" .. tostring(move.col) .. ":" .. tostring(board and board.moveCount or 0)
    end
    if not move.row then return "" end
    return tostring(move.col) .. ":" .. tostring(move.row)
end

local function CreateCellPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "ArcadiaRows.Cells",
        create = function(poolParent)
            poolParentRef = poolParent
            local f = CreateFrame("Frame", nil, poolParent)
            local disc = f:CreateTexture(nil, "ARTWORK")
            disc:SetSize(CFG.coin, CFG.coin)
            disc:SetPoint("CENTER")
            f.disc = disc
            return f
        end,
        onRelease = function(f)
            f.disc:SetAlpha(1)
            f.disc:Hide()
            f:Hide()
            f:ClearAllPoints()
            if poolParentRef then f:SetParent(poolParentRef) end
        end,
    })
end

local function CreatePopFlyerPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "ArcadiaRows.PopFlyers",
        create = function(poolParent)
            poolParentRef = poolParent
            local fl = CreateFrame("Frame", nil, poolParent)
            fl:Hide()
            local disc = fl:CreateTexture(nil, "ARTWORK")
            disc:SetAllPoints(fl)
            fl.disc = disc
            return fl
        end,
        onRelease = function(fl)
            fl:Hide()
            fl:ClearAllPoints()
            if fl.disc then fl.disc:SetAlpha(1) end
            if poolParentRef then fl:SetParent(poolParentRef) end
        end,
    })
end

local function CreateColHitPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "ArcadiaRows.ColHits",
        create = function(poolParent)
            poolParentRef = poolParent
            local hit = CreateFrame("Button", nil, poolParent)
            hit:EnableMouse(true)
            hit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            return hit
        end,
        onRelease = function(hit)
            hit:Hide()
            hit:ClearAllPoints()
            hit:Enable()
            hit:SetScript("OnClick", nil)
            hit:SetScript("OnEnter", nil)
            hit:SetScript("OnLeave", nil)
            hit._col = nil
            if poolParentRef then hit:SetParent(poolParentRef) end
        end,
    })
end

Renderer.frame          = nil
Renderer._canvas        = nil
Renderer._controlsFrame = nil
Renderer.playfield      = nil
Renderer.dropdown       = nil
Renderer.startBtn       = nil
Renderer.cellButtons    = {}
Renderer.colHitFrames   = {}
Renderer.state          = "IDLE"
Renderer.lastResult     = nil
Renderer.selectedDiff    = "easy"
Renderer.selectedStarter = "you"
Renderer.selectedMode    = "play"
Renderer._winKey        = nil
Renderer._lit           = {}
Renderer._logoTex       = nil
Renderer._hoverCol      = nil
Renderer._popShift      = false
Renderer._seenMoveKey   = ""
Renderer._hidingMoveKey = ""
Renderer._hidingPopCol  = nil
Renderer._resultShown   = false
Renderer._animating     = false
Renderer._chromeBusy    = false
Renderer._suppressHover = false

local function PlayGameSound(result)
    local S = ArcadiaNexus.AR_Settings
    if not S or not S:Get("soundEnabled") then return end
    if result == "WIN"  and S:Get("soundOnWin")  then PlaySound(CFG.sound_win,  "SFX") end
    if result == "DRAW" and S:Get("soundOnDraw") then PlaySound(CFG.sound_draw, "SFX") end
    if result == "LOSS" and S:Get("soundOnLoss") then PlaySound(CFG.sound_loss, "SFX") end
end

local function PlayDropSound()
    local S = ArcadiaNexus.AR_Settings
    if not S or not S:Get("soundEnabled") or not S:Get("soundOnDrop") then return end
    PlaySound(CFG.sound_drop, "SFX")
end

local function PlayPopSound()
    local S = ArcadiaNexus.AR_Settings
    if not S or not S:Get("soundEnabled") or not S:Get("soundOnPop") then return end
    PlaySound(CFG.sound_pop or 863, "SFX")
end

local function InstantDrops()
    local S = ArcadiaNexus.AR_Settings
    return S and S:Get("instantDrops") and true or false
end

local function PopPreviewCol(board)
    if not board or not board.popOut or Renderer._animating then return nil end
    local E = ArcadiaNexus.AR_Engine
    if E and E.mode and E.mode ~= "hotseat" then return nil end
    local col = Renderer._hoverCol
    if not col then return nil end
    if board.gameOver or board.turn ~= (board.localSeat or 1) then return nil end
    local Logic = ArcadiaNexus.AR_Logic
    if not Logic or not Logic.CanPopOut then return nil end
    local you = board.localSeat or 1
    if not Logic:CanPopOut(board, col, you) then return nil end
    local canDrop = Logic.GetLowestRow and Logic:GetLowestRow(board, col)
    local shift = IsShiftKeyDown and IsShiftKeyDown()
    if shift or not canDrop then return col end
    return nil
end

local function ApplySymbol(btn, symbol, alpha)
    local disc = btn.disc
    disc:SetShown(symbol ~= nil)
    if not symbol then return end
    disc:SetTexture(symbol.path, "CLAMP", "CLAMP", "TRILINEAR")
    disc:SetAlpha(alpha or 1)
end

local function ResolveSymbols(board)
    return ArcadiaNexus.AR_SymbolResolver:Resolve(board and board.localSeat)
end

function Renderer:_CreateLogo()
    local UI = ArcadiaNexus.UI
    self._logoTex = UI.CreateGameLogo(
        self.playfield,
        LOGO,
        { w = CFG.logo_w, h = CFG.logo_h, x = CFG.logo_ofs_x, y = CFG.logo_ofs_y }
    )
end

function Renderer:_CreateHud()
    local border = self._borderFrame
    local turn = border:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    turn:SetPoint("CENTER", self._canvas, "CENTER", 0, CFG.hud_y)
    self.turnFS = turn
    local goal = border:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    goal:SetPoint("RIGHT", self._canvas, "CENTER", CFG.hud_goal_x, CFG.hud_y)
    self.goalFS = goal
end

function Renderer:_CreateSides()
    local side = CreateFrame("Frame", nil, self.playfield)
    side:SetAllPoints(self.playfield)
    side:SetFrameLevel(self.playfield:GetFrameLevel() + 2)
    self._side = side
    local function Image(size, x, y)
        local tex = side:CreateTexture(nil, "ARTWORK")
        tex:SetSize(size, size)
        tex:SetPoint("CENTER", side, "TOPLEFT", x, -y)
        return tex
    end
    self._ownCoin = Image(CFG.coin, CFG.side_you_x, CFG.side_y)
    self._foe = Image(CFG.foe_size, CFG.side_foe_x, CFG.side_y)
    self._locks = { you = {}, opp = {} }
    for who, x in pairs({ you = CFG.side_you_x, opp = CFG.side_foe_x }) do
        for i = 1, 2 do
            self._locks[who][i] = Image(CFG.lock_size, x + (i * 2 - 3) * CFG.lock_dx, CFG.lock_y)
        end
    end
    self._foeAnim = CreateFrame("Frame", nil, side)
end

--- Frisch geöffnetes Schloss: kurz groß, dann auf normale Größe.
function Renderer:_PopLock(tex)
    local elapsed = 0
    ArcadiaNexus.GameLoop.Animate(self._side, function(dt)
        elapsed = elapsed + dt
        local p = math.min(1, elapsed / 0.3)
        local s = CFG.lock_size * (1.9 - 0.9 * p)
        tex:SetSize(s, s)
        return p < 1
    end)
end

--- Gegen die KI sitzt rechts die Figur der Schwierigkeit, im Mehrspieler liegt dort die Münze des Gegners.
function Renderer:_RefreshSides(board)
    local E = ArcadiaNexus.AR_Engine
    local mp = E.mode ~= "hotseat"
    local cfg = E.activeGame and E.activeConfig or { aiDifficulty = self.selectedDiff, playMode = self.selectedMode }
    local symbols = ResolveSymbols(board)
    local own, other = symbols.player1, symbols.player2
    if board and board.localSeat == 2 then own, other = other, own end
    self._side:Show()
    self._ownCoin:SetTexture(own.path, "CLAMP", "CLAMP", "TRILINEAR")
    local size = mp and CFG.coin or CFG.foe_size
    self._foe:SetSize(size, size)
    local foe = ASSET .. (FOE[cfg.puzzleDiff or cfg.aiDifficulty] or FOE.normal)
    self._foe:SetTexture(mp and other.path or foe, "CLAMP", "CLAMP", "TRILINEAR")

    -- Die Engine zählt den Sieg schon beim Zug, das Schloss springt erst auf, wenn die Münze liegt
    if self._animating then return end
    local series = E:GetSeries()
    for who, locks in pairs(self._locks) do
        local won = E.activeGame and series[who] or 0
        for i, tex in ipairs(locks) do
            local open = won >= i
            tex:SetShown(not mp and cfg.playMode ~= "puzzle")
            tex:SetTexture(ASSET .. (open and "ar_lock_open" or "ar_lock_closed"), "CLAMP", "CLAMP", "TRILINEAR")
            if open and tex._open == false then self:_PopLock(tex) end
            tex._open = open
        end
    end
end

--- Der Gegner wippt, solange die KI überlegt.
function Renderer:_SetThinking(on)
    if self._thinking == on then return end
    self._thinking = on
    local function Place(y)
        self._foe:SetPoint("CENTER", self._side, "TOPLEFT", CFG.side_foe_x, -CFG.side_y + y)
    end
    if not on then
        ArcadiaNexus.GameLoop.StopAnimation(self._foeAnim)
        Place(0)
        return
    end
    local elapsed = 0
    ArcadiaNexus.GameLoop.Animate(self._foeAnim, function(dt)
        elapsed = elapsed + dt
        Place(3 * math.abs(math.sin(elapsed * 8)))
        return true
    end)
end

function Renderer:_ClearHud()
    self.turnFS:SetText("")
    self.goalFS:SetText("")
    self:_SetThinking(false)
end

local RESULT_TEXT = { WIN = "result_win", LOSS = "result_loss", DRAW = "result_draw" }

function Renderer:_UpdateHud(board)
    if not board then return end
    local L = ArcadiaNexus.GetLocaleTable("ARCADIAROWS")
    local mp = ArcadiaNexus.AR_Engine.mode ~= "hotseat"
    local puzzle = board.playMode == "puzzle"
    self:_RefreshSides(board)

    local thinking = false
    if board.gameOver then
        local key = RESULT_TEXT[board.result]
        if puzzle then key = board.result == "WIN" and "result_puzzle_win" or "result_puzzle_loss" end
        self.turnFS:SetText(not self._animating and L[key] or "")
    elseif board.turn == (board.localSeat or 1) then
        self.turnFS:SetText(L["hud_your_turn"])
    elseif mp then
        self.turnFS:SetText(L["hud_opp_turn"])
    else
        self.turnFS:SetText(L["hud_ai_turn"])
        thinking = true
    end
    self:_SetThinking(thinking)

    local goal = ""
    if puzzle and not mp and not board.gameOver then
        local winIn, ply = board.winIn or 1, board.playerPly or 0
        goal = ply > 0 and string.format(L["hud_win_left"], math.max(0, winIn - ply)) or string.format(L["hud_win_in"], winIn)
    end
    self.goalFS:SetText(goal)
end

function Renderer:Init()
    self:CreateMainFrame()
    self:CreatePlayfield()
    self:_CreateLogo()
    self:_CreateSides()
    self:_CreateHud()
    self:CreateControls()
    self:EnterIdleState()

    local Engine = ArcadiaNexus.Engine

    Engine:On("AR_GAME_STARTED", function(board)
        Renderer.state = "PLAYING"
        Renderer._resultShown = false
        Renderer._seenMoveKey = ""
        Renderer._hidingMoveKey = ""
        Renderer._hidingPopCol = nil
        Renderer._hintOn = false
        Renderer._hintCol = nil
        if Renderer._logoTex then Renderer._logoTex:Hide() end
        Renderer:RenderBoard(board)
        Renderer:UpdateStartButton()
        Renderer:_RefreshSeg3()
    end)

    Engine:On("AR_BOARD_UPDATED", function()
        Renderer:OnBoardUpdated()
    end)

    Engine:On("AR_GAME_OVER", function(result)
        Renderer:ShowGameOver(result)
    end)

    Engine:On("AR_WIN_LINE", function(line)
        local E = ArcadiaNexus.AR_Engine
        local board = E and E.GetBoardState and E:GetBoardState()
        if board and board.result then
            Renderer.lastResult = board.result
        end
        Renderer:HighlightWinningLine(line)
    end)

    Engine:On("AR_GAME_STOPPED", function()
        Renderer:EnterIdleState()
    end)
end

function Renderer:CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub.GetGamesPanel()
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_AR_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    _G.ArcadiaNexus._arContainer = f

    f:SetScript("OnHide", function()
        if ArcadiaNexus.MatchShell and ArcadiaNexus.MatchShell._reparenting then
            return
        end
        ArcadiaNexus.GameSession:HandleRendererHide("ARCADIAROWS", ArcadiaNexus.AR_Engine, function(eng)
            if eng.mode ~= "hotseat" and (eng.state == "PLAYING" or eng.state == "LOBBY" or eng.state == "FINISHED") then
                eng:HideView()
            elseif eng.state ~= "IDLE" or eng.activeGame then
                eng:StopGame()
            end
        end)
    end)
end

function Renderer:_EnsureFxLayers()
    local function Coin()
        local f = CreateFrame("Frame", nil, self._shaft)
        f:SetFrameLevel(self._shaft:GetFrameLevel() + 2)
        f:Hide()
        f.disc = f:CreateTexture(nil, "ARTWORK")
        f.disc:SetAllPoints(f)
        return f
    end
    self._ghost = self._ghost or Coin()
    self._flyer = self._flyer or Coin()
end

local COL_KEYS = {
    ["1"] = 1, ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5, ["6"] = 6, ["7"] = 7,
    ["NUMPAD1"] = 1, ["NUMPAD2"] = 2, ["NUMPAD3"] = 3, ["NUMPAD4"] = 4,
    ["NUMPAD5"] = 5, ["NUMPAD6"] = 6, ["NUMPAD7"] = 7,
}

local function KeyboardBusy()
    if GetCurrentKeyBoardFocus then
        local focus = GetCurrentKeyBoardFocus()
        if focus then return true end
    end
    local edit = _G.ChatFrame1EditBox
    if edit and edit.HasFocus and edit:HasFocus() then return true end
    return false
end

function Renderer:_EnsureKeyFrame()
    if self._keyFrame or not self.playfield then return end
    local kf = CreateFrame("Frame", nil, self.playfield)
    kf:SetAllPoints(self.playfield)
    kf:EnableMouse(false)
    kf:EnableKeyboard(false)
    ArcadiaNexus.UI.SetKeyPropagation(kf, true)
    kf:SetScript("OnKeyDown", function(frame, key)
        ArcadiaNexus.UI.SetKeyPropagation(frame, true)
        if key == "LSHIFT" or key == "RSHIFT" or key == "SHIFT" then
            Renderer:_RefreshPopPreview()
            return
        end
        if KeyboardBusy() then return end
        local col = COL_KEYS[key]
        if not col then return end
        local E = ArcadiaNexus.AR_Engine
        if ArcadiaNexus.UI.DialogTakesKey(frame, key) then return end
        if not E or Renderer._animating or E._busy then return end
        local st = E.GetBoardState and E:GetBoardState()
        if not st or st.gameOver then return end
        local mp = E.mode and E.mode ~= "hotseat"
        if mp and st.turn ~= st.localSeat then return end
        if not mp and st.turn ~= (st.localSeat or 1) then return end
        local wantPop = IsShiftKeyDown and IsShiftKeyDown()
        if wantPop then
            if mp or not st.popOut then return end
            ArcadiaNexus.UI.SetKeyPropagation(frame, false)
            if E.HandlePlayerPopOut then E:HandlePlayerPopOut(col) end
            return
        end
        ArcadiaNexus.UI.SetKeyPropagation(frame, false)
        E:HandlePlayerMove(col)
    end)
    kf:SetScript("OnKeyUp", function(frame, key)
        ArcadiaNexus.UI.SetKeyPropagation(frame, true)
        if key == "LSHIFT" or key == "RSHIFT" or key == "SHIFT" then
            Renderer:_RefreshPopPreview()
        end
    end)
    -- Shift-Vorschau über GameLoop (PLAN_AUDIT_2026-11-22, G-06); der Loop-Frame hängt am Tastatur-Frame.
    self._shiftLoop = ArcadiaNexus.GameLoop.Create(nil, kf)
    self._shiftLoop:Start(function()
        local shift = IsShiftKeyDown and IsShiftKeyDown() and true or false
        if shift == Renderer._popShift then return end
        Renderer:_RefreshPopPreview()
    end, { stateCheck = function() return Renderer.state == "PLAYING" and not Renderer._animating end })
    self._keyFrame = kf
end

function Renderer:_RefreshPopPreview()
    self._popShift = IsShiftKeyDown and IsShiftKeyDown() and true or false
    self:_SyncHoverFromMouse()
    self:RefreshHover()
end

function Renderer:_SetKeyboard(enable)
    self:_EnsureKeyFrame()
    if self._keyFrame then
        self._keyFrame:EnableKeyboard(enable and true or false)
    end
end

function Renderer:_SyncHoverFromMouse()
    local over = nil
    for col = 1, #self.colHitFrames do
        local hit = self.colHitFrames[col]
        if hit and hit.IsMouseOver and hit:IsVisible() and hit:IsEnabled() and hit:IsMouseOver() then
            over = hit._col
            break
        end
    end
    self._hoverCol = over
end

function Renderer:CreatePlayfield()
    if self.playfield then return end

    local canvas = self._canvas
    local pf = CreateFrame("Frame", nil, canvas)
    pf:SetSize(CFG.field_w, CFG.field_h)
    pf:SetPoint("TOPLEFT", canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    Art(pf, "BACKGROUND", "ar_vault"):SetAllPoints(pf)
    self.playfield = pf

    local gridW, gridH = CFG.board_cols * CFG.cell, CFG.board_rows * CFG.cell
    local shaft = CreateFrame("Frame", nil, pf)
    shaft:SetSize(gridW, CFG.shaft_h)
    shaft:SetPoint("TOPLEFT", pf, "TOPLEFT", CFG.grid_x, 0)
    shaft:SetFrameLevel(pf:GetFrameLevel() + 1)
    shaft:SetClipsChildren(true)
    self._shaft = shaft

    -- Ein gekacheltes Bild statt 42 Texturen: keine Haarlinien zwischen den Feldern bei krummer Skalierung
    local plate = CreateFrame("Frame", nil, pf)
    plate:SetSize(gridW, gridH)
    plate:SetPoint("TOPLEFT", pf, "TOPLEFT", CFG.grid_x, -CFG.grid_y)
    plate:SetFrameLevel(pf:GetFrameLevel() + 10)
    plate:Hide()
    local plateTex = plate:CreateTexture(nil, "ARTWORK")
    plateTex:SetTexture(ASSET .. "ar_plate", "REPEAT", "REPEAT", "TRILINEAR")
    plateTex:SetTexCoord(0, CFG.board_cols, 0, CFG.board_rows)
    plateTex:SetAllPoints(plate)
    self._plate = plate

    -- Markierungen, Funken und Lichtstreif hängen an der Platte und verschwinden mit ihr
    local function Layer(level)
        local f = CreateFrame("Frame", nil, plate)
        f:SetAllPoints(plate)
        f:SetFrameLevel(plate:GetFrameLevel() + level)
        return f
    end
    self._markFrame = Layer(2)
    self._marks = {}
    for row = 1, CFG.board_rows do
        self._marks[row] = {}
        for col = 1, CFG.board_cols do
            local tex = self._markFrame:CreateTexture(nil, "ARTWORK")
            tex:SetSize(CFG.mark, CFG.mark)
            tex:SetPoint("CENTER", plate, "TOPLEFT", (col - 0.5) * CFG.cell, -(row - 0.5) * CFG.cell)
            tex:Hide()
            self._marks[row][col] = tex
        end
    end
    self._sparkFrame = Layer(4)
    self._spark = Art(self._sparkFrame, "ARTWORK", "ar_fx_spark")
    self._spark:Hide()
    self._winFrame = Layer(6)
    self._beam = Art(self._winFrame, "ARTWORK", "ar_fx_beam")
    self._beam:Hide()

    local border = CreateFrame("Frame", nil, canvas)
    border:SetSize(CFG.frame_w, CFG.frame_h)
    border:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    border:SetFrameLevel(pf:GetFrameLevel() + 40)
    Art(border, "ARTWORK", "ar_frame"):SetAllPoints(border)
    self._borderFrame = border

    self:_EnsureFxLayers()
    self:_EnsureKeyFrame()
end

function Renderer:CreateControls()
    if self.dropdown then return end

    local L  = ArcadiaNexus.GetLocaleTable("ARCADIAROWS")
    local UI = ArcadiaNexus.UI

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._diffAnchor = ddAnchor

    local options = {
        { key = "easy",   label = L["diff_easy"]   },
        { key = "normal", label = L["diff_normal"]  },
        { key = "hard",   label = L["diff_hard"]    },
    }

    self.dropdown = UI.CreateSimpleDropdown(
        ddAnchor,
        0, 0,
        CFG.dd_w,
        "",
        options,
        function() return Renderer.selectedDiff end,
        function(key)
            Renderer.selectedDiff = key
            if Renderer.state == "IDLE" then Renderer:_RefreshSides() end
        end
    )

    local ddGap = 10
    local pair = CreateFrame("Frame", nil, cf)
    pair:SetSize(CFG.dd_w * 2 + ddGap, CFG.btn_h)
    pair:SetPoint("CENTER", cf, "CENTER", bar.segX[3], bar.y.dropdownOfs)
    self._seg3Pair = pair

    local modeAnchor = CreateFrame("Frame", nil, pair)
    modeAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    modeAnchor:SetPoint("LEFT", pair, "LEFT", 0, 0)

    self.modeDropdown = UI.CreateSimpleDropdown(
        modeAnchor,
        0, 0,
        CFG.dd_w,
        "",
        {
            { key = "play",   label = L["mode_play"]   or "Partie" },
            { key = "puzzle", label = L["mode_puzzle"] or "Stellung" },
        },
        function() return Renderer.selectedMode or "play" end,
        function(key)
            Renderer.selectedMode = key
            Renderer:_RefreshSeg3()
            if Renderer.state == "IDLE" then Renderer:_RefreshSides() end
        end
    )

    self._modeAnchor = modeAnchor

    local startAnchor = CreateFrame("Frame", nil, pair)
    startAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    startAnchor:SetPoint("RIGHT", pair, "RIGHT", 0, 0)
    self._startAnchor = startAnchor

    self.startDropdown = UI.CreateSimpleDropdown(
        startAnchor,
        0, 0,
        CFG.dd_w,
        "",
        {
            { key = "you",    label = L["start_you"]    or "Du zuerst" },
            { key = "ai",     label = L["start_ai"]     or "KI zuerst" },
            { key = "random", label = L["start_random"] or "Zufall" },
        },
        function() return Renderer.selectedStarter end,
        function(key) Renderer.selectedStarter = key end
    )

    local tools = CreateFrame("Frame", nil, cf)
    tools:SetSize(CFG.dd_w * 2 + ddGap, CFG.btn_h)
    tools:SetPoint("CENTER", cf, "CENTER", bar.segX[3], bar.y.dropdownOfs)
    self._puzzleTools = tools

    local hintBtn = UI.CreateArcadiaButton(tools, L["btn_hint"] or "Tipp", CFG.dd_w, CFG.btn_h)
    hintBtn:SetPoint("LEFT", tools, "LEFT", 0, 0)
    hintBtn:SetScript("OnClick", function()
        if Renderer._hintOn then
            Renderer._hintOn = false
            Renderer._hintCol = nil
        else
            local E = ArcadiaNexus.AR_Engine
            local board = E and E.GetBoardState and E:GetBoardState()
            Renderer._hintCol = Renderer:_ResolveHintCol(board)
            Renderer._hintOn = Renderer._hintCol ~= nil
        end
        Renderer:RefreshChrome()
    end)
    self._hintBtn = hintBtn

    local skipBtn = UI.CreateArcadiaButton(tools, L["btn_skip"] or "Weiter", CFG.dd_w, CFG.btn_h)
    skipBtn:SetPoint("RIGHT", tools, "RIGHT", 0, 0)
    skipBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.AR_Engine
        if not E or not E.SkipPuzzle then return end
        if Renderer.playfield and ArcadiaNexus.UI then
            ArcadiaNexus.UI.HideResultDialog(Renderer.playfield)
        end
        Renderer._resultShown = false
        E:SkipPuzzle()
    end)
    self._skipBtn = skipBtn
    tools:Hide()

    local btn = UI.CreateArcadiaButton(cf, L["btn_start"], 144, 32)
    btn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    btn:SetScript("OnClick", function()
        local E = ArcadiaNexus.AR_Engine
        if not E then return end
        if Renderer.state == "PLAYING" and E.mode and E.mode ~= "hotseat" then
            local Shell = ArcadiaNexus.MatchShell
            if Shell and Shell.ShowEndRoundConfirm then
                Shell.ShowEndRoundConfirm(function()
                    ArcadiaNexus.UI.HideResultDialog(Renderer.playfield)
                    E:StopGame()
                end, Renderer.playfield)
                return
            end
        end
        if Renderer.state == "PLAYING" or Renderer.state == "LOBBY" or Renderer.state == "FINISHED" or Renderer.state == "GAMEOVER" then
            E:StopGame()
        else
            E:StartGame({
                cols         = CFG.board_cols,
                rows         = CFG.board_rows,
                aiDifficulty = Renderer.selectedDiff,
                firstPlayer  = Renderer.selectedStarter or "you",
                playMode     = Renderer.selectedMode or "play",
                mode         = "hotseat",
            })
        end
    end)
    self.startBtn = btn

    self:UpdateStartButton()
    self:_RefreshSeg3()
end

function Renderer:_ResolveHintCol(board)
    if not board or board.playMode ~= "puzzle" or board.gameOver then
        return nil
    end
    local you = board.localSeat or 1
    local Logic = ArcadiaNexus.AR_Logic
    if Logic and Logic.GetImmediateWinSlots then
        local slots = Logic:GetImmediateWinSlots(board, you)
        if slots and slots[1] then
            return slots[1].col
        end
    end
    local AI = ArcadiaNexus.AR_AI
    if AI and AI.GetBestMove then
        local col = AI:GetBestMove(board, you, "hard", false)
        if col then return col end
    end
    return board.keyCol
end

--- Was gilt: gegen die KI die laufende Partie (bis zum Beenden), sonst die Auswahl der Leiste.
function Renderer:_Setup()
    local E = ArcadiaNexus.AR_Engine
    local cfg = self.state ~= "IDLE" and E.mode == "hotseat" and E.activeConfig
    if cfg then
        return { diff = cfg.puzzleDiff or cfg.aiDifficulty, mode = cfg.playMode or "play", starter = cfg.firstPlayer or "you" }
    end
    return { diff = self.selectedDiff, mode = self.selectedMode or "play", starter = self.selectedStarter or "you" }
end

function Renderer:_RefreshSeg3()
    local E = ArcadiaNexus.AR_Engine
    local mp = E and E.mode and E.mode ~= "hotseat"
    local puzzle = self:_Setup().mode == "puzzle"
    local playing = self.state == "PLAYING" or self.state == "GAMEOVER"
    for _, dd in ipairs({ self.dropdown, self.modeDropdown, self.startDropdown }) do dd:SetEnabled(not playing) end
    if mp then
        if self._seg3Pair then self._seg3Pair:Hide() end
        if self._puzzleTools then self._puzzleTools:Hide() end
        return
    end
    if playing and puzzle then
        if self._seg3Pair then self._seg3Pair:Hide() end
        if self._puzzleTools then self._puzzleTools:Show() end
        return
    end
    if self._puzzleTools then self._puzzleTools:Hide() end
    if not self._seg3Pair then return end
    self._seg3Pair:Show()
    if puzzle then
        self._seg3Pair:SetSize(CFG.dd_w, CFG.btn_h)
        if self._startAnchor then self._startAnchor:Hide() end
        if self._modeAnchor then
            self._modeAnchor:ClearAllPoints()
            self._modeAnchor:SetPoint("CENTER", self._seg3Pair, "CENTER", 0, 0)
        end
    else
        self._seg3Pair:SetSize(CFG.dd_w * 2 + 10, CFG.btn_h)
        if self._startAnchor then self._startAnchor:Show() end
        if self._modeAnchor then
            self._modeAnchor:ClearAllPoints()
            self._modeAnchor:SetPoint("LEFT", self._seg3Pair, "LEFT", 0, 0)
        end
        if self._startAnchor then
            self._startAnchor:ClearAllPoints()
            self._startAnchor:SetPoint("RIGHT", self._seg3Pair, "RIGHT", 0, 0)
        end
    end
end

function Renderer:UpdateStartButton()
    if not self.startBtn then return end
    local L = ArcadiaNexus.GetLocaleTable("ARCADIAROWS")
    if self.state == "PLAYING" then
        self.startBtn:SetLabel(L["btn_exit"] or "Beenden")
        self:_SetKeyboard(true)
    elseif self.state == "GAMEOVER" then              -- Der Knopf beendet, neu gestartet wird im Dialog (N-062)
        self.startBtn:SetLabel(L["btn_exit"] or "Beenden")
        self:_SetKeyboard(false)
    else
        self.startBtn:SetLabel(L["btn_start"] or "Spiel Starten")
        self:_SetKeyboard(false)
    end
end

function Renderer:_StopDrop()
    self._animating = false
    self._hidingPopCol = nil
    local loop = DropLoop()
    if loop then loop:Stop() end
    if self._flyer then self._flyer:Hide() end
    if self._popFlyerPool then self._popFlyerPool:ReleaseAll() end
    ArcadiaNexus.GameLoop.StopAnimation(self._sparkFrame)
    self._spark:Hide()
end

--- Funken an der Unterkante des Fensters; der Ursprung liegt im Bild bei (128, 200) von 256.
function Renderer:_PlaySpark(col, row)
    local spark, elapsed = self._spark, 0
    local x, y = (col - 0.5) * CFG.cell, (row - 0.5) * CFG.cell + 28
    ArcadiaNexus.GameLoop.Animate(self._sparkFrame, function(dt)
        elapsed = elapsed + dt
        local p = math.min(1, elapsed / CFG.spark_time)
        local s = CFG.spark * (0.6 + 0.5 * p)
        spark:SetSize(s, s)
        spark:SetPoint("CENTER", self._plate, "TOPLEFT", x, -(y - s * 72 / 256))
        spark:SetAlpha(1 - p * p)
        spark:SetShown(p < 1)
        return p < 1
    end)
end

function Renderer:EnterIdleState()
    self:_SetKeyboard(false)
    self:_StopDrop()
    self.state = "IDLE"
    self._hoverCol = nil
    self._popShift = false
    self._seenMoveKey = ""
    self._hidingMoveKey = ""
    self._resultShown = false
    self.lastResult = nil
    self:ClearBoard()
    self:ClearWinningLine()
    if self._ghost then self._ghost:Hide() end
    self._plate:Hide()
    self:_HideColNumbers()
    self:_ClearHud()
    self:_RefreshSides()
    if self.playfield and ArcadiaNexus.UI then
        ArcadiaNexus.UI.HideResultDialog(self.playfield)
    end
    if self._logoTex  then self._logoTex:Show() end
    if self._diffAnchor then self._diffAnchor:Show() end
    self:UpdateStartButton()
    self:_RefreshSeg3()
end

function Renderer:Render()
    local E = ArcadiaNexus.AR_Engine
    if not E or E.mode == "hotseat" then return end
    local v = E:GetView()
    if not v then return end
    if v.state == "IDLE" or v.state == "ABORTED" then
        self:EnterIdleState()
        return
    end
    local L = ArcadiaNexus.GetLocaleTable("ARCADIAROWS")
    if self._diffAnchor then self._diffAnchor:Hide() end
    if self._seg3Pair then self._seg3Pair:Hide() end
    if self._puzzleTools then self._puzzleTools:Hide() end
    if self.startBtn then
        self.startBtn:SetLabel(L["btn_exit"] or "Beenden")
        self.startBtn:Show()
    end
    if v.state == "LOBBY" then
        self.state = "LOBBY"
        self:_SetKeyboard(false)
        self:_StopDrop()
        self:ClearBoard()
        self:ClearWinningLine()
        self._plate:Hide()
        self:_HideColNumbers()
        self:_ClearHud()
        self._side:Hide()
        if self.playfield and ArcadiaNexus.UI then
            ArcadiaNexus.UI.HideResultDialog(self.playfield)
        end
        if self._logoTex then self._logoTex:Show() end
        return
    end
    if v.state == "PLAYING" or v.state == "FINISHED" then
        local board = E:GetBoardState()
        if not board then return end
        if self._logoTex then self._logoTex:Hide() end
        self:_SetKeyboard(v.state == "PLAYING")
        if self.state ~= "PLAYING" and self.state ~= "GAMEOVER" and self.state ~= "FINISHED" then
            self.state = "PLAYING"
            self._resultShown = false
            self:RenderBoard(board)
        else
            self:OnBoardUpdated()
        end
        if v.state == "FINISHED" then
            self.state = "FINISHED"
        end
    end
end

function Renderer:_EnsureBoardPools()
    if not self._cellPool then self._cellPool = CreateCellPool() end
    if not self._colHitPool then self._colHitPool = CreateColHitPool() end
    if not self._popFlyerPool then self._popFlyerPool = CreatePopFlyerPool() end
end

function Renderer:ClearBoard()
    if self._cellPool then self._cellPool:ReleaseAll() end
    if self._colHitPool then self._colHitPool:ReleaseAll() end
    if self._popFlyerPool then self._popFlyerPool:ReleaseAll() end
    self.cellButtons = {}
    self.colHitFrames = {}
    self:_HideColNumbers()
end

function Renderer:_GridOrigin()
    return CFG.grid_x, CFG.grid_y, CFG.cell, CFG.cell
end

function Renderer:_HideColNumbers()
    if not self._colNumFs then return end
    self._flap:Hide()
    for i = 1, #self._colNumFs do
        if self._colNumFs[i] then self._colNumFs[i]:Hide() end
    end
end

--- Offene Klappe unter der Spalte, aus der eine Münze fällt oder fallen würde. Sie ersetzt dort die Zahl.
function Renderer:_SetFlap(col)
    self._flap:SetShown(col ~= nil)
    if col then
        self._flap:SetPoint("CENTER", self.playfield, "TOPLEFT", CFG.grid_x + (col - 0.5) * CFG.cell, -CFG.num_y)
    end
    for i, fs in ipairs(self._colNumFs) do fs:SetShown(i ~= col) end
end

function Renderer:_LayoutColNumbers(board)
    local pf = self.playfield
    if not pf or not board then return end
    if not self._colNumFrame then
        local nf = CreateFrame("Frame", nil, pf)
        nf:EnableMouse(false)
        self._colNumFrame = nf
        self._colNumFs = {}
        self._flap = Art(nf, "ARTWORK", "ar_flap")
        self._flap:SetSize(CFG.flap_w, CFG.flap_h)
        self._flap:Hide()
    end
    local nf = self._colNumFrame
    nf:SetParent(pf)
    nf:SetAllPoints(pf)
    nf:SetFrameLevel(pf:GetFrameLevel() + 5)
    nf:Show()

    local offX, _, cellW = self:_GridOrigin()
    for col = 1, board.cols do
        local fs = self._colNumFs[col]
        if not fs then
            fs = nf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            self._colNumFs[col] = fs
        end
        fs:ClearAllPoints()
        fs:SetPoint("CENTER", pf, "TOPLEFT", offX + (col - 0.5) * cellW, -CFG.num_y)
        fs:SetText(tostring(col))
        fs:SetTextColor(0.82, 0.76, 0.58, 0.95)
        fs:Show()
    end
    for i = board.cols + 1, #self._colNumFs do
        if self._colNumFs[i] then self._colNumFs[i]:Hide() end
    end
end

function Renderer:RenderBoard(board)
    self:_StopDrop()
    self:ClearBoard()
    self:ClearWinningLine()
    if self.playfield and ArcadiaNexus.UI then
        ArcadiaNexus.UI.HideResultDialog(self.playfield)
    end
    if not board then return end

    local offX, offY, cellW, cellH = self:_GridOrigin()
    self:_EnsureBoardPools()
    self:_EnsureFxLayers()

    for row = 1, board.rows do
        self.cellButtons[row] = {}
        for col = 1, board.cols do
            local f = self._cellPool:Acquire({})
            f:SetParent(self._shaft)
            f:SetSize(cellW, cellH)
            f:SetPoint("TOPLEFT", self.playfield, "TOPLEFT", offX + (col - 1) * cellW, -(offY + (row - 1) * cellH))
            f:SetFrameLevel(self._shaft:GetFrameLevel() + 1)
            f:Show()

            self.cellButtons[row][col] = f
        end
    end

    for col = 1, board.cols do
        local hit = self._colHitPool:Acquire({})
        hit:SetParent(self.playfield)
        hit:SetSize(cellW, board.rows * cellH)
        hit:SetPoint("TOPLEFT", self.playfield, "TOPLEFT",
            offX + (col - 1) * cellW,
            -offY)
        hit._col = col
        hit:SetScript("OnClick", function(_, button)
            if Renderer._animating then return end
            local E = ArcadiaNexus.AR_Engine
            if not E then return end
            if button == "RightButton" then
                if E.HandlePlayerPopOut then E:HandlePlayerPopOut(hit._col) end
            else
                E:HandlePlayerMove(hit._col)
            end
        end)
        hit:SetScript("OnEnter", function()
            if Renderer._suppressHover then return end
            Renderer._hoverCol = hit._col
            Renderer:RefreshHover()
        end)
        hit:SetScript("OnLeave", function()
            if Renderer._suppressHover then return end
            if Renderer._hoverCol == hit._col then Renderer._hoverCol = nil end
            Renderer:RefreshHover()
        end)
        hit:Enable()
        hit:SetFrameLevel(self.playfield:GetFrameLevel() + 55)
        hit:Show()

        self.colHitFrames[col] = hit
    end

    self._plate:Show()
    self:_LayoutColNumbers(board)
    self._seenMoveKey = MoveKey(board.lastMove, board)
    self._hidingMoveKey = ""
    self._hidingPopCol = nil
    self:PaintDiscs(board)
    self:RefreshChrome()
    self:_UpdateHud(board)

    if board.gameOver then
        if board.winningLine then
            self.lastResult = board.result
            self:HighlightWinningLine(board.winningLine)
        end
        local E = ArcadiaNexus.AR_Engine
        if E and E.OnDropSettled then E:OnDropSettled() end
    end
end

function Renderer:PaintDiscs(board)
    local symbols = ResolveSymbols(board)
    local hideKey = self._hidingMoveKey
    for row = 1, board.rows do
        for col = 1, board.cols do
            local btn   = self.cellButtons[row] and self.cellButtons[row][col]
            local value = board.cells[row][col]
            if btn then
                local key = tostring(col) .. ":" .. tostring(row)
                if hideKey ~= "" and key == hideKey then
                    ApplySymbol(btn, nil)
                elseif self._hidingPopCol and col == self._hidingPopCol then
                    ApplySymbol(btn, nil)
                elseif value == 1 then
                    ApplySymbol(btn, symbols.player1)
                elseif value == 2 then
                    ApplySymbol(btn, symbols.player2)
                else
                    ApplySymbol(btn, nil)
                end
            end
        end
    end
end

function Renderer:RefreshHover()
    local E = ArcadiaNexus.AR_Engine
    local board = E and E.GetBoardState and E:GetBoardState()
    if not board then return end
    self:_PaintThreats(board)
    self:_UpdateGhost(board)
end

function Renderer:RefreshChrome()
    if self._chromeBusy then return end
    self._chromeBusy = true
    local E = ArcadiaNexus.AR_Engine
    local board = E and E.GetBoardState and E:GetBoardState()
    if not board then
        self._chromeBusy = false
        return
    end
    self:_UpdateHits(board)
    self:_SyncHoverFromMouse()
    self:_PaintThreats(board)
    self:_UpdateGhost(board)
    self:_UpdateHud(board)
    self._chromeBusy = false
end

function Renderer:_PaintThreats(board)
    local Logic = ArcadiaNexus.AR_Logic
    local you = board.localSeat or 1
    local opp = (you == 1) and 2 or 1
    local yourWins, oppWins = {}, {}
    if not board.gameOver then
        local yw = Logic:GetImmediateWinSlots(board, you)
        local ow = Logic:GetImmediateWinSlots(board, opp)
        for i = 1, #yw do
            yourWins[yw[i].col .. ":" .. yw[i].row] = true
        end
        for i = 1, #ow do
            oppWins[ow[i].col .. ":" .. ow[i].row] = true
        end
    end
    local yourPops, oppPops = {}, {}
    if board.popOut and not board.gameOver then
        local yp = Logic:GetImmediatePopSlots(board, you)
        local op = Logic:GetImmediatePopSlots(board, opp)
        for i = 1, #yp do yourPops[yp[i].col] = true end
        for i = 1, #op do oppPops[op[i].col] = true end
    end

    local popPrev = PopPreviewCol(board)
    local lm = board.lastMove
    local lastKey = nil
    if lm and lm.col and lm.row and not lm.pop then
        lastKey = lm.col .. ":" .. lm.row
    end
    local hintLand = nil
    local hintCol = Renderer._hintOn and Renderer._hintCol or nil
    if hintCol and Logic then
        hintLand = Logic.GetLowestRow and Logic:GetLowestRow(board, hintCol)
    end

    -- Am Ende zählt nur noch die Gewinnreihe, die übrigen Münzen dunkeln ab, sobald die letzte liegt
    local settled = board.gameOver and not self._animating
    local winCells = {}
    for _, cell in ipairs(board.winningLine or {}) do winCells[cell.col .. ":" .. cell.row] = true end

    local pulse = nil
    for row = 1, board.rows do
        for col = 1, board.cols do
            local btn = self.cellButtons[row] and self.cellButtons[row][col]
            if btn then
                local key = col .. ":" .. row
                local empty = board.cells[row][col] == 0
                local bottom = row == board.rows
                local kind, alpha = nil, 1
                if board.gameOver then
                    kind = self._lit[key]
                    if settled and not winCells[key] then alpha = 0.55 end
                elseif hintLand and col == hintCol and row == hintLand then
                    kind = "hint"
                elseif empty and oppWins[key] then
                    kind = "warn"
                elseif empty and yourWins[key] then
                    kind = "own"
                elseif popPrev and col == popPrev and bottom and not empty then
                    kind, alpha = "pop", 0.38
                elseif popPrev and col == popPrev and not empty then
                    kind = "slide"
                elseif key == lastKey then
                    if btn.disc:IsShown() then kind, pulse = "last", self._marks[row][col] end
                elseif lm and lm.pop and lm.col == col and not empty and not self._animating then
                    kind = "last"
                elseif bottom and not empty and oppPops[col] then
                    kind = "warn"
                elseif bottom and not empty and yourPops[col] then
                    kind = "own"
                elseif empty and self._hoverCol == col then
                    kind = "hover"
                end
                SetMark(row, col, kind)
                btn.disc:SetAlpha(alpha)
            end
        end
    end
    self:_SetFlap(popPrev or self._hidingPopCol)
    self:_SetPulse(pulse)
end

--- Der Schein um die zuletzt geworfene Münze atmet.
function Renderer:_SetPulse(tex)
    if self._pulseTex == tex then return end
    self._pulseTex = tex
    if not tex then
        ArcadiaNexus.GameLoop.StopAnimation(self._markFrame)
        return
    end
    local elapsed = 0
    ArcadiaNexus.GameLoop.Animate(self._markFrame, function(dt)
        elapsed = elapsed + dt
        tex:SetAlpha(0.70 + 0.30 * math.cos(elapsed * 4))
        return true
    end)
end

function Renderer:_UpdateGhost(board)
    local g = self._ghost
    if not g then return end
    local col = self._hoverCol
    if Renderer._hintOn and Renderer._hintCol then
        col = Renderer._hintCol
    end
    local E = ArcadiaNexus.AR_Engine
    local myTurn = board and not board.gameOver and board.turn == (board.localSeat or 1)
    if self._animating or not col or not myTurn or not board then
        g:Hide()
        return
    end
    if PopPreviewCol(board) then
        g:Hide()
        return
    end
    local Logic = ArcadiaNexus.AR_Logic
    local row = Logic and Logic.GetLowestRow and Logic:GetLowestRow(board, col)
    if not row then
        g:Hide()
        return
    end
    local offX, offY, cellW, cellH = self:_GridOrigin()
    local stone = CFG.coin
    local x, y = ChipTopLeft(offX, offY, cellW, cellH, col, row, stone)
    g:ClearAllPoints()
    g:SetSize(stone, stone)
    g:SetPoint("TOPLEFT", self.playfield, "TOPLEFT", x, -y)
    local symbols = ResolveSymbols(board)
    local seat = board.localSeat or 1
    ApplySymbol(g, (seat == 2) and symbols.player2 or symbols.player1, 0.42)
    g:Show()
end

function Renderer:_UpdateHits(board)
    local E = ArcadiaNexus.AR_Engine
    local mp = E and E.mode and E.mode ~= "hotseat"
    local canPlay = board
        and not board.gameOver
        and not self._animating
        and not (E and E._busy)
        and (not mp or board.turn == board.localSeat)
    self._suppressHover = true
    for col = 1, #self.colHitFrames do
        local hit = self.colHitFrames[col]
        if hit then
            if canPlay then
                hit:Enable()
            else
                hit:Disable()
            end
        end
    end
    self._suppressHover = false
end

function Renderer:OnBoardUpdated()
    local E = ArcadiaNexus.AR_Engine
    local board = E and E.GetBoardState and E:GetBoardState()
    if not board then return end
    if not self.cellButtons[1] then
        self:RenderBoard(board)
        return
    end
    local key = MoveKey(board.lastMove, board)
    if key ~= "" and key ~= self._seenMoveKey then
        self._hintOn = false
        self._hintCol = nil
        self:StartDrop(board)
        return
    end
    self:PaintDiscs(board)
    self:RefreshChrome()
end

function Renderer:StartPopSlide(board)
    local move = board.lastMove
    local E = ArcadiaNexus.AR_Engine
    local function settle()
        self._animating = false
        self._hidingPopCol = nil
        self._hidingMoveKey = ""
        self._seenMoveKey = MoveKey(move, board)
        local live = (E and E.GetBoardState and E:GetBoardState()) or board
        self:PaintDiscs(live)
        if self._popFlyerPool then self._popFlyerPool:ReleaseAll() end
        if E and E.OnDropSettled then E:OnDropSettled() end
        self:RefreshChrome()
    end

    self:_EnsureBoardPools()
    local loop = DropLoop()
    local pf = self.playfield
    if not loop or not pf or not self._popFlyerPool or not move or not move.col then
        settle()
        return
    end

    local col = move.col
    local symbols = ResolveSymbols(board)
    local actor = move.actor
    if not actor then
        if board.gameOver and board.result == "WIN" then
            actor = 1
        elseif board.gameOver and board.result == "LOSS" then
            actor = 2
        else
            actor = (board.turn == 1) and 2 or 1
        end
    end

    self:_StopDrop()
    self._animating = true
    self._hidingPopCol = col
    self._seenMoveKey = MoveKey(move, board)
    if self._ghost then self._ghost:Hide() end

    local offX, offY, cellW, cellH = self:_GridOrigin()
    local stone = CFG.coin
    local tracks = {}

    local function addTrack(fromRow, toRow, symbol, fadeOut)
        if not fromRow or not toRow then return end
        local fl = self._popFlyerPool:Acquire({})
        if not fl then return end
        fl:SetParent(self._shaft)
        fl:SetFrameLevel(self._shaft:GetFrameLevel() + 2)
        local x0, y0 = ChipTopLeft(offX, offY, cellW, cellH, col, fromRow, stone)
        local _, y1 = ChipTopLeft(offX, offY, cellW, cellH, col, toRow, stone)
        fl:ClearAllPoints()
        fl:SetSize(stone, stone)
        fl:SetPoint("TOPLEFT", pf, "TOPLEFT", x0, -y0)
        ApplySymbol(fl, symbol, 1)
        fl:Show()
        tracks[#tracks + 1] = { frame = fl, x = x0, y0 = y0, y1 = y1, fade = fadeOut and true or false }
    end

    local shifts = move.shifts
    if type(shifts) == "table" then
        for i = 1, #shifts do
            local s = shifts[i]
            if s and s.toRow and s.toRow <= board.rows then
                local v = s.player
                addTrack(s.fromRow, s.toRow, (v == 2) and symbols.player2 or symbols.player1)
            end
        end
    else
        for row = 2, board.rows do
            local v = board.cells[row][col]
            if v == 1 or v == 2 then
                addTrack(row - 1, row, (v == 2) and symbols.player2 or symbols.player1)
            end
        end
    end
    addTrack(board.rows, board.rows + 1, (actor == 2) and symbols.player2 or symbols.player1, true)

    self:PaintDiscs(board)
    self:RefreshChrome()
    PlayPopSound()

    local dur = CFG.pop_slide or 0.22
    local t = 0
    loop:Start(function(dt)
        t = t + dt
        local p = t / dur
        if p > 1 then p = 1 end
        p = p * p
        for i = 1, #tracks do
            local tr = tracks[i]
            local y = tr.y0 + (tr.y1 - tr.y0) * p
            tr.frame:ClearAllPoints()
            tr.frame:SetPoint("TOPLEFT", Renderer.playfield, "TOPLEFT", tr.x, -y)
            if tr.fade and tr.frame.disc then
                tr.frame.disc:SetAlpha(1 - p)
            end
        end
        if p >= 1 then
            loop:Stop()
            settle()
        end
    end, {
        stateCheck = function()
            return E and (E.state == "PLAYING" or E.state == "FINISHED")
        end,
    })
end

function Renderer:StartDrop(board)
    local move = board.lastMove
    local E = ArcadiaNexus.AR_Engine
    if InstantDrops() or not move then
        self._animating = false
        self._hidingMoveKey = ""
        self._hidingPopCol = nil
        self._seenMoveKey = MoveKey(move, board)
        self:PaintDiscs(board)
        if E and E.OnDropSettled then E:OnDropSettled() end
        self:RefreshChrome()
        return
    end
    if move.pop then
        self:StartPopSlide(board)
        return
    end
    local loop = DropLoop()
    local flyer = self._flyer
    if not loop or not flyer or not self.playfield then
        self._seenMoveKey = MoveKey(move, board)
        self._hidingMoveKey = ""
        self:PaintDiscs(board)
        local E = ArcadiaNexus.AR_Engine
        if E and E.OnDropSettled then E:OnDropSettled() end
        self:RefreshChrome()
        return
    end

    self:_StopDrop()
    self._animating = true
    self._hidingMoveKey = tostring(move.col) .. ":" .. tostring(move.row)
    self._seenMoveKey = MoveKey(move, board)
    if self._ghost then self._ghost:Hide() end

    local player = board.cells[move.row][move.col]
    local symbols = ResolveSymbols(board)
    ApplySymbol(flyer, (player == 2) and symbols.player2 or symbols.player1, 1)

    local offX, offY, cellW, cellH = self:_GridOrigin()
    local stone = CFG.coin
    local destX, destY = ChipTopLeft(offX, offY, cellW, cellH, move.col, move.row, stone)
    local startY = -stone
    flyer:ClearAllPoints()
    flyer:SetSize(stone, stone)
    flyer:SetPoint("TOPLEFT", self.playfield, "TOPLEFT", destX, -startY)
    flyer:Show()

    self:PaintDiscs(board)
    self:RefreshChrome()

    local fallDur = CFG.drop_base + CFG.drop_per_row * move.row
    local bounceDur = CFG.drop_bounce or 0.14
    local bouncePx = CFG.drop_bounce_px or 8
    local t = 0
    local impact = false
    local E = ArcadiaNexus.AR_Engine
    loop:Start(function(dt)
        t = t + dt
        local y
        if t < fallDur then
            local p = t / fallDur
            if p > 1 then p = 1 end
            p = p * p
            y = startY + (destY - startY) * p
        else
            if not impact then
                impact = true
                PlayDropSound()
                Renderer:_PlaySpark(move.col, move.row)
            end
            local b = (t - fallDur) / bounceDur
            if b > 1 then b = 1 end
            y = destY - math.sin(b * math.pi) * bouncePx
            if b >= 1 then
                loop:Stop()
                flyer:Hide()
                Renderer._animating = false
                Renderer._hidingMoveKey = ""
                Renderer:PaintDiscs(board)
                if E and E.OnDropSettled then E:OnDropSettled() end
                Renderer:RefreshChrome()
                return
            end
        end
        flyer:ClearAllPoints()
        flyer:SetPoint("TOPLEFT", Renderer.playfield, "TOPLEFT", destX, -y)
    end, {
        stateCheck = function()
            return E and (E.state == "PLAYING" or E.state == "FINISHED")
        end,
    })
end

function Renderer:ShowGameOver(result)
    if self._resultShown then return end
    self._resultShown = true
    self.state      = "GAMEOVER"
    self.lastResult = result
    self:_RefreshSides(ArcadiaNexus.AR_Engine:GetBoardState())
    local E      = ArcadiaNexus.AR_Engine
    local mp     = E and E.mode and E.mode ~= "hotseat"

    local L      = ArcadiaNexus.GetLocaleTable("ARCADIAROWS")
    local UI     = ArcadiaNexus.UI
    local parent = self.playfield
    if not parent then return end

    local dialogResult = (result == "WIN" or result == "LOSS") and result or "DRAW"
    local board = E and E.GetBoardState and E:GetBoardState()
    local puzzle = not mp and board and board.playMode == "puzzle"

    self._suppressHover = true
    for col = 1, #self.colHitFrames do
        local hit = self.colHitFrames[col]
        if hit then
            hit:Disable()
            hit:EnableMouse(false)
        end
    end
    self._suppressHover = false

    local lines = {}
    local seriesOver = false
    local seriesWin = false
    local titleKeys = {
        WIN  = { "result_win" },
        LOSS = { "result_loss" },
        DRAW = { "result_draw" },
    }
    if puzzle then
        lines[#lines + 1] = string.format(L["hud_win_in"] or "Gewinn in %d", (board and board.winIn) or 1)
        titleKeys = {
            WIN  = { "result_puzzle_win", "result_win" },
            LOSS = { "result_puzzle_loss", "result_loss" },
            DRAW = { "result_puzzle_loss", "result_draw" },
        }
    elseif not mp and E and E.GetSeries then
        local s = E:GetSeries()
        seriesOver = E:IsSeriesOver()
        seriesWin = (s.you or 0) > (s.opp or 0)
        if seriesOver then
            dialogResult = seriesWin and "WIN" or "LOSS"
            titleKeys = {
                WIN  = { "result_series_win" },
                LOSS = { "result_series_loss" },
                DRAW = { "result_series_loss" },
            }
            lines[#lines + 1] = L["result_series_bestof"] or "Best of 3"
            lines[#lines + 1] = string.format("%d : %d", s.you or 0, s.opp or 0)
        else
            lines[#lines + 1] = string.format(L["hud_series"] or "Serie %d : %d", s.you or 0, s.opp or 0)
        end
    end

    local setup = self:_Setup()
    local function RetryHotseat()
        Renderer._resultShown = false
        ArcadiaNexus.AR_Engine:StartGame({
            cols           = CFG.board_cols,
            rows           = CFG.board_rows,
            aiDifficulty   = setup.diff,
            firstPlayer    = setup.starter,
            playMode       = setup.mode,
            mode           = "hotseat",
            seriesContinue = (not puzzle) and (not seriesOver),
        })
    end

    local buttons
    if mp then
        buttons = {
            {
                label = (ArcadiaNexus.GetLocaleTable("UI") or {}).btn_new_game or L["btn_start"],
                onClick = function()
                    local Shell = ArcadiaNexus.MatchShell
                    if Shell and Shell.Rematch then Shell.Rematch("ARCADIAROWS") end
                end,
            },
            {
                label = (ArcadiaNexus.GetLocaleTable("UI") or {}).btn_exit or L["btn_exit"],
                onClick = function()
                    ArcadiaNexus.AR_Engine:StopGame()
                end,
            },
        }
    elseif puzzle then
        if result == "WIN" then
            buttons = {
                { label = L["btn_next_puzzle"] or "Nächste Stellung", onClick = RetryHotseat },
                { label = L["btn_exit"] or "Beenden", onClick = function() ArcadiaNexus.AR_Engine:StopGame() end },
            }
        else
            buttons = {
                { label = L["btn_retry_puzzle"] or "Nochmal", onClick = RetryHotseat },
                { label = L["btn_skip"] or "Überspringen", onClick = function()
                    Renderer._resultShown = false
                    ArcadiaNexus.UI.HideResultDialog(parent)
                    ArcadiaNexus.AR_Engine:SkipPuzzle()
                end },
                { label = L["btn_exit"] or "Beenden", onClick = function() ArcadiaNexus.AR_Engine:StopGame() end },
            }
        end
    end

    UI.ShowArcadeResult(parent, {
        gameId     = "ARCADIAROWS",
        difficulty = mp and "normal" or setup.diff,
        result     = dialogResult,
        lines      = #lines > 0 and lines or nil,
        titleKeys  = titleKeys,
        L = L,
        onRetry = function()
            if mp then
                local Shell = ArcadiaNexus.MatchShell
                if Shell and Shell.Rematch then Shell.Rematch("ARCADIAROWS") end
                return
            end
            RetryHotseat()
        end,
        onExit = function()
            ArcadiaNexus.AR_Engine:StopGame()
        end,
        buttons = buttons,
    })

    self:UpdateStartButton()
    self:_RefreshSeg3()
    PlayGameSound(result)
end

function Renderer:ClearWinningLine()
    self._winKey = nil
    self._lit = {}
    ArcadiaNexus.GameLoop.StopAnimation(self._winFrame)
    self._beam:Hide()
end

--- Die Münzen der Reihe leuchten nacheinander auf, dann zieht der Lichtstreif hindurch. Mehrfachaufrufe für
--- dieselbe Reihe starten nichts neu. Bei „Steine sofort setzen“ erscheint alles auf einmal.
function Renderer:HighlightWinningLine(line)
    if not line or #line < 2 then return end
    local first, last = line[1], line[#line]
    local key = first.col .. ":" .. first.row .. "-" .. last.col .. ":" .. last.row
    if self._winKey == key then return end
    self:ClearWinningLine()
    self._winKey = key

    local board = ArcadiaNexus.AR_Engine:GetBoardState()
    local kind = (board and board.result or self.lastResult) == "LOSS" and "LOSS" or "WIN"
    local color, beam = MARKS[kind], self._beam
    local cell = CFG.cell
    local dx, dy = (last.col - first.col) * cell, (first.row - last.row) * cell
    local length = math.sqrt(dx * dx + dy * dy) + cell * 0.75
    beam:SetPoint("CENTER", self._plate, "TOPLEFT",
        ((first.col + last.col) / 2 - 0.5) * cell, -((first.row + last.row) / 2 - 0.5) * cell)
    beam:SetRotation(math.atan2(dy, dx))
    beam:SetVertexColor(color[1], color[2], color[3])

    local step, grow = CFG.win_step, 0.25
    if InstantDrops() then step, grow = 0, 0.01 end
    local elapsed, lit = 0, 0
    local function Tick(dt)
        elapsed = elapsed + dt
        while lit < #line and elapsed >= lit * step do
            lit = lit + 1
            local pos = line[lit]
            self._lit[pos.col .. ":" .. pos.row] = kind
            SetMark(pos.row, pos.col, kind)
        end
        local since = elapsed - #line * step
        if since >= 0 then
            local p = math.min(1, since / grow)
            beam:SetSize(length * (0.3 + 0.7 * p), CFG.beam_h)
            beam:SetAlpha(p * (0.85 + 0.15 * math.cos(since * 4)))
            beam:Show()
        end
        return true
    end
    Tick(0)
    ArcadiaNexus.GameLoop.Animate(self._winFrame, Tick)
end

ArcadiaNexus.RegisterGame({ save = { slots = 0 },
    id        = "ARCADIAROWS",
    label     = "Arcadia Rows",
    renderer  = "AR_Renderer",
    engine    = "AR_Engine",
    container = "_arContainer",
    category  = "DENKSPIELE",
    matchSeats = 2,
    matchProto = ArcadiaNexus.AR_Logic.GAME_PROTO,
    logo      = LOGO,
    xp        = 10,
})

--[[
    ArcadiaNexus
    Games/Chess/Renderer.lua
    Kriegstisch in der Kartenstube (docs/GDD/AzerothGambit/01_GDD.md)

    Aufbau von hinten nach vorn: Kartenstube (che_room), Felder und Markierungen, Feldknöpfe, Figuren, Effekte, Feldherr,
    Rahmen, Kopfzeile. Speichermenü und Dialoge liegen darüber.

    Die Engine meldet nur den neuen Stand. Der Renderer merkt sich das zuletzt gezeigte Brett (_shown) und bewegt nur, wenn
    genau der letzte Zug (state.lastMove) den Unterschied erklärt. Alles andere zeichnet er sofort: Start, Fortsetzen, erster
    Blick auf ein Match, Revanche.

    Sitz 2 im Mehrspieler sieht das Brett gedreht: Zellen stehen in Bildschirmlage, _Turned rechnet in beide Richtungen um.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.Chess_Renderer = {}
local R = ArcadiaNexus.Chess_Renderer

local Animate, StopAnimation = ArcadiaNexus.GameLoop.Animate, ArcadiaNexus.GameLoop.StopAnimation
local _dialogGuard = ArcadiaNexus.TimerGuard.New()

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x      = 20,
    field_y      = 36,
    field_w      = 560,
    field_h      = 436,
    board_x      = 18,           -- linke obere Ecke des ersten Felds
    board_y      = 20,
    cell         = 66,
    piece        = 60,
    label_x      = 9,            -- Koordinaten auf dem Brettrand: Mitte der Zahlen und der Buchstaben
    label_y      = 426,
    label_font   = 12,
    sign_x       = 496,          -- Schild „Zug“: Mitte
    sign_y       = 30,
    sign_w       = 116,
    sign_h       = 40,
    taken_x      = 436,          -- geschlagene Figuren auf der Leinenkarte
    taken        = 24,
    taken_step   = 19,
    taken_row    = 23,
    taken_cols   = 6,
    taken_max    = 12,
    taken_mine   = 63,           -- vom Spieler geschlagen
    taken_lost   = 116,          -- vom Gegner geschlagen
    general_x    = 494,          -- Feldherr: Mitte und Unterkante des Bilds
    general_y    = 335,
    general      = 130,
    breath       = 0.02,
    breath_time  = 3.2,
    nod          = 0.04,         -- Schach: Der Feldherr richtet sich kurz auf
    nod_time     = 0.35,
    last_alpha   = 0.6,
    pulse_time   = 1.4,
    lift         = 2,            -- Maus über einer eigenen Figur
    move_time    = 0.18,
    ai_time      = 0.25,
    hop          = 14,           -- Bogen des Springers
    fall_time    = 0.15,
    dust_time    = 0.25,
    promote_time = 0.45,
    topple_time  = 0.4,
    topple_turn  = 1.4,
    dialog_rest  = 0.35,         -- so lange bleibt das Schlussbild stehen, bevor der Dialog kommt
    head_y       = 235,          -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo         = 360,
    frame_w      = 620,
    frame_h      = 514,
    dd_w         = 120,
    btn_w        = 144,
    btn_h        = 32,
}

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Chess\\assets\\"
local LOGO  = ASSET .. "che_logo"
local FONT  = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local ART = {
    white = { KING = "che_king_w", QUEEN = "che_queen_w", ROOK = "che_rook_w", KNIGHT = "che_knight_w", PAWN = "che_pawn_w" },
    black = { KING = "che_king_b", QUEEN = "che_queen_b", ROOK = "che_rook_b", KNIGHT = "che_knight_b", PAWN = "che_pawn_b" },
}
local NAME_KEYS  = { KING = "piece_king", QUEEN = "piece_queen", ROOK = "piece_rook", KNIGHT = "piece_knight", PAWN = "piece_pawn" }
local NAME_COLOR = { white = "|cfff4e6c8", black = "|cffd9a468" }
local MOODS      = { WIN = "happy", LOSS = "shock", DRAW = "think" }

R.frame          = nil
R._canvas        = nil
R._controlsFrame = nil
R._fieldFrame    = nil
R._borderFrame   = nil
R._logoTex       = nil
R._startBtn      = nil
R.state          = "IDLE"
R.selectedDiff   = "easy"
R.cells          = {}            -- [Zeile][Spalte] in Bildschirmlage
R.boardHolder    = nil
R._fx            = {}            -- laufende Bewegungen
R._shown         = nil           -- { pack =, board =, turned = } zuletzt gezeigtes Brett

local function Text() return ArcadiaNexus.GetLocaleTable("CHESS") end

local function SetArt(tex, name) tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

local function IsMatch()
    local E = ArcadiaNexus.Chess_Engine
    return E.mode ~= nil and E.mode ~= "hotseat"
end

local function MyColor(state) return state.localSeat == 2 and "black" or "white" end

--- Zugnummer wie im Schach. Gegen die KI zählt moveCount die Züge des Spielers, im Match jeden Halbzug.
local function MoveNumber(moveCount, turn, over, match)
    if match then return math.floor((over and math.max(0, moveCount - 1) or moveCount) / 2) + 1 end
    return math.max(1, (turn == "white" and not over) and moveCount + 1 or moveCount)
end

--- Farbe des Königs, der gefallen ist (Matt oder Aufgabe).
local function LoserOf(state)
    if state.phase ~= "CHECKMATE" and state.phase ~= "RESIGNED" then return nil end
    return state.result == "white_wins" and "black" or "white"
end

local function ResultOf(state)
    if state.localResult then return state.localResult end
    return state.result == "white_wins" and "WIN" or state.result == "black_wins" and "LOSS" or "DRAW"
end

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    local S = ArcadiaNexus.Chess_Settings
    self.selectedDiff = (S and S:Get("difficulty")) or "easy"

    self:_CreateMainFrame()
    self:_CreateFieldFrame()
    self:_CreateBoard()
    self:_CreateTaken()
    self:_CreateGeneral()
    self:_CreateBorderFrame()
    self:_CreateControls()
    self:EnterIdleState()

    local Engine = ArcadiaNexus.Engine
    Engine:On("CHE_GAME_STARTED",     function(s) R:OnGameStarted(s) end)
    Engine:On("CHE_PIECE_SELECTED",   function(s) R:_Show(s) end)
    Engine:On("CHE_PIECE_DESELECTED", function(s) R:_Show(s) end)
    Engine:On("CHE_MOVE_MADE",        function(s) R:_Show(s, CFG.move_time) end)
    Engine:On("CHE_AI_MOVE",          function(s) R:_Show(s, CFG.ai_time) end)
    Engine:On("CHE_GAME_OVER",        function(s) R:OnGameOver(s) end)
    Engine:On("CHE_GAME_STOPPED",     function() R:EnterIdleState() end)
end

function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_CHE_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    _G.ArcadiaNexus._cheContainer = f

    f:SetScript("OnHide", function()
        if ArcadiaNexus.MatchShell and ArcadiaNexus.MatchShell._reparenting then return end
        R:_OnHidden()
        ArcadiaNexus.GameSession:HandleRendererHide("CHESS", ArcadiaNexus.Chess_Engine, function(eng)
            if eng.mode ~= "hotseat" and (eng.state == "PLAYING" or eng.state == "LOBBY" or eng.state == "FINISHED") then
                eng:HideView()
            elseif eng.state ~= "IDLE" or eng.activeGame then
                -- Partie gegen die KI bleibt als Spielstand erhalten (Roadmap 1.25, Schritt 5).
                eng:SaveAndPause()
            end
        end)
    end)
end

--- Ein Match läuft verborgen weiter: Sein wartender Ergebnisdialog erscheint darum jetzt und steht beim Zurückkommen da.
function R:_OnHidden()
    local waiting = self._waiting
    self:_StopEffects()
    if waiting and IsMatch() then self:_ShowResult(waiting) end
end

-- ============================================================
-- KARTENSTUBE, LOGO, RAHMEN
-- ============================================================
function R:_CreateFieldFrame()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    -- Vorab laden: Alle wechselnden Bilder liegen einmal verdeckt hinter der deckenden Kartenstube.
    local function Preload(name)
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    for _, army in pairs(ART) do
        for _, name in pairs(army) do Preload(name) end
    end
    for _, mood in pairs(MOODS) do Preload("che_general_" .. mood) end
    for _, name in ipairs({ "select", "move", "capture" }) do Preload("che_mark_" .. name) end
    Art(field, "BACKGROUND", "che_room", 0):SetAllPoints(field)

    local middle = CFG.cell * 3
    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.board_x + middle - CFG.field_w / 2,
        y = CFG.field_h / 2 - CFG.board_y - middle,
    })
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
    Art(bf, "ARTWORK", "che_frame"):SetAllPoints(bf)

    self._headFS = bf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w)
end

-- ============================================================
-- BRETT
-- ============================================================
--- Brettlage ↔ Bildschirmlage: für Sitz 2 um 180° gedreht, sonst gleich.
function R:_Turned(r, c)
    if self._isTurned then return 7 - r, 7 - c end
    return r, c
end

function R:_CellAt(r, c)
    r, c = self:_Turned(r, c)
    return self.cells[r][c]
end

function R:_CreateBoard()
    if self.boardHolder then return end
    local field = self._fieldFrame
    local base = field:GetFrameLevel()
    local function Layer(level, parent)
        local f = CreateFrame("Frame", nil, parent)
        f:SetAllPoints(field)
        f:SetFrameLevel(base + level)
        return f
    end
    local board = Layer(1, field)
    self.boardHolder = board
    self._pieceFrame = Layer(3, board)
    self._fxFrame = Layer(4, board)

    local function Label()
        local fs = board:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetFont(FONT, CFG.label_font, "")
        fs:SetTextColor(0.910, 0.788, 0.541)
        return fs
    end
    self._rowLabels, self._colLabels = {}, {}
    for i = 1, 6 do
        local middle = (i - 0.5) * CFG.cell
        self._rowLabels[i] = Label()
        self._rowLabels[i]:SetPoint("CENTER", field, "TOPLEFT", CFG.label_x, -(CFG.board_y + middle))
        self._colLabels[i] = Label()
        self._colLabels[i]:SetPoint("CENTER", field, "TOPLEFT", CFG.board_x + middle, -CFG.label_y)
    end

    for r = 1, 6 do
        self.cells[r] = {}
        for c = 1, 6 do self.cells[r][c] = self:_CreateCell(board, base + 2, r, c) end
    end

    local function Mark(name, sub, alpha)
        local tex = Art(board, "BORDER", name, sub)
        tex:SetSize(CFG.cell, CFG.cell)
        tex:SetBlendMode("ADD")
        tex:SetAlpha(alpha)
        tex:Hide()
        return tex
    end
    self._lastMarks = { Mark("che_mark_last", 0, CFG.last_alpha), Mark("che_mark_last", 0, CFG.last_alpha) }
    self._checkMark = Mark("che_mark_check", 1, 1)

    -- Bewegte Bilder: gleitende Figur, fallende Figur, Staub, Schein der Umwandlung
    local function Moving(layer, name, size)
        local tex = Art(self._fxFrame, layer, name)
        tex:SetSize(size, size)
        tex:Hide()
        return tex
    end
    self._fallen  = Moving("BORDER", nil, CFG.piece)
    self._dust    = Moving("ARTWORK", "che_fx_dust", CFG.cell)
    self._mover   = Moving("ARTWORK", nil, CFG.piece)
    self._promote = Moving("OVERLAY", "che_fx_promote", CFG.cell)
    self._promote:SetBlendMode("ADD")
end

function R:_CreateCell(board, level, r, c)
    local cd = { r = r, c = c, x = CFG.board_x + (c - 0.5) * CFG.cell, y = -(CFG.board_y + (r - 0.5) * CFG.cell) }
    -- Feldvariante fest je Feld, damit beim Neuzeichnen nichts springt
    local variant = math.floor(((r - 1) * 5 + (c - 1) * 3 + (r - 1) * (c - 1)) / 2) % 2 + 1
    local tile = Art(board, "BACKGROUND", ((r + c) % 2 == 0 and "che_tile_light_" or "che_tile_dark_") .. variant)
    tile:SetSize(CFG.cell, CFG.cell)
    tile:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", cd.x, cd.y)
    cd.tile = tile

    cd.mark = Art(board, "ARTWORK")
    cd.mark:SetSize(CFG.cell, CFG.cell)
    cd.mark:SetPoint("CENTER", tile, "CENTER", 0, 0)
    cd.mark:Hide()

    cd.piece = Art(self._pieceFrame, "ARTWORK")
    cd.piece:SetSize(CFG.piece, CFG.piece)
    cd.piece:Hide()

    local btn = CreateFrame("Button", nil, board)
    btn:SetSize(CFG.cell, CFG.cell)
    btn:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", cd.x, cd.y)
    btn:SetFrameLevel(level)
    btn:EnableMouse(true)
    btn:SetScript("OnClick", function() ArcadiaNexus.Chess_Engine:HandleCellClick(R:_Turned(r, c)) end)
    btn:SetScript("OnEnter", function() R:_OnEnter(cd) end)
    btn:SetScript("OnLeave", function()
        R._hover = nil
        R:_PlacePiece(cd)
        GameTooltip:Hide()
    end)
    cd.frame = btn
    return cd
end

function R:_OnEnter(cd)
    self._hover = cd
    self:_PlacePiece(cd)
    local r, c = self:_Turned(cd.r, cd.c)
    local piece = self.state == "PLAYING" and self._view and self._view.board[r][c]
    if not piece then return end
    GameTooltip:SetOwner(cd.frame, "ANCHOR_RIGHT")
    GameTooltip:SetText(NAME_COLOR[piece.color] .. Text()[NAME_KEYS[piece.type]] .. "|r")
    GameTooltip:Show()
end

--- Lässt sich die Figur auf diesem Feld gerade anfassen?
function R:_CanPick(cd)
    local view = self._view
    if self.state ~= "PLAYING" or not view or view.phase ~= "PLAYING" or view.turn ~= MyColor(view) then return false end
    local r, c = self:_Turned(cd.r, cd.c)
    local piece = view.board[r][c]
    return piece ~= nil and piece.color == view.turn
end

--- Setzt eine Figur auf ihr Feld; angehoben unter der Maus, geneigt nach dem Fall (turn, im Uhrzeigersinn).
local function PlaceAt(tex, field, cd, lift, turn)
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", field, "TOPLEFT", cd.x + 10 * math.sin(turn), cd.y + lift - 10 * (1 - math.cos(turn)))
    tex:SetRotation(-turn)
end

function R:_PlacePiece(cd)
    PlaceAt(cd.piece, self._fieldFrame, cd, self._hover == cd and self:_CanPick(cd) and CFG.lift or 0, cd.turn or 0)
end

-- ============================================================
-- GESCHLAGENE FIGUREN, SCHILD, FELDHERR
-- ============================================================
function R:_CreateTaken()
    if self._taken then return end
    local field = self._fieldFrame
    local function Rows(y)
        local list = {}
        for i = 1, CFG.taken_max do
            local col, row = (i - 1) % CFG.taken_cols, math.floor((i - 1) / CFG.taken_cols)
            local tex = Art(self._pieceFrame, "ARTWORK", nil, col)
            tex:SetSize(CFG.taken, CFG.taken)
            tex:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.taken_x + col * CFG.taken_step, -(y + row * CFG.taken_row))
            tex:Hide()
            list[i] = tex
        end
        return list
    end
    self._taken = { mine = Rows(CFG.taken_mine), lost = Rows(CFG.taken_lost) }

    self._moveBox, self._moveFS = ArcadiaNexus.UI.CreateHudStatBox(field, {
        w = CFG.sign_w, h = CFG.sign_h, point = "CENTER", relativePoint = "TOPLEFT",
        x = CFG.sign_x, y = -CFG.sign_y, alpha = 0.75, shown = false,
    })
end

--- hold: Farbe, deren zuletzt geschlagene Figur noch auf dem Brett fällt.
function R:_DrawTaken(hold)
    local view = self._view
    local white, black = view.capturedByWhite or {}, view.capturedByBlack or {}
    local function Fill(list, pieces, held)
        local count = #pieces - (held and 1 or 0)
        for i, tex in ipairs(list) do
            local p = i <= count and pieces[i]
            if p then
                SetArt(tex, ART[p.color][p.type])
                tex:Show()
            else
                tex:Hide()
            end
        end
    end
    local seat2 = MyColor(view) == "black"
    Fill(seat2 and self._taken.lost or self._taken.mine, white, hold == "black")
    Fill(seat2 and self._taken.mine or self._taken.lost, black, hold == "white")
end

function R:_CreateGeneral()
    if self._generalFrame then return end
    local f = CreateFrame("Frame", nil, self._fieldFrame)
    f:SetSize(CFG.general, CFG.general)
    f:SetPoint("BOTTOM", self._fieldFrame, "TOPLEFT", CFG.general_x, -CFG.general_y)
    f:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 5)
    self._generalFrame = f
    self._general = Art(f, "ARTWORK")
    self._general:SetSize(CFG.general, CFG.general)
    self._general:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
end

function R:_SetMood(mood)
    if mood == self._mood then return end
    self._mood = mood
    SetArt(self._general, "che_general_" .. mood)
end

--- Atmen in der Startansicht: Das Bild hängt an der Unterkante, darum stehen die Stiefel fest auf den Dielen.
function R:_SetBreath(on)
    StopAnimation(self._generalFrame)
    self._general:SetHeight(CFG.general)
    if not on then return end
    local t = 0
    Animate(self._generalFrame, function(dt)
        t = (t + dt) % CFG.breath_time
        self._general:SetHeight(CFG.general * (1 + CFG.breath * (1 - math.cos(t / CFG.breath_time * 2 * math.pi)) / 2))
    end)
end

-- ============================================================
-- STEUERLEISTE, SPEICHERMENÜ
-- ============================================================
function R:_CreateControls()
    local L, UI, S = Text(), ArcadiaNexus.UI, ArcadiaNexus.Chess_Settings
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    self._controlsFrame = bar.frame

    local anchor = CreateFrame("Frame", nil, bar.frame)
    anchor:SetSize(CFG.dd_w, CFG.btn_h)
    anchor:SetPoint("CENTER", bar.frame, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._diffAnchor = anchor
    self._diffDropdown = UI.CreateSimpleDropdown(anchor, 0, 0, CFG.dd_w, "", {
        { key = "easy", label = L.diff_easy }, { key = "normal", label = L.diff_normal }, { key = "hard", label = L.diff_hard },
    }, function() return R._view and R._view.difficulty or S and S:Get("difficulty") or "easy" end, function(key)
        R.selectedDiff = key
        if S then S:Set("difficulty", key) end
    end)

    self._startBtn = UI.CreateArcadiaButton(bar.frame, L.btn_start, CFG.btn_w, CFG.btn_h)
    self._startBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    self._startBtn:SetScript("OnClick", function() R:_OnStartButton() end)
end

function R:_OnStartButton()
    local E = ArcadiaNexus.Chess_Engine
    if self.state == "PLAYING" and IsMatch() then
        local Shell = ArcadiaNexus.MatchShell
        if Shell and Shell.ShowEndRoundConfirm then
            Shell.ShowEndRoundConfirm(function()
                ArcadiaNexus.UI.HideResultDialog(R._canvas)
                E:StopGame()
            end, self._canvas)
            return
        end
    end
    if self.state == "PLAYING" or self.state == "LOBBY" or self.state == "FINISHED" or self.state == "GAMEOVER" then
        -- Beenden: eine laufende Partie gegen die KI wird gespeichert (Fortfahren im Slot-Menü).
        if E.mode == "hotseat" and not E.match then E:SaveAndPause() else E:StopGame() end
    elseif self.state == "SLOT_MENU" then
        self:EnterIdleState()
    else
        self:ShowSlots()
    end
end

--- Slot-Menü mit einem Slot (Roadmap 1.25, Schritt 5): Neues Spiel / Fortfahren / Löschen.
function R:ShowSlots()
    self:EnterIdleState()
    self.state = "SLOT_MENU"
    local A, S, E, L = ArcadiaNexus, ArcadiaNexus.Chess_Settings, ArcadiaNexus.Chess_Engine, Text()
    self._startBtn:SetLabel(L.btn_exit)
    self._logoTex:Hide()
    self:_SetBreath(false)
    self._generalFrame:Hide()
    self._headFS:SetText("")
    if not self._slotMenu then
        self._slotMenu = A.UI.CreateSaveSlotMenu({
            parent = self._canvas, maxSlots = S.MAX_SLOTS, L = L, title = L.menu_title,
            loadSlot = function(slot) return S:LoadSlot(slot) end,
            deleteSlot = function(slot) S:DeleteSlot(slot) end,
            canContinue = function(save) return E:CanContinueSave(save) end,
            formatInfo = function(save)
                if not A.Chess_Game.ValidateSave(save) then return L.slot_invalid end
                local info = string.format(L.slot_info, MoveNumber(save.moveCount, save.turn), L["diff_" .. save.difficulty])
                return save.turn == "black" and info .. " · " .. L.slot_turn_ai or info
            end,
            isPaused = function() return true end,
            onNewGame = function() E:StartGame({ mode = "hotseat", difficulty = R.selectedDiff, overwrite = true }) end,
            onContinue = function() E:StartGame({ mode = "hotseat", resume = true }) end,
        })
    end
    self._slotMenu:Show()
end

-- ============================================================
-- STAND ZEIGEN
-- ============================================================
--- time: Dauer des Gleitens, wenn der neue Stand genau einen Zug weiter ist. Ohne time wird nur gezeichnet.
function R:_Show(state, time)
    local Logic = ArcadiaNexus.Chess_Logic
    local old, pack = self._shown, Logic.PackBoard(state.board)
    local turned = state.localSeat == 2
    local live = time and old and old.turned == turned and self.frame:IsVisible()
    self._view, self._isTurned = state, turned
    self:_DrawMarks()
    self:_DrawTexts()

    if not old or old.pack ~= pack or old.turned ~= turned then
        self:_FinishMotion()
        self._shown = { pack = pack, board = state.board, turned = turned }
        self._toppled = false
        self:_DrawPieces()
        self:_DrawTaken()
        local m = state.lastMove
        if live and m and old.board[m.fromR][m.fromC] and Logic.PackBoard(Logic:ApplyMove(old.board, m)) == pack then
            self:_PlayMove(old.board, m, time)
            if state.phase == "PLAYING" and state.inCheck then self:_PlayNod() end
        end
    elseif self._hover then
        self:_PlacePiece(self._hover)
    end

    local loser = LoserOf(state)
    if loser and not self._toppled then
        self._toppled = true
        self:_Topple(self:_KingCell(loser), live)
    end
    self:_SetMood(state.phase == "PLAYING" and "think" or MOODS[ResultOf(state)])
end

function R:_KingCell(color)
    for r = 1, 6 do
        for c = 1, 6 do
            local p = self._view.board[r][c]
            if p and p.type == "KING" and p.color == color then return self:_CellAt(r, c) end
        end
    end
end

function R:_DrawPieces()
    for r = 1, 6 do
        for c = 1, 6 do
            local cd, p = self:_CellAt(r, c), self._view.board[r][c]
            cd.turn = 0
            self:_PlacePiece(cd)
            if p then
                SetArt(cd.piece, ART[p.color][p.type])
                cd.piece:Show()
            else
                cd.piece:Hide()
            end
        end
    end
end

function R:_DrawMarks()
    local view = self._view
    for r = 1, 6 do
        for c = 1, 6 do self.cells[r][c].mark:Hide() end
    end
    local function Mark(cd, name)
        SetArt(cd.mark, "che_mark_" .. name)
        cd.mark:SetAlpha(1)
        cd.mark:Show()
    end
    for _, m in ipairs(view.selected and view.legalMoves or {}) do
        Mark(self:_CellAt(m.toR, m.toC), view.board[m.toR][m.toC] and "capture" or "move")
    end
    self._selected = view.selected and self:_CellAt(view.selected.r, view.selected.c) or nil
    if self._selected then Mark(self._selected, "select") end

    local function Glow(tex, cd)
        if not cd then tex:Hide() return end
        tex:ClearAllPoints()
        tex:SetPoint("CENTER", cd.tile, "CENTER", 0, 0)
        tex:Show()
    end
    local m = view.lastMove
    Glow(self._lastMarks[1], m and self:_CellAt(m.fromR, m.fromC))
    Glow(self._lastMarks[2], m and self:_CellAt(m.toR, m.toC))

    -- inCheck gilt für die Seite am Zug. Nach dem Ende steht dort der alte Wert, darum wird der Verlierer neu geprüft.
    local loser = LoserOf(view)
    local checked = view.phase == "PLAYING" and view.inCheck and view.turn
        or loser and ArcadiaNexus.Chess_Logic:IsInCheck(view.board, loser) and loser or nil
    Glow(self._checkMark, checked and self:_KingCell(checked))
    self._checked = checked ~= nil
    self:_Pulse()
end

--- Auswahlring und Schach-Schein atmen, solange einer davon zu sehen ist.
function R:_Pulse()
    if not self._selected and not self._checked then
        self._pulsing = false
        StopAnimation(self.boardHolder)
        return
    end
    if self._pulsing then return end
    self._pulsing = true
    local t = 0
    Animate(self.boardHolder, function(dt)
        t = (t + dt) % CFG.pulse_time
        local wave = (1 + math.cos(t / CFG.pulse_time * 2 * math.pi)) / 2
        if self._selected then self._selected.mark:SetAlpha(0.75 + 0.25 * wave) end
        self._checkMark:SetAlpha(0.55 + 0.45 * wave)
    end)
end

function R:_OpponentName()
    local E = ArcadiaNexus.Chess_Engine
    local key = E.match and E.match.seats and E.match.seats[3 - (E.match.seat or 1)]
    return key and key ~= "" and (key:match("^([^-]+)") or key) or Text().opponent
end

function R:_DrawTexts()
    local view, L, match = self._view, Text(), IsMatch()
    for i = 1, 6 do
        local r, c = self:_Turned(i, i)
        self._rowLabels[i]:SetText(tostring(7 - r))
        self._colLabels[i]:SetText(("abcdef"):sub(c, c))
    end
    self._moveFS:SetText(string.format(L.status_move, MoveNumber(view.moveCount or 0, view.turn, view.phase ~= "PLAYING", match)))

    local head
    if view.phase == "STALEMATE" then head = L.status_stalemate
    elseif view.phase == "MATERIAL" or view.phase == "REPETITION" or view.phase == "FIFTY" then head = L.status_material
    elseif view.phase ~= "PLAYING" then head = self._checked and not view.resigned and L.status_checkmate or L.status_resigned
    elseif view.turn ~= MyColor(view) then
        head = match and string.format(L.status_opponent_turn, self:_OpponentName()) or L.status_ai_turn
    elseif view.inCheck then head = L.status_check
    else head = match and string.format(L.status_versus, self:_OpponentName()) or L.status_your_turn end
    self._headFS:SetText(head)
end

-- ============================================================
-- BEWEGUNG
-- Ein Taktgeber (_fxFrame) für alles. done stellt immer den Endstand her, auch wenn die Bewegung abbricht.
-- ============================================================
function R:_AddFx(time, delay, draw, done)
    self._fx[#self._fx + 1] = { t = -delay, time = time, draw = draw, done = done }
    if self._running then return end
    self._running = true
    Animate(self._fxFrame, function(dt)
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
        if #self._fx == 0 then
            self._running = false
            return false
        end
    end)
end

function R:_FinishMotion()
    StopAnimation(self._fxFrame)
    self._running = false
    local list = self._fx
    self._fx = {}
    for _, fx in ipairs(list) do fx.done() end
end

function R:_MotionLeft()
    local left = 0
    for _, fx in ipairs(self._fx) do left = math.max(left, fx.time - fx.t) end
    return left
end

--- Bricht alles ab: Bewegungen und den verzögerten Dialog.
function R:_StopEffects()
    _dialogGuard:Cancel()
    self._waiting = nil
    self:_FinishMotion()
end

function R:_PlayMove(before, m, time)
    local piece, victim = before[m.fromR][m.fromC], before[m.toR][m.toC]
    local from, to = self:_CellAt(m.fromR, m.fromC), self:_CellAt(m.toR, m.toC)
    local field, mover = self._fieldFrame, self._mover
    local hop = piece.type == "KNIGHT" and CFG.hop or 0
    local function Glide(u)
        local e = u * u * (3 - 2 * u)
        mover:ClearAllPoints()
        mover:SetPoint("CENTER", field, "TOPLEFT", from.x + (to.x - from.x) * e,
            from.y + (to.y - from.y) * e + hop * math.sin(u * math.pi))
    end
    SetArt(mover, ART[piece.color][piece.type])
    Glide(0)
    mover:Show()
    to.piece:Hide()
    self:_AddFx(time, 0, Glide, function()
        mover:Hide()
        to.piece:Show()
    end)

    if victim then self:_PlayFall(to, victim, math.max(0, time - 0.06)) end
    if self._view.board[m.toR][m.toC].type ~= piece.type then self:_PlayPromote(to, time) end
end

--- Die geschlagene Figur steht noch, bis der Schläger da ist, kippt dann um und liegt danach auf der Leinenkarte.
function R:_PlayFall(cd, victim, delay)
    local fallen, dust = self._fallen, self._dust
    SetArt(fallen, ART[victim.color][victim.type])
    fallen:SetAlpha(1)
    PlaceAt(fallen, self._fieldFrame, cd, 0, 0)
    fallen:Show()
    self:_DrawTaken(victim.color)
    self:_AddFx(CFG.fall_time, delay, function(u)
        PlaceAt(fallen, self._fieldFrame, cd, 0, u * CFG.topple_turn)
        fallen:SetAlpha(1 - u * u)
    end, function()
        fallen:Hide()
        self:_DrawTaken()
    end)
    dust:ClearAllPoints()
    dust:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", cd.x, cd.y - 14)
    self:_AddFx(CFG.dust_time, delay + 0.05, function(u)
        dust:SetSize(CFG.cell * (0.6 + 0.5 * u), CFG.cell * (0.6 + 0.5 * u))
        dust:SetAlpha(0.9 * (1 - u))
        dust:Show()
    end, function() dust:Hide() end)
end

function R:_PlayPromote(cd, delay)
    local glow = self._promote
    glow:ClearAllPoints()
    glow:SetPoint("CENTER", cd.tile, "CENTER", 0, 0)
    self:_AddFx(CFG.promote_time, delay, function(u)
        glow:SetSize(CFG.cell * (0.8 + 0.6 * u), CFG.cell * (0.8 + 0.6 * u))
        glow:SetAlpha(math.sin(u * math.pi))
        glow:Show()
    end, function() glow:Hide() end)
end

function R:_PlayNod()
    self:_AddFx(CFG.nod_time, 0, function(u)
        self._general:SetHeight(CFG.general * (1 + CFG.nod * math.sin(u * math.pi)))
    end, function() self._general:SetHeight(CFG.general) end)
end

--- Der König des Verlierers fällt, sobald der letzte Zug steht, und bleibt liegen.
function R:_Topple(cd, live)
    if not cd then return end
    local function Lie(turn)
        cd.turn = turn
        self:_PlacePiece(cd)
    end
    if not live then Lie(CFG.topple_turn) return end
    self:_AddFx(CFG.topple_time, self:_MotionLeft(), function(u) Lie(CFG.topple_turn * u * u) end,
        function() Lie(CFG.topple_turn) end)
end

-- ============================================================
-- ANSICHTEN
-- ============================================================
--- Kartenstube ohne Partie: Startansicht und Match-Lobby.
function R:_ShowRoom(head)
    self:_StopEffects()
    self._shown, self._view, self._selected, self._checked = nil, nil, nil, false
    self:_Pulse()
    self.boardHolder:Hide()
    self._moveBox:Hide()
    if self._slotMenu then self._slotMenu:Hide() end
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self._logoTex:Show()
    self:_SetMood("think")
    self._generalFrame:Show()
    self:_SetBreath(true)
    self._headFS:SetText(head)
end

function R:EnterIdleState()
    local L = Text()
    self.state = "IDLE"
    self:_ShowRoom(L.hint_start)
    self._startBtn:SetLabel(L.btn_start)
    self._diffAnchor:Show()
    self:_LockDifficulty(false)
end

--- In der Partie und im Ergebnis ist die Auswahl grau und zeigt die gespielte Schwierigkeit.
function R:_LockDifficulty(locked)
    self._diffDropdown:SetEnabled(not locked)
    self._diffDropdown:RefreshDisplay()
end

function R:OnGameStarted(state)
    self:_StopEffects()
    self.state = "PLAYING"
    self._shown = nil
    if self._slotMenu then self._slotMenu:Hide() end
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self._logoTex:Hide()
    self:_SetBreath(false)
    self._generalFrame:Show()
    self._startBtn:SetLabel(Text().btn_exit)
    self.boardHolder:Show()
    self._moveBox:Show()
    self:_Show(state)
    self:_LockDifficulty(true)
end

--- Mehrspieler: Die Engine ruft nach jeder Nachricht, auch wenn sich am Brett nichts geändert hat.
function R:Render()
    local E = ArcadiaNexus.Chess_Engine
    if not E or E.mode == "hotseat" then return end
    local v = E:GetView()
    if not v then return end
    if v.state == "IDLE" or v.state == "ABORTED" then
        self:EnterIdleState()
        return
    end
    self._diffAnchor:Hide()
    self._startBtn:SetLabel(Text().btn_exit)
    self._startBtn:Show()
    if v.state == "LOBBY" then
        if self.state ~= "LOBBY" then
            self.state = "LOBBY"
            self:_ShowRoom("")
        end
        return
    end
    if v.state ~= "PLAYING" and v.state ~= "FINISHED" then return end
    local board = E:GetBoardState()
    if not board then return end
    local running = self.state == "PLAYING" or self.state == "GAMEOVER" or self.state == "FINISHED"
    if not running or (board.phase == "PLAYING" and self.state ~= "PLAYING") then
        self:OnGameStarted(board)
    else
        self:_Show(board, board.turn == MyColor(board) and CFG.ai_time or CFG.move_time)
    end
    if v.state == "FINISHED" then self.state = "FINISHED" end
end

--- Gebucht ist längst; der Dialog wartet nur, bis der letzte Zug und der fallende König zu Ende sind.
function R:OnGameOver(state)
    if not state then return end
    if not self._shown then self:OnGameStarted(state) end
    self.state = "GAMEOVER"
    self:_Show(state, CFG.move_time)
    _dialogGuard:Cancel()
    local left = self:_MotionLeft()
    if left <= 0 or not self.frame:IsVisible() then
        self:_ShowResult(state)
        return
    end
    self._waiting = state
    _dialogGuard:After(left + CFG.dialog_rest, function() self:_ShowResult(state) end)
end

function R:_ShowResult(state)
    self._waiting = nil
    local A, L, mp = ArcadiaNexus, Text(), IsMatch()
    local result, moves = ResultOf(state), state.ownMoves or state.moveCount or 0 -- im Match zählt moveCount beide Seiten
    local title, color, subtitle = L.result_draw, { 0.8, 0.8, 0.8 }, L.result_draw_sub
    if result == "WIN" then
        title, color = mp and L.result_mp_win or L.result_win, { 1, 0.84, 0 }
        subtitle = (mp and (state.resigned and L.result_mp_win_resign or L.result_mp_win_sub) or L.result_win_sub) .. moves
    elseif result == "LOSS" then
        title, color = mp and L.result_mp_loss or L.result_loss, { 1, 0.3, 0.3 }
        subtitle = (mp and (state.resigned and L.result_mp_loss_resign or L.result_mp_loss_sub) or L.result_loss_sub) .. moves
    elseif state.phase == "MATERIAL" then
        title, subtitle = L.result_material, L.result_material_sub
    elseif state.phase == "REPETITION" then
        title, subtitle = L.result_material, L.result_repetition_sub
    elseif state.phase == "FIFTY" then
        title, subtitle = L.result_material, L.result_fifty_sub
    end

    local function Rematch()
        local Shell = A.MatchShell
        if Shell and Shell.Rematch then Shell.Rematch("CHESS") end
    end
    local function Exit() A.Chess_Engine:StopGame() end
    local common = A.GetLocaleTable("UI") or {}
    A.UI.ShowArcadeResult(self._canvas, {
        title = title, titleColor = color, subtitle = subtitle, gameId = "CHESS",
        difficulty = mp and "normal" or state.difficulty or self.selectedDiff, result = result, L = L,
        onRetry = function()
            if mp then return Rematch() end
            -- Liegt noch ein Spielstand vor (Ergebnis nicht gesichert), entscheidet der Spieler im Slot-Menü.
            if A.Chess_Engine:StartGame({ difficulty = state.difficulty or R.selectedDiff, mode = "hotseat" }) ~= true then
                A.Chess_Engine:StopGame()
                R:ShowSlots()
            end
        end,
        onExit = Exit,
        buttons = mp and {
            { label = common.btn_new_game or L.btn_new_game, onClick = Rematch },
            { label = common.btn_exit or L.btn_exit, onClick = Exit },
        } or nil,
    })
end

-- ============================================================
-- REGISTRIERUNG
-- ============================================================

-- [GAMEHUB_REGISTERED]
-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    -- Partie gegen die KI wird beim Verlassen gespeichert; SaveAndPause beendet MATCH wie bisher StopGame.
    leave = "SaveAndPause",
}
ArcadiaNexus.RegisterGame({ save = { slots = 1 }, lifecycle = LIFECYCLE,
    id        = "CHESS",
    label     = "Azeroth Gambit",
    renderer  = "Chess_Renderer",
    engine    = "Chess_Engine",
    container = "_cheContainer",
    category  = "DENKSPIELE",
    matchSeats = 2,
    matchProto = ArcadiaNexus.Chess_Logic.GAME_PROTO,
    logo      = LOGO,
    xp        = 20,
})

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/Renderer.lua
-- Anzeige und Bedienung von Rune Puzzle (docs/GDD/RunePuzzle/02_Umsetzungsvertrag.md §6): Tafel mit 64 festen
-- Feldern, Ablage mit drei Plätzen, HUD (Punkte, Highscore, Combo), Vorschau mit Hervorhebung der Reihen, die sich
-- auflösen würden, Ziehen/Ablegen und Klick-Modus mit der Maus, Tastatur und Gamepad über R:PadInput.
-- Der Renderer zeigt nur Zustände der Engine (keine Regel, keine Buchung); Effekte laufen über RP_Fx und berühren
-- nie den Spielzustand. Die Tafel zeigt immer den echten Stand, Effekte liegen darüber.

local R = ArcadiaNexus.RP_Renderer
local CFG = R.CFG

local GAME_ID = "RUNEPUZZLE"
local SIZE = 8
local MAX_TILES = 9   -- größte Form (3 × 3)

R.state = "IDLE"
R.cursorSlot = 1
R.held = nil          -- { slot, mode = "press"|"click"|"pad", row, col, downX, downY }
R.padRow, R.padCol = 3, 3

local function Loc() return ArcadiaNexus.GetLocaleTable(GAME_ID) end
local function Engine() return ArcadiaNexus.RP_Engine end
local function Logic() return ArcadiaNexus.RP_Logic end
local function Fx() return ArcadiaNexus.RP_Fx end
local function Color(fam) return CFG.colors[fam] or CFG.colors[1] end

--- Multiplikator als Text (×1, ×1,5 …) mit dem Dezimalzeichen der Sprache.
function R.MultText(mult2)
    if mult2 % 2 == 0 then return tostring(mult2 / 2) end
    local sep = (GetLocale and GetLocale() == "deDE") and "," or "."
    return math.floor(mult2 / 2) .. sep .. "5"
end

-- ============================================================
-- Geometrie (Canvas-Mitte = 0/0, y nach oben)
-- ============================================================
function R.CellCenter(r, c)
    local left = CFG.board_ofs_x - CFG.board_w / 2 + CFG.board_pad
    local top = CFG.board_ofs_y + CFG.board_h / 2 - CFG.board_pad
    return left + CFG.cell * (c - 0.5), top - CFG.cell * (r - 0.5)
end

--- Feld unter dem Punkt (x, y); Werte außerhalb 1…8 sind möglich.
function R.CellFromPoint(x, y)
    local left = CFG.board_ofs_x - CFG.board_w / 2 + CFG.board_pad
    local top = CFG.board_ofs_y + CFG.board_h / 2 - CFG.board_pad
    return math.floor((top - y) / CFG.cell) + 1, math.floor((x - left) / CFG.cell) + 1
end

--- Ankerfeld (oben links) der Form, wenn ihre Mitte am Punkt (x, y) liegt (GDD §10.1).
function R.AnchorFromPoint(id, x, y)
    local piece = Logic().PIECES[id]
    return R.CellFromPoint(x - (piece.w - 1) * CFG.cell / 2, y + (piece.h - 1) * CFG.cell / 2)
end

--- Anker so klemmen, dass die Form ganz auf der Tafel liegt.
function R.ClampAnchor(id, row, col)
    local piece = Logic().PIECES[id]
    return math.max(1, math.min(SIZE - piece.h + 1, row)), math.max(1, math.min(SIZE - piece.w + 1, col))
end

function R:PointerPos()
    local cx, cy = GetCursorPosition()
    local scale = self._canvas:GetEffectiveScale()
    local mx, my = self._canvas:GetCenter()
    return cx / scale - mx, cy / scale - my
end

-- ============================================================
-- Aufbau
-- ============================================================
local function Tile(parent, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(CFG.media.tile)
    t.rim = parent:CreateTexture(nil, layer or "ARTWORK", nil, (sub or 0) + 1)
    t.rim:SetTexture(CFG.media.rim)
    t.rim:SetAlpha(CFG.tile_rim_alpha)
    t.rim:SetAllPoints(t)
    t:Hide(); t.rim:Hide()
    return t
end

local function ShowTile(t, on)
    if on then t:Show(); t.rim:Show() else t:Hide(); t.rim:Hide() end
end

local function TintTile(t, col, alpha)
    t:SetVertexColor(col[1], col[2], col[3])
    t:SetAlpha(alpha or 1)
    t.rim:SetAlpha((alpha or 1) * CFG.tile_rim_alpha)
end

function R:Init()
    self:CreateMainFrame()
    if not self.frame then return end
    local canvas = self._canvas
    local base = canvas:GetFrameLevel()
    self._fxGuard = ArcadiaNexus.TimerGuard.New()

    local bg = canvas:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(CFG.media.bg)
    bg:SetSize(CFG.bg_w, CFG.bg_h)
    bg:SetPoint("CENTER")
    bg:SetAlpha(CFG.bg_alpha)

    self:_CreateBoard(base)
    local frameHost = CreateFrame("Frame", nil, canvas)
    frameHost:SetAllPoints(canvas)
    frameHost:SetFrameLevel(base + 5)
    local border = frameHost:CreateTexture(nil, "ARTWORK")
    border:SetTexture(CFG.media.frame)
    border:SetSize(CFG.border_w, CFG.border_h)
    border:SetPoint("CENTER", canvas, "CENTER", CFG.border_ofs_x, CFG.border_ofs_y)
    border:SetAlpha(CFG.border_alpha)
    self._border = border
    local outer = frameHost:CreateTexture(nil, "ARTWORK")
    outer:SetTexture(CFG.media.outer)
    outer:SetSize(CFG.outer_w, CFG.outer_h)
    outer:SetPoint("CENTER", canvas, "CENTER", CFG.outer_ofs_x, CFG.outer_ofs_y)
    outer:SetAlpha(CFG.outer_alpha)
    self._outer = outer

    Fx():Init(canvas, CFG, base + 6, base + 14)

    local dim = CreateFrame("Frame", nil, canvas)
    dim:SetSize(CFG.board_w, CFG.board_h)
    dim:SetPoint("CENTER", canvas, "CENTER", CFG.board_ofs_x, CFG.board_ofs_y)
    dim:SetFrameLevel(base + 7)
    dim.tex = dim:CreateTexture(nil, "OVERLAY")
    dim.tex:SetAllPoints(dim)
    dim.tex:SetColorTexture(0, 0, 0, 1)
    dim:SetAlpha(0)
    dim:Hide()
    self._dim = dim

    self:_CreateTray(base)
    self:_CreateHud(base)
    self:_CreateCatcher(base)
    self:_CreateDrag(base)

    local logoHost = CreateFrame("Frame", nil, canvas)
    logoHost:SetAllPoints(canvas)
    logoHost:SetFrameLevel(base + 13)
    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(logoHost, CFG.media.logo,
        { w = CFG.logo_w, h = CFG.logo_h, x = CFG.logo_ofs_x, y = CFG.logo_ofs_y, alpha = CFG.logo_alpha })

    local dialogHost = CreateFrame("Frame", nil, canvas)
    dialogHost:SetAllPoints(canvas)
    dialogHost:SetFrameLevel(base + 16)
    self._dialogHost = dialogHost

    self:_CreateControls()
    self:EnterIdleState()

    self.frame:SetScript("OnHide", function()
        -- Zuerst Ziehen und Effekte beenden, dann die Sitzung behandeln (02 §6.6).
        R:CancelHeld(true)
        R:_StopEffects()
        ArcadiaNexus.GameSession:HandleRendererHide(GAME_ID, Engine(), function(E)
            if E.board then return E:SaveAndPause() end
        end)
    end)

    local Bus = ArcadiaNexus.Engine
    Bus:On("RP_GAME_STARTED", function(view) R:OnGameStarted(view) end)
    Bus:On("RP_PLACED", function(ev, view) R:OnPlaced(ev, view) end)
    Bus:On("RP_GAME_OVER", function(view, data) R:OnGameOver(view, data) end)
    Bus:On("RP_GAME_STOPPED", function() R:EnterIdleState() end)
    Bus:On("RP_RESULT_FAILED", function() R:OnResultFailed() end)
end

function R:CreateMainFrame()
    if self.frame then return end
    local UI = ArcadiaNexus.UI
    local panel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not panel then return end
    local viewport = UI.CreateGameViewport(panel, {
        outerName = "ArcadiaNexus_RP_Container", designW = CFG.design_w, designH = CFG.design_h,
        offsetY = CFG.design_ofs_y,
    })
    viewport.outer:Hide()
    self.frame, self._canvas = viewport.outer, viewport.canvas
    ArcadiaNexus._rpContainer = viewport.outer
    -- Tastatur (02 §6.4): nur bei eigener Sitzung, ohne Chatfokus und ohne offenen Dialog; sonst geht jede Taste weiter.
    local f = viewport.outer
    f:EnableKeyboard(true)
    UI.SetKeyPropagation(f, true)   -- gleich beim Kampfwächter anmelden (N-041)
    local function OnKey(frame, key, down)
        local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        local E = Engine()
        local owns = E._sessionId and ArcadiaNexus.GameSession:IsSession(E, E._sessionId)
        if not R:IsPadKey(key) or not owns or (focus and focus ~= frame)
            or (UI.IsInputOverlayOpen and UI.IsInputOverlayOpen()) then
            UI.SetKeyPropagation(frame, true)
            return
        end
        UI.SetKeyPropagation(frame, not R:PadInput(key, down))
    end
    f:SetScript("OnKeyDown", function(frame, key) OnKey(frame, key, true) end)
    f:SetScript("OnKeyUp", function(frame, key) OnKey(frame, key, false) end)
end

-- Tafel: Untergrund und 64 feste Felder (Mulde, Kachel, Einfassung, Glühen); Vorschau mit 9 Kacheln darüber.
function R:_CreateBoard(base)
    local canvas = self._canvas
    local board = CreateFrame("Frame", nil, canvas)
    board:SetSize(CFG.board_w, CFG.board_h)
    board:SetPoint("CENTER", canvas, "CENTER", CFG.board_ofs_x, CFG.board_ofs_y)
    board:SetFrameLevel(base + 2)
    local bt = board:CreateTexture(nil, "BACKGROUND")
    bt:SetTexture(CFG.media.board)
    bt:SetAllPoints(board)
    self._board = board

    self._cells = {}
    for r = 1, SIZE do
        self._cells[r] = {}
        for c = 1, SIZE do
            local x, y = R.CellCenter(r, c)
            x, y = x - CFG.board_ofs_x, y - CFG.board_ofs_y
            local socket = board:CreateTexture(nil, "BORDER")
            socket:SetTexture(CFG.media.socket)
            socket:SetSize(CFG.cell, CFG.cell)
            socket:SetPoint("CENTER", board, "CENTER", x, y)
            local tile = Tile(board, "ARTWORK", 0)
            tile:SetSize(CFG.cell, CFG.cell)
            tile:SetPoint("CENTER", board, "CENTER", x, y)
            local glow = board:CreateTexture(nil, "OVERLAY", nil, 1)
            glow:SetTexture(CFG.media.glow)
            glow:SetBlendMode("ADD")
            glow:SetSize(CFG.cell * 1.2, CFG.cell * 1.2)
            glow:SetPoint("CENTER", board, "CENTER", x, y)
            glow:Hide()
            self._cells[r][c] = { socket = socket, tile = tile, glow = glow, fam = 0 }
        end
    end

    local preview = CreateFrame("Frame", nil, canvas)
    preview:SetAllPoints(board)
    preview:SetFrameLevel(base + 4)
    preview:EnableMouse(false)
    self._previewTiles = {}
    for i = 1, MAX_TILES do
        local t = Tile(preview, "ARTWORK", 0)
        t:SetSize(CFG.cell, CFG.cell)
        self._previewTiles[i] = t
    end
    self._preview = preview
end

-- Ablage: drei Plätze mit je 9 Kacheln (High-Water: die größte Form hat 9).
function R:_CreateTray(base)
    local canvas = self._canvas
    self._slots = {}
    for i = 1, 3 do
        local b = CreateFrame("Button", nil, canvas)
        b:SetSize(CFG.tray_size, CFG.tray_size)
        b:SetPoint("CENTER", canvas, "CENTER", CFG.tray_x, CFG.tray_y[i])
        b:SetFrameLevel(base + 8)
        b._rpPlay, b._idx = true, i
        local bgt = b:CreateTexture(nil, "BACKGROUND")
        bgt:SetTexture(CFG.media.slot)
        bgt:SetAllPoints(b)
        local sel = b:CreateTexture(nil, "BORDER")
        sel:SetTexture(CFG.media.glow)
        sel:SetBlendMode("ADD")
        sel:SetPoint("CENTER")
        sel:SetSize(CFG.tray_size * 1.12, CFG.tray_size * 1.12)
        local sc = CFG.tray_select_color
        sel:SetVertexColor(sc[1], sc[2], sc[3])
        sel:SetAlpha(0.45)
        sel:Hide()
        b.sel = sel
        local content = CreateFrame("Frame", nil, b)
        content:SetAllPoints(b)
        content:EnableMouse(false)
        b.content = content
        b.tiles = {}
        for k = 1, MAX_TILES do b.tiles[k] = Tile(content, "ARTWORK", 0) end
        b:RegisterForClicks("AnyUp")
        b:SetScript("OnMouseDown", function(btn, button) R:OnSlotDown(btn._idx, button) end)
        b:SetScript("OnMouseUp", function(btn, button) R:OnSlotUp(btn._idx, button) end)
        b:SetScript("OnEnter", function(btn) R:_SlotTooltip(btn) end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        self._slots[i] = b
    end
end

function R:_CreateHud(base)
    local UI, L, canvas = ArcadiaNexus.UI, Loc(), self._canvas
    local hud = CreateFrame("Frame", nil, canvas)
    hud:SetAllPoints(canvas)
    hud:SetFrameLevel(base + 10)
    self._hud = hud
    self._scoreBox, self.scoreFS = UI.CreateHudStatBox(hud, {
        w = CFG.hud_score_w, h = CFG.hud_score_h, point = "CENTER", relativePoint = "CENTER",
        x = CFG.hud_x, y = CFG.hud_score_y, alpha = CFG.hud_alpha, font = "GameFontNormalHuge", text = "0",
    })
    self.scoreFS:ClearAllPoints()
    self.scoreFS:SetPoint("BOTTOM", self._scoreBox, "BOTTOM", 0, 7)
    local st = self._scoreBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    st:SetPoint("TOP", self._scoreBox, "TOP", 0, -6)
    st:SetText(L.hud_score)
    self._bestBox, self.bestFS = UI.CreateHudStatBox(hud, {
        w = CFG.hud_best_w, h = CFG.hud_best_h, point = "CENTER", relativePoint = "CENTER",
        x = CFG.hud_x, y = CFG.hud_best_y, alpha = CFG.hud_alpha, font = "GameFontNormalSmall",
        text = L.hud_highscore .. ": 0",
    })
    local bestGlow = self._bestBox:CreateTexture(nil, "OVERLAY")
    bestGlow:SetTexture(CFG.media.glow)
    bestGlow:SetBlendMode("ADD")
    bestGlow:SetAllPoints(self._bestBox)
    bestGlow:SetVertexColor(1, 0.85, 0.3)
    bestGlow:SetAlpha(0)
    self._bestGlow = bestGlow

    local combo = UI.CreateHudStatBox(hud, {
        w = CFG.hud_combo_w, h = CFG.hud_combo_h, point = "CENTER", relativePoint = "CENTER",
        x = CFG.hud_x, y = CFG.hud_combo_y, alpha = CFG.hud_alpha, font = "GameFontNormalSmall", text = "",
    })
    combo:EnableMouse(true)
    combo:SetScript("OnEnter", function(f)
        GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
        GameTooltip:SetText(Loc().hud_tt_combo)
        GameTooltip:AddLine(Loc().hud_tt_combo_body, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    combo:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local title = combo:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOP", combo, "TOP", 0, -8)
    title:SetText(L.hud_combo)
    local big = combo:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    big:SetPoint("CENTER", combo, "CENTER", 0, 2)
    local sub = combo:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("BOTTOM", combo, "BOTTOM", 0, 8)
    sub:SetWidth(CFG.hud_combo_w - 12)
    local glow = combo:CreateTexture(nil, "OVERLAY")
    glow:SetTexture(CFG.media.glow)
    glow:SetBlendMode("ADD")
    glow:SetAllPoints(combo)
    local cc = CFG.color_combo
    glow:SetVertexColor(cc[1], cc[2], cc[3])
    glow:SetAlpha(0)
    self._comboBox, self.comboBigFS, self.comboSubFS, self._comboGlow = combo, big, sub, glow
end

-- Klickfläche über der Tafel: nur aktiv, solange eine Form im Klick-Modus aufgenommen ist (02 §6.4).
function R:_CreateCatcher(base)
    local catcher = CreateFrame("Button", nil, self._canvas)
    catcher:SetSize(CFG.board_w, CFG.board_h)
    catcher:SetPoint("CENTER", self._canvas, "CENTER", CFG.board_ofs_x, CFG.board_ofs_y)
    catcher:SetFrameLevel(base + 11)
    catcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    catcher._rpPlay = true
    catcher:SetScript("OnClick", function(_, button)
        if button == "RightButton" then R:CancelHeld() else R:DropHeld() end
    end)
    catcher:Hide()
    self._catcher = catcher
end

-- Gezogene Form: folgt dem Zeiger, nimmt keine Maus an.
function R:_CreateDrag(base)
    local drag = CreateFrame("Frame", nil, self._canvas)
    drag:SetSize(1, 1)
    drag:SetFrameLevel(base + 12)
    drag:EnableMouse(false)
    drag.tiles = {}
    for i = 1, MAX_TILES do
        local t = Tile(drag, "ARTWORK", 0)
        t:SetSize(CFG.cell * CFG.drag_scale, CFG.cell * CFG.drag_scale)
        drag.tiles[i] = t
    end
    drag:Hide()
    self._drag = drag
    -- Treiber der Zeigerverfolgung: bleibt sichtbar, auch wenn die gezogene Form über der Tafel versteckt ist
    -- (GameLoop.Animate ruht mit verborgenem Frame).
    local follow = CreateFrame("Frame", nil, self._canvas)
    follow:SetSize(1, 1)
    follow:SetPoint("CENTER")
    follow:EnableMouse(false)
    self._follow = follow
end

function R:_CreateControls()
    local L, UI = Loc(), ArcadiaNexus.UI
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    self._startBtn = UI.CreateArcadiaButton(bar.frame, L.btn_new_game, 144, 32)
    self._startBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[1], bar.y.button)
    self._startBtn:SetScript("OnClick", function()
        if Engine().board then Engine():SaveAndPause() else R:RequestNewGame() end
    end)
    self._continueBtn = UI.CreateArcadiaButton(bar.frame, L.btn_resume, 144, 32)
    self._continueBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[3], bar.y.button)
    self._continueBtn:SetScript("OnClick", function() R:ContinueGame() end)
    self:RefreshControls()
end

function R:RefreshControls()
    if not self._startBtn then return end
    local E, L = Engine(), Loc()
    self._startBtn:SetLabel(E.board and L.btn_pause or L.btn_new_game)
    if not E.board and E:HasSave() then self._continueBtn:Enable() else self._continueBtn:Disable() end
end

-- ============================================================
-- Spielstart
-- ============================================================
--- Neues Spiel; ein gespeicherter Lauf wird nur nach Rückfrage verworfen.
function R:RequestNewGame()
    local E, L, UI = Engine(), Loc(), ArcadiaNexus.UI
    if E.board then return end
    local save = ArcadiaNexus.RP_Settings:LoadSave()
    if not E:CanContinueSave(save) then return self:StartNew() end
    UI.ShowChoicePopup({
        parent = self._dialogHost, title = L.overwrite_title,
        body = string.format(L.overwrite_body, ArcadiaNexus.Format.Score(save.score)),
        buttons = {
            { label = L.btn_new_game, onClick = function() UI.HideChoicePopup(R._dialogHost); R:StartNew() end },
            { label = L.btn_cancel, onClick = function() UI.HideChoicePopup(R._dialogHost) end },
        },
    })
end

function R:StartNew()
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    Engine():StartGame({ mode = "new", overwrite = true })
    self:RefreshControls()
end

function R:ContinueGame()
    local E = Engine()
    if E.board or not E:HasSave() then return end
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    E:StartGame({ mode = "continue" })
    self:RefreshControls()
end

-- ============================================================
-- Darstellung des Zustands
-- ============================================================
function R:DrawBoard(view)
    for r = 1, SIZE do
        for c = 1, SIZE do
            local cell = self._cells[r][c]
            local fam = view and view.cells[r][c] or 0
            cell.fam = fam
            if fam > 0 then TintTile(cell.tile, Color(fam), 1) end
            ShowTile(cell.tile, fam > 0)
        end
    end
end

--- Form `id` in Platz `slot` mittig zeichnen (Kachelgröße passt sich an, höchstens tray_cell).
function R:DrawSlot(slot, id, playable)
    local b = self._slots[slot]
    local piece = id and id > 0 and Logic().PIECES[id]
    for k = 1, MAX_TILES do ShowTile(b.tiles[k], false) end
    b._id = piece and id or 0
    if not piece then return end
    local size = math.min(CFG.tray_cell, math.floor(CFG.tray_cell_max / math.max(piece.w, piece.h)))
    local col = Color(piece.family)
    local held = self.held and self.held.slot == slot
    local alpha = held and 0.25 or (playable and 1 or CFG.tray_dim_alpha)
    for k, p in ipairs(piece.cells) do
        local t = b.tiles[k]
        t:SetSize(size, size)
        t:ClearAllPoints()
        t:SetPoint("CENTER", b, "CENTER", (p[2] - (piece.w - 1) / 2) * size, ((piece.h - 1) / 2 - p[1]) * size)
        TintTile(t, col, alpha)
        if t.SetDesaturated then t:SetDesaturated(not playable) end
        ShowTile(t, true)
    end
end

function R:DrawTray(view)
    for i = 1, 3 do
        self:DrawSlot(i, view and view.offer[i] or 0, view and view.playable[i])
    end
    self:UpdateSlotSelection()
end

function R:UpdateSlotSelection()
    local show = self._padActive or self.held ~= nil
    for i, b in ipairs(self._slots) do
        b.sel:SetShown(show and i == (self.held and self.held.slot or self.cursorSlot))
    end
end

function R:_SetScore(score, animateFrom)
    local F = ArcadiaNexus.Format
    if animateFrom and animateFrom < score and not Fx().reduced then
        Fx():Tween(CFG.t_points, function(p)
            R.scoreFS:SetText(F.Score(math.floor(animateFrom + (score - animateFrom) * p + 0.5)))
        end, function() R.scoreFS:SetText(F.Score(score)) end)
    else
        self.scoreFS:SetText(F.Score(score))
    end
end

function R:UpdateHud(view, animateFrom)
    local L, F = Loc(), ArcadiaNexus.Format
    if not view then return end
    self:_SetScore(view.score, animateFrom)
    self.bestFS:SetText(L.hud_highscore .. ": " .. F.Score(math.max(view.best or 0, self._runBest or 0)))
    if view.combo > 0 then
        local Lg = Logic()
        self.comboBigFS:SetText(string.format(L.hud_combo_level, view.combo, R.MultText(Lg.ComboMult2(view.combo))))
        local cc = CFG.color_combo
        self.comboBigFS:SetTextColor(cc[1], cc[2], cc[3])
        local left = Lg.COMBO_GRACE - 1 - view.comboMiss
        self.comboSubFS:SetText(left > 1 and string.format(L.hud_combo_left, left)
            or left == 1 and L.hud_combo_left_one or L.hud_combo_last)
    else
        self.comboBigFS:SetText("–")
        local mc = CFG.color_muted
        self.comboBigFS:SetTextColor(mc[1], mc[2], mc[3])
        self.comboSubFS:SetText(L.hud_combo_idle)
    end
end

function R:_SetPlayAreaShown(shown)
    self._hud:SetShown(shown)
    for _, b in ipairs(self._slots) do b:SetShown(shown) end
    self._logoTex:SetShown(not shown)
end

-- ============================================================
-- Vorschau
-- ============================================================
function R:ClearPreview()
    for _, t in ipairs(self._previewTiles) do ShowTile(t, false) end
    for r = 1, SIZE do for c = 1, SIZE do self._cells[r][c].glow:Hide() end end
    self._previewKey = nil
    self._previewValid = false
end

--- Vorschau der gehaltenen Form am Anker (row, col): Form gültig in Familienfarbe, ungültig rot; Reihen und Spalten,
--- die sich auflösen würden, leuchten (GDD §5.3). Gibt zurück, ob die Platzierung gültig wäre.
function R:ShowPreview(slot, row, col)
    local key = slot * 1000 + (row + 20) * 40 + col + 20
    if self._previewKey == key then return self._previewValid end
    self:ClearPreview()
    self._previewKey = key
    local p = Engine():Preview(slot, row, col)
    if not p then return false end
    local id = Engine().board.offer[slot]
    local col0 = Color(Logic().PIECES[id].family)
    local tint = p.valid and col0 or CFG.color_invalid
    local alpha = p.valid and CFG.preview_alpha or CFG.preview_invalid_alpha
    for i, cell in ipairs(p.cells) do
        local t = self._previewTiles[i]
        if cell[3] then
            local x, y = R.CellCenter(cell[1], cell[2])
            t:ClearAllPoints()
            t:SetPoint("CENTER", self._canvas, "CENTER", x, y)
            TintTile(t, tint, alpha)
            ShowTile(t, true)
        end
    end
    if p.valid then
        local cc = CFG.color_clear
        local function mark(r, c)
            local g = self._cells[r][c].glow
            g:SetVertexColor(cc[1], cc[2], cc[3])
            g:SetAlpha(CFG.line_alpha)
            g:Show()
        end
        for _, r in ipairs(p.rows) do for c = 1, SIZE do mark(r, c) end end
        for _, c in ipairs(p.cols) do for r = 1, SIZE do mark(r, c) end end
    end
    self._previewValid = p.valid
    return p.valid
end

-- ============================================================
-- Aufnehmen, Ziehen, Ablegen
-- ============================================================
function R:_CanInteract()
    return self.state == "PLAYING" and Engine().state == "PLAYING"
        and not (ArcadiaNexus.UI.IsInputOverlayOpen and ArcadiaNexus.UI.IsInputOverlayOpen())
end

function R:_SlotId(slot)
    local b = Engine().board
    return b and b.offer[slot] or 0
end

--- Form aus `slot` aufnehmen. mode: "press" (Maus gedrückt), "click" oder "pad".
function R:PickUp(slot, mode)
    if not self:_CanInteract() or self:_SlotId(slot) == 0 then return false end
    local prev = self.held
    self.held = { slot = slot, mode = mode }
    self.cursorSlot = slot
    if prev and prev.slot ~= slot then self:DrawSlot(prev.slot, self:_SlotId(prev.slot), self:_Playable(prev.slot)) end
    self:DrawSlot(slot, self:_SlotId(slot), self:_Playable(slot))
    self:UpdateSlotSelection()
    Engine():PlayCue("Select")
    local id = self:_SlotId(slot)
    local b = self._slots[slot]
    if not Fx().reduced then
        Fx():Glow(CFG.tray_x, CFG.tray_y[slot], CFG.tray_size * 0.6, CFG.tray_size * 0.9, Color(Logic().PIECES[id].family),
            CFG.t_select)
    end
    if mode == "pad" then
        local r, c = R.ClampAnchor(id, prev and prev.row or self.padRow, prev and prev.col or self.padCol)
        self.held.row, self.held.col = r, c
        self._drag:Hide()
        self._catcher:Hide()
        self:ShowPreview(slot, r, c)
    else
        self.held.downX, self.held.downY = self:PointerPos()
        self:_BuildDrag(id)
        self._catcher:SetShown(mode == "click")
        self:_StartFollow()
    end
    b:SetButtonState("NORMAL")
    return true
end

function R:_Playable(slot)
    local b = Engine().board
    return b ~= nil and Logic():FitsAnywhere(b, b.offer[slot] or 0)
end

function R:_BuildDrag(id)
    local piece = Logic().PIECES[id]
    local col = Color(piece.family)
    local size = CFG.cell * CFG.drag_scale
    for k = 1, MAX_TILES do ShowTile(self._drag.tiles[k], false) end
    for k, p in ipairs(piece.cells) do
        local t = self._drag.tiles[k]
        t:ClearAllPoints()
        t:SetPoint("CENTER", self._drag, "CENTER", (p[2] - (piece.w - 1) / 2) * size, ((piece.h - 1) / 2 - p[1]) * size)
        TintTile(t, col, CFG.drag_alpha)
        ShowTile(t, true)
    end
end

--- Zeiger folgen (nur solange eine Form mit der Maus gehalten wird; kein dauerhaftes OnUpdate).
function R:_StartFollow()
    self:_Follow()
    -- Rechtsklick legt die Form überall im Spielfenster zurück, auch neben der Tafel und beim Ziehen: Die Klickfläche
    -- liegt nur über der Tafel und ist beim Ziehen versteckt (Audit 1.3.0, N-046).
    local wasDown = IsMouseButtonDown("RightButton")
    ArcadiaNexus.GameLoop.Animate(self._follow, function()
        if not R.held or R.held.mode == "pad" then return false end
        local down = IsMouseButtonDown("RightButton")
        if down and not wasDown and R.frame:IsMouseOver() then
            R:CancelHeld()
            return false
        end
        wasDown = down
        R:_Follow()
    end)
end

function R:_Follow()
    local h = self.held
    if not h then return end
    local id = self:_SlotId(h.slot)
    if id == 0 then return end
    local x, y = self:PointerPos()
    local row, col = R.AnchorFromPoint(id, x, y)
    h.row, h.col = row, col
    local piece = Logic().PIECES[id]
    local onBoard = row >= 1 and col >= 1 and row + piece.h - 1 <= SIZE and col + piece.w - 1 <= SIZE
    if onBoard then
        -- Über der Tafel rastet die Form ein: nur die Vorschau zeigt sie (gültig oder rot).
        self._drag:Hide()
        self:ShowPreview(h.slot, row, col)
    else
        self:ClearPreview()
        self._drag:ClearAllPoints()
        self._drag:SetPoint("CENTER", self._canvas, "CENTER", x, y + CFG.drag_lift)
        self._drag:Show()
    end
end

function R:OnSlotDown(slot, button)
    if button == "RightButton" then self:CancelHeld(); return end
    if button ~= "LeftButton" or not self:_CanInteract() then return end
    if self.held and self.held.slot == slot and self.held.mode ~= "press" then
        self:CancelHeld()   -- erneuter Klick auf die Ablage bricht ab (GDD §10.1)
        return
    end
    self:PickUp(slot, "press")
end

function R:OnSlotUp(slot, button)
    local h = self.held
    if button ~= "LeftButton" or not h or h.mode ~= "press" or h.slot ~= slot then return end
    local x, y = self:PointerPos()
    local dx, dy = x - (h.downX or x), y - (h.downY or y)
    if dx * dx + dy * dy < CFG.click_tolerance * CFG.click_tolerance and self._slots[slot]:IsMouseOver() then
        h.mode = "click"
        self._catcher:Show()
        return
    end
    self:_Follow()
    self:DropHeld()
end

--- Gehaltene Form am aktuellen Anker ablegen; ungültig → Ton, Form zurück (Maus) bzw. bleibt (Pad).
function R:DropHeld()
    local h = self.held
    if not h or not self:_CanInteract() then return false end
    if h.mode ~= "pad" then self:_Follow() end
    local id = self:_SlotId(h.slot)
    local piece = id > 0 and Logic().PIECES[id]
    local onBoard = piece and h.row and h.row >= 1 and h.col >= 1 and h.row + piece.h - 1 <= SIZE
        and h.col + piece.w - 1 <= SIZE
    if piece and onBoard and Engine():CanPlace(h.slot, h.row, h.col) then
        local slot, row, col = h.slot, h.row, h.col
        self.padRow, self.padCol = row, col
        self:_ReleaseHeld()
        return Engine():HandlePlace(slot, row, col)
    end
    if onBoard or h.mode == "pad" then
        Engine():PlayCue("Invalid")
        self:_FlashInvalid(h)
    end
    if h.mode ~= "pad" then self:CancelHeld() end
    return false
end

function R:_FlashInvalid(h)
    local id = self:_SlotId(h.slot)
    if id == 0 then return end
    for _, p in ipairs(Logic().PIECES[id].cells) do
        local r, c = h.row + p[1], h.col + p[2]
        if r >= 1 and c >= 1 and r <= SIZE and c <= SIZE then
            local x, y = R.CellCenter(r, c)
            Fx():Glow(x, y, CFG.cell, CFG.cell * 1.3, CFG.color_invalid, CFG.t_invalid, nil, 0.8)
        end
    end
end

function R:_ReleaseHeld()
    local h = self.held
    self.held = nil
    ArcadiaNexus.GameLoop.StopAnimation(self._follow)
    self._drag:Hide()
    self._catcher:Hide()
    self:ClearPreview()
    return h
end

--- Gehaltene Form zurück in die Ablage. silent: ohne Neuzeichnen (beim Verbergen).
function R:CancelHeld(silent)
    local h = self:_ReleaseHeld()
    if h and not silent and Engine().board then
        self:DrawSlot(h.slot, self:_SlotId(h.slot), self:_Playable(h.slot))
        self:UpdateSlotSelection()
    end
end

function R:_SlotTooltip(btn)
    local L = Loc()
    if not btn._id or btn._id == 0 or self.held then return end
    GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
    GameTooltip:SetText(string.format(L.tray_tt_title, btn._idx))
    GameTooltip:AddLine(L.tray_tt_body, 1, 1, 1, true)
    if not self:_Playable(btn._idx) then GameTooltip:AddLine(L.tray_tt_blocked, 1, 0.4, 0.35, true) end
    GameTooltip:Show()
end

-- ============================================================
-- Tastatur und Gamepad (GDD §10.2)
-- ============================================================
local PAD_KEYS = { UP = true, DOWN = true, LEFT = true, RIGHT = true, SPACE = true, BACKSPACE = true, TAB = true,
    ["1"] = true, ["2"] = true, ["3"] = true }

function R:IsPadKey(key) return PAD_KEYS[key] == true end

function R:_NextSlot(from, dir)
    for step = 1, 3 do
        local i = (from - 1 + dir * step) % 3 + 1
        if self:_SlotId(i) > 0 then return i end
    end
    return from
end

local DIRS = { UP = { -1, 0 }, DOWN = { 1, 0 }, LEFT = { 0, -1 }, RIGHT = { 0, 1 } }

function R:PadInput(key, down)
    if not self:IsPadKey(key) then return false end
    if self.state ~= "PLAYING" or Engine().state ~= "PLAYING" then return false end
    if not down then return true end
    local h = self.held
    if h and h.mode == "press" then
        if key == "BACKSPACE" then self:CancelHeld() end
        return true
    end
    self._padActive = true
    local digit = tonumber(key)
    if digit then
        if self:_SlotId(digit) > 0 then
            if h then self:_SwitchHeld(digit) else self:PickUp(digit, "pad") end
        end
    elseif DIRS[key] then
        if h then
            if h.mode == "click" then self:_ToPad() end
            local id = self:_SlotId(h.slot)
            local r, c = R.ClampAnchor(id, (h.row or 1) + DIRS[key][1], (h.col or 1) + DIRS[key][2])
            h.row, h.col = r, c
            self:ShowPreview(h.slot, r, c)
        else
            local dir = (key == "UP" or key == "LEFT") and -1 or 1
            self.cursorSlot = self:_NextSlot(self.cursorSlot, dir)
        end
    elseif key == "TAB" then
        if h then self:_SwitchHeld(self:_NextSlot(h.slot, 1)) else self.cursorSlot = self:_NextSlot(self.cursorSlot, 1) end
    elseif key == "SPACE" then
        if h then
            if h.mode == "click" then self:_ToPad() end
            self:DropHeld()
        else
            if self:_SlotId(self.cursorSlot) == 0 then self.cursorSlot = self:_NextSlot(self.cursorSlot, 1) end
            self:PickUp(self.cursorSlot, "pad")
        end
    elseif key == "BACKSPACE" then
        if h then self:CancelHeld() end
    end
    self:UpdateSlotSelection()
    return true
end

--- Klick-Modus auf Tasten umstellen: Anker auf die Tafel klemmen, Zeiger nicht mehr folgen.
function R:_ToPad()
    local h = self.held
    if not h then return end
    local id = self:_SlotId(h.slot)
    h.mode = "pad"
    ArcadiaNexus.GameLoop.StopAnimation(self._follow)
    self._drag:Hide()
    self._catcher:Hide()
    h.row, h.col = R.ClampAnchor(id, h.row or self.padRow, h.col or self.padCol)
    self._previewKey = nil
    self:ShowPreview(h.slot, h.row, h.col)
end

function R:_SwitchHeld(slot)
    local h = self.held
    if not h or slot == h.slot or self:_SlotId(slot) == 0 then return end
    local mode = h.mode == "click" and "click" or "pad"
    self:PickUp(slot, mode)
end

-- ============================================================
-- Zustände und Ereignisse
-- ============================================================
function R:_StopEffects()
    if self._fxGuard then self._fxGuard:Cancel() end
    Fx():CancelAll()
    if self._board then
        self._board:ClearAllPoints()
        self._board:SetPoint("CENTER", self._canvas, "CENTER", CFG.board_ofs_x, CFG.board_ofs_y)
    end
    if self._comboGlow then self._comboGlow:SetAlpha(0) end
    if self._bestGlow then self._bestGlow:SetAlpha(0) end
    for _, b in ipairs(self._slots or {}) do b.content:SetAlpha(1) end
end

function R:_ApplyOptions()
    local S = ArcadiaNexus.RP_Settings
    Fx():SetOptions(S:Get("reducedMotion"), S:Get("particles"))
end

function R:EnterIdleState()
    self:CancelHeld(true)
    self:_StopEffects()
    self.state = "IDLE"
    self._padActive, self._runBest = false, nil
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    ArcadiaNexus.UI.HideChoicePopup(self._dialogHost)
    self._dim:Hide()
    self._dim:SetAlpha(0)
    self:DrawBoard(nil)
    self:DrawTray(nil)
    self:_SetPlayAreaShown(false)
    self:RefreshControls()
end

function R:OnGameStarted(view)
    self:CancelHeld(true)
    self:_StopEffects()
    self:_ApplyOptions()
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    ArcadiaNexus.UI.HideChoicePopup(self._dialogHost)
    self.state = "PLAYING"
    self._padActive = false
    self._runBest = view.best
    self.cursorSlot = self:_NextSlot(0, 1)
    self.padRow, self.padCol = 3, 3
    self._dim:Hide()
    self._dim:SetAlpha(0)
    self:_SetPlayAreaShown(true)
    self:DrawBoard(view)
    self:DrawTray(view)
    self:UpdateHud(view)
    self:RefreshControls()
end

--- Zug ausgeführt: Tafel sofort auf den Endstand, Effekte darüber (GDD §5.4).
function R:OnPlaced(ev, view)
    if self.state ~= "PLAYING" then return end
    local before = view.score - ev.gained
    self:DrawBoard(view)
    self:DrawTray(view)
    local passedBest = (self._runBest or 0) > 0 and before <= self._runBest and view.score > self._runBest
    if view.score > (self._runBest or 0) then self._runBest = view.score end
    self:UpdateHud(view, before)
    self:_AnimatePlace(ev)
    if ev.k > 0 then self:_AnimateClear(ev) end
    if ev.refilled then self:_AnimateOffer() end
    if passedBest then
        Fx():Tween(CFG.t_highscore, function(p) R._bestGlow:SetAlpha(0.8 * (1 - p)) end,
            function() R._bestGlow:SetAlpha(0) end)
    end
    if self:_SlotId(self.cursorSlot) == 0 then
        self.cursorSlot = self:_NextSlot(self.cursorSlot, 1)
    end
    self:UpdateSlotSelection()
end

function R:_AnimatePlace(ev)
    local col = Color(ev.family)
    local sx, sy, n = 0, 0, 0
    local cleared = {}
    for _, p in ipairs(ev.cleared) do cleared[p[1] * 16 + p[2]] = true end
    for _, p in ipairs(ev.placed) do
        local x, y = R.CellCenter(p[1], p[2])
        sx, sy, n = sx + x, sy + y, n + 1
        if not cleared[p[1] * 16 + p[2]] then
            Fx():Glow(x, y, CFG.cell * 0.9, CFG.cell * 1.25, col, CFG.t_place)
        end
    end
    local L = Loc()
    local cx, cy = sx / n, sy / n
    Fx():Float("+" .. ArcadiaNexus.Format.Score(ev.gained), cx, cy + 10, CFG.color_score, CFG.t_points + 0.25)
    if ev.k >= 2 then
        Fx():Float(string.format(L.float_multi, ev.k), cx, cy - 18, CFG.color_clear, CFG.t_multi + 0.3, 0.05,
            "GameFontNormalHuge")
    end
    if ev.k > 0 and ev.combo >= 2 then
        Fx():Float(string.format(L.float_combo, ev.combo, R.MultText(ev.parts.mult2)), CFG.hud_x, CFG.hud_combo_y - 64,
            CFG.color_combo, CFG.t_combo + 0.4)
        Fx():Tween(CFG.t_combo, function(p) R._comboGlow:SetAlpha(0.9 * (1 - p)) end,
            function() R._comboGlow:SetAlpha(0) end)
    end
    if ev.empty then
        Fx():Float(string.format(L.float_board, ev.parts.bonus), CFG.board_ofs_x, CFG.board_ofs_y + 40,
            CFG.color_bonus, CFG.t_multi + 0.6, 0.1, "GameFontNormalHuge")
    end
end

function R:_AnimateClear(ev)
    local dur = ev.k >= 2 and CFG.t_multi or CFG.t_clear
    local cc = CFG.color_clear
    local perCell = (ev.k >= 2 and CFG.sparks_per_cell + 1 or CFG.sparks_per_cell)
    for i, p in ipairs(ev.cleared) do
        local x, y = R.CellCenter(p[1], p[2])
        local delay = math.min(0.12, (i - 1) * 0.006)
        Fx():Ghost(x, y, CFG.cell, Color(p[3]), dur, delay)
        Fx():Glow(x, y, CFG.cell, CFG.cell * 1.6, cc, dur, delay, 0.7)
        Fx():Burst(x, y, Color(p[3]), perCell, dur, delay)
    end
    if ev.k >= 3 and not Fx().reduced then
        local amp = CFG.shake
        Fx():Tween(CFG.t_multi, function(q)
            local off = math.sin(q * math.pi * 6) * amp * (1 - q)
            R._board:ClearAllPoints()
            R._board:SetPoint("CENTER", R._canvas, "CENTER", CFG.board_ofs_x + off, CFG.board_ofs_y)
        end, function()
            R._board:ClearAllPoints()
            R._board:SetPoint("CENTER", R._canvas, "CENTER", CFG.board_ofs_x, CFG.board_ofs_y)
        end)
    end
end

function R:_AnimateOffer()
    for i, b in ipairs(self._slots) do
        b.content:SetAlpha(0)
        Fx():Tween(CFG.t_offer, function(p) b.content:SetAlpha(p) end, function() b.content:SetAlpha(1) end,
            (i - 1) * 0.05)
    end
end

function R:OnGameOver(view, data)
    self:CancelHeld(true)
    self.state = "FINISHED"
    self:UpdateHud(view)
    self:DrawTray(view)
    self._dim:Show()
    Fx():Tween(CFG.t_gameover, function(p) R._dim:SetAlpha(0.45 * p) end, function() R._dim:SetAlpha(0.45) end)
    self:RefreshControls()
    local runId = Engine().runId
    self._fxGuard:After(Fx():Dur(CFG.t_gameover) + CFG.t_result_delay, function()
        if Engine().state == "FINISHED" and Engine().runId == runId and R.frame:IsShown() then
            R:ShowResult(view, data)
        end
    end)
end

function R:ShowResult(view, data)
    local UI, L, F = ArcadiaNexus.UI, Loc(), ArcadiaNexus.Format
    local st = view.stats
    UI.ShowArcadeResult(self._dialogHost, {
        title = L.result_title, subtitle = string.format(L.result_sub, st.pieces, st.lines),
        gameId = GAME_ID, difficulty = "normal", result = "LOSS", score = view.score,
        highscore = Engine():GetBest(), newHighscore = data and data.newHighscore,
        xp = data and data.awardedXP or 0, gold = data and data.awardedGold or 0,
        lines = {
            string.format(L.result_combo, st.bestCombo), string.format(L.result_multi, st.bestMulti),
            string.format(L.result_clears, st.boardClears),
            string.format(L.result_time, F.SecondsMMSS((data and data.stats and data.stats.seconds) or 0)),
        },
        L = L,
        onRetry = function()
            Engine():SaveAndPause()
            R:StartNew()
        end,
        onExit = function() Engine():SaveAndPause() end,
    })
end

function R:OnResultFailed()
    self:CancelHeld(true)
    self.state = "RESULT_PENDING"
    self:RefreshControls()
    local L = Loc()
    ArcadiaNexus.UI.ShowArcadeResult(self._dialogHost, {
        title = L.result_pending, subtitle = L.result_retry, hideHighscore = true,
        buttons = {
            { label = L.btn_retry_result, onClick = function() Engine():RetryResult() end },
            { label = L.btn_pause, onClick = function() Engine():SaveAndPause() end },
        },
    })
end

-- [GAMEHUB_REGISTERED]
ArcadiaNexus.RegisterGame({
    save      = { slots = 1 },
    id        = GAME_ID,
    lifecycle = { leave = "SaveAndPause" },
    -- Gamepad und Tastatur (GDD §10.2): Aktionen senden dieselben Tasten wie die Tastatur. Ablage und Tafel sind
    -- keine Fokusziele; die Fokus-Navigation bleibt für Knöpfe und Dialoge.
    input = {
        actions = {
            { id = "UP",     key = "UP",        pad = "PADDUP",    labelKey = "pad_action_up" },
            { id = "DOWN",   key = "DOWN",      pad = "PADDDOWN",  labelKey = "pad_action_down" },
            { id = "LEFT",   key = "LEFT",      pad = "PADDLEFT",  labelKey = "pad_action_left" },
            { id = "RIGHT",  key = "RIGHT",     pad = "PADDRIGHT", labelKey = "pad_action_right" },
            { id = "PICK",   key = "SPACE",     pad = "PAD1",      labelKey = "pad_action_pick" },
            { id = "CANCEL", key = "BACKSPACE", pad = "PAD2",      labelKey = "pad_action_cancel" },
            { id = "NEXT",   key = "TAB",       pad = "PAD3",      labelKey = "pad_action_piece_next" },
        },
        send = function(key, down) ArcadiaNexus.RP_Renderer:PadInput(key, down) end,
        focus = {
            exclude = function(f) return f._rpPlay == true end,
        },
    },
    label     = "Rune Puzzle",
    renderer  = "RP_Renderer",
    engine    = "RP_Engine",
    container = "_rpContainer",
    category  = "DENKSPIELE",
    logo      = CFG.media.logo,
    addedIn   = "1.3.0",
    xp        = 10,
})

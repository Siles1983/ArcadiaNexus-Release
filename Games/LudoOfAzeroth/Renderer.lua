--[[
    Ludo of Azeroth – Renderer.lua
    Spielzeugladen: gemaltes Brett, geschnitzte Figuren, Holzwürfel, Spielzeugmacherin. Lagen der Felder: Positions.lua.
    Konzept: docs/GDD/LudoOfAzeroth/01_GDD.md
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.LOA_Renderer = {}
local R = ArcadiaNexus.LOA_Renderer

local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\LudoOfAzeroth\\assets\\"
local LOGO   = ASSETS .. "loa_logo"
local FONT   = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- Maße in Spiel-px. Lagen im Fenster gelten ab der Ecke oben links der Öffnung (560 × 436).
local CFG = {
    canvas_w = 600, canvas_h = 498,
    field_x  = 20,  field_y  = 36, field_w = 560, field_h = 436,
    frame_w  = 620, frame_h  = 514,
    head_y   = 236,                        -- Kopfzeile, ab Mitte der Leinwand
    logo_w   = 300, logo_h   = 300, logo_x = 217, logo_y = 218,

    disc     = 36,                         -- Bild eines Felds
    piece    = 40,  lift     = 4,          -- Figur steht so viel über der Feldmitte
    ring     = 1.15, raise   = 2,          -- ziehbare Figur: Ring um den Sockel, leicht angehoben
    hit      = 38,
    arrow    = 32,  arrow_bob = 4, arrow_min_y = 20,
    max_pieces = 16,

    side_x   = 495,                        -- Mitte der rechten Spalte
    turn_y1  = 23,  turn_y2  = 41,
    score_y  = 108, score_step = 21, score_icon = 20, score_icon_x = 464, score_text_x = 505,
    dice     = 72,  dice_glow = 118,
    tries_y1 = 246, tries_y2 = 258,
    host_y   = 425, host     = 130,        -- Tischkante der Spielzeugmacherin

    step_hop = 6,   start_hop = 14,        -- Sprunghöhe je Feld und aus dem Haus
    dust_t   = 0.45, dust    = 60,
    glow_t   = 0.70, glow    = 90,
    mood_t   = 1.5,  result_t = 0.8,
    breath   = 0.02, breath_t = 3.2,

    dd_w = 120, btn_w = 144, btn_h = 32,
}

-- Figuren derselben Farbe auf einem Feld: Größe, Klickfläche, Versatz
local PAIR = { size = 32, hit_w = 18, hit_h = 32, { -9, 0 }, { 9, 0 } }
local QUAD = { size = 22, hit_w = 18, hit_h = 18, { -9, -9 }, { 9, -9 }, { -9, 9 }, { 9, 9 } }
local STACK = { { size = CFG.piece, hit_w = CFG.hit, hit_h = CFG.hit, { 0, 0 } }, PAIR, QUAD, QUAD }

local START = { 31, 1, 21, 11 }            -- Startfeld je Volk auf dem Weg
local PRELOAD = { "loa_host_cheer", "loa_host_sad", "loa_arrow", "loa_arrow_hit", "loa_ring", "loa_fx_glow", "loa_fx_dust",
    "loa_dice_1", "loa_dice_2", "loa_dice_3", "loa_dice_4", "loa_dice_5", "loa_dice_6" }

R.frame           = nil
R._canvas         = nil
R._fieldFrame     = nil
R._boardLayer     = nil
R._playLayer      = nil
R._logoTex        = nil
R._diceBtn        = nil
R._diceTex        = nil
R._pieceModels    = {}
R._pieceHitBtns   = {}
R._highlights     = {}
R.state           = "IDLE"
R._game           = nil
R._running        = false
R._initialized    = false
R._controlsFrame  = nil
R._startBtn       = nil
R._colorDropdown  = nil
R._countDropdown  = nil
R._lastColor      = nil
R._lastAiCount    = nil

local _moodGuard   = ArcadiaNexus.TimerGuard.New()
local _resultGuard = ArcadiaNexus.TimerGuard.New()

local function L()
    return ArcadiaNexus.GetLocaleTable("LOA")
end

local function Theme()
    return ArcadiaNexus.LOA_Themes:GetTheme()
end

local function SetArt(tex, name) tex:SetTexture(ASSETS .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

local function Label(parent, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetFont(FONT, size, "")
    if color then fs:SetTextColor(color[1], color[2], color[3]) end
    return fs
end

-- ============================================================
-- Init
-- ============================================================
function R:Init()
    if self._initialized then return end
    self._initialized = true
    self:_EnsureBuilt()
    self:EnterIdleState()
end

function R:_EnsureBuilt()
    self:_CreateMainFrame()
    if not self.frame then return end

    self:_CreateFieldFrame()
    self:_CreateBoard()
    self:_CreatePiecePool()
    self:_CreateDiceButton()
    self:_CreateSigns()
    self:_CreateHost()
    self:_CreateBorder()
    self:_CreateControls()
    self:_CreateSlots()
end

--- Felder, Figuren und Pfeil; Theke und Spielzeugmacherin bleiben auch in der Startansicht stehen.
function R:_SetBoardVisible(visible)
    if self._boardLayer then self._boardLayer:SetShown(visible) end
end

function R:_SetLogoVisible(visible)
    if self._logoTex then self._logoTex:SetShown(visible) end
end

function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end

    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_LOA_Container",
        designW   = CFG.canvas_w,
        designH   = CFG.canvas_h,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    ArcadiaNexus._loaContainer = f

    f:SetScript("OnShow", function() R:_EnsureBuilt() end)
    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide("LOA", ArcadiaNexus.LOA_Engine, function(E)
            if E.activeGame then
                E:SaveAndPause()
            end
        end)
    end)
end

function R:_CreateFieldFrame()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    -- Vorab laden: einmal verdeckt hinter der deckenden Theke, so wartet kein Wechsel auf eine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "loa_table", 0):SetAllPoints(field)

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo_w, h = CFG.logo_h, x = CFG.logo_x - CFG.field_w / 2, y = CFG.field_h / 2 - CFG.logo_y,
    })

    -- Namen der Völker auf den Schildchen über und unter den Häusern
    local Pos, board = ArcadiaNexus.LOA_Positions, ArcadiaNexus.LOA_Board
    for color = 1, 4 do
        local a, b = Pos:GetBase(color, 1), Pos:GetBase(color, 2)
        local fs = Label(field, 12, Theme().text[color])
        fs:SetPoint("CENTER", field, "TOPLEFT", (a.x + b.x) / 2, -Pos:Cell(1, color <= 2 and 1 or 11).y)
        fs:SetText(board:GetFactionName(color))
    end
end

--- 72 Felder. Start-, Ziel- und Hausfelder sind grau gemalt und werden in der Volksfarbe getönt.
function R:_CreateBoard()
    if self._boardLayer then return end
    local field = self._fieldFrame
    local board = CreateFrame("Frame", nil, field)
    board:SetAllPoints(field)
    board:SetFrameLevel(field:GetFrameLevel() + 1)
    self._boardLayer = board

    local Pos, tints = ArcadiaNexus.LOA_Positions, Theme().fields
    self._discs = {}
    local function Disc(name, pos, color)
        local tex = Art(board, "BACKGROUND", name)
        tex:SetSize(CFG.disc, CFG.disc)
        tex:SetPoint("CENTER", board, "TOPLEFT", pos.x, -pos.y)
        if color then tex:SetVertexColor(tints[color][1], tints[color][2], tints[color][3]) end
        self._discs[#self._discs + 1] = tex
        return tex
    end

    local startOf = {}
    for color, index in ipairs(START) do startOf[index] = color end
    for i = 1, 40 do
        local color, pos = startOf[i], Pos:GetMain(i)
        local tex = Disc(color and "loa_field_start" or "loa_field", pos, color)
        if color then                      -- Der gemalte Pfeil zeigt nach oben, im Spiel in Laufrichtung.
            local ahead = Pos:GetMain(i % 40 + 1)
            tex:SetRotation(math.atan2(pos.x - ahead.x, pos.y - ahead.y))
        end
    end
    for color = 1, 4 do
        for slot = 1, 4 do
            Disc("loa_field_goal", Pos:GetHome(color, slot), color)
            Disc("loa_field_house", Pos:GetBase(color, slot), color)
        end
    end

    local layer = CreateFrame("Frame", nil, board)
    layer:SetAllPoints(board)
    layer:SetFrameLevel(board:GetFrameLevel() + 1)
    self._playLayer = layer

    -- Staub und Schein liegen über allen Figuren
    local fx = CreateFrame("Frame", nil, layer)
    fx:SetAllPoints(layer)
    fx:SetFrameLevel(layer:GetFrameLevel() + 40)
    self._fxFrame = fx
    self._fx = {}
    for kind, name in pairs({ dust = "loa_fx_dust", glow = "loa_fx_glow" }) do
        local holder = CreateFrame("Frame", nil, fx)
        holder:SetSize(CFG[kind], CFG[kind])
        holder:EnableMouse(false)
        holder:Hide()
        holder.tex = Art(holder, "ARTWORK", name)
        holder.tex:SetPoint("CENTER", holder, "CENTER", 0, 0)
        self._fx[kind] = holder
    end
    self._fx.glow.tex:SetBlendMode("ADD")
end

function R:_CreatePiecePool()
    if #self._pieceModels > 0 then return end
    local layer = self._playLayer
    for i = 1, CFG.max_pieces do
        local piece = CreateFrame("Frame", nil, layer)
        piece:EnableMouse(false)
        piece:Hide()
        piece.ring = Art(piece, "BACKGROUND", "loa_ring")
        piece.ring:SetPoint("CENTER", piece, "CENTER", 0, 0)
        piece.ring:Hide()
        piece.art = Art(piece, "ARTWORK")
        self._pieceModels[i] = piece

        local hit = CreateFrame("Button", nil, layer)
        hit:EnableMouse(true)
        hit:Hide()
        hit.hl = piece.ring                -- Marke für den Gamepad-Fokus: sichtbar = ziehbar
        self._pieceHitBtns[i] = hit
    end
end

function R:_CreateDiceButton()
    if self._diceBtn then return end
    local field = self._fieldFrame
    local btn = CreateFrame("Button", nil, field)
    btn:SetSize(CFG.dice, CFG.dice)
    btn:SetFrameLevel(field:GetFrameLevel() + 3)
    self:PositionAtFrame(btn, ArcadiaNexus.LOA_Positions:GetDice())
    btn:Hide()

    -- Goldener Schein: Der Würfel wartet auf dich.
    local glow = Art(btn, "BACKGROUND", "loa_fx_glow")
    glow:SetSize(CFG.dice_glow, CFG.dice_glow)
    glow:SetPoint("CENTER", btn, "CENTER", 0, 0)
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 0.72, 0.28)
    glow:SetAlpha(0.55)
    glow:Hide()
    self._diceGlow = glow

    local tex = Art(btn, "ARTWORK")
    tex:SetSize(CFG.dice, CFG.dice)
    tex:SetPoint("CENTER", btn, "CENTER", 0, 0)
    self._diceTex = tex

    btn:SetScript("OnClick", function() ArcadiaNexus.LOA_Engine:HandleRollClick() end)
    btn:SetScript("OnEnter", function() glow:SetAlpha(0.9) end)
    btn:SetScript("OnLeave", function() glow:SetAlpha(0.55) end)
    self._diceBtn = btn
end

--- Die Schilder sind in der Theke gemalt, hier kommen nur Schrift und kleine Figuren darauf.
function R:_CreateSigns()
    if self._signs then return end
    local field = self._fieldFrame
    local signs = CreateFrame("Frame", nil, field)
    signs:SetAllPoints(field)
    signs:SetFrameLevel(field:GetFrameLevel() + 2)
    signs:Hide()
    self._signs = signs

    local cream = { 0.94, 0.88, 0.75 }
    local function Line(size, y)
        local fs = Label(signs, size, cream)
        fs:SetPoint("CENTER", signs, "TOPLEFT", CFG.side_x, -y)
        return fs
    end
    self._whoFS     = Line(13, CFG.turn_y1)
    self._factionFS = Line(13, CFG.turn_y2)
    self._triesFS   = Line(11, CFG.tries_y1)
    self._sixesFS   = Line(11, CFG.tries_y2)

    self._scoreRows = {}
    for i = 1, 4 do
        local icon = Art(signs, "ARTWORK")
        icon:SetSize(CFG.score_icon, CFG.score_icon)
        self._scoreRows[i] = { icon = icon, fs = Label(signs, 14) }
    end
end

--- Gemalter Rahmen aus lackiertem Spielzeugholz, darin die Kopfzeile.
function R:_CreateBorder()
    if self._borderFrame then return end
    local canvas = self._canvas
    local bf = CreateFrame("Frame", nil, canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(self._fxFrame:GetFrameLevel() + 5)
    self._borderFrame = bf

    Art(bf, "ARTWORK", "loa_frame"):SetAllPoints(bf)

    self._headFS = Label(bf, 15, { 0.94, 0.88, 0.75 })
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w)
end

-- ============================================================
-- SPIELZEUGMACHERIN
-- ============================================================
function R:_CreateHost()
    if self._hostFrame then return end
    local field = self._fieldFrame
    local f = CreateFrame("Frame", nil, field)
    f:SetSize(CFG.host, CFG.host)
    f:SetPoint("BOTTOM", field, "TOPLEFT", CFG.side_x, -CFG.host_y)
    f:SetFrameLevel(field:GetFrameLevel() + 2)
    self._hostFrame = f
    self._host = Art(f, "ARTWORK")
    self._host:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
    self._host:SetSize(CFG.host, CFG.host)
    self:_UpdateMood()
end

--- Ausgang der Partie vor kurzer Regung, sonst gemütlich.
function R:_UpdateMood()
    local mood = self._endMood or self._reaction or "calm"
    if mood == self._mood then return end
    self._mood = mood
    SetArt(self._host, "loa_host_" .. mood)
end

function R:_React(mood)
    _moodGuard:Cancel()
    self._reaction = mood
    self:_UpdateMood()
    _moodGuard:After(CFG.mood_t, function()
        R._reaction = nil
        R:_UpdateMood()
    end)
end

function R:_ResetMood()
    _moodGuard:Cancel()
    self._endMood, self._reaction = nil, nil
    self:_UpdateMood()
end

--- Atmen in der Startansicht: Das Bild hängt an der Unterkante, darum bleibt die Tischkante stehen.
function R:_SetBreath(on)
    ArcadiaNexus.GameLoop.StopAnimation(self._hostFrame)
    self._host:SetHeight(CFG.host)
    if not on then return end
    local t = 0
    ArcadiaNexus.GameLoop.Animate(self._hostFrame, function(dt)
        t = (t + dt) % CFG.breath_t
        self._host:SetHeight(CFG.host * (1 + CFG.breath * (1 - math.cos(t / CFG.breath_t * 2 * math.pi)) / 2))
    end)
end

-- ============================================================
-- STAUB UND SCHEIN – laufen neben den Schritten, sperren nichts
-- ============================================================
function R:_PlayFx(kind, pos, color)
    local holder, size, dur = self._fx[kind], CFG[kind], CFG[kind .. "_t"]
    self:PositionAtFrame(holder, { x = pos.x, y = pos.y - CFG.lift })
    if color then holder.tex:SetVertexColor(color[1], color[2], color[3]) end
    local t = 0
    local function Draw()
        local u = math.min(1, t / dur)
        local s = size * (0.45 + 0.55 * math.sin(u * math.pi / 2))
        holder.tex:SetSize(s, s)
        holder:SetAlpha(u < 0.35 and 1 or (1 - u) / 0.65)
    end
    Draw()
    holder:Show()
    ArcadiaNexus.GameLoop.Animate(holder, function(dt)
        t = t + dt
        Draw()
        if t >= dur then holder:Hide(); return false end
    end)
end

function R:_StopFx()
    for _, holder in pairs(self._fx) do
        ArcadiaNexus.GameLoop.StopAnimation(holder)
        holder:Hide()
    end
end

-- ============================================================
-- DEV-LESESCHNITTSTELLE (PLAN_DEVMODE Schritt 6)
-- Das Positions-Overlay liegt im Dev-Addon (ArcadiaNexusEditors/Dev/LudoOverlay.lua) und liest nur hierüber.
-- Vertrag (bleibt bei Umbauten stabil, Test _tools/tests/ludo_renderer.lua):
--   R:DevView() → nil ohne Spielfeld oder Positionstabelle, sonst
--   { field = Spielfeld-Frame, state = "IDLE"|…, colors = { [1..4] = {r,g,b} },
--     points = { { kind = "main"|"home"|"base"|"dice", color = 1..4|nil, index = n|nil, x, y }, … } }
--   x/y in Spielfeld-Koordinaten (TOPLEFT, y nach unten). Jeder Aufruf liefert neue Tabellen.
--   Für Brett/Logo im Leerlauf nutzt das Overlay R:_SetBoardVisible(bool) und R:_SetLogoVisible(bool).
-- ============================================================
function R:DevView()
    local Pos = ArcadiaNexus.LOA_Positions
    if not self._fieldFrame or not Pos then return nil end
    local view = { field = self._fieldFrame, state = self.state, colors = {}, points = {} }
    local function add(kind, color, index, pos)
        if pos then
            view.points[#view.points + 1] = { kind = kind, color = color, index = index, x = pos.x, y = pos.y }
        end
    end
    for i = 1, 40 do add("main", nil, i, Pos:GetMain(i)) end
    local theme = ArcadiaNexus.LOA_Themes and ArcadiaNexus.LOA_Themes:GetTheme()
    local colors = theme and theme.colors
    for c = 1, 4 do
        local col = colors and colors[c] or { 1, 1, 1 }
        view.colors[c] = { col[1], col[2], col[3] }
        for s = 1, 4 do
            add("home", c, s, Pos:GetHome(c, s))
            add("base", c, s, Pos:GetBase(c, s))
        end
    end
    add("dice", nil, nil, Pos:GetDice())
    return view
end

-- ============================================================
-- Positionierung
-- ============================================================
function R:PositionAtFrame(frame, pos)
    if not frame or not pos then return end
    if frame._loaPosX == pos.x and frame._loaPosY == pos.y then return end
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", pos.x, -pos.y)
    frame._loaPosX = pos.x
    frame._loaPosY = pos.y
end

function R:_PieceSlot(playerID, pieceIdx)
    return (tonumber(playerID) - 1) * 4 + pieceIdx
end

--- Lage und Größe aller Figuren. Wer weiter unten steht, liegt vorn.
function R:_Layout(game)
    local Pos = ArcadiaNexus.LOA_Positions
    local list, groups, bySlot = {}, {}, {}
    for playerID = 1, game.playerCount or 2 do
        local player = game.players[playerID]
        for pieceIdx, piece in ipairs(player and player.pieces or {}) do
            local pos = Pos:GetPixelPos(player.colorIdx, piece.relPos, pieceIdx)
            if pos then
                local item = { slot = self:_PieceSlot(playerID, pieceIdx), pieceIdx = pieceIdx, playerID = player.id,
                    color = player.colorIdx, pos = pos }
                local key = item.color .. ":" .. pos.x .. ":" .. pos.y
                groups[key] = groups[key] or {}
                table.insert(groups[key], item)
                list[#list + 1] = item
                bySlot[item.slot] = item
            end
        end
    end
    for _, group in pairs(groups) do
        local stack = STACK[#group]
        for i, item in ipairs(group) do
            item.x, item.y = item.pos.x + stack[i][1], item.pos.y - CFG.lift + stack[i][2]
            item.size, item.hit_w, item.hit_h = stack.size, stack.hit_w, stack.hit_h
        end
    end
    table.sort(list, function(a, b)
        if a.y ~= b.y then return a.y < b.y end
        return a.slot < b.slot
    end)
    return list, bySlot
end

function R:_PlacePiece(slot, x, y, size)
    local piece = self._pieceModels[slot]
    if piece._size ~= size then
        piece._size = size
        piece:SetSize(size, size)
        piece.art:SetSize(size, size)
        piece.ring:SetSize(size * CFG.ring, size * CFG.ring)
    end
    local pos = { x = x, y = y }
    self:PositionAtFrame(piece, pos)
    self:PositionAtFrame(self._pieceHitBtns[slot], pos)
end

function R:_SetRaised(slot, raised)
    local piece = self._pieceModels[slot]
    piece.ring:SetShown(raised)
    piece.art:ClearAllPoints()
    piece.art:SetPoint("CENTER", piece, "CENTER", 0, raised and CFG.raise or 0)
end

function R:RenderAllPieces(game)
    if not game then return end
    local list, bySlot = self:_Layout(game)
    local base = self._playLayer:GetFrameLevel()
    for rank, item in ipairs(list) do
        local piece, hit = self._pieceModels[item.slot], self._pieceHitBtns[item.slot]
        hit.pieceIdx, hit.playerID = item.pieceIdx, item.playerID
        hit:SetSize(item.hit_w, item.hit_h)
        self:_PlacePiece(item.slot, item.x, item.y, item.size)
        if piece._color ~= item.color then
            piece._color = item.color
            SetArt(piece.art, "loa_piece_" .. item.color)
        end
        self:_SetRaised(item.slot, piece.ring:IsShown())
        piece:SetFrameLevel(base + rank)
        hit:SetFrameLevel(base + 20 + rank)
        piece:Show()
        hit:Show()
    end
    for slot = 1, CFG.max_pieces do
        if not bySlot[slot] then
            self._pieceModels[slot]:Hide()
            self._pieceHitBtns[slot]:Hide()
        end
    end
end

--- Anklickbar ist der Würfel nur, wenn du würfeln darfst; dann leuchtet er.
function R:_SetDiceReady(ready)
    self._diceBtn:EnableMouse(ready)
    self._diceGlow:SetShown(ready)
end

function R:ShowValidMoveHighlights(game)
    self:ClearHighlights()
    if not game or game.phase ~= "move" or game.pending or game.current ~= game.humanID then return end
    for _, move in ipairs(ArcadiaNexus.LOA_Logic:GetValidMoves(game)) do
        local idx = move.pieceIdx
        local slot = self:_PieceSlot(game.current, idx)
        local hit = self._pieceHitBtns[slot]
        self:_SetRaised(slot, true)
        self._highlights[#self._highlights + 1] = slot
        hit:SetScript("OnClick", function() ArcadiaNexus.LOA_Engine:HandlePieceClick(idx) end)
        hit:SetScript("OnEnter", function() self:ShowTarget(game, idx) end)
        hit:SetScript("OnLeave", function()
            self:_HideTarget()
            self:UpdateStatus(game)
        end)
    end
end

function R:ClearHighlights()
    for _, slot in ipairs(self._highlights) do
        self:_SetRaised(slot, false)
        local hit = self._pieceHitBtns[slot]
        hit:SetScript("OnClick", nil)
        hit:SetScript("OnEnter", nil)
        hit:SetScript("OnLeave", nil)
    end
    self._highlights = {}
    self:_HideTarget()
end

function R:_HideTarget()
    if self._targetBob then self._targetBob:Stop() end
    if self._target then self._target:Hide() end
end

--- Pfeil auf dem Zielfeld; würde dort ein Gegner geschlagen, ist er rot und gezackt.
function R:ShowTarget(game, index)
    local player = game.players[game.current]
    local piece = player.pieces[index]
    local dest = piece.relPos == 0 and 1 or piece.relPos + game.dice
    if not self._target then
        local frame = CreateFrame("Frame", nil, self._playLayer)
        frame:SetSize(CFG.arrow, CFG.arrow)
        frame:EnableMouse(false)
        frame:SetFrameLevel(self._playLayer:GetFrameLevel() + 38)
        self._target = frame
        self._targetTex = Art(frame, "ARTWORK")
        self._targetTex:SetAllPoints(frame)
        self._targetBob = ArcadiaNexus.GameLoop.Create(nil, self.frame)
    end
    local capture = ArcadiaNexus.LOA_Logic:WouldCapture(game, player, index, dest)
    SetArt(self._targetTex, capture and "loa_arrow_hit" or "loa_arrow")
    local pos = ArcadiaNexus.LOA_Positions:GetPixelPos(player.colorIdx, dest, index)
    local y = math.max(CFG.arrow_min_y, pos.y - CFG.arrow / 2)     -- Spitze auf der Feldmitte, nie in der Kopfzeile
    local elapsed = 0
    local function Place()
        local bob = (1 - math.cos(elapsed * 2 * math.pi / 0.65)) / 2 * CFG.arrow_bob
        self:PositionAtFrame(self._target, { x = pos.x, y = y - bob })
    end
    Place()
    self._target:Show()
    self._targetBob:Start(function(dt)
        elapsed = elapsed + dt
        Place()
    end)
    self:UpdateStatus(game, capture and L().target_capture or L().target_move)
end

-- ============================================================
-- Bewegung
-- ============================================================
function R:CancelMovement()
    if self._moveLoop then self._moveLoop:Stop() end
    self._motion, self._terminal = nil, nil
end

function R:StartMovement(game)
    self:CancelMovement()
    local m = game.motion
    if not m then self:RenderAllPieces(game); return end

    -- Ausgangslage: die Figur und die geschlagenen Gegner stehen noch auf ihren alten Feldern.
    local Pos = ArcadiaNexus.LOA_Positions
    local visual = ArcadiaNexus.LOA_Logic:Copy(game)
    visual.players[m.player].pieces[m.piece].relPos = m.from
    for _, c in ipairs(m.captured) do visual.players[c.player].pieces[c.piece].relPos = c.from end
    self:RenderAllPieces(visual)

    local _, from = self:_Layout(visual)
    local _, to = self:_Layout(game)
    local slot = self:_PieceSlot(m.player, m.piece)
    local color = game.players[m.player].colorIdx
    local path = { from[slot] }
    for i = 1, #m.route - 1 do
        local pos = Pos:GetPixelPos(color, m.route[i], m.piece)
        path[#path + 1] = { x = pos.x, y = pos.y - CFG.lift, size = CFG.piece }
    end
    path[#path + 1] = to[slot]

    local base = self._playLayer:GetFrameLevel()
    self._pieceModels[slot]:SetFrameLevel(base + 37)
    local elapsed = 0
    if game.pending and game.pending.kind == "MOVE" then
        elapsed = math.max(0, m.duration - math.max(0, game.pending.deadline - GetTime()))
    end
    local motion = { game = game, action = game.action, elapsed = elapsed, data = m, path = path,
        struck = #m.captured == 0 or elapsed > m.travel }
    self._motion = motion
    self._moveLoop = self._moveLoop or ArcadiaNexus.GameLoop.Create(nil, self.frame)

    local function Slide(index, a, b, f, hop)
        self:_PlacePiece(index, a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f - hop * math.sin(f * math.pi),
            a.size + (b.size - a.size) * f)
    end
    local hop = m.from == 0 and CFG.start_hop or CFG.step_hop
    local function Draw()
        local progress = math.min(1, motion.elapsed / m.travel) * (#path - 1)
        local index = math.min(#path - 1, math.floor(progress) + 1)
        Slide(slot, path[index], path[index + 1], progress - (index - 1), hop)
        if not motion.struck and motion.elapsed >= m.travel then
            motion.struck = true
            self:_PlayFx("dust", Pos:GetPixelPos(color, m.to, m.piece))
            self:_ReactToCapture(game, m)
        end
        local back = math.max(0, math.min(1, (motion.elapsed - m.travel) / 0.25))
        for _, c in ipairs(m.captured) do
            local victim = self:_PieceSlot(c.player, c.piece)
            Slide(victim, from[victim], to[victim], back, CFG.start_hop)
        end
    end
    Draw()
    self._moveLoop:Start(function(dt)
        motion.elapsed = motion.elapsed + dt
        Draw()
        if motion.elapsed >= m.duration then self:OnMovementComplete(game) end
    end, { stateCheck = function()
        return self._motion == motion and self._game == game
            and ArcadiaNexus.LOA_Engine.activeGame == game and game.action == motion.action
    end })
end

function R:_ReactToCapture(game, m)
    if m.player == game.humanID then self:_React("cheer"); return end
    for _, c in ipairs(m.captured) do
        if c.player == game.humanID then self:_React("sad"); return end
    end
end

function R:OnMovementComplete(game)
    if self._game ~= game then return end
    local terminal, motion = self._terminal, self._motion
    local m = game.motion
    local captured = m and #m.captured > 0
    self:CancelMovement()
    self:RenderAllPieces(game)
    self:UpdateStatus(game, captured and L().capture_arrived or nil)
    -- Engine und Anzeige melden das Ende beide; nur beim ersten Mal lief die Bewegung noch.
    if motion and captured and not motion.struck then
        self:_PlayFx("dust", ArcadiaNexus.LOA_Positions:GetPixelPos(game.players[m.player].colorIdx, m.to, m.piece))
        self:_ReactToCapture(game, m)
    end
    if motion and m and m.to > 40 and m.from <= 40 then
        local color = game.players[m.player].colorIdx
        self:_PlayFx("glow", ArcadiaNexus.LOA_Positions:GetPixelPos(color, m.to, m.piece), Theme().colors[color])
        if m.player == game.humanID then self:_React("cheer") end
    end
    if terminal then self:OnGameWon(terminal.game, terminal.winner) end
end

-- ============================================================
-- Event-Handler
-- ============================================================
function R:OnGameStarted(game)
    self:_EnsureBuilt()
    self:CancelMovement()
    self:ClearHighlights()
    self:_StopFx()
    self:_ResetMood()
    self:_SetBreath(false)
    _resultGuard:Cancel()
    self.state    = "PLAYING"
    self._game    = game
    self._running = true

    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self:HideStartPopup()
    self:_SetLogoVisible(false)
    self:_SetBoardVisible(true)
    self:_UpdateControlsForPlay()

    self:_ShowScoreRows(game)
    self._signs:Show()
    self._diceBtn:Show()
    ArcadiaNexus.LOA_Dice:CancelRoll()
    ArcadiaNexus.LOA_Dice:ShowIdle(self._diceTex, game)
    self:RenderAllPieces(game)

    if self._colorDropdown then self._colorDropdown:RefreshDisplay() end
    if self._countDropdown then self._countDropdown:RefreshDisplay() end
    self:UpdateStatus(game)
    if game.phase == "ROLLING" then self:OnDiceRolled(game, game.dice)
    elseif game.phase == "MOVE_RESOLVING" then self:StartMovement(game)
    elseif game.phase == "move" and game.current == game.humanID and not game.pending then self:ShowValidMoveHighlights(game) end
end

function R:OnDiceRolled(game, val)
    self:ClearHighlights()
    self:UpdateStatus(game)
    local left = game.pending and game.pending.kind == "ROLL" and game.pending.deadline - GetTime() or nil
    ArcadiaNexus.LOA_Dice:AnimateRoll(self._diceTex, val, left)
end

function R:OnRollResolved(game)
    if self._game ~= game then return end
    local Dice = ArcadiaNexus.LOA_Dice
    Dice:CancelRoll()
    Dice:ShowFace(self._diceTex, game.dice)
    self:UpdateStatus(game)
    if game.phase == "move" and game.current == game.humanID then self:ShowValidMoveHighlights(game) end
end

function R:OnRollAgain(game)
    self:UpdateStatus(game, string.format(L().status_reroll, game.rollAttempts or 0,
        ArcadiaNexus.LOA_Logic:MaxRollAttempts(game)))
end

function R:OnTurnStart(game)
    self:ClearHighlights()
    self:UpdateStatus(game)
    ArcadiaNexus.LOA_Dice:ShowIdle(self._diceTex, game)
end

function R:OnTurnChanged(game)
    self:OnTurnStart(game)
end

function R:OnPieceMoved(game)
    self:ClearHighlights()
    self:StartMovement(game)
    self:UpdateStatus(game)
end

function R:OnNoMove(game)
    self:UpdateStatus(game, L().status_no_move)
end

function R:OnGameWon(game, winnerID)
    if self._motion and self._motion.game == game then self._terminal = { game = game, winner = winnerID }; return end
    self.state    = "GAMEOVER"
    self._running = false
    self:ClearHighlights()
    self:RenderAllPieces(game)
    self._endMood = winnerID == game.humanID and "cheer" or "sad"
    self:_UpdateMood()
    self:UpdateStatus(game)
    -- Dialog etwas später, damit man den letzten Schritt sieht. Gebucht hat die Engine schon.
    _resultGuard:Cancel()
    _resultGuard:After(CFG.result_t, function()
        if R._game == game then R:ShowOverlay(game, winnerID) end
    end)
end

-- ============================================================
-- Schilder und Kopfzeile
-- ============================================================
function R:_ShowScoreRows(game)
    local text = Theme().text
    local count = game.playerCount or 2
    for i, row in ipairs(self._scoreRows) do
        local player = i <= count and game.players[i]
        row.icon:SetShown(player and true or false)
        row.fs:SetShown(player and true or false)
        if player then
            local y = CFG.score_y + (i - (count + 1) / 2) * CFG.score_step
            local c = text[player.colorIdx]
            SetArt(row.icon, "loa_piece_" .. player.colorIdx)
            row.icon:SetPoint("CENTER", self._signs, "TOPLEFT", CFG.score_icon_x, -y)
            row.fs:SetPoint("CENTER", self._signs, "TOPLEFT", CFG.score_text_x, -y)
            row.fs:SetTextColor(c[1], c[2], c[3])
        end
    end
end

local function StatusText(self, game)
    local loc = L()
    if (game.winner or 0) ~= 0 then
        if self._motion then return loc.status_moving end
        return game.winner == game.humanID and loc.result_win_title or loc.result_loss_title
    end
    if game.phase == "ROLLING" then return loc.status_rolling end
    if game.phase == "MOVE_RESOLVING" then return loc.status_moving end
    if game.phase == "TURN_PENDING" then return loc.status_pending end
    if game.current ~= game.humanID then return loc.status_ai_think end
    return game.phase == "roll" and loc.status_roll or loc.status_pick
end

function R:UpdateStatus(game, extraMsg)
    if not game or not self._signs then return end
    local loc, Logic = L(), ArcadiaNexus.LOA_Logic
    local player = game.players[game.current]
    local c = Theme().text[player.colorIdx]

    self._headFS:SetText(extraMsg or StatusText(self, game))
    self._whoFS:SetText(game.current == game.humanID and loc.sign_you or loc.sign_ai)
    self._factionFS:SetText(ArcadiaNexus.LOA_Board:GetFactionName(player.colorIdx))
    self._factionFS:SetTextColor(c[1], c[2], c[3])

    -- Drei Versuche gibt es nur ohne Figur auf dem Weg. Während die Figur zieht, bleibt die Zeile des Wurfs stehen.
    if game.phase ~= "MOVE_RESOLVING" and game.phase ~= "TURN_PENDING" or self._triesGame ~= game then
        local used = game.rollAttempts or 0
        self._triesGame = game
        self._triesFS:SetText(string.format(loc.attempts_line, used, math.max(used, Logic:HasPieceOnBoard(game) and 1 or 3)))
    end
    self._sixesFS:SetText(string.format(loc.sixes_line, game.sixCount or 0))

    for i, row in ipairs(self._scoreRows) do
        local p = game.players[i]
        if p then row.fs:SetText(Logic:CountHomePieces(p) .. "/4") end
    end
    self:_SetDiceReady(game.current == game.humanID and game.phase == "roll" and not game.pending)
end

function R:_CreateControls()
    if self._controlsFrame then return end
    local loc = L()
    local UI = ArcadiaNexus.UI
    local S  = ArcadiaNexus.LOA_Settings
    if not self.frame or not UI then return end

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    local ddGap = 10
    local pair = CreateFrame("Frame", nil, cf)
    pair:SetSize(CFG.dd_w * 2 + ddGap, CFG.btn_h)
    pair:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)

    local ddColorAnchor = CreateFrame("Frame", nil, pair)
    ddColorAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddColorAnchor:SetPoint("LEFT", pair, "LEFT", 0, 0)

    local factionOptions = {
        { key = "fac1", colorIdx = 1, label = loc["faction_stormwind"]     or "Stormwind"     },
        { key = "fac2", colorIdx = 2, label = loc["faction_orgrimmar"]     or "Orgrimmar"     },
        { key = "fac3", colorIdx = 3, label = loc["faction_thunder_bluff"] or "Thunder Bluff" },
        { key = "fac4", colorIdx = 4, label = loc["faction_ironforge"]     or "Ironforge"     },
    }
    local factionDdOpts = {}
    for _, opt in ipairs(factionOptions) do
        factionDdOpts[#factionDdOpts + 1] = { key = opt.key, label = opt.label }
    end

    local function ColorToKey(idx)
        idx = tonumber(idx) or 1
        return "fac" .. tostring(math.max(1, math.min(4, idx)))
    end

    local function KeyToColor(key)
        for _, opt in ipairs(factionOptions) do
            if opt.key == key then return opt.colorIdx end
        end
        return tonumber(R._lastColor or S:Get("playerColor")) or 1
    end

    self._colorDropdown = UI.CreateSimpleDropdown(
        ddColorAnchor, 0, 0, CFG.dd_w, "",
        factionDdOpts,
        function()
            return ColorToKey(S:Get("playerColor"))
        end,
        function(key)
            R._lastColor = KeyToColor(key)
            S:Set("playerColor", R._lastColor)
        end
    )

    local ddCountAnchor = CreateFrame("Frame", nil, pair)
    ddCountAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddCountAnchor:SetPoint("RIGHT", pair, "RIGHT", 0, 0)

    -- Nicht-numerische Keys: WoW-Dropdown liefert sonst 0-basierte Indizes,
    -- die mit "1"/"2"/"3" kollidieren (Index 1 → fälschlich aiCount 1 statt 2).
    local aiOptions = {
        { key = "ai1", aiCount = 1, label = loc["players_1"] or "Du + 1 KI" },
        { key = "ai2", aiCount = 2, label = loc["players_2"] or "Du + 2 KI" },
        { key = "ai3", aiCount = 3, label = loc["players_3"] or "Du + 3 KI" },
    }
    local ddOpts = {}
    for _, opt in ipairs(aiOptions) do
        ddOpts[#ddOpts + 1] = { key = opt.key, label = opt.label }
    end

    local function AiCountToKey(n)
        n = tonumber(n) or 1
        if n <= 1 then return "ai1" end
        if n == 2 then return "ai2" end
        return "ai3"
    end

    local function KeyToAiCount(key)
        for _, opt in ipairs(aiOptions) do
            if opt.key == key then return opt.aiCount end
        end
        return tonumber(R._lastAiCount or S:Get("aiCount")) or 1
    end

    self._countDropdown = UI.CreateSimpleDropdown(
        ddCountAnchor, 0, 0, CFG.dd_w, "",
        ddOpts,
        function()
            return AiCountToKey(S:Get("aiCount"))
        end,
        function(key)
            R._lastAiCount = KeyToAiCount(key)
            S:Set("aiCount", R._lastAiCount)
        end
    )

    local startBtn = UI.CreateArcadiaButton(cf, loc["btn_start"], CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local Eng = ArcadiaNexus.LOA_Engine
        if not Eng then return end
        if R.state == "PLAYING" or R.state == "GAMEOVER" then   -- nach dem Ergebnis ebenso (N-062)
            R:RequestExit()
        else
            R:ShowStartPopup()
        end
    end)
    self._startBtn = startBtn

    self._lastColor   = tonumber(S:Get("playerColor")) or 1
    self._lastAiCount = tonumber(S:Get("aiCount")) or 1
end

function R:_UpdateControlsForIdle()
    local loc = L()
    if self._startBtn then
        self._startBtn:SetLabel(loc["btn_start"])
        self._startBtn:Show()
    end
    if self._colorDropdown then self._colorDropdown:SetEnabled(true) end
    if self._countDropdown then self._countDropdown:SetEnabled(true) end
    if self._controlsFrame then self._controlsFrame:Show() end
end

function R:_UpdateControlsForPlay()
    local loc = L()
    if self._startBtn then
        self._startBtn:SetLabel(loc["btn_exit"])
        self._startBtn:Show()
    end
    if self._colorDropdown then self._colorDropdown:SetEnabled(false) end
    if self._countDropdown then self._countDropdown:SetEnabled(false) end
    if self._controlsFrame then self._controlsFrame:Show() end
end

function R:HideStartPopup()
    if self._slots then self._slots:Hide() end
    if self._canvas and ArcadiaNexus.UI then
        ArcadiaNexus.UI.HideChoicePopup(self._canvas)
    end
end

function R:_CreateSlots()
    if self._slots or not self._canvas then return end
    local E=ArcadiaNexus.LOA_Engine
    self._slots=ArcadiaNexus.UI.CreateSaveSlotMenu({parent=self._canvas,L=L(),maxSlots=3,
        loadSlot=function(slot) return E:LoadSlot(slot) end,
        deleteSlot=function(slot) E:SaveSlot(slot,nil) end,
        canContinue=function(save) return E:CanContinue(save) end,
        formatInfo=function(save)
            local Logic=ArcadiaNexus.LOA_Logic
            local game=Logic:Deserialize(save)
            return string.format(L().slot_info,save.aiCount or 1,game and Logic:CountHomePieces(game.players[game.humanID]) or 0)
        end,
        onNewGame=function(slot) self:HideStartPopup(); self:StartNewGame(slot) end,
        onContinue=function(slot) E:ResumeGame(slot) end})
end
function R:ShowStartPopup()
    self:_CreateSlots()
    if self._slots:IsShown() then self:HideStartPopup(); self:_SetLogoVisible(true)
    else self:_SetLogoVisible(false); self._slots:Show() end
    self._startBtn:SetLabel(self._slots:IsShown() and L().btn_back or L().btn_start)
end
function R:OnInvalidSave()
    ArcadiaNexus.UI.ShowChoicePopup({parent=self._canvas,title=L().bad_save_title,body=L().bad_save_body,
        buttons={{label=L().btn_back,onClick=function() ArcadiaNexus.UI.HideChoicePopup(self._canvas) end}}})
end
function R:RequestExit() ArcadiaNexus.LOA_Engine:SaveAndPause() end

function R:StartNewGame(slot)
    local S = ArcadiaNexus.LOA_Settings
    local aiCount = tonumber(S:Get("aiCount")) or 1
    aiCount = math.max(1, math.min(3, aiCount))
    self._lastAiCount = aiCount
    ArcadiaNexus.LOA_Engine:StartGame({
        slot=slot or 1,
        humanColor = tonumber(S:Get("playerColor")) or 1,
        aiCount    = aiCount,
    })
end

function R:ShowOverlay(game, winnerID)
    if not self._canvas then return end
    local UI      = ArcadiaNexus.UI
    local loc     = L()
    local parent  = self._canvas
    local isHuman = (winnerID == game.humanID)

    UI.ShowArcadeResult(parent, {
        title      = isHuman and loc["result_win_title"] or loc["result_loss_title"],
        titleColor = isHuman and {1, 0.84, 0} or {1, 0.3, 0.3},
        subtitle   = isHuman and loc["result_win_sub"] or loc["result_loss_sub"],
        gameId     = "LOA",
        result     = isHuman and "WIN" or "LOSS",
        L          = loc,
        difficulty="ai_"..game.aiCount,hideHighscore=true,
        xp=game.resultData and game.resultData.awardedXP or 0,
        gold=game.resultData and game.resultData.awardedGold or 0,
        isCurrent=function() return ArcadiaNexus.LOA_Engine.activeGame==game and game.winner~=0 end,
        onRetry=function() ArcadiaNexus.LOA_Engine:StartGame({slot=ArcadiaNexus.LOA_Engine.slot,humanColor=game.humanColor,aiCount=game.aiCount}) end,
        onExit     = function() ArcadiaNexus.LOA_Engine:StopGame() end,
    })
end

function R:EnterIdleState()
    self:_EnsureBuilt()
    self.state    = "IDLE"
    self._running = false
    self._game    = nil
    self._triesGame = nil
    self:CancelMovement()
    self:_StopFx()
    _resultGuard:Cancel()

    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self:HideStartPopup()
    self:_UpdateControlsForIdle()
    self._signs:Hide()
    self._headFS:SetText("")
    self:_SetDiceReady(false)
    self._diceBtn:Hide()
    ArcadiaNexus.LOA_Dice:CancelRoll()

    self:ClearHighlights()
    for _, piece in ipairs(self._pieceModels) do piece:Hide() end
    for _, hit in ipairs(self._pieceHitBtns) do hit:Hide() end
    self:_SetBoardVisible(false)
    self:_SetLogoVisible(true)
    self:_ResetMood()
    self:_SetBreath(true)
end

-- Abschluss-Verhalten für Core/GameRegistry.lua (PLAN_AUDIT_2026-11-22, G-17; Vorbild Sudoku). Nach dem Spielende ist die
-- Session schon beendet, activeGame bleibt aber für die letzte Zugbewegung und den Ergebnisdialog gesetzt. Beim Verlassen
-- bringt die Registry die Ansicht in den Leerlauf; clearTerminal setzt die Engine danach zurück.
local LIFECYCLE = {
    terminal = function(eng)
        if eng._sessionId or eng.state ~= "GAMEOVER" or not eng.activeGame then return nil end
        return true
    end,
    clearTerminal = function(eng)
        if not eng._sessionId and eng.state == "GAMEOVER" then
            eng.state, eng.activeGame, eng._running = "IDLE", nil, false
        end
    end,
}

--- Settings-Panel (Reset): Farb- und Spielerzahl-Auswahl und Statuszeile auffrischen (PLAN_ARCHITEKTUR_PAKET9 6b).
function R:RefreshSettings()
    if self._colorDropdown then self._colorDropdown:RefreshDisplay() end
    if self._countDropdown then self._countDropdown:RefreshDisplay() end
    if self._game then self:UpdateStatus(self._game) end
end

-- [GAMEHUB_REGISTERED]
ArcadiaNexus.RegisterGame({ save = { slots = 3 }, lifecycle = LIFECYCLE,
    id        = "LOA",
    label     = "Ludo of Azeroth",
    renderer  = "LOA_Renderer",
    engine    = "LOA_Engine",
    container = "_loaContainer",
    category  = "STRATEGIE",
    logo      = "Interface\\AddOns\\ArcadiaNexus\\Games\\LudoOfAzeroth\\assets\\loa_logo",
    xp        = 12,
    -- Gamepad-Fokus (Roadmap 1.5, 6.6): Der Rahmen springt auf die erste ziehbare (markierte) Figur, sonst auf den
    -- Würfel, sobald er anklickbar wird. Nie auf „Beenden“ als Ersatz (Befund 2026-11-18).
    input = {
        focus = { preferred = function()
            local R = ArcadiaNexus.LOA_Renderer
            for _, hit in ipairs(R._pieceHitBtns or {}) do
                if hit:IsShown() and hit.hl and hit.hl:IsShown() then return hit end
            end
            return R._diceBtn
        end },
    },
})

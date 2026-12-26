--[[
    ArcadiaNexus
    Games/ArcadiasEcho/Renderer.lua
    Version: 3.1.0 (Ruine der Ogermagi, docs/GDD/ArcadiasEcho/01_GDD.md)

    Aufbau von hinten nach vorn: Ruine (ae_ruin) mit zwei Schildern, Runensteine, Oger hinter der Mauerkante, Rahmen (ae_frame), Kopfzeile.
    Jeder Stein ist ein Button mit vier Lagen: Stein, Schein (additiv, in der Farbe der Rune), Rune und Ring
    (golden: Auswahl mit Tastatur oder Gamepad; grün: erwartete Rune nach einem Fehler; gezackt rot: gewählte Rune).
    Leuchten geht sofort an und in CFG.fade aus: Auf „Schwer“ leuchtet eine Rune nur 0,11 s und ist danach 0,09 s dunkel.
    Die Engine ruft FlashSymbol und die On…-Methoden direkt auf; Timer nur über _viewGuard, Bewegung über GameLoop.Animate.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AE_Renderer = {}
local R = ArcadiaNexus.AE_Renderer
local _viewGuard = ArcadiaNexus.TimerGuard.New()
local RESULT_TRIES = 5 -- automatische Buchungsversuche im Abstand von 0,8 s (G-18)

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x    = 20,
    field_y    = 36,
    field_w    = 560,
    field_h    = 436,
    board_x    = 14,             -- Spielfeld: linke obere Ecke und Kantenlänge
    board_y    = 26,
    board      = 384,
    sign_x     = 480,            -- Schilder: Mitte
    mastered_y = 46,
    best_y     = 110,
    sign_label = 11,             -- Beschriftung über, Wert unter der Mitte des Schilds
    sign_value = -7,
    ogre_x     = 400,            -- Ausschnitt für den Oger; unten an der Mauerkante (y 330)
    ogre_y     = 170,
    ogre_box   = 160,
    ogre       = 150,
    head_y     = 235,            -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo       = 360,
    frame_w    = 620,            -- Rahmen um das ganze Fenster
    frame_h    = 514,
    dim        = 0.5,            -- Helligkeit einer ruhenden Rune
    fade       = 0.06,           -- so lange klingt das Leuchten aus
    jolt       = 0.15,           -- Ruck des Ogers je leuchtender Rune
    awe_time   = 1.2,
    laugh_time = 1.6,
    dd_w       = 120,
    btn_w      = 144,
    btn_h      = 32,
}

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArcadiasEcho\\assets\\"
local LOGO = ASSET .. "ae_logo"
local OGRE_ART = { show = "ae_ogre_show", wait = "ae_ogre_wait", awe = "ae_ogre_awe", laugh = "ae_ogre_laugh" }
local MARK_WRONG, MARK_EXPECTED = { 1, 0.18, 0.12 }, { 0.35, 1, 0.35 }
local RING_FOCUS = { 1, 0.82, 0.29 }

R.frame = nil
R.state = "IDLE"
R.symbolBtns = {}

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end
    return tex
end

--- Zeichnet einen Stein nach seinem Leuchten (_level 0–1) oder seiner Markierung nach einem Fehler.
local function Paint(btn)
    local sym = btn.sym
    if not sym then return end
    local v = btn._mark and 1 or btn._level or 0
    local c = btn._mark or sym.color
    btn.glowTex:SetVertexColor(c[1], c[2], c[3])
    btn.glowTex:SetAlpha(v)
    local k = CFG.dim + (1 - CFG.dim) * v
    btn.runeTex:SetVertexColor(k, k, k)
end

--- Ring: Markierung nach einem Fehler vor der Auswahl; sonst keiner.
local function Ring(btn, focused)
    local ring = btn.ringTex
    if btn._mark == MARK_WRONG then
        ring:SetTexture(ASSET .. "ae_ring_wrong", "CLAMP", "CLAMP", "TRILINEAR")
        ring:SetVertexColor(1, 1, 1)
    elseif btn._mark or focused then
        local c = btn._mark or RING_FOCUS
        ring:SetTexture(ASSET .. "ae_ring", "CLAMP", "CLAMP", "TRILINEAR")
        ring:SetVertexColor(c[1], c[2], c[3])
    else
        ring:Hide()
        return
    end
    ring:Show()
end

local function CreateSymbolCellPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "ArcadiasEcho.SymbolCells",
        create = function(poolParent)
            poolParentRef = poolParent
            local btn = CreateFrame("Button", nil, poolParent)
            btn.stoneTex = Art(btn, "BACKGROUND", "ae_stone")
            btn.stoneTex:SetAllPoints(btn)
            btn.glowTex = Art(btn, "ARTWORK", "ae_fx_glow", 0)
            btn.glowTex:SetBlendMode("ADD")          -- Licht statt Farbe
            btn.glowTex:SetAllPoints(btn)
            btn.runeTex = Art(btn, "ARTWORK", nil, 1)
            btn.runeTex:SetAllPoints(btn)
            btn.ringTex = Art(btn, "OVERLAY")
            btn.ringTex:SetAllPoints(btn)
            btn.ringTex:Hide()
            return btn
        end,
        onRelease = function(btn)
            btn:Hide()
            btn:ClearAllPoints()
            btn:SetScript("OnClick", nil)
            btn.sym, btn._glow, btn._level, btn._mark, btn._symIdx = nil, nil, nil, nil, nil
            btn.ringTex:Hide()
            if poolParentRef then btn:SetParent(poolParentRef) end
        end,
    })
end

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    self:_CreatePlayfield()
    self:_CreateSigns()
    self:_CreateControls()
    self:EnterIdleState()

    local Eng = ArcadiaNexus.Engine
    Eng:On("AE_GAME_STARTED", function(b) R:OnGameStarted(b) end)
    Eng:On("AE_GAME_STOPPED", function()  R:EnterIdleState() end)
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
        outerName = "ArcadiaNexus_AE_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    ArcadiaNexus._aeContainer = f
    f:EnableKeyboard(true)
    ArcadiaNexus.UI.SetKeyPropagation(f, true)   -- gleich beim Kampfwächter anmelden (N-041)
    f:SetScript("OnKeyDown", function(frame, key)
        if ArcadiaNexus.UI.DialogTakesKey(frame, key) then return end
        local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        local handled = not focus and R:HandleKey(key)
        ArcadiaNexus.UI.SetKeyPropagation(frame, not handled)
    end)

    f:SetScript("OnHide", function()
        _viewGuard:Cancel()
        -- Ergebnis von StopGame zurückgeben (PLAN_AUDIT_2026-11-22, G-18): Scheitert das Buchen, bleibt die Session.
        ArcadiaNexus.GameSession:HandleRendererHide("ARCADIASECHO", ArcadiaNexus.AE_Engine, function(E)
            if E.activeGame then
                return E:StopGame()
            end
        end)
    end)
end

function R:_CreatePlayfield()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    Art(field, "BACKGROUND", "ae_ruin"):SetAllPoints(field)
    self._fieldFrame = field

    local holder = CreateFrame("Frame", nil, field)
    holder:SetSize(CFG.board, CFG.board)
    holder:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.board_x, -CFG.board_y)
    holder:SetFrameLevel(field:GetFrameLevel() + 2)
    holder:Hide()
    self._boardHolder = holder

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.board_x + CFG.board / 2 - CFG.field_w / 2,
        y = CFG.field_h / 2 - CFG.board_y - CFG.board / 2,
    })

    -- Der Oger steht hinter der Mauerkante: Was beim Hüpfen und Lachen unter sie rutscht, schneidet der Ausschnitt ab.
    -- Beschnitten werden nur Kind-Rahmen, darum liegt die Figur auf einem eigenen.
    local clip = CreateFrame("Frame", nil, field)
    clip:SetSize(CFG.ogre_box, CFG.ogre_box)
    clip:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.ogre_x, -CFG.ogre_y)
    clip:SetFrameLevel(field:GetFrameLevel() + 2)
    clip:SetClipsChildren(true)
    local ogreFrame = CreateFrame("Frame", nil, clip)
    ogreFrame:SetAllPoints(clip)
    self._ogreFrame = ogreFrame
    self._ogre = Art(ogreFrame, "ARTWORK")
    self._ogre:SetSize(CFG.ogre, CFG.ogre)
    self:_PlaceOgre(0, 0)

    local border = CreateFrame("Frame", nil, self._canvas)
    border:SetSize(CFG.frame_w, CFG.frame_h)
    border:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    border:SetFrameLevel(field:GetFrameLevel() + 40)
    Art(border, "ARTWORK", "ae_frame"):SetAllPoints(border)
end

--- Schilder an der Mauer und die Kopfzeile über dem Fenster.
function R:_CreateSigns()
    local L = ArcadiaNexus.GetLocaleTable("ARCADIASECHO")
    local field = self._fieldFrame
    local function Sign(y, text)
        local label = field:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -y + CFG.sign_label)
        label:SetText(text)
        local value = field:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        value:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -y + CFG.sign_value)
        return value
    end
    self._masteredFS = Sign(CFG.mastered_y, L.lbl_mastered)
    self._bestFS = Sign(CFG.best_y, L.lbl_highscore)

    local head = CreateFrame("Frame", nil, self._canvas)
    head:SetAllPoints(self._canvas)
    head:SetFrameLevel(field:GetFrameLevel() + 41)
    self._headFS = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    self._headFS:SetPoint("CENTER", self._canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w)
end

-- ============================================================
-- OGER
-- ============================================================
function R:_PlaceOgre(dx, dy)
    -- Unterkante des Bilds auf der Unterkante des Ausschnitts, also auf der Mauerkante
    self._ogre:SetPoint("BOTTOM", self._ogreFrame, "BOTTOM", dx, -dy)
end

--- Stimmung: show (zeigt vor), wait, awe (staunt, hüpft), laugh (lacht, wackelt). Bewegt wird nur, solange etwas zu sehen ist.
function R:_SetMood(mood)
    self._mood, self._moodTime = mood, 0
    self._ogre:SetTexture(ASSET .. OGRE_ART[mood], "CLAMP", "CLAMP", "TRILINEAR")
    self:_AnimateOgre()
end

function R:_Jolt()
    self._joltLeft = CFG.jolt
    self:_AnimateOgre()
end

function R:_AnimateOgre()
    ArcadiaNexus.GameLoop.Animate(self._ogreFrame, function(dt)
        local t = (self._moodTime or 0) + dt
        self._moodTime = t
        self._joltLeft = math.max(0, (self._joltLeft or 0) - dt)
        local dx, dy = 0, 4 * self._joltLeft / CFG.jolt     -- kurz nach unten, dann zurück
        local mood = self._mood
        if mood == "awe" and t < CFG.awe_time then
            dy = 7 * math.abs(math.sin(t * 9))
        elseif mood == "laugh" and t < CFG.laugh_time then
            dx, dy = 2 * math.sin(t * 38), 3 * math.abs(math.sin(t * 19))
        end
        self:_PlaceOgre(dx, dy)
        return dx ~= 0 or dy ~= 0
    end)
end

-- ============================================================
-- TASTATUR
-- ============================================================
--- Goldener Ring auf der gewählten Rune, solange der Spieler tippen darf, aber nur bei Tastatur oder Gamepad:
--- Er erscheint mit dem ersten Tastendruck und verschwindet bei einem Mausklick (Siles, 2026-12-18).
function R:UpdateFocus()
    local active = self._keyUsed and self.state == "PLAYING" and not ArcadiaNexus.AE_Engine._inputBlock
    for idx, btn in ipairs(self.symbolBtns) do
        Ring(btn, active and idx == (self._focusSymbol or 1))
    end
end

function R:HandleKey(key)
    local E = ArcadiaNexus.AE_Engine
    if self.state ~= "PLAYING" or not E.activeGame or E._inputBlock
        or not ArcadiaNexus.GameSession:IsSession(E, E._sessionId) then return false end
    local board = E.activeGame.board
    local index = self._focusSymbol or 1
    local nav = { LEFT = true, RIGHT = true, UP = true, DOWN = true, SPACE = true }   -- Enter bleibt beim Chat (W-1)
    if nav[key] and not self._keyUsed then
        -- Erster Druck zeigt nur, wo die Auswahl steht; sonst würde blind gewählt.
        self._keyUsed = true
        self:UpdateFocus()
        return true
    end
    local row, col = math.floor((index-1)/board.grid), (index-1)%board.grid
    if key == "LEFT" then col=math.max(0,col-1)
    elseif key == "RIGHT" then col=math.min(board.grid-1,col+1)
    elseif key == "UP" then row=math.max(0,row-1)
    elseif key == "DOWN" then row=math.min(board.grid-1,row+1)
    elseif key == "SPACE" then return E:HandleInput(index)
    else return false end
    self._focusSymbol = row*board.grid+col+1
    self:UpdateFocus()
    return true
end

-- ============================================================
-- KOPFZEILE UND SCHILDER
-- ============================================================
function R:_SetHead(text)
    self._headFS:SetText(text or "")
    self._headFS:Show()
end

function R:_UpdateSigns(difficulty, mastered)
    self._masteredFS:SetText(tostring(mastered or 0))
    local best = ArcadiaNexus.ScoreManager:GetBestScore("ARCADIASECHO", difficulty) or 0
    self._bestFS:SetText(tostring(best))
end

function R:UpdateStatus(board)
    local L = ArcadiaNexus.GetLocaleTable("ARCADIASECHO")
    self:_UpdateSigns(board.difficulty, ArcadiaNexus.AE_Logic:GetScore(board))
    if board.state == "input" then
        self:_SetHead(string.format(L.head_input, board.inputPos, board.round))
    elseif board.round == 0 then
        self:_SetHead("")
    else
        self:_SetHead(board.round == 1 and L.head_showing_one or string.format(L.head_showing, board.round))
    end
end

function R:RefreshConfiguration()
    local E = ArcadiaNexus.AE_Engine
    if self._difficultyDD then
        self._difficultyDD:SetEnabled(not E.activeGame or E.state == "IDLE")
        self._difficultyDD:RefreshDisplay()
    end
    if self.state == "IDLE" and self._bestFS then
        local S = ArcadiaNexus.AE_Settings
        self:_UpdateSigns(S and S:Get("difficulty") or "easy", 0)
    end
end

-- ============================================================
-- CONTROLS (Dropdown + Start/Beenden)
-- ============================================================
function R:_CreateControls()
    local L  = ArcadiaNexus.GetLocaleTable("ARCADIASECHO")
    local UI = ArcadiaNexus.UI

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    local S = ArcadiaNexus.AE_Settings

    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)

    self._difficultyDD = UI.CreateSimpleDropdown(
        ddAnchor,
        0, 0,
        CFG.dd_w,
        "",
        {
            { key = "easy",   label = L["diff_easy"]   },
            { key = "normal", label = L["diff_normal"]  },
            { key = "hard",   label = L["diff_hard"]    },
        },
        function()
            local E = ArcadiaNexus.AE_Engine
            return E.activeGame and E.activeGame.board.difficulty or (S and S:Get("difficulty")) or "easy"
        end,
        function(key)
            if ArcadiaNexus.AE_Engine.activeGame then return end
            if S then S:Set("difficulty", key) end
        end
    )

    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"], CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.AE_Engine
        if not E then return end
        if R.state == "PLAYING" then
            E:EndAttempt()
        else
            R:_StartNewGame()
        end
    end)
    self._startBtn = startBtn
end

function R:_StartNewGame()
    local S = ArcadiaNexus.AE_Settings
    ArcadiaNexus.AE_Engine:StartGame({ difficulty = (S and S:Get("difficulty")) or "easy" })
end

function R:ShowOverlay(board)
    if not self._fieldFrame then return end
    local UI     = ArcadiaNexus.UI
    local L      = ArcadiaNexus.GetLocaleTable("ARCADIASECHO")
    local parent = self._fieldFrame
    local E = ArcadiaNexus.AE_Engine
    local game = E.activeGame
    if not game or game.board ~= board then return end
    if not game.resultCommitted and not E:FinishRun(game.resultData and game.resultData.reason or "error") then
        -- Höchstens RESULT_TRIES automatische Versuche (G-18), danach Hinweis mit Wiederholen von Hand.
        game._resultTries = (game._resultTries or 0) + 1
        if game._resultTries < RESULT_TRIES then
            self:ScheduleResult(board)
        else
            self:ShowPending(board)
        end
        return
    end
    local score = ArcadiaNexus.AE_Logic:GetScore(board)
    local data = game.resultData
    local neutral = data.reason ~= "error"

    UI.ShowArcadeResult(parent, {
        title      = neutral and L.result_exit_title or L.result_loss_title,
        titleColor = neutral and {0.85, 0.85, 0.85} or {1, 0.3, 0.3},
        subtitle   = string.format(L.result_mastered, score),
        gameId     = "ARCADIASECHO",
        result     = "LOSS",
        difficulty = board.difficulty,
        score = score, xp = data.awardedXP, gold = data.awardedGold,
        newHighscore = data.newHighscore,
        highscore = ArcadiaNexus.ScoreManager:GetBestScore("ARCADIASECHO", board.difficulty),
        L          = L,
        onRetry    = function() R:_StartNewGame() end,
        onExit     = function() ArcadiaNexus.AE_Engine:StopGame() end,
    })
end

-- ============================================================
-- STEINE
-- ============================================================
function R:_EnsureSymbolCellPool()
    if not self._symbolCellPool then
        self._symbolCellPool = CreateSymbolCellPool()
    end
end

function R:BuildGrid(board)
    self:ClearGrid()
    local symbols = ArcadiaNexus.AE_Themes:GetSymbolsForDiff(nil, board.difficulty)
    local grid = board.grid
    local cell = CFG.board / grid
    local holder = self._boardHolder
    holder:Show()
    self:_EnsureSymbolCellPool()

    for idx, sym in ipairs(symbols) do
        local row, col = math.floor((idx - 1) / grid), (idx - 1) % grid
        local btn = self._symbolCellPool:Acquire({})
        btn:SetParent(holder)
        btn:SetSize(cell, cell)
        btn:SetPoint("TOPLEFT", holder, "TOPLEFT", col * cell, -row * cell)
        btn.runeTex:SetTexture(ASSET .. sym.art, "CLAMP", "CLAMP", "TRILINEAR")
        btn._symIdx = idx
        btn:SetScript("OnClick", function()
            if R._keyUsed then
                R._keyUsed = false
                R:UpdateFocus()
            end
            ArcadiaNexus.AE_Engine:HandleInput(btn._symIdx)
        end)
        btn.sym, btn._glow, btn._level, btn._mark = sym, false, 0, nil
        Paint(btn)
        btn:Show()
        self.symbolBtns[idx] = btn
    end
end

function R:ClearGrid()
    if self._symbolCellPool and self.symbolBtns then
        for _, btn in pairs(self.symbolBtns) do
            self._symbolCellPool:Release(btn)
        end
    end
    self.symbolBtns = {}
    if self._boardHolder then self._boardHolder:Hide() end
end

--- Leuchten an: sofort. Aus: klingt in CFG.fade ab, damit zwei gleiche Runen hintereinander getrennt bleiben.
function R:FlashSymbol(symIdx, on)
    local btn = self.symbolBtns[symIdx]
    if not btn then return end
    btn._glow = on
    if on then
        btn._level = 1
        Paint(btn)
        if self._phase == "show" then self:_Jolt() end
    else
        self:_FadeOut()
    end
end

function R:_FadeOut()
    ArcadiaNexus.GameLoop.Animate(self._boardHolder, function(dt)
        local busy = false
        for _, btn in ipairs(self.symbolBtns) do
            if not btn._glow and (btn._level or 0) > 0 then
                btn._level = math.max(0, btn._level - dt / CFG.fade)
                Paint(btn)
                busy = busy or btn._level > 0
            end
        end
        return busy
    end)
end

function R:_Mark(symIdx, color)
    local btn = self.symbolBtns[symIdx]
    if not btn then return nil end
    btn._mark = color
    Paint(btn)
    Ring(btn, false)
    return btn
end

--- Gesperrt wird nur die Eingabe; abgeblendet wird nichts, denn während der Vorführung muss das Leuchten klar zu sehen sein.
function R:SetButtonsEnabled(enabled)
    for _, btn in ipairs(self.symbolBtns) do
        btn:SetEnabled(enabled)
    end
    self:UpdateFocus()
end

-- ============================================================
-- EVENT-HANDLER
-- ============================================================
function R:OnGameStarted(board)
    _viewGuard:Cancel()
    self.state     = "PLAYING"
    self._focusSymbol = 1
    self._phase = "show"
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self._logoTex:Hide()
    self._startBtn:SetLabel(ArcadiaNexus.GetLocaleTable("ARCADIASECHO")["btn_exit"])
    self:BuildGrid(board)
    self:SetButtonsEnabled(false)
    self:UpdateStatus(board)
    self:RefreshConfiguration()
    self:_SetMood("wait")
end

function R:OnNewRound(board)
    _viewGuard:Cancel()
    self._phase = "show"
    self:SetButtonsEnabled(false)
    for idx in ipairs(self.symbolBtns) do self:FlashSymbol(idx, false) end
    self:UpdateStatus(board)
    self:_SetMood("show")
end

function R:OnSequenceDone(board)
    self._phase = "input"
    self:SetButtonsEnabled(true)
    self:UpdateStatus(board)
    self:_SetMood("wait")
end

function R:OnInputCorrect(board)
    self:UpdateStatus(board)
end

function R:OnRoundComplete(board)
    self._phase = nil
    self:SetButtonsEnabled(false)
    for idx in ipairs(self.symbolBtns) do self:FlashSymbol(idx, false) end
    self:UpdateStatus(board)
    self:_SetHead(ArcadiaNexus.GetLocaleTable("ARCADIASECHO").head_complete)
    self:_SetMood("awe")
end

function R:ShowPending(board)
    local E = ArcadiaNexus.AE_Engine
    local game = E.activeGame
    if not self._fieldFrame or not game or game.board ~= board then return end
    local L = ArcadiaNexus.GetLocaleTable("ARCADIASECHO")
    ArcadiaNexus.UI.ShowArcadeResult(self._fieldFrame, {
        title = L.msg_pending, gameId = "ARCADIASECHO", result = "LOSS", xp = 0, hideHighscore = true, L = L,
        isCurrent = function() return E.activeGame == game and not game.resultCommitted end,
        onRetry = function() game._resultTries = 0; R:ShowOverlay(board) end,
        onExit = function() E:StopGame() end,
    })
end

function R:ScheduleResult(board)
    _viewGuard:Cancel()
    local E = ArcadiaNexus.AE_Engine
    local sid, game = E._sessionId, E.activeGame
    _viewGuard:AfterHold(0.8, function() return E:DialogOpen() end, function()
        if not ArcadiaNexus.GameSession:IsSession(E, sid) or E.activeGame ~= game
            or not game or game.board ~= board or self.state ~= "FINISHED" then return end
        self:ShowOverlay(board)
    end)
end

--- Nach einem Fehler: gewählte Rune rot, erwartete grün, die Namen in der Kopfzeile, der Oger lacht.
function R:OnGameFinished(board)
    self.state = "FINISHED"
    self._phase = nil
    self:SetButtonsEnabled(false)
    self:UpdateStatus(board)
    local L = ArcadiaNexus.GetLocaleTable("ARCADIASECHO")
    for idx in ipairs(self.symbolBtns) do self:FlashSymbol(idx, false) end
    local game = ArcadiaNexus.AE_Engine.activeGame
    local chosen, expected
    if game and game.resultData and game.resultData.reason == "error" then
        chosen = self:_Mark(board.chosenSymbol, MARK_WRONG)
        expected = self:_Mark(board.expectedSymbol, MARK_EXPECTED)
    end
    if chosen and expected then
        self:_SetHead(string.format(L.error_symbols, chosen.sym.name, expected.sym.name))
        self:_SetMood("laugh")
    else
        self:_SetHead(L.result_exit_title)
        self:_SetMood("wait")
    end
    self:ScheduleResult(board)
    self._startBtn:SetLabel(L.btn_start)
end

-- ============================================================
-- IDLE STATE
-- ============================================================
function R:EnterIdleState()
    _viewGuard:Cancel()
    self.state = "IDLE"
    self._phase = nil
    self:ClearGrid()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self._logoTex:Show()
    self._startBtn:SetLabel(ArcadiaNexus.GetLocaleTable("ARCADIASECHO")["btn_start"])
    self._startBtn:Show()
    self:_SetHead(ArcadiaNexus.GetLocaleTable("ARCADIASECHO").hint_start)
    self:_SetMood("wait")
    self:RefreshConfiguration()
end

-- ============================================================
-- REGISTRIERUNG (Datei-Ebene)
-- ============================================================
-- [GAMEHUB_REGISTERED]
-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    leave = "StopGame",
}
ArcadiaNexus.RegisterGame({ save = { slots = 0 }, lifecycle = LIFECYCLE,
    id        = "ARCADIASECHO",
    label     = "Arcadia's Echo",
    renderer  = "AE_Renderer",
    engine    = "AE_Engine",
    container = "_aeContainer",
    category  = "GESCHICK",
    logo      = LOGO,
    xp        = 10,
    -- Gamepad (Roadmap 1.5, Schritt 6): derselbe Weg wie die Tastatur (R:HandleKey, Fokusrahmen + Bestätigen).
    input = {
        actions = {
            { id = "UP",     key = "UP",    pad = "PADDUP",    labelKey = "pad_action_up" },
            { id = "DOWN",   key = "DOWN",  pad = "PADDDOWN",  labelKey = "pad_action_down" },
            { id = "LEFT",   key = "LEFT",  pad = "PADDLEFT",  labelKey = "pad_action_left" },
            { id = "RIGHT",  key = "RIGHT", pad = "PADDRIGHT", labelKey = "pad_action_right" },
            { id = "SELECT", key = "SPACE", pad = "PAD1",      labelKey = "pad_action_select" },
        },
        send = function(key, down)
            if down then ArcadiaNexus.AE_Renderer:HandleKey(key) end
        end,
    },
})

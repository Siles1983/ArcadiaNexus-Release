local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Renderer.lua
-- Anzeige von Titan's Seal mit den CODEX-Assets (docs/GDD/TitansSeal/04_Renderer_Vertrag.md, 06 Schritt 3):
-- Szene (Scene.lua) mit Tor und Runenring als Eingabe, Runenauswahl, Knopfleiste, HUD, Versuchsprotokoll.
-- Der Renderer zeigt nur Zustände der Engine (keine Regel, keine Buchung). Sieg zeigt die Endpose „Tor offen“,
-- Niederlage enthüllt den Code im Ring. Abläufe über TS_Sequence: Setzen, Auswertung (gestaffelt, Bolzen lösen,
-- Eingabesperre) und Umgebungspuls (04 §6.1–6.3, Schritt 4); Öffnungssequenz mit Drehung, Platten und Zoom sowie
-- Niederlage mit Enthüllung (04 §6.4–6.5, Schritt 5), überspringbar per Klick in die Szene. Die volle Sequenz nur
-- für einen gerade hier eingegebenen Sieg; sonst Endpose (04 §6.6). Der Dialog erscheint erst danach und nur für das
-- aktuelle Ergebnis. Sounds spielt die Engine beim Ereignis; Ring und Tor aus einem gültigen Sequenz-Tick.
-- Gamepad und Tastatur (02 §11, E-TS12, Schritt 6): `input`-Aktionen und Tasten laufen über R:PadInput.

local R = ArcadiaNexus.TS_Renderer
local CFG = R.CFG

local GAME_ID = "TITANSSEAL"

R.state = "IDLE"
R.selectedSlot = 1
R.runeCursor = 1
R.paletteButtons = {}

local function Loc() return ArcadiaNexus.GetLocaleTable(GAME_ID) end
local function Engine() return ArcadiaNexus.TS_Engine end
local function Scene() return ArcadiaNexus.TS_Scene end
local function Seq() return ArcadiaNexus.TS_Sequence end
local function Board()
    local game = Engine().activeGame
    return game and game.board
end
local function Hidden(mark) return CFG.feedback_mode == "greenCount" and mark ~= 2 end

-- ============================================================
-- Aufbau
-- ============================================================
function R:Init()
    self:CreateMainFrame()
    if not self.frame then return end
    local canvas, base = self._canvas, self._canvas:GetFrameLevel()
    Scene():Build(canvas)
    Seq():Init(self.frame)

    local logoHost = CreateFrame("Frame", nil, canvas)
    logoHost:SetAllPoints(Scene().clip)
    logoHost:SetFrameLevel(base + 11)
    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(logoHost, CFG.media.logo,
        { w = CFG.logo_w, h = CFG.logo_h, x = CFG.logo_ofs_x, y = CFG.logo_ofs_y, alpha = CFG.logo_alpha })

    local hud = CreateFrame("Frame", nil, canvas)
    hud:SetAllPoints(canvas)
    hud:SetFrameLevel(base + 14)
    self._hud = hud
    local dialogHost = CreateFrame("Frame", nil, canvas)
    dialogHost:SetAllPoints(canvas)
    dialogHost:SetFrameLevel(base + 16)
    self._dialogHost = dialogHost
    -- Überspringen (04 §6.4): Klick in die Szene springt auf die Endpose; nur während einer Endsequenz aktiv.
    local skip = CreateFrame("Button", nil, canvas)
    skip:SetAllPoints(Scene().clip)
    skip:SetFrameLevel(base + 15)
    skip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    skip:SetScript("OnClick", function() R:SkipSequence() end)
    skip:Hide()
    self._skipBtn = skip

    self:_WireSockets()
    self:_CreateHud()
    self:_CreatePalette()
    self:_CreateButtons()
    self:_CreateLog()
    self:_CreateControls()

    self:ApplyLayout()
    self:EnterIdleState()

    self.frame:SetScript("OnHide", function()
        -- Zuerst alle Abläufe stoppen (04 §8), dann die Sitzung behandeln.
        R:_StopSequences()
        ArcadiaNexus.GameSession:HandleRendererHide(GAME_ID, Engine(), function(E)
            if E.activeGame then return E:SaveAndPause() end
        end)
    end)

    local Bus = ArcadiaNexus.Engine
    Bus:On("TS_GAME_STARTED", function(s) R:OnGameStarted(s) end)
    Bus:On("TS_GAME_WON", function(s, d) R:OnGameEnded(true, s, d) end)
    Bus:On("TS_GAME_LOST", function(s, d) R:OnGameEnded(false, s, d) end)
    Bus:On("TS_GAME_STOPPED", function() R:EnterIdleState() end)
    Bus:On("TS_INPUT_UPDATED", function(_, action)
        if action == "ClearGuess" or action == "CopyPrevious" or action == "DevFill" then
            R.selectedSlot = R:_FirstOpenSlot(1)
        end
        R:UpdateSockets()
        R:UpdateStatus(Board())
        R:_AnimatePlace()
        R:RefreshInputs()
    end)
    Bus:On("TS_BOARD_UPDATED", function()
        R:UpdateBoard()
        R:_AnimateEvaluation()
    end)
    Bus:On("TS_INCOMPLETE", function() R:FlashIncomplete() end)
    Bus:On("TS_RESULT_FAILED", function()
        R.state = "RESULT_PENDING"
        R:RefreshInputs()
        local L = Loc()
        ArcadiaNexus.UI.ShowArcadeResult(R._dialogHost, {
            title = L.result_pending, subtitle = L.result_retry, hideHighscore = true,
            buttons = {
                { label = L.btn_retry_result, onClick = function() Engine():RetryResult() end },
                { label = L.btn_pause, onClick = function() Engine():SaveAndPause() end },
            },
        })
    end)
end

function R:CreateMainFrame()
    if self.frame then return end
    local UI = ArcadiaNexus.UI
    local panel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not panel then return end
    local viewport = UI.CreateGameViewport(panel, {
        outerName = "ArcadiaNexus_TS_Container", designW = CFG.design_w, designH = CFG.design_h,
    })
    viewport.outer:Hide()
    self.frame, self._canvas = viewport.outer, viewport.canvas
    ArcadiaNexus._tsContainer = viewport.outer
    -- Tastatur (02 §11): nur bei eigener Sitzung, ohne Chatfokus und ohne offenen Dialog; sonst geht jede Taste weiter.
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

-- Fassungen am Runenring: Linksklick wählt, Rechtsklick leert, Tooltip nennt den Zustand in Worten (02 §8).
function R:_WireSockets()
    for _, s in ipairs(Scene().sockets) do
        s:SetScript("OnClick", function(b, button)
            if Engine().state ~= "PLAYING" or Engine():IsLocked(b._idx) or Seq():IsBusy() then return end
            if button == "RightButton" then Engine():HandleClearSlot(b._idx) end
            R:SelectSlot(b._idx)
        end)
        s:SetScript("OnEnter", function(b) R:_SocketTooltip(b) end)
        s:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
end

function R:_SocketTooltip(b)
    local view, L, Runes = b._view, Loc(), ArcadiaNexus.TS_Runes
    if not view then return end
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    local name = view.rune and view.rune > 0 and Runes.Name(view.rune) or "?"
    if view.kind == "locked" then
        GameTooltip:SetText(name)
        GameTooltip:AddLine(L.slot_locked, 1, 1, 1, true)
    elseif view.kind == "reveal" then
        GameTooltip:SetText(name)
        GameTooltip:AddLine(L.state_reveal, 1, 1, 1, true)
    elseif view.kind == "ghost" then
        GameTooltip:SetText(name)
        GameTooltip:AddLine(L.slot_ghost, 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(Hidden(view.mark) and L.mark_hidden or L["mark_" .. view.mark], 1, 1, 1, true)
        GameTooltip:AddLine(L.slot_hint, 0.8, 0.8, 0.8, true)
    else
        GameTooltip:SetText(name)
        GameTooltip:AddLine(L.slot_hint, 1, 1, 1, true)
    end
    GameTooltip:Show()
end

function R:_CreateHud()
    local UI, L = ArcadiaNexus.UI, Loc()
    self._scoreBox, self.scoreFS = UI.CreateHudStatBox(self._hud, {
        w = CFG.hud_score_w, h = CFG.hud_score_h, point = "CENTER", relativePoint = "CENTER",
        x = CFG.hud_score_x, y = CFG.hud_score_y, alpha = CFG.hud_score_alpha, font = "GameFontNormalSmall",
        text = L.hud_score .. ": 0", shown = false,
    })
    self._bestBox, self.bestFS = UI.CreateHudStatBox(self._hud, {
        w = CFG.hud_best_w, h = CFG.hud_best_h, point = "CENTER", relativePoint = "CENTER",
        x = CFG.hud_best_x, y = CFG.hud_best_y, alpha = CFG.hud_best_alpha, font = "GameFontNormalSmall",
        text = L.hud_highscore .. ": 0", shown = false,
    })
end

-- Runenauswahl: Steinleiste mit 8 Runenknöpfen; Klick setzt die Rune in die gewählte Fassung (02 §5 Nr. 3).
function R:_CreatePalette()
    local hud = self._hud
    local bar = CreateFrame("Frame", nil, hud)
    local strip = bar:CreateTexture(nil, "BACKGROUND")
    strip:SetTexture(CFG.media.palette)
    strip:SetAllPoints(bar)
    self._palette = bar
    for rune = 1, ArcadiaNexus.TS_Logic.RUNE_COUNT do
        local btn = CreateFrame("Button", nil, bar)
        btn.socket = btn:CreateTexture(nil, "BORDER")
        btn.socket:SetTexture(CFG.media.socket)
        btn.socket:SetAllPoints(btn)
        btn.rune = btn:CreateTexture(nil, "ARTWORK")
        btn.rune:SetPoint("CENTER")
        ArcadiaNexus.TS_Runes.Apply(btn.rune, rune, "light")
        if btn.rune.SetDesaturated then btn.rune:SetDesaturated(CFG.rune_desaturate and true or false) end
        btn.rune:SetVertexColor(CFG.rune_tint[1], CFG.rune_tint[2], CFG.rune_tint[3], 1)
        btn.hover = btn:CreateTexture(nil, "OVERLAY")
        btn.hover:SetAllPoints(btn)
        R.SetCell(btn.hover, CFG.media.socket_states, R.CELL_SELECT)
        btn.hover:SetVertexColor(CFG.color_select[1], CFG.color_select[2], CFG.color_select[3], 1)
        btn.hover:Hide()
        -- Auswahl per Gamepad/Tastatur (eigene Textur, damit Mausüberfahren sie nicht löscht).
        btn.cursor = btn:CreateTexture(nil, "OVERLAY", nil, 1)
        btn.cursor:SetAllPoints(btn)
        R.SetCell(btn.cursor, CFG.media.socket_states, R.CELL_SELECT)
        btn.cursor:SetVertexColor(CFG.color_select[1], CFG.color_select[2], CFG.color_select[3], 1)
        btn.cursor:Hide()
        btn._rune = rune
        btn:SetScript("OnEnter", function(b)
            b.hover:Show()
            GameTooltip:SetOwner(b, "ANCHOR_TOP")
            GameTooltip:SetText(ArcadiaNexus.TS_Runes.Name(b._rune))
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function(b) b.hover:Hide(); GameTooltip:Hide() end)
        btn:SetScript("OnClick", function(b)
            if Seq():IsBusy() then return end
            if Engine():HandleSetSlot(R.selectedSlot or 1, b._rune) then R:SelectSlot(R:_FirstOpenSlot(R.selectedSlot + 1)) end
        end)
        self.paletteButtons[rune] = btn
    end
end

-- Knopfleiste: Leeren · Übernehmen · Siegel prüfen · Protokoll (04 §3).
function R:_CreateButtons()
    local UI, L, hud = ArcadiaNexus.UI, Loc(), self._hud
    local defs = {
        { "clearButton", L.btn_clear, function() Engine():HandleClearGuess() end },
        { "copyButton", L.btn_copy, function() Engine():HandleCopyPrevious() end },
        { "submitButton", L.btn_submit, function() R:Submit() end },
        { "logButton", L.btn_log, function() R:ToggleLog() end },
    }
    self._buttonKeys = {}
    for i, def in ipairs(defs) do
        local b = UI.CreateArcadiaButton(hud, def[2], CFG.button_w, CFG.button_h)
        b:SetScript("OnClick", def[3])
        self[def[1]] = b
        self._buttonKeys[i] = def[1]
    end
end

-- Versuchsprotokoll: Steintafel, Kopf + 10 Zeilen à Nummer und bis zu 6 Mini-Runen mit Rand und Marke (02 §7).
function R:_CreateLog()
    local hud = self._hud
    local log = CreateFrame("Frame", nil, hud)
    local bg = log:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(CFG.media.log)
    bg:SetAllPoints(log)
    local title = log:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetText(Loc().log_title)
    self._log, self._logTitle, self._logRows = log, title, {}
    for i = 1, CFG.log_rows do
        local row = { cells = {} }
        row.num = log:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.num:SetJustifyH("RIGHT")
        for p = 1, Scene().MAX do
            local c = CreateFrame("Frame", nil, log)
            c.rim = c:CreateTexture(nil, "BORDER")
            c.rim:SetAllPoints(c)
            c.rune = c:CreateTexture(nil, "ARTWORK")
            c.rune:SetPoint("CENTER")
            c.mark = c:CreateTexture(nil, "OVERLAY")
            c.mark:SetSize(9, 9)
            c.mark:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 1, -1)
            c:Hide()
            row.cells[p] = c
        end
        row.count = log:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        self._logRows[i] = row
    end
    log:Hide()
end

local function Move(f, parent, w, h, x, y, point, relPoint)
    if w then f:SetSize(w, h) end
    f:ClearAllPoints()
    f:SetPoint(point or "CENTER", parent, relPoint or point or "CENTER", x, y)
end

--- Maße und Lagen von Szene, Logo, HUD, Runenauswahl, Knöpfen und Protokoll aus der CFG (Aufbau und Dev-Layout-
--- Editor, Schritt 8). Spielzustand und Ansicht bleiben; log_rows gilt nur beim Aufbau.
function R:ApplyLayout()
    local UI, hud = ArcadiaNexus.UI, self._hud
    Scene():ApplyLayout()
    local logo = self._logoTex
    Move(logo, logo:GetParent(), CFG.logo_w, CFG.logo_h, CFG.logo_ofs_x, CFG.logo_ofs_y)
    logo:SetAlpha(CFG.logo_alpha)
    for _, e in ipairs({ { self._scoreBox, "hud_score" }, { self._bestBox, "hud_best" } }) do
        local k = e[2]
        Move(e[1], hud, CFG[k .. "_w"], CFG[k .. "_h"], CFG[k .. "_x"], CFG[k .. "_y"])
        if UI.StyleHudStatFrame then UI.StyleHudStatFrame(e[1], CFG[k .. "_alpha"]) end
    end
    local bar = self._palette
    Move(bar, hud, CFG.palette_w, CFG.palette_h, CFG.palette_ofs_x, CFG.palette_ofs_y)
    bar:SetAlpha(CFG.palette_alpha)
    local count = #self.paletteButtons
    local total = count * CFG.palette_btn + (count - 1) * CFG.palette_gap
    for rune, btn in ipairs(self.paletteButtons) do
        Move(btn, bar, CFG.palette_btn, CFG.palette_btn,
            -total / 2 + CFG.palette_btn / 2 + (rune - 1) * (CFG.palette_btn + CFG.palette_gap), 0)
        btn.rune:SetSize(CFG.palette_rune, CFG.palette_rune)
    end
    local keys = self._buttonKeys
    total = #keys * CFG.button_w + (#keys - 1) * CFG.button_gap
    for i, key in ipairs(keys) do
        Move(self[key], hud, CFG.button_w, CFG.button_h,
            -total / 2 + CFG.button_w / 2 + (i - 1) * (CFG.button_w + CFG.button_gap), CFG.buttons_ofs_y)
    end
    local log = self._log
    Move(log, hud, CFG.log_w, CFG.log_h, CFG.log_ofs_x, CFG.log_ofs_y)
    log:SetAlpha(CFG.log_alpha)
    Move(self._logTitle, log, nil, nil, 0, -(CFG.log_head - 14) / 2, "TOP")
    local cell = CFG.log_rune + 2
    for i, row in ipairs(self._logRows) do
        local y = -CFG.log_head - (i - 1) * CFG.log_row_h - CFG.log_row_h / 2
        Move(row.num, log, nil, nil, 20, y, "RIGHT", "TOPLEFT")
        for p, c in ipairs(row.cells) do
            Move(c, log, cell, cell, 24 + cell / 2 + (p - 1) * cell, y, "CENTER", "TOPLEFT")
            c.rune:SetSize(CFG.log_rune - 2, CFG.log_rune - 2)
        end
        Move(row.count, log, nil, nil, 24 + #row.cells * cell + 2, y, "LEFT", "TOPLEFT")
    end
    local board = Board()
    if board then self:UpdateSockets() end
end

function R:_CreateControls()
    local L, UI, S = Loc(), ArcadiaNexus.UI, ArcadiaNexus.TS_Settings
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local anchor = CreateFrame("Frame", nil, bar.frame)
    anchor:SetSize(130, 32)
    anchor:SetPoint("CENTER", bar.frame, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._diffDropdown = UI.CreateSimpleDropdown(anchor, 0, 0, 130, "", {
        { key = "easy", label = L.diff_easy }, { key = "normal", label = L.diff_normal }, { key = "hard", label = L.diff_hard },
    }, function()
        local E = Engine()
        return E.activeConfig and E.activeConfig.difficulty or S:Get("difficulty")
    end, function(key) S:Set("difficulty", key) end)
    self._startBtn = UI.CreateArcadiaButton(bar.frame, L.btn_start, 144, 32)
    self._startBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    self._startBtn:SetScript("OnClick", function()
        if Engine().activeGame then Engine():SaveAndPause() else R:StartNewGame() end
        R:_RefreshContinueButton()
    end)
    self._continueBtn = UI.CreateArcadiaButton(bar.frame, L.btn_resume, 144, 32)
    self._continueBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[3], bar.y.button)
    self._continueBtn:SetScript("OnClick", function() R:ContinueGame() end)
    self:_RefreshContinueButton()
end

function R:_RefreshContinueButton()
    local btn = self._continueBtn
    if not btn then return end
    local E = Engine()
    if not E.activeGame and E:CanContinueSave(ArcadiaNexus.TS_Settings:LoadSave()) then btn:Enable() else btn:Disable() end
end

function R:StartNewGame()
    local E = Engine()
    if E.activeGame then E:SaveAndPause() end
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    E:StartGame({ overwrite = true })
    self:_RefreshContinueButton()
end

function R:ContinueGame()
    local E = Engine()
    if E.activeGame or not E:CanContinueSave(ArcadiaNexus.TS_Settings:LoadSave()) then return end
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    E:StartGame({ mode = "continue" })
    self:_RefreshContinueButton()
end

-- ============================================================
-- Zustände der Fassungen (02 §8)
-- ============================================================

--- Anzeige einer Fassung aus dem Board-Zustand: gesperrt (Grün), gesetzte Rune, Geist der letzten Eingabe
--- (Zustand gedimmt), leer, oder enthüllt (Niederlage).
function R:SocketView(board, i)
    local Lg = ArcadiaNexus.TS_Logic
    if self.revealed then
        return { kind = "reveal", rune = board.secretCode[i], rimCell = 0, rimColor = CFG.color_reveal,
            markCell = R.CELL_REVEAL, markColor = CFG.color_reveal }
    end
    local locked = Lg:LockedRune(board, i)
    if locked then
        return { kind = "locked", rune = locked, rimCell = R.MARK_CELL[2], rimColor = CFG.color_green,
            markCell = R.MARK_CELL[2], markColor = CFG.color_green, lockFx = self:_LockFxOn() }
    end
    local selected = i == self.selectedSlot and board.phase == "PLAYING"
    local current = board.currentGuess[i] or 0
    if current > 0 then return { kind = "rune", rune = current, selected = selected } end
    local last = board.attempts[#board.attempts]
    if last then
        local mark = last.marks[i]
        local view = { kind = "ghost", rune = last.guess[i], alpha = CFG.ghost_alpha, stateAlpha = CFG.ghost_alpha,
            mark = mark, selected = selected }
        if not Hidden(mark) then
            local c = R.MarkColor(mark)
            view.rimCell, view.rimColor, view.markCell, view.markColor = R.MARK_CELL[mark], c, R.MARK_CELL[mark], c
        end
        return view
    end
    return { kind = "empty", selected = selected }
end

function R:UpdateSockets()
    local board = Board()
    if not board then return end
    local S = Scene()
    local anyFx = false
    for i = 1, board.codeLength do
        local view = self:SocketView(board, i)
        S:ShowSocket(i, view)
        anyFx = anyFx or (view.lockFx and S.lockFxInfo ~= nil)
    end
    Seq():Reapply()
    self:_UpdateLockFxLoop(anyFx)
end

--- Flipbook an gesperrten Runen: nur mit Bewegung (nicht reduziert) und wenn der Client den Atlas kennt.
function R:_LockFxOn()
    return CFG.lock_fx_enabled and self:_Animated() and true or false
end

--- Läuft, solange mindestens eine gesperrte Rune das Flipbook zeigt; sonst angehalten.
function R:_UpdateLockFxLoop(on)
    if not on then Seq():StopFx(); return end
    local S = Scene()
    Seq():StartFx(function(t) S:SetLockFxFrame(math.floor(t * CFG.lock_fx_fps)) end)
end

function R:UpdateBolts(board)
    local S, Lg = Scene(), ArcadiaNexus.TS_Logic
    for i = 1, board.codeLength do S:SetBolt(i, board.phase == "WON" or Lg:IsLocked(board, i)) end
end

function R:UpdateBoard()
    local board = Board()
    if not board then return end
    self.selectedSlot = self:_FirstOpenSlot(1)
    self:UpdateBolts(board)
    self:UpdateSockets()
    self:UpdateLog(board)
    self:UpdateStatus(board)
    self:RefreshInputs()
end

--- Erste nicht gesperrte, leere Position ab `from` (umlaufend); sonst die erste nicht gesperrte.
function R:_FirstOpenSlot(from)
    local board = Board()
    if not board then return 1 end
    local n, Lg = board.codeLength, ArcadiaNexus.TS_Logic
    for k = 0, n - 1 do
        local i = ((from or 1) - 1 + k) % n + 1
        if not Lg:IsLocked(board, i) and (board.currentGuess[i] or 0) == 0 then return i end
    end
    for i = 1, n do if not Lg:IsLocked(board, i) then return i end end
    return 1
end

function R:SelectSlot(idx)
    self.selectedSlot = idx
    self:UpdateSockets()
end

function R:FlashIncomplete()
    local board = Board()
    if not board then return end
    local S = Scene()
    for i = 1, board.codeLength do
        if not ArcadiaNexus.TS_Logic:IsLocked(board, i) and (board.currentGuess[i] or 0) == 0 then
            local view = self:SocketView(board, i)
            view.rimCell, view.rimColor, view.stateAlpha = R.MARK_CELL[0], CFG.color_red, 1
            S:ShowSocket(i, view)
        end
    end
    if not self._flashGuard then self._flashGuard = ArcadiaNexus.TimerGuard.New() end
    self._flashGuard:Cancel()
    local sid = Engine()._sessionId
    self._flashGuard:After(CFG.flash_time, function()
        if ArcadiaNexus.GameSession:IsSession(Engine(), sid) then R:UpdateSockets() end
    end)
end

-- ============================================================
-- Protokoll, HUD, Eingaben
-- ============================================================
function R:UpdateLog(board)
    local log = self._log
    local show = board ~= nil and ArcadiaNexus.TS_Settings:Get("showLog")
    if show then log:Show() else log:Hide() end
    if not board then return end
    local count = CFG.feedback_mode == "greenCount"
    for i, row in ipairs(self._logRows) do
        local attempt = board.attempts[i]
        row.num:SetText(attempt and tostring(i) or "")
        local yellow = 0
        for p, c in ipairs(row.cells) do
            if attempt and p <= board.codeLength then
                local mark = attempt.marks[p]
                if mark == 1 then yellow = yellow + 1 end
                ArcadiaNexus.TS_Runes.Apply(c.rune, attempt.guess[p], "light")
                if Hidden(mark) then
                    c.rim:Hide(); c.mark:Hide()
                else
                    local col = R.MarkColor(mark)
                    R.SetCell(c.rim, CFG.media.socket_states, R.MARK_CELL[mark])
                    c.rim:SetVertexColor(col[1], col[2], col[3], 1)
                    R.SetCell(c.mark, CFG.media.marks, R.MARK_CELL[mark])
                    c.mark:SetVertexColor(col[1], col[2], col[3], 1)
                    c.rim:Show(); c.mark:Show()
                end
                c:Show()
            else
                c:Hide()
            end
        end
        if attempt and count then
            local col = CFG.color_yellow
            row.count:SetText(tostring(yellow))
            row.count:SetTextColor(col[1], col[2], col[3])
            row.count:Show()
        else
            row.count:Hide()
        end
    end
end

function R:ToggleLog()
    local S = ArcadiaNexus.TS_Settings
    S:Set("showLog", not S:Get("showLog"))
    self:UpdateLog(Board())
end

function R:UpdateStatus(board)
    local L = Loc()
    local score = ArcadiaNexus.TS_Logic:GetScore(board)
    local text
    if board.phase == "PLAYING" then
        local used = math.min(#board.attempts + 1, board.maxAttempts)
        text = string.format(L.hud_status, used, board.maxAttempts, score)
    else
        text = L.hud_score .. ": " .. score
    end
    local game = Engine().activeGame
    if game and game.devTouched then text = text .. " " .. L.hud_dev end
    self.scoreFS:SetText(text)
    self.bestFS:SetText(L.hud_highscore .. ": " .. ArcadiaNexus.ScoreManager:GetBestScore(GAME_ID, board.difficulty))
    self._scoreBox:Show()
    self._bestBox:Show()
end

function R:RefreshInputs()
    local E = Engine()
    local playing = E.state == "PLAYING" and not Seq():IsBusy()
    local board = Board()
    local function Enabled(button, on) if button then if on then button:Enable() else button:Disable() end end end
    for i, s in ipairs(Scene().sockets) do Enabled(s, playing and board ~= nil and i <= board.codeLength and not E:IsLocked(i)) end
    for _, b in ipairs(self.paletteButtons) do Enabled(b, playing) end
    Enabled(self.submitButton, playing)
    Enabled(self.clearButton, playing)
    Enabled(self.copyButton, playing and board ~= nil and #board.attempts > 0)
    Enabled(self.logButton, board ~= nil)
end

function R:_SetPlayAreaShown(shown)
    for _, f in ipairs({ self._palette, self.clearButton, self.copyButton, self.submitButton, self.logButton }) do
        if shown then f:Show() else f:Hide() end
    end
    Scene():SetGateShown(shown)
end

-- ============================================================
-- Animationen (04 §6.1–6.3, Schritt 4)
-- ============================================================
function R:_Animated()
    return not ArcadiaNexus.TS_Settings:Get("reducedMotion")
end

--- Merkt den angezeigten Stand: gesetzte Runen und Zahl der Versuche (Grundlage für „was ist neu“).
function R:_Remember(board)
    if not board then self._lastGuess, self._attemptsSeen = nil, 0; return end
    local g = {}
    for i = 1, board.codeLength do g[i] = board.currentGuess[i] or 0 end
    self._lastGuess, self._attemptsSeen = g, #board.attempts
end

--- Gültigkeit je Tick: dieselbe Sitzung und die Partie läuft noch.
function R:_SessionCheck()
    local E, sid = Engine(), Engine()._sessionId
    return function()
        return sid ~= nil and ArcadiaNexus.GameSession:IsSession(E, sid) and E.state == "PLAYING"
    end
end

--- Rune setzen (04 §6.2): genau eine neu gesetzte oder geänderte Rune blendet ein und schrumpft auf 1,0.
function R:_AnimatePlace()
    local board = Board()
    if not board then return end
    -- Ein noch laufendes Setzen endet sofort, sonst überschriebe es die gerade gesetzte Ansicht (z. B. Geist 0,4).
    if Seq():Kind() == "place" then
        Seq():Cancel()
        Scene():SetRuneScale(self._placeSlot, 1)
        Scene():SetGlow(self._placeSlot, 0)
        self:UpdateSockets()
    end
    local prev = self._lastGuess or {}
    local changed
    local count = 0
    for i = 1, board.codeLength do
        local now = board.currentGuess[i] or 0
        if now > 0 and now ~= (prev[i] or 0) and not ArcadiaNexus.TS_Logic:IsLocked(board, i) then
            changed, count = i, count + 1
        end
    end
    self:_Remember(board)
    if count ~= 1 or not self:_Animated() then return end
    local S, i = Scene(), changed
    self._placeSlot = i
    Seq():Run({ { 0, CFG.place_time, function(p)
        local alpha, scale = ArcadiaNexus.TS_Sequence.PlacePose(p)
        S:SetSocketAlpha(i, alpha)
        S:SetRuneScale(i, scale)
    end }, { 0, CFG.glow_place_time, function(p)
        S:SetGlow(i, CFG.glow_place_alpha * (1 - p), CFG.color_select)
    end } }, { kind = "place", isValid = self:_SessionCheck() })
end

--- Ein Funke (star4) ab ts von (x, y) in Richtung dir (D, Tormitte); nimmt den nächsten Funken aus dem Pool
--- (umlaufend, R._sparkNext je Ablauf). Ohne sparks_enabled: nichts. Liefert das Ende der Spur.
function R:_SparkTrack(tracks, ts, x, y, dir)
    if not CFG.sparks_enabled then return ts end
    local S, SQ = Scene(), ArcadiaNexus.TS_Sequence
    local j = (self._sparkNext or 0) % S.SPARKS + 1
    self._sparkNext = j
    local owner = {}
    local dx, dy = math.cos(dir) * CFG.spark_travel, math.sin(dir) * CFG.spark_travel
    tracks[#tracks + 1] = { ts, CFG.spark_time, function(p)
        if p <= 0 or p >= 1 then S:ReleaseSpark(j, owner); return end
        local alpha, dist, scale = SQ.SparkPose(p)
        S:SetSpark(j, owner, x + dx * dist, y + dy * dist, alpha, scale)
    end }
    return ts + CFG.spark_time
end

--- Spuren der Auswertung des letzten Versuchs ab t0; liefert die Spuren und ihr Ende. Je Position i um
--- (i − 1)·eval_stagger versetzt: Rand, Marke und Farbglanz blenden ein; neu grüne Positionen lösen ihren Bolzen
--- (350 → 414 G mit Überschwinger) mit 2 Funken am Bolzenfuß.
function R:_EvalTracks(board, t0, tracks)
    local n = #board.attempts
    local last, prev = board.attempts[n], board.attempts[n - 1]
    local S, SQ = Scene(), ArcadiaNexus.TS_Sequence
    local stop = t0
    for i = 1, board.codeLength do
        local ti = t0 + (i - 1) * CFG.eval_stagger
        local wasLocked = prev and prev.marks[i] == 2
        local view = S.sockets[i]._view or {}
        local runeTo, stateTo = view.alpha or 1, view.stateAlpha or 1
        local mark = last.marks[i]
        if not wasLocked then
            tracks[#tracks + 1] = { ti, CFG.eval_mark, function(p)
                S:SetSocketAlpha(i, 1 + (runeTo - 1) * p, stateTo * p)
            end }
            stop = math.max(stop, ti + CFG.eval_mark)
            if not Hidden(mark) then
                local color = R.MarkColor(mark)
                tracks[#tracks + 1] = { ti, CFG.glow_eval_time, function(p)
                    S:SetGlow(i, CFG.glow_eval_alpha * SQ.GlowPulse(p), color)
                end }
                stop = math.max(stop, ti + CFG.glow_eval_time)
            end
        end
        if mark == 2 and not wasLocked then
            tracks[#tracks + 1] = { ti, CFG.bolt_time, function(p)
                S:SetBoltRadius(i, SQ.BoltRadius(p, CFG.bolt_r_locked, CFG.bolt_r_open, CFG.bolt_overshoot))
            end }
            stop = math.max(stop, ti + CFG.bolt_time)
            -- 2 Funken am Bolzenfuß (Ringinnenkante), nach innen gefächert.
            local phi = ArcadiaNexus.TS_Scene.Angle(i, board.codeLength, 0)
            local r = CFG.r_ring_in * CFG.gate_size / 1024
            local x, y = math.cos(phi) * r, math.sin(phi) * r
            for _, d in ipairs({ -0.7, 0.7 }) do
                stop = math.max(stop, self:_SparkTrack(tracks, ti, x, y, phi + math.pi + d))
            end
        end
    end
    return tracks, stop
end

--- Auswertung (04 §6.3): je Position i um (i − 1)·eval_stagger versetzt blenden Rand und Marke ein, die Rune geht
--- auf ihren Endwert (Geist 0,4 oder voll); neu grüne Positionen lösen ihren Bolzen (350 → 414 G mit Überschwinger).
--- Eingaben sind bis zum Ende gesperrt. Die Endpose ist bereits gesetzt (UpdateBoard), die Spuren starten davor.
function R:_AnimateEvaluation()
    local board = Board()
    if not board then return end
    local seen = self._attemptsSeen or 0
    self:_Remember(board)
    if #board.attempts <= seen or not self:_Animated() then return end
    self._sparkNext = 0
    local tracks = self:_EvalTracks(board, 0, {})
    Seq():Run(tracks, { kind = "eval", busy = true, isValid = self:_SessionCheck(),
        onDone = function() R:RefreshInputs() end })
    self:RefreshInputs()
end

-- ============================================================
-- Endsequenzen (04 §6.4–6.6, Schritt 5)
-- ============================================================

--- Prüfen über den Renderer (Knopf, später Tastatur/Gamepad): merkt sich, dass ein Spielende in diesem Aufruf
--- live eingegeben wurde und die volle Sequenz bekommt (04 §6.6).
function R:Submit()
    if Seq():IsBusy() or Engine().state ~= "PLAYING" then return false end
    self._liveSubmit = true
    local ok = Engine():HandleSubmit()
    self._liveSubmit = nil
    return ok
end

--- Spielt die Endsequenz des aktuellen, verbuchten Ergebnisses noch einmal (reine Darstellung: keine Buchung, kein
--- Spielstand; Dialog danach wie beim ersten Mal). Für die Abnahme der Animationen (Dev-Addon, Schritt 8).
function R:ReplayEndSequence()
    local E, board = Engine(), Board()
    local data = E._lastResult
    if not board or not data or (E.state ~= "WON" and E.state ~= "LOST") or not self.frame:IsShown() then
        return false
    end
    local state = E.activeGame:GetBoardState()
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    self:_StopSequences()
    self._hud:SetAlpha(1)
    self.revealed = false
    local S = Scene()
    S:Reset()
    S:Layout(board.codeLength)
    self:UpdateBoard()
    if E.state == "WON" then self:_RunWin(board, state, data) else self:_RunLoss(board, state, data) end
    return true
end

function R:_StopSequences()
    Seq():Cancel()
    Seq():StopAmbient()
    Seq():StopFx()
    Scene():HideSparks()
    if self._skipBtn then self._skipBtn:Hide() end
end

function R:SkipSequence()
    local kind = Seq():Kind()
    if kind == "win" or kind == "loss" then Seq():Finish() end
end

--- Gültigkeit je Tick einer Endsequenz: Frame sichtbar (Seq), dieselbe Sitzung, dasselbe Ergebnis (04 §8).
function R:_ResultCheck(data, phase)
    local E, sid = Engine(), Engine()._sessionId
    return function()
        return sid ~= nil and ArcadiaNexus.GameSession:IsSession(E, sid) and E._lastResult == data
            and E.state == phase
    end
end

--- Dialog nur für das aktuelle, verbuchte Ergebnis bei sichtbarem Frame.
function R:_ShowResultIfCurrent(won, state, data)
    if self._skipBtn then self._skipBtn:Hide() end
    if not (data and data.processed and Engine()._lastResult == data and self.frame:IsShown()) then return end
    self:ShowOverlay(won, state, data)
end

--- Öffnungssequenz (04 §6.4): Auswertung des letzten Versuchs, dann S1 Anlauf · S2 Volllauf · S3 Auslauf auf ganze
--- Umdrehungen · S4 Kern und Blitz · S5 Platten · S6 Zoom (HUD/Protokoll blenden aus) · S7 Halt → Dialog.
--- Reduziert: keine Drehung, kein Zoom; Platten und Kern blenden aus, Kammer ein, Halt, Dialog.
function R:_RunWin(board, state, data)
    local S, SQ, C = Scene(), ArcadiaNexus.TS_Sequence, CFG
    local tracks, cues = {}, {}
    local plates = { S.plateL, S.plateR }
    local opts = { kind = "win", busy = true, isValid = self:_ResultCheck(data, "WON"), cues = cues,
        onEnd = function() Engine():StopSpin() end,
        onDone = function()
            S:SetGateOpen(true)
            for _, t in ipairs(plates) do t:SetAlpha(1) end
            R:_ShowResultIfCurrent(true, state, data)
        end }
    for _, e in ipairs(S.eyes) do e:SetAlpha(0); e:Show() end
    if not self:_Animated() then
        local f = C.reduced_fade
        cues[1] = { 0, function() Engine():PlayCue("open") end, true }
        tracks[1] = { 0, f, function(p)
            for _, t in ipairs(plates) do t:SetAlpha(1 - p) end
            S.core:SetAlpha(1 - p)
            S.coreGlow:SetAlpha((1 - p) * (C.core_pulse_min + C.core_pulse_max) / 2)
            S.innerGlow:SetAlpha(p)
            S:SetInnerRing(C.inner_ring_alpha * p, 0)
            S.veins:SetAlpha(C.veins_alpha_max + (C.veins_alpha_open - C.veins_alpha_max) * p)
            for _, e in ipairs(S.eyes) do e:SetAlpha(C.eye_alpha_open * p) end
        end }
        tracks[2] = { f, C.reduced_hold, function() end }
        Seq():Run(tracks, opts)
        return
    end
    self._sparkNext = 0
    local _, t0 = self:_EvalTracks(board, 0, tracks)
    local plan = SQ.SpinPlan()
    local spinDur = plan.up + plan.hold + plan.settle
    -- S1–S3: Ring und Fassungen drehen; Endwinkel ganze Umdrehungen → Landung auf den Ausgangsplätzen.
    cues[#cues + 1] = { t0, function() Engine():PlayCue("spin") end }
    tracks[#tracks + 1] = { t0, spinDur, function(p)
        local a = SQ.SpinAngle(plan, p * spinDur)
        if p >= 1 and C.spin_land_full_turn then a = 0 end
        S:SetTheta(C.spin_dir * a)
        -- Innerer Ring fliegt mit dem Anlauf ein (groß → 1, Alpha 0 → Ziel); Drehung nur mit inner_ring_speed ≠ 0.
        local q = SQ.EaseOutCubic(p * spinDur / C.inner_ring_fade)
        S:SetInnerRing(C.inner_ring_alpha * q, C.inner_ring_speed * C.spin_dir * a,
            C.inner_ring_scale_from + (1 - C.inner_ring_scale_from) * q)
    end }
    -- S2: Funken am Ringumfang, gleichmäßig über den Volllauf verteilt, tangential in Drehrichtung.
    local rOut = C.r_ring_out * C.gate_size / 1024
    for j = 0, C.spark_ring_count - 1 do
        local a = j * 2 * math.pi / C.spark_ring_count
        self:_SparkTrack(tracks, t0 + plan.up + j * plan.hold / C.spark_ring_count, math.cos(a) * rOut,
            math.sin(a) * rOut, a + C.spin_dir * math.pi / 2)
    end
    tracks[#tracks + 1] = { t0, plan.up, function(p)
        S.veins:SetAlpha(C.veins_alpha_max + (C.veins_alpha_open - C.veins_alpha_max) * p)
        S.coreGlow:SetAlpha(0.6 + 0.4 * p)
    end }
    tracks[#tracks + 1] = { t0 + 0.4, plan.up - 0.4, function(p)
        for _, e in ipairs(S.eyes) do e:SetAlpha(C.eye_alpha_open * p) end
    end }
    -- S4: Kern wächst und erlischt, Blitz 0 → flash_alpha → 0.
    local t4 = t0 + spinDur
    tracks[#tracks + 1] = { t4, C.core_flash, function(p)
        S:SetCore(1 + (C.core_flash_scale - 1) * p, 1 - p)
        S.coreGlow:SetAlpha(1 - p)
        S.flash:SetAlpha(C.flash_alpha * (1 - math.abs(2 * p - 1)))
    end }
    -- S5: Platten gleiten unter der Kreismaske hinaus, Kammer-Glanz ein, „Tor öffnet“.
    local t5 = t4 + C.core_flash
    cues[#cues + 1] = { t5, function() Engine():PlayCue("open") end, true }
    tracks[#tracks + 1] = { t5, C.plate_time, function(p)
        S:SetPlateSlide(C.plate_slide * SQ.EaseInOutCubic(p))
        S.innerGlow:SetAlpha(p)
    end }
    -- S6: Zoom um die Tormitte; HUD, Protokoll und Runenauswahl blenden aus.
    local t6 = t5 + C.plate_time
    tracks[#tracks + 1] = { t6, C.zoom_time, function(p)
        S:SetZoom(1 + (C.zoom_scale - 1) * SQ.EaseInOutSine(p))
    end }
    tracks[#tracks + 1] = { t6, C.hud_fade, function(p) R._hud:SetAlpha(1 - p) end }
    -- S7: Halt, dann Dialog (onDone).
    tracks[#tracks + 1] = { t6 + C.zoom_time, C.hold_time, function() end }
    self._skipBtn:Show()
    Seq():Run(tracks, opts)
end

--- Niederlage (04 §6.5): Auswertung des letzten Versuchs, nach loss_wait blenden die Runen in reveal_time auf den
--- Geheimcode mit weißem „Enthüllt“-Rand über, loss_hold Halt, Dialog. Reduziert: Auswertung sofort, Überblendung
--- bleibt (nur Alpha).
function R:_RunLoss(board, state, data)
    local S = Scene()
    local tracks, t0 = {}, 0
    if self:_Animated() then tracks, t0 = self:_EvalTracks(board, 0, tracks) end
    local before, after = {}, {}
    for i = 1, board.codeLength do before[i] = S.sockets[i]._view end
    self.revealed = true
    for i = 1, board.codeLength do after[i] = self:SocketView(board, i) end
    self.revealed = false
    local tr = t0 + CFG.loss_wait
    for i = 1, board.codeLength do
        tracks[#tracks + 1] = { tr, CFG.reveal_time, function(p)
            if p <= 0 then return end  -- vor der Überblendung gilt die Auswertung
            local view = p < 0.5 and before[i] or after[i]
            if S.sockets[i]._view ~= view then S:ShowSocket(i, view) end
            local a = p < 0.5 and 1 - 2 * p or 2 * p - 1
            S:SetSocketAlpha(i, (view.alpha or 1) * a, (view.stateAlpha or 1) * a)
        end }
    end
    tracks[#tracks + 1] = { tr + CFG.reveal_time, CFG.loss_hold, function() end }
    self._skipBtn:Show()
    Seq():Run(tracks, { kind = "loss", busy = true, isValid = self:_ResultCheck(data, "LOST"),
        onDone = function()
            R.revealed = true
            R:UpdateSockets()
            R:_ShowResultIfCurrent(false, state, data)
        end })
end

--- Umgebung in Ruhe (04 §6.1): Kern-Glanz und Adern pulsieren, solange die Partie läuft und das Tor zu ist.
--- Reduzierte Bewegung oder ambient_enabled = false: feste Mittelwerte.
function R:_UpdateAmbient()
    local S = Scene()
    if Engine().state ~= "PLAYING" or S.open then Seq():StopAmbient(); return end
    Seq():StartAmbient(function(core, veins)
        S.coreGlow:SetAlpha(core)
        S.veins:SetAlpha(veins)
    end, CFG.ambient_enabled and self:_Animated())
end

-- ============================================================
-- Gamepad und Tastatur (02 §11, E-TS12, Schritt 6)
-- ============================================================
local PAD_KEYS = { LEFT = true, RIGHT = true, UP = true, DOWN = true, SPACE = true, BACKSPACE = true, E = true,
    L = true }   -- Enter bleibt beim Chat (W-1)

--- Tasten, die Titan's Seal selbst behandelt (Aktionen, dazu 1–8 = Rune direkt setzen).
function R:IsPadKey(key)
    return PAD_KEYS[key] == true or (type(key) == "string" and key:match("^[1-8]$") ~= nil)
end

--- Rahmen um die Rune unter dem Cursor in der Runenauswahl; erscheint erst nach der ersten Pad-/Tasteneingabe.
function R:_ShowRuneCursor(on)
    self._cursorOn = on and true or false
    for rune, b in ipairs(self.paletteButtons) do
        if self._cursorOn and rune == self.runeCursor then b.cursor:Show() else b.cursor:Hide() end
    end
end

--- Nächste nicht gesperrte Position in Richtung dir (±1), umlaufend.
function R:_StepSlot(dir)
    local board = Board()
    if not board then return end
    local n, Lg = board.codeLength, ArcadiaNexus.TS_Logic
    local i = self.selectedSlot or 1
    for _ = 1, n do
        i = (i - 1 + dir) % n + 1
        if not Lg:IsLocked(board, i) then self:SelectSlot(i); return end
    end
end

--- Setzt eine Rune in die gewählte Position und springt weiter (wie ein Klick in der Runenauswahl).
function R:_SetRune(rune)
    self.runeCursor = rune
    self:_ShowRuneCursor(true)
    if Engine():HandleSetSlot(self.selectedSlot or 1, rune) then self:SelectSlot(self:_FirstOpenSlot(self.selectedSlot + 1)) end
end

--- Eine Aktion von Gamepad (input.send) oder Tastatur. Rückgabe: true = verwendet (Taste nicht weitergeben).
--- Während einer Endsequenz überspringt SPACE (A); während der Auswertung ist alles gesperrt.
function R:PadInput(key, down)
    if not self:IsPadKey(key) then return false end
    local E = Engine()
    local kind = Seq():Kind()
    if kind == "win" or kind == "loss" then
        if key == "SPACE" and down then self:SkipSequence() end
        return key == "SPACE"
    end
    if E.state ~= "PLAYING" then return false end
    if not down or Seq():IsBusy() then return true end
    local digit = tonumber(key)
    if digit then
        self:_SetRune(digit)
    elseif key == "LEFT" then
        self:_StepSlot(-1)
    elseif key == "RIGHT" then
        self:_StepSlot(1)
    elseif key == "UP" or key == "DOWN" then
        local count = ArcadiaNexus.TS_Logic.RUNE_COUNT
        if self._cursorOn then
            self.runeCursor = (self.runeCursor - 1 + (key == "UP" and 1 or -1)) % count + 1
        end
        self:_ShowRuneCursor(true)
    elseif key == "SPACE" then
        if not self._cursorOn then self:_ShowRuneCursor(true) else self:_SetRune(self.runeCursor) end
    elseif key == "BACKSPACE" then
        if not E:IsLocked(self.selectedSlot) then E:HandleClearSlot(self.selectedSlot) end
        self:SelectSlot(self.selectedSlot)
    elseif key == "E" then
        self:Submit()
    elseif key == "L" then
        self:ToggleLog()
    end
    return true
end

-- ============================================================
-- Zustände
-- ============================================================
function R:EnterIdleState()
    if self._flashGuard then self._flashGuard:Cancel() end
    self:_StopSequences()
    self._hud:SetAlpha(1)
    self:_ShowRuneCursor(false)
    self._lastGuess, self._attemptsSeen = nil, 0
    if self._diffDropdown then self._diffDropdown:SetEnabled(true); self._diffDropdown:RefreshDisplay() end
    self.state, self.revealed = "IDLE", false
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    Scene():Reset()
    self:_SetPlayAreaShown(false)
    self:UpdateLog(nil)
    self._scoreBox:Hide()
    self._bestBox:Hide()
    self._logoTex:Show()
    self._startBtn:SetLabel(Loc().btn_start)
    self:RefreshInputs()
    self:_RefreshContinueButton()
end

function R:OnGameStarted(state)
    if self._diffDropdown then self._diffDropdown:SetEnabled(false); self._diffDropdown:RefreshDisplay() end
    self.state, self.revealed = state.phase, false
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    self._logoTex:Hide()
    self._startBtn:SetLabel(Loc().btn_pause)
    self:_RefreshContinueButton()
    self:_StopSequences()
    self._hud:SetAlpha(1)
    self.runeCursor = 1
    self:_ShowRuneCursor(false)
    local S = Scene()
    S:Reset()
    S:Layout(state.codeLength)
    self:_SetPlayAreaShown(true)
    -- Ein offenes Ergebnis nach dem Fortsetzen zeigt bereits den Endzustand (04 §6.6).
    if state.phase == "WON" then S:SetGateOpen(true) end
    self.revealed = state.phase == "LOST"
    self:UpdateBoard()
    -- Nach Laden/Fortsetzen keine Animation (04 §6.3): Stand merken, nur Neues wird animiert.
    self:_Remember(Board())
    self:_UpdateAmbient()
end

function R:OnGameEnded(won, state, data)
    self.state = won and "WON" or "LOST"
    -- Volle Sequenz nur für einen gerade hier eingegebenen, sichtbaren Sieg/Verlust (04 §6.6); sonst Endpose.
    local live = self._liveSubmit and not (data and data.localReplay) and self.frame:IsShown()
    Seq():Finish()
    self:_StopSequences()
    local board = Board()
    self:_RefreshContinueButton()
    if live and board then
        self:UpdateBoard()
        self:_Remember(board)
        if won then self:_RunWin(board, state, data) else self:_RunLoss(board, state, data) end
        return
    end
    if won then
        Scene():SetGateOpen(true)
        if not (data and data.localReplay) then Engine():PlayCue("open") end
    else
        self.revealed = true
    end
    self:UpdateBoard()
    self:_Remember(board)
    self:_ShowResultIfCurrent(won, state, data)
end

function R:ShowOverlay(won, state, data)
    local UI, L = ArcadiaNexus.UI, Loc()
    local symbolRow
    if not won then
        symbolRow = {}
        for i = 1, state.codeLength do
            local rune = state.secretCode[i]
            symbolRow[i] = { icon = ArcadiaNexus.TS_Runes.Icon(rune), atlas = ArcadiaNexus.TS_Runes.Atlas(rune, "light"),
                color = { 1, 1, 1 } }
        end
    end
    local SM = ArcadiaNexus.ScoreManager
    UI.ShowArcadeResult(self._dialogHost, {
        title = (won and L.result_win_title or L.result_loss_title) .. (data and data.dev and " " .. L.hud_dev or ""),
        subtitle = data and data.dev and L.result_dev
            or (won and string.format(L.result_win_sub, state.attemptCount, state.maxAttempts) or L.result_loss_sub),
        symbolRow = symbolRow, gameId = GAME_ID, difficulty = state.difficulty, result = won and "WIN" or "LOSS",
        score = state.score, highscore = SM:GetBestScore(GAME_ID, state.difficulty),
        newHighscore = data and data.newHighscore, xp = data and data.awardedXP or 0,
        gold = data and data.awardedGold or 0, L = L,
        onRetry = function()
            Engine():SaveAndPause()
            Engine():StartGame({ overwrite = true })
        end,
        onExit = function() Engine():SaveAndPause() end,
    })
end

-- [GAMEHUB_REGISTERED]
ArcadiaNexus.RegisterGame({ save = { slots = 1 }, lifecycle = { leave = "SaveAndPause" },
    -- Gamepad (E-TS12): Aktionen senden dieselben Tasten wie die Tastatur; Fokus-Navigation bleibt für die übrigen
    -- Knöpfe, der Überspringen-Knopf ist kein Fokusziel (A/Leertaste überspringen).
    input = {
        actions = {
            { id = "SLOT_PREV", key = "LEFT",      pad = "PADDLEFT",  labelKey = "pad_action_slot_prev" },
            { id = "SLOT_NEXT", key = "RIGHT",     pad = "PADDRIGHT", labelKey = "pad_action_slot_next" },
            { id = "RUNE_NEXT", key = "UP",        pad = "PADDUP",    labelKey = "pad_action_rune_next" },
            { id = "RUNE_PREV", key = "DOWN",      pad = "PADDDOWN",  labelKey = "pad_action_rune_prev" },
            { id = "SET",       key = "SPACE",     pad = "PAD1",      labelKey = "pad_action_set" },
            { id = "CLEAR",     key = "BACKSPACE", pad = "PAD2",      labelKey = "pad_action_clear" },
            { id = "SUBMIT",    key = "E",         pad = "PAD3",      labelKey = "pad_action_submit" },
            { id = "LOG",       key = "L",         pad = "PAD4",      labelKey = "pad_action_log" },
        },
        send = function(key, down) ArcadiaNexus.TS_Renderer:PadInput(key, down) end,
        focus = {
            exclude = function(f) return f == ArcadiaNexus.TS_Renderer._skipBtn end,
        },
    },
    id        = GAME_ID,
    label     = "Titan's Seal",
    renderer  = "TS_Renderer",
    engine    = "TS_Engine",
    container = "_tsContainer",
    category  = "DENKSPIELE",
    logo      = CFG.media.logo,
    addedIn   = "1.3.0",
    xp        = 10,
})

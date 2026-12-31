-- ============================================================
--  ArcadiaNexus
--  Games/TicTacToe/Renderer.lua
--  Version: 4.0.0  (Wirtshaustisch, docs/GDD/TicTacToe/01_GDD.md)
--
--  Layout-Strategie:
--    - self.frame bleibt der panelgroße Lifecycle-Container
--    - Alle Layout-Elemente sitzen auf einem zentrierten 600x498-Canvas
--    - Tischplatte (560x436) mit eingemalter Brettplatte, darauf Feldmulden und Steine
--    - Seitenstreifen neben dem Brett: links eigener Stein, rechts der Gegner, darunter je zwei Siegel (Serie)
--    - Rahmen 620x514 über allem, Zuganzeige und Remis in seiner Kopfzeile
--    - Controls-Leiste am BOTTOM des Canvas
--    - Logo via UI.CreateGameLogo (IDLE-Zustand)
--
--  Spielstart:
--    Auswahl über Dropdowns (Grid-Größe + Schwierigkeit),
--    dann explizit über Start-Button. Kein Auto-Start mehr.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.TTT_Renderer = {}
local R = ArcadiaNexus.TTT_Renderer

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\TicTacToe\\assets\\"

local function CreateCellPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "TicTacToe.Cells",
        create = function(poolParent)
            poolParentRef = poolParent
            local btn = CreateFrame("Button", nil, poolParent)
            local cell = btn:CreateTexture(nil, "BACKGROUND")
            cell:SetTexture(ASSET .. "ttt_cell", "CLAMP", "CLAMP", "TRILINEAR")
            cell:SetAllPoints(btn)
            -- Schein in der Mulde (letzter Zug, Gewinnreihe), deckungsgleich mit ttt_cell
            local tint = btn:CreateTexture(nil, "BORDER")
            tint:SetTexture(ASSET .. "ttt_fx_glow", "CLAMP", "CLAMP", "TRILINEAR")
            tint:SetAllPoints(btn)
            tint:Hide()
            btn.tint = tint
            local dust = btn:CreateTexture(nil, "BORDER", nil, 1)
            dust:SetTexture(ASSET .. "ttt_fx_dust", "CLAMP", "CLAMP", "TRILINEAR")
            dust:SetPoint("CENTER")
            dust:Hide()
            btn.dust = dust
            local stone = btn:CreateTexture(nil, "ARTWORK")
            stone:SetPoint("CENTER")
            stone:Hide()
            btn.stone = stone
            return btn
        end,
        onRelease = function(btn)
            ArcadiaNexus.GameLoop.StopAnimation(btn)
            btn:Hide()
            btn:ClearAllPoints()
            btn:Enable()
            btn:SetScript("OnClick", nil)
            btn:SetScript("OnEnter", nil)
            btn:SetScript("OnLeave", nil)
            btn._gridX = nil
            btn._gridY = nil
            btn._hovering = nil
            btn.tint:Hide()
            btn.dust:Hide()
            btn.stone:Hide()
            btn.stone:SetAlpha(1)
            if poolParentRef then btn:SetParent(poolParentRef) end
        end,
    })
end

-- ============================================================
-- CFG – alle Layout-Konstanten zentral (Upvalue-Limit: max 60)
-- ============================================================
local CFG = {
    board_size   = 420,          -- Brettplatte im Tischbild: x 70-490, y 8-428
    field_ofs_x  = 0,
    field_ofs_y  = -5,
    table_w      = 560,
    table_h      = 436,
    stone_fill   = 0.86,         -- Anteil des Steins am Feld
    drop_time    = 0.18,
    drop_scale   = 1.30,
    dust_time    = 0.35,
    win_step     = 0.12,         -- Abstand, in dem die Steine der Gewinnreihe aufleuchten
    beam_h       = 30,
    frame_w      = 620,          -- Rahmen um das ganze Fenster, Öffnung = Tisch
    frame_h      = 514,
    -- Seitenstreifen, Lage im Tisch
    side_you_x   = 32,
    side_foe_x   = 528,
    side_y       = 170,
    seal_y       = 225,
    seal_dx      = 16,
    seal_size    = 30,
    own_size     = 56,
    foe_size     = 60,
    logo_w       = 300,
    logo_h       = 300,
    logo_ofs_x   = 0,
    logo_ofs_y   = 0,
    hud_y        = 235,          -- Mitte der Kopfzeile des Rahmens
    hud_draws_x  = 240,
    dd_w         = 110,
    btn_w        = 144,
    btn_h        = 32,
    mp_result_delay = 0.35,      -- s: Im Mehrspieler kommt das Ergebnis mit dem letzten Stein, sein Klang erst danach
    ghost_alpha  = 0.38,
    tint_last    = { 1, 0.75, 0.25, 0.80 },
    tint_win     = { 1, 0.82, 0.35, 1 },
    tint_loss    = { 1, 0.22, 0.15, 1 },
    beam_win     = { 1, 0.85, 0.40 },
    beam_loss    = { 1, 0.30, 0.20 },
    dust_color   = { 0.85, 0.72, 0.55 },
}

local LOGO = ASSET .. "ttt_logo"
local FOE = { easy = "ttt_foe_kobold", normal = "ttt_foe_goblin", hard = "ttt_foe_mage" }

-- ============================================================
-- SOUNDS
-- ============================================================

-- Alles aus dem gemeinsamen Satz; Namen wie die Ergebnisse der Partie.
local sounds = ArcadiaNexus.UI.Sounds.New({
    settings = function() return ArcadiaNexus.TicTacToeSettings end,
    cues = {
        PLACE = { shared = "place", switch = "soundOnPlace" },
        WIN   = { shared = "win",   switch = "soundOnWin" },
        DRAW  = { shared = "draw",  switch = "soundOnDraw" },
        LOSS  = { shared = "lose",  switch = "soundOnLoss" },
    },
})
-- Wartender Ergebnisklang; Verlassen, Lobby und neue Partie brechen ihn ab.
local soundGuard = ArcadiaNexus.TimerGuard.New()

-- ============================================================
-- STATE
-- ============================================================
R.frame         = nil
R._canvas       = nil
R._fieldFrame   = nil
R._tableFrame   = nil
R._logoTex      = nil
R.state         = "IDLE"

-- Spielfeld-Daten
R.buttons         = {}
R.boardSize       = 3
R.boardPixelSize  = 0
R.boardStartX     = 0
R.boardStartY     = 0
R._winFrame       = nil
R._beam           = nil
R._winKey         = nil
R._lit            = {}
R.lastResult      = nil

-- Controls
R._startBtn       = nil
R._hudFS          = nil
R._drawsFS        = nil
R._side           = nil

-- Dropdown-State (persistiert zwischen Runden)
R._lastGridSize   = 3
R._lastWinLength  = 3
R._lastDifficulty = "easy"
R._lastStarter    = "you"

-- ============================================================
-- STEINE
-- ============================================================
local function ApplySymbol(btn, symbol, alpha)
    local stone = btn.stone
    if not symbol then
        stone:Hide()
        return
    end
    stone:SetTexture(symbol.path, "CLAMP", "CLAMP", "TRILINEAR")
    stone:SetTexCoord(symbol.left or 0, symbol.right or 1, symbol.top or 0, symbol.bottom or 1)
    stone:SetAlpha(alpha or 1)
    stone:Show()
end

local function ResolveSymbols(board)
    return ArcadiaNexus.TicTacToeSymbolResolver:Resolve(board and board.localSeat)
end

local function SetTint(btn, color)
    if color then
        btn.tint:SetVertexColor(color[1], color[2], color[3], color[4])
        btn.tint:Show()
    else
        btn.tint:Hide()
    end
end

local function CellCanPlay(board, x, y)
    local E = ArcadiaNexus.TTT_Engine
    if not board or board.gameOver then return false end
    if not E then return false end
    if board.cells[y] and board.cells[y][x] ~= 0 then return false end
    local mp = E.mode and E.mode ~= "hotseat"
    local myTurn = (board.turn or 1) == (board.localSeat or 1)
    local thinking = (not mp) and E._busy
    return myTurn and not thinking
end

local function HoverSymbol(board)
    local symbols = ResolveSymbols(board)
    local seat = board and board.localSeat or 1
    if seat == 2 then
        return symbols.player2
    end
    return symbols.player1
end

--- Der Stein fällt aufs Brett (drop_scale auf normale Größe, am Ende schneller), danach staubt es kurz.
--- Solange liegt das Feld über seinen Nachbarn, damit Stein und Staub nicht abgeschnitten werden.
local function PlayDrop(btn)
    local stone, dust, size, elapsed = btn.stone, btn.dust, btn._stoneSize, 0
    local level = btn:GetParent():GetFrameLevel() + 1
    local c = CFG.dust_color
    dust:Hide()
    btn:SetFrameLevel(level + 3)
    stone:SetSize(size * CFG.drop_scale, size * CFG.drop_scale)
    ArcadiaNexus.GameLoop.Animate(btn, function(dt)
        elapsed = elapsed + dt
        local p = math.min(1, elapsed / CFG.drop_time)
        local s = size * (CFG.drop_scale - (CFG.drop_scale - 1) * p * p)
        stone:SetSize(s, s)
        if p < 1 then return true end
        local q = math.min(1, (elapsed - CFG.drop_time) / CFG.dust_time)
        local d = size * (1.05 + 0.60 * q)
        dust:SetSize(d, d)
        dust:SetVertexColor(c[1], c[2], c[3], 0.85 * (1 - q))
        dust:SetShown(q < 1)
        if q >= 1 then btn:SetFrameLevel(level) end
        return q < 1
    end)
end

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    self:_CreateFieldFrame()
    self:_CreateLogo()
    self:_CreateSides()
    self:_CreateHUD()
    self:_CreateControls()
    self:EnterIdleState()

    local Engine = ArcadiaNexus.Engine

    Engine:On("TTT_GAME_STARTED", function(board)
        R.state = "PLAYING"
        R:OnGameStarted(board)
    end)

    Engine:On("TTT_BOARD_UPDATED", function()
        R:UpdateBoard()
    end)

    Engine:On("TTT_GAME_OVER", function(result)
        R:ShowGameOver(result)
    end)

    Engine:On("TTT_WIN_LINE", function(line)
        R:HighlightWinningLine(line)
    end)

    Engine:On("TTT_GAME_STOPPED", function()
        R:EnterIdleState()
    end)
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
        outerName = "ArcadiaNexus_TTT_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    ArcadiaNexus._tttContainer = f

    f:SetScript("OnHide", function()
        if ArcadiaNexus.MatchShell and ArcadiaNexus.MatchShell._reparenting then
            return
        end
        soundGuard:Cancel()
        ArcadiaNexus.GameSession:HandleRendererHide("TICTACTOE", ArcadiaNexus.TTT_Engine, function(E)
            if E.mode ~= "hotseat" and (E.state == "PLAYING" or E.state == "LOBBY" or E.state == "FINISHED") then
                E:HideView()
            elseif E.state ~= "IDLE" or E.activeGame then
                E:StopGame()
            end
        end)
    end)
end

function R:_CreateFieldFrame()
    if self._fieldFrame then return end
    local canvas = self._canvas

    local tableFrame = CreateFrame("Frame", nil, canvas)
    tableFrame:SetSize(CFG.table_w, CFG.table_h)
    tableFrame:SetPoint("CENTER", canvas, "CENTER", CFG.field_ofs_x, CFG.field_ofs_y)
    local tex = tableFrame:CreateTexture(nil, "BACKGROUND")
    tex:SetTexture(ASSET .. "ttt_table", "CLAMP", "CLAMP", "TRILINEAR")   -- quadratische Datei, hier auf 560x436 gezogen
    tex:SetAllPoints(tableFrame)
    self._tableFrame = tableFrame

    local ff = CreateFrame("Frame", nil, canvas)
    ff:SetSize(CFG.board_size, CFG.board_size)
    ff:SetPoint("CENTER", tableFrame, "CENTER", 0, 0)
    ff:SetFrameLevel(tableFrame:GetFrameLevel() + 1)
    self._fieldFrame = ff

    -- Rahmen über dem Tisch, die Anzeigen liegen in seiner Kopfzeile
    local border = CreateFrame("Frame", nil, canvas)
    border:SetSize(CFG.frame_w, CFG.frame_h)
    border:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    border:SetFrameLevel(tableFrame:GetFrameLevel() + 15)
    local borderTex = border:CreateTexture(nil, "ARTWORK")
    borderTex:SetTexture(ASSET .. "ttt_frame", "CLAMP", "CLAMP", "TRILINEAR")
    borderTex:SetAllPoints(border)
    self._borderFrame = border
end

function R:_CreateLogo()
    local UI = ArcadiaNexus.UI
    self._logoTex = UI.CreateGameLogo(
        self._fieldFrame,
        LOGO,
        { w = CFG.logo_w, h = CFG.logo_h, x = CFG.logo_ofs_x, y = CFG.logo_ofs_y }
    )
end

-- ============================================================
-- SEITENSTREIFEN (eigener Stein, Gegner, Siegel der Serie)
-- ============================================================
function R:_CreateSides()
    if self._side then return end
    local side = CreateFrame("Frame", nil, self._canvas)
    side:SetAllPoints(self._tableFrame)
    side:SetFrameLevel(self._tableFrame:GetFrameLevel() + 1)
    self._side = side

    local function Image(size, x, y)
        local tex = side:CreateTexture(nil, "ARTWORK")
        tex:SetSize(size, size)
        tex:SetPoint("CENTER", side, "TOPLEFT", x, -y)
        return tex
    end
    self._ownStone = Image(CFG.own_size, CFG.side_you_x, CFG.side_y)
    self._foe = Image(CFG.foe_size, CFG.side_foe_x, CFG.side_y)
    self._seals = { you = {}, opp = {} }
    for who, x in pairs({ you = CFG.side_you_x, opp = CFG.side_foe_x }) do
        for i = 1, 2 do
            self._seals[who][i] = Image(CFG.seal_size, x + (i * 2 - 3) * CFG.seal_dx, CFG.seal_y)
        end
    end
    self._foeAnim = CreateFrame("Frame", nil, side)
end

--- Neu gewonnenes Siegel: kurz groß, dann auf normale Größe.
function R:_PopSeal(tex)
    local elapsed = 0
    ArcadiaNexus.GameLoop.Animate(self._side, function(dt)
        elapsed = elapsed + dt
        local p = math.min(1, elapsed / 0.3)
        local s = CFG.seal_size * (1.9 - 0.9 * p)
        tex:SetSize(s, s)
        return p < 1
    end)
end

--- Im Spiel gegen die KI sitzt rechts die Figur der Schwierigkeit, im Mehrspieler liegt dort der Stein des Gegners.
function R:_RefreshSides(board)
    local E = ArcadiaNexus.TTT_Engine
    local mp = E.mode ~= "hotseat"
    local symbols = ResolveSymbols(board)
    local second = board and board.localSeat == 2
    local own, other = symbols.player1, symbols.player2
    if second then own, other = other, own end
    self._ownStone:SetTexture(own.path, "CLAMP", "CLAMP", "TRILINEAR")
    local size = mp and CFG.own_size or CFG.foe_size
    self._foe:SetSize(size, size)
    if mp then
        self._foe:SetTexture(other.path, "CLAMP", "CLAMP", "TRILINEAR")
    else
        local diff = E.activeConfig and E.activeConfig.aiDifficulty or self._lastDifficulty
        self._foe:SetTexture(ASSET .. (FOE[diff] or FOE.normal), "CLAMP", "CLAMP", "TRILINEAR")
    end

    local series = E:GetSeries()
    for who, seals in pairs(self._seals) do
        local won = E.activeGame and series[who] or 0
        for i, tex in ipairs(seals) do
            local full = won >= i
            tex:SetShown(not mp)
            tex:SetTexture(ASSET .. (full and "ttt_seal_won" or "ttt_seal_empty"), "CLAMP", "CLAMP", "TRILINEAR")
            if full and tex._full == false and not mp then self:_PopSeal(tex) end
            tex._full = full
        end
    end
end

--- Der Gegner wippt, solange die KI überlegt.
function R:_SetThinking(on)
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

-- ============================================================
-- HUD (Zug-Anzeige und Remis in der Kopfzeile des Rahmens)
-- ============================================================
function R:_CreateHUD()
    if self._hudFS then return end
    local border = self._borderFrame
    local turn = border:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    turn:SetPoint("CENTER", self._canvas, "CENTER", 0, CFG.hud_y)
    self._hudFS = turn
    local draws = border:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    draws:SetPoint("RIGHT", self._canvas, "CENTER", CFG.hud_draws_x, CFG.hud_y)
    self._drawsFS = draws
end

function R:_ClearHud()
    self._hudFS:SetText("")
    self._drawsFS:SetText("")
    self:_SetThinking(false)
end

local RESULT_TEXT = { WIN = "lbl_win", LOSS = "lbl_loss", DRAW = "lbl_draw" }

function R:_RefreshTurnHud(board)
    local L = ArcadiaNexus.GetLocaleTable("TICTACTOE")
    local E = ArcadiaNexus.TTT_Engine
    if not board then
        self:_ClearHud()
        return
    end
    self:_RefreshSides(board)
    local mp = E.mode ~= "hotseat"
    self._drawsFS:SetText(mp and "" or string.format(L.hud_draws, E:GetSeries().draws or 0))
    local myTurn = board.turn == (board.localSeat or 1)
    local thinking = false
    if board.gameOver then
        self._hudFS:SetText(L[RESULT_TEXT[board.result]] or "")
    elseif myTurn and (mp or not E._busy) then
        self._hudFS:SetText(L["lbl_your_turn"])
    elseif mp then
        self._hudFS:SetText(L["lbl_opp_turn"])
    else
        self._hudFS:SetText(L["lbl_ai_turn"])
        thinking = true
    end
    self:_SetThinking(thinking)
end

-- ============================================================
-- CONTROLS (Größe, Gewinnlänge, Start, Schwierigkeit, Starter)
-- ============================================================
local function ClearOpts(opts)
    for i = #opts, 1, -1 do
        opts[i] = nil
    end
end

-- Name folgt der Match-Konvention (lokales KI-Spiel). Kein 2P-Hotseat.
function R:_HotseatConfig(extra)
    local Logic = ArcadiaNexus.TicTacToeLogic
    local gs = self._lastGridSize or 3
    local wl = gs
    if Logic and Logic.ClampWinLength then
        wl = Logic.ClampWinLength(gs, self._lastWinLength or gs)
    end
    local cfg = {
        boardSize    = gs,
        winLength    = wl,
        aiDifficulty = self._lastDifficulty or "easy",
        firstPlayer  = self._lastStarter or "you",
        mode         = "hotseat",
    }
    if extra then
        for k, v in pairs(extra) do
            cfg[k] = v
        end
    end
    return cfg
end

function R:_SyncWinLengthOptions()
    local L = ArcadiaNexus.GetLocaleTable("TICTACTOE")
    local Logic = ArcadiaNexus.TicTacToeLogic
    local size = self._lastGridSize or 3
    local opts = self._winOpts
    if not opts then
        opts = {}
        self._winOpts = opts
    end
    ClearOpts(opts)
    for n = 3, size do
        opts[#opts + 1] = {
            key = tostring(n),
            label = L["win_" .. n] or tostring(n),
            tooltip = L["tip_win_" .. n] or "",
        }
    end
    if Logic and Logic.ClampWinLength then
        self._lastWinLength = Logic.ClampWinLength(size, self._lastWinLength or size)
    elseif (self._lastWinLength or 3) > size then
        self._lastWinLength = size
    end
    if self._ddWin and self._ddWin.RefreshDisplay then
        self._ddWin:RefreshDisplay()
    end
    if self._ddWin and self._ddWin.SetEnabled then
        self._ddWin:SetEnabled(size > 3 and not ArcadiaNexus.TTT_Engine.activeConfig)
    end
end

function R:_SetSetupVisible(visible)
    local frames = self._setupFrames
    if not frames then return end
    for i = 1, #frames do
        local f = frames[i]
        if f then
            if visible then f:Show() else f:Hide() end
        end
    end
end

function R:_CreateControls()
    local L  = ArcadiaNexus.GetLocaleTable("TICTACTOE")
    local UI = ArcadiaNexus.UI

    local bar = UI.CreateGameControlsBar(self.frame, "wide5")
    local cf = bar.frame
    self._controlsFrame = cf

    local function DdAnchor(seg)
        local anchor = CreateFrame("Frame", nil, cf)
        anchor:SetSize(CFG.dd_w, CFG.btn_h)
        anchor:SetPoint("CENTER", cf, "CENTER", bar.segX[seg], bar.y.dropdownOfs)
        return anchor
    end

    local ddGridAnchor = DdAnchor(1)
    self._ddGrid=UI.CreateSimpleDropdown(
        ddGridAnchor,
        0, 0,
        CFG.dd_w,
        "",
        {
            { key = "3", label = L["size_3x3"] or "3 x 3", tooltip = L["tip_size_3"] },
            { key = "4", label = L["size_4x4"] or "4 x 4", tooltip = L["tip_size_4"] },
            { key = "5", label = L["size_5x5"] or "5 x 5", tooltip = L["tip_size_5"] },
        },
        function()
            return tostring(R._lastGridSize or 3)
        end,
        function(key)
            if ArcadiaNexus.TTT_Engine.activeConfig then return end
            R._lastGridSize = tonumber(key) or 3
            R:_SyncWinLengthOptions()
        end,
        { title = L["tip_size_title"] or L["lbl_board_size"], text = L["tip_size"] }
    )

    local ddWinAnchor = DdAnchor(2)
    self._winOpts = {
        { key = "3", label = L["win_3"] or "3", tooltip = L["tip_win_3"] },
    }
    self._ddWin = UI.CreateSimpleDropdown(
        ddWinAnchor,
        0, 0,
        CFG.dd_w,
        "",
        self._winOpts,
        function()
            return tostring(R._lastWinLength or 3)
        end,
        function(key)
            if ArcadiaNexus.TTT_Engine.activeConfig then return end
            R._lastWinLength = tonumber(key) or 3
        end,
        { title = L["tip_win_title"] or L["lbl_win_length"], text = L["tip_win"] }
    )
    self:_SyncWinLengthOptions()

    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"], CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.TTT_Engine
        if not E then return end
        if E.mode=="hotseat" and E.activeGame then
            R:RequestExit()
            return
        end
        if R.state == "PLAYING" and E.mode and E.mode ~= "hotseat" then
            local Shell = ArcadiaNexus.MatchShell
            if Shell and Shell.ShowEndRoundConfirm then
                Shell.ShowEndRoundConfirm(function()
                    ArcadiaNexus.UI.HideResultDialog(R._fieldFrame)
                    E:StopGame()
                end, R._fieldFrame)
                return
            end
        end
        if R.state == "PLAYING" or R.state == "LOBBY" or R.state == "FINISHED" or R.state == "GAMEOVER" then
            E:StopGame()
        else
            E:StartGame(R:_HotseatConfig())
        end
    end)
    self._startBtn = startBtn

    local ddDiffAnchor = DdAnchor(4)
    self._ddDiff=UI.CreateSimpleDropdown(
        ddDiffAnchor,
        0, 0,
        CFG.dd_w,
        "",
        {
            { key = "easy",   label = L["diff_easy"]   or "Einfach", tooltip = L["tip_diff_easy"] },
            { key = "normal", label = L["diff_normal"] or "Normal",  tooltip = L["tip_diff_normal"] },
            { key = "hard",   label = L["diff_hard"]   or "Schwer",  tooltip = L["tip_diff_hard"] },
        },
        function()
            return R._lastDifficulty or "easy"
        end,
        function(key)
            if ArcadiaNexus.TTT_Engine.activeConfig then return end
            R._lastDifficulty = key
            R:_RefreshSides()
        end,
        { title = L["tip_diff_title"] or L["lbl_difficulty"], text = L["tip_diff"] }
    )

    local ddStarterAnchor = DdAnchor(5)
    self._ddStarter=UI.CreateSimpleDropdown(
        ddStarterAnchor,
        0, 0,
        CFG.dd_w,
        "",
        {
            { key = "you",    label = L["start_you"]    or "Du zuerst", tooltip = L["tip_start_you"] },
            { key = "ai",     label = L["start_ai"]     or "KI zuerst", tooltip = L["tip_start_ai"] },
            { key = "random", label = L["start_random"] or "Zufall",    tooltip = L["tip_start_random"] },
        },
        function()
            return R._lastStarter or "you"
        end,
        function(key)
            if ArcadiaNexus.TTT_Engine.activeConfig then return end
            R._lastStarter = key
        end,
        { title = L["tip_start_title"], text = L["tip_start"] }
    )

    self._setupFrames = { ddGridAnchor, ddWinAnchor, ddDiffAnchor, ddStarterAnchor }
end

function R:RefreshConfiguration()
    local cfg=ArcadiaNexus.TTT_Engine.activeConfig
    if cfg then
        self._lastGridSize,self._lastWinLength=cfg.boardSize,cfg.winLength
        self._lastDifficulty,self._lastStarter=cfg.aiDifficulty,cfg.firstPlayer
    end
    for _,dd in ipairs({self._ddGrid,self._ddWin,self._ddDiff,self._ddStarter}) do
        dd:SetEnabled(not cfg); dd:RefreshDisplay()
    end
    self:_SyncWinLengthOptions()
end

function R:RequestExit()
    local E,UI=ArcadiaNexus.TTT_Engine,ArcadiaNexus.UI
    if E.mode~="hotseat" then
        local Shell=ArcadiaNexus.MatchShell
        if Shell and Shell.ShowEndRoundConfirm then Shell.ShowEndRoundConfirm(function() E:StopGame() end,self._fieldFrame)
        else E:StopGame() end
        return
    end
    if not E.activeGame or E:IsSeriesOver() then E:StopGame(); return end
    local game,sid=E.activeGame,E._sessionId
    local L=ArcadiaNexus.GetLocaleTable("TICTACTOE")
    local GR=ArcadiaNexus.GameRegistry
    if GR and GR.SetConfirmParent then GR.SetConfirmParent("TICTACTOE",sid,self._fieldFrame) end
    local owner={gameId="TICTACTOE",sessionId=sid,identity=game}
    UI.ShowChoicePopup({parent=self._fieldFrame,owner=owner,title=L.confirm_exit,body=L.confirm_exit_body,buttons={
        {label=L.btn_exit,onClick=function()
            local current=UI.ChoicePopupOwner and UI.ChoicePopupOwner(R._fieldFrame)
            if current and (current.sessionId~=sid or current.identity~=game) then return end
            UI.HideChoicePopup(R._fieldFrame)
            if E.activeGame==game and E._sessionId==sid and GR and GR.AcceptClose then GR.AcceptClose("TICTACTOE",sid,game) end
        end},
        {label=L.btn_cancel,onClick=function()
            local current=UI.ChoicePopupOwner and UI.ChoicePopupOwner(R._fieldFrame)
            if current and (current.sessionId~=sid or current.identity~=game) then return end
            UI.HideChoicePopup(R._fieldFrame)
            if GR and GR.DeclineClose then GR.DeclineClose("TICTACTOE",sid) end
            if E.activeGame==game and E._sessionId==sid and E.state=="RESULT" then R:ShowGameOver(game.result) end
        end},
    }})
end

--- Die eigene Rückfrage „Spiel beenden?“ gilt der laufenden Runde. Beendet die KI die Runde, solange sie offen ist,
--- schließt sie sich und zählt als „Abbrechen“ (N-080). Rückfragen der Navigation bleiben.
function R:_DropExitConfirm()
    local UI,GR=ArcadiaNexus.UI,ArcadiaNexus.GameRegistry
    local owner=UI.ChoicePopupOwner and UI.ChoicePopupOwner(self._fieldFrame)
    if not owner or ArcadiaNexus.TTT_Engine.mode~="hotseat" or owner.gameId~="TICTACTOE" or owner.kind=="navigation" then return end
    UI.HideChoicePopup(self._fieldFrame)
    if GR and GR.DeclineClose then GR.DeclineClose("TICTACTOE",owner.sessionId) end
end

function R:ShowResultPending()
    self:_DropExitConfirm()
    local E,UI=ArcadiaNexus.TTT_Engine,ArcadiaNexus.UI
    local game,sid=E.activeGame,E._sessionId
    local L=ArcadiaNexus.GetLocaleTable("TICTACTOE")
    UI.ShowResultDialog({parent=self._fieldFrame,title=L.result_pending,hideHighscore=true,buttons={
        {label=L.btn_retry,onClick=function() if E.activeGame==game and E._sessionId==sid then E:RetryResult() end end},
    }})
end

function R:_EnsureCellPool()
    if not self._cellPool then
        self._cellPool = CreateCellPool()
    end
end

function R:_ClearBoardCells()
    self:_EnsureCellPool()
    self._cellPool:ReleaseAll()
    self.buttons = {}
end

-- ============================================================
-- IDLE STATE
-- ============================================================
function R:EnterIdleState()
    soundGuard:Cancel()
    self.state = "IDLE"
    self:RefreshConfiguration()
    ArcadiaNexus.UI.HideChoicePopup(self._fieldFrame)

    self:_ClearBoardCells()

    self:ClearWinningLine()

    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self:_ClearHud()
    self._side:Show()
    self:_RefreshSides()
    self._seenMoveKey = nil
    if self._logoTex     then self._logoTex:Show()     end

    self:_SetSetupVisible(true)
    if self._startBtn then
        self._startBtn:SetLabel(ArcadiaNexus.GetLocaleTable("TICTACTOE")["btn_start"])
        self._startBtn:Show()
    end
end

function R:Render()
    local E = ArcadiaNexus.TTT_Engine
    if not E or E.mode == "hotseat" then return end
    local v = E:GetView()
    if not v then return end
    if v.state == "IDLE" or v.state == "ABORTED" then
        self:EnterIdleState()
        return
    end
    local loc = ArcadiaNexus.GetLocaleTable("TICTACTOE")
    self:_SetSetupVisible(false)
    if self._startBtn then
        self._startBtn:SetLabel(loc["btn_exit"] or "Beenden")
        self._startBtn:Show()
    end
    if v.state == "LOBBY" then
        soundGuard:Cancel()
        self.state = "LOBBY"
        self:_ClearBoardCells()
        self:ClearWinningLine()
        ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
        self:_ClearHud()
        self._side:Hide()
        if self._logoTex then self._logoTex:Show() end
        return
    end
    if v.state == "PLAYING" or v.state == "FINISHED" then
        local board = E:GetBoardState()
        if not board then return end
        if self.state ~= "PLAYING" and self.state ~= "GAMEOVER" and self.state ~= "FINISHED" then
            self.state = "PLAYING"
            self:OnGameStarted(board)
        else
            self:UpdateBoard()
        end
        self:_RefreshTurnHud(board)
        if board.gameOver and board.winningLine then
            self.lastResult = board.result
            self:HighlightWinningLine(board.winningLine)
        end
        if v.state == "FINISHED" then
            self.state = "FINISHED"
        end
    end
end

-- ============================================================
-- EVENT-HANDLER: Spiel gestartet
-- ============================================================
function R:OnGameStarted(board)
    soundGuard:Cancel()
    self:RefreshConfiguration()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self._side:Show()
    if self._logoTex then self._logoTex:Hide() end

    if self._startBtn then
        self._startBtn:SetLabel(ArcadiaNexus.GetLocaleTable("TICTACTOE")["btn_exit"])
    end

    self._seenMoveKey = nil
    self:RenderBoard(board)
    self:_RefreshTurnHud(board)
end

-- ============================================================
-- BOARD RENDERN
-- ============================================================
function R:ClearWinningLine()
    self._winKey = nil
    self._lit = {}
    if self._winFrame then
        ArcadiaNexus.GameLoop.StopAnimation(self._winFrame)
        self._beam:Hide()
    end
end

function R:RenderBoard(board)
    self:ClearWinningLine()

    self.boardSize = board.size
    self:_ClearBoardCells()

    local cellSize = CFG.board_size / self.boardSize
    self.boardPixelSize = CFG.board_size
    self:_EnsureCellPool()

    for y = 1, self.boardSize do
        for x = 1, self.boardSize do
            local btn = self._cellPool:Acquire({})
            btn:SetParent(self._fieldFrame)
            btn:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 1)
            btn:SetSize(cellSize, cellSize)
            btn:SetPoint("TOPLEFT", self._fieldFrame, "TOPLEFT", (x - 1) * cellSize, -(y - 1) * cellSize)
            btn._stoneSize = cellSize * CFG.stone_fill
            btn.stone:SetSize(btn._stoneSize, btn._stoneSize)
            btn._gridX = x
            btn._gridY = y
            btn:SetScript("OnClick", function()
                ArcadiaNexus.TTT_Engine:HandlePlayerMove(btn._gridX, btn._gridY)
            end)
            btn:SetScript("OnEnter", function(self)
                local E = ArcadiaNexus.TTT_Engine
                local board = E and E.GetBoardState and E:GetBoardState()
                if not CellCanPlay(board, self._gridX, self._gridY) then return end
                self._hovering = true
                ApplySymbol(self, HoverSymbol(board), CFG.ghost_alpha)
            end)
            btn:SetScript("OnLeave", function(self)
                self._hovering = nil
                local E = ArcadiaNexus.TTT_Engine
                local board = E and E.GetBoardState and E:GetBoardState()
                if board and board.cells[self._gridY] and board.cells[self._gridY][self._gridX] == 0 then
                    ApplySymbol(self, nil)
                end
            end)

            btn:Enable()
            btn:Show()

            table.insert(self.buttons, btn)
        end
    end

    self:UpdateBoard()
end

-- ============================================================
-- BOARD AKTUALISIEREN
-- ============================================================
function R:UpdateBoard()
    local E = ArcadiaNexus.TTT_Engine
    local board = E and E.GetBoardState and E:GetBoardState()
    if not board then return end

    local symbols = ResolveSymbols(board)

    local mp = E.mode and E.mode ~= "hotseat"
    local myTurn = (board.turn or 1) == (board.localSeat or 1)
    local thinking = (not mp) and E._busy
    local lm = board.lastMove
    local lastKey = nil
    if lm and lm.x and lm.y then
        lastKey = tostring(lm.x) .. ":" .. tostring(lm.y) .. ":" .. tostring(board.moveCount or 0)
    end
    local popCell = nil
    if lastKey and lastKey ~= self._seenMoveKey then
        self._seenMoveKey = lastKey
        popCell = lastKey
        sounds:Play("PLACE")
    end

    local winSet = {}
    if board.gameOver and board.winningLine then
        for i = 1, #board.winningLine do
            local p = board.winningLine[i]
            if p and p.x and p.y then
                winSet[p.x .. ":" .. p.y] = true
            end
        end
    end
    local winTint = board.result == "LOSS" and CFG.tint_loss or CFG.tint_win

    local index = 1
    for y = 1, board.size do
        for x = 1, board.size do
            local value = board.cells[y][x]
            local btn   = self.buttons[index]
            if btn then
                if value == 1 then
                    ApplySymbol(btn, symbols.player1)
                elseif value == 2 then
                    ApplySymbol(btn, symbols.player2)
                elseif btn._hovering and CellCanPlay(board, x, y) then
                    ApplySymbol(btn, HoverSymbol(board), CFG.ghost_alpha)
                else
                    ApplySymbol(btn, nil)
                end
                local key = x .. ":" .. y
                local isWin = winSet[key]
                local isLast = lm and lm.x == x and lm.y == y
                if isWin and self._lit[key] then
                    SetTint(btn, winTint)
                elseif isLast then
                    SetTint(btn, CFG.tint_last)
                else
                    SetTint(btn, nil)
                end
                if board.gameOver and value ~= 0 and not isWin then btn.stone:SetAlpha(0.55) end
                if popCell and isLast then PlayDrop(btn) end
                local occupied = value ~= 0
                local canPlay = not board.gameOver
                    and not occupied
                    and myTurn
                    and not thinking
                if canPlay then btn:Enable() else btn:Disable() end
            end
            index = index + 1
        end
    end

    if board.gameOver then
        self.lastResult = board.result
        if board.winningLine then
            self:HighlightWinningLine(board.winningLine)
        end
    end
    self:_RefreshTurnHud(board)
end

-- ============================================================
-- GAME OVER
-- ============================================================
function R:ShowGameOver(result)
    self:_DropExitConfirm()
    local L  = ArcadiaNexus.GetLocaleTable("TICTACTOE")
    local UI = ArcadiaNexus.UI
    local E  = ArcadiaNexus.TTT_Engine
    local mp = E and E.mode and E.mode ~= "hotseat"
    local dialogSession,dialogGame=E._sessionId,E.activeGame
    self.state      = "GAMEOVER"
    self.lastResult = result

    for _, btn in ipairs(self.buttons) do btn:Disable() end

    if self._startBtn then
        self._startBtn:SetLabel(L.btn_exit)
    end
    self:_RefreshTurnHud(E:GetBoardState())

    local dialogResult = result
    local titleKeys = {
        WIN  = { "lbl_win" },
        LOSS = { "lbl_loss" },
        DRAW = { "lbl_draw" },
    }
    local lines
    local buttons = mp and {
        {
            label = (ArcadiaNexus.GetLocaleTable("UI") or {}).btn_new_game or L["btn_new_game"],
            onClick = function()
                local Shell = ArcadiaNexus.MatchShell
                if Shell and Shell.Rematch then Shell.Rematch("TICTACTOE") end
            end,
        },
        {
            label = (ArcadiaNexus.GetLocaleTable("UI") or {}).btn_exit or L["btn_exit"],
            onClick = function()
                if E then E:StopGame() end
            end,
        },
    } or nil

    local seriesOver = false
    if not mp and E and E.GetSeries then
        local s = E:GetSeries()
        seriesOver = E:IsSeriesOver()
        if seriesOver then
            local seriesWin = (s.you or 0) > (s.opp or 0)
            dialogResult = seriesWin and "WIN" or "LOSS"
            titleKeys = {
                WIN  = { "result_series_win", "lbl_win" },
                LOSS = { "result_series_loss", "lbl_loss" },
                DRAW = { "result_series_loss", "lbl_draw" },
            }
            lines = {
                L["result_series_bestof"] or "Best of 3",
                string.format("%d : %d", s.you or 0, s.opp or 0),
                string.format(L.hud_series_detail,s.you or 0,s.opp or 0,s.draws or 0),
                L[result=="WIN" and "lbl_win" or result=="LOSS" and "lbl_loss" or "lbl_draw"],
            }
        else
            lines = {
                string.format(L.hud_series_detail,s.you or 0,s.opp or 0,s.draws or 0),
            }
            local UILoc = ArcadiaNexus.GetLocaleTable("UI") or {}
            buttons = {
                {
                    label = L["btn_next_round"] or UILoc.btn_next_round or "Nächste Runde",
                    onClick = function()
                        E:StartGame({seriesContinue=true})
                    end,
                },
                {
                    label = L["btn_exit"] or UILoc.btn_exit or "Beenden",
                    onClick = function()
                        R:RequestExit()
                    end,
                },
            }
        end
    end

    UI.ShowArcadeResult(self._fieldFrame, {
        gameId     = "TICTACTOE",
        difficulty = mp and "normal" or E.activeConfig.aiDifficulty,
        score      = not mp and E.resultData and E.resultData.score or nil,
        xp         = not mp and E.resultData and E.resultData.awardedXP or nil,
        gold       = not mp and E.resultData and E.resultData.awardedGold or nil,
        hideHighscore=true,
        isCurrent=function() return E._sessionId==dialogSession and E.activeGame==dialogGame end,
        result     = dialogResult,
        lines      = lines,
        titleKeys  = titleKeys,
        titleFallbacks = {
            WIN  = "Sieg!",
            LOSS = "Niederlage!",
            DRAW = "Unentschieden!",
        },
        L = L,
        onRetry = function()
            if not E then return end
            if mp then
                local Shell = ArcadiaNexus.MatchShell
                if Shell and Shell.Rematch then Shell.Rematch("TICTACTOE") end
                return
            end
            E:StartGame(seriesOver and R:_HotseatConfig() or {seriesContinue=true})
        end,
        onExit = function()
            if mp then E:StopGame() else R:RequestExit() end
        end,
        buttons = buttons,
    })
    local soundKey=mp and E.match or E._runId
    if self._resultSoundKey~=soundKey then
        self._resultSoundKey=soundKey
        -- Gegen die KI wartet schon der Dialog (RESULT_DELAY der Engine).
        if mp then soundGuard:After(CFG.mp_result_delay,function() sounds:Play(result) end) else sounds:Play(result) end
    end
end

-- ============================================================
-- GEWINNLINIE
-- ============================================================
--- Die Steine der Reihe leuchten nacheinander auf, dann zieht der Lichtstreif hindurch. Mehrfachaufrufe für
--- dieselbe Reihe starten nichts neu.
function R:HighlightWinningLine(line)
    if not line or #line < 2 then return end
    local first, last = line[1], line[#line]
    local key = first.x .. ":" .. first.y .. "-" .. last.x .. ":" .. last.y
    if self._winKey == key then return end
    self:ClearWinningLine()
    self._winKey = key

    local frame, beam = self._winFrame, self._beam
    if not frame then
        frame = CreateFrame("Frame", nil, self._fieldFrame)
        frame:SetAllPoints(self._fieldFrame)
        frame:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 8)
        beam = frame:CreateTexture(nil, "OVERLAY")
        beam:SetTexture(ASSET .. "ttt_fx_beam", "CLAMP", "CLAMP", "TRILINEAR")
        self._winFrame, self._beam = frame, beam
    end

    local board = ArcadiaNexus.TTT_Engine:GetBoardState()
    local result = self.lastResult or (board and board.result)
    if board and board.result then result = board.result end
    local loss = result == "LOSS"
    local tint, color = loss and CFG.tint_loss or CFG.tint_win, loss and CFG.beam_loss or CFG.beam_win

    -- Koordinaten relativ zu _fieldFrame TOPLEFT
    local cellSize = CFG.board_size / self.boardSize
    local dx, dy = (last.x - first.x) * cellSize, (first.y - last.y) * cellSize
    local length = math.sqrt(dx * dx + dy * dy) + cellSize * 0.75
    beam:SetPoint("CENTER", self._fieldFrame, "TOPLEFT",
        ((first.x + last.x) / 2 - 0.5) * cellSize, -((first.y + last.y) / 2 - 0.5) * cellSize)
    beam:SetRotation(math.atan2(dy, dx))
    beam:SetVertexColor(color[1], color[2], color[3], 1)

    local elapsed, lit, beamAt = 0, 0, CFG.drop_time + #line * CFG.win_step
    ArcadiaNexus.GameLoop.Animate(frame, function(dt)
        elapsed = elapsed + dt
        while lit < #line and elapsed >= CFG.drop_time + lit * CFG.win_step do
            lit = lit + 1
            local cell = line[lit]
            self._lit[cell.x .. ":" .. cell.y] = true
            local btn = self.buttons[(cell.y - 1) * self.boardSize + cell.x]
            if btn then SetTint(btn, tint) end
        end
        if elapsed >= beamAt then
            local p = math.min(1, (elapsed - beamAt) / 0.25)
            beam:SetSize(length * (0.3 + 0.7 * p), CFG.beam_h)
            beam:SetAlpha(p * (0.85 + 0.15 * math.cos((elapsed - beamAt) * 4)))
            beam:Show()
        end
        return true
    end)
end

-- ============================================================
-- REGISTRIERUNG (Datei-Ebene)
-- ============================================================
-- [GAMEHUB_REGISTERED]
-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    -- Laufende Serie (Spiele-Tab gegen KI, Match-Konvention hotseat): Nachfrage vor dem Verlassen.
    confirmExit = function(eng)
        return eng.mode == "hotseat" and eng.activeGame ~= nil
            and type(eng.IsSeriesOver) == "function" and not eng:IsSeriesOver()
    end,
}
ArcadiaNexus.RegisterGame({ save = { slots = 0 }, lifecycle = LIFECYCLE,
    id        = "TICTACTOE",
    label     = "Tic Tac Toe",
    renderer  = "TTT_Renderer",
    engine    = "TTT_Engine",
    container = "_tttContainer",
    category  = "GESCHICK",
    matchSeats = 2,
    matchProto = ArcadiaNexus.TicTacToeLogic.GAME_PROTO,
    logo      = LOGO,
    xp        = 8,
})

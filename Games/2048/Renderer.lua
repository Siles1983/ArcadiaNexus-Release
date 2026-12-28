--[[
    ArcadiaNexus
    Games/2048/Renderer.lua
    Braustube der Pandaren (docs/GDD/2048/01_GDD.md, Maße und Farben: 02_CODEX_Auftrag_Stilprobe.md)

    Aufbau von hinten nach vorn: Braustube mit Tresen (tdg_brewery), Mulden, Kacheln (Grund, Schein, Schild, Gefäß, Zahl),
    Effekte, Braumeister, Rahmen, Kopfzeile. Speichermenü und Dialoge liegen darüber.

    Zwei Taktgeber: _animation bewegt die Kacheln eines Zugs und ist nach 0,22 s fertig, so lange sperrt die Engine die
    Eingabe. Schaum und Schein laufen auf _fxFrame und dürfen den nächsten Zug überdauern.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.TDG_Renderer = {}
local Renderer = ArcadiaNexus.TDG_Renderer

local Animate, StopAnimation = ArcadiaNexus.GameLoop.Animate, ArcadiaNexus.GameLoop.StopAnimation
local _dialogGuard = ArcadiaNexus.TimerGuard.New()
local _moodGuard   = ArcadiaNexus.TimerGuard.New()

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x     = 20,
    field_y     = 36,
    field_w     = 560,
    field_h     = 436,
    board_x     = 8,             -- Tresen, ins Bild der Braustube gemalt
    board_y     = 10,
    board       = 416,
    gap         = 6,
    sign_x      = 492,           -- Schilder: Mitte
    sign_w      = 116,
    sign_h      = 40,
    score_y     = 30,
    best_y      = 76,
    top_y       = 130,
    top_h       = 56,
    top_icon    = 46,
    brewer_x    = 494,           -- Braumeister: Mitte und Unterkante des Bilds, so stehen die Füße bei y 324 auf dem Podest
    brewer_y    = 329,
    brewer      = 130,
    breath      = 0.02,
    breath_time = 3.2,
    slide_time  = 0.12,          -- Gleiten, danach settle_time für neue und verschmolzene Gefäße: zusammen die Sperre der Engine
    settle_time = 0.10,
    tilt        = math.rad(6),
    slosh       = math.rad(4),
    hop         = 0.08,          -- Hüpfen nach dem Verschmelzen, Anteil der Kachel
    drop        = 8,
    foam        = 10,            -- höchstens so viele Verschmelzungen je Zug (5 × 5: zwei je Reihe)
    foam_time   = 0.25,
    glow_time   = 0.6,
    lantern_x   = 0.82,          -- Laterne im Bild des Riesenfasses
    lantern_y   = 0.58,
    joy_time    = 1.5,
    shade       = 0.35,
    shade_time  = 0.4,
    win_in      = 1.2,           -- so viel später kommt der Dialog; gebucht ist dann längst
    loss_in     = 1.0,
    head_y      = 235,           -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo        = 300,
    frame_w     = 620,
    frame_h     = 514,
    dd_w        = 120,
    btn_w       = 144,
    btn_h       = 32,
}

-- Lagen in der Kachel je Brettgröße: Gefäß (quadratisch) und Schild ab der Ecke links oben, Schrift bis 4, 5 und 6 Ziffern
local LAYOUT = {
    [3] = { vessel = 96, vx = 17, sw = 96, sh = 34, sx = 17, sy = 92, font = { 26, 26, 22 } },
    [4] = { vessel = 70, vx = 13, sw = 70, sh = 25, sx = 13, sy = 68, font = { 20, 18, 15 } },
    [5] = { vessel = 55, vx = 10, sw = 56, sh = 20, sx = 10, sy = 53, font = { 16, 14, 12 } },
}

local LEGEND = 4096              -- ab hier das goldene Fass, sein Schein wächst mit jeder Stufe

-- Farbe des Kachelgrunds je Stufe, von hellem Bambus bis Rotholz
local TINTS = {
    [2]    = { 0.918, 0.851, 0.659 },
    [4]    = { 0.894, 0.796, 0.573 },
    [8]    = { 0.871, 0.737, 0.494 },
    [16]   = { 0.847, 0.678, 0.424 },
    [32]   = { 0.816, 0.612, 0.361 },
    [64]   = { 0.784, 0.549, 0.314 },
    [128]  = { 0.745, 0.486, 0.275 },
    [256]  = { 0.698, 0.424, 0.243 },
    [512]  = { 0.651, 0.369, 0.220 },
    [1024] = { 0.604, 0.314, 0.196 },
    [2048] = { 0.557, 0.263, 0.176 },
    [4096] = { 0.494, 0.227, 0.204 },
}
local INK = { 0.165, 0.086, 0.047 }

local WHITE = "Interface\\Buttons\\WHITE8X8"
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\2048\\assets\\"
local LOGO  = ASSET .. "tdg_logo"
local FONT  = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local function VesselArt(value) return string.format("tdg_v%04d", math.min(value, LEGEND)) end

local PRELOAD = { "tdg_tile", "tdg_sign", "tdg_slot", "tdg_fx_foam", "tdg_fx_glow", "tdg_brewer_calm", "tdg_brewer_joy", "tdg_brewer_shock" }
for step = 1, 12 do PRELOAD[#PRELOAD + 1] = VesselArt(2 ^ step) end

local function Text() return ArcadiaNexus.GetLocaleTable("2048") end
local function Reduced() return ArcadiaNexus.TDG_Settings:Get("reducedMotion") end

local function SetArt(tex, name) tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

local function CreateTilePool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "2048.Tiles",
        create = function(poolParent)
            poolParentRef = poolParent
            local tf = CreateFrame("Frame", nil, poolParent)
            tf._ground = Art(tf, "BACKGROUND", "tdg_tile")
            tf._ground:SetAllPoints(tf)
            tf._glow = Art(tf, "BORDER", "tdg_fx_glow")
            tf._glow:SetBlendMode("ADD")
            tf._glow:Hide()
            tf._sign = Art(tf, "BORDER", "tdg_sign", 1)
            tf._vessel = Art(tf, "ARTWORK")
            tf._label = tf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            tf._label:SetPoint("CENTER", tf._sign, "CENTER", 0, 0)
            tf._label:SetShadowOffset(0, 0)
            tf._label:SetTextColor(INK[1], INK[2], INK[3], 1)
            return tf
        end,
        onRelease = function(tf)
            tf:Hide()
            tf:SetAlpha(1)
            tf:ClearAllPoints()
            tf._label:SetText("")
            if poolParentRef then tf:SetParent(poolParentRef) end
        end,
    })
end

local function CreateSlotPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "2048.Slots",
        create = function(poolParent)
            poolParentRef = poolParent
            local f = CreateFrame("Frame", nil, poolParent)
            Art(f, "BACKGROUND", "tdg_slot"):SetAllPoints(f)
            return f
        end,
        onRelease = function(f)
            f:Hide()
            f:ClearAllPoints()
            if poolParentRef then f:SetParent(poolParentRef) end
        end,
    })
end

-- ============================================================
-- STATE
-- ============================================================

Renderer.frame          = nil
Renderer._canvas        = nil
Renderer._controlsFrame = nil
Renderer._fieldFrame    = nil
Renderer._board         = nil
Renderer._borderFrame   = nil
Renderer._logoTex       = nil
Renderer.keyFrame       = nil
Renderer.state          = "IDLE"
Renderer.selectedSize   = 4
Renderer.boardSize      = 4
Renderer.cellPx         = 0
Renderer.tiles          = {}
Renderer.emptySlots     = {}
Renderer._highest       = 0      -- höchstes gezeigtes Gefäß; gefeiert wird nur ein Anstieg während eines Zugs
Renderer._fx            = {}     -- laufende Effekte
Renderer._startBtn      = nil
Renderer._exitBtn       = nil
Renderer._animation     = ArcadiaNexus.GameLoop.Create(nil)

-- ============================================================
-- INIT
-- ============================================================

function Renderer:Init()
    local S = ArcadiaNexus.TDG_Settings
    self.selectedSize = S:Get("boardSize")
    if not ArcadiaNexus.TDG_Logic:GetDifficulty(self.selectedSize) then self.selectedSize = 4 end
    self:_CreateMainFrame()
    self:_CreateFieldFrame()
    self:_CreateBorderFrame()
    self:_CreateSigns()
    self:_CreateBrewer()
    self:_CreateControls()
    self:_CreateKeyFrame()
    self:EnterIdleState()
    local Bus = ArcadiaNexus.Engine
    Bus:On("TDG_GAME_STARTED", function(state)
        Renderer.state = "PLAYING"
        Renderer:_ShowGame(state)
        Renderer.keyFrame:EnableKeyboard(true)
    end)
    Bus:On("TDG_BOARD_UPDATED", function(state)
        Renderer:AnimateBoard(state)
        Renderer:UpdateScore(state)
    end)
    Bus:On("TDG_WIN_PROMPT", function(state, result) Renderer:_Finish(state, result) end)
    Bus:On("TDG_GAME_OVER", function(state, result) Renderer:_Finish(state, result) end)
    Bus:On("TDG_GAME_CONTINUED", function(state)
        Renderer.state = "PLAYING"
        Renderer:_StopEffects()
        Renderer:_SetMood("calm")
        Renderer:UpdateBoard(state)
        Renderer:RefreshControls()
        Renderer.keyFrame:EnableKeyboard(true)
    end)
    Bus:On("TDG_RESULT_FAILED", function() Renderer:_ShowPendingResult() end)
    Bus:On("TDG_APPEARANCE_CHANGED", function()
        local E = ArcadiaNexus.TDG_Engine
        if E.activeGame then Renderer:UpdateBoard(E.activeGame:GetBoardState()) end
        Renderer:_SetBreath(Renderer.state == "IDLE")
        Renderer:RefreshControls()
    end)
    Bus:On("TDG_GAME_STOPPED", function() Renderer:EnterIdleState() end)
end

-- ============================================================
-- FRAME-AUFBAU
-- ============================================================

function Renderer:_CreateMainFrame()
    if self.frame then return end
    if ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel then
        local gamesPanel = ArcadiaNexus.UI.Hub.GetGamesPanel()
        local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
            outerName = "ArcadiaNexus_2048_Container",
            designW   = 600,
            designH   = 498,
        })
        local container = viewport.outer
        container:Hide()
        self.frame = container
        self._canvas = viewport.canvas
        if _G.ArcadiaNexus then
            _G.ArcadiaNexus._2048Container = container
        end

        container:SetScript("OnHide", function()
            Renderer:_StopEffects()
            if Renderer._slotMenu then Renderer._slotMenu:Hide() end
            local E = ArcadiaNexus.TDG_Engine
            if E.activeGame and not E._sessionId then E:StopGame() end
            ArcadiaNexus.GameSession:HandleRendererHide("2048", ArcadiaNexus.TDG_Engine, function(E)
                if E.activeGame then
                    E:SaveAndPause()
                end
            end)
        end)
    end
end

function Renderer:_CreateFieldFrame()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    -- Vorab laden: Alle Bilder liegen einmal verdeckt hinter der deckenden Braustube, so wartet kein Wechsel auf eine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "tdg_brewery", 0):SetAllPoints(field)

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.board_x + CFG.board / 2 - CFG.field_w / 2,
        y = CFG.field_h / 2 - CFG.board_y - CFG.board / 2,
    })

    local board = CreateFrame("Frame", nil, field)
    board:SetSize(CFG.board, CFG.board)
    board:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.board_x, -CFG.board_y)
    board:SetFrameLevel(field:GetFrameLevel() + 1)
    board:Hide()
    self._board = board

    local fx = CreateFrame("Frame", nil, board)
    fx:SetAllPoints(board)
    fx:SetFrameLevel(field:GetFrameLevel() + 6)
    self._fxFrame = fx
    self._shade = fx:CreateTexture(nil, "BACKGROUND")
    self._shade:SetTexture(WHITE)
    self._shade:SetVertexColor(0.05, 0.02, 0.01, 1)
    self._shade:SetAllPoints(fx)
    self._shade:Hide()
    self._foam = { next = 1 }
    for i = 1, CFG.foam do
        self._foam[i] = Art(fx, "ARTWORK", "tdg_fx_foam")
        self._foam[i]:Hide()
    end
    self._shine, self._lantern = Art(fx, "OVERLAY", "tdg_fx_glow"), Art(fx, "OVERLAY", "tdg_fx_glow", 1)
    for _, tex in ipairs({ self._shine, self._lantern }) do
        tex:SetBlendMode("ADD")
        tex:Hide()
    end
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
    Art(bf, "ARTWORK", "tdg_frame"):SetAllPoints(bf)

    self._headFS = bf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w)
end

-- ============================================================
-- SCHILDER
-- ============================================================

function Renderer:_CreateSigns()
    if self._scoreBox then return end
    local field, UI = self._fieldFrame, ArcadiaNexus.UI
    local function Sign(y, h)
        return UI.CreateHudStatBox(field, {
            w = CFG.sign_w, h = h, point = "CENTER", relativePoint = "TOPLEFT",
            x = CFG.sign_x, y = -y, alpha = 0.75, shown = false,
        })
    end
    self._scoreBox, self.scoreFS = Sign(CFG.score_y, CFG.sign_h)
    self._bestBox, self.bestFS = Sign(CFG.best_y, CFG.sign_h)
    self._topBox, self._topFS = Sign(CFG.top_y, CFG.top_h)
    self._topIcon = Art(self._topBox, "ARTWORK")
    self._topIcon:SetSize(CFG.top_icon, CFG.top_icon)
    self._topIcon:SetPoint("LEFT", self._topBox, "LEFT", 6, 1)
    self._topFS:ClearAllPoints()
    self._topFS:SetPoint("CENTER", self._topBox, "CENTER", CFG.top_icon / 2, 0)
end

function Renderer:_ShowSigns(on)
    for _, box in ipairs({ self._scoreBox, self._bestBox, self._topBox }) do
        if on then box:Show() else box:Hide() end
    end
end

function Renderer:UpdateScore(state)
    local L, Score = Text(), ArcadiaNexus.Format.Score
    self.scoreFS:SetText(L.score_label .. "\n" .. Score(state.score or 0))
    self.bestFS:SetText(L.best_label .. "\n" .. Score(state.bestScore or 0))
end

function Renderer:_SetHighest(value)
    self._highest = value
    if value < 2 then return end
    SetArt(self._topIcon, VesselArt(value))
    self._topFS:SetText(tostring(value))
end

-- ============================================================
-- BRAUMEISTER
-- ============================================================

function Renderer:_CreateBrewer()
    if self._brewerFrame then return end
    local f = CreateFrame("Frame", nil, self._fieldFrame)
    f:SetSize(CFG.brewer, CFG.brewer)
    f:SetPoint("BOTTOM", self._fieldFrame, "TOPLEFT", CFG.brewer_x, -CFG.brewer_y)
    f:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 5)
    self._brewerFrame = f
    self._brewer = Art(f, "ARTWORK")
    self._brewer:SetSize(CFG.brewer, CFG.brewer)
    self._brewer:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
end

function Renderer:_SetMood(mood)
    _moodGuard:Cancel()
    if mood == self._mood then return end
    self._mood = mood
    SetArt(self._brewer, "tdg_brewer_" .. mood)
end

--- Begeistert für kurze Zeit; bei Sieg oder Ende bleibt die Stimmung stehen.
function Renderer:_Cheer()
    self:_SetMood("joy")
    _moodGuard:After(CFG.joy_time, function()
        if self.state == "PLAYING" then self:_SetMood("calm") end
    end)
end

--- Atmen in der Startansicht: Das Bild hängt an der Unterkante, darum stehen die Füße fest auf dem Podest.
function Renderer:_SetBreath(on)
    StopAnimation(self._brewerFrame)
    self._brewer:SetHeight(CFG.brewer)
    if not on or Reduced() then return end
    local t = 0
    Animate(self._brewerFrame, function(dt)
        t = (t + dt) % CFG.breath_time
        self._brewer:SetHeight(CFG.brewer * (1 + CFG.breath * (1 - math.cos(t / CFG.breath_time * 2 * math.pi)) / 2))
    end)
end

-- ============================================================
-- STEUERLEISTE, SPEICHERMENÜ, TASTATUR
-- ============================================================

function Renderer:_CreateControls()
    local L, UI, S = ArcadiaNexus.GetLocaleTable("2048"), ArcadiaNexus.UI, ArcadiaNexus.TDG_Settings
    local E = ArcadiaNexus.TDG_Engine
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf
    local anchor = CreateFrame("Frame", nil, cf)
    anchor:SetSize(CFG.dd_w, CFG.btn_h)
    anchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._sizeDropdown = UI.CreateSimpleDropdown(anchor, 0, 0, CFG.dd_w, "", {
        {key="3", label=L.size_small}, {key="4", label=L.size_normal}, {key="5", label=L.size_large},
    }, function()
        return tostring(E.activeGame and E.activeGame.board.size or S:Get("boardSize"))
    end, function(key)
        if E.activeGame then Renderer:RefreshControls(); return end
        if S:Set("boardSize", tonumber(key)) then Renderer.selectedSize = tonumber(key) end
    end)
    local startBtn = UI.CreateArcadiaButton(cf, L.btn_start, CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        if E.activeGame then E:SaveAndPause() end
        Renderer:ShowSlotMenu()
    end)
    self._startBtn = startBtn
    local exitBtn = UI.CreateArcadiaButton(cf, L.btn_exit, CFG.btn_w, CFG.btn_h)
    exitBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    exitBtn:SetScript("OnClick", function() Renderer:EnterIdleState() end)
    self._exitBtn = exitBtn
    self._slotMenu = UI.CreateSaveSlotMenu({
        parent = self._canvas, maxSlots = S.MAX_SLOTS, L = L,
        prepare = function() S:CleanSlots() end,
        loadSlot = function(slot) return S:LoadSlot(slot) end,
        deleteSlot = function(slot) S:DeleteSlot(slot) end,
        canContinue = function(save) return E:CanContinueSave(save) end,
        formatInfo = function(save)
            if not ArcadiaNexus.TDG_Logic:ValidateSave(save)
                or ((save.phase ~= "FINISHED" or save.resultPending) and not E:CanContinueSave(save)) then return L.slot_invalid end
            local text = L["diff_" .. save.difficulty] .. " · " .. string.format(L.slot_info, save.boardSize, save.boardSize,
                ArcadiaNexus.Format.Score(save.score))
            if save.resultPending then return text .. " · " .. L.result_pending end
            return text .. (save.phase == "FINISHED" and (" · " .. L.slot_finished) or "")
        end,
        isPaused = function(save) return save.phase ~= "FINISHED" or save.resultPending end,
        onNewGame = function(slot)
            E:StartGame({slot=slot, mode="new", size=S:Get("boardSize"), overwrite=true})
        end,
        onContinue = function(slot) E:StartGame({slot=slot, mode="continue"}) end,
    })
end

function Renderer:RefreshControls()
    local E, L = ArcadiaNexus.TDG_Engine, ArcadiaNexus.GetLocaleTable("2048")
    if self._sizeDropdown then
        if E.activeGame and self._sizeDropdown.CloseMenu then self._sizeDropdown:CloseMenu() end
        self._sizeDropdown:SetEnabled(not E.activeGame)
        self._sizeDropdown:RefreshDisplay()
    end
    if self._startBtn then
        self._startBtn:SetLabel(E.activeGame and L.btn_pause or L.btn_start)
        if self.state == "SLOT_MENU" then self._startBtn:Hide() else self._startBtn:Show() end
    end
    if self._exitBtn then
        if self.state == "SLOT_MENU" then self._exitBtn:Show() else self._exitBtn:Hide() end
    end
end

function Renderer:_CreateKeyFrame()
    if self.keyFrame then return end
    local kf = CreateFrame("Frame", nil, self._fieldFrame)
    kf:SetAllPoints(self._fieldFrame)
    kf:EnableKeyboard(false)
    ArcadiaNexus.UI.SetKeyPropagation(kf, false)

    local keyMap = {
        ["W"]="UP", ["S"]="DOWN", ["A"]="LEFT", ["D"]="RIGHT",
        ["UP"]="UP", ["DOWN"]="DOWN", ["LEFT"]="LEFT", ["RIGHT"]="RIGHT",
    }
    kf:SetScript("OnKeyDown", function(_, key)
        if ArcadiaNexus.UI.DialogTakesKey(kf, key) then return end
        local dir = keyMap[key]
        if dir then
            ArcadiaNexus.UI.SetKeyPropagation(kf, false)
            ArcadiaNexus.TDG_Engine:HandlePlayerMove(dir)
        else
            ArcadiaNexus.UI.SetKeyPropagation(kf, true)
        end
    end)
    self.keyFrame = kf
end

-- ============================================================
-- ANSICHTEN
-- ============================================================

function Renderer:_EnsureBoardPools()
    if not self._tilePool then self._tilePool = CreateTilePool() end
    if not self._slotPool then self._slotPool = CreateSlotPool() end
end

function Renderer:_ReleaseBoardVisuals()
    self:_StopEffects()
    if self._tilePool then self._tilePool:ReleaseAll() end
    if self._slotPool then self._slotPool:ReleaseAll() end
    self.tiles = {}
    self.emptySlots = {}
    self._board:Hide()
end

function Renderer:EnterIdleState()
    self.state = "IDLE"
    self:_ReleaseBoardVisuals()
    self:_ShowSigns(false)
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self.keyFrame:EnableKeyboard(false)
    self._logoTex:Show()
    self._slotMenu:Hide()
    self:_SetMood("calm")
    self._brewerFrame:Show()
    self:_SetBreath(true)
    self._headFS:SetText(Text().hint_start)
    self:RefreshControls()
end

--- Speichermenü: nur die leere Braustube bleibt dahinter stehen.
function Renderer:ShowSlotMenu()
    self:EnterIdleState()
    self.state = "SLOT_MENU"
    self._logoTex:Hide()
    self:_SetBreath(false)
    self._brewerFrame:Hide()
    self._headFS:SetText("")
    self._slotMenu:Show()
    self:RefreshControls()
end

--- Brett, Schilder und Braumeister eines Stands, ohne Bewegung und ohne Feier.
function Renderer:_ShowGame(state)
    local L = Text()
    self._slotMenu:Hide()
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self:_SetBreath(false)
    self:_SetMood("calm")
    self._brewerFrame:Show()
    self._headFS:SetText(L["diff_" .. state.difficulty] .. " · " .. state.size .. " × " .. state.size)
    self:RenderBoard(state)
    self:UpdateScore(state)
    self:_ShowSigns(true)
    self:RefreshControls()
end

-- ============================================================
-- BRETT
-- ============================================================

function Renderer:RenderBoard(state)
    self._logoTex:Hide()
    self:_ReleaseBoardVisuals()
    self:_EnsureBoardPools()

    local board, size = self._board, state.size
    local cell, lay = math.floor((CFG.board - CFG.gap * (size + 1)) / size), LAYOUT[size]
    self.boardSize, self.cellPx = size, cell
    -- Was beim Teilen übrig bleibt, verteilt sich auf beide Seiten
    self._origin = CFG.gap + math.floor((CFG.board - CFG.gap * (size + 1) - cell * size) / 2)

    for r = 1, size do
        self.emptySlots[r], self.tiles[r] = {}, {}
        for c = 1, size do
            local slot = self._slotPool:Acquire({})
            slot:SetParent(board)
            slot:SetFrameLevel(board:GetFrameLevel() + 1)
            slot:SetSize(cell, cell)
            self:_TilePoint(slot, r, c)
            slot:Show()
            self.emptySlots[r][c] = slot

            local tf = self._tilePool:Acquire({})
            tf:SetParent(board)
            tf:SetFrameLevel(board:GetFrameLevel() + 2)
            tf:SetSize(cell, cell)
            tf._sign:ClearAllPoints()
            tf._sign:SetPoint("TOPLEFT", tf, "TOPLEFT", lay.sx, -lay.sy)
            tf._sign:SetSize(lay.sw, lay.sh)
            tf._vessel:SetSize(lay.vessel, lay.vessel)
            tf._glow:ClearAllPoints()
            tf._glow:SetPoint("CENTER", tf, "TOPLEFT", lay.vx + lay.vessel / 2, -lay.vessel / 2)
            tf._glow:SetSize(cell, cell)
            self.tiles[r][c] = { frame = tf, ground = tf._ground, glow = tf._glow, sign = tf._sign, vessel = tf._vessel, label = tf._label }
        end
    end
    self:UpdateBoard(state)
    board:Show()
end

function Renderer:_TilePoint(frame, row, col)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", self._board, "TOPLEFT",
        self._origin + (col - 1) * (self.cellPx + CFG.gap), -(self._origin + (row - 1) * (self.cellPx + CFG.gap)))
end

--- Gefäß auf der Kachel: y hebt es an, turn neigt es (positiv nach links).
function Renderer:_PlaceVessel(tile, y, turn)
    tile.vessel:ClearAllPoints()
    tile.vessel:SetPoint("TOPLEFT", tile.frame, "TOPLEFT", LAYOUT[self.boardSize].vx, y)
    tile.vessel:SetRotation(turn)
end

function Renderer:_PaintTile(tile, value)
    tile.frame:SetAlpha(1)
    if value == 0 then
        tile.label:SetText("")
        tile.frame:Hide()
        return
    end
    local tint, lay = TINTS[math.min(value, LEGEND)], LAYOUT[self.boardSize]
    tile.ground:SetVertexColor(tint[1], tint[2], tint[3], 1)
    if tile.art ~= VesselArt(value) then
        tile.art = VesselArt(value)
        SetArt(tile.vessel, tile.art)
    end
    self:_PlaceVessel(tile, 0, 0)
    if value >= LEGEND then
        tile.glow:SetAlpha(math.min(0.8, 0.45 + 0.07 * math.floor(math.log(value / LEGEND) / math.log(2) + 0.5)))
        tile.glow:Show()
    else
        tile.glow:Hide()
    end
    local text = tostring(value)
    local size, room = lay.font[math.max(1, math.min(3, #text - 3))], lay.sw - 8
    tile.label:SetFont(FONT, size, "")
    tile.label:SetText(text)
    local width = tile.label:GetStringWidth()
    if width > room then tile.label:SetFont(FONT, math.floor(size * room / width), "") end
    tile.frame:Show()
end

--- Zeigt den Stand sofort und ohne Bewegung.
function Renderer:UpdateBoard(state)
    self:_StopTiles()
    for r = 1, state.size do
        for c = 1, state.size do
            local tile = self.tiles[r] and self.tiles[r][c]
            if tile then
                self:_TilePoint(tile.frame, r, c)
                self:_PaintTile(tile, state.cells[r][c])
            end
        end
    end
    self:_SetHighest(state.highestTile)
end

-- ============================================================
-- BEWEGUNG
-- ============================================================

function Renderer:_StopTiles()
    self._animation:Stop()
    self._animating = nil
end

--- Bricht alles ab: Zug, Schaum, Schein, Abdunkeln, Stimmung auf Zeit und den verzögerten Dialog.
function Renderer:_StopEffects()
    _dialogGuard:Cancel()
    _moodGuard:Cancel()
    self:_StopTiles()
    StopAnimation(self._fxFrame)
    for i = #self._fx, 1, -1 do self._fx[i].tex:Hide() end
    self._fx = {}
    self._shade:Hide()
end

--- Effekt auf einem Bild. draw(u) stellt es ein, danach verschwindet es (außer bei keep).
function Renderer:_PlayFx(tex, time, delay, draw, keep)
    for i = #self._fx, 1, -1 do
        if self._fx[i].tex == tex then table.remove(self._fx, i) end
    end
    tex:Hide()
    self._fx[#self._fx + 1] = { tex = tex, t = -delay, time = time, draw = draw, keep = keep }
    Animate(self._fxFrame, function(dt)
        for i = #self._fx, 1, -1 do
            local fx = self._fx[i]
            fx.t = fx.t + dt
            if fx.t >= fx.time then
                table.remove(self._fx, i)
                if fx.keep then fx.draw(1); fx.tex:Show() else fx.tex:Hide() end
            elseif fx.t >= 0 then
                fx.draw(fx.t / fx.time)
                fx.tex:Show()
            end
        end
        if #self._fx == 0 then return false end
    end)
end

--- Bild auf ein Gefäß setzen; fx, fy: Punkt im Bild des Gefäßes, 0 bis 1.
function Renderer:_AtVessel(tex, r, c, fx, fy)
    local lay, step = LAYOUT[self.boardSize], self.cellPx + CFG.gap
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", self._board, "TOPLEFT",
        self._origin + (c - 1) * step + lay.vx + lay.vessel * fx, -(self._origin + (r - 1) * step + lay.vessel * fy))
end

function Renderer:_PlayFoam(r, c)
    local tex = self._foam[self._foam.next]
    self._foam.next = self._foam.next % #self._foam + 1
    self:_AtVessel(tex, r, c, 0.5, 0.5)
    local size = self.cellPx
    self:_PlayFx(tex, CFG.foam_time, 0, function(u)
        tex:SetSize(size * (0.5 + 0.6 * u), size * (0.5 + 0.6 * u))
        tex:SetAlpha(0.95 * math.min(1, (1 - u) * 1.6))
    end)
end

function Renderer:_PlayGlow(tex, r, c, fx, fy, size, delay)
    self:_AtVessel(tex, r, c, fx, fy)
    self:_PlayFx(tex, CFG.glow_time, delay, function(u)
        local s = size * (0.6 + 0.4 * u)
        tex:SetSize(s, s)
        tex:SetAlpha(0.8 * math.sin(u * math.pi))
    end)
end

--- Neues höchstes Gefäß: Schein auf der Kachel, beim Riesenfass leuchtet zusätzlich die Laterne auf.
function Renderer:_Celebrate(state)
    self:_Cheer()
    if Reduced() then return end
    for r = 1, state.size do
        for c = 1, state.size do
            if state.cells[r][c] == state.highestTile then
                self:_PlayGlow(self._shine, r, c, 0.5, 0.5, self.cellPx * 1.3, 0)
                if state.highestTile == 2048 then
                    self:_PlayGlow(self._lantern, r, c, CFG.lantern_x, CFG.lantern_y, self.cellPx * 0.7, 0.25)
                end
                return
            end
        end
    end
end

--- Richtung der Neigung: gegen den Zug. Senkrecht gibt es keine Seite, dort wechselt sie spaltenweise und ist halb so stark.
local function Lean(motion)
    if motion.toCol ~= motion.fromCol then return motion.toCol > motion.fromCol and 1 or -1 end
    if motion.toRow ~= motion.fromRow then return motion.fromCol % 2 == 0 and 0.5 or -0.5 end
    return 0
end

function Renderer:AnimateBoard(state)
    self:_StopTiles()
    local rises = state.highestTile > self._highest
    if Reduced() or not state.motions then
        self:UpdateBoard(state)
        if rises then self:_Celebrate(state) end
        return
    end
    local E, game = ArcadiaNexus.TDG_Engine, ArcadiaNexus.TDG_Engine.activeGame
    local runId = state.runId
    for r = 1, state.size do
        for c = 1, state.size do self.tiles[r][c].frame:Hide() end
    end
    local moving = {}
    for _, motion in ipairs(state.motions) do
        local tile = self.tiles[motion.fromRow][motion.fromCol]
        self:_TilePoint(tile.frame, motion.fromRow, motion.fromCol)
        self:_PaintTile(tile, motion.value)
        local lean = Lean(motion)
        if lean ~= 0 then moving[#moving + 1] = { m = motion, tile = tile, lean = lean } end
    end

    local function Slide(u)
        local p = 1 - (1 - u) * (1 - u)
        for _, e in ipairs(moving) do
            self:_TilePoint(e.tile.frame, e.m.fromRow + (e.m.toRow - e.m.fromRow) * p, e.m.fromCol + (e.m.toCol - e.m.fromCol) * p)
            self:_PlaceVessel(e.tile, 0, e.lean * CFG.tilt * math.min(1, u * 4))
        end
    end

    local function Arrive()
        self:UpdateBoard(state)
        self._animating = true
        for r = 1, state.size do
            for c = 1, state.size do
                if state.merged[r][c] then self:_PlayFoam(r, c) end
            end
        end
        if rises then self:_Celebrate(state) end
    end

    -- Verschmolzene hüpfen, das neue fällt auf seinen Platz, die übrigen schwappen einmal nach
    local function Settle(u)
        for _, e in ipairs(moving) do
            if not e.m.merged then
                self:_PlaceVessel(self.tiles[e.m.toRow][e.m.toCol], 0, e.lean * CFG.slosh * math.cos(u * 1.5 * math.pi) * (1 - u))
            end
        end
        for r = 1, state.size do
            for c = 1, state.size do
                if state.merged[r][c] then
                    self:_PlaceVessel(self.tiles[r][c], self.cellPx * CFG.hop * math.sin(u * math.pi), 0)
                end
            end
        end
        local spawn = state.lastSpawn
        if spawn then
            local tile = self.tiles[spawn.row][spawn.col]
            tile.frame:SetAlpha(u)
            self:_PlaceVessel(tile, CFG.drop * (1 - u), 0)
        end
    end

    local elapsed, settled = 0, false
    self._animating = true
    local function Step(dt)
        if E.activeGame ~= game or not game or game.runId ~= runId then self:_StopTiles(); return end
        elapsed = elapsed + dt
        if elapsed < CFG.slide_time then Slide(elapsed / CFG.slide_time); return end
        if not settled then
            settled = true
            Arrive()
            self._animation:Start(Step)          -- UpdateBoard hält den Taktgeber an
        end
        local u = (elapsed - CFG.slide_time) / CFG.settle_time
        if u >= 1 then self:UpdateBoard(state) else Settle(u) end
    end
    self._animation:Start(Step)
end

-- ============================================================
-- SIEG, ENDE, OFFENE BUCHUNG
-- ============================================================

--- Aus einem laufenden Zug heraus kommt der Dialog später, damit man das Brett noch sieht. Nach dem Fortsetzen, einer
--- nachgeholten Buchung oder mit reduzierter Bewegung sofort.
function Renderer:_Finish(state, result)
    local E = ArcadiaNexus.TDG_Engine
    local game, live = E.activeGame, self._animating
    if not game then return end
    local won = state.phase == "AWAITING_WIN_CHOICE"
    self.state = won and "WIN_PROMPT" or "FINISHED"
    self.keyFrame:EnableKeyboard(false)
    self:RefreshControls()
    self:_SetMood(won and "joy" or "shock")
    if not live then
        self:ShowGameOverOverlay(state, result)
        return
    end
    if not won then
        self:_PlayFx(self._shade, CFG.shade_time, CFG.slide_time + CFG.settle_time,
            function(u) self._shade:SetAlpha(CFG.shade * u) end, true)
    end
    local shown = self.state
    _dialogGuard:Cancel()
    _dialogGuard:AfterHold(won and CFG.win_in or CFG.loss_in, function() return E:DialogOpen() end, function()
        if E.activeGame == game and self.state == shown then self:ShowGameOverOverlay(state, result) end
    end)
end

function Renderer:_ShowPendingResult()
    local E, L = ArcadiaNexus.TDG_Engine, Text()
    self.state = "RESULT_PENDING"
    if E.activeGame then
        local state = E.activeGame:GetBoardState()
        self:_ShowGame(state)
        self:_SetMood(state.result == "WIN" and "joy" or "shock")
    end
    self.keyFrame:EnableKeyboard(false)
    ArcadiaNexus.UI.ShowArcadeResult(self._canvas, {
        title = L.result_pending, result = "WIN", xp = 0, L = L,
        lines = { L.result_retry_hint },
        buttons = {
            { label = L.btn_retry_result, onClick = function() E:RetryResult() end },
            { label = L.btn_pause, onClick = function() E:SaveAndPause(); Renderer:ShowSlotMenu() end },
        },
    })
end

function Renderer:ShowGameOverOverlay(state, result)
    local E, UI, L = ArcadiaNexus.TDG_Engine, ArcadiaNexus.UI, Text()
    result = result or {}
    local buttons = {}
    if state.phase == "AWAITING_WIN_CHOICE" then
        buttons[#buttons + 1] = { label = L.btn_keep_playing, onClick = function() E:ContinueAfterWin() end }
        buttons[#buttons + 1] = { label = L.btn_finish, onClick = function() if E:FinishRun() then Renderer:ShowSlotMenu() end end }
    else
        buttons[#buttons + 1] = { label = L.btn_slots, onClick = function() E:StopGame(); Renderer:ShowSlotMenu() end }
    end
    local lines = { string.format(L.highest_tile, state.highestTile) }
    if result.localReplay and state.result == "WIN" then lines[#lines + 1] = L.win_already_recorded end
    UI.ShowArcadeResult(self._canvas, {
        title = state.result == "WIN" and L.win_title or L.go_title,
        result = state.result, score = state.score, gameId = "2048", difficulty = state.difficulty,
        xp = result.awardedXP or 0, gold = result.awardedGold or 0,
        newHighscore = result.newHighscore == true, highscore = ArcadiaNexus.ScoreManager:GetBestScore("2048", state.difficulty),
        lines = lines, L = L, buttons = buttons,
    })
end

-- ============================================================
-- REGISTRIERUNG
-- ============================================================

-- [GAMEHUB_REGISTERED]
ArcadiaNexus.RegisterGame({ save = { slots = 3 },
    id        = "2048",
    label     = "2048",
    renderer  = "TDG_Renderer",
    engine    = "TDG_Engine",
    container = "_2048Container",
    category  = "DENKSPIELE",
    logo      = LOGO,
    xp        = 12,
    -- Gamepad (Roadmap 1.5, Schritt 6): Einzeldruck, wie Pfeiltasten.
    input = {
        actions = {
            { id = "UP",    key = "UP",    pad = "PADDUP",    labelKey = "pad_action_up" },
            { id = "DOWN",  key = "DOWN",  pad = "PADDDOWN",  labelKey = "pad_action_down" },
            { id = "LEFT",  key = "LEFT",  pad = "PADDLEFT",  labelKey = "pad_action_left" },
            { id = "RIGHT", key = "RIGHT", pad = "PADDRIGHT", labelKey = "pad_action_right" },
        },
        send = function(key, down)
            if down then ArcadiaNexus.TDG_Engine:HandlePlayerMove(key) end
        end,
    },
})

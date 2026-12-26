-- ============================================================
--  Darkmoon Pinball – Renderer.lua
--  Zelt des Dunkelmond-Jahrmarkts (docs/GDD/DarkmoonPinball/01_GDD.md, Stufe 1). Keine Spielregeln.
--
--  Von hinten nach vorn: Zelt mit gemalten Schildern, Schrift und Ausrufer, Spielfeld mit Bauteilen und Effekten,
--  Kantenleisten, Rahmen. Tilt, Pause, Speichermenü und Dialoge liegen darüber.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.DMP_Renderer = {}
local R = ArcadiaNexus.DMP_Renderer

local GAME_ID = "DARKMOON_PINBALL"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local MASK_TEX = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local CFG = {
    worldScale = 1.1,                  -- Welt 280 x 440 → 308 x 484 px, füllt die Öffnung in der Höhe
    field_w = 308, field_h = 484,
    win_w = 560, win_h = 484,          -- Öffnung des Fensters, mittig auf der Leinwand
    frame_w = 620, frame_h = 514,
    logo = 300,
    -- Gemalte Schilder: links, oben, rechts, unten ab der Ecke der Öffnung
    signs = {
        score   = { 5, 20, 121, 60 },
        balls   = { 5, 66, 121, 106 },
        combo   = { 439, 20, 555, 60 },
        mission = { 439, 72, 555, 168 },
        status  = { 439, 174, 555, 238 },
    },
    barker_x = 3, barker_y = 317, barker = 120,   -- Ecke links oben; die Sohlen stehen auf der gemalten Kiste
    cheer_time = 2,                    -- Sekunden Jubel, danach ruft er wieder aus
    roll_time = 0.25,                  -- Missionstafel rollt ab
    done_time = 1.6,                   -- Missionstafel leuchtet gold
    btn_w = 144, btn_h = 32,
    dd_w = 160,
    eye_x = 140, eye_y = 76, eye_s = 44,
}

-- Ebenen über dem Spielfeld. Sprites 3, Auge 4, Effekte 12; Tilt 35 und Pause 40 liegen über dem Rahmen.
local LEVEL = { edge = 18, border = 20 }

local function WS() return CFG.worldScale end

local function AssetGet(kind, state) return ArcadiaNexus.DMP_Assets.Get(kind, state) end

--- Nur für eigene Bilder: Client-Symbole vertragen diese Angaben nicht.
local function SetArt(tex, path) tex:SetTexture(path, "CLAMP", "CLAMP", "TRILINEAR") end

R.state = "IDLE"

local function Loc()
    return ArcadiaNexus.GetLocaleTable(GAME_ID)
end

local function DeviceEnabled(gs, object)
    if not object or not object.activation then return true end
    local Logic = ArcadiaNexus.DMP_Logic
    return not Logic or not Logic.IsActivationMet or Logic:IsActivationMet(gs, object.activation)
end

local function FormatScore(n)
    if ArcadiaNexus.Format and ArcadiaNexus.Format.Score then
        return ArcadiaNexus.Format.Score(n or 0)
    end
    return tostring(n or 0)
end

function R:Init()
    self:_CreateMainFrame()
    self:_CreateWindow()
    self:_CreateField()
    self:_CreateBorder()
    self:_CreateLogo()
    self:_CreateHUD()
    self:_CreateBarker()
    self:_CreateKeyFrame()
    self:_CreateControls()
    self:_CreateSlotMenu()
    self:_CreatePauseOverlay()
    self:_CreateFlash()
    self:_CreateFx()
    self:EnterIdleState()
end

function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_DMP_Container",
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    ArcadiaNexus._dmpContainer = f
    f:SetScript("OnHide", function()
        if ArcadiaNexus.MatchShell and ArcadiaNexus.MatchShell._reparenting then return end
        ArcadiaNexus.GameSession:HandleRendererHide(GAME_ID, ArcadiaNexus.DMP_Engine, function(E)
            if E.state ~= "IDLE" then
                E:SaveAndPause()
            end
        end)
        local E=ArcadiaNexus.DMP_Engine
        if E and E.state=="IDLE" then R:EnterIdleState() end
    end)
end

--- Zelt mit gemalten Schildern. Dahinter liegen alle Zustandsbilder einmal verdeckt: So wartet kein Wechsel auf eine Datei.
function R:_CreateWindow()
    local canvas = self._canvas
    if not canvas then return end
    local win = CreateFrame("Frame", nil, canvas)
    win:SetSize(CFG.win_w, CFG.win_h)
    win:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    win:SetFrameLevel(canvas:GetFrameLevel() + 1)
    self._window = win
    for _, kind in ipairs({ "bumper", "target", "light", "flipper", "kickback", "lane", "arrow", "barker" }) do
        for _, path in pairs(ArcadiaNexus.DMP_Assets[kind]) do
            local tex = win:CreateTexture(nil, "BACKGROUND", nil, -8)
            SetArt(tex, path)
            tex:SetSize(32, 32)
            tex:SetPoint("CENTER", win, "CENTER", 0, 0)
        end
    end
    local tent = win:CreateTexture(nil, "BACKGROUND", nil, 0)
    SetArt(tent, AssetGet("window", "tent"))
    tent:SetAllPoints(win)
end

local function Bar(parent, layer, x, y, w, h, r, g, b)
    local tex = parent:CreateTexture(nil, layer)
    tex:SetTexture(WHITE)
    tex:SetVertexColor(r, g, b, 1)
    tex:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    tex:SetSize(w, h)
end

--- Gemalter Rahmen, außerhalb der Öffnung deckend. Er liegt über dem Spielfeld, damit
--- beim Wackeln nichts übersteht; an den Seiten des Spielfelds decken zwei Leisten den Spalt.
function R:_CreateBorder()
    local canvas, field, win = self._canvas, self._fieldFrame, self._window
    if not canvas or not field then return end
    local bf = CreateFrame("Frame", nil, canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(field:GetFrameLevel() + LEVEL.border)
    self._borderFrame = bf
    self._borderTex = bf:CreateTexture(nil, "ARTWORK")
    SetArt(self._borderTex, ArcadiaNexus.DMP_Assets.window.frame)
    self._borderTex:SetAllPoints(bf)

    local w, h = CFG.win_w, CFG.win_h
    local edges = CreateFrame("Frame", nil, win)
    edges:SetAllPoints(win)
    edges:SetFrameLevel(field:GetFrameLevel() + LEVEL.edge)
    for _, x in ipairs({ (w - CFG.field_w) / 2, (w + CFG.field_w) / 2 }) do
        Bar(edges, "ARTWORK", x - 3, 0, 6, h, 0.10, 0.06, 0.06)
        Bar(edges, "OVERLAY", x - 1, 0, 2, h, 0.72, 0.53, 0.24)
    end
    edges:Hide()
    self._edges = edges
end

function R:_CreateField()
    local canvas = self._canvas
    if not canvas then return end
    local field = CreateFrame("Frame", nil, canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    field:SetFrameLevel((canvas.GetFrameLevel and canvas:GetFrameLevel() or 1) + 8)
    local fill = field:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(field)
    fill:SetColorTexture(0.07, 0.05, 0.10, 0.98)
    self._fieldFill = fill
    fill:Hide()
    self._fieldFrame = field

    self._sprLayer = CreateFrame("Frame", nil, field)
    self._sprLayer:SetAllPoints(field)
    self._sprLayer:SetFrameLevel(field:GetFrameLevel() + 3)
    self._sprLayer:Hide()
    self._spr = {}
    self._sprUsed = 0

    local s = WS()
    self._eyeLayer = CreateFrame("Frame", nil, field)
    self._eyeLayer:SetAllPoints(field)
    self._eyeLayer:SetFrameLevel(field:GetFrameLevel() + 4)
    local eyeLayer = self._eyeLayer
    local sclera = eyeLayer:CreateTexture(nil, "ARTWORK", nil, 1)
    sclera:SetSize(CFG.eye_s * s, CFG.eye_s * s)
    sclera:SetPoint("CENTER", field, "TOPLEFT", CFG.eye_x * s, -CFG.eye_y * s)
    sclera:SetTexture(AssetGet("eye", "sclera"))
    sclera:Hide()
    self._eyeSclera = sclera
    local pupil = eyeLayer:CreateTexture(nil, "ARTWORK", nil, 2)
    pupil:SetSize(CFG.eye_s * 0.42 * s, CFG.eye_s * 0.42 * s)
    pupil:SetTexture(AssetGet("eye", "pupil"))
    pupil:Hide()
    self._eyePupil = pupil
    local lid = eyeLayer:CreateTexture(nil, "ARTWORK", nil, 3)
    lid:SetSize(CFG.eye_s * s, CFG.eye_s * s)
    lid:SetPoint("CENTER", field, "TOPLEFT", CFG.eye_x * s, -CFG.eye_y * s)
    lid:SetTexture(AssetGet("eye", "lid"))
    lid:Hide()
    self._eyeLid = lid
    self._eyeLookX, self._eyeLookY = 0, 0
    self._eyeTx, self._eyeTy = 0, 0
    self._eyeWanderT = 1.2
    self._eyeBlinkT = 2.8
    self._eyeBlink = 0
end

function R:_CreateLogo()
    if not self._window then return end
    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(self._window, AssetGet("window", "logo"), { w = CFG.logo, h = CFG.logo })
end

--- Schrift auf einem gemalten Schild: oben klein die Beschriftung, darunter der Wert. Das Mausfeld trägt den Tooltip.
function R:_CreateSign(name, onEnter)
    local q = CFG.signs[name]
    local box = CreateFrame("Frame", nil, self._window)
    box:SetFrameLevel(self._window:GetFrameLevel() + 2)
    box:SetSize(q[3] - q[1], q[4] - q[2])
    box:SetPoint("TOPLEFT", self._window, "TOPLEFT", q[1], -q[2])
    local label = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOP", box, "TOP", 0, -6)
    label:SetTextColor(0.80, 0.66, 0.46)
    local value = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    value:SetWidth(q[3] - q[1] - 12)
    value:SetPoint("TOP", box, "TOP", 0, -18)
    value:SetJustifyH("CENTER")
    box:EnableMouse(true)
    box:SetScript("OnEnter", function()
        GameTooltip:SetOwner(box, "ANCHOR_RIGHT")
        onEnter()
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function() GameTooltip:Hide() end)
    box:Hide()
    return box, value, label
end

function R:_CreateHUD()
    if not self._window then return end
    local L = Loc()
    local function Guide(key) return function() GameTooltip:SetText(L[key], 1, .82, .3, 1, true) end end
    local label
    self._scoreBox, self._scoreFS, label = self:_CreateSign("score", Guide("guide_5"))
    label:SetText(L.lbl_score)
    self._ballsBox, self._ballsFS, label = self:_CreateSign("balls", Guide("guide_4"))
    label:SetText(L.lbl_budget .. " / " .. L.lbl_active)
    self._comboBox, self._comboFS, label = self:_CreateSign("combo", Guide("guide_5"))
    label:SetText(L.lbl_combo)
    self._missionBox, self._missionFS, label = self:_CreateSign("mission", function()
        local gs = ArcadiaNexus.DMP_Engine.gameState
        GameTooltip:SetText(L.lbl_mission, 1, .82, .3)
        for _, m in ipairs(gs and gs.def.missionDefinitions or {}) do
            GameTooltip:AddLine((L["dmp_"..m.id] or m.id)..": "..m.need.." / "..m.time.."s", 1, 1, 1, true)
            GameTooltip:AddLine((L["dmp_power_"..(m.reward or "")] or m.reward or "").." / "..FormatScore(m.score or 0), .8, .8, .8, true)
        end
    end)
    label:SetText(L.lbl_mission)
    self._missionFS:SetSpacing(5)
    self._statusBox, self._statusFS = self:_CreateSign("status", Guide("guide_6"))
    self._statusFS:SetFontObject("GameFontNormalSmall")
    self._statusFS:ClearAllPoints()
    self._statusFS:SetPoint("CENTER", self._statusBox, "CENTER", 0, 0)
    self._statusFS:SetSpacing(2)

    local glow = self._missionBox:CreateTexture(nil, "ARTWORK")
    glow:SetTexture(AssetGet("fx", "glow"))
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 0.72, 0.25, 1)
    glow:SetAllPoints(self._missionBox)
    glow:Hide()
    self._missionGlow = glow
    self:_ResetBoard()
end

-- ============================================================
-- Ausrufer: call (ruft aus), cheer (jubelt 2 s), despair (Tilt bis zur nächsten Kugel, Spielende)
-- ============================================================
function R:_CreateBarker()
    if not self._window then return end
    local holder = CreateFrame("Frame", nil, self._window)
    holder:SetAllPoints(self._window)
    holder:SetFrameLevel(self._window:GetFrameLevel() + 2)
    self._barker = holder:CreateTexture(nil, "ARTWORK")
    self._barker:SetSize(CFG.barker, CFG.barker)
    self._barker:SetPoint("TOPLEFT", self._window, "TOPLEFT", CFG.barker_x, -CFG.barker_y)
    self:_SetMood("call")
end

function R:_SetMood(mood)
    if self._mood == mood or not self._barker then return end
    self._mood = mood
    SetArt(self._barker, AssetGet("barker", mood))
end

function R:_TickBarker(gs, dt)
    self._cheerT = math.max(0, (self._cheerT or 0) - dt)
    if self.state == "GAMEOVER" or gs and gs.tilted then
        self._cheerT = 0
        self:_SetMood("despair")
    else
        self:_SetMood(self._cheerT > 0 and "cheer" or "call")
    end
end

--- Missionstafel: Text rollt beim Start ab, nach dem Abschluss leuchtet sie gold.
function R:_ResetBoard()
    self._rollT, self._doneT, self._doneId = 0, 0, nil
    self:_TickBoard(0)
end

function R:_TickBoard(dt)
    if not self._missionFS then return end
    self._rollT = math.max(0, self._rollT - dt)
    self._doneT = math.max(0, self._doneT - dt)
    local roll, done = self._rollT / CFG.roll_time, self._doneT / CFG.done_time
    self._missionFS:ClearAllPoints()
    self._missionFS:SetPoint("TOP", self._missionBox, "TOP", 0, 16 * roll - 28)
    self._missionFS:SetAlpha(1 - roll)
    self._missionGlow:SetShown(done > 0)
    self._missionGlow:SetAlpha(0.6 * done)
end

function R:_CreateKeyFrame()
    local field = self._fieldFrame
    if not field then return end
    local kf = CreateFrame("Frame", nil, field)
    kf:SetAllPoints(field)
    kf:EnableKeyboard(false)
    ArcadiaNexus.UI.SetKeyPropagation(kf, true)
    local keys={A="LEFT_DOWN",LEFT="LEFT_DOWN",D="RIGHT_DOWN",RIGHT="RIGHT_DOWN",SPACE="LAUNCH",
        Q="NUDGE_LEFT",E="NUDGE_RIGHT",W="NUDGE_UP",P="PAUSE",ESCAPE="EXIT"}
    kf:SetScript("OnKeyDown",function(frame,key)
        local E=ArcadiaNexus.DMP_Engine
        local command=keys[key]
        local focused=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or E and E:DialogOpen()
        -- Dev-Tasten (z. B. F8) übernimmt nur ein angemeldetes Dev-Addon (PLAN_DEVMODE Schritt 7).
        if not focused and ArcadiaNexus.DevKey and ArcadiaNexus.DevKey(GAME_ID, key) then
            ArcadiaNexus.UI.SetKeyPropagation(frame, false)
            return
        end
        ArcadiaNexus.UI.SetKeyPropagation(frame, not (command and not focused and E and (E.state=="PLAYING" or E.state=="PAUSED")))
        if command and E then E:HandleKey(command,key) end
    end)
    kf:SetScript("OnKeyUp",function(_,key)
        local E=ArcadiaNexus.DMP_Engine; if keys[key] and E then E:HandleKey("RELEASE",key) end
    end)
    self._keyFrame = kf
end

function R:_CreateControls()
    local UI = ArcadiaNexus.UI
    if not UI or not self.frame then return end
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    self._controlsFrame = bar.frame
    local L = Loc()
    self._controlsBar = bar

    local ddAnchor = CreateFrame("Frame", nil, bar.frame)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", bar.frame, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    local tableOpts = {}
    local Logic = ArcadiaNexus.DMP_Logic
    local list = Logic and Logic.ListTables and Logic:ListTables() or {}
    for i = 1, #list do
        local t = list[i]
        tableOpts[#tableOpts + 1] = {
            key = t.id,
            label = L[t.labelKey] or t.displayName or t.id,
        }
    end
    if #tableOpts < 1 then
        tableOpts[1] = { key = "darkmoon_midway", label = L.dmp_table_midway or "Midway" }
    end
    self._tableDropdown = UI.CreateSimpleDropdown(
        ddAnchor, 0, 0, CFG.dd_w, "",
        tableOpts,
        function()
            local S = ArcadiaNexus.DMP_Settings
            local E=ArcadiaNexus.DMP_Engine
            return E and E.gameState and (E.state=="PLAYING" or E.state=="PAUSED") and E.gameState.tableId
                or (S and S:Get("tableId")) or "darkmoon_midway"
        end,
        function(key)
            local S = ArcadiaNexus.DMP_Settings
            if S then S:Set("tableId", key) end

        end
    )
    self._tableDdAnchor = ddAnchor

    local startBtn = UI.CreateArcadiaButton(bar.frame, L.btn_start or "Start", CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.DMP_Engine
        if not E then return end
        if R.state == "PLAYING" or (E.state == "PLAYING" or E.state == "PAUSED") then
            E:StopGame()
        elseif R.state == "IDLE" or R.state == "GAMEOVER" then
            R:EnterSlotMenu()
        end
    end)
    self._startBtn = startBtn

    local pauseBtn = UI.CreateArcadiaButton(bar.frame, L.btn_pause or "Pause", CFG.btn_w, CFG.btn_h)
    pauseBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[3], bar.y.button)
    pauseBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.DMP_Engine
        if not E then return end
        if E.state == "PLAYING" then
            E:Pause()
        elseif E.state == "PAUSED" then
            E:Resume()
        end
    end)
    pauseBtn:Hide()
    self._pauseBtn = pauseBtn
end

function R:_CreatePauseOverlay()
    local field = self._fieldFrame
    if not field then return end
    local ov = CreateFrame("Frame", nil, field)
    ov:SetAllPoints(field)
    ov:SetFrameLevel(field:GetFrameLevel() + 40)
    ov:Hide()
    local tex = ov:CreateTexture(nil, "BACKGROUND")
    tex:SetAllPoints(ov)
    tex:SetColorTexture(0, 0, 0, 0.45)
    local fs = ov:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("CENTER")
    fs:SetTextColor(1, 0.85, 0.4)
    self._pauseFS = fs
    self._pauseOv = ov

    local tiltOv = CreateFrame("Frame", nil, field)
    tiltOv:SetAllPoints(field)
    tiltOv:SetFrameLevel(field:GetFrameLevel() + 35)
    tiltOv:Hide()
    local tiltBg = tiltOv:CreateTexture(nil, "BACKGROUND")
    tiltBg:SetAllPoints(tiltOv)
    tiltBg:SetColorTexture(0.45, 0.05, 0.02, 0.35)
    local tiltFS = tiltOv:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    tiltFS:SetPoint("CENTER")
    tiltFS:SetTextColor(1, 0.35, 0.2)
    self._tiltFS = tiltFS
    self._tiltOv = tiltOv
end

function R:_CreateFlash()
    local field = self._fieldFrame
    if not field then return end
    local flash = field:CreateTexture(nil, "OVERLAY")
    flash:SetAllPoints(field)
    flash:SetColorTexture(1, 0.2, 0.2, 0)
    flash:Hide()
    self._flashTex = flash
end

function R:FlashScreen(r, g, b)
    local S = ArcadiaNexus.DMP_Settings
    if S and S:Get("reducedMotion") then return end
    local tex = self._flashTex
    if not tex then return end
    tex:SetColorTexture(r or 1, g or 0.2, b or 0.2, 0.35)
    tex:Show()
    -- Eigener Guard (PLAN_AUDIT_2026-11-22, G-13): Die Pause bricht den Spiel-Guard ab, der Blitz blieb dann stehen.
    self._flashGuard = self._flashGuard or ArcadiaNexus.TimerGuard.New()
    self._flashGuard:Cancel()
    self._flashGuard:After(0.12, function()
        if tex then tex:Hide() end
    end)
end

function R:_ClearFlash()
    if self._flashGuard then self._flashGuard:Cancel() end
    if self._flashTex then self._flashTex:Hide() end
end

function R:_SetTableArtShown(shown)
    if self._fieldFill then
        if shown then self._fieldFill:Show() else self._fieldFill:Hide() end
    end
    if self._sprLayer then
        if shown then self._sprLayer:Show() else self._sprLayer:Hide() end
    end
    if self._edges then self._edges:SetShown(shown) end
    if not shown then
        self:_HideSprites()
        self:_HideEye()
    end
end

function R:_SetHudShown(shown)
    local boxes = { self._scoreBox, self._ballsBox, self._comboBox, self._missionBox, self._statusBox }
    for i = 1, #boxes do
        local b = boxes[i]
        if b then
            if shown then b:Show() else b:Hide() end
        end
    end
end

--- Punktzahlen, Ringe und Schweif zeichnet nur der Takt. Steht er, bliebe das letzte Bild stehen; _DrawFx zeigt sie wieder.
function R:_HideFx()
    if self._fxLayer then self._fxLayer:Hide() end
    if self._bannerFS then self._bannerFS:Hide() end
end

function R:EnterIdleState()
    self.state = "IDLE"
    local L = Loc()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self:_SetHudShown(false)
    self:_SetTableArtShown(false)
    if self._pauseOv then self._pauseOv:Hide() end
    if self._tiltOv then self._tiltOv:Hide() end
    -- A result-dialog retry starts a fresh session before the old flash timer
    -- necessarily runs.  Never carry a game-over flash into the new ball.
    if self._flashTex then
        self._flashTex:SetColorTexture(1, 0.2, 0.2, 0)
        self._flashTex:Hide()
    end
    if self._flashTex then self._flashTex:Hide() end
    if self._keyFrame then
        self._keyFrame:EnableKeyboard(false)
        self._keyFrame:Hide()
    end
    if self._startBtn then
        self._startBtn:SetLabel(L.btn_start or "Start")
        self._startBtn:Show()
    end
    if self._pauseBtn then self._pauseBtn:Hide() end
    if self._tableDdAnchor then self._tableDdAnchor:Show() end
    self:_SyncTableControl()
    if self._slotMenu then self._slotMenu:Hide() end
    if self._logoTex then self._logoTex:Show() end
    self:_HideEye()
    self._trail = {}
    self._pops = {}
    self._rings = {}
    self._shakeT = 0
    self._eyePulseT = 0
    self._jackpotPulseT = 0
    self._multiballPulseT = 0
    self._shakeAmp = 0
    self._cheerT = 0
    self:_SetMood("call")
    self:_ResetBoard()
    self:_HideFx()
    self._bannerT = 0
    if self._fieldFrame and self._canvas then
        self._fieldFrame:ClearAllPoints()
        self._fieldFrame:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    end
end

function R:OnGameStarted(gs)
    self.state = "PLAYING"
    local L = Loc()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    if self._slotMenu then self._slotMenu:Hide() end
    if self._logoTex then self._logoTex:Hide() end
    self:_SetHudShown(true)
    self:_SetTableArtShown(true)
    if self._keyFrame then
        self._keyFrame:Show()
        self._keyFrame:EnableKeyboard(true)
    end
    if self._startBtn then
        self._startBtn:SetLabel(L.btn_end or L.btn_exit or "Beenden")
        self._startBtn:Show()
    end
    if self._pauseBtn then
        self._pauseBtn:SetLabel(L.btn_pause or "Pause")
        self._pauseBtn:Show()
    end
    if self._tableDdAnchor then self._tableDdAnchor:Show() end
    self:_SyncTableControl()
    if self._pauseOv then self._pauseOv:Hide() end
    if self._tiltOv then self._tiltOv:Hide() end
    -- A result-dialog retry starts a fresh session before the old flash timer
    -- necessarily runs.  Never carry a game-over flash into the new ball.
    if self._flashTex then
        self._flashTex:SetColorTexture(1, 0.2, 0.2, 0)
        self._flashTex:Hide()
    end
    self._trail = {}
    self._pops = {}
    self._rings = {}
    self._cheerT = 0
    self:_ResetBoard()
    self:_ApplyPlayfield(gs and gs.def and gs.def.theme)
    self:UpdateView(gs)
end

function R:ShowPause()
    self.state="PAUSED"
    self:_ClearFlash()
    self:_HideFx()
    local L = Loc()
    if self._pauseFS then self._pauseFS:SetText(L.state_paused or "Pause") end
    if self._pauseOv then self._pauseOv:Show() end
    if self._pauseBtn then self._pauseBtn:SetLabel(L.btn_continue or "Weiter") end
    if self._keyFrame then self._keyFrame:EnableKeyboard(true) end
end

function R:OnTilt(gs)
    local L = Loc()
    if self._tiltFS then self._tiltFS:SetText(L.state_tilt or "TILT") end
    if self._tiltOv then self._tiltOv:Show() end
    local S = ArcadiaNexus.DMP_Settings
    if S and S:Get("screenFlash") then
        self:FlashScreen(1, 0.2, 0.1)
    end
    self:_Shake(2.6)
    self:UpdateView(gs)
end

function R:HidePause()
    self.state="PLAYING"
    local L = Loc()
    if self._pauseOv then self._pauseOv:Hide() end
    if self._bannerFS and (self._bannerT or 0) > 0 then self._bannerFS:Show() end
    if self._pauseBtn then self._pauseBtn:SetLabel(L.btn_pause or "Pause") end
end

function R:ShowGameOver(gs)
    self.state = "GAMEOVER"
    if self._keyFrame then self._keyFrame:EnableKeyboard(false) end
    if self._pauseBtn then self._pauseBtn:Hide() end
    if self._tableDdAnchor then self._tableDdAnchor:Show() end
    if self._startBtn then
        self._startBtn:SetLabel(Loc().btn_start or "Start")
        self._startBtn:Show()
    end
    self:UpdateView(gs)
    local L = Loc()
    local UI = ArcadiaNexus.UI
    if not UI or not UI.ShowArcadeResult or not self._fieldFrame then return end
    local data=gs.resultData or {}
    local E=ArcadiaNexus.DMP_Engine
    self:_SyncTableControl()
    UI.ShowArcadeResult(self._fieldFrame, {
        gameId       = not gs.devRun and GAME_ID or nil,
        hideHighscore=gs.devRun==true,
        subtitle=gs.devRun and L.dev_run or nil,
        xp=data.awardedXP or 0, gold=data.awardedGold or 0,
        isCurrent=function() return E.gameState==gs and E.state=="GAMEOVER" end,
        difficulty   = gs and gs.tableId or "darkmoon_midway",
        result       = "LOSS",
        score        = gs and gs.score or 0,
        newHighscore = data.newHighscore==true,
        title        = L.state_gameover,
        L            = L,
        lines = {
            (L.lbl_combo or "Combo") .. ": " .. tostring(gs and gs.maxCombo or 0),
            (L.dmp_missions or L.lbl_mission or "Mission") .. ": " .. tostring(gs and gs.missionsDone or 0),
            (L.dmp_multiballs or "Multiball") .. ": " .. tostring(gs and gs.multiballs or 0),
            (L.dmp_extra_balls or "Extra Ball") .. ": " .. tostring(gs and gs.extraBalls or 0),
        },
        onRetry = function()
            local E = ArcadiaNexus.DMP_Engine
            if E then E:StartGame({mode="new",slot=E.activeSlot,tableId=gs.tableId}) end
        end,
        onExit = function()
            local E = ArcadiaNexus.DMP_Engine
            if E then E:StopGame() end
        end,
    })
end

function R:UpdateHUD(gs)
    if not gs then return end
    local L = Loc()
    local hud = (gs and gs.def and gs.def.hud) or {}
    if self._scoreBox then self._scoreBox:SetShown(hud.score ~= false) end
    if self._ballsBox then self._ballsBox:SetShown(hud.balls ~= false) end
    if self._comboBox then self._comboBox:SetShown(hud.combo ~= false) end
    if self._missionBox then self._missionBox:SetShown(hud.mission ~= false) end
    if self._statusBox then self._statusBox:Show() end
    if not self._scoreFS then return end
    local score = FormatScore(gs.score or 0)
    self._scoreFS:SetFontObject(#score > 11 and "GameFontNormal" or "GameFontNormalLarge")
    self._scoreFS:SetText(score)
    self._scoreFS:SetTextColor(1.0, 0.84, 0.36)
    self._ballsFS:SetText(tostring(gs.ballsRemaining) .. " / " .. tostring(ArcadiaNexus.DMP_Logic.LiveCount(gs)))
    self._ballsFS:SetTextColor(0.95, 0.89, 0.75)
    local hot = (gs.combo or 0) >= 3 or gs.multiball
    self._comboFS:SetText(tostring(gs.combo or 0) .. " / x" .. ArcadiaNexus.DMP_Logic:ScoreMultiplier(gs))
    self._comboFS:SetTextColor(hot and 1.0 or 0.86, hot and 0.80 or 0.72, hot and 0.34 or 1.0)

    -- Status: nur belegte Zeilen, höchstens vier
    local lines = {}
    if gs.devRun then lines[#lines + 1] = L.dev_run end
    if gs.tilted then lines[#lines + 1] = L.state_tilt
    elseif gs.tiltWarn > 0 then lines[#lines + 1] = L.lbl_tilt .. " " .. gs.tiltWarn end
    if gs.ballSaveT > 0 then lines[#lines + 1] = L.lbl_ball_save .. " " .. math.ceil(gs.ballSaveT) .. "s"
    elseif gs.outlaneSaveT > 0 then lines[#lines + 1] = L.lbl_outlane_save .. " " .. math.ceil(gs.outlaneSaveT) .. "s" end
    if gs.shield then lines[#lines + 1] = L.dmp_power_shield end
    local sides = (gs.kickbackArmed.left and L.side_left or "") .. (gs.kickbackArmed.right and L.side_right or "")
    if sides ~= "" then lines[#lines + 1] = L.lbl_kickback .. " " .. sides end
    self._statusFS:SetText(table.concat(lines, "\n", 1, math.min(#lines, 4)))
    self._statusFS:SetTextColor(1, (gs.tilted or gs.tiltWarn > 0) and .4 or .82, .3)

    local text, r, g, b = L.mission_none, 0.62, 0.52, 0.44
    if gs.tilted then
        text, r, g, b = L.state_tilt, 1.0, 0.34, 0.24
    elseif gs.mission then
        local m = gs.mission
        text = (L["dmp_" .. m.id] or m.id) .. "\n" .. (m.have or 0) .. " / " .. (m.need or 0) .. "\n" .. math.ceil(m.t or 0) .. "s"
        r, g, b = 1.0, 0.80, 0.34
    elseif self._doneT > 0 then
        text = (L["dmp_" .. tostring(self._doneId)] or L.lbl_mission) .. "\n" .. L.mission_done
        r, g, b = 1.0, 0.90, 0.55
    elseif gs.multiball then
        text, r, g, b = L.dmp_multiballs, 1.0, 0.80, 0.34
    end
    self._missionFS:SetText(text)
    self._missionFS:SetTextColor(r, g, b)
end

local function HitState(gs, id, idle, hit1, hit2)
    local t = gs and gs.hitCool and gs.hitCool[id]
    if t and t > 0.045 then return hit1 or "hit_01" end
    if t and t > 0 then return hit2 or "hit_02" end
    return idle or "idle"
end

function R:_ApplyPlayfield(theme)
    if not self._fieldFill then return end
    local key = (theme == "carousel") and "carousel" or "midway"
    local path = AssetGet("playfield", key)
    if path then
        self._fieldFill:SetTexture(path)
        self._fieldFill:SetVertexColor(1, 1, 1, 1)
    else
        self._fieldFill:SetColorTexture(0.07, 0.05, 0.10, 0.98)
    end
end

function R:_Spr(path, x, y, w, h, rot, a, mirrorX, color)
    if not path or not self._sprLayer then return end
    self._sprUsed = (self._sprUsed or 0) + 1
    local tex = self._spr[self._sprUsed]
    if not tex then
        tex = self._sprLayer:CreateTexture(nil, "ARTWORK")
        self._spr[self._sprUsed] = tex
    end
    if tex._path ~= path then tex._path = path; SetArt(tex, path) end
    if tex.SetTexCoord then
        if mirrorX then tex:SetTexCoord(1, 0, 0, 1) else tex:SetTexCoord(0, 1, 0, 1) end
    end
    tex:Show()
    tex:ClearAllPoints()
    tex:SetSize(w * WS(), h * WS())
    tex:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", x * WS(), -y * WS())
    local c = color or {1, 1, 1}
    tex:SetVertexColor(c[1] or 1, c[2] or 1, c[3] or 1, a or 1)
    if tex.SetRotation then tex:SetRotation(rot or 0) end
end

function R:_HideSprites()
    for i = 1, #(self._spr or {}) do
        self._spr[i]:Hide()
    end
    self._sprUsed = 0
end

-- Decorative labels deliberately live in the renderer: they have no physics,
-- score, or input responsibilities.  Keeping a small pool avoids allocating
-- font strings during a busy multiball.
function R:_DrawTextFields(gs)
    self._textFields = self._textFields or {}
    local used, def = 0, gs and gs.def
    for _, q in ipairs((def and def.textFields) or {}) do
        if DeviceEnabled(gs, q) then
            used = used + 1
            local fs = self._textFields[used]
            if not fs then
                fs = self._fieldFrame:CreateFontString(nil, "OVERLAY")
                self._textFields[used] = fs
            end
            local phase = (gs.elapsed or 0) * (q.speed or 4)
            local pulse = q.animation == "pulse" and (.72 + .28 * math.sin(phase)) or 1
            local flash = q.animation == "flash" and ((math.floor((gs.elapsed or 0) * (q.speed or 4)) % 2 == 0) and 1 or .22) or 1
            local fade = q.animation == "fade" and (.18 + .82 * ((math.sin(phase) + 1) * .5)) or 1
            local explode = q.animation == "explode" and (.72 + 1.05 * ((math.sin(phase) + 1) * .5)) or 1
            local c, s = q.color or {1, .82, .25}, WS()
            fs:ClearAllPoints()
            fs:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", (q.x or 140) * s, -(q.y or 220) * s)
            fs:SetText(q.text or "TEXT")
            fs:SetFont(STANDARD_TEXT_FONT, math.max(8, q.size or 14) * s * explode, q.bold and "THICKOUTLINE" or (q.outline and "OUTLINE" or ""))
            fs:SetTextColor(c[1] or 1, c[2] or 1, c[3] or 1, (q.alpha or 1) * pulse * flash * fade)
            fs:Show()
        end
    end
    for i = used + 1, #(self._textFields or {}) do self._textFields[i]:Hide() end
end

function R:_DrawSprites(gs)
    if not gs or not self._sprLayer then
        self:_HideSprites()
        return
    end
    self._sprLayer:Show()
    self._sprUsed = 0
    local def = gs.def
    local chaseActive = gs.multiball or gs.mission or (gs.combo or 0) >= 3 or (gs.scoreFrenzyT or 0) > 0
    local chaseStep = math.floor((gs.elapsed or 0) * (gs.multiball and 10 or 6))
    for _, light in ipairs(def.lights or {}) do
        if DeviceEnabled(gs, light) then
            local pulse = light.pulse and (.78 + .22 * math.sin((gs.elapsed or 0) * (light.pulseSpeed or 4))) or 1
            self:_Spr(AssetGet("fx", "glow"), light.x or 140, light.y or 220,
                (light.radius or 18) * 2, (light.radius or 18) * 2, 0, (light.alpha or .7) * pulse, nil, light.color)
        end
    end
    for _, q in ipairs(def.decorations or {}) do
        if DeviceEnabled(gs, q) then
            self:_Spr(AssetGet("decor", q.asset), q.x or 140, q.y or 220,
                q.w or q.size or 24, q.h or q.size or 24, q.rotation or 0, q.alpha or 1, q.flipX)
        end
    end
    if def.slingshots then
        for i = 1, #def.slingshots do
            local s = def.slingshots[i]
            local mx, my = (s.ax + s.bx) * 0.5, (s.ay + s.by) * 0.5
            local rot = -math.atan2(s.by - s.ay, s.bx - s.ax)
            self:_Spr(AssetGet("slingshot", "base"), mx, my, 48, 48, rot, 0.95)
        end
    end
    if def.posts then
        for i = 1, #def.posts do
            local p = def.posts[i]
            self:_Spr(AssetGet("post", "base"), p.x, p.y, p.r * 3, p.r * 3, 0, 1)
        end
    end
    if def.bumpers then
        for i = 1, #def.bumpers do
            local b = def.bumpers[i]
            local st = HitState(gs, b.id, "idle", "hit_01", "hit_02")
            if st == "idle" and gs.bumperLit and gs.bumperLit[b.id] then st = "lit" end
            if st == "idle" and chaseActive and ((i - 1) == (chaseStep % #def.bumpers)) then st = "lit" end
            local d = b.r * 2.15
            self:_Spr(AssetGet("bumper", st), b.x, b.y, d, d, 0, 1)
        end
    end
    if def.targets then
        for i = 1, #def.targets do
            local t = def.targets[i]
            local st = HitState(gs, t.id, "idle", "hit", "hit")
            if st == "idle" and gs.targetLit and gs.targetLit[t.id] then st = "active" end
            if gs.mission and gs.mission.id == "target_hunt" and t.order == gs.mission.nextOrder then
                st = "active"
            elseif st == "idle" and chaseActive and ((i - 1) == (chaseStep % #def.targets)) then
                st = "active"
            end
            self:_Spr(AssetGet("target", st), t.x, t.y, t.r * 3, t.r * 3, 0, 1)
        end
    end
    if def.inlanes then
        for i = 1, #def.inlanes do
            local ln = def.inlanes[i]
            local enabled = DeviceEnabled(gs, ln)
            local st = "off"
            if gs.kickbackArmed and gs.kickbackArmed[ln.side] then st = "lit" end
            if chaseActive and ((i - 1) == (chaseStep % #def.inlanes)) then st = "completed" end
            local mx, my = (ln.x1 + ln.x2) * 0.5, (ln.y1 + ln.y2) * 0.5
            self:_Spr(AssetGet("lane", st), mx, my, ln.x2 - ln.x1, 12, 0, enabled and 0.9 or 0.22)
        end
    end
    if def.outlanes then
        for i = 1, #def.outlanes do
            local o = def.outlanes[i]
            local enabled = DeviceEnabled(gs, o)
            local st = "idle"
            if gs.kickbackArmed and gs.kickbackArmed[o.side] then st = "armed" end
            if gs.kickbackT and (gs.kickbackT[o.side] or 0) > 0 and gs.kickbackArmed and not gs.kickbackArmed[o.side] then
                st = "fire"
            end
            local mx = (o.x1 + o.x2) * 0.5
            self:_Spr(AssetGet("kickback", st), mx, o.y1 + 8, 22, 22, 0, enabled and 0.95 or 0.22)
        end
    end
    if def.lock then
        local lk = def.lock
        local enabled = DeviceEnabled(gs, lk)
        local on = enabled and gs.mission and gs.mission.id == "arcane_lock"
        self:_Spr(AssetGet("light", on and "on" or "off"), (lk.x1 + lk.x2) * 0.5, (lk.y1 + lk.y2) * 0.5, 16, 16, 0, enabled and 1 or 0.22)
    end
    if def.jackpot then
        local jp = def.jackpot
        local enabled = DeviceEnabled(gs, jp)
        local flash = enabled and gs.multiball
        self:_Spr(AssetGet("light", flash and "flash" or "off"), (jp.x1 + jp.x2) * 0.5, (jp.y1 + jp.y2) * 0.5, 18, 18, 0, enabled and 1 or 0.22)
        if flash then
            self:_Spr(AssetGet("arrow", "base"), (jp.x1 + jp.x2) * 0.5, jp.y1 - 10, 16, 16, 0, 1)
        end
    end
    for i = 1, #(gs.flippers or {}) do
        local f = gs.flippers[i]
        local enabled = f.enabled ~= false
        local active = enabled and math.abs((f.angle or 0) - (f.restAngle or 0)) > 0.08
        local mx = f.px + math.cos(f.angle) * f.length * 0.5
        local my = f.py + math.sin(f.angle) * f.length * 0.5
        local state = active and "activeGlow" or "base"
        local renderAngle = -(f.angle or 0)
        if string.find(f.id or "", "^right") then
            state = active and "activeGlow_right" or "base_right"
            -- The right asset is a horizontal mirror: compensate its reversed
            -- source axis, while preserving the physics-defined flipper angle.
            renderAngle = renderAngle + math.pi
        end
        self:_Spr(AssetGet("flipper", state),
            mx, my, f.length + 14, f.radius * 5, renderAngle, enabled and 1 or 0.28
        )
    end
    local lane = def.launchLane or {}
    local x1 = lane.x or def.shooterX or 246
    local x2 = x1 + 20
    local lx = lane.centerX or ((x1 + x2) * 0.5)
    local yLaneBot = lane.yBot or 400
    local spawnY = (def.spawn and def.spawn.y) or 348
    local pull = 0
    if gs.phase == "ready" then pull = gs.plungerPull or 0 end
    local ballY = spawnY + pull * (def.plungerTravel or 22)
    if gs.phase == "ready" and gs.balls and gs.balls[1] and gs.balls[1].locked then
        ballY = gs.balls[1].y
    end
    local ballR = (gs.balls and gs.balls[1] and gs.balls[1].r) or 7
    local springTop = ballY + ballR + 1
    local springBot = yLaneBot - 3
    if springBot < springTop + 10 then springBot = springTop + 10 end
    if springBot > yLaneBot - 2 then springBot = yLaneBot - 2 end
    local springH = springBot - springTop
    local springY = springTop + springH * 0.5
    self:_Spr(AssetGet("plunger", "spring"), lx, springY, 10, springH, 0, 1)
    self:_Spr(AssetGet("plunger", "knob"), lx, springBot - 3, 14, 8, 0, 1)
    for i = 1, #(gs.balls or {}) do
        local b = gs.balls[i]
        if b and b.active then
            local d = b.r * 2.4
            self:_Spr(AssetGet("ball", "base"), b.x, b.y, d, d, 0, b.locked and 0.55 or 1)
            if not b.locked then
                self:_Spr(AssetGet("ball", "highlight"), b.x - 1, b.y - 1, d * 0.85, d * 0.85, 0, 0.65)
            end
        end
    end
    for i = self._sprUsed + 1, #self._spr do
        self._spr[i]:Hide()
    end
end

local function Acquire(list, used, parent)
    local tex = list[used]
    if not tex then
        tex = parent:CreateTexture(nil, "ARTWORK")
        tex:SetTexture(WHITE)
        list[used] = tex
    end
    tex:Show()
    return tex
end

-- ============================================================
-- DEV-LESESCHNITTSTELLE (PLAN_DEVMODE Schritt 6)
-- Die Collider-Anzeige liegt im Dev-Addon (ArcadiaNexusEditors/Dev/PinballOverlay.lua) und liest nur hierüber.
-- Vertrag (bleibt bei Umbauten stabil, Test _tools/tests/dmp_renderer.lua):
--   R:DevView(gs) → nil ohne Spielfeld oder Spielstand, sonst
--   { field = Spielfeld-Frame, scale = Weltmaßstab (Welt → Pixel), ring = Textur für Kreise (oder nil),
--     segs  = { { ax=, ay=, bx=, by=, r=, g=, b=, a= }, … },  -- Linien in Weltkoordinaten (TOPLEFT, y nach unten)
--     circs = { { x=, y=, rad=, r=, g=, b=, a= }, … },       -- Kreise in Weltkoordinaten
--     info  = { speed, substeps, lastHitId } }         -- erste Kugel, Teilschritte, letzter Kontakt
--   Farben deuten den Spielzustand (scharf, leuchtend, aktiv) wie bis 1.2.6. Jeder Aufruf liefert neue Tabellen.
-- ============================================================
function R:DevView(gs)
    if not self._fieldFrame or type(gs) ~= "table" or not gs.def then return nil end
    local segs, circs = {}, {}
    local function seg(ax, ay, bx, by, r, g, b, a)
        segs[#segs + 1] = { ax = ax, ay = ay, bx = bx, by = by, r = r, g = g, b = b, a = a or 0.9 }
    end
    local function circ(x, y, rad, r, g, b, a)
        circs[#circs + 1] = { x = x, y = y, rad = rad, r = r, g = g, b = b, a = a or 0.85 }
    end
    local def = gs.def
    for i = 1, #def.walls do
        local w = def.walls[i]
        seg(w.ax, w.ay, w.bx, w.by, 0.75, 0.7, 0.45, 0.95)
    end
    if def.slingshots then
        for i = 1, #def.slingshots do
            local s = def.slingshots[i]
            seg(s.ax, s.ay, s.bx, s.by, 0.95, 0.55, 0.25, 0.95)
        end
    end
    local d = def.drain
    if d.points and #d.points >= 3 then
        for i = 1, #d.points - 1 do
            local a, b = d.points[i], d.points[i + 1]
            seg(a.x, a.y, b.x, b.y, 0.9, 0.2, 0.25, 0.8)
        end
    else
        seg(d.x1, d.y1, d.x2, d.y2, 0.9, 0.2, 0.25, 0.8)
    end
    if def.outlanes then
        for i = 1, #def.outlanes do
            local o = def.outlanes[i]
            local enabled = DeviceEnabled(gs, o)
            local armed = gs.kickbackArmed and gs.kickbackArmed[o.side]
            local save = (gs.outlaneSaveT or 0) > 0
            local r, g, b = 0.85, 0.25, 0.2
            if armed or save then r, g, b = 0.25, 0.9, 0.4 end
            seg(o.x1, o.y1, o.x2, o.y1, r, g, b, enabled and 0.9 or 0.18)
            seg(o.x1, o.y2, o.x2, o.y2, r, g, b, enabled and 0.55 or 0.11)
        end
    end
    if def.inlanes then
        for i = 1, #def.inlanes do
            local o = def.inlanes[i]
            local enabled = DeviceEnabled(gs, o)
            local armed = gs.kickbackArmed and gs.kickbackArmed[o.side]
            local r, g, b = 0.4, 0.7, 1
            if armed then r, g, b = 0.3, 1, 0.55 end
            seg(o.x1, o.y1, o.x2, o.y1, r, g, b, enabled and 0.85 or 0.18)
        end
    end
    for i = 1, #def.bumpers do
        local b = def.bumpers[i]
        local lit = gs.bumperLit and gs.bumperLit[b.id]
        if lit then
            circ(b.x, b.y, b.r, 0.85, 0.55, 1, 0.95)
        else
            circ(b.x, b.y, b.r, 0.55, 0.35, 0.95, 0.7)
        end
    end
    if def.ramps then
        for i = 1, #def.ramps do
            local r = def.ramps[i]
            local enabled = DeviceEnabled(gs, r)
            local pulse = 0.55 + 0.35 * math.abs(math.sin((gs.elapsed or 0) * 7))
            local lit = gs.rampQual and r.side and gs.rampQual[r.side]
            local a = lit and pulse or 0.85
            seg(r.x1, r.y1, r.x2, r.y1, 0.45, 0.85, 1, enabled and a or 0.18)
            seg(r.x1, r.y2, r.x2, r.y2, 0.45, 0.85, 1, enabled and a * 0.6 or 0.11)
        end
    end
    if def.targets then
        for i = 1, #def.targets do
            local t = def.targets[i]
            local lit = gs.targetLit and gs.targetLit[t.id]
            local r, g, b = 0.95, 0.7, 0.25
            if lit then r, g, b = 1, 0.95, 0.4 end
            circ(t.x, t.y, t.r, r, g, b, 0.8)
        end
    end
    if def.lock then
        local lk = def.lock
        local enabled = DeviceEnabled(gs, lk)
        local a = (gs.mission and gs.mission.id == "arcane_lock") and 0.95 or 0.55
        seg(lk.x1, lk.y1, lk.x2, lk.y1, 0.75, 0.4, 1, enabled and a or 0.18)
        seg(lk.x1, lk.y2, lk.x2, lk.y2, 0.75, 0.4, 1, enabled and a * 0.6 or 0.11)
    end
    if def.jackpot then
        local jp = def.jackpot
        local enabled = DeviceEnabled(gs, jp)
        local a = gs.multiball and 1 or 0.4
        seg(jp.x1, jp.y1, jp.x2, jp.y1, 1, 0.85, 0.25, enabled and a or 0.18)
        seg(jp.x1, jp.y2, jp.x2, jp.y2, 1, 0.85, 0.25, enabled and a * 0.6 or 0.11)
    end
    if def.kickers then
        for i = 1, #def.kickers do
            local k = def.kickers[i]
            circ(k.x, k.y, k.r, 0.95, 0.55, 0.2, DeviceEnabled(gs, k) and 0.7 or 0.16)
        end
    end
    if def.posts then
        for i = 1, #def.posts do
            local p = def.posts[i]
            circ(p.x, p.y, p.r, 0.6, 0.6, 0.65, 0.8)
        end
    end
    for i = 1, #(gs.flippers or {}) do
        local f = gs.flippers[i]
        local tx = f.px + math.cos(f.angle) * f.length
        local ty = f.py + math.sin(f.angle) * f.length
        local enabled = f.enabled ~= false
        local active = enabled and math.abs((f.angle or 0) - (f.restAngle or 0)) > 0.08
        local r, g, b = 0.95, 0.82, 0.35
        if active then r, g, b = 1, 0.95, 0.55 end
        seg(f.px, f.py, tx, ty, r, g, b, enabled and 1 or 0.25)
        circ(f.px, f.py, 3, 1, 0.9, 0.4, enabled and 1 or 0.25)
        circ(tx, ty, f.radius, r, g, b, enabled and 0.7 or 0.18)
    end
    for i = 1, #(gs.balls or {}) do
        local ball = gs.balls[i]
        if ball and ball.active then
            circ(ball.x, ball.y, ball.r, 0.95, 0.95, 1, ball.locked and 0.45 or 1)
            if not ball.locked then
                local sp = math.sqrt((ball.vx or 0) ^ 2 + (ball.vy or 0) ^ 2)
                if sp > 40 then
                    local s = 18 / sp
                    seg(ball.x, ball.y, ball.x - ball.vx * s, ball.y - ball.vy * s, 0.6, 0.85, 1, 0.55)
                end
            end
        end
    end
    local first = gs.balls and gs.balls[1]
    local speed = first and math.sqrt((first.vx or 0) ^ 2 + (first.vy or 0) ^ 2) or 0
    return {
        field = self._fieldFrame, scale = WS(), ring = AssetGet("fx", "ring"),
        segs = segs, circs = circs,
        info = { speed = speed, substeps = gs.lastSubsteps or 1, lastHitId = gs.debug and gs.debug.lastHitId or nil },
    }
end

function R:_CreateFx()
    local field = self._fieldFrame
    if not field then return end
    self._fxLayer = CreateFrame("Frame", nil, field)
    self._fxLayer:SetAllPoints(field)
    self._fxLayer:SetFrameLevel(field:GetFrameLevel() + 12)
    self._fxCirc = {}
    self._fxUsedCirc = 0
    self._popFS = {}
    self._trail = {}
    self._pops = {}
    self._rings = {}
    self._shakeT = 0
    self._eyePulseT = 0
    self._jackpotPulseT = 0
    self._multiballPulseT = 0
    self._shakeAmp = 0
    self._bannerT = 0
    local banner = field:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    banner:SetPoint("TOP", field, "TOP", 0, -18)
    banner:SetTextColor(0.95, 0.8, 1)
    banner:Hide()
    self._bannerFS = banner
end

function R:_Shake(amp)
    local S = ArcadiaNexus.DMP_Settings
    if S and S:Get("reducedMotion") then return end
    self._shakeAmp = math.max(self._shakeAmp or 0, amp or 1.2)
    self._shakeT = 0.18
end

function R:_FindId(list, id)
    if not list then return nil end
    for i = 1, #list do
        if list[i].id == id then return list[i] end
    end
    return nil
end

function R:OnFx(act, gs)
    local Fx = ArcadiaNexus.DMP_Fx
    if not Fx or not act then return end
    local S = ArcadiaNexus.DMP_Settings
    local reduced = S and S:Get("reducedMotion")
    local L = Loc()
    local def = gs and gs.def
    local t = act.type
    if t == "bumper_hit" then
        local b = self:_FindId(def and def.bumpers, act.id)
        if b then
            if not reduced then self._rings[#self._rings + 1] = Fx.Ring(b.x, b.y, 0.75, 0.45, 1) end
            self._pops[#self._pops + 1] = Fx.Popup(b.x, b.y - 16, "+" .. tostring(act.score or 0), 1, 0.85, 0.5)
        end
        self:_Shake(1.6)
    elseif t == "sling_hit" then
        self:_Shake(1.4)
    elseif t == "target_hit" then
        local tg = self:_FindId(def and def.targets, act.id)
        if tg and not reduced then
            self._rings[#self._rings + 1] = Fx.Ring(tg.x, tg.y, 1, 0.8, 0.3)
        end
    elseif t == "flipper_hit" then
        -- swipe is the brighter flipper in debug
    elseif t == "kickback" or t == "outlane_save" or t == "shield_save" then
        self:_Shake(2.2)
        local ball = gs and gs.balls and gs.balls[1]
        if ball then
            self._pops[#self._pops + 1] = Fx.Popup(ball.x, ball.y, L.lbl_kickback or "Save", 0.4, 1, 0.5)
        end
    elseif t == "mission_start" then
        if not reduced then self._rollT = CFG.roll_time end
        self._bannerT = Fx.BANNER_TTL
        if self._bannerFS then
            self._bannerFS:SetText(L["dmp_" .. (act.id or "")] or act.id or "")
            self._bannerFS:Show()
        end
    elseif t == "mission_complete" then
        self._cheerT = CFG.cheer_time
        self._doneT, self._doneId = CFG.done_time, act.id
        self._bannerT = Fx.BANNER_TTL
        if self._bannerFS then
            self._bannerFS:SetText((L["dmp_" .. (act.id or "")] or L.lbl_mission or "Mission") .. "!")
            self._bannerFS:Show()
        end
        self:_Shake(1.2)
    elseif t == "multiball_start" then
        self._cheerT = CFG.cheer_time
        self._multiballPulseT = 1.15
        self._eyePulseT = (def and def.theme == "darkmoon") and 0.95 or 0
        self._bannerT = Fx.BANNER_TTL
        if self._bannerFS then
            self._bannerFS:SetText(L.dmp_multiballs or "Multiball")
            self._bannerFS:Show()
        end
        self:_Shake(2.4)
    elseif t == "jackpot" or t == "super_jackpot" then
        self._cheerT = CFG.cheer_time
        self._jackpotPulseT = (t == "super_jackpot") and 1.15 or 0.72
        self._eyePulseT = (def and def.theme == "darkmoon") and self._jackpotPulseT or 0
        self._bannerT = Fx.BANNER_TTL * 0.7
        if self._bannerFS then
            self._bannerFS:SetText(t == "super_jackpot" and (L.dmp_super_jackpot or "Super Jackpot") or (L.dmp_jackpots or "Jackpot"))
            self._bannerFS:Show()
        end
        self:_Shake(1.8)
    elseif t == "powerup" then
        self._bannerT = Fx.BANNER_TTL * 0.8
        if self._bannerFS then
            self._bannerFS:SetText(L["dmp_power_" .. tostring(act.id or "")] or act.id or (L.lbl_mission or "Bonus"))
            self._bannerFS:Show()
        end
    end
end

function R:_DrawFx(gs, dt)
    local Fx = ArcadiaNexus.DMP_Fx
    local S = ArcadiaNexus.DMP_Settings
    local reduced = S and S:Get("reducedMotion")
    dt = dt or 0
    if self._shakeT and self._shakeT > 0 then
        self._shakeT = self._shakeT - dt
        if self._shakeT < 0 then self._shakeT = 0 end
    end
    local ox, oy = 0, 0
    if Fx then
        ox, oy = Fx.ShakeOffset(self._shakeT, self._shakeAmp)
    end
    if self._fieldFrame then
        self._fieldFrame:ClearAllPoints()
        self._fieldFrame:SetPoint("CENTER", self._canvas, "CENTER", ox, oy)
    end
    if self._bannerT and self._bannerT > 0 then
        self._bannerT = self._bannerT - dt
        if self._bannerT <= 0 and self._bannerFS then self._bannerFS:Hide() end
    end
    for _, key in ipairs({ "_eyePulseT", "_jackpotPulseT", "_multiballPulseT" }) do
        if self[key] and self[key] > 0 then self[key] = math.max(0, self[key] - dt) end
    end
    if not self._fxLayer then return end
    if Fx then
        Fx.TickList(self._pops, dt)
        Fx.TickList(self._rings, dt)
    end
    self._trail = self._trail or {}
    if gs and not reduced and Fx then
        for i = 1, #gs.balls do
            local b = gs.balls[i]
            if b and b.active and not b.locked then
                Fx.PushTrail(self._trail, b.x, b.y)
            end
        end
    else
        self._trail = {}
    end
    self._fxUsedCirc = 0
    self._fxLayer:Show()
    local function fxCirc(x, y, rad, r, g, b, a, path, useMask)
        self._fxUsedCirc = self._fxUsedCirc + 1
        local tex = Acquire(self._fxCirc, self._fxUsedCirc, self._fxLayer)
        tex:SetTexture(path or WHITE)
        if tex.SetTexCoord then tex:SetTexCoord(0, 1, 0, 1) end
        if useMask and not tex._dmpMask and self._fxLayer.CreateMaskTexture and tex.AddMaskTexture then
            local mask = self._fxLayer:CreateMaskTexture()
            mask:SetTexture(MASK_TEX, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(tex)
            tex:AddMaskTexture(mask)
            tex._dmpMask = mask
        end
        tex:ClearAllPoints()
        local s = WS()
        tex:SetSize(rad * 2 * s, rad * 2 * s)
        tex:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", x * s, -y * s)
        tex:SetVertexColor(r, g, b, a or 0.7)
    end
    if not reduced and gs and self._jackpotPulseT and self._jackpotPulseT > 0 and gs.def and gs.def.jackpot then
        local jp = gs.def.jackpot
        local u = self._jackpotPulseT / 1.15
        fxCirc((jp.x1 + jp.x2) * 0.5, (jp.y1 + jp.y2) * 0.5, 14 + (1 - u) * 20, 1.0, 0.72, 0.30, u * 0.8, AssetGet("fx", "glow"), false)
    end
    if not reduced and gs and self._multiballPulseT and self._multiballPulseT > 0 and gs.def and gs.def.bumpers then
        local u = self._multiballPulseT / 1.15
        for i = 1, #gs.def.bumpers do
            local b = gs.def.bumpers[i]
            fxCirc(b.x, b.y, b.r + 10 + (1 - u) * 10, 0.70, 0.48, 1.0, u * 0.45, AssetGet("fx", "ring"), false)
        end
    end
    if not reduced then
        for i = 1, #self._trail do
            local p = self._trail[i]
            local a = i / #self._trail * 0.35
            fxCirc(p.x, p.y, 3, 0.7, 0.55, 1, a, WHITE, true)
        end
        local ringPath = AssetGet("fx", "ring")
        for i = 1, #self._rings do
            local ring = self._rings[i]
            local u = ring.t / (Fx and Fx.RING_TTL or 0.28)
            fxCirc(ring.x, ring.y, 10 + (1 - u) * 14, ring.r, ring.g, ring.b, 0.7 * u, ringPath, false)
        end
    end
    for i = 1, #self._pops do
        local p = self._pops[i]
        local fs = self._popFS[i]
        if not fs then
            fs = self._fxLayer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            self._popFS[i] = fs
        end
        local u = p.t / (Fx and Fx.POPUP_TTL or 0.75)
        local s = WS()
        fs:ClearAllPoints()
        fs:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", p.x * s, -((p.y - (1 - u) * 18) * s))
        fs:SetText(p.text)
        fs:SetTextColor(p.r, p.g, p.b, 0.2 + u * 0.8)
        fs:Show()
    end
    for i = #self._pops + 1, #self._popFS do
        self._popFS[i]:Hide()
    end
    for i = self._fxUsedCirc + 1, #self._fxCirc do
        self._fxCirc[i]:Hide()
    end
end

function R:_HideEye()
    if self._eyeSclera then self._eyeSclera:Hide() end
    if self._eyePupil then self._eyePupil:Hide() end
    if self._eyeLid then self._eyeLid:Hide() end
end

function R:_TickEye(dt)
    if self.state ~= "PLAYING" then
        self:_HideEye()
        return
    end
    local sclera, pupil, lid = self._eyeSclera, self._eyePupil, self._eyeLid
    if not sclera or not pupil or not lid then return end
    dt = dt or 0
    local S = ArcadiaNexus.DMP_Settings
    local reduced = S and S:Get("reducedMotion")
    self._eyeWanderT = (self._eyeWanderT or 0) - dt
    if self._eyeWanderT <= 0 then
        self._eyeWanderT = 1.15 + (math.random() * 2.4)
        if math.random() < 0.3 then
            self._eyeTx, self._eyeTy = 0, 0
        else
            local ang = math.random() * 6.283185
            local mag = 0.2 + math.random() * 0.65
            self._eyeTx = math.cos(ang) * mag
            self._eyeTy = math.sin(ang) * mag * 0.5
        end
    end
    local k = 1 - math.exp(-(dt) * (reduced and 2.2 or 5.8))
    self._eyeLookX = (self._eyeLookX or 0) + ((self._eyeTx or 0) - (self._eyeLookX or 0)) * k
    self._eyeLookY = (self._eyeLookY or 0) + ((self._eyeTy or 0) - (self._eyeLookY or 0)) * k
    self._eyeBlinkT = (self._eyeBlinkT or 2.5) - dt
    if self._eyeBlinkT <= 0 then
        self._eyeBlinkT = 2.0 + math.random() * 3.8
        self._eyeBlink = 1
    end
    if (self._eyeBlink or 0) > 0 then
        self._eyeBlink = self._eyeBlink - dt / (reduced and 0.28 or 0.15)
        if self._eyeBlink < 0 then self._eyeBlink = 0 end
    end
    local close = 0
    if (self._eyeBlink or 0) > 0 then
        close = math.sin((1 - self._eyeBlink) * math.pi)
    end
    local s = WS()
    local pulse = math.min(1, self._eyePulseT or 0)
    local eyeScale = 1 + pulse * 0.16
    sclera:Show()
    sclera:ClearAllPoints()
    sclera:SetSize(CFG.eye_s * s * eyeScale, CFG.eye_s * s * eyeScale)
    sclera:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", CFG.eye_x * s, -CFG.eye_y * s)
    local ox = self._eyeLookX * 6.5 * s * (1 - close * 0.85)
    local oy = self._eyeLookY * 5.5 * s * (1 - close * 0.85)
    pupil:Show()
    pupil:ClearAllPoints()
    pupil:SetSize(CFG.eye_s * 0.42 * s * eyeScale, CFG.eye_s * 0.42 * s * eyeScale)
    pupil:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", CFG.eye_x * s + ox, -(CFG.eye_y * s + oy))
    pupil:SetAlpha(1 - close * 0.92)
    lid:Show()
    lid:ClearAllPoints()
    local lidH = CFG.eye_s * s * (0.18 + 0.82 * close)
    lid:SetSize(CFG.eye_s * s * eyeScale, lidH * eyeScale)
    lid:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", CFG.eye_x * s, -CFG.eye_y * s)
    lid:SetAlpha(0.25 + close * 0.75)
end

function R:UpdateView(gs, dt)
    self:_TickBarker(gs, dt or 0)
    self:_TickBoard(dt or 0)
    self:UpdateHUD(gs)
    self:_DrawSprites(gs)
    self:_DrawTextFields(gs)
    self:_DrawFx(gs, dt or 0)
    self:_TickEye(dt or 0)
    if self._tiltOv then
        if gs and gs.tilted then
            if self._tiltFS then
                self._tiltFS:SetText((Loc().state_tilt or "TILT"))
            end
            self._tiltOv:Show()
        else
            self._tiltOv:Hide()
        end
    end
end

ArcadiaNexus.RegisterGame({ save = { slots = 3 },
    id        = "DARKMOON_PINBALL",
    label     = "Darkmoon Pinball",
    renderer  = "DMP_Renderer",
    engine    = "DMP_Engine",
    container = "_dmpContainer",
    category  = "ARCADE",
    logo      = "Interface\\AddOns\\ArcadiaNexus\\Games\\DarkmoonPinball\\assets\\logo\\logo_dp",
    xp        = 10,
    -- Gamepad (Roadmap 1.5, Schritt 6): dieselben Befehle wie die Tastatur (E:HandleKey, eigenes Token je Taste).
    -- Abschuss gehalten: Loslassen schießt (wie die Leertaste).
    input = {
        actions = {
            { id = "FLIP_LEFT",   key = "LEFT",  pad = "PADLSHOULDER", hold = true, labelKey = "pad_action_flip_left" },
            { id = "FLIP_RIGHT",  key = "RIGHT", pad = "PADRSHOULDER", hold = true, labelKey = "pad_action_flip_right" },
            { id = "LAUNCH",      key = "SPACE", pad = "PAD1",         hold = true, labelKey = "pad_action_plunger" },
            { id = "NUDGE_LEFT",  key = "Q",     pad = "PADDLEFT",     labelKey = "pad_action_nudge_left" },
            { id = "NUDGE_RIGHT", key = "E",     pad = "PADDRIGHT",    labelKey = "pad_action_nudge_right" },
            { id = "NUDGE_UP",    key = "W",     pad = "PADDUP",       labelKey = "pad_action_nudge_up" },
            { id = "PAUSE",       key = "P",     pad = "PADFORWARD",   labelKey = "pad_action_pause" },
        },
        send = function(key, down)
            local E = ArcadiaNexus.DMP_Engine
            local command = ({ LEFT = "LEFT_DOWN", RIGHT = "RIGHT_DOWN", SPACE = "LAUNCH", Q = "NUDGE_LEFT",
                E = "NUDGE_RIGHT", W = "NUDGE_UP", P = "PAUSE" })[key]
            if not (command and E) then return end
            if down then E:HandleKey(command, "PAD:" .. key) else E:HandleKey("RELEASE", "PAD:" .. key) end
        end,
    },
})

function R:_SyncTableControl()
    local E=ArcadiaNexus.DMP_Engine
    if self._tableDropdown then
        self._tableDropdown:RefreshDisplay()
        self._tableDropdown:SetEnabled(not E or E.state~="PLAYING" and E.state~="PAUSED")
    end
end
function R:_CreateSlotMenu()
    local A=ArcadiaNexus; local S=A.DMP_Settings; local L=Loc()
    self._slotMenu=A.UI.CreateSaveSlotMenu({parent=self._canvas,maxSlots=3,L=L,title=L.menu_title,
        loadSlot=function(slot) return S:LoadSlot(slot) end,deleteSlot=function(slot) S:DeleteSlot(slot) end,
        formatInfo=function(save)
            local def=A.DMP_TableRegistry._byId[save.tableId]
            return (def and L[def.labelKey] or save.tableId or "?").." / "..FormatScore(save.score or 0)
        end,
        isPaused=function(save) return type(save)=="table" end,
        onNewGame=function(slot) A.DMP_Engine:StartGame({mode="new",slot=slot}) end,
        onContinue=function(slot) A.DMP_Engine:StartGame({mode="continue",slot=slot}) end})
end
function R:EnterSlotMenu()
    self:EnterIdleState(); self.state="MENU"
    if self._logoTex then self._logoTex:Hide() end
    if self._startBtn then self._startBtn:Hide() end
    if self._tableDdAnchor then self._tableDdAnchor:Hide() end
    if self._slotMenu then self._slotMenu:Show() end
end
function R:ShowInvalidSave()
    local L=Loc(); local UI=ArcadiaNexus.UI
    UI.ShowChoicePopup({parent=self.frame,title=L.invalid_save,body=L.invalid_save_body,
        buttons={{label=L.btn_continue,onClick=function() UI.HideChoicePopup(self.frame) end}}})
end

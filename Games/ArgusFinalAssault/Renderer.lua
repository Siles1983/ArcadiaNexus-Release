local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Renderer (Phase 1b, technischer Prototyp mit Platzhaltern)
    Games/ArgusFinalAssault/Renderer.lua

    Umsetzungsvertrag §8: Spielfeld-Frame mit Ebenen-Frames (Gegner, Spielerschüsse, Spieler, Gegnerprojektile oben,
    Hitbox), je Ebene ein Textur-Pool (AFA_SpritePool), Interpolation zwischen vorletztem und letztem
    Simulationszustand (alpha aus dem Stepper). Der Renderer liest den Simulationszustand und schreibt nie zurück;
    Eingaben gehen über AFA_Input an die Engine.

    Phase 1b: Feld, HUD-Spalten, Banner und Overlays (Start, Pause, Ergebnis) liegen hier; Field/HUD/Parallax/Effects/
    BossView/Hangar/MapView als eigene Dateien folgen mit Phase 3/4 (Umsetzungsvertrag §3.1).
    Phase 4.2: Slot-Menü (UI.CreateSaveSlotMenu), „Neu“ fragt die Schwierigkeit.
    Phase 4.4: Idle → Slot-Menü → Kapitelkarte (Render/MapView.lua) → Briefing (Render/Briefing.lua) → Level →
    Ergebnis (Weiter, Karte, Wiederholen, Beenden) → Karte. Aufgeben im Level führt zur Karte.
    Phase 9.5: Nach dem Sieg in L20 zuerst der Abspann (Render/Credits.lua), dann der Ergebnisdialog.
    Phase 4.5: Hangar (Render/Hangar.lua) von der Karte und aus dem Ergebnisdialog; zurück führt zur Karte.
    Phase 4.3: Ergebnis über UI.ShowArcadeResult (Punkte, Sternkriterien, Argunit, XP, Freischaltungen, Hinweise
    „nicht bestenlistenfähig“ und „wird nachgebucht“). Pause-Menü mit Fortsetzen, Neustart und Aufgeben; Neustart,
    Aufgeben und Verlassen im Level fragen nach (der Versuch verfällt ohne Buchung, Umsetzungsvertrag §10.5).
    Das Slot-Menü bucht offene Ergebnisse nach (E:RetryPending).
]]

local A = _G.ArcadiaNexus
local R = A.AFA_Renderer
local CFG = R.CFG
local GAME_ID = "ARGUSASSAULT"

R.state = "IDLE"

local function Loc() return A.GetLocaleTable(GAME_ID) end
local function Engine() return A.AFA_Engine end
local function Now() return GetTime and GetTime() or 0 end

-- ============================================================
-- Aufbau
-- ============================================================
function R:Init()
    self:CreateMainFrame()
    if not self.frame then return end
    self:_CreateField()
    self:_CreateHud()
    self:_CreateOverlays()
    self:_CreateControls()
    A.AFA_Input:Attach(self._canvas)

    self.frame:SetScript("OnHide", function()
        if R.state == "BRIEFING" then R:CancelBriefing() end
        A.GameSession:HandleRendererHide(GAME_ID, Engine(), function(E)
            if E.sim then return E:StopGame() end
        end)
    end)

    local Bus = A.Engine
    Bus:On("AFA_GAME_STARTED", function() R:OnGameStarted() end)
    Bus:On("AFA_GAME_STOPPED", function() R:OnGameStopped() end)
    Bus:On("AFA_PAUSED", function(reason) R:OnPaused(reason) end)
    Bus:On("AFA_RESUME_BLOCKED", function(reason) R:SetPauseReason(reason) end)
    Bus:On("AFA_RESUMED", function() R:OnResumed() end)
    Bus:On("AFA_RESULT", function(res) R:OnResult(res) end)
    self:EnterIdleState()
end

function R:CreateMainFrame()
    if self.frame then return end
    local UI = A.UI
    local panel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not panel then return end
    local viewport = UI.CreateGameViewport(panel, {
        outerName = "ArcadiaNexus_AFA_Container", designW = CFG.design_w, designH = CFG.design_h,
    })
    viewport.outer:Hide()
    self.frame, self._canvas = viewport.outer, viewport.canvas
    A._afaContainer = viewport.outer
end

--- Fenster (Remaster §4): gemalter Rahmen 620 × 514 über dem Feld, seine Öffnung ist das Spielfeld. Kopfband und
--- Spalten sind nur Lagen für die Anzeigen (Render/Hud.lua).
function R:_CreateWindow()
    local W = CFG.window
    local win = CreateFrame("Frame", nil, self._canvas)
    win:SetSize(W.w, W.h)
    win:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    local art = win:CreateTexture(nil, "ARTWORK")
    art:SetAllPoints(win)
    art:SetTexture(A.AFA_Media.Get(W.asset).path)
    self._window, self._windowArt, self._windowParts = win, art, {}
    for _, name in ipairs({ "head", "left", "right" }) do
        local part, f = W[name], CreateFrame("Frame", nil, win)
        f:SetSize(part[3], part[4])
        f:SetPoint("TOPLEFT", win, "TOPLEFT", part[1], -part[2])
        self._windowParts[name] = f
    end
    return win
end

local function Layer(parent, level)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f:SetFrameLevel(level)
    return f
end

function R:_CreateField()
    local Rules = A.AFA_Data.Rules
    self.k = CFG.field_h / Rules.fieldH
    local w, h = Rules.fieldW * self.k, Rules.fieldH * self.k
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(w, h)
    field:SetPoint("TOPLEFT", self:_CreateWindow(), "TOPLEFT", CFG.window.field[1], -CFG.window.field[2])
    field:SetClipsChildren(true)
    self._fw, self._fh = w, h
    local bg = field:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(field)
    bg:SetColorTexture(unpack(CFG.bg_color))
    self._field = field

    local base = field:GetFrameLevel()
    local SP = A.AFA_SpritePool
    -- Wackeln (3.5): alle Feldebenen hängen an einem Träger, der versetzt wird; Feld und Eingabe bleiben fest
    local shaker = CreateFrame("Frame", nil, field)
    shaker:SetAllPoints(field)
    self._shaker, self._shakeX, self._shakeY = shaker, 0, 0
    self.layers = {
        far         = Layer(shaker, base + 1),       -- L0 ferne Ebene + Einzelstück (3.2)
        mid         = Layer(shaker, base + 2),       -- L1 Nebel/Wolken
        props       = Layer(shaker, base + 3),       -- L2 Deko
        back        = Layer(shaker, base + 4),       -- Hindernisse, Boss (3.4)
        enemies     = Layer(shaker, base + 5),
        playerShots = Layer(shaker, base + 6),
        player      = Layer(shaker, base + 7),
        fx          = Layer(shaker, base + 8),
        enemyShots  = Layer(shaker, base + 9),
        hitbox      = Layer(shaker, base + 10),
    }
    self.pools = {
        props       = SP.New(self.layers.props, "ARTWORK"),
        groundWreck = SP.New(self.layers.back, "ARTWORK", -5),      -- Wracks der Bodenziele (6.3)
        ground      = SP.New(self.layers.back, "ARTWORK", -4),      -- Bodenziele: Plattform (6.3)
        groundTop   = SP.New(self.layers.back, "ARTWORK", -3),      -- Drehturm auf der Plattform (6.3)
        groundFlash = SP.New(self.layers.back, "ARTWORK", -2),      -- Trefferblitz Bodenziele (6.3)
        obstacles   = SP.New(self.layers.back, "ARTWORK", -1),      -- Asteroiden (3.4)
        back        = SP.New(self.layers.back, "ARTWORK"),          -- Boss-Rumpf
        bossCore    = SP.New(self.layers.back, "ARTWORK", 1),
        bossCannons = SP.New(self.layers.back, "ARTWORK", 2),
        bossDamage  = SP.New(self.layers.back, "ARTWORK", 3),
        backFlash   = SP.New(self.layers.back, "ARTWORK", 4),       -- Trefferblitz Boss/Hindernisse
        portals     = SP.New(self.layers.back, "ARTWORK", 5),       -- Portalwirbel FX-08 (6.4, additiv)
        fxUnder     = SP.New(self.layers.fx, "ARTWORK", -1),    -- Glow unter Explosionen, Vorwarnung (3.5)
        fx          = SP.New(self.layers.fx, "ARTWORK"),        -- Explosionen, Partikel, Funken, Ringe (3.5)
        fxOver      = SP.New(self.layers.fx, "ARTWORK", 1),     -- Lichtwelle (3.5)
        enemyGlow   = SP.New(self.layers.enemyShots, "ARTWORK", -1),  -- Glow-Unterlage, Erscheinungsblitz (3.5)
        lasers      = SP.New(self.layers.enemyShots, "ARTWORK", -2),  -- Gegnerlaser und Vorwarnlinie (8.4, additiv)
        enemies     = SP.New(self.layers.enemies, "ARTWORK"),
        enemyFlash  = SP.New(self.layers.enemies, "ARTWORK", 1),     -- Trefferblitz (3.3)
        pickups     = SP.New(self.layers.enemies, "ARTWORK", 2),     -- Power-up-Kapseln (3.3)
        beams       = SP.New(self.layers.playerShots, "ARTWORK", -1),-- Lichtkanone, Naaru-Strahl (3.3)
        playerShots = SP.New(self.layers.playerShots, "ARTWORK"),
        playerUnder = SP.New(self.layers.player, "ARTWORK", -1),     -- Triebwerk (3.3)
        player      = SP.New(self.layers.player, "ARTWORK"),
        playerOver  = SP.New(self.layers.player, "ARTWORK", 1),      -- Module, Beschädigung (3.3)
        playerGlow  = SP.New(self.layers.player, "ARTWORK", 2),      -- Matrixkern, Trefferblitz, Schild (3.3)
        enemyShots  = SP.New(self.layers.enemyShots, "ARTWORK"),
        hitbox      = SP.New(self.layers.hitbox, "OVERLAY"),
    }
    local flash = self.layers.fx:CreateTexture(nil, "OVERLAY")
    flash:SetAllPoints(field)
    flash:SetColorTexture(CFG.hit_flash[1], CFG.hit_flash[2], CFG.hit_flash[3], 1)
    flash:SetAlpha(0)
    self._flash = flash

    A.AFA_Backdrop:Create(self.layers, self.pools.props)
    self._window:SetFrameLevel(base + 15)                   -- Rahmen über allen Feldebenen, unter den Anzeigen

    -- Menühintergrund AFA-UI-03 (3.2): nur Idle/Slots, füllt das Feld
    local mb = field:CreateTexture(nil, "BACKGROUND", nil, 1)
    mb:SetAllPoints(field)
    mb:Hide()
    self._menuBg = mb
    A.AFA_Input:AttachMouse(field)
end

local function Text(parent, template, point, rel, relPoint, x, y)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormal")
    fs:SetPoint(point, rel, relPoint, x or 0, y or 0)
    return fs
end

-- HUD (Spalten, Boss-Balken, Banner): Render/Hud.lua (Phase 3.6)

local function Panel(parent, w, h)
    local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    p:SetSize(w, h)
    p:SetPoint("CENTER", parent, "CENTER", 0, 20)
    p:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    p:SetBackdropColor(0.02, 0.03, 0.08, 0.92)
    p:SetBackdropBorderColor(0.5, 0.6, 0.95, 1)
    p:Hide()
    return p
end
R.Panel = Panel                         -- auch für Render/Briefing.lua

function R:_CreateOverlays()
    local L, UI, field = Loc(), A.UI, self._field
    local host = CreateFrame("Frame", nil, self._canvas)
    host:SetAllPoints(field)
    host:SetFrameLevel(field:GetFrameLevel() + 30)
    self._overlayHost = host

    local idle = CreateFrame("Frame", nil, host)
    idle:SetAllPoints(host)
    self._logoTex = UI.CreateGameLogo(idle, CFG.media.logo, { w = 300, h = 300, x = 0, y = 70 })
    local it = Text(idle, "GameFontHighlight", "TOP", idle, "CENTER", 0, -72)
    it:SetWidth(field:GetWidth() - 40)
    self._idle, self._idleText = idle, it
    idle:SetScript("OnShow", function() R:_RefreshIdleText() end)   -- auch bei Rückkehr aus den Einstellungen
    self:_RefreshIdleText()

    local pause = Panel(host, 340, 170)
    self._pauseTitle = Text(pause, "GameFontNormalLarge", "TOP", pause, "TOP", 0, -14)
    self._pauseTitle:SetText(L.pause_title)
    self._pauseReason = Text(pause, "GameFontHighlight", "TOP", self._pauseTitle, "BOTTOM", 0, -10)
    self._pauseReason:SetWidth(310)
    local ph = Text(pause, "GameFontDisableSmall", "BOTTOM", pause, "BOTTOM", 0, 12)
    ph:SetText(L.pause_hint)
    local resume = UI.CreateArcadiaButton(pause, L.btn_resume, 100, 26)
    resume:SetPoint("BOTTOM", pause, "BOTTOM", -106, 34)
    resume:SetScript("OnClick", function() Engine():Resume() end)
    local restart = UI.CreateArcadiaButton(pause, L.btn_restart, 100, 26)
    restart:SetPoint("BOTTOM", pause, "BOTTOM", 0, 34)
    restart:SetScript("OnClick", function() R:AskConfirm("restart") end)
    local quit = UI.CreateArcadiaButton(pause, L.btn_giveup, 100, 26)
    quit:SetPoint("BOTTOM", pause, "BOTTOM", 106, 34)
    quit:SetScript("OnClick", function() R:AskConfirm("quit") end)
    self._pause, self._pauseResume = pause, resume

    local countdown = Text(host, "GameFontNormalHuge", "CENTER", host, "CENTER", 0, 40)
    countdown:SetText(L.countdown)
    countdown:Hide()
    self._countdown = countdown

    self:_CreateDifficultyPanel(host)
end

--- Level verlassen und zurück zur Kapitelkarte des Slots (ohne Slot: Startbild).
function R:LeaveLevel()
    local E = Engine()
    local slot, level = E.activeSlot, E.sim and E.sim.level.index
    E:StopGame()
    if slot then self:ShowMap(slot, level) end
end

--- Fenster mit Feld und Anzeigen zeigen; Karte und Hangar blenden es aus.
function R:_ShowWindow(on)
    for _, key in ipairs({ "_window", "_field", "_hud" }) do
        local f = self[key]
        if f then
            if on then f:Show() else f:Hide() end
        end
    end
end

--- Alle Menüflächen (Startbild, Slots, Schwierigkeit, Karte, Briefing) ausblenden.
function R:_HideMenus()
    if self._idle then self._idle:Hide() end
    if self._slotMenu then self._slotMenu:Hide() end
    if self._diffPanel then self._diffPanel:Hide() end
    if self._map then self._map:Hide() end
    if self._hangar and self._hangar.panel:IsShown() then
        self._hangar.panel:Hide()
        if A.UI.HideChoicePopup then A.UI.HideChoicePopup(self._canvas) end
    end
    if self.state == "BRIEFING" or self._briefSlot then self:_CloseBriefing() end
    if self.state == "CREDITS" or self._creditsRes then self:_CloseCredits() end
    self:_ShowWindow(true)
end

-- ============================================================
-- Rückfragen im Level (§10.5: Neustart/Aufgeben/Verlassen verwerfen den Versuch ohne Buchung)
-- ============================================================
local function InLevel(E) return E.state == "PLAYING" or E.state == "PAUSED" or E.state == "COUNTDOWN" end

--- kind: "restart" | "quit". Hält das Spiel an und fragt; gilt nur für denselben Versuch (Sitzung + runId).
function R:AskConfirm(kind)
    local E, UI, L = Engine(), A.UI, Loc()
    if not InLevel(E) then return false end
    E:Pause("user")
    local sid, runId = E._sessionId, E.runId
    local function same()
        return E._sessionId == sid and E.runId == runId and E.state == "PAUSED"
    end
    UI.ShowChoicePopup({ parent = self._canvas, owner = { gameId = GAME_ID, sessionId = sid, identity = runId },
        title = L["confirm_" .. kind], body = L["confirm_" .. kind .. "_body"], buttons = {
            { label = kind == "restart" and L.btn_restart or L.btn_giveup, onClick = function()
                UI.HideChoicePopup(R._canvas)
                if not same() then return end
                if kind == "restart" then E:Restart() else R:LeaveLevel() end
            end },
            { label = L.btn_cancel, onClick = function() UI.HideChoicePopup(R._canvas) end },
        } })
    return true
end

--- Verlassen über den Hub (lifecycle.confirmExit): anhalten, fragen, dann GameRegistry.AcceptClose/DeclineClose.
function R:RequestExit()
    local E, UI, GR, L = Engine(), A.UI, A.GameRegistry, Loc()
    local sid, runId = E._sessionId, E.runId
    if not InLevel(E) then
        if GR and GR.AcceptClose then GR.AcceptClose(GAME_ID, sid) end
        return
    end
    E:Pause("user")
    if GR and GR.SetConfirmParent then GR.SetConfirmParent(GAME_ID, sid, self._canvas) end
    local function current()
        local owner = UI.ChoicePopupOwner and UI.ChoicePopupOwner(R._canvas)
        return not owner or (owner.sessionId == sid and owner.identity == runId)
    end
    UI.ShowChoicePopup({ parent = self._canvas, owner = { gameId = GAME_ID, sessionId = sid, identity = runId },
        title = L.confirm_exit, body = L.confirm_exit_body, buttons = {
            { label = L.btn_exit, onClick = function()
                if not current() then return end
                UI.HideChoicePopup(R._canvas)
                if E._sessionId == sid and GR and GR.AcceptClose then GR.AcceptClose(GAME_ID, sid, runId) end
            end },
            { label = L.btn_cancel, onClick = function()
                if not current() then return end
                UI.HideChoicePopup(R._canvas)
                if GR and GR.DeclineClose then GR.DeclineClose(GAME_ID, sid) end
            end },
        } })
end

-- ============================================================
-- Slots (4.2)
-- ============================================================
--- Kurzinfo eines Slots: Kapitel, Sterne, Schwierigkeit, Argunit; beschädigt wird angezeigt, nie gelöscht.
function R:FormatSlot(save)
    local L, S = Loc(), A.AFA_Settings
    if not S:ValidateSave(save) then return "|cffff6060" .. L.slot_corrupt .. "|r" end
    local lv = save.campaign.currentLevel
    local info = string.format(L.slot_info, math.ceil(lv / 4), A.CampaignProgress.TotalStars(save.campaign),
        S.LEVEL_COUNT * 3, L["diff_" .. save.difficulty], save.argunit)
    if save.dev then info = "|cffff8040[DEV]|r " .. info end
    return info
end

function R:_CreateSlotMenu()
    local UI, L, S = A.UI, Loc(), A.AFA_Settings
    self._slotMenu = UI.CreateSaveSlotMenu({
        parent = self._field, maxSlots = S.MAX_SLOTS, L = L, title = L.slot_title,
        loadSlot = function(slot) return S:LoadSlot(slot) end,
        deleteSlot = function(slot) S:DeleteSlot(slot) end,
        canContinue = function(save) return S:ValidateSave(save) end,
        formatInfo = function(save) return R:FormatSlot(save) end,
        onNewGame = function(slot) R:AskDifficulty(slot) end,
        onContinue = function(slot) R:StartSlot(slot) end,
    })
end

function R:ShowSlots()
    if Engine().sim then return end
    Engine():RetryPending()                     -- offene Ergebnisse zuerst (§10.5), dann die Slots anzeigen
    if not self._slotMenu then self:_CreateSlotMenu() end
    self:_HideMenus()
    A.AFA_Input:SetActive(false)
    self.state = "SLOTS"
    self._slotMenu:Refresh()
    self._slotMenu:Show()
    self:_RefreshButtons()
end

--- Fortsetzen / neuer Slot: zur Kapitelkarte (ein Level startet erst über Karte und Briefing).
function R:StartSlot(slot)
    return self:ShowMap(slot)
end

--- „Neu“: Schwierigkeit wählen (danach fest, O-07). Abbrechen lässt den Slot unverändert.
function R:_CreateDifficultyPanel(host)
    local L, UI = Loc(), A.UI
    local p = Panel(host, 340, 200)
    p:SetFrameLevel(host:GetFrameLevel() + 20)
    local title = Text(p, "GameFontNormalLarge", "TOP", p, "TOP", 0, -14)
    title:SetText(L.newslot_title)
    local body = Text(p, "GameFontHighlightSmall", "TOP", title, "BOTTOM", 0, -8)
    body:SetWidth(310)
    body:SetText(L.newslot_body)
    self._diffButtons = {}
    for i, d in ipairs(A.AFA_Settings.DIFFICULTIES) do
        local b = UI.CreateArcadiaButton(p, L["diff_" .. d], 96, 26)
        b:SetPoint("BOTTOM", p, "BOTTOM", (i - 2) * 104, 50)
        b:SetScript("OnClick", function() R:CreateSlot(d) end)
        self._diffButtons[d] = b
    end
    local cancel = UI.CreateArcadiaButton(p, L.btn_cancel, 120, 24)
    cancel:SetPoint("BOTTOM", p, "BOTTOM", 0, 14)
    cancel:SetScript("OnClick", function() R:ShowSlots() end)
    self._diffPanel = p
end

function R:AskDifficulty(slot)
    self._newSlot = slot
    self.state = "NEWSLOT"
    if self._slotMenu then self._slotMenu:Hide() end
    self._diffPanel:Show()
end

function R:CreateSlot(difficulty)
    local slot = self._newSlot
    self._diffPanel:Hide()
    if not slot or not A.AFA_Settings:CreateSlot(slot, difficulty) then return self:ShowSlots() end
    self._newSlot = nil
    return self:StartSlot(slot)
end

function R:_CreateControls()
    local L, UI = Loc(), A.UI
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    self._startBtn = UI.CreateArcadiaButton(bar.frame, L.btn_start, 144, 32)
    self._startBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    self._startBtn:SetScript("OnClick", function()
        local E = Engine()
        if InLevel(E) then R:AskConfirm("quit")
        elseif E.sim then R:LeaveLevel()
        elseif R.state == "BRIEFING" then R:CancelBriefing()
        elseif R.state == "HANGAR" then R:LeaveHangar()
        elseif R.state == "MAP" then R:ShowSlots()
        elseif R.state == "SLOTS" or R.state == "NEWSLOT" then R:EnterIdleState()
        else R:ShowSlots() end
    end)
    self._pauseBtn = UI.CreateArcadiaButton(bar.frame, L.btn_pause, 144, 32)
    self._pauseBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[3], bar.y.button)
    self._pauseBtn:SetScript("OnClick", function()
        local E = Engine()
        if E.state == "PAUSED" then E:Resume() else E:Pause("user") end
    end)
end

-- ============================================================
-- Zustände
-- ============================================================
function R:_RefreshButtons()
    local L, E = Loc(), Engine()
    if not self._startBtn then return end
    local inMenu = self.state == "SLOTS" or self.state == "NEWSLOT" or self.state == "MAP" or self.state == "BRIEFING"
        or self.state == "HANGAR"
    self._startBtn:SetLabel(E.sim and L.btn_stop or (inMenu and L.btn_back) or L.btn_start)
    self._pauseBtn:SetLabel(E.state == "PAUSED" and L.btn_resume or L.btn_pause)
    if E.state == "PLAYING" or E.state == "PAUSED" or E.state == "COUNTDOWN" then
        self._pauseBtn:Enable()
    else
        self._pauseBtn:Disable()
    end
end

function R:_ReleaseSprites()
    -- Szene verlassen: Dateien lösen (Phase 3.1, Assetvertrag §7, PR-11)
    for _, pool in pairs(self.pools or {}) do pool:Flush() end
    if self.pools then A.AFA_Backdrop:Leave() end
    A.AFA_Actors:Reset()
    A.AFA_BossView:Reset()
    A.AFA_ZoneView:Flush()
    if self._flash then self._flash:SetAlpha(0) end
    if self._banner then self._banner:SetAlpha(0) end
    self:_HudLeave()
    A.AFA_Fx:Reset(nil)
    self._lastDraw = nil
    self:_ApplyShake(0, 0)
end

--- Startbild: Steuerung mit der gewählten Schussauslösung (Einstellung fireMode).
function R:_RefreshIdleText()
    if not self._idleText then return end
    local L = Loc()
    self._idleText:SetText(string.format(L.idle_text, L["idle_fire_" .. A.AFA_Settings:Get("fireMode")]))
end

function R:EnterIdleState()
    self:_HideMenus()
    self.state = "IDLE"
    self:_ReleaseSprites()
    self:_RefreshIdleText()
    if self._idle then self._idle:Show() end
    self:_ShowMenuBg(true)
    if self._pause then self._pause:Hide(); self._countdown:Hide() end
    if self._field then A.UI.HideArcadeResult(self._field) end
    if self._slotMenu then self._slotMenu:Hide() end
    if self._diffPanel then self._diffPanel:Hide() end
    if self._hudCache then
        for k in pairs(self._hudFS) do self:_SetHud(k, "–") end
    end
    self:_RefreshButtons()
end

--- Menühintergrund setzen bzw. lösen (Ladeumfang „nur Idle und Menüs“, Assetvertrag §7).
function R:_ShowMenuBg(on)
    local mb = self._menuBg
    if not mb then return end
    if on then
        local c = CFG.menu_bg
        mb:SetTexture(A.AFA_Media.Get(c.asset).path)
        mb:SetVertexColor(c.shade, c.shade, c.shade, 1)
        mb:Show()
    else
        mb:SetTexture(nil)
        mb:Hide()
    end
    -- Logo gehört zum Ladeumfang „Idle und Menüs“: im Menü setzen und zeigen, im Level lösen
    -- (UI.CreateGameLogo legt es versteckt an).
    local logo = self._logoTex
    if logo then
        if on then
            logo:SetTexture(CFG.media.logo)
            logo:Show()
        else
            logo:SetTexture(nil)
            logo:Hide()
        end
    end
end

function R:OnGameStarted()
    self.state = "PLAYING"
    self:_ShowMenuBg(false)
    local sim = Engine().sim
    if sim and self.pools then A.AFA_Backdrop:Enter(sim.level) end
    self._idle:Hide(); self._pause:Hide(); self._countdown:Hide()
    A.UI.HideArcadeResult(self._field)
    self:_HideMenus()
    self.state = "PLAYING"
    self._flashUntil = 0
    self:_RadioReset()
    A.AFA_Input:SetActive(true)
    self:_RefreshButtons()
end

function R:OnGameStopped()
    A.AFA_Input:SetActive(false)
    self:EnterIdleState()
end

--- Grund im Pausefenster; auch wenn „Fortsetzen“ gerade nicht geht (Audit 1.3.0, N-031).
function R:SetPauseReason(reason)
    self._pauseReason:SetText(Loc()["pause_" .. tostring(reason)] or Loc().pause_user)
end

function R:OnPaused(reason)
    self.state = "PAUSED"
    self:SetPauseReason(reason)
    self._pause:Show()
    self._countdown:Hide()
    self:_RefreshButtons()
end

function R:OnResumed()
    self.state = "PLAYING"
    self._pause:Hide()
    self._countdown:Show()
    self:_RefreshButtons()
end

local function Green(s) return "|cff60e060" .. s .. "|r" end
local function Grey(s) return "|cff909090" .. s .. "|r" end

--- Zeilen des Ergebnisdialogs (nur Anzeige; alle Werte kommen aus der Buchung der Engine).
function R:ResultLines(res)
    local L, b = Loc(), res.booking
    local lines = { string.format(L.result_detail, res.kills or 0, res.grazes or 0, res.hits or 0) }
    if (res.reserveKills or 0) > 0 then
        lines[#lines + 1] = string.format(L.result_reserve, res.reserveKills, res.reserveScore or 0)
    end
    if not b then
        lines[#lines + 1] = Grey(L.result_unbooked)
        return lines
    end
    local gain, c = b.gain, b.criteria or {}
    local new = {}
    for _, k in ipairs(gain and gain.newCriteria or {}) do new[k] = true end
    local names = { clear = L.crit_clear, score = string.format(L.crit_score, b.threshold or 0), mission = L.crit_mission }
    for _, k in ipairs(A.AFA_Progression.CRITERIA) do
        local state = new[k] and L.crit_new or (c[k] and L.crit_met or L.crit_missed)
        local line = string.format(L.crit_line, names[k], state)
        lines[#lines + 1] = c[k] and Green(line) or Grey(line)
    end
    if gain then
        lines[#lines + 1] = string.format(L.result_argunit, gain.argunit)
        if #gain.unlocks > 0 then
            local parts = {}
            for i, k in ipairs(gain.unlocks) do parts[i] = L["unlock_" .. k] or k end
            lines[#lines + 1] = Green(string.format(L.result_unlocks, table.concat(parts, ", ")))
        end
    end
    if not b.lbEligible then lines[#lines + 1] = Grey(string.format(L.result_slow, b.lost or 0)) end
    if b.pending then
        lines[#lines + 1] = "|cffffc040" .. L.result_pending .. "|r"
    elseif not b.processed then
        lines[#lines + 1] = "|cffff6060" .. L.result_failed .. "|r"
    end
    return lines
end

--- Knöpfe des Ergebnisdialogs (GDD §11): mit Slot Weiter (nur nach Sieg und wenn das nächste Level spielbar ist),
--- Karte, Wiederholen (über das Briefing), Beenden; ohne Slot (Testflug) Nochmal und Beenden.
function R:ResultButtons(res)
    local L, E = Loc(), Engine()
    local quit = { label = L.btn_quit, onClick = function() E:StopGame() end }
    if not res.slot then
        return { { label = L.btn_again, onClick = function() E:Restart() end }, quit }
    end
    local slot = res.slot
    local level = A.AFA_Data.Levels[res.level]
    local n = level and level.index or 1
    local list = {}
    local save = A.AFA_Settings:LoadSlot(slot)
    if res.result == "win" and n < A.AFA_Data.Rules.levelCount and E:LevelPlayable(save, n + 1) then
        list[#list + 1] = { label = L.btn_next, onClick = function() R:BeginLevel(slot, n + 1) end }
    end
    list[#list + 1] = { label = L.btn_map, onClick = function() R:LeaveLevel() end }
    list[#list + 1] = { label = L.btn_hangar, onClick = function()
        E:StopGame()
        R:ShowHangar(slot, n)
    end }
    list[#list + 1] = { label = L.btn_retry, onClick = function() R:BeginLevel(slot, n) end }
    list[#list + 1] = quit
    return list
end

function R:OnResult(res)
    self.state = "RESULT"
    self._countdown:Hide()
    if self:WantsCredits(res) then return self:ShowCredits(res) end   -- Abspann nach L20 (9.5, E-9-7)
    return self:_ShowResult(res)
end

function R:_ShowResult(res)
    local L, UI, E = Loc(), A.UI, Engine()
    self.state = "RESULT"
    local b = res.booking
    UI.ShowArcadeResult(self._field, {
        title = res.result == "win" and L.result_win or L.result_loss,
        result = res.result == "win" and "WIN" or "LOSS",
        score = res.score or 0, xp = b and b.processed and b.xp or 0,
        gold = b and b.processed and b.gold or 0,
        gameId = GAME_ID, difficulty = res.difficulty, hideHighscore = true,
        lines = self:ResultLines(res), L = L,
        isCurrent = function() return E.lastResult == res and E.state == "RESULT" end,
        buttons = self:ResultButtons(res),
    })
    self:_RefreshButtons()
end

-- ============================================================
-- Ereignisse und Zeichnen
-- ============================================================
function R:OnSimEvent(code, a, b, x, y, s)
    local EV = A.AFA_Sim.EV
    local st = Engine().sim
    if st then A.AFA_Fx:OnEvent(st, code, a, b, x, y, s) end
    if code == EV.HIT or code == EV.BODY then
        self._flashUntil = Now() + CFG.hit_flash_time
    else
        self:_RadioEvent(st, code, a)                    -- Funk: Warnung, Ansage, Bemerkung (Render/Exarch.lua)
    end
end

--- Feldebenen versetzen (Wackeln, px); nur bei Änderung.
function R:_ApplyShake(dx, dy)
    local sh = self._shaker
    if not sh or (dx == self._shakeX and dy == self._shakeY) then return end
    self._shakeX, self._shakeY = dx, dy
    sh:ClearAllPoints()
    sh:SetPoint("TOPLEFT", self._field, "TOPLEFT", dx, dy)
    sh:SetPoint("BOTTOMRIGHT", self._field, "BOTTOMRIGHT", dx, dy)
end

local function Lerp(p, c, t) return p + (c - p) * t end

function R:Draw(st, alpha)
    if not self._field then return end
    local k, media, E = self.k, CFG.media, Engine()
    if E.state == "COUNTDOWN" then self._countdown:Show() else self._countdown:Hide() end
    if st ~= E.sim then return end
    A.AFA_Backdrop:Draw(st, alpha, k, self._fw, self._fh)

    local mx, my, inField = A.AFA_Input.CursorToWorld(self._field, k)
    E:MouseMove(mx, my, inField)

    local pools = self.pools
    -- Automatische Effektabsenkung (3.7b): Frame-Dauer aus GetTime, Hinweis einmal je Stufe im Banner
    local nowT = Now()
    local lowered = A.AFA_Fx:AutoTick(self._lastDraw and (nowT - self._lastDraw) or 0)
    self._lastDraw = nowT
    if lowered and self._banner then
        local L = Loc()
        self:RadioHint(string.format(L.fx_auto_lowered, L["eff_" .. lowered] or lowered), false)
    end
    -- Hintergrund: Warnzonen (6.5), Hindernisse und Boss (3.4)
    A.AFA_ZoneView:Draw(self.layers.back, st, alpha, k)
    A.AFA_BossView:Draw(pools, st, alpha, k)
    -- Gegner (3.3: Assets aus der Medientabelle; Bosskomponenten zeichnet BossView, ohne Asset Platzhalter)
    local Ac, pe = A.AFA_Actors, pools.enemies
    pe:Begin()
    Ac:DrawEnemies(pools, st, alpha, k)
    pe:End()
    Ac:DrawPickups(pools.pickups, st, alpha, k)
    local Fx = A.AFA_Fx
    Fx:Draw(pools, st, alpha, k)
    local sx, sy = Fx:ShakeOffset(st.time)
    self:_ApplyShake(math.floor(sx * k + 0.5), math.floor(sy * k + 0.5))
    -- Strahlen, Spielerschüsse, Schiff, Gegnerprojektile (immer oben), Hitbox-Marker im Präzisionsflug
    Ac:DrawBeams(pools.beams, st, alpha, k)
    Ac:DrawPlayerShots(pools.playerShots, st, alpha, k)
    local f = (self._flashUntil or 0) - Now()
    Ac:DrawShip(pools, st, alpha, k, f > 0 and f / CFG.hit_flash_time or 0,
        E.input.focus or A.AFA_Settings:Get("showHitbox"))
    A.AFA_BossView:DrawLasers(pools.lasers, st, alpha, k)
    Ac:DrawEnemyShots(pools.enemyShots, st, alpha, k, pools.enemyGlow, Fx.Level().glow)
    local p = st.player

    -- Rückmeldungen
    self._flash:SetAlpha(f > 0 and 0.35 * f / CFG.hit_flash_time or 0)
    self:_DrawRadio(st)

    -- HUD (3.6)
    self:_DrawHud(st, alpha)
end

--- Lesender Zugang für das Dev-Addon (F8-Overlay, Benchmark): nichts davon verändert das Spiel.
-- ── Gamepad-Fokus (PR-09, Phase 4.7) ─────────────────────────────
--- Spielfeld (Maustasten-Fläche) ist kein Fokusziel.
function R:PadExclude(f)
    return f ~= nil and f == self._field
end

--- Kreis/B: eine Ebene zurück wie „Zurück“ in der Leiste; im Pause-Menü weiter (wie Esc).
function R:PadBack()
    local E, st = Engine(), self.state
    if E.state == "PAUSED" then return E:Resume() end
    if st == "CREDITS" then return self:SkipCredits() end
    if st == "BRIEFING" then return self:CancelBriefing() end
    if st == "HANGAR" then return self:LeaveHangar() end
    if st == "MAP" or st == "NEWSLOT" then return self:ShowSlots() end
end

--- Start/Menü-Taste im Fokusmodus: Pause beenden bzw. Briefing starten.
function R:PadStart()
    local E = Engine()
    if E.state == "PAUSED" then return E:Resume() end
    if self.state == "BRIEFING" then return self:LaunchBriefing() end
    if self.state == "CREDITS" then return self:SkipCredits() end
end

--- Bevorzugtes Ziel: „Fortsetzen“ im Pause-Menü, „Starten“ im Briefing (sobald frei).
function R:PadPreferred()
    if Engine().state == "PAUSED" and self._pauseResume and self._pause:IsShown() then return self._pauseResume end
    local b = self._brief
    if self.state == "BRIEFING" and b and b.launch:IsShown() and b.launch:IsEnabled() then return b.launch end
    local c = self._credits
    if self.state == "CREDITS" and c and c.skip:IsEnabled() then return c.skip end
    return nil
end

--- Nach einem Dev-Eingriff am Slot (Dev-Addon, E-P4-4) die offene Ansicht neu zeichnen (ändert keine Daten).
function R:DevRefresh()
    if self.state == "MAP" and self._mapSlot then return self:ShowMap(self._mapSlot) end
    if self.state == "HANGAR" then return self:RefreshHangar() end
    if self.state == "SLOTS" then return self:ShowSlots() end
end

function R:DevView()
    local E = Engine()
    return { field = self._field, k = self.k, pools = self.pools, layers = self.layers, sim = E.sim,
             stepper = E.stepper, perf = E.perf, state = E.state, input = E.input }
end

-- [GAMEHUB_REGISTERED]
-- Umsetzungsvertrag §9: Verlassen im Level fragt nach (R:RequestExit); Menüs, Karte und Ergebnis verlassen sofort.
local LIFECYCLE = {
    leave = "StopGame",
    confirmExit = function(eng)
        return eng.state == "PLAYING" or eng.state == "PAUSED" or eng.state == "COUNTDOWN"
    end,
    confirmIdentity = function(eng) return eng.runId end,
}

ArcadiaNexus.RegisterGame({ save = { slots = 3 }, lifecycle = LIFECYCLE,
    id        = GAME_ID,
    label     = "Argus – Final Assault",
    renderer  = "AFA_Renderer",
    engine    = "AFA_Engine",
    container = "_afaContainer",
    category  = "ARCADE",
    logo      = CFG.media.logo,
    addedIn   = "1.3.0",
    xp        = 12,                                    -- Umsetzungsvertrag §12
    slash     = { "/argusassault", "/afa" },
    input     = A.AFA_Input.PAD,
})

--[[
    NEXUS GAMING HUB
    Modul: MainFrame
    Verantwortlich für: Root-Frame-Bau, Toggle/Slash, Init-Sequenz,
                        Event-Frames (SafeMode/Tick), Public API, Minimap-Button

    Abhängigkeiten (müssen vor diesem Modul geladen sein):
        UI/TabsController.lua   (ArcadiaNexus.UI.Tabs, ArcadiaNexus.UI.TabState, ArcadiaNexus.UI.Tabs.BuildBottomTabs)
        UI/GamesPanel/            (modulares Sidebar-Panel, GamesPanel_*.lua)
]]

local ArcadiaNexus = _G.ArcadiaNexus
local Layout = ArcadiaNexus.Layout

-- Über typische Addon-UI (MEDIUM/HIGH), unter Nexus-eigenen Dialogen (200+)
local MAIN_FRAME_STRATA = "DIALOG"
local MAIN_FRAME_LEVEL  = 100

-- F-Referenz (lebt in ArcadiaNexus_UI.lua, wird per GetF() abgerufen)
-- Lazy: erst nach Init() von ArcadiaNexus_UI verfügbar
local function F() return ArcadiaNexus.UI.GetF() end

local function BuildMainFrame()
    local f = CreateFrame("Frame", "ArcadiaNexus_MainFrame", UIParent, "BackdropTemplate")
    f:SetSize(Layout.frame.width, Layout.frame.height)
    -- Durchgehender äußerer Holzrahmen wie beim nativen AchievementFrame.
    -- Die separaten WoodBorder-Corner weiter unten bilden dessen Zierecken.
    f:SetBackdrop({
        edgeFile = "Interface\\AchievementFrame\\UI-Achievement-WoodBorder",
        edgeSize = 64,
        tileEdge = true,
    })
    -- Position aus DB wiederherstellen, sonst Standard-Center
    local CS = ArcadiaNexus.ClientSettingsStore
    local pos = CS and CS.GetWindowPos()
    if pos and pos.x and pos.y then
        f:SetPoint(pos.point or "CENTER", UIParent, pos.relPoint or "CENTER", pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
    end
    f:SetFrameStrata(MAIN_FRAME_STRATA)
    f:SetFrameLevel(MAIN_FRAME_LEVEL)
    f:SetMovable(true)
    -- Drag-Lock aus DB laden
    if CS and CS.GetFlag("lockUI", false) then
        f:SetMovable(false)
    end
    -- UI-Scale aus DB laden
    local initScale = CS and CS.GetNumber("uiScale", 1.0)
    if initScale and initScale ~= 1.0 then
        f:SetScale(initScale)
    end
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if self:IsMovable() then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- Position in DB speichern
        local CS = ArcadiaNexus.ClientSettingsStore
        if CS then
            local point, _, relPoint, x, y = self:GetPoint(1)
            CS.SetWindowPos({ point = point, relPoint = relPoint, x = x, y = y })
        end
    end)

    -- verhindert dass das Fenster aus dem Bildschirm gezogen wird
    f:SetClampedToScreen(true)
    f:SetClampRectInsets(0, 0, 0, 0)

    -- Haupt-BG: AchievementBackground, nur obere Hälfte (TexCoord 0,1,0,0.5)
    local mainBG = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    mainBG:SetTexture("Interface\\AchievementFrame\\UI-Achievement-AchievementBackground")
    -- mainBG: BOTTOMRIGHT fest, TOPLEFT wird nach BuildHeader gesetzt
    mainBG:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 16)
    f._mainBG = mainBG
    mainBG:SetTexCoord(0, 1, 0, 0.5)

    -- Black Cover a=0.75 (macht BG sehr dunkel wie Original)
    local blackCover = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    blackCover:SetTexture("Interface\\Buttons\\WHITE8X8")
    blackCover:SetPoint("TOPLEFT",     mainBG, "TOPLEFT")
    blackCover:SetPoint("BOTTOMRIGHT", mainBG, "BOTTOMRIGHT")
    blackCover:SetVertexColor(0, 0, 0, 0.75)

    -- Metallband Links (16x auto)
    local metalH = Layout.GetMetalBorderHeight()
    local mL = f:CreateTexture(nil, "ARTWORK", nil, 0)
    mL:SetTexture("Interface\\AchievementFrame\\UI-Achievement-MetalBorder-Left")
    mL:SetSize(16, metalH); mL:SetPoint("LEFT", f, "LEFT", 14, 0)
    mL:SetTexCoord(0, 1, 0, 0.87)

    -- Metallband Rechts (gespiegelt)
    local mR = f:CreateTexture(nil, "ARTWORK", nil, 0)
    mR:SetTexture("Interface\\AchievementFrame\\UI-Achievement-MetalBorder-Left")
    mR:SetSize(16, metalH); mR:SetPoint("RIGHT", f, "RIGHT", -13, 0)
    mR:SetTexCoord(1, 0, 0.87, 0)

    -- Metallband Oben
    local mT = f:CreateTexture(nil, "ARTWORK", nil, 0)
    mT:SetTexture("Interface\\AchievementFrame\\UI-Achievement-MetalBorder-Top")
    mT:SetHeight(16)
    mT:SetPoint("TOPLEFT",  f, "TOPLEFT",  28, -12)
    mT:SetPoint("TOPRIGHT", f, "TOPRIGHT", -28, -12)
    mT:SetTexCoord(0.87, 0, 0, 1)

    -- Metallband Unten
    local mB = f:CreateTexture(nil, "ARTWORK", nil, 0)
    mB:SetTexture("Interface\\AchievementFrame\\UI-Achievement-MetalBorder-Top")
    mB:SetHeight(16)
    mB:SetPoint("BOTTOMLEFT",  f, "BOTTOMLEFT",  28, 13)
    mB:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -28, 13)
    mB:SetTexCoord(0, 0.87, 1.0, 0)

    -- Metallecken (Joint 32x32)
    local function MakeJoint(pt, tx, ty, l, r, t, b)
        local j = f:CreateTexture(nil, "OVERLAY", nil, 1)
        j:SetTexture("Interface\\AchievementFrame\\UI-Achievement-MetalBorder-Joint")
        j:SetSize(32, 32); j:SetPoint(pt, f, pt, tx, ty)
        j:SetTexCoord(l, r, t, b)
    end
    MakeJoint("TOPLEFT",      9,  -7,  1, 0, 1, 0)
    MakeJoint("TOPRIGHT",    -8,  -7,  0, 1, 1, 0)
    MakeJoint("BOTTOMLEFT",   9,   8,  1, 0, 0, 1)
    MakeJoint("BOTTOMRIGHT", -8,   8,  0, 1, 0, 1)

    -- Holzecken (WoodBorder-Corner 64x64, gespiegelt nach Blizzard-XML)
    local function MakeCorner(pt, tx, ty, l, r, t, b)
        local c = f:CreateTexture(nil, "OVERLAY", nil, 2)
        c:SetTexture("Interface\\AchievementFrame\\UI-Achievement-WoodBorder-Corner")
        c:SetSize(64, 64); c:SetPoint(pt, f, pt, tx, ty)
        c:SetTexCoord(l, r, t, b)
    end
    MakeCorner("TOPLEFT",      4,  -2,  0, 1, 0, 1)
    MakeCorner("TOPRIGHT",    -4,  -2,  1, 0, 0, 1)
    MakeCorner("BOTTOMLEFT",   4,   3,  0, 1, 1, 0)
    MakeCorner("BOTTOMRIGHT", -4,   3,  1, 0, 1, 0)

    -- Close-Button
    local cb = CreateFrame("Button", "ArcadiaNexus_CloseBtn", f, "UIPanelCloseButton")
    cb:SetPoint("TOPRIGHT", f, "TOPRIGHT", 2, 2)
    local function RequestHide()
        local Nav = ArcadiaNexus.UI and ArcadiaNexus.UI.Navigation
        if Nav and Nav.RequestHide and Nav.RequestHide() then return end
        f:Hide()
    end
    cb:SetScript("OnClick", RequestHide)

    -- Escape. Im Kampf lässt sich die Weitergabe nicht sperren: ESC schließt den Hub (mit Rückfrage) und öffnet
    -- zusätzlich das WoW-Spielmenü. UISpecialFrames wäre kein Ersatz, es versteckt den Hub an der Rückfrage vorbei
    -- (PLAN_AUDIT_2026-11-22, U-12; docs/Hub/Tastatur_im_Kampf.md).
    ArcadiaNexus.UI.SetKeyPropagation(f, true)
    f:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then
            ArcadiaNexus.UI.SetKeyPropagation(self, false)
            local Nav = ArcadiaNexus.UI and ArcadiaNexus.UI.Navigation
            if Nav and Nav.Cancel and Nav.Cancel() then return end
            RequestHide()
        else
            ArcadiaNexus.UI.SetKeyPropagation(self, true)
        end
    end)

    -- Beim Öffnen über andere Addon-Frames in derselben Strata-Ebene
    f:SetScript("OnShow", function(self)
        local GS = ArcadiaNexus.GameSession
        if GS and GS.ReleaseResumeFailure then GS:ReleaseResumeFailure() end
        self:Raise()
        C_Timer.After(0, function()
            if self:IsShown() and ArcadiaNexus.GuideTour then
                ArcadiaNexus.GuideTour:StartIfNeeded()
            end
            -- PLAN_SPIELEBIBLIOTHEK Schritt 3 (E-SB6): nach der Tour; läuft sie, kommt das Fenster beim nächsten Öffnen.
            local WN = ArcadiaNexus.UI.WhatsNew
            if self:IsShown() and WN then WN.OnHubShown() end
            local MM = ArcadiaNexus.MailManager
            if self:IsShown() and MM then ArcadiaNexus.SafeCall("MailManager", MM.OnHubOpened, MM) end
        end)
    end)

    -- Beim Schließen des UI: fortsetzbare Spiele speichern, dann die Session beenden.
    f:SetScript("OnHide", function()
        local Nav = ArcadiaNexus.UI and ArcadiaNexus.UI.Navigation
        if Nav and Nav.Abandon then Nav.Abandon() end
        if ArcadiaNexus.GuideTour then ArcadiaNexus.GuideTour:OnHubHidden() end
        -- PLAN_SPIELEBIBLIOTHEK Schritt 3: „Was gibt's Neues?“ ausdrücklich schließen (Kind bleibt sonst IsShown()).
        if ArcadiaNexus.UI.WhatsNew then ArcadiaNexus.UI.WhatsNew.OnHubHidden() end
        ArcadiaNexus.UI.Tabs.LeaveActiveGame()
    end)

    f:Hide()
    F().main = f
    return f
end

-- ============================================================
-- HEADER
-- Blizzard-Struktur (aus XML):
--   Header-Frame: 726x106 (skaliert: 812x135)
--   Anker: BOTTOMLEFT → Frame.TOPLEFT  x=+29  y=-49
--   → Header ragt 87px ÜBER den Frame hinaus
--   Textur Links:  512x106, BOTTOMLEFT, TexCoords 0,1,0,0.4140625
--   Textur Rechts: 215x100, BOTTOMLEFT von Links+BOTTOMRIGHT, y=-6
--                  TexCoords 0,0.419921875,0.4140625,0.8046875

-- ============================================================
-- TOGGLE / SLASH
-- ============================================================
local function Toggle()
    if not F().main then return end
    if F().main:IsShown() then
        local Nav = ArcadiaNexus.UI and ArcadiaNexus.UI.Navigation
        if not (Nav and Nav.RequestHide and Nav.RequestHide()) then
            F().main:Hide()
        end
    else
        ArcadiaNexus.UI.UpdateBadge()
        F().main:Show()
    end
end

local oldSlash = SlashCmdList["NEXUS"]
SlashCmdList["NEXUS"] = function(msg)
    local cmd = strtrim(msg or ""):lower()
    if cmd == "ui" then Toggle()
    elseif oldSlash then oldSlash(msg) end
end

local tickAcc = 0
local tickF = CreateFrame("Frame", "ArcadiaNexus_UITickFrame")
tickF:SetScript("OnUpdate", function(_,e)
    if not F().main or not F().main:IsShown() then return end
    tickAcc = tickAcc + e
    if tickAcc >= 2.0 then tickAcc=0; ArcadiaNexus.UI.UpdateBadge() end
end)

-- ============================================================
-- INITIALISIERUNG
-- ============================================================
local function Init()
    Layout.Validate()
    local main = BuildMainFrame()
    ArcadiaNexus.UI.BuildHeader(main)
    -- FIX: mainBG TOPLEFT erst NACH BuildHeader() setzen,
    -- damit F().headerBG existiert (ChatGPT-Fix gegen Header-Überlapp)
    if main._mainBG and F().headerBG then
        main._mainBG:SetPoint("TOPLEFT", main, "TOPLEFT", 16, -16)
    end
    ArcadiaNexus.UI.SetGamesPanelFrameRefs(F())  -- Dependency Injection: F an GamesPanel übergeben
    ArcadiaNexus.UI.BuildCategoryPanel(main)
    ArcadiaNexus.UI.BuildSettingsCategoryPanel(main)
    ArcadiaNexus.UI.BuildLeaderboardCategoryPanel(main)
    ArcadiaNexus.UI.BuildAchievementCategoryPanel(main)
    ArcadiaNexus.UI.BuildContentPanel(main)
    ArcadiaNexus.UI.Tabs.SetFrameRefs(F())
    ArcadiaNexus.TabRegistry.InvokeOnBuild(main, F())
    ArcadiaNexus.UI.Tabs.BuildBottomTabs(main)

    ArcadiaNexus.UI.Tabs.RefreshPanelVisibility()
    ArcadiaNexus.UI.Tabs.RefreshTabButtons()
    ArcadiaNexus.UI.UpdateBadge()

    -- Ab hier ist der Core-Hub vollständig aufgebaut. Spiel-Renderer sind
    -- optionale Module und werden anschließend einzeln fehlerisoliert gestartet.
    ArcadiaNexus.UI._hubUiInitialized = true

    -- Event-Listener fuer Streak/Gold im Header
    ArcadiaNexus.Engine:On("STREAK_UPDATED", function() ArcadiaNexus.SafeCall("MainFrame", ArcadiaNexus.UI.UpdateBadge) end)
    ArcadiaNexus.Engine:On("GOLD_UPDATED",   function() ArcadiaNexus.SafeCall("MainFrame", ArcadiaNexus.UI.UpdateBadge) end)

    ArcadiaNexus.UI.CreateMinimapButton()

    -- GOTD-Badge aufbauen (braucht DB)
    ArcadiaNexus.SafeCall("MainFrame", ArcadiaNexus.UI.BuildGotdBadge)
    ArcadiaNexus.SafeCall("MainFrame", ArcadiaNexus.UI.UpdateBadge)

    -- Optionale Spielmodule bewusst zuletzt starten. Ihre Fehlergrenze liegt
    -- in GameRegistry.InitRenderer; der Core-Hub ist zu diesem Zeitpunkt fertig.
    local GR = ArcadiaNexus.GameRegistry
    if GR then
        local summary = GR.InitRenderers()
        GR.SetupInitialContainers()
        -- Fokusmodus hängt sich an die fertigen Spielfenster (Roadmap 1.5, Schritt 2).
        if ArcadiaNexus.UI.FocusMode then ArcadiaNexus.SafeCall("MainFrame", ArcadiaNexus.UI.FocusMode.Init, ArcadiaNexus.UI.FocusMode, main) end
        -- Gamepad (Roadmap 1.5, Schritt 6) hört auf den Fokusmodus, welches Spielfenster sichtbar ist.
        if ArcadiaNexus.UI.GamepadInput then ArcadiaNexus.SafeCall("MainFrame", ArcadiaNexus.UI.GamepadInput.Init, ArcadiaNexus.UI.GamepadInput) end
        if summary.failed > 0 then
            GH_LogWarn("MainFrame", tostring(summary.failed)
                .. " Spiel-Renderer konnten nicht initialisiert werden; der Hub bleibt verfügbar.")
        end
    end
end

local initF = CreateFrame("Frame", "ArcadiaNexus_UIInitFrame")
initF:RegisterEvent("PLAYER_ENTERING_WORLD")
initF:SetScript("OnEvent", function(self, e)
    if e == "PLAYER_ENTERING_WORLD" then
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        Init()
    end
end)

-- ============================================================
-- UI SCALING
-- ============================================================
-- Skaliert ArcadiaNexus_MainFrame. Toast + GOTD sind auf UIParent verankert
-- und skalieren nicht mit → nach Scale-Wechsel Anker neu setzen.
local function ApplyScale(scale)
    scale = scale or 1.0
    -- Clamp auf erlaubte Stufen
    if scale < 1.0 then scale = 1.0 end
    if scale > 1.5 then scale = 1.5 end

    local main = F().main
    if main then main:SetScale(scale) end

    -- DB speichern
    local CS = ArcadiaNexus.ClientSettingsStore
    if CS then CS.SetNumber("uiScale", scale) end

    -- Toast-Anker neu positionieren (UIParent-verankert, skaliert nicht mit)
    local TM = ArcadiaNexus.ToastManager
    if TM and TM.UpdateAnchor then ArcadiaNexus.SafeCall("MainFrame", function() TM:UpdateAnchor() end) end

    -- GOTD-Badge neu positionieren
    ArcadiaNexus.UI.PlaceGotdBadge()

    GH_LogInfo("MainFrame", "UI Scale gesetzt: " .. tostring(scale))
end
ArcadiaNexus.UI.ApplyScale = ApplyScale

-- ============================================================
-- PUBLIC API
-- ============================================================
-- ArcadiaNexus.UI.Tabs / .TabState legt UI/Core/TabsController.lua an (bis 1.2.7 Globals NexusTabs/NexusTabState, U-11).
ArcadiaNexus.UI.Shell = {
    Toggle       = Toggle,
    SetTab       = ArcadiaNexus.UI.Tabs.SetActive,
    GetTab       = ArcadiaNexus.UI.Tabs.GetActive,
    IsTabActive  = ArcadiaNexus.UI.Tabs.IsActive,
    OnTabChanged = ArcadiaNexus.UI.Tabs.OnTabChanged,
}
ArcadiaNexus.UI.Hub = {
    GetMainFrame         = function() return F().main end,
    GetGamesPanel        = function() return F().games end,
    GetSettingsPanel     = function() return F().settings end,
    GetScoreboardPanel   = function() return F().scoreboard end,
    GetActiveSettingsCat = function() return ArcadiaNexus.UI.TabState.activeSettingsCategory end,
    GetContentLabelFS    = function() return F().contentLabelFS end,
}

-- MinimapButton → UI/MinimapButton.lua (ArcadiaNexus.UI.CreateMinimapButton)

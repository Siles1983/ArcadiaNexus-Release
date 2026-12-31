--[[
    ArcadiaNexus – HubSettings Core
    UI/Settings/HubSettings_Core.lua

    Enthält:
        - HubSettings Table-Deklaration + ArcadiaNexus.HubSettings Export
        - Lokale Helper: MakeBtn, L
        - HubSettings._MakeBtn / HubSettings._TabWidth (modul-interne Utilities)
        - BuildPanel (Panel + Tab-Buttons + Tab-Frames + OnShow)
        - SetActiveTab
        - Show / Hide
        - _RefreshAll, _UpdateCoordDisplay, _UpdateGotdDisplay
        - _ShowConfirm (shared Dialog-Helper)
        - _ShowReloadConfirm (Rückfrage mit sicherem /reload-Knopf)

    Ladereihenfolge: MUSS als erstes Settings-Modul geladen werden.
    Alle HubSettings_Tab*.lua schreiben danach in dieselbe HubSettings-Table.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI = ArcadiaNexus.UI
local Layout = ArcadiaNexus.Layout

local HubSettings = {}
ArcadiaNexus.HubSettings = HubSettings

-- ============================================================
-- LOKALE HELPER (Settings-intern)
-- ============================================================

local function MakeBtn(parent, label, w, h, r, g, b, br, bg, bb)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(w, h)
    btn:SetBackdrop({
        bgFile   = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile=true, tileEdge=true, edgeSize=12,
        insets={left=3,right=3,top=3,bottom=3},
    })
    btn:SetBackdropColor(r, g, b, 0.9)
    btn:SetBackdropBorderColor(br, bg, bb, 1)
    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetAllPoints(btn)
    fs:SetJustifyH("CENTER")
    fs:SetText(label)
    fs:SetTextColor(br, bg, bb)
    btn._lbl = fs
    return btn
end

-- Export für Tab-Module (Settings-scope)
HubSettings._MakeBtn = MakeBtn

-- Lokaler L()-Wrapper (Language.lua lädt vor dieser Datei)
-- Echter Text oder nil (U-14): Rückfälle `L(x) or …` greifen; fehlende Schlüssel zeigen nicht mehr "[key]".
local function L(key)
    return ArcadiaNexus.LocaleText("UI", key)
end

local function TabWidth(parent)
    local w = parent:GetWidth()
    if not w or w < 50 then w = 700 end
    return w
end

-- Export für Tab-Module
HubSettings._TabWidth = TabWidth

-- Senkrechte Leiste links im Stil der WoW-Einstellungen (PLAN_SETTINGSPANEL Schritt 1, Befund B-1):
-- Gruppenköpfe (nicht klickbar) und flache Einträge; Maße nach `SettingsCategoryList*Template`, Breite an den Hub angepasst.
local NAV_W     = 150
local NAV_GAP   = 10   -- Abstand Leiste ↔ Inhalt
local ENTRY_H   = 20
local ENTRY_GAP = 2
local HEADER_H  = 30
local GROUP_GAP = 18
HubSettings.NAV_W = NAV_W

-- Atlas-Teile der WoW-Einstellungen; fehlt einer im Client, greift der Nachbau (Plan, Befund B-3).
local ATLAS_ACTIVE  = "Options_List_Active"
local ATLAS_HOVER   = "Options_List_Hover"
local ATLAS_HEADER  = "Options_CategoryHeader_%d"
local ATLAS_DIVIDER = "Options_HorizontalDivider"

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil or false
end
HubSettings._HasAtlas = HasAtlas

local function ResolveTabLabel(tab)
    -- Der Locale-Resolver liefert für nil den sichtbaren Platzhalter "[nil]".
    local localized = tab.labelKey and L(tab.labelKey)
    return localized or tab.labelFallback or tab.id
end
HubSettings._TabLabel = ResolveTabLabel

local function GetSettingsTabRegistry()
    return ArcadiaNexus.HubSettingsTabRegistry
end

--- Zustand eines Eintrags: aktiv (Atlas aktiv, weiße Schrift), Hover (Atlas Hover), sonst ohne Fläche.
local function UpdateEntryState(btn)
    local active = btn._tabID ~= nil and btn._tabID == HubSettings._activeTab
    local tex = btn._sel
    if active or btn._over then
        local atlas = active and ATLAS_ACTIVE or ATLAS_HOVER
        if HasAtlas(atlas) then
            tex:SetAtlas(atlas, false)
            tex:SetVertexColor(1, 1, 1, 1)
        else
            tex:SetTexture("Interface\\Buttons\\WHITE8X8")
            if active then tex:SetVertexColor(1.00, 0.82, 0.00, 0.22) else tex:SetVertexColor(1, 1, 1, 0.08) end
        end
        tex:Show()
    else
        tex:Hide()
    end
    btn._lbl:SetFontObject(active and "GameFontHighlight" or "GameFontNormal")
end
HubSettings._UpdateEntryState = UpdateEntryState

local function CreateEntry(tabBar)
    local btn = CreateFrame("Button", nil, tabBar)
    btn:SetSize(NAV_W, ENTRY_H)
    local sel = btn:CreateTexture(nil, "BACKGROUND")
    sel:SetAllPoints(btn)
    sel:Hide()
    btn._sel = sel
    local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    lbl:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -6, 0)
    lbl:SetJustifyH("LEFT")
    lbl:SetWordWrap(false)
    btn._lbl = lbl
    return btn
end

-- Beschriftung, Symbol, Hover und Tooltip eines Eintrags (bei Neuaufbau erneut gesetzt).
local function DecorateTabButton(btn, tab)
    local label = ResolveTabLabel(tab)
    btn._lbl:SetText(label)
    btn._lbl:ClearAllPoints()
    btn._lbl:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -6, 0)
    if tab.icon then
        if not btn._icon then
            btn._icon = btn:CreateTexture(nil, "ARTWORK")
            btn._icon:SetSize(14, 14)
            btn._icon:SetPoint("LEFT", btn, "LEFT", 12, 0)
        end
        btn._icon:SetTexture(tab.icon)
        btn._icon:Show()
        btn._lbl:SetPoint("TOPLEFT", btn, "TOPLEFT", 32, 0)
    else
        if btn._icon then btn._icon:Hide() end
        btn._lbl:SetPoint("TOPLEFT", btn, "TOPLEFT", 16, 0)
    end
    -- Reiter aus anderen Addons haben keine UI-Sprachschlüssel: dann gilt der fertige Text `tooltip`.
    local tip = tab.tooltipKey and L(tab.tooltipKey) or tab.tooltip
    btn:SetScript("OnEnter", function(self)
        self._over = true
        UpdateEntryState(self)
        if tip then UI.ShowFrameTooltip(self, label, tip) end
    end)
    btn:SetScript("OnLeave", function(self)
        self._over = false
        UpdateEntryState(self)
        if tip then UI.HideFrameTooltip() end
    end)
    btn:SetScript("OnClick", function() HubSettings:SetActiveTab(tab.id) end)
    btn._tabID = tab.id
end

-- Gruppenkopf aus dem Pool (i = Position in der Leiste; Atlas reihum 1…3 wie bei WoW).
function HubSettings:_NavHeader(i)
    self._navHeaders = self._navHeaders or {}
    local h = self._navHeaders[i]
    if not h then
        h = CreateFrame("Frame", nil, self._tabBar)
        h:SetSize(NAV_W, HEADER_H)
        local bg = h:CreateTexture(nil, "ARTWORK")
        bg:SetAllPoints(h)
        local atlas = string.format(ATLAS_HEADER, ((i - 1) % 3) + 1)
        if HasAtlas(atlas) then bg:SetAtlas(atlas, false) else bg:Hide() end
        h._bg = bg
        local lbl = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightMedium")
        lbl:SetPoint("LEFT", h, "LEFT", 10, -1)
        lbl:SetPoint("RIGHT", h, "RIGHT", -6, -1)
        lbl:SetJustifyH("LEFT")
        lbl:SetWordWrap(false)
        h._lbl = lbl
        self._navHeaders[i] = h
    end
    return h
end

-- ============================================================
-- LEISTE BAUEN (aus HubSettingsTabRegistry)
-- ============================================================

--- Baut Einträge (nur gelistete Reiter) und Seiten (alle sichtbaren, auch `nav = false`).
function HubSettings:_BuildSettingsTabBar(tabBar, sc)
    local HSTR = GetSettingsTabRegistry()
    if not HSTR then return end

    local oldBtns   = self._tabBtns   or {}
    local oldFrames = self._tabFrames or {}
    self._tabBtns   = {}
    self._tabFrames = {}

    for _, btn in pairs(oldBtns) do btn:Hide() end
    for _, tf in pairs(oldFrames) do tf:Hide() end

    for _, tab in ipairs(HSTR.GetAll()) do
        if not (tab.isVisible and not tab.isVisible()) then
            if HSTR.IsListed(tab) then
                local btn = oldBtns[tab.id] or CreateEntry(tabBar)
                btn:SetParent(tabBar)
                DecorateTabButton(btn, tab)
                btn:Show()
                self._tabBtns[tab.id] = btn
            end

            local tf = oldFrames[tab.id]
            if tf then
                tf:SetParent(sc)
                tf:ClearAllPoints()
                tf:SetPoint("TOPLEFT", sc, "TOPLEFT", 0, 0)
                tf:SetPoint("TOPRIGHT", sc, "TOPRIGHT", 0, 0)
                tf:SetHeight(Layout.content.height)
            else
                tf = CreateFrame("Frame", nil, sc)
                tf:SetPoint("TOPLEFT", sc, "TOPLEFT", 0, 0)
                tf:SetPoint("TOPRIGHT", sc, "TOPRIGHT", 0, 0)
                tf:SetHeight(Layout.content.height)
                tf:Hide()
                ArcadiaNexus.SafeCall("HubSettings buildContent " .. tostring(tab.id), tab.buildContent, tf)
            end
            self._tabFrames[tab.id] = tf
        end
    end
    self:_LayoutSettingsTabBar()
end

--- Ordnet Gruppenköpfe und Einträge untereinander an (Reihenfolge aus `HSTR.GetGroups`).
function HubSettings:_LayoutSettingsTabBar()
    if not self._tabBar or not self._tabBtns then return end
    local HSTR = GetSettingsTabRegistry()
    local y, used = 0, 0
    for gi, group in ipairs(HSTR.GetGroups()) do
        if gi > 1 then y = y + GROUP_GAP end
        used = gi
        local h = self:_NavHeader(gi)
        h._groupId = group.id
        h._lbl:SetText(group.labelKey and L(group.labelKey) or group.labelFallback)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", self._tabBar, "TOPLEFT", 0, -y)
        h:Show()
        y = y + HEADER_H
        for _, tab in ipairs(group.tabs) do
            local btn = self._tabBtns[tab.id]
            if btn then
                btn:ClearAllPoints()
                btn:SetSize(NAV_W, ENTRY_H)
                btn:SetPoint("TOPLEFT", self._tabBar, "TOPLEFT", 0, -y)
                UpdateEntryState(btn)
                y = y + ENTRY_H + ENTRY_GAP
            end
        end
    end
    for i, h in ipairs(self._navHeaders or {}) do
        if i > used then h:Hide() end
    end
end

-- K-02: HubSettingsTabRegistry meldet neue Settings-Reiter per Ereignis.
if ArcadiaNexus.Engine and ArcadiaNexus.Engine.On then ArcadiaNexus.Engine:On("HUB_SETTINGS_TABS_CHANGED", function() HubSettings:RebuildTabBar() end) end

function HubSettings:RebuildTabBar()
    if not self._tabBar or not self._sc then return end
    self:_BuildSettingsTabBar(self._tabBar, self._sc)
    if self._activeTab and self._tabBtns[self._activeTab] and self._tabBtns[self._activeTab]:IsShown() then
        self:SetActiveTab(self._activeTab)
    else
        local HSTR = GetSettingsTabRegistry()
        local defaultId = HSTR and HSTR.GetDefaultTabId()
        if defaultId then self:SetActiveTab(defaultId) end
    end
end

-- ============================================================
-- PANEL AUFBAUEN
-- ============================================================

function HubSettings:BuildPanel(parent)
    if self._panel then return self._panel end

    local p = CreateFrame("Frame", "ArcadiaNexus_HubSettingsPanel", parent, "BackdropTemplate")
    p:SetAllPoints(parent)
    p:Hide()
    self._panel = p
    ArcadiaNexus.UI.CreateHubBackground(p)

    local help = CreateFrame("Button", nil, p)
    help:SetSize(24, 24)
    help:SetPoint("TOPRIGHT", p, "TOPRIGHT", -24, -12)
    local helpMark = help:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    helpMark:SetAllPoints(help)
    helpMark:SetText("?")
    helpMark:SetTextColor(1, 0.82, 0)
    help:SetScript("OnClick", function()
        if ArcadiaNexus.Compendium then ArcadiaNexus.Compendium.Open("settings") end
    end)

    local contentX = 20 + NAV_W + NAV_GAP

    -- ── Seitenkopf: Titel, Knopf „Standard“, Linie (WoW `SettingsList.Header`, Befund B-2) ──
    local title = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightHuge")
    title:SetPoint("TOPLEFT", p, "TOPLEFT", contentX + 7, -16)
    title:SetJustifyH("LEFT")
    self._pageTitle = title

    local defaultsBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    defaultsBtn:SetSize(96, 22)
    defaultsBtn:SetPoint("TOPRIGHT", p, "TOPRIGHT", -56, -13)
    defaultsBtn:SetText(L("hubsettings_defaults") or "Standard")
    defaultsBtn:SetScript("OnClick", function() HubSettings:_ConfirmDefaults() end)
    defaultsBtn:SetScript("OnEnter", function(selfBtn)
        UI.ShowFrameTooltip(selfBtn, L("hubsettings_defaults") or "Standard", L("hubsettings_defaults_tt") or "")
    end)
    defaultsBtn:SetScript("OnLeave", function() UI.HideFrameTooltip() end)
    defaultsBtn:Hide()
    self._defaultsBtn = defaultsBtn

    local div = p:CreateTexture(nil, "ARTWORK", nil, 0)
    if HasAtlas(ATLAS_DIVIDER) then
        div:SetAtlas(ATLAS_DIVIDER, false)
        div:SetHeight(4)
    else
        div:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Divider")
        div:SetHeight(8); div:SetHorizTile(true)
    end
    div:SetPoint("TOPLEFT",  p, "TOPLEFT",  contentX, -46)
    div:SetPoint("TOPRIGHT", p, "TOPRIGHT", -20, -46)
    self._pageDivider = div

    -- ── Senkrechte Leiste links (Gruppen + Einträge) ───────────
    local tabBar = CreateFrame("Frame", nil, p)
    tabBar:SetPoint("TOPLEFT",    p, "TOPLEFT",    20, -12)
    tabBar:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 20,  10)
    tabBar:SetWidth(NAV_W)
    self._tabBar = tabBar

    -- Dunkle Fläche hinter der Leiste, wie bei den Abschnitten der Seiten (Baukasten lädt nach dieser Datei)
    local Kit = ArcadiaNexus.SettingsKit
    if Kit then
        local rail = Kit.Panel(tabBar)
        rail:SetPoint("TOPLEFT",     tabBar, "TOPLEFT",     -6, 5)
        rail:SetPoint("BOTTOMRIGHT", tabBar, "BOTTOMRIGHT",  6, 0)
    end

    -- ── Content-ScrollFrame (ein einziger, Inhalt wird pro Tab gewechselt) ──
    -- Host = Anker für ArcadiaNexus.UI.CreateNexusScrollbar (nicht das volle Panel inkl. Reiterleiste).
    local host = CreateFrame("Frame", nil, p)
    host:SetPoint("TOPLEFT",     p, "TOPLEFT",     contentX, -56)
    host:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -20,  10)
    self._scrollHost = host

    local sf = CreateFrame("ScrollFrame", nil, host)
    sf:SetPoint("TOPLEFT",     host, "TOPLEFT",      0, 0)
    sf:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -28, 0)
    self._sf = sf

    local sc = CreateFrame("Frame", nil, sf)
    sc:SetWidth(1)
    sc:SetHeight(1)
    sf:SetScrollChild(sc)
    self._sc = sc

    if ArcadiaNexus.UI.CreateNexusScrollbar then
        ArcadiaNexus.UI.CreateNexusScrollbar(sf, host)
        if sf.ScrollBar then
            sf.ScrollBar:Hide()
            if sf.ScrollBar.Thumb   then sf.ScrollBar.Thumb:Hide()   end
            if sf.ScrollBar.Track   then sf.ScrollBar.Track:Hide()   end
            if sf.ScrollBar.TrackBG then sf.ScrollBar.TrackBG:Hide() end
        end
    end
    -- Passt die Seite ganz ins Fenster, bewegt das Mausrad nichts (dann ist auch die Leiste ausgeblendet).
    sf:SetScript("OnMouseWheel", function(scrollFrame, delta)
        if HubSettings._pageFits then return end
        UI.ScrollByWheel(scrollFrame, delta)
    end)

    sf:SetScript("OnSizeChanged", function()
        HubSettings:_RefreshSettingsLayout()
    end)

    self:_BuildSettingsTabBar(tabBar, sc)

    -- ── OnShow ────────────────────────────────────────────────
    p:SetScript("OnShow", function()
        HubSettings:_RefreshAll()
        local HSTR = GetSettingsTabRegistry()
        local defaultId = HSTR and HSTR.GetDefaultTabId()
        if not HubSettings._activeTab then
            HubSettings:SetActiveTab(defaultId or "DISPLAY")
        else
            HubSettings:SetActiveTab(HubSettings._activeTab)
        end
        HubSettings:_RefreshSettingsLayout()
        C_Timer.After(0, function()
            HubSettings:_RefreshSettingsLayout()
        end)
        C_Timer.After(0.05, function()
            HubSettings:_RefreshSettingsLayout()
        end)
    end)
    p:SetScript("OnHide", function() HubSettings:_CloseFloating() end)

    return p
end

-- ============================================================
-- TAB SWITCHING
-- ============================================================

--- Offene Seite an den Anfang (Seitenwechsel, auch innerhalb des Kompendiums).
function HubSettings:ScrollToTop()
    local sf = self._sf
    if not sf then return end
    if sf.SetVerticalScroll then sf:SetVerticalScroll(0) end
    if sf.ScrollBar and sf.ScrollBar.SetScrollPercentage then sf.ScrollBar:SetScrollPercentage(0) end
end

function HubSettings:SetActiveTab(tabID)
    local HSTR = GetSettingsTabRegistry()
    local tab = HSTR and HSTR.GetById(tabID)
    if not tab then return end

    if self._activeTab ~= tabID then self:_CloseFloating() end
    self._activeTab = tabID

    for _, btn in pairs(self._tabBtns) do
        UpdateEntryState(btn)
    end
    if self._pageTitle then self._pageTitle:SetText(ResolveTabLabel(tab)) end
    if self._defaultsBtn then
        if tab.defaults then self._defaultsBtn:Show() else self._defaultsBtn:Hide() end
    end

    for id, tf in pairs(self._tabFrames) do
        if id == tabID then tf:Show() else tf:Hide() end
    end

    self:ScrollToTop()

    self:_RefreshSettingsLayout()

    if tab.onSelect then
        ArcadiaNexus.SafeCall("HubSettings onSelect " .. tostring(tab.id), tab.onSelect, self)
    end
end

--- Knopf „Standard“: Rückfrage, dann `defaults()` der offenen Seite; Anzeigen und Seite frisch einlesen.
function HubSettings:_ConfirmDefaults()
    local HSTR = GetSettingsTabRegistry()
    local tab = HSTR and self._activeTab and HSTR.GetById(self._activeTab)
    if not (tab and tab.defaults) then return end
    self:_ShowConfirm(
        L("hubsettings_defaults_title") or "Standardeinstellungen wiederherstellen?",
        string.format(L("hubsettings_defaults_body") or "Alle Einstellungen der Seite „%s“ werden auf den Standard zurückgesetzt.",
            ResolveTabLabel(tab)),
        function()
            local ok, err = pcall(tab.defaults)
            if not ok and GH_LogError then GH_LogError("HubSettings", "defaults " .. tostring(tab.id) .. ": " .. tostring(err)) end
            HubSettings:_RefreshAll()
            if tab.onSelect then ArcadiaNexus.SafeCall("HubSettings onSelect " .. tostring(tab.id), tab.onSelect, HubSettings) end
        end)
end

-- ============================================================
-- LAYOUT REFRESH (ScrollChild-Breite = sichtbare ScrollFrame-Breite)
-- ============================================================

function HubSettings:_RefreshSettingsLayout()
    self:_LayoutSettingsTabBar()
    local pw = (self._sf and self._sf:GetWidth()) or 0
    if pw < 100 and self._panel then
        pw = (self._panel:GetWidth() or 0) - 40 - NAV_W - NAV_GAP - 28
    end
    if pw < 100 then return end

    if self._sc then self._sc:SetWidth(pw) end

    local HSTR = GetSettingsTabRegistry()
    local activeTab = HSTR and self._activeTab and HSTR.GetById(self._activeTab)
    if activeTab and activeTab.refreshLayout then
        ArcadiaNexus.SafeCall("HubSettings refreshLayout " .. tostring(activeTab.id), activeTab.refreshLayout, self, pw)
    end

    local tf = self._tabFrames and self._activeTab and self._tabFrames[self._activeTab]
    local viewH = (self._sf and self._sf:GetHeight()) or 0
    local contentH = (tf and tf._contentHeight) or viewH
    if contentH < 1 then contentH = viewH end
    if contentH < 1 then contentH = 1 end
    -- Nur bei bekannter Inhaltshöhe: Seiten fremder Addons ohne _contentHeight bleiben scrollbar.
    self._pageFits = (tf and tf._contentHeight ~= nil and contentH <= viewH) or false
    if tf then tf:SetHeight(contentH) end
    if self._sc then self._sc:SetHeight(contentH) end
    if UI and UI.UpdateScrollbar and self._sf and self._sc then
        UI.UpdateScrollbar(self._sf, self._sc)
    end
end

-- ============================================================
-- REFRESH (alle Anzeigen synchronisieren)
-- ============================================================

function HubSettings:_RefreshAll()
    self:_UpdateCoordDisplay()
    self:_UpdateGotdDisplay()
    if self._refreshScaleBtns then self._refreshScaleBtns() end
    -- GOTD-ShowCB
    if self._gotdShowCB then
        local CS = ArcadiaNexus.ClientSettingsStore
        local showGotd = CS and CS.GetFlag("showGotd", true)
        self._gotdShowCB:SetChecked(showGotd)
    end
    -- Toast-ShowCB
    if self._toastShowCB then
        local CS = ArcadiaNexus.ClientSettingsStore
        local showToast = CS and CS.GetFlag("showToast", true)
        self._toastShowCB:SetChecked(showToast)
    end
    for flag, cb in pairs(self._soundCBs or {}) do
        cb:SetChecked(ArcadiaNexus.ClientSettingsStore.GetFlag(flag, true))
    end
    -- Drag-Lock CB
    if self._lockCB then
        local CS = ArcadiaNexus.ClientSettingsStore
        local locked = CS and CS.GetFlag("lockUI", false)
        self._lockCB:SetChecked(locked)
    end
end

--- Zeigt die gespeicherte Toast-Ankerposition; x/y (optional) zeigen beim Ziehen die Vorschau ohne Speichern.
function HubSettings:_UpdateCoordDisplay(px, py)
    if not self._coordFS then return end
    local x, y = px, py
    if not (x and y) then x, y = ArcadiaNexus.UI.GetNoticePos("toastAnchor") end
    self._coordFS:SetText(
        (L("hubsettings_position") or "Position:") ..
        " X=" .. math.floor(x) .. "  Y=" .. math.floor(y))
end

function HubSettings:_UpdateGotdDisplay()
    if not self._gotdNameFS then return end
    local CM = ArcadiaNexus.ChallengeManager
    if CM and CM.GetGameOfDay then
        local gotd = CM:GetGameOfDay()
        if gotd then
            local GR = ArcadiaNexus.GameRegistry
            local label = GR and GR.GetLabel(gotd) or gotd
            self._gotdNameFS:SetText(
                (L("stats_gotd") or "Spiel des Tages:") ..
                " |cff00ff88" .. label .. "|r  (+25% XP)")
        end
    end
end

-- ============================================================
-- CONFIRM-DIALOG (shared – wird von allen Tabs genutzt)
-- ============================================================

function HubSettings:_ShowConfirm(title, body, onConfirm)
    if not self._confirmDialog then
        local d = CreateFrame("Frame", "ArcadiaNexus_SettingsConfirmDialog", UIParent, "BackdropTemplate")
        d:SetSize(380, 150)
        d:SetFrameStrata("DIALOG")
        d:SetFrameLevel(800)
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 50)
        d:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile=true, tileEdge=true, edgeSize=16,
            insets={left=5,right=5,top=5,bottom=5},
        })
        d:SetBackdropColor(0.06, 0.05, 0.03, 0.96)
        d:SetBackdropBorderColor(0.90, 0.75, 0.30, 1)

        local titleFS = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        titleFS:SetPoint("TOPLEFT",  d, "TOPLEFT",  14, -14)
        titleFS:SetPoint("TOPRIGHT", d, "TOPRIGHT", -14, -14)
        titleFS:SetJustifyH("CENTER")
        titleFS:SetTextColor(1.00, 0.82, 0.00)
        d._titleFS = titleFS

        local bodyFS = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        bodyFS:SetPoint("TOPLEFT",  d, "TOPLEFT",  14, -38)
        bodyFS:SetPoint("TOPRIGHT", d, "TOPRIGHT", -14, -38)
        bodyFS:SetJustifyH("CENTER")
        bodyFS:SetTextColor(0.85, 0.78, 0.60)
        bodyFS:SetWordWrap(true)
        d._bodyFS = bodyFS

        local confirmBtn = UI.CreatePanelButton(d, L("btn_confirm"), 140)
        confirmBtn:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 14, 12)
        d._confirmBtn = confirmBtn

        local cancelBtn = UI.CreatePanelButton(d, L("btn_cancel"), 140)
        cancelBtn:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -14, 12)
        cancelBtn:SetScript("OnClick", function() d:Hide() end)

        -- Gamepad: Solange die Frage offen ist, gehört der Rahmen ihr; er steht zuerst auf „Abbrechen“.
        d._padStart = cancelBtn
        d._padBack = function() d:Hide() end
        d:SetScript("OnShow", function() UI.PushInputOverlay(d) end)
        d:SetScript("OnHide", function() UI.PopInputOverlay(d) end)
        d:Hide()

        self._confirmDialog = d
    end

    local d = self._confirmDialog
    d._titleFS:SetText(title)
    d._bodyFS:SetText(body)
    d._confirmBtn:SetScript("OnClick", function()
        d:Hide()
        if onConfirm then onConfirm() end
    end)
    d:Show()
end

-- ============================================================
-- NEULADEN-DIALOG (sicherer Knopf, shared)
-- ============================================================
-- Seit dem WoW-Update vom 2026-12-02 ist C_UI.Reload geschützt: ReloadUI() aus Addon-Code löst ADDON_ACTION_BLOCKED
-- aus (Befund DevMode-Schalter). Der Bestätigen-Knopf ist darum ein SecureActionButton mit dem Makro „/reload“; das
-- Neuladen führt der Client selbst aus, wie beim Eintippen. onConfirm läuft vorher im PreClick (einmal je Öffnen);
-- gibt es false zurück, entfällt das Neuladen. Ein Rahmen mit geschütztem Knopf ist im Kampf gesperrt: Der Dialog
-- öffnet nur außerhalb des Kampfes und schließt sich bei Kampfbeginn (PLAYER_REGEN_DISABLED, dort noch erlaubt).
-- Im Kampf ist /reload ohnehin möglich, der Dialog ist dann aber nicht nötig.

local RELOAD_MACRO = "/reload"

local function InCombat() return InCombatLockdown and InCombatLockdown() end

local function ReloadCombatHint()
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Arcadia Nexus|r " ..
            (L("hubsettings_reload_combat") or "Im Kampf nicht möglich. Bitte nach dem Kampf erneut versuchen."))
    end
end

function HubSettings:_BuildReloadDialog()
    local d = CreateFrame("Frame", "ArcadiaNexus_SettingsReloadDialog", UIParent, "BackdropTemplate")
    d:SetSize(380, 150)
    d:SetFrameStrata("DIALOG")
    d:SetFrameLevel(800)
    d:SetPoint("CENTER", UIParent, "CENTER", 0, 50)
    d:SetBackdrop({
        bgFile   = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile=true, tileEdge=true, edgeSize=16,
        insets={left=5,right=5,top=5,bottom=5},
    })
    d:SetBackdropColor(0.06, 0.05, 0.03, 0.96)
    d:SetBackdropBorderColor(0.90, 0.75, 0.30, 1)
    d:Hide()

    local titleFS = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleFS:SetPoint("TOPLEFT",  d, "TOPLEFT",  14, -14)
    titleFS:SetPoint("TOPRIGHT", d, "TOPRIGHT", -14, -14)
    titleFS:SetJustifyH("CENTER")
    titleFS:SetTextColor(1.00, 0.82, 0.00)
    d._titleFS = titleFS

    local bodyFS = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bodyFS:SetPoint("TOPLEFT",  d, "TOPLEFT",  14, -38)
    bodyFS:SetPoint("TOPRIGHT", d, "TOPRIGHT", -14, -38)
    bodyFS:SetJustifyH("CENTER")
    bodyFS:SetTextColor(0.85, 0.78, 0.60)
    bodyFS:SetWordWrap(true)
    d._bodyFS = bodyFS

    local okBtn = UI.CreatePanelButton(d, L("btn_confirm"), 140, nil,
        "SecureActionButtonTemplate", "ArcadiaNexus_SettingsReloadButton")
    okBtn:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 14, 12)
    -- Ob der Client beim Drücken oder Loslassen auslöst, hängt an ActionButtonUseKeyDown; beide Flanken anmelden.
    okBtn:RegisterForClicks("AnyUp", "AnyDown")
    okBtn:SetAttribute("type", "macro")
    okBtn:SetAttribute("macrotext", RELOAD_MACRO)
    okBtn:SetScript("PreClick", function(self)
        if d._confirmed then return end
        d._confirmed = true
        local fn = d._onConfirm
        local ok = true
        if fn then ok = fn() ~= false end
        if not ok and not InCombat() then self:SetAttribute("type", nil) end
    end)
    okBtn:SetScript("PostClick", function()
        -- Kommt der Client hierher, hat er nicht neu geladen (Abbruch durch onConfirm oder erste Flanke).
        if okBtn:GetAttribute("type") == nil and not InCombat() then d:Hide() end
    end)
    d._confirmBtn = okBtn

    local cancelBtn = UI.CreatePanelButton(d, L("btn_cancel"), 140)
    cancelBtn:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", -14, 12)
    cancelBtn:SetScript("OnClick", function() if not InCombat() then d:Hide() end end)

    d:RegisterEvent("PLAYER_REGEN_DISABLED")
    d:SetScript("OnEvent", function() d:Hide() end)

    self._reloadDialog = d
    return d
end

--- Rückfrage mit Neuladen. onConfirm() läuft vor dem Neuladen; false bricht das Neuladen ab.
function HubSettings:_ShowReloadConfirm(title, body, onConfirm)
    if InCombat() then ReloadCombatHint(); return false end
    if self._confirmDialog then self._confirmDialog:Hide() end
    local d = self._reloadDialog or self:_BuildReloadDialog()
    d._titleFS:SetText(title)
    d._bodyFS:SetText(body)
    d._onConfirm = onConfirm
    d._confirmed = false
    d._confirmBtn:SetAttribute("type", "macro")
    d:Show()
    return true
end

-- ============================================================
-- SHOW / HIDE
-- ============================================================

function HubSettings:Show()
    if self._panel then
        self._panel:Show()
        self:_RefreshSettingsLayout()
        C_Timer.After(0, function() self:_RefreshSettingsLayout() end)
    end
end

--- Alles schließen, was frei am Bildschirm hängt statt im Panel: Ziehrahmen und offene Rückfragen. Läuft beim
--- Seitenwechsel und beim Ausblenden, auch wenn nur der Hub schließt (Audit 1.3.0, N-025).
function HubSettings:_CloseFloating()
    if self._anchorActive     then self:_HideAnchor() end
    if self._gotdAnchorActive then self:_HideGotdAnchor() end
    if self._confirmDialog then self._confirmDialog:Hide() end
    -- Der Neuladen-Dialog trägt einen geschützten Knopf und schließt sich bei Kampfbeginn schon selbst.
    if self._reloadDialog and not InCombat() then self._reloadDialog:Hide() end
end

function HubSettings:Hide()
    if self._panel then self._panel:Hide() end
    self:_CloseFloating()
end

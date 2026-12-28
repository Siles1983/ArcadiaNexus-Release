--[[
    NEXUS GAMING HUB
    Modul: TabsController
    Verantwortlich für: Tab-State, Tab-API, Tab-Button-Bau, Panel-Sichtbarkeit

    Abhängigkeiten (müssen vor diesem Modul geladen sein):
        Core/TabRegistry.lua
        UI/HubTabs/*.lua              (RegisterHubTab)
        UI/UIHelpers.lua
        UI/LayoutConfig.lua

    Öffentliche API:
        ArcadiaNexus.UI.TabState
        ArcadiaNexus.UI.Tabs.SetActive(id, gameId?, groupId?)
        ArcadiaNexus.UI.Tabs.GetActive()
        ArcadiaNexus.UI.Tabs.IsActive(id)
        ArcadiaNexus.UI.Tabs.OnTabChanged(cb)
        ArcadiaNexus.UI.Tabs.RefreshPanelVisibility()
        ArcadiaNexus.UI.Tabs.GetContentMode()          ("sidebar" | "full" | "center", PLAN_SPIELEBIBLIOTHEK Schritt 4)
        ArcadiaNexus.UI.Tabs.RefreshTabButtons()
        ArcadiaNexus.UI.Tabs.RefreshBadges()           (Zahl am Reiter aus tab.getBadge() → n; 0 oder nil = keine)
        ArcadiaNexus.UI.Tabs.RebuildBottomTabs()
        ArcadiaNexus.UI.Tabs.SetFrameRefs(F)
        ArcadiaNexus.UI.Tabs.BuildBottomTabs(parent)
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.UI = ArcadiaNexus.UI or {}
local _L = nil
local function L(key)
    if not _L then _L = ArcadiaNexus.GetLocaleTable("UI") end
    return _L[key]
end

local Layout = ArcadiaNexus.Layout

-- ============================================================
-- STATE
-- ============================================================
ArcadiaNexus.UI.TabState = {
    activeTab              = "GAMES",
    activeCategory         = nil,
    activeSettingsCategory = nil,
    activeScoreGame        = nil, -- erstes sichtbares Spiel mit Bestenliste, siehe GetActiveScoreGame (U-16)
    activeAchCategory      = "ZUSAMMENFASSUNG",
}

--- Aktives Spiel der Bestenliste. Ohne Auswahl das erste sichtbare Spiel mit Bestenliste in Registrierungsreihenfolge
--- (PLAN_ARCHITEKTUR_PAKET9 Schritt 4, U-16; bis 1.2.7 fest "TICTACTOE" im UI-Kern).
function ArcadiaNexus.UI.GetActiveScoreGame()
    local state = ArcadiaNexus.UI.TabState
    if state.activeScoreGame then return state.activeScoreGame end
    local GR, LR = ArcadiaNexus.GameRegistry, ArcadiaNexus.LeaderboardRegistry
    local first = nil
    if GR and GR.Iterate then
        GR.Iterate(GR.FILTER_SIDEBAR, function(info)
            if not first and (not (LR and LR.GetSchema) or LR.GetSchema(info.id)) then first = info.id end
        end)
    end
    state.activeScoreGame = first
    return first
end

local tabCBs = {}
local F = {}

-- ============================================================
-- TAB-API
-- ============================================================
ArcadiaNexus.UI.Tabs = {}

function ArcadiaNexus.UI.Tabs.SetFrameRefs(refs)
    F = refs
    F.tabBtns = F.tabBtns or {}
end

local function StopAllGames()
    if not _G.ArcadiaNexus then return true end
    local GR = ArcadiaNexus.GameRegistry
    if GR and GR.StopActiveGame then
        return GR.StopActiveGame()
    end
    return true
end
ArcadiaNexus.UI.Tabs.StopAllGames = StopAllGames

local function LeaveActiveGame()
    if not _G.ArcadiaNexus then return true end
    local GR = ArcadiaNexus.GameRegistry
    if GR and GR.LeaveActiveGame then
        return GR.LeaveActiveGame()
    end
    return true
end
ArcadiaNexus.UI.Tabs.LeaveActiveGame = LeaveActiveGame

local function ResolveTabLabel(tab)
    if tab.labelKey then
        return L(tab.labelKey) or tab.labelFallback or tab.id
    end
    return tab.label or tab.id
end

--- `isVisible` (Funktion → bool, optional, fehlt = sichtbar): blendet einen Reiter aus der Leiste aus.
local function IsTabVisible(tab)
    if not tab.isVisible then return true end
    local ok, visible = ArcadiaNexus.SafeCall("TabsController isVisible " .. tostring(tab.id), tab.isVisible)
    return ok and visible == true
end

local function DefaultRefreshVisibility(tab, active)
    if tab.contentKey and F[tab.contentKey] then
        if active then F[tab.contentKey]:Show() else F[tab.contentKey]:Hide() end
    end
    if tab.sidebarKey and F[tab.sidebarKey] then
        if active then F[tab.sidebarKey]:Show() else F[tab.sidebarKey]:Hide() end
    end
    if tab.externalPanelKey and F[tab.externalPanelKey] then
        if active then F[tab.externalPanelKey]:Show() else F[tab.externalPanelKey]:Hide() end
    end
end

--- Reiter wechseln. `gameId` (optional): Der Reiter öffnet gleich die Seite dieses Spiels (SETTINGS, SCOREBOARD,
--- ACHIEVEMENTS) oder das Spiel selbst (GAMES); er bekommt die ID als drittes Argument von onBeforeSelect/onSelect.
--- `groupId` (optional, nur ACHIEVEMENTS): Erfolgsgruppe, die dort aufgeklappt wird, viertes Argument. Das Ziel reist mit
--- der Rückfrage einer laufenden Partie mit und verfällt, wenn sie abgelehnt wird; nie vorher in einem Feld merken (N-020).
function ArcadiaNexus.UI.Tabs.SetActive(id, gameId, groupId)
    local Shell = ArcadiaNexus.MatchShell
    if Shell and Shell.ShouldDeferTab and Shell.ShouldDeferTab(id, gameId, groupId) then
        return
    end
    local TR = ArcadiaNexus.TabRegistry
    local tab = TR and TR.GetById(id)
    if not tab or not IsTabVisible(tab) then return end

    if ArcadiaNexus.UI.TabState.activeTab == id and not tab.alwaysActivate and not gameId then return end

    local Nav = ArcadiaNexus.UI and ArcadiaNexus.UI.Navigation
    if Nav and not Nav._pass and Nav.Request({
        kind = "tab",
        target = id,
        purpose = "leave",
        run = function()
            Nav._pass = true
            ArcadiaNexus.UI.Tabs.SetActive(id, gameId, groupId)
            Nav._pass = false
        end,
    }) then
        return
    end

    local prevId = ArcadiaNexus.UI.TabState.activeTab
    local prevTab = TR.GetById(prevId)
    local GS = ArcadiaNexus.GameSession
    if GS and GS.ReleaseResumeFailure then GS:ReleaseResumeFailure() end

    if tab.onBeforeSelect then
        ArcadiaNexus.SafeCall("TabsController onBeforeSelect " .. tostring(tab.id), tab.onBeforeSelect, tab, prevTab, gameId, groupId)
    end

    if prevTab and prevTab.onDeselect and prevId ~= id then
        local ran, proceed = ArcadiaNexus.SafeCall("TabsController onDeselect " .. tostring(prevTab.id), prevTab.onDeselect, prevTab, tab)
        if not ran or proceed == false then return end
    end

    ArcadiaNexus.UI.TabState.activeTab = id
    ArcadiaNexus.UI.Tabs.RefreshPanelVisibility()
    ArcadiaNexus.UI.Tabs.RefreshTabButtons()

    for _, cb in ipairs(tabCBs) do
        cb(id, prevId)
    end

    if tab.onSelect then
        ArcadiaNexus.SafeCall("TabsController onSelect " .. tostring(tab.id), tab.onSelect, tab, prevTab, gameId, groupId)
    end
end

function ArcadiaNexus.UI.Tabs.GetActive()  return ArcadiaNexus.UI.TabState.activeTab end
function ArcadiaNexus.UI.Tabs.IsActive(id) return ArcadiaNexus.UI.TabState.activeTab == id end
function ArcadiaNexus.UI.Tabs.OnTabChanged(cb)
    if type(cb) == "function" then table.insert(tabCBs, cb) end
end

-- ============================================================
-- PANEL-SICHTBARKEIT
-- ============================================================

--- Ankerart des Inhaltsbereichs für einen Reiter (PLAN_SPIELEBIBLIOTHEK Schritt 4): tab.contentMode (Text oder
--- Funktion(state) → "sidebar" | "full" | "center"), sonst aus hasSidebar.
local function ContentMode(tab)
    if not tab then return "full" end
    local mode = tab.contentMode
    if type(mode) == "function" then
        local ok, r = ArcadiaNexus.SafeCall("TabsController", mode, ArcadiaNexus.UI.TabState)
        mode = ok and r or nil
    end
    if mode == "sidebar" or mode == "full" or mode == "center" then return mode end
    return tab.hasSidebar and "sidebar" or "full"
end

--- Ankerart des aktiven Reiters.
function ArcadiaNexus.UI.Tabs.GetContentMode()
    local TR = ArcadiaNexus.TabRegistry
    return ContentMode(TR and TR.GetById(ArcadiaNexus.UI.TabState.activeTab))
end

function ArcadiaNexus.UI.Tabs.RefreshPanelVisibility()
    local TR = ArcadiaNexus.TabRegistry
    if not TR then return end

    local activeId = ArcadiaNexus.UI.TabState.activeTab
    local activeTab = TR.GetById(activeId)

    for _, tab in ipairs(TR.GetAll()) do
        local active = tab.id == activeId
        if tab.refreshVisibility then
            ArcadiaNexus.SafeCall("TabsController refreshVisibility " .. tostring(tab.id), tab.refreshVisibility, active, F, ArcadiaNexus.UI.TabState)
        else
            DefaultRefreshVisibility(tab, active)
        end
    end

    if F.content then
        F.content:ClearAllPoints()
        local left, top, right, bottom = Layout.GetContentAnchors(ContentMode(activeTab))
        F.content:SetPoint("TOPLEFT", F.main, "TOPLEFT", left, top)
        F.content:SetPoint("BOTTOMRIGHT", F.main, "BOTTOMRIGHT", right, bottom)
    end

    if F.contentLabelFS and activeTab and activeTab.getContentLabel then
        local ok, label = ArcadiaNexus.SafeCall("TabsController getContentLabel " .. tostring(activeTab.id), activeTab.getContentLabel, ArcadiaNexus.UI.TabState)
        if ok and label then
            F.contentLabelFS:SetText(label)
        end
    end
end

-- ============================================================
-- TAB-BUTTON REFRESH
-- ============================================================
function ArcadiaNexus.UI.Tabs.RefreshTabButtons()
    for _, btn in ipairs(F.tabBtns or {}) do
        local active = btn.tabID == ArcadiaNexus.UI.TabState.activeTab

        if btn.tLeftA  then btn.tLeftA:SetShown(active)     end
        if btn.tMidA   then btn.tMidA:SetShown(active)      end
        if btn.tRightA then btn.tRightA:SetShown(active)    end
        if btn.tLeft   then btn.tLeft:SetShown(not active)  end
        if btn.tMid    then btn.tMid:SetShown(not active)   end
        if btn.tRight  then btn.tRight:SetShown(not active) end
        if btn.shadow  then btn.shadow:SetShown(active)     end

        if btn.hl  then btn.hl:SetShown(not active)  end
        if btn.hlR then btn.hlR:SetShown(not active) end
        if btn.hlM then btn.hlM:SetShown(not active) end

        if btn.labelFS then
            if active then
                btn.labelFS:SetTextColor(1.00, 0.82, 0.00)
                btn.labelFS:SetFontObject("GameFontNormal")
            else
                btn.labelFS:SetTextColor(0.60, 0.50, 0.35)
                btn.labelFS:SetFontObject("GameFontNormalSmall")
            end
        end
    end
end

--- Rot-goldene Plakette mit Zahl an der oberen rechten Ecke des Reiters.
function ArcadiaNexus.UI.Tabs.RefreshBadges()
    for _, btn in ipairs(F.tabBtns or {}) do
        local tab = ArcadiaNexus.TabRegistry.GetById(btn.tabID)
        local count = 0
        if tab and tab.getBadge then
            local ok, n = ArcadiaNexus.SafeCall("TabsController getBadge " .. tostring(tab.id), tab.getBadge)
            count = ok and tonumber(n) or 0
        end
        if count > 0 and not btn.badge then
            btn.badge = ArcadiaNexus.UI.CreatePlaque(btn)
            btn.badge:SetPoint("CENTER", btn, "TOPRIGHT", -8, -8)
        end
        if btn.badge then
            btn.badge:SetLabel(tostring(count))
            btn.badge:SetShown(count > 0)
        end
    end
end

-- ============================================================
-- TAB-BUTTON-BAU
-- ============================================================
local function CreateTabButton(parent, tab, tabW, spacing, index, startX)
    local btn, reused = ArcadiaNexus.UI.AcquireNamedFrame("Button", "NexusTabBtn_" .. tab.id, parent)
    btn:SetSize(tabW, Layout.tabs.height)
    btn:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", startX + (index - 1) * (tabW + spacing), 15)
    btn.tabID = tab.id
    btn:SetFrameStrata(parent:GetFrameStrata())
    btn:SetFrameLevel(parent:GetFrameLevel() + 7)

    if reused then
        if btn.labelFS then
            btn.labelFS:SetText(ResolveTabLabel(tab))
        end
        return btn
    end

    local shadow = btn:CreateTexture(nil, "BACKGROUND", nil, -1)
    shadow:SetTexture("Interface\\Buttons\\WHITE8X8")
    shadow:SetPoint("TOPLEFT",  btn, "BOTTOMLEFT",  6, 2)
    shadow:SetPoint("TOPRIGHT", btn, "BOTTOMRIGHT", -6, 2)
    shadow:SetHeight(6)
    shadow:SetVertexColor(0, 0, 0, 0.35)
    btn.shadow = shadow

    local tLeftA = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
    tLeftA:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Header")
    tLeftA:SetSize(21, 59); tLeftA:SetPoint("TOPLEFT", btn, "TOPLEFT", -4, 0)
    tLeftA:SetTexCoord(0.47265625, 0.513671875, 0.76953125, 1.0); tLeftA:Hide()
    btn.tLeftA = tLeftA

    local tRightA = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
    tRightA:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Header")
    tRightA:SetSize(18, 59); tRightA:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 4, 0)
    tRightA:SetTexCoord(0.685546875, 0.720703125, 0.76953125, 1.0); tRightA:Hide()
    btn.tRightA = tRightA

    local tMidA = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
    tMidA:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Header")
    tMidA:SetPoint("TOPLEFT",  tLeftA,  "TOPRIGHT", 0, 0)
    tMidA:SetPoint("TOPRIGHT", tRightA, "TOPLEFT",  0, 0)
    tMidA:SetHeight(59)
    tMidA:SetTexCoord(0.513671875, 0.685546875, 0.76953125, 1.0); tMidA:Hide()
    btn.tMidA = tMidA

    local tLeft = btn:CreateTexture(nil, "BACKGROUND", nil, 0)
    tLeft:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Header")
    tLeft:SetSize(21, 49); tLeft:SetPoint("TOPLEFT", btn, "TOPLEFT", -4, 0)
    tLeft:SetTexCoord(0.47265625, 0.513671875, 0.76953125, 1.0)
    tLeft:SetVertexColor(0.6, 0.6, 0.6); btn.tLeft = tLeft

    local tRight = btn:CreateTexture(nil, "BACKGROUND", nil, 0)
    tRight:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Header")
    tRight:SetSize(18, 49); tRight:SetPoint("TOPRIGHT", btn, "TOPRIGHT", 4, 0)
    tRight:SetTexCoord(0.685546875, 0.720703125, 0.76953125, 1.0)
    tRight:SetVertexColor(0.6, 0.6, 0.6); btn.tRight = tRight

    local tMid = btn:CreateTexture(nil, "BACKGROUND", nil, 0)
    tMid:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Header")
    tMid:SetPoint("TOPLEFT",  tLeft,  "TOPRIGHT", 0, 0)
    tMid:SetPoint("TOPRIGHT", tRight, "TOPLEFT",  0, 0)
    tMid:SetHeight(49)
    tMid:SetTexCoord(0.513671875, 0.685546875, 0.76953125, 1.0)
    tMid:SetVertexColor(0.6, 0.6, 0.6); btn.tMid = tMid

    local tHL = btn:CreateTexture(nil, "HIGHLIGHT", nil, 0)
    btn.hl = tHL
    tHL:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Header")
    tHL:SetSize(32, 49)
    tHL:SetPoint("TOPLEFT", tLeft, "TOPLEFT", -3, 0)
    tHL:SetTexCoord(0.720703125, 0.783203125, 0.76953125, 1.0)
    tHL:SetBlendMode("ADD")

    local tHL_R = btn:CreateTexture(nil, "HIGHLIGHT", nil, 0)
    btn.hlR = tHL_R
    tHL_R:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Header")
    tHL_R:SetSize(18, 49)
    tHL_R:SetPoint("TOPRIGHT", tRight, "TOPRIGHT", 0, 0)
    tHL_R:SetTexCoord(0.923828125, 0.986328125, 0.76953125, 1.0)
    tHL_R:SetBlendMode("ADD")

    local tHL_M = btn:CreateTexture(nil, "HIGHLIGHT", nil, 0)
    btn.hlM = tHL_M
    tHL_M:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Header")
    tHL_M:SetHeight(49)
    tHL_M:SetPoint("LEFT",  tHL,   "RIGHT", 0, 0)
    tHL_M:SetPoint("RIGHT", tHL_R, "LEFT",  0, 0)
    tHL_M:SetTexCoord(0.783203125, 0.923828125, 0.76953125, 1.0)
    tHL_M:SetBlendMode("ADD")

    local labelFS = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    labelFS:SetPoint("CENTER", btn, "CENTER", 0, -3)
    labelFS:SetText(ResolveTabLabel(tab))
    labelFS:SetTextColor(0.60, 0.50, 0.35)
    btn.labelFS = labelFS

    btn:SetScript("OnClick", function(self)
        ArcadiaNexus.UI.Tabs.SetActive(self.tabID)
    end)

    return btn
end

function ArcadiaNexus.UI.Tabs.BuildBottomTabs(parent)
    F.tabBtns = F.tabBtns or {}

    local TR = ArcadiaNexus.TabRegistry
    local tabs = {}
    for _, tab in ipairs(TR and TR.GetAll() or {}) do
        if IsTabVisible(tab) then tabs[#tabs + 1] = tab end
    end
    local tabW = Layout.tabs.buttonWidth
    local spacing = Layout.tabs.spacing
    local totalWidth = (#tabs * tabW) + ((#tabs - 1) * spacing)
    local startX = (parent:GetWidth() - totalWidth) / 2

    for i, tab in ipairs(tabs) do
        local btn = CreateTabButton(parent, tab, tabW, spacing, i, startX)
        table.insert(F.tabBtns, btn)
    end

    ArcadiaNexus.UI.Tabs.RefreshTabButtons()
    ArcadiaNexus.UI.Tabs.RefreshBadges()
end

-- K-02: TabRegistry meldet neue Hub-Reiter per Ereignis.
if ArcadiaNexus.Engine and ArcadiaNexus.Engine.On then ArcadiaNexus.Engine:On("HUB_TABS_CHANGED", function() ArcadiaNexus.UI.Tabs.RebuildBottomTabs() end) end

function ArcadiaNexus.UI.Tabs.RebuildBottomTabs()
    if not F.main then return end

    for _, btn in ipairs(F.tabBtns or {}) do
        btn:Hide()
    end
    F.tabBtns = {}

    ArcadiaNexus.UI.Tabs.BuildBottomTabs(F.main)
end

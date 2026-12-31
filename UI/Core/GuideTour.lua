-- Erststart-Tour für Hub-Tabs, Profilboxen und Arcadia-Einstellungen.
-- Weitere Hub- und Settings-Tabs werden aus den Registries übernommen.
local ArcadiaNexus = _G.ArcadiaNexus
local A = _G.ArcadiaNexus
local Tour = {}
A.GuideTour = Tour

-- Version 3 (1.2.9, PLAN_SETTINGSPANEL): Seiten der neuen Einstellungen, Verlauf im Profil.
-- Wer noch Version 1 gesehen hat, bekommt die Tour einmal erneut; nach Version 2 nicht (E-SP7).
local VERSION = 3
local RESHOW_BELOW = 2
-- Hub- und Settings-Reiter getrennt: beide kennen die ID GAMES (Befund 2026-11-21: der Settings-Reiter „Spiele“
-- zeigte den Text des Hub-Reiters).
local hubDescriptions = {
    GAMES = "tour_hub_games",
    MATCH = "tour_hub_match",
    SCOREBOARD = "tour_hub_scoreboard",
    ACHIEVEMENTS = "tour_hub_achievements",
    COLLECTIONS = "tour_hub_collections",
    PROFIL = "tour_hub_profil",
    SETTINGS = "tour_hub_settings",
}
local settingsDescriptions = {
    DISPLAY = "tour_settings_display",
    NOTICES = "tour_settings_notices",
    GAMES = "tour_settings_games",
    PROFILES = "tour_settings_profiles",
    DATA = "tour_settings_data",
    GAMEPAD = "tour_settings_gamepad",
}

local function L(key)
    return A.LocaleText("UI", key) or key
end

local function State()
    local store = A.ClientSettingsStore
    if not store or not store.GetGuideTour then return nil end
    return store.GetGuideTour({version=VERSION, status="unseen"})
end

local function SaveState(state)
    A.ClientSettingsStore.SetGuideTour(state)
end

local function TabLabel(tab)
    local L = A.GetLocaleTable("UI")
    return tab.labelKey and L[tab.labelKey] or tab.labelFallback or tab.label or tab.id
end

local function BuildSteps()
    local steps = {{kind="intro", title=L("tour_intro_title"), body=L("tour_intro_body")}}
    local TR = A.TabRegistry
    if TR then
        for _, tab in ipairs(TR.GetAll()) do
            if not tab.isVisible or tab.isVisible() then
                local desc = hubDescriptions[tab.id]
                steps[#steps + 1] = {kind="hub", id=tab.id, title=TabLabel(tab), body=desc and L(desc) or L("tour_hub_fallback")}
                if tab.id == "PROFIL" then
                    local UL = A.GetLocaleTable("UI")
                    local boxes = {
                        {UL.stats_header_profile, L("tour_profile_box1")},
                        {UL.stats_header_games, L("tour_profile_box2")},
                        {UL.stats_header_challenges, L("tour_profile_box3")},
                        {UL.stats_box_showcase, L("tour_profile_box4")},
                        {UL.stats_view_history, L("tour_profile_history")},
                    }
                    if A.UI.MailVisible() then boxes[6] = {UL.stats_view_mail, L("tour_profile_mail")} end
                    boxes[7] = {UL.stats_custom_start, L("tour_profile_custom")}
                    for i = 1, 7 do
                        local item = boxes[i] -- 6 fehlt ohne Postfach
                        if item then steps[#steps + 1] = {kind="profile", id=i, title=item[1], body=item[2]} end
                    end
                end
            end
        end
    end
    local HSTR = A.HubSettingsTabRegistry
    if HSTR then
        -- Reihenfolge der Leiste (Gruppen); Seiten ohne Eintrag (`nav = false`, Kompendium) haben keinen Schritt.
        for _, group in ipairs(HSTR.GetGroups()) do
            for _, tab in ipairs(group.tabs) do
                local desc = settingsDescriptions[tab.id]
                steps[#steps + 1] = {kind="settings", id=tab.id, title=TabLabel(tab), body=desc and L(desc) or tab.tooltip or L("tour_settings_fallback")}
            end
        end
    end
    steps[#steps + 1] = {kind="end", title=L("tour_end_title"), body=L("tour_end_body")}
    return steps
end

local function FindTabButton(id)
    local F = A.UI.GetF and A.UI.GetF()
    for _, btn in ipairs(F and F.tabBtns or {}) do
        if btn.tabID == id then return btn end
    end
end

local function FindTarget(step)
    if step.kind == "hub" then return FindTabButton(step.id) end
    if step.kind == "profile" then
        local S = A.StatsUI
        return S and S._tourBoxes and S._tourBoxes[step.id]
    end
    if step.kind == "settings" then
        local HS = A.HubSettings
        return HS and HS._tabBtns and HS._tabBtns[step.id]
    end
end

function Tour:_Build(main)
    if self._card then return end
    local outline = CreateFrame("Frame", nil, main, "BackdropTemplate")
    -- ContentChrome liegt als DIALOG-Child über dem normalen Hub-Inhalt.
    -- Eine eigene höhere Strata hält Fokusrahmen und Tourkarte darüber.
    outline:SetFrameStrata("FULLSCREEN_DIALOG")
    outline:SetFrameLevel(100)
    outline:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", edgeSize=18, insets={left=0,right=0,top=0,bottom=0}})
    outline:SetBackdropBorderColor(1, 0.82, 0, 1)
    outline:EnableMouse(false)
    outline:Hide()
    self._outline = outline

    local card = CreateFrame("Frame", nil, main, "BackdropTemplate")
    card:SetSize(430, 155)
    card:SetFrameStrata("FULLSCREEN_DIALOG")
    card:SetFrameLevel(110)
    card:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background", edgeFile="Interface\\Tooltips\\UI-Tooltip-Border", edgeSize=16, insets={left=5,right=5,top=5,bottom=5}})
    card:SetBackdropColor(0.04, 0.04, 0.06, 0.98)
    card:SetBackdropBorderColor(1, 0.82, 0, 1)
    self._card = card

    local title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -15)
    title:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, -15)
    title:SetJustifyH("LEFT")
    self._title = title

    local body = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    body:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, -10)
    body:SetHeight(70)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)
    body:SetTextColor(0.90, 0.84, 0.70)
    self._body = body

    local back = A.UI.CreateButton(card, L("tour_btn_back"), 85, 24)
    back:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 14, 12)
    back:SetScript("OnClick", function() Tour:Previous() end)
    self._back = back

    local skip = A.UI.CreateButton(card, L("tour_btn_skip"), 110, 24)
    skip:SetPoint("BOTTOM", card, "BOTTOM", 0, 12)
    skip:SetScript("OnClick", function() Tour:Finish("skipped") end)

    local nextBtn = A.UI.CreateButton(card, L("tour_btn_next"), 95, 24)
    nextBtn:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -14, 12)
    nextBtn:SetScript("OnClick", function() Tour:Next() end)
    self._next = nextBtn

    local progress = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    progress:SetPoint("BOTTOMRIGHT", nextBtn, "TOPRIGHT", 0, 3)
    progress:SetTextColor(0.65, 0.60, 0.48)
    self._progress = progress

    card:Hide()
end

function Tour:_ShowStep()
    local step = self._steps and self._steps[self._index]
    if not step then return end
    if step.kind == "hub" then
        ArcadiaNexus.UI.Tabs.SetActive(step.id)
    elseif step.kind == "profile" then
        ArcadiaNexus.UI.Tabs.SetActive("PROFIL")
        -- Die vier Boxen sind nur in der Übersicht zu sehen.
        if A.StatsUI and A.StatsUI.SetView then A.StatsUI:SetView("overview") end
    elseif step.kind == "settings" then
        ArcadiaNexus.UI.Tabs.SetActive("SETTINGS")
        local HS = A.HubSettings
        if HS then HS:SetActiveTab(step.id) end
    end

    local main = A.UI.GetF and A.UI.GetF().main
    if not main then return end
    self:_Build(main)
    self._title:SetText(step.title or "")
    self._body:SetText(step.body or "")
    self._progress:SetText(self._index .. " / " .. #self._steps)
    self._back:SetEnabled(self._index > 1)
    local label = self._index == #self._steps and L("tour_btn_finish") or L("tour_btn_next")
    self._next:SetLabel(label)
    self._card:ClearAllPoints()
    -- Ziele oben im Profil (obere Boxen, Knöpfe im Kopf): Karte nach unten. Die Boxen lassen sich tauschen.
    if step.kind == "profile" and (step.id >= 5 or A.StatsUI:IsTopBox(A.ProfileLookStore.BOXES[step.id])) then
        self._card:SetPoint("BOTTOM", main, "BOTTOM", 0, 55)
    elseif step.kind == "settings" then
        self._card:SetPoint("BOTTOM", main, "BOTTOM", 0, 55)
    else
        self._card:SetPoint("TOP", main, "TOP", 0, -25)
    end

    local target = FindTarget(step)
    self._outline:ClearAllPoints()
    if target and target:IsShown() then
        self._outline:SetPoint("TOPLEFT", target, "TOPLEFT", -5, 5)
        self._outline:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 5, -5)
        self._outline:Show()
    else
        self._outline:Hide()
    end
    self._card:Show()
end

function Tour:Start()
    if self._active then return end
    local main = A.UI.GetF and A.UI.GetF().main
    if not main or not main:IsShown() or not State() then return end
    self._steps = BuildSteps()
    self._index = 1
    self._active = true
    self:_ShowStep()
end

function Tour:StartIfNeeded()
    local state = State()
    if not state then return end
    -- Sehr alte Tourversion: einmal erneut zeigen, auch wenn sie abgeschlossen/übersprungen wurde.
    if (tonumber(state.version) or 0) < RESHOW_BELOW then
        state.status, state.version = "unseen", VERSION
        SaveState(state)
    end
    if state.status == "unseen" then self:Start() end
end

function Tour:Restart()
    local state = State()
    if not state then return end
    state.status = "unseen"
    SaveState(state)
    if self._active then self:Finish(nil) end
    self:Start()
end

function Tour:Finish(status)
    if status then
        local state = State()
        if state then
            state.status, state.version = status, VERSION
            SaveState(state)
        end
    end
    self._active = false
    if self._card then self._card:Hide() end
    if self._outline then self._outline:Hide() end
end

function Tour:Next()
    if not self._active then return end
    if self._index >= #self._steps then self:Finish("completed"); return end
    self._index = self._index + 1
    self:_ShowStep()
end

function Tour:Previous()
    if not self._active or self._index <= 1 then return end
    self._index = self._index - 1
    self:_ShowStep()
end

function Tour:OnHubHidden()
    if self._active then self:Finish(nil) end
end

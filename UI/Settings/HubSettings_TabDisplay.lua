--[[
    ArcadiaNexus – HubSettings Seite: Darstellung
    UI/Settings/HubSettings_TabDisplay.lua

    PLAN_SETTINGSPANEL Schritt 3 (Abschnitt 3.1): eine Spalte wie die WoW-Einstellungen.
        Fenster:      UI-Skalierung (uiScale) · Fensterposition sperren (lockUI) · Spieleansicht (libraryView) ·
                      Scroll-Geschwindigkeit (scrollStep)
        Beim Spielen: Fokusmodus (Roadmap 1.5 Schritt 2, PLAN_FOKUSMODUS_FEINSCHLIFF) – automatisch (focusAuto),
                      Umschalttaste (focusKey, E-SP3), Sichtbarkeit Hub (focusAlpha), Dauer (focusFadeMs),
                      Sichtbarkeit Controlsleiste (focusBarAlpha)
    „Standard“ (E-SP4): alle Werte dieser Seite.
    Ersetzt die Reiter „Allgemein“ (Teil Fenster) und „Spielansicht“.

    Abhängigkeiten: HubSettings_Core.lua, HubSettings_Kit.lua, UI/Core/FocusMode.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI          = ArcadiaNexus.UI
local HubSettings = ArcadiaNexus.HubSettings
local Kit         = ArcadiaNexus.SettingsKit
local CS          = ArcadiaNexus.ClientSettingsStore

local function L(key)
    return ArcadiaNexus.LocaleText("UI", key)
end

local function FM() return ArcadiaNexus.UI.FocusMode end

local SCALE_DEFAULT = 1.0
local SLIDER_W = 180

local function ApplyLock(locked)
    CS.SetFlag("lockUI", locked)
    local fref = ArcadiaNexus.UI.GetF and ArcadiaNexus.UI.GetF()
    if fref and fref.main then fref.main:SetMovable(not locked) end
end

--- Slider mit Eingabefeld und Einheit als Zeile.
local function SliderRow(page, parent, key, fallback, minV, maxV, step, get, set, unit)
    local slider, edit = Kit.SliderInput(parent, key, fallback, key .. "_tt", minV, maxV, step, get, set)
    local row = page:Row(key, fallback, key .. "_tt", slider, edit, { width = SLIDER_W, gap = 14 })
    local unitFS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    unitFS:SetPoint("LEFT", edit, "RIGHT", 4, 0)
    unitFS:SetText(unit)
    return slider, edit
end

function HubSettings:_BuildTabDisplay(parent)
    local page = Kit.Page(parent)
    self._displayPage = page

    -- ── Fenster ───────────────────────────────────────────────
    page:Section("hubsettings_lock_section", "Fenster")

    local scaleSlider = UI.CreateSlider(parent, "", 1.0, 1.5, 0.1, CS.GetNumber("uiScale", SCALE_DEFAULT),
        function(value)
            if ArcadiaNexus.UI.ApplyScale then ArcadiaNexus.UI.ApplyScale(value) end
        end, true, true)   -- erst beim Loslassen: Der Regler liegt im Hub und würde sonst unter der Maus wegwandern (N-027)
    Kit.Tooltip(scaleSlider, "hubsettings_scale_section", "hubsettings_scale_tt")
    page:Row("hubsettings_scale_section", "UI-Skalierung", "hubsettings_scale_tt", scaleSlider, nil, { width = SLIDER_W })
    self._scaleSlider = scaleSlider
    self._refreshScaleBtns = function()
        if HubSettings._scaleSlider then HubSettings._scaleSlider:SetValue(CS.GetNumber("uiScale", SCALE_DEFAULT)) end
    end

    local lockCB = Kit.Checkbox(parent, "hubsettings_lock_ui", "Fensterposition sperren", "hubsettings_lock_ui_tt")
    lockCB:SetScript("OnClick", function(cb) ApplyLock(cb:GetChecked() and true or false) end)
    page:Row("hubsettings_lock_ui", "Fensterposition sperren", "hubsettings_lock_ui_tt", lockCB)
    self._lockCB = lockCB

    -- Spieleansicht Liste/Raster (PLAN_SPIELEBIBLIOTHEK Schritt 4, E-SB1): Wechsel sofort, ohne /reload
    local viewOpts = {
        { key = "list", label = L("library_view_list") or "Liste" },
        { key = "grid", label = L("library_view_grid") or "Raster" },
    }
    local viewDD = Kit.Dropdown(parent, 120, viewOpts,
        function() return ArcadiaNexus.UI.GetLibraryView() end,
        function(k) ArcadiaNexus.UI.SetLibraryView(k) end,
        "hubsettings_library_view", "hubsettings_library_view_tt")
    page:Row("hubsettings_library_view", "Spieleansicht", "hubsettings_library_view_tt", viewDD)
    self._libraryViewDD = viewDD
    -- Umschalter neben dem Suchfeld (PLAN_BIBLIOTHEK_UMSCHALTER): Dropdown folgt jedem Wechsel
    if ArcadiaNexus.UI.OnLibraryViewChanged and not self._libraryViewHooked then
        self._libraryViewHooked = true
        ArcadiaNexus.UI.OnLibraryViewChanged(function()
            local dd = HubSettings._libraryViewDD
            if dd and dd.RefreshDisplay then dd.RefreshDisplay() end
        end)
    end

    -- Mausrad in allen Listen (PLAN_BIBLIOTHEK_FEINSCHLIFF Schritt 4, E-BF6)
    local SS = UI.SCROLL_STEP
    self._scrollStepSlider, self._scrollStepEdit = SliderRow(page, parent, "hubsettings_scroll_step",
        "Scroll-Geschwindigkeit", SS.MIN, SS.MAX, SS.STEP, UI.GetScrollStep, UI.SetScrollStep, "px")

    -- ── Beim Spielen (Fokusmodus) ─────────────────────────────
    page:Section("hubsettings_section_ingame", "Beim Spielen")

    local autoCB = Kit.Checkbox(parent, "hubsettings_focus_auto", "Hub beim Spielstart ausblenden", "hubsettings_focus_auto_tt")
    autoCB:SetScript("OnClick", function(cb) FM().SetAuto(cb:GetChecked() and true or false) end)
    page:Row("hubsettings_focus_auto", "Hub beim Spielstart ausblenden", "hubsettings_focus_auto_tt", autoCB)
    self._focusAutoCB = autoCB

    local keyOpts = {}
    for _, k in ipairs(FM().KEYS) do keyOpts[#keyOpts + 1] = { key = k, label = k } end
    local keyDD = Kit.Dropdown(parent, 100, keyOpts,
        function() return FM().GetKey() end,
        function(k) FM().SetKey(k) end,
        "hubsettings_focus_key", "hubsettings_focus_key_tt")
    page:Row("hubsettings_focus_key", "Umschalttaste", "hubsettings_focus_key_tt", keyDD)
    self._focusKeyDD = keyDD
    page:Note("hubsettings_focus_key_hint",
        "|cffffaa00Solange ein Spiel offen ist, überdeckt die Taste ihre normale Belegung. Danach gilt die normale Belegung wieder.|r")

    self._focusAlphaSlider, self._focusAlphaEdit = SliderRow(page, parent, "hubsettings_focus_alpha",
        "Sichtbarkeit des Hubs", 0, 100, FM().ALPHA_STEP,
        function() return FM().GetAlpha() end, function(v) return FM().SetAlpha(v) end, "%")
    self._focusFadeSlider, self._focusFadeEdit = SliderRow(page, parent, "hubsettings_focus_fade",
        "Dauer des Ausblendens", 0, FM().FADE_MAX_MS / 1000, FM().FADE_STEP_MS / 1000,
        function() return FM().GetFadeSeconds() end, function(v) return FM().SetFadeSeconds(v) end, "s")
    self._focusBarSlider, self._focusBarEdit = SliderRow(page, parent, "hubsettings_focus_bar",
        "Sichtbarkeit der Controlsleiste", FM().BAR_MIN, 100, FM().ALPHA_STEP,
        function() return FM().GetBarAlpha() end, function(v) return FM().SetBarAlpha(v) end, "%")

    page:Finish(560) -- vorläufige Breite; refreshLayout setzt die echte
end

--- Steuerelemente aus den gespeicherten Werten auffrischen (beim Öffnen und nach „Standard“).
function HubSettings:_RefreshDisplay()
    if not self._focusAutoCB then return end
    if self._refreshScaleBtns then self._refreshScaleBtns() end
    self._lockCB:SetChecked(CS.GetFlag("lockUI", false))
    self._focusAutoCB:SetChecked(FM().GetAuto())
    if self._focusKeyDD and self._focusKeyDD.RefreshDisplay then self._focusKeyDD.RefreshDisplay() end
    if self._libraryViewDD and self._libraryViewDD.RefreshDisplay then self._libraryViewDD.RefreshDisplay() end
    local s = UI.GetScrollStep()
    self._scrollStepSlider:SetValue(s)
    self._scrollStepEdit:SetText(tostring(s))
    local a = FM().GetAlpha()
    self._focusAlphaSlider:SetValue(a)
    self._focusAlphaEdit:SetText(tostring(a))
    local f = FM().GetFadeSeconds()
    self._focusFadeSlider:SetValue(f)
    self._focusFadeEdit:SetText(tostring(f))
    local b = FM().GetBarAlpha()
    self._focusBarSlider:SetValue(b)
    self._focusBarEdit:SetText(tostring(b))
end

--- „Standard“ (E-SP4): Skalierung, Sperre, Spieleansicht (Liste), Kachelgröße, Scroll-Geschwindigkeit und alle Fokuswerte.
function HubSettings:_DefaultsDisplay()
    if ArcadiaNexus.UI.ApplyScale then ArcadiaNexus.UI.ApplyScale(SCALE_DEFAULT) else CS.SetNumber("uiScale", SCALE_DEFAULT) end
    ApplyLock(false)
    ArcadiaNexus.UI.SetLibraryView("list")
    UI.SetLibraryColumns(UI.LIBRARY_COLUMNS.DEFAULT)
    UI.SetScrollStep(UI.SCROLL_STEP.DEFAULT)
    local fm = FM()
    fm.SetAuto(false)
    fm.SetKey(fm.DEFAULT_KEY)
    fm.SetAlpha(fm.DEFAULT_ALPHA)
    fm.SetFadeMs(fm.DEFAULT_FADE_MS)
    fm.SetBarAlpha(fm.DEFAULT_BAR_ALPHA)
end

ArcadiaNexus.RegisterHubSettingsTab({
    id            = "DISPLAY",
    labelKey      = "hubsettings_tab_display",
    tooltipKey    = "hubsettings_tab_display_tt",
    labelFallback = "Darstellung",
    order         = 10,
    group         = "arcadia",
    buildContent  = function(parent) HubSettings:_BuildTabDisplay(parent) end,
    refreshLayout = function(hs, pw)
        if hs._displayPage then hs._displayPage:Finish(pw) end
    end,
    onSelect      = function(hs) hs:_RefreshDisplay() end,
    defaults      = function() HubSettings:_DefaultsDisplay() end,
})

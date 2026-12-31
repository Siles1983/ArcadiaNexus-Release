--[[
    ArcadiaNexus – Profil-Reiter: Anpassen
    UI/Panels/Stats_Customize.lua

    „Make It Yours“, Schritt 2 (docs/GDD/Arcadia Profile/01_GDD.md, §4 bis §6). Knopf „Anpassen“ im Profilkopf der Übersicht.
        - im Kopf: „Elemente“ (Titel, Tavern Gold, Login-Serie, Titel in der Kopfzeile des Hubs), „Standard“, „Fertig“
        - an jeder Box: „Verschieben“ (Ziel anklicken oder mit der Maus ziehen, zwei Boxen tauschen) und „Inhalt“ (Präsentationsbox: Stats_Showcase.lua)
        - jede Änderung ist sofort zu sehen und gespeichert (ProfileLookStore)
    Über jeder Box liegt dabei eine Decke, darum ruhen die Klicks auf die Inhalte. Der Modus endet mit „Fertig“, beim
    Wechsel der Ansicht (Stats:SetView) und beim Verlassen des Reiters.
    Gamepad: Kreis bricht zuerst ein Verschieben ab, dann beendet es den Modus (Stats.GRID_PAD).

    Abhängigkeiten: Stats_UI.lua, Stats_History.lua (SetView), HubSettings_Core.lua (Rückfrage), HubSettings_Kit.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI          = ArcadiaNexus.UI
local Stats       = ArcadiaNexus.StatsUI
local HubSettings = ArcadiaNexus.HubSettings
local Kit         = ArcadiaNexus.SettingsKit
local Look        = ArcadiaNexus.ProfileLookStore

local WHITE   = "Interface\\Buttons\\WHITE8X8"
local ROW_Y   = -38      -- zweite Zeile im Kopf, unter den Umschaltern
local PANEL_W = 300
local LINE_H  = 26
local GOLD    = { 1.00, 0.82, 0.00 }
local GREEN   = { 0.35, 0.85, 0.40 }
local THEME_W = 150
Stats.THEME_SPACE = THEME_W + 8  -- so viel macht der Titel im Kopf der Theme-Auswahl Platz
local CASE    = "showcase"  -- die Präsentationsbox hat ein eigenes Fenster (Stats_Showcase.lua)

local C = { covers = {} }   -- Bedienelemente; on = Modus an, moving = Box, die gerade verschoben wird
Stats._customize = C

local function L(key) return ArcadiaNexus.LocaleText("UI", key) end

--- Rahmen des Gamepads auf f setzen, wenn er gerade zu sehen ist.
local function PadTo(f)
    local GF = UI.GamepadFocus
    if GF and GF.IsShown() then GF:SetCurrent(f) end
end

-- ============================================================
-- VERSCHIEBEN
-- ============================================================

local function RefreshCovers()
    for id, cover in pairs(C.covers) do
        local source, target = C.moving == id, C.moving ~= nil and C.moving ~= id
        -- Der Knopf der gezogenen Box wird nur durchsichtig: Einem versteckten Rahmen meldet WoW das Loslassen nicht.
        cover.move:SetShown(not target)
        cover.move:SetAlpha(source and 0 or 1)
        cover.content:SetShown(C.moving == nil)
        cover.glow:SetShown(source or target)
        cover.text:SetShown(source or target)
        local c = target and GREEN or GOLD
        cover.glow:SetVertexColor(c[1], c[2], c[3], target and 0.20 or 0.10)
        cover.text:SetTextColor(c[1], c[2], c[3])
        cover.text:SetText(L(target and "stats_custom_drop" or "stats_custom_moving"))
    end
end

local function StartMove(id)
    Stats:_CloseContent()
    C.moving = id
    RefreshCovers()
end

local function StopMove()
    local id = C.moving
    if not id then return false end
    C.moving = nil
    RefreshCovers()
    PadTo(C.covers[id].move)
    return true
end

--- Ziel gewählt: beide Boxen tauschen die Plätze.
local function DropOn(id)
    local from = C.moving
    if not from then return end
    if from ~= id then
        Look.Swap(from, id)
        Stats:_Rebuild()
    end
    StopMove()
end

--- Ziehen mit der Maus: Losgelassen wird über der Box, die unter dem Zeiger liegt.
local function DragStop()
    if not C.moving then return end
    for id, cover in pairs(C.covers) do
        if cover:IsMouseOver() then DropOn(id) return end
    end
    StopMove()
end

local function MakeDraggable(f, id)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() StartMove(id) end)
    f:SetScript("OnDragStop", DragStop)
end

local function BuildCover(id, box)
    local cover = CreateFrame("Button", nil, box)
    cover:SetAllPoints(box)
    cover:SetFrameLevel(box:GetFrameLevel() + 30) -- über Zeilen, Balken und „?“
    cover:SetScript("OnClick", function() DropOn(id) end)
    MakeDraggable(cover, id)
    local shade = cover:CreateTexture(nil, "BACKGROUND")
    shade:SetTexture(WHITE)
    shade:SetVertexColor(0, 0, 0, 0.25)
    shade:SetPoint("TOPLEFT", 4, -4)
    shade:SetPoint("BOTTOMRIGHT", -4, 4)
    cover.glow = cover:CreateTexture(nil, "BORDER")
    cover.glow:SetTexture(WHITE)
    cover.glow:SetPoint("TOPLEFT", 4, -4)
    cover.glow:SetPoint("BOTTOMRIGHT", -4, 4)
    cover.text = cover:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    cover.text:SetPoint("CENTER", cover, "CENTER", 0, 0)
    cover.text:SetShadowOffset(1, -1)

    cover.move = Kit.Button(cover, "stats_custom_move", nil, 100, nil, "stats_custom_move_tt")
    cover.move:SetPoint("TOPLEFT", cover, "TOPLEFT", 6, -3)
    cover.move:SetScript("OnClick", function() if C.moving then DropOn(id) else StartMove(id) end end)
    MakeDraggable(cover.move, id)
    cover.content = Kit.Button(cover, "stats_custom_content", nil, 80, nil,
        id == CASE and "stats_custom_content_case_tt" or "stats_custom_content_tt")
    cover.content:SetPoint("TOPRIGHT", cover, "TOPRIGHT", -6, -3)
    cover.content:SetScript("OnClick", function() Stats:_ToggleContent(id) end)
    cover:Hide()
    C.covers[id] = cover
end

-- ============================================================
-- INHALT: Fenster mit Häkchen je Eintrag
-- ============================================================

local HUB_TITLE = "hubTitle"  -- kein Eintrag des Profils: der Schalter „Titel in der Kopfzeile des Hubs“

local function EntryLabel(area, entry)
    if entry == HUB_TITLE then return L("stats_title_visible") end
    return L("stats_entry_" .. area .. "_" .. entry)
end

local function ToggleEntry(cb)
    local on = UI.GetCheckboxValue(cb)
    C.hint:SetText("")
    if cb.entry == HUB_TITLE then
        Stats:_SetHubTitle(on)
    elseif not Look.SetShown(C.area, cb.entry, on) then
        UI.SetCheckboxValue(cb, true)
        C.hint:SetText(L("stats_custom_last"))
        return
    end
    Stats:_Rebuild()
end

--- Leeres Fenster mit Überschrift (title), Hinweiszeile (hint) und „Schließen“. Solange es offen ist, gehört ihm das Gamepad.
function C.MakeWindow(p)
    local f = CreateFrame("Frame", nil, p, "BackdropTemplate")
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(700) -- unter der Rückfrage (800)
    f:EnableMouse(true)
    f:SetBackdrop({
        bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, edgeSize = 16, insets = { left = 5, right = 5, top = 5, bottom = 5 },
    })
    f:SetBackdropColor(0.06, 0.05, 0.03, 0.97)
    f:SetBackdropBorderColor(0.90, 0.75, 0.30, 1)
    f:Hide()
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", f, "TOP", 0, -14)
    f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 42)
    f.hint:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 42)
    f.hint:SetTextColor(1.00, 0.55, 0.30)
    f.close = Kit.Button(f, "stats_custom_close", nil, 110, nil, "stats_custom_close_tt")
    f.close:SetPoint("BOTTOM", f, "BOTTOM", 0, 12)
    f.close:SetScript("OnClick", function() Stats:_CloseContent() end)
    f._padBack = function() Stats:_CloseContent() end
    f:SetScript("OnShow", function() UI.PushInputOverlay(f) end)
    f:SetScript("OnHide", function() UI.PopInputOverlay(f) end)
    return f
end

local function BuildContent(p)
    local f = C.MakeWindow(p)
    C.panel, C.title, C.hint = f, f.title, f.hint

    C.checks = {}
    local most = 0
    for area, entries in pairs(Look.ENTRIES) do most = math.max(most, #entries + (area == "hero" and 1 or 0)) end
    for i = 1, most do
        local cb = Kit.StyleCheckbox(UI.CreateCheckbox(f, "", 16, 36 + (i - 1) * LINE_H))
        cb:SetScript("OnClick", ToggleEntry)
        C.checks[i] = cb
    end

    C.markLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    C.markLabel:SetText(L("stats_custom_watermark"))
    local marks = {}
    for i, key in ipairs(Look.WATERMARKS) do marks[i] = { key = key, label = L("stats_watermark_" .. key) } end
    C.mark = Kit.Dropdown(f, 160, marks, function() return Look.Get().watermark end, function(key)
        Look.SetWatermark(key)
        Stats:_Rebuild()
    end, "stats_custom_watermark", "stats_custom_watermark_tt")
    C.mark:ClearAllPoints()
    C.mark:SetPoint("LEFT", C.markLabel, "RIGHT", 10, 0)

    f._padStart = C.checks[1]
end

--- Rechte Hälfte des Rasters, wenn die Box links steht, sonst die linke: Die Box selbst bleibt zu sehen.
function C.PlaceWindow(f, area)
    local slot
    for i, id in ipairs(Look.Get().order) do if id == area then slot = i end end
    f:ClearAllPoints()
    if not slot then
        f:SetPoint("TOP", Stats._grid, "TOP", 0, -20)
    elseif slot % 2 == 1 then
        f:SetPoint("CENTER", Stats._grid, "RIGHT", -Stats._grid:GetWidth() / 4, 0)
    else
        f:SetPoint("CENTER", Stats._grid, "LEFT", Stats._grid:GetWidth() / 4, 0)
    end
end

local function OpenContent(area)
    C.area = area
    if area == CASE then return Stats:_OpenShowcaseWindow() end
    local entries = { unpack(Look.ENTRIES[area]) }
    if area == "hero" then entries[#entries + 1] = HUB_TITLE end
    C.title:SetText(L("stats_custom_title_" .. area))
    C.hint:SetText("")
    local shown = Look.Get().shown
    for i, cb in ipairs(C.checks) do
        local entry = entries[i]
        cb.entry = entry
        cb:SetShown(entry ~= nil)
        if entry == HUB_TITLE then
            cb._label:SetText(EntryLabel(area, entry))
            UI.SetCheckboxValue(cb, ArcadiaNexus.ProfileStore.Get().titleVisible ~= false)
        elseif entry then
            cb._label:SetText(EntryLabel(area, entry))
            UI.SetCheckboxValue(cb, shown[area .. "." .. entry])
        end
    end
    local y = 36 + #entries * LINE_H
    local mark = area == "games"
    C.markLabel:SetShown(mark)
    C.mark:SetShown(mark)
    if mark then
        C.markLabel:ClearAllPoints()
        C.markLabel:SetPoint("TOPLEFT", C.panel, "TOPLEFT", 20, -(y + 14))
        C.mark.RefreshDisplay()
        y = y + 40
    end
    C.panel:SetSize(PANEL_W, y + 66)
    C.PlaceWindow(C.panel, area)
    C.panel:Show()
end

function Stats:_CloseContent()
    local area = C.area
    C.area = nil
    if not area then return end
    if area == CASE then Stats._showcase.window:Hide() else C.panel:Hide() end
    if area == "hero" then PadTo(C.elements)
    elseif C.on then PadTo(C.covers[area].content)
    elseif Stats._showcase.pick:IsShown() then PadTo(Stats._showcase.pick) end -- „Auswählen“ außerhalb des Modus
end

function Stats:_ToggleContent(area)
    local was = C.area
    self:_CloseContent() -- zwei Fenster: nie beide zugleich
    if was ~= area then OpenContent(area) end
end

-- ============================================================
-- MODUS
-- ============================================================

function Stats:IsCustomizing() return C.on == true end

local function RefreshMode()
    local overview = Stats._view == "overview"
    C.start:SetShown(overview and not C.on)
    for _, btn in ipairs({ C.theme, C.elements, C.reset, C.done }) do btn:SetShown(C.on == true) end
    for _, cover in pairs(C.covers) do cover:SetShown(C.on == true) end
    Stats:_SetHeroTextWidth()
    RefreshCovers()
end

function Stats:_StartCustomize()
    if C.on then return end
    self:_CloseContent()
    C.on = true
    C.theme.RefreshDisplay() -- das Arcadia-Profil kann gewechselt haben
    RefreshMode()
    self:_RefreshHero() -- Ausgeblendetes im Kopf erscheint abgedunkelt
    PadTo(C.done)
end

--- Beendet den Modus. Auch von Stats:SetView (Wechsel der Ansicht, Verlassen des Reiters).
function Stats:_EndCustomize()
    if not C.start then return end
    self:_CloseContent()
    if C.on then
        C.moving, C.on = nil, nil
        if C.resetAsked then
            C.resetAsked = nil
            HubSettings._confirmDialog:Hide()
        end
        self:_RefreshHero()
        PadTo(C.start)
    end
    RefreshMode()
end

local function AskReset()
    Stats:_CloseContent()
    StopMove()
    HubSettings:_ShowConfirm(L("stats_custom_reset_title"), L("stats_custom_reset_body"), function()
        Look.Reset()
        Stats:_Rebuild()
        C.theme.RefreshDisplay()
    end)
    C.resetAsked = true
end

--- Gamepad in der Übersicht (Stats_UI.lua meldet es mit dem Raster an).
Stats.GRID_PAD = { focus = {
    -- Im Modus zählen in den Boxen nur die Knöpfe der Decke, beim Verschieben nur die Ziele selbst.
    exclude = function(f)
        if not C.on or not UI.GamepadFocus.Within(f, Stats._grid) then return false end
        for id, cover in pairs(C.covers) do
            if f == cover then return C.moving == nil or C.moving == id end
            if f == cover.move or f == cover.content then return C.moving ~= nil end
        end
        return true
    end,
    -- Verschieben begonnen: Der Rahmen springt auf das erste Ziel.
    preferred = function()
        if not C.moving then return nil end
        for _, id in ipairs(Look.Get().order) do if id ~= C.moving then return C.covers[id] end end
    end,
    back = function()
        if not StopMove() then Stats:_EndCustomize() end
    end,
} }

--- Wird von Stats:BuildPanel zuletzt gerufen, wenn Kopf, Raster und alle Ansichten stehen.
function Stats:_BuildCustomize(p)
    local hero = self._hero
    local function HeadButton(key, w, onClick)
        local btn = Kit.Button(hero, key, nil, w, nil, key .. "_tt")
        btn:SetScript("OnClick", onClick)
        return btn
    end
    C.start = HeadButton("stats_custom_start", 110, function() Stats:_StartCustomize() end)
    C.start:SetPoint("TOPRIGHT", hero, "TOPRIGHT", self.SWITCH_X, ROW_Y)
    C.done = HeadButton("stats_custom_done", 84, function() Stats:_EndCustomize() end)
    C.done:SetPoint("TOPRIGHT", hero, "TOPRIGHT", self.SWITCH_X, ROW_Y)
    C.reset = HeadButton("stats_custom_reset", 84, AskReset)
    C.reset:SetPoint("RIGHT", C.done, "LEFT", -4, 0)
    C.elements = HeadButton("stats_custom_elements", 84, function()
        StopMove()
        Stats:_ToggleContent("hero")
    end)
    C.elements:SetPoint("RIGHT", C.reset, "LEFT", -4, 0)
    local themes = {}
    for i, theme in ipairs(UI.ProfileThemes:GetAll()) do themes[i] = { key = theme.id, label = L(theme.labelKey) } end
    C.theme = Kit.Dropdown(hero, THEME_W, themes, function() return UI.ProfileThemes:Get().id end, function(id)
        Look.SetTheme(id)
        Stats:_Rebuild()
    end, "stats_custom_theme", "stats_custom_theme_tt")
    C.theme:ClearAllPoints()
    C.theme:SetPoint("RIGHT", C.elements, "LEFT", -6, 0)
    self._tourBoxes[7] = C.start

    for id, box in pairs(self._boxes) do BuildCover(id, box) end
    BuildContent(p)
    self:_BuildShowcaseWindow(p)
    RefreshMode()
end

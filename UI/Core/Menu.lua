--[[
    ArcadiaNexus – UI/Core/Menu.lua

    Eigenes Menü für Dropdowns und Rechtsklick-Menüs. Aussehen, Maße, Klänge und Bedienung entsprechen dem Menü des
    WoW-Clients (Blizzard_Menu, Stil „WowStyle1“), es benutzt aber keinen Code davon.

    Grund (2026-12-30): Mit eingeschalteter Gamepad-Oberfläche übergibt der Client beim Öffnen und Schließen jedes seiner
    Menüs die Tasten des Controllers. Hat ein Addon das Menü geöffnet, läuft das in dessen Namen und endet mit
    ADDON_ACTION_FORBIDDEN („SetPreferredGamepadInteractTarget()“), danach bei jedem weiteren Fenster bis zum Neuladen.
    Darum im ganzen Addon kein DropdownButton, kein MenuUtil, keine WowStyle-Vorlagen. Wächter: _tools/test_own_menu.py.

    Öffentliche API:
      UI.Menu.OpenContext(owner, entries, maxHeight)   Rechtsklick-Menü am Mauszeiger
      UI.Menu.OpenBelow(owner, entries, onClose, maxHeight)   Auswahlliste unter owner, mindestens so breit wie owner
      UI.Menu.Close() / IsOpen(owner)                  owner freiwillig
      UI.Menu.CreateDropdownButton(parent)             Knopf; braucht dd.GetEntries = function() return entries end;
                                                       dd.maxMenuHeight freiwillig (maxHeight)

      entries: Liste aus
        { title = "Überschrift" }
        { text = "…", onClick = fn, tooltip = function(GameTooltip) … end }      tooltip freiwillig
        { text = "…", onClick = fn, radio = true, checked = bool }
      maxHeight: höher als das wird gerollt.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.UI = ArcadiaNexus.UI or {}
local UI = ArcadiaNexus.UI

local Menu = {}
UI.Menu = Menu

local ENTRY_H, MIN_ENTRY_W, ENTRY_PAD = 20, 50, 20
local LEFT, TOP, RIGHT, BOTTOM = 8, 8, 8, 15
local SCROLL_PAD, SCROLL_STEP = 10, 2 * ENTRY_H

local frame                                     -- wird beim ersten Öffnen gebaut und bleibt
local pool, used = {}, 0
local current                                   -- { owner, onClose, byPad, back } des offenen Menüs

-- ── Einträge ─────────────────────────────────────────────────

local function HideTooltip(owner)
    if GameTooltip:GetOwner() == owner then GameTooltip:Hide() end
end

local function EntryEnter(self)
    self.highlight:Show()
    if self.tooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        self.tooltip(GameTooltip)
        GameTooltip:Show()
    end
end

local function EntryLeave(self)
    self.highlight:Hide()
    HideTooltip(self)
end

local function EntryClick(self)
    local onClick = self.onClick
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    Menu.Close()                                -- zuerst: onClick darf den Besitzer verstecken oder neu bauen
    if onClick then onClick() end
end

local function AcquireEntry(parent)
    used = used + 1
    local e = pool[used]
    if not e then
        e = CreateFrame("Button", nil, parent)
        e.highlight = e:CreateTexture(nil, "BACKGROUND")
        e.highlight:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        e.highlight:SetBlendMode("ADD")
        e.highlight:SetAllPoints(e)
        e.radio = e:CreateTexture(nil, "ARTWORK", nil, 0)
        e.radio:SetPoint("LEFT", e, "LEFT", -3, 0)
        e.radio:SetAtlas("common-dropdown-tickradial", true)
        e.tick = e:CreateTexture(nil, "ARTWORK", nil, 1)
        e.tick:SetPoint("TOPLEFT", e.radio, "TOPLEFT", 0, 0)
        e.tick:SetAtlas("common-dropdown-icon-radialtick-yellow", true)
        e.text = e:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        e.text:SetHeight(ENTRY_H)
        e.text:SetJustifyH("LEFT")
        e.text:SetWordWrap(false)
        pool[used] = e
    end
    e:SetParent(parent)
    e:ClearAllPoints()
    return e
end

--- Eintrag füllen. Rückgabe: Breite des Inhalts.
local function FillEntry(e, def)
    local isTitle = def.title ~= nil
    e.onClick, e.tooltip = def.onClick, def.tooltip
    e.highlight:Hide()
    e:EnableMouse(not isTitle)
    e:SetScript("OnEnter", not isTitle and EntryEnter or nil)
    e:SetScript("OnLeave", not isTitle and EntryLeave or nil)
    e:SetScript("OnClick", not isTitle and EntryClick or nil)
    e.radio:SetShown(def.radio == true)
    e.tick:SetShown(def.radio == true and def.checked == true)
    e.text:ClearAllPoints()
    if def.radio then
        e.text:SetPoint("LEFT", e.radio, "RIGHT", 1, 0)
    else
        e.text:SetPoint("LEFT", e, "LEFT", 0, 0)
    end
    if isTitle then e.text:SetTextColor(1, 0.82, 0) else e.text:SetTextColor(1, 1, 1) end
    e.text:SetText(def.title or def.text or "")
    local w = e.text:GetUnboundedStringWidth()
    e.text:SetWidth(w + 1)                      -- 1 px Luft, sonst kürzt der Client bei krummen Maßstäben
    if def.radio then w = w + e.radio:GetWidth() + 1 end
    return math.floor(w + 0.5)
end

-- ── Rahmen ───────────────────────────────────────────────────

local function Scroll(delta)
    local s = frame.scroll
    if not s:IsShown() then return end
    s:SetVerticalScroll(math.max(0, math.min(frame.range, s:GetVerticalScroll() - delta * SCROLL_STEP)))
end

local function BuildScroll()
    local s = CreateFrame("ScrollFrame", nil, frame)
    s.child = CreateFrame("Frame", nil, s)
    s:SetScrollChild(s.child)
    s.bar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
    s.bar:SetPoint("TOPLEFT", s, "TOPRIGHT")
    s.bar:SetPoint("BOTTOMLEFT", s, "BOTTOMRIGHT")
    s:SetScript("OnVerticalScroll", function(_, offset)
        s.bar:SetScrollPercentage(frame.range > 0 and offset / frame.range or 0)
    end)
    s.bar:RegisterCallback("OnScroll", function(_, percentage) s:SetVerticalScroll(percentage * frame.range) end)
    return s
end

local function Build()
    frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)                -- Mausrad über dem Menü rollt nie die Seite darunter
    frame:SetScript("OnMouseWheel", function(_, delta) Scroll(delta) end)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAtlas("common-dropdown-bg")
    bg:SetPoint("TOPLEFT", frame, "TOPLEFT", -10, 3)
    bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 10, -3)
    bg:SetAlpha(0.925)
    frame.scroll = BuildScroll()
    frame.range = 0
    -- Klick daneben schließt. Der linke Klick auf den Knopf der Auswahlliste gehört dem Knopf: Er schließt selbst.
    frame:SetScript("OnEvent", function(_, _, button)
        if button ~= "LeftButton" and button ~= "RightButton" or frame:IsMouseOver() then return end
        local owner = current and current.owner
        if button == "LeftButton" and owner and owner.IsMenuOpen and owner:IsMouseOver() then return end
        Menu.Close()
    end)
    frame:SetScript("OnUpdate", function()
        if current and not current.owner:IsVisible() then Menu.Close() end
    end)
    frame:SetScript("OnHide", function() Menu.Close() end)      -- Oberfläche ausgeblendet
    frame._padBack = function() Menu.Close() end
    frame._padScroll = Scroll
end

-- ── Aufbau und Lage ──────────────────────────────────────────

--- Einträge untereinander setzen und die Größe des Menüs bestimmen.
local function Layout(entries, minWidth, maxHeight)
    for i = 1, #pool do pool[i]:Hide() end
    used = 0
    local height = #entries * ENTRY_H
    local scrolls = maxHeight ~= nil and height > maxHeight
    local s = frame.scroll
    local host = scrolls and s.child or frame
    local width = MIN_ENTRY_W
    for _, def in ipairs(entries) do width = math.max(width, FillEntry(AcquireEntry(host), def)) end
    width = math.max(width + ENTRY_PAD, math.floor(minWidth or 0) - LEFT - RIGHT)
    for i = 1, used do
        local e = pool[i]
        e:SetSize(width, ENTRY_H)
        e:SetPoint("TOPLEFT", host, "TOPLEFT", scrolls and 0 or LEFT, -(scrolls and 0 or TOP) - (i - 1) * ENTRY_H)
        e:Show()
    end
    s:SetShown(scrolls)
    s.bar:SetShown(scrolls)
    frame.range = scrolls and height - maxHeight or 0
    if scrolls then
        local barW = s.bar:GetWidth()
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", frame, "TOPLEFT", LEFT, -TOP)
        s:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(RIGHT + barW), BOTTOM)
        s.child:SetSize(width, height)
        s.bar:SetVisibleExtentPercentage(maxHeight / height)
        s.bar:SetPanExtentPercentage(ENTRY_H / frame.range)
        s:SetVerticalScroll(0)
        s.bar:SetScrollPercentage(0)
        frame:SetSize(width + LEFT + RIGHT + barW + SCROLL_PAD, maxHeight + TOP + BOTTOM)
    else
        frame:SetSize(width + LEFT + RIGHT, height + TOP + BOTTOM)
    end
end

--- Ragt das Menü oben oder unten aus dem Bild?
local function OffscreenVertically()
    local bottom, top, screen = frame:GetBottom(), frame:GetTop(), UIParent:GetTop()
    return bottom ~= nil and top ~= nil and screen ~= nil and (bottom < 0 or top > screen)
end

local function Place(point, relativeTo, relativePoint, x, y)
    frame:ClearAllPoints()
    frame:SetPoint(point, relativeTo, relativePoint, x, y)
end

local function PlaceBelow(owner)
    Place("TOPLEFT", owner, "BOTTOMLEFT", 0, 0)
    if OffscreenVertically() then Place("BOTTOMLEFT", owner, "TOPLEFT", 0, 0) end
end

local function GamepadUI()
    local style = C_InputInterfaceStyle and C_InputInterfaceStyle.GetCurrentStyle
    return style ~= nil and style() == 1
end

--- Am Mauszeiger; mit Gamepad steht der irgendwo, dann neben dem Besitzer, zur Bildschirmmitte hin.
local function PlaceContext(owner, byPad)
    local cx, cy = owner:GetCenter()
    local uiScale = UIParent:GetEffectiveScale()
    local vertical, side, otherSide, x, y, relativeTo
    if cx and (byPad or GamepadUI()) then
        local scale = owner:GetEffectiveScale() / uiScale
        local leftHalf = cx * scale < UIParent:GetWidth() / 2
        vertical = cy * scale < UIParent:GetHeight() / 2 and "BOTTOM" or "TOP"
        side, otherSide = leftHalf and "LEFT" or "RIGHT", leftHalf and "RIGHT" or "LEFT"
        relativeTo, x, y = owner, 0, 0
    else
        local px, py = GetCursorPosition()
        vertical, side, relativeTo = "TOP", "LEFT", UIParent
        x, y = px / uiScale - (UIParent:GetLeft() or 0), py / uiScale - (UIParent:GetBottom() or 0)
    end
    local relativePoint = otherSide and vertical .. otherSide or "BOTTOMLEFT"
    Place(vertical .. side, relativeTo, relativePoint, x, y)
    if OffscreenVertically() then
        Place((vertical == "TOP" and "BOTTOM" or "TOP") .. side, relativeTo, relativePoint, x, y)
    end
end

-- ── Öffnen und Schließen ─────────────────────────────────────

--- Mit unserer Gamepad-Steuerung geöffnet? Dann bekommt das Menü deren Rahmen. Manche Knöpfe reagieren auf
--- OnMouseUp, für sie meldet IsPadClick nichts; dort entscheidet, ob der Rahmen darauf steht und die Maus nicht.
local function OpenedByPad(owner)
    local GF = UI.GamepadFocus
    if not GF then return false end
    return GF.IsPadClick() or GF.IsShown() and GF.Current() == owner and not owner:IsMouseOver()
end

local function Open(owner, entries, opts)
    Menu.Close()
    if #entries == 0 then return end
    if not frame then Build() end
    local byPad = OpenedByPad(owner)
    frame:SetFrameStrata(owner:GetFrameStrata() == "TOOLTIP" and "TOOLTIP" or "FULLSCREEN_DIALOG")
    frame:SetFrameLevel(math.min(9000, owner:GetFrameLevel() + 501))
    frame:SetClampedToScreen(false)             -- erst umklappen, dann begrenzen
    Layout(entries, opts.minWidth, opts.maxHeight)
    if opts.below then PlaceBelow(owner) else PlaceContext(owner, byPad) end
    frame:SetClampedToScreen(true)
    current = { owner = owner, onClose = opts.onClose, byPad = byPad }
    frame:RegisterEvent("GLOBAL_MOUSE_DOWN")
    frame:Show()
    if byPad then
        current.back = UI.GamepadFocus.Current()
        frame._padStart = pool[entries[1].title and 2 or 1]
        UI.PushInputOverlay(frame)
    end
end

function Menu.OpenContext(owner, entries, maxHeight)
    Open(owner, entries, { maxHeight = maxHeight })
end

function Menu.OpenBelow(owner, entries, onClose, maxHeight)
    Open(owner, entries, { below = true, minWidth = owner:GetWidth(), onClose = onClose, maxHeight = maxHeight })
end

function Menu.IsOpen(owner)
    return current ~= nil and (owner == nil or current.owner == owner)
end

function Menu.Close()
    local was = current
    if not was then return end
    current = nil                               -- vor Hide: OnHide ruft wieder hierher
    frame:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    frame:Hide()
    for i = 1, used do HideTooltip(pool[i]) end
    if was.byPad then
        UI.PopInputOverlay(frame)
        UI.GamepadFocus:SetCurrent(was.back)
    end
    if was.onClose then was.onClose() end
end

-- ── Knopf der Auswahlliste ───────────────────────────────────

local ARROW = "common-dropdown-a-button"

local function RefreshButton(dd)
    local on = dd:IsEnabled()
    local state = ""
    if not on then state = "-disabled"
    elseif dd.down and dd.over then state = "-pressedhover"
    elseif dd.over then state = "-hover"
    elseif dd.down then state = "-pressed"
    elseif Menu.IsOpen(dd) then state = "-open" end
    local c = on and 1 or 0.5
    dd.Text:SetTextColor(c, c, c)
    dd.Arrow:SetAtlas(ARROW .. state, true)
end

function Menu.CreateDropdownButton(parent)
    local dd = CreateFrame("Button", nil, parent)
    dd:SetSize(120, 25)

    local bg = dd:CreateTexture(nil, "BACKGROUND")
    bg:SetAtlas("common-dropdown-textholder")
    bg:SetPoint("TOPLEFT", dd, "TOPLEFT", -8, 7)
    bg:SetPoint("BOTTOMRIGHT", dd, "BOTTOMRIGHT", 8, -9)
    dd.Arrow = dd:CreateTexture(nil, "OVERLAY")
    dd.Arrow:SetAtlas(ARROW, true)
    dd.Arrow:SetPoint("RIGHT", dd, "RIGHT", 1, -3)
    dd.Text = dd:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    dd.Text:SetWordWrap(false)
    dd.Text:SetJustifyH("LEFT")
    dd.Text:SetHeight(10)
    dd.Text:SetPoint("TOPRIGHT", dd.Arrow, "LEFT", 0, 0)
    dd.Text:SetPoint("TOPLEFT", dd, "TOPLEFT", 8, -8)

    function dd:SetText(text) self.Text:SetText(text or "") end
    function dd:GetText() return self.Text:GetText() end
    function dd:IsMenuOpen() return Menu.IsOpen(self) end
    function dd:CloseMenu() if Menu.IsOpen(self) then Menu.Close() end end

    local function OnClosed()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        RefreshButton(dd)
    end
    function dd:OpenMenu()
        if not self:IsEnabled() or Menu.IsOpen(self) then return end
        Menu.OpenBelow(self, self.GetEntries(), OnClosed, self.maxMenuHeight)
        if Menu.IsOpen(self) then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        RefreshButton(self)
    end

    dd:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or not self:IsEnabled() then return end
        self.down = true
        if not IsShiftKeyDown() then
            if Menu.IsOpen(self) then Menu.Close() else self:OpenMenu() end
        end
        RefreshButton(self)
    end)
    dd:SetScript("OnMouseUp", function(self) self.down = nil; RefreshButton(self) end)
    dd:SetScript("OnEnter", function(self)
        if self:IsEnabled() then self.over = true; RefreshButton(self) end
        if self.Text:IsTruncated() then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.Text:GetText(), 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    dd:SetScript("OnLeave", function(self) self.over = nil; RefreshButton(self); HideTooltip(self) end)
    dd:SetScript("OnShow", function(self) self.down, self.over = nil, nil; RefreshButton(self) end)
    dd:SetScript("OnEnable", RefreshButton)
    dd:SetScript("OnDisable", function(self) self.down, self.over = nil, nil; RefreshButton(self) end)
    RefreshButton(dd)
    return dd
end

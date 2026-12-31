--[[
    ArcadiaNexus – UI/UIHelpers.lua
    Zentralisierte UI-Hilfsfunktionen
    Version: 1.0.0

    Stellt bereit:
      ArcadiaNexus.UI.ClampNotice(x, y) / GetNoticePos(key)   Anker der Einblendungen, immer im Bild
      ArcadiaNexus.UI.CreateBox(parent, title, x, y, w, h)
      ArcadiaNexus.UI.StyleHudStatFrame(frame, alpha)
      ArcadiaNexus.UI.CreateHudStatBox(parent, config)
      ArcadiaNexus.UI.CreateGoldGridFrame(parent, anchor, config)
      ArcadiaNexus.UI.FitTextureInBox(tex, maxW, maxH)
      ArcadiaNexus.UI.CreateWatermarkLogo(parent, config)
      ArcadiaNexus.UI.CreateCheckbox(parent, label, x, y)
      ArcadiaNexus.UI.SetCheckboxValue(checkbox, value)
      ArcadiaNexus.UI.GetCheckboxValue(checkbox)
      ArcadiaNexus.UI.BindCheckboxToDB(checkbox, settings, key)
      ArcadiaNexus.UI.CreateSimpleDropdown(parent, x, y, w, label, options, getCurrent, onChange, tooltip)
      – Knopf und Liste aus UI/Core/Menu.lua (Aussehen des WoW-Clients)
      – options[].tooltip und 9. Argument tooltip (String oder {title, text})

    Alle SettingsPanels sollen diese Funktionen nutzen statt
    lokale Duplikate zu pflegen.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.UI = ArcadiaNexus.UI or {}

local UI = ArcadiaNexus.UI

-- ============================================================
-- EINBLENDUNGEN: ANKER IM BILD HALTEN (PLAN_HUB_FEINSCHLIFF Schritt 5)
-- ============================================================
-- Erfolgsmeldung und Box „Spiel des Tages“ sind gleich groß (AlertFrameSystems) und hängen mit TOP an UIParent TOP.
UI.NOTICE_W, UI.NOTICE_H = 300, 101

--- Position so begrenzen, dass die Einblendung ganz auf dem Bildschirm liegt.
function UI.ClampNotice(x, y)
    local uw, uh = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    if uw <= UI.NOTICE_W or uh <= UI.NOTICE_H then return x, y end
    local maxX = (uw - UI.NOTICE_W) / 2
    return math.max(-maxX, math.min(maxX, x)), math.max(UI.NOTICE_H - uh, math.min(0, y))
end

--- Gespeicherter Anker ("toastAnchor" | "gotdAnchor"), auf den aktuellen Bildschirm begrenzt. Der gespeicherte Wert bleibt.
function UI.GetNoticePos(key)
    local CS = ArcadiaNexus.ClientSettingsStore
    local db = CS and CS.GetAnchor(key)
    return UI.ClampNotice((db and db.x) or 0, (db and db.y) or -200)
end

-- ============================================================
-- SCROLL-GESCHWINDIGKEIT (PLAN_BIBLIOTHEK_FEINSCHLIFF Schritt 4, E-BF6; accountweit)
-- ============================================================
-- Pixel je Mausrad-Schritt für alle Listen mit unserer Bildlaufleiste.
UI.SCROLL_STEP = { KEY = "scrollStep", MIN = 20, MAX = 160, STEP = 10, DEFAULT = 70 }

--- Auf Zehner gerundet und begrenzt; nil bei ungültiger Eingabe.
local function NormalizeScrollStep(v)
    local S = UI.SCROLL_STEP
    v = tonumber(v)
    if not v or v ~= v then return nil end
    return math.max(S.MIN, math.min(S.MAX, math.floor(v / S.STEP + 0.5) * S.STEP))
end

function UI.GetScrollStep()
    local S, CS = UI.SCROLL_STEP, ArcadiaNexus.ClientSettingsStore
    return NormalizeScrollStep(CS and CS.GetNumber(S.KEY, S.DEFAULT)) or S.DEFAULT
end

--- Rückgabe: gespeicherter Wert oder nil bei ungültiger Eingabe. Wirkt ab dem nächsten Mausrad-Schritt.
function UI.SetScrollStep(v)
    local CS = ArcadiaNexus.ClientSettingsStore
    v = NormalizeScrollStep(v)
    if v and CS then CS.SetNumber(UI.SCROLL_STEP.KEY, v) end
    return v
end

--- OnMouseWheel-Handler für ScrollFrames.
function UI.ScrollByWheel(scrollFrame, delta)
    local new = scrollFrame:GetVerticalScroll() - delta * UI.GetScrollStep()
    scrollFrame:SetVerticalScroll(math.max(0, math.min(scrollFrame:GetVerticalScrollRange(), new)))
end

-- ============================================================
-- TASTENWEITERGABE (SetPropagateKeyboardInput, kampfsicher)
-- ============================================================
-- SetPropagateKeyboardInput ist im Kampf gesperrt (ADDON_ACTION_BLOCKED, Befund 2026-11-16: Snake Renderer:402).
-- Spiele rufen stattdessen UI.SetKeyPropagation(frame, an). Im Kampf passiert nichts; damit kein Rahmen die Tastatur
-- verschluckt (Bewegung gesperrt), schalten beim Kampfbeginn (PLAYER_REGEN_DISABLED, dort noch erlaubt) alle bekannten
-- Rahmen auf Weitergabe. Folge: Im Kampf erreichen Spieltasten auch WoW (z. B. Pfeiltasten bewegen den Charakter).
UI._keyPropFrames = UI._keyPropFrames or setmetatable({}, { __mode = "k" })

local function KeyPropWatcher()
    if UI._keyPropWatch or not CreateFrame then return end
    local ok, w = pcall(CreateFrame, "Frame")
    if not (ok and w and w.RegisterEvent and w.SetScript) then return end
    w:RegisterEvent("PLAYER_REGEN_DISABLED")
    w:SetScript("OnEvent", function()
        for f in pairs(UI._keyPropFrames) do pcall(f.SetPropagateKeyboardInput, f, true) end
    end)
    UI._keyPropWatch = w
end

--- @return boolean  true, wenn gesetzt (false im Kampf oder ohne Rahmen)
function UI.SetKeyPropagation(frame, on)
    if not (frame and frame.SetPropagateKeyboardInput) then return false end
    UI._keyPropFrames[frame] = true
    KeyPropWatcher()
    if InCombatLockdown and InCombatLockdown() then return false end
    frame:SetPropagateKeyboardInput(on and true or false)
    return true
end

-- ============================================================
-- EINGABE-OVERLAYS (Tastatursperre bei offenen Dialogen)
-- ============================================================
-- Dialoge melden ihren Rahmen an und ab. Spiele mit eigener Tastatursteuerung
-- fragen UI.IsInputOverlayOpen() und geben die Taste dann weiter. Es zählen nur
-- sichtbare Rahmen: ein verpasstes Abmelden sperrt die Tastatur nie dauerhaft.
-- „Sichtbar“ heißt IsVisible, nicht IsShown: Ein Dialog im Fenster eines anderen Spiels bleibt nach dem Spielwechsel
-- „gezeigt“, ist aber nicht zu sehen (Befund 2026-11-18: Gamepad blieb deshalb in der Fokus-Navigation).
UI._inputOverlays = UI._inputOverlays or {}

function UI.PushInputOverlay(frame)
    if not frame then return end
    local list = UI._inputOverlays
    for i = 1, #list do if list[i] == frame then return end end
    list[#list + 1] = frame
end

function UI.PopInputOverlay(frame)
    local list = UI._inputOverlays
    for i = #list, 1, -1 do
        if list[i] == frame then table.remove(list, i); return end
    end
end

function UI.IsInputOverlayOpen()
    local list = UI._inputOverlays
    for i = 1, #list do
        local f = list[i]
        local visible
        if f.IsVisible then visible = f:IsVisible() else visible = f.IsShown and f:IsShown() end
        if visible then return true end
    end
    return false
end

--- Für OnKeyDown von Spielen: true, wenn die Taste dem offenen Dialog gehört; sie ist dann schon weitergegeben.
--- Eine Taste, die beim Schließen des Dialogs noch gehalten wird, wiederholt sich im Client. Sie gilt darum erst nach
--- dem Loslassen wieder (Audit 1.3.0, N-059). Fehlt das Loslassen (Tastatur zwischendurch aus), genügt eine kurze Pause.
local DIALOG_KEY_HOLD = 1
function UI.DialogTakesKey(frame, key)
    local held, now = frame._dialogKeys, GetTime()
    if not UI.IsInputOverlayOpen() and not (held and held[key] and now - held[key] < DIALOG_KEY_HOLD) then return false end
    if not held then
        held = {}
        frame._dialogKeys = held
        frame:HookScript("OnKeyUp", function(_, released) held[released] = nil end)
    end
    held[key] = now
    UI.SetKeyPropagation(frame, true)
    return true
end

--- Zuletzt angemeldeter, sichtbarer Dialog (oder nil). Die Gamepad-Fokus-Navigation bedient nur dessen Buttons.
function UI.TopInputOverlay()
    local list = UI._inputOverlays
    for i = #list, 1, -1 do
        local f = list[i]
        if f.IsVisible and f:IsVisible() then return f end
    end
    return nil
end

-- ============================================================
-- NAMED-FRAME REUSE (WoW zerstört Frames nicht)
-- ============================================================
-- CreateFrame mit existierendem Globalnamen schlägt fehl bzw. liefert
-- den alten Frame nicht zuverlässig. Rebuilds müssen daher vorhandene
-- benannte Frames wiederverwenden statt sie zu orphanen und neu zu bauen.
function UI.AcquireNamedFrame(frameType, name, parent, template)
    if name then
        local existing = _G[name]
        if existing then
            existing:SetParent(parent)
            existing:ClearAllPoints()
            existing:Show()
            return existing, true
        end
    end
    return CreateFrame(frameType, name, parent, template), false
end

-- ============================================================
-- STYLE CONSTANTS
-- ============================================================

UI.PAD     = 10
UI.BOX_PAD = 8

local DEFAULT_BOX_BG_R,  DEFAULT_BOX_BG_G,  DEFAULT_BOX_BG_B,  DEFAULT_BOX_BG_A  = 0.05, 0.05, 0.08, 0.85
local DEFAULT_BOX_BR_R,  DEFAULT_BOX_BR_G,  DEFAULT_BOX_BR_B,  DEFAULT_BOX_BR_A  = 0.90, 0.75, 0.30, 1
local DEFAULT_LABEL_R,   DEFAULT_LABEL_G,   DEFAULT_LABEL_B                       = 0.90, 0.85, 0.70
local DEFAULT_CB_SIZE = 22

-- ============================================================
-- CreateBox
-- ============================================================
-- Erstellt eine Box im ArcadiaNexus-Stil mit Titel, Divider und Content-Frame.
-- Rückgabe: box, contentFrame
--
-- Identisch mit dem bisherigen lokalen CreateBox-Pattern in allen
-- SettingsPanels. Verwendet BackdropTemplate + WoW-Tooltip-Style.

-- Wenn w == 0: Stretch-Modus – Box spannt von x bis -x (TOPLEFT + TOPRIGHT).
-- inset: optionaler rechter Einzug (Standard = x); nur im Stretch-Modus genutzt.
function UI.CreateBox(parent, title, x, y, w, h, inset)
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    if w == 0 then
        local ri = inset or x
        box:SetPoint("TOPLEFT",  parent, "TOPLEFT",  x,  -y)
        box:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -ri, -y)
        box:SetHeight(h)
    else
        box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        box:SetSize(w, h)
    end
    box:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    box:SetBackdropColor(DEFAULT_BOX_BG_R, DEFAULT_BOX_BG_G, DEFAULT_BOX_BG_B, DEFAULT_BOX_BG_A)
    box:SetBackdropBorderColor(DEFAULT_BOX_BR_R, DEFAULT_BOX_BR_G, DEFAULT_BOX_BR_B, DEFAULT_BOX_BR_A)

    if title and title ~= "" then
        local titleFS = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        titleFS:SetPoint("TOPLEFT", box, "TOPLEFT", UI.PAD, -7)
        titleFS:SetText("|cffffd700" .. title .. "|r")

        local div = box:CreateTexture(nil, "ARTWORK")
        div:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Divider")
        div:SetPoint("TOPLEFT",  box, "TOPLEFT",  4, -22)
        div:SetPoint("TOPRIGHT", box, "TOPRIGHT", -4, -22)
        div:SetHeight(8)
        div:SetHorizTile(true)
    end

    local contentTopOff = (title and title ~= "") and -32 or -UI.PAD
    local content = CreateFrame("Frame", nil, box)
    content:SetPoint("TOPLEFT",     box, "TOPLEFT",     UI.PAD, contentTopOff)
    content:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -UI.PAD, UI.PAD)

    return box, content
end

-- ============================================================
-- CenterBoxTitle
-- ============================================================
-- Zentriert den Titel einer Box horizontal.
-- Aufruf nach UI.CreateBox wenn zentrierter Titel gewünscht.

function UI.CenterBoxTitle(box)
    if not box then return end
    for _, region in ipairs({box:GetRegions()}) do
        if region:GetObjectType() == "FontString" then
            region:ClearAllPoints()
            region:SetPoint("TOP", box, "TOP", 0, -7)
            region:SetJustifyH("CENTER")
            break
        end
    end
end

-- ============================================================
-- CreateCheckbox
-- ============================================================
-- Erstellt eine Checkbox im ArcadiaNexus-Stil.
-- Rückgabe: checkButton
--
-- Verwendet UICheckButtonTemplate (custom UI, NICHT Blizzard Settings API).
-- Standard-Größe: 22×22 (einheitlich über alle Panels).

function UI.CreateCheckbox(parent, label, x, y)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(DEFAULT_CB_SIZE, DEFAULT_CB_SIZE)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)

    local lbl = cb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lbl:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    lbl:SetText(label)
    lbl:SetTextColor(DEFAULT_LABEL_R, DEFAULT_LABEL_G, DEFAULT_LABEL_B)
    cb._label = lbl

    return cb
end

-- Checkbox in der Controls-Leiste: Label rechts neben der Box.
-- Rückgabe: holder, checkbox
function UI.CreateBarCheckbox(parent, label, config)
    local cfg  = config or {}
    local size = cfg.size or 20
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(cfg.w or 120, cfg.h or 36)
    local chk = CreateFrame("CheckButton", nil, holder, "UICheckButtonTemplate")
    chk:SetSize(size, size)
    chk:SetPoint("LEFT", holder, "LEFT", 0, cfg.chkY or -4)
    local lbl = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lbl:SetPoint("LEFT", chk, "RIGHT", 4, 0)
    lbl:SetText(label or "")
    chk._label = lbl
    holder.checkbox = chk
    return holder, chk
end

-- ============================================================
-- Checkbox State Helpers
-- ============================================================

function UI.SetCheckboxValue(checkbox, value)
    if checkbox then
        checkbox:SetChecked(value and true or false)
    end
end

function UI.GetCheckboxValue(checkbox)
    if checkbox then
        return checkbox:GetChecked() and true or false
    end
    return false
end

-- ============================================================
-- BindCheckboxToDB
-- ============================================================
-- Bindet eine Checkbox an ein Settings-Objekt (S:Get / S:Set Pattern).
-- Setzt den initialen Wert und registriert OnClick automatisch.
--
-- settings: Das Settings-Objekt des Spiels (z.B. ArcadiaNexus.SNK_Settings)
-- key:      Der Settings-Key (z.B. "soundEnabled")
--
-- Optional: onChanged(value) — zusätzlicher Callback nach S:Set

function UI.BindCheckboxToDB(checkbox, settings, key, onChanged)
    if not checkbox or not settings or not key then return end

    checkbox:SetChecked(settings:Get(key) and true or false)

    checkbox:SetScript("OnClick", function(self)
        local v = self:GetChecked() and true or false
        settings:Set(key, v)
        if onChanged then
            onChanged(v)
        end
    end)
end

-- ============================================================
-- CreateSimpleDropdown (Knopf und Liste: UI/Core/Menu.lua)
-- ============================================================
-- Erstellt ein Dropdown im modernen Midnight-Stil.
-- Externe API bleibt identisch zu allen Aufrufstellen.
--
-- options: { { key = "xyz", label = "Anzeige", tooltip = "..." }, ... }
-- getCurrent: function() return currentKey end
-- onChange:   function(selectedKey) ... end
-- tooltip:    optional, String oder { title = "...", text = "..." }
--             Hover auf dem geschlossenen Dropdown. Eintraege nutzen opt.tooltip.
--
-- Rückgabe: Button frame
--   :SetEnabled(bool)  — aktiviert/deaktiviert das Dropdown
--   :SetText(str)      — überschreibt den angezeigten Text

local function TooltipTitleAndText(tooltip)
    if type(tooltip) == "table" then
        return tooltip.title or tooltip.label, tooltip.text or tooltip.tooltip
    end
    if type(tooltip) == "string" and tooltip ~= "" then
        return nil, tooltip
    end
    return nil, nil
end

function UI.ShowFrameTooltip(owner, title, text)
    if not owner or not GameTooltip then return end
    if (not title or title == "") and (not text or text == "") then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    if title and title ~= "" then
        GameTooltip:SetText(title, 1, 0.82, 0, 1, true)
        if text and text ~= "" then
            GameTooltip:AddLine(text, 0.92, 0.90, 0.82, true)
        end
    else
        GameTooltip:SetText(text, 0.92, 0.90, 0.82, 1, true)
    end
    GameTooltip:Show()
end

function UI.HideFrameTooltip()
    if GameTooltip then GameTooltip:Hide() end
end

local function FillMenuTooltip(tooltip, title, text)
    if not tooltip then return end
    if title and title ~= "" then
        tooltip:SetText(title, 1, 0.82, 0, 1, true)
        if text and text ~= "" and tooltip.AddLine then
            tooltip:AddLine(text, 0.92, 0.90, 0.82, true)
        end
    elseif text and text ~= "" then
        tooltip:SetText(text, 0.92, 0.90, 0.82, 1, true)
    end
end

function UI.CreateSimpleDropdown(parent, x, y, w, label, options, getCurrent, onChange, tooltip)
    if label and label ~= "" then
        local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lbl:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
        lbl:SetText(label)
        lbl:SetTextColor(DEFAULT_LABEL_R, DEFAULT_LABEL_G, DEFAULT_LABEL_B)
    end

    local dd = UI.Menu.CreateDropdownButton(parent)
    local labelGap = (label and label ~= "") and 14 or 0
    dd:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -(y + labelGap))
    dd:SetWidth(w)

    --- Text der aktuellen Option anzeigen. Rückgabe: false, wenn getCurrent() auf keine passt.
    local function ShowCurrent()
        local cur = getCurrent()
        for _, opt in ipairs(options) do
            if opt.key == cur then
                dd:SetText(opt.label)
                return true
            end
        end
        return false
    end

    -- Erst beim Öffnen gelesen: Aufrufer ändern options zur Laufzeit.
    function dd.GetEntries()
        local entries, cur = {}, getCurrent()
        for i, opt in ipairs(options) do
            local optKey, optLabel, tip = opt.key, opt.label, opt.tooltip
            entries[i] = { text = optLabel, radio = true, checked = optKey == cur, onClick = function()
                if not dd:IsEnabled() then return end
                dd:SetText(optLabel)
                onChange(optKey)
                ShowCurrent()
            end }
            if tip and tip ~= "" then
                entries[i].tooltip = function(tt) FillMenuTooltip(tt, optLabel, tip) end
            end
        end
        return entries
    end

    local function RefreshDisplay()
        if not ShowCurrent() then dd:SetText("") end
    end
    RefreshDisplay()
    dd.RefreshDisplay = RefreshDisplay

    -- Gamepad-Fokus (Roadmap 1.5, 6.6.3): Wert ohne Menü um step Einträge weiterschalten (mit Umlauf).
    function dd:_padCycle(step)
        if self.IsEnabled and not self:IsEnabled() then return end
        local n = #options
        if n == 0 then return end
        local cur, idx = getCurrent(), 1
        for i, opt in ipairs(options) do if opt.key == cur then idx = i end end
        local opt = options[(idx - 1 + step) % n + 1]
        if opt.key ~= cur then onChange(opt.key) end
        RefreshDisplay()
    end

    function dd:SetEnabled(on)
        if on then
            if self.Enable then self:Enable() end
            self:SetAlpha(1)
        else
            if self.CloseMenu then self:CloseMenu() end
            if self.Disable then self:Disable() end
            self:SetAlpha(0.38)
        end
    end

    local tipTitle, tipText = TooltipTitleAndText(tooltip)
    if not tipTitle and not tipText then
        for _, opt in ipairs(options) do
            if opt.tooltip and opt.tooltip ~= "" then
                tipTitle = (label and label ~= "") and label or (ArcadiaNexus.LocaleText and ArcadiaNexus.LocaleText("UI", "dropdown_tip_title") or "")
                tipText = ArcadiaNexus.LocaleText and ArcadiaNexus.LocaleText("UI", "dropdown_tip_text") or ""
                break
            end
        end
    end
    if tipTitle or tipText then
        dd:HookScript("OnEnter", function(self)
            UI.ShowFrameTooltip(self, tipTitle, tipText)
        end)
        dd:HookScript("OnLeave", function()
            UI.HideFrameTooltip()
        end)
    end

    return dd
end

-- ============================================================
-- CreateGuideText
-- ============================================================
-- Erstellt eine Liste von Anleitung-Zeilen im Content-Frame.
-- lines: { "Zeile 1", "Zeile 2", ... }
-- Rückgabe: letztes FontString (für Anker-Referenz)

function UI.CreateGuideText(contentFrame, lines)
    local prev = nil
    for _, line in ipairs(lines) do
        local fs = contentFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        if prev then
            fs:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -3)
        else
            fs:SetPoint("TOPLEFT", contentFrame, "TOPLEFT", 0, 0)
        end
        fs:SetText(line)
        fs:SetTextColor(0.85, 0.80, 0.65)
        fs:SetJustifyH("LEFT")
        fs:SetPoint("RIGHT", contentFrame, "RIGHT", 0, 0)
        prev = fs
    end
    return prev
end

-- ============================================================
-- CreateResetButton
-- ============================================================
-- Standard-Reset unten rechts. Beschriftung fest "Reset" (DE/EN).

function UI.CreateResetButton(parent, label, onReset)
    label = (type(label) == "string" and label ~= "") and label or "Reset"
    local btn = UI.CreateArcadiaButton(parent, label, 140, 30)
    if btn.SetLabel then btn:SetLabel(label) end
    btn:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -UI.BOX_PAD, UI.BOX_PAD)
    btn:SetScript("OnClick", function()
        if onReset then onReset() end
    end)
    return btn
end

-- ============================================================
-- CreateArcadiaButton
-- ============================================================
-- Erstellt einen Button im Blizzard-nativen Stil.
-- Zwei Texturen: statischer Rahmen + bewegliche Innenfläche.
--
-- Struktur:
--   btn (Button)
--    ├─ btn.frame   (Texture, BACKGROUND, statisch)
--    └─ btn.content (Frame, bewegt sich beim Drücken)
--         ├─ btn.bg   (Texture, BACKGROUND – Oberfläche)
--         ├─ btn.glow (Texture, ARTWORK    – Hover ADD)
--         └─ btn.text (FontString, OVERLAY)
--
-- Parameter:
--   parent  – Parent-Frame
--   label   – Beschriftung (optional)
--   width   – Breite (default: 140)
--   height  – Höhe (default: 30)
--
-- Rückgabe: btn
--   btn:SetLabel(text)  – Text dynamisch ändern
--   btn:FitLabel(minW, maxW) – Breite an den aktuellen Text anpassen (nach SetLabel aufrufen)
--   btn:Enable()        – aktivieren
--   btn:Disable()       – deaktivieren

local ARCADIA_BTN_SURFACE = "Interface/AddOns/ArcadiaNexus/UI/Assets/Buttons/button01"
local ARCADIA_BTN_FRAME   = "Interface/AddOns/ArcadiaNexus/UI/Assets/Buttons/button02"
local ARCADIA_BTN_W       = 140
local ARCADIA_BTN_H       = 30
local ARCADIA_BTN_FONT    = "Fonts\\FRIZQT__.TTF"
local ARCADIA_BTN_FONT_SIZE, ARCADIA_BTN_FONT_MIN = 13, 10
local ARCADIA_BTN_PAD     = 32   -- Platz links und rechts vom Text zusammen (btn:FitLabel)

--   template – Frame-Vorlage (optional, z. B. "SecureActionButtonTemplate" für den Neuladen-Knopf)
--   name     – Frame-Name (optional, nur mit Präfix ArcadiaNexus_)
function UI.CreateArcadiaButton(parent, label, width, height, template, name)

    width  = width  or ARCADIA_BTN_W
    height = height or ARCADIA_BTN_H

    local btn = CreateFrame("Button", name, parent, template)
    btn:SetSize(width, height)

    -- Rahmen (statisch, bewegt sich nie)
    btn.frame = btn:CreateTexture(nil, "BACKGROUND")
    btn.frame:SetAllPoints()
    btn.frame:SetTexture(ARCADIA_BTN_FRAME)

    -- Content-Frame (bewegt sich beim Drücken)
    btn.content = CreateFrame("Frame", nil, btn)
    btn.content:SetSize(width, height)
    btn.content:SetPoint("CENTER")

    -- Button-Oberfläche
    btn.bg = btn.content:CreateTexture(nil, "BORDER")
    btn.bg:SetAllPoints()
    btn.bg:SetTexture(ARCADIA_BTN_SURFACE)

    -- Hover Glow (ADD blend auf Oberfläche)
    btn.glow = btn.content:CreateTexture(nil, "ARTWORK")
    btn.glow:SetAllPoints()
    btn.glow:SetTexture(ARCADIA_BTN_SURFACE)
    btn.glow:SetBlendMode("ADD")
    btn.glow:SetAlpha(0)
    btn.glow:SetVertexColor(1, 0.9, 0.4)

    -- Text
    btn.text = btn.content:CreateFontString(nil, "OVERLAY")
    btn.text:SetFont(ARCADIA_BTN_FONT, ARCADIA_BTN_FONT_SIZE, "OUTLINE")
    btn.text:SetPoint("CENTER")
    btn.text:SetJustifyH("CENTER")
    btn.text:SetJustifyV("MIDDLE")
    btn.text:SetTextColor(1, 0.82, 0)
    btn.text:SetShadowOffset(1, -1)
    btn.text:SetShadowColor(0, 0, 0, 1)
    btn.text:SetText(label or "")

    -- Hover
    btn:SetScript("OnEnter", function(self)
        if not self:IsEnabled() then return end
        self.glow:SetAlpha(0.35)
        self.text:SetTextColor(1, 0.9, 0.4)
    end)

    btn:SetScript("OnLeave", function(self)
        self.glow:SetAlpha(0)
        self.text:SetTextColor(1, 0.82, 0)
    end)

    -- Press: nur content bewegt sich, Rahmen bleibt statisch
    -- Press
btn:SetScript("OnMouseDown", function(self)
    if not self:IsEnabled() then return end

    self.content:SetPoint("CENTER", 0, -1)

    -- Button wird dunkler
    self.bg:SetVertexColor(0.9, 0.9, 0.9)

    -- Glow verschwindet
    self.glow:SetAlpha(0)

    -- Text minimal tiefer
    self.text:SetShadowOffset(0, -2)
end)

btn._padPressVisual = true -- OnMouseUp ist nur Optik, kein Gamepad-Fokusziel ohne OnClick
btn:SetScript("OnMouseUp", function(self)

    self.content:SetPoint("CENTER", 0, 0)

    -- Farbe zurück
    self.bg:SetVertexColor(1, 1, 1)

    -- Shadow zurück
    self.text:SetShadowOffset(1, -1)
end)

    -- Disabled
    btn:SetScript("OnDisable", function(self)
        self.bg:SetVertexColor(0.4, 0.4, 0.4)
        self.text:SetTextColor(0.6, 0.6, 0.6)
        self.glow:SetAlpha(0)
    end)

    btn:SetScript("OnEnable", function(self)
        self.bg:SetVertexColor(1, 1, 1)
        self.text:SetTextColor(1, 0.82, 0)
    end)

    -- Helper API
    function btn:SetLabel(text)
        self.text:SetText(text)
    end

    --- Breite an den Text anpassen (wechselnde Namen): minW bis maxW, darüber wird die Schrift kleiner.
    function btn:FitLabel(minW, maxW)
        local size = ARCADIA_BTN_FONT_SIZE
        self.text:SetFont(ARCADIA_BTN_FONT, size, "OUTLINE")
        local textW = math.ceil(self.text:GetStringWidth() or 0)
        while textW + ARCADIA_BTN_PAD > maxW and size > ARCADIA_BTN_FONT_MIN do
            size = size - 1
            self.text:SetFont(ARCADIA_BTN_FONT, size, "OUTLINE")
            textW = math.ceil(self.text:GetStringWidth() or 0)
        end
        local w = math.min(maxW, math.max(minW, textW + ARCADIA_BTN_PAD))
        self:SetWidth(w)
        self.content:SetWidth(w)
    end

    return btn
end

-- Alias: einheitliche API (intern → CreateArcadiaButton, kein UIPanelButtonTemplate)
UI.CreateButton = UI.CreateArcadiaButton

-- ============================================================
-- CreatePanelButton (PLAN_SETTINGSPANEL Schritt 2, Befund B-2)
-- ============================================================
-- Flacher WoW-Knopf (`UIPanelButtonTemplate`) für das SettingsPanel, wo der Arcadia-Knopf zu groß ist.
-- Gleiche Schnittstelle wie CreateArcadiaButton: SetLabel, Enable/Disable, optional template/name.
--   width  – feste Breite; ohne Angabe folgt sie dem Text (mindestens 80 px)
--   height – Standard 22 (wie „Standardeinstellungen“ in den WoW-Einstellungen)
local PANEL_BTN_H     = 22
local PANEL_BTN_MIN_W = 80
local PANEL_BTN_PAD   = 24

function UI.CreatePanelButton(parent, label, width, height, template, name)
    local tpl = template and (template .. ", UIPanelButtonTemplate") or "UIPanelButtonTemplate"
    local btn = CreateFrame("Button", name, parent, tpl)
    btn._fixedWidth = width
    btn:SetSize(width or PANEL_BTN_MIN_W, height or PANEL_BTN_H)

    function btn:SetLabel(text)
        self:SetText(text or "")
        if not self._fixedWidth then
            local fs = self.GetFontString and self:GetFontString()
            local w = fs and fs.GetStringWidth and fs:GetStringWidth() or 0
            self:SetWidth(math.max(PANEL_BTN_MIN_W, math.ceil(w) + PANEL_BTN_PAD))
        end
    end
    btn:SetLabel(label)
    return btn
end

-- ============================================================
-- ============================================================
-- CreateSidebarSearchBox
-- ============================================================
-- Erstellt eine Suchleiste für Sidebar-Panels.
-- Nutzt Blizzard's SearchBoxTemplate (EditBox + eingebauter x-Button).
--
-- Fixes:
--   - Clear-Button triggert Filter-Reset (userInput-unabhängig)
--   - Scrollbar-TOPRIGHT um SearchBar-Höhe versetzt
--   - Auto-Clear beim Verstecken des Panels (Tab-Wechsel)
--
-- Parameter:
--   parent    -- Kategorie-Panel (cp)
--   sf        -- ScrollFrame des Panels
--   onChanged -- function(query)
--   rightInset -- optional, zusätzlicher Platz rechts in px (Umschalter Liste/Raster im Spiele-Reiter,
--                 PLAN_BIBLIOTHEK_UMSCHALTER Schritt 2); Standard 0
--
-- Rückgabe: EditBox (SearchBoxTemplate); der unsichtbare Anker liegt in parent._sidebarSearchBg

local SB_INSET     = 10   -- je Seite 12px mehr = ~24px schmaler gesamt, optisch zentriert
local SB_TOP_Y     = -7
local SB_H         = 22
local SB_SHIFT     = SB_H + 6    -- 28px: SearchBox-Höhe + Gap
local DEBOUNCE_SEC = 0.05

function UI.CreateSidebarSearchBox(parent, sf, onChanged, rightInset)
    if parent._sidebarSearchBox then
        return parent._sidebarSearchBox
    end

    -- Nur Anker und Maß (Umschalter hängt daran): Den Rahmen bringt SearchBoxTemplate selbst mit
    local bg = CreateFrame("Frame", nil, parent)
    bg:SetPoint("TOPLEFT",  parent, "TOPLEFT",   SB_INSET,  SB_TOP_Y)
    bg:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -(SB_INSET + (rightInset or 0)),  SB_TOP_Y)
    parent._sidebarSearchBg = bg
    bg:SetHeight(SB_H)

    -- SearchBox (Blizzard SearchBoxTemplate) – Kind des bg-Frames
    local sb = CreateFrame("EditBox", nil, bg, "SearchBoxTemplate")
    sb:SetPoint("TOPLEFT",     bg, "TOPLEFT",     4,  0)
    sb:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT", -4, 0)
    sb:SetAutoFocus(false)

    -- ScrollFrame nach unten verschieben (Platz fuer SearchBox + Gap)
    sf:SetPoint("TOPLEFT", parent, "TOPLEFT", SB_INSET, -(math.abs(SB_TOP_Y) + SB_SHIFT))

    -- Scrollbar-TOPRIGHT nach unten verschieben
    -- ArcadiaNexus.UI.CreateNexusScrollbar setzt TOPRIGHT(parent, -10, -18)
    -- Mit SearchBar muss der Start um SB_SHIFT nach unten
    C_Timer.After(0, function()
        if sf.ScrollBar then
            sf.ScrollBar:ClearAllPoints()
            sf.ScrollBar:SetPoint("TOPRIGHT",    parent, "TOPRIGHT",    -10, -(18 + SB_SHIFT))
            sf.ScrollBar:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT",  -6,  18)
        end
    end)

    -- Filter-Logik
    local timer = nil

    local function FireFilter(query)
        timer = nil
        ArcadiaNexus._filterState.query = query or ""
        if onChanged then onChanged(query or "") end
    end

    local function ClearFilter()
        if timer then timer:Cancel(); timer = nil end
        sb:SetText("")
        FireFilter("")
    end

    -- OnTextChanged: HookScript statt SetScript
    -- SetScript würde den internen SearchBoxTemplate-Handler überschreiben
    -- der den "Suchen"-Instructions-FontString ein/ausblendet
    sb:HookScript("OnTextChanged", function(self)
        local text = self:GetText()
        if timer then timer:Cancel(); timer = nil end
        if text == "" then
            FireFilter("")
        else
            timer = C_Timer.NewTimer(DEBOUNCE_SEC, function() FireFilter(text) end)
        end
    end)

    sb:HookScript("OnEscapePressed", function(self)
        self:ClearFocus()
        ClearFilter()
    end)

    -- Auto-Clear bei Tab-Wechsel (Panel OnHide)
    parent:HookScript("OnHide", function()
        if timer then timer:Cancel(); timer = nil end
        local hadText = (sb:GetText() or "") ~= ""
        sb:SetText("")
        -- Nach einer Suche gleich neu ordnen, damit die Leiste beim nächsten Öffnen wieder alle Spiele zeigt (N-083)
        if hadText then FireFilter("") else ArcadiaNexus._filterState.query = "" end
    end)

    parent._sidebarSearchBox = sb
    return sb
end

-- ============================================================
-- CreateSlider  (MinimalSliderTemplate)
-- ============================================================
-- Regler im Stil der WoW-Einstellungen. Einzige Stelle, an der das Addon Regler baut; `OptionsSliderTemplate` ist bei
-- Blizzard abgekündigt (Blizzard_Deprecated, PLAN_HUB_FEINSCHLIFF N-2).
-- Live-Skalierung: onValueChanged feuert bei jeder Wertänderung.
--
-- Parameter:
--   parent, labelText, minValue, maxValue, step, defaultValue
--   onValueChanged – function(value)
--   steppers – true: Pfeile links und rechts wie in den WoW-Einstellungen, je Klick ein Schritt (frame._steppers)
--   applyOnRelease – true: Beim Ziehen läuft nur die Zahl mit, onValueChanged kommt erst beim Loslassen der Maus. Für
--              Werte, die den Regler selbst bewegen (UI-Skalierung, N-027). Die Pfeile wirken weiter sofort.
--
-- Rückgabe: frame
--   frame:GetValue()   – aktuellen Wert lesen
--   frame:SetValue(v)  – Wert setzen (kein Callback)

-- Maße wie in MinimalSliderWithSteppersTemplate: Abstand 4 px, Pfeile 11 und 9 px breit
local STEPPER_LEFT, STEPPER_RIGHT = 4 + 11, 4 + 9

local function AddSteppers(slider, step)
    local function Button(atlas, w, h, dir)
        local b = CreateFrame("Button", nil, slider)
        b:SetSize(w, h)
        local tex = b:CreateTexture(nil, "BACKGROUND")
        tex:SetAtlas(atlas, true)
        tex:SetPoint("CENTER", b, "CENTER", 0, 0)
        b:SetMotionScriptsWhileDisabled(true) -- Tooltip auch am Anschlag
        -- SetValue der Vorlage: Anders als slider:SetValue meldet es die Änderung, wie beim Ziehen.
        b:SetScript("OnClick", function()
            slider._stepping = true
            getmetatable(slider).__index.SetValue(slider, slider:GetValue() + dir * step)
            slider._stepping = nil
        end)
        return b
    end
    local back    = Button("Minimal_SliderBar_Button_Left", 11, 19, -1)
    local forward = Button("Minimal_SliderBar_Button_Right", 9, 18, 1)
    back:SetPoint("RIGHT", slider, "LEFT", -4, 0)
    forward:SetPoint("LEFT", slider, "RIGHT", 4, 0)

    local function SetOn(b, on)
        if on then b:Enable() else b:Disable() end
        b:SetAlpha(on and 1 or 0.5)
    end
    local function Update()
        local v, minV, maxV = slider:GetValue(), slider:GetMinMaxValues()
        SetOn(back, v > minV + step * 0.5)
        SetOn(forward, v < maxV - step * 0.5)
    end
    slider:HookScript("OnValueChanged", Update)
    Update()
    slider._steppers = { back, forward }
    -- Platz neben dem Regler; Kit.Page:Row zieht ihn von der Breite ab
    slider._rowInset, slider._rowOutset = STEPPER_LEFT, STEPPER_RIGHT
end

function UI.CreateSlider(parent, labelText, minValue, maxValue, step, defaultValue, onValueChanged, steppers, applyOnRelease)
    local slider = CreateFrame("Slider", nil, parent, "MinimalSliderTemplate")
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)

    -- Label + Wertanzeige
    local lbl = slider:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lbl:SetPoint("BOTTOMLEFT", slider, "TOPLEFT", 0, 4)
    lbl:SetText(labelText or "")
    lbl:SetTextColor(0.90, 0.85, 0.70)
    slider._label = lbl
    if slider.SetNarrationLabelRegion then slider:SetNarrationLabelRegion(lbl) end -- Vorlesefunktion von WoW

    local valFS = slider:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    valFS:SetPoint("BOTTOMRIGHT", slider, "TOPRIGHT", 0, 4)
    valFS:SetJustifyH("RIGHT")
    valFS:SetTextColor(1.00, 0.82, 0.00)
    slider._valFS = valFS

    local function FormatVal(v)
        if step < 1 then return string.format("%.1f", v) end
        return tostring(math.floor(v + 0.5))
    end

    -- _silent: verhindert Callback bei programmatischem SetValue
    local _silent = false

    local pending   -- beim Ziehen zurückgehaltener Wert (applyOnRelease)

    slider:SetScript("OnValueChanged", function(self, v)
        valFS:SetText(FormatVal(v))
        if _silent or not onValueChanged then return end
        if applyOnRelease and not self._stepping and IsMouseButtonDown("LeftButton") then
            pending = v
            return
        end
        pending = nil
        onValueChanged(v)
    end)
    if applyOnRelease then
        local function Release()
            local v = pending
            pending = nil
            if v and onValueChanged then onValueChanged(v) end
        end
        slider:HookScript("OnMouseUp", Release)
        slider:HookScript("OnHide", Release)   -- Seite oder Hub mitten im Ziehen geschlossen
    end

    -- Startwert setzen (ohne Callback)
    _silent = true
    slider:SetValue(defaultValue or minValue)
    valFS:SetText(FormatVal(defaultValue or minValue))
    _silent = false

    -- Public API
    function slider:SetValue(v)
        _silent = true
        getmetatable(self).__index.SetValue(self, v)
        valFS:SetText(FormatVal(v))
        _silent = false
    end

    if steppers then AddSteppers(slider, step) end
    return slider
end

-- ============================================================
-- CreateGameLogo
-- ============================================================
-- Erstellt eine Logo-Textur im Spielfeld-Frame, zentriert.
-- Wird im IDLE-Zustand angezeigt, beim Spielstart ausgeblendet.
--
-- Parameter:
--   fieldFrame  – der _fieldFrame des Renderers
--   assetPath   – Textur-Pfad ohne .tga (z.B. "Interface\\...\\logo")
--   config      – optionale Tabelle:
--                   w      (Breite,    default 400)
--                   h      (Höhe,      default 200)
--                   x      (X-Offset,  default 0)
--                   y      (Y-Offset,  default 0)
--                   alpha  (0.0–1.0,   default 1.0)
--
-- Rückgabe: logoTex (Texture-Objekt)
--   logoTex:Show()  → in EnterIdleState aufrufen
--   logoTex:Hide()  → in OnGameStarted aufrufen
--
-- Modularitäts-Garantie:
--   Die Funktion erstellt nur eine Textur — keine Frames, keine Events.
--   Wenn ein Spiel aus der TOC ausgeklammert wird, wird diese Funktion
--   nie aufgerufen → kein Lua-Fehler.

-- ============================================================
-- HUD Stat-Box (Blackjack-Kapital-Look)
-- ============================================================
-- Dunkler Tooltip-Hintergrund + goldener Rahmen, zentrierter Text.
-- Keine Default-Größe: w/h müssen gesetzt sein, damit Layouts nicht
-- stillschweigend vereinheitlicht werden.
--
-- config:
--   w, h            Pflicht
--   point           Default "TOPLEFT"
--   relativeTo      Default parent
--   relativePoint   Default = point
--   x, y            Offsets (Default 0)
--   alpha           Fill-Alpha (Default 0.75)
--   font            Default "GameFontNormal"
--   text, textColor
--   shown           Default true; false → Hide (Spielstart)
--   frameLevel      sonst parent+20 (über Background/TGA)
--
-- Rückgabe: box, fontString

local HUD_STAT_BACKDROP = {
    bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileEdge = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

--- Halbtransparente Box mit goldenem Tooltip-Rahmen (HUD / Listenzeilen).
function UI.StyleHudStatFrame(frame, alpha)
    if not frame or not frame.SetBackdrop then return frame end
    if alpha == nil then alpha = 0.75 end
    frame:SetBackdrop(HUD_STAT_BACKDROP)
    frame:SetBackdropColor(0.05, 0.05, 0.05, alpha)
    frame:SetBackdropBorderColor(0.9, 0.75, 0.3, 1)
    return frame
end

function UI.CreateHudStatBox(parent, config)
    if not parent or not config or not config.w or not config.h then
        return nil, nil
    end

    local box = CreateFrame("Frame", config.name, parent, "BackdropTemplate")
    box:SetSize(config.w, config.h)
    local point    = config.point or "TOPLEFT"
    local rel      = config.relativeTo or parent
    local relPoint = config.relativePoint or point
    box:SetPoint(point, rel, relPoint, config.x or 0, config.y or 0)
    local alpha = config.alpha
    if alpha == nil then alpha = 0.75 end
    UI.StyleHudStatFrame(box, alpha)
    box:SetFrameLevel(config.frameLevel or ((parent.GetFrameLevel and parent:GetFrameLevel()) or 1) + 20)
    box:EnableMouse(false)

    local fs = box:CreateFontString(nil, "OVERLAY", config.font or "GameFontNormal")
    fs:SetPoint("CENTER", box, "CENTER", 0, 0)
    local tc = config.textColor or { 0.95, 0.85, 0.4 }
    fs:SetTextColor(tc[1], tc[2], tc[3], tc[4] or 1)
    if config.justifyH then fs:SetJustifyH(config.justifyH) end
    fs:SetText(config.text or "")

    if config.shown == false then
        box:Hide()
    end
    return box, fs
end

-- Goldener Tooltip-Rahmen um ein bestehendes Grid/Spielfeld.
-- Größe folgt dem Anchor-Frame (kein festes Maß, kein Background-Helper).
--
-- config.pad        Außenabstand in px (Default 0)
-- config.x / y      Extra-Offset relativ zum Anchor-TOPLEFT
-- config.w / h      Optional feste Innengröße (sonst TOPLEFT+BOTTOMRIGHT)
-- config.fillAlpha  Default 0 (transparent, nur Goldkante)
-- config.levelAdd   FrameLevel über Anchor (Default 5)
-- Startet versteckt — Renderer zeigt den Rahmen erst nach Spielstart.

function UI.FitGoldGridFrame(frame, anchor, config)
    if not frame or not anchor then return frame end
    local cfg = config or {}
    local pad = cfg.pad or 0
    local ox  = cfg.x or 0
    local oy  = cfg.y or 0
    frame:ClearAllPoints()
    if cfg.w and cfg.h then
        frame:SetSize(cfg.w + pad * 2, cfg.h + pad * 2)
        frame:SetPoint("TOPLEFT", anchor, "TOPLEFT", -pad + ox, pad + oy)
    else
        frame:SetPoint("TOPLEFT",     anchor, "TOPLEFT",     -pad + ox,  pad + oy)
        frame:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT",  pad + ox, -pad + oy)
    end
    return frame
end

function UI.CreateGoldGridFrame(parent, anchor, config)
    if not parent or not anchor then return nil end
    local cfg = config or {}
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetBackdrop(HUD_STAT_BACKDROP)
    f:SetBackdropColor(0.05, 0.05, 0.05, cfg.fillAlpha or 0)
    f:SetBackdropBorderColor(0.9, 0.75, 0.3, 1)
    local base = (anchor.GetFrameLevel and anchor:GetFrameLevel()) or 1
    f:SetFrameLevel(cfg.frameLevel or (base + (cfg.levelAdd or 5)))
    f:EnableMouse(false)
    UI.FitGoldGridFrame(f, anchor, cfg)
    f:Hide()
    return f
end

function UI.CreateGameLogo(fieldFrame, assetPath, config)
    if not fieldFrame or not assetPath then return nil end
    local cfg = config or {}
    local w     = cfg.w     or 400
    local h     = cfg.h     or 200
    local x     = cfg.x     or 0
    local y     = cfg.y     or 0
    local alpha = cfg.alpha or 1.0

    local logo = fieldFrame:CreateTexture(nil, "OVERLAY", nil, 2)
    logo:SetTexture(assetPath)
    logo:SetSize(w, h)
    logo:SetPoint("CENTER", fieldFrame, "CENTER", x, y)
    logo:SetAlpha(alpha)
    logo:Hide()
    return logo
end

-- Skaliert eine Textur in eine feste Box (Contain): Mitte bleibt Mitte,
-- Seitenverhältnis bleibt erhalten, visuelles Maximum ist immer maxW×maxH.
-- Rückgabe: true wenn Dateigröße bekannt war (sonst Fallback-Quadrat).
function UI.FitTextureInBox(tex, maxW, maxH)
    if not tex or not maxW or not maxH or maxW <= 0 or maxH <= 0 then
        return false
    end
    local tw, th
    if tex.GetTextureFileWidth then
        tw = tex:GetTextureFileWidth()
        th = tex:GetTextureFileHeight()
    end
    if not tw or tw <= 0 or not th or th <= 0 then
        tex:SetSize(maxW, maxH)
        return false
    end
    local scale = math.min(maxW / tw, maxH / th)
    tex:SetSize(tw * scale, th * scale)
    return true
end

-- Ein wiederverwendbares Wasserzeichen: eine Textur im Parent.
-- Liegt über BackdropTemplate (NineSlice), Maus durchlässig.
-- SetLogo(path) wechselt das Asset; ohne Pfad wird ausgeblendet.
-- config: w/h Box (Default 260), alpha (Default 0.28), x/y Offset (Default 0)
--         point / relativePoint (Default CENTER)
--         drawLayer / subLevel (Default ARTWORK / 0; onHolder → OVERLAY)
--         fit=false: feste w×h, kein Contain-Scale
--         onHolder=true + levelAdd für MATCH-Brett (über dem Spielfeld, klick-durchlässig)
function UI.CreateWatermarkLogo(parent, config)
    if not parent then return nil end
    local cfg = config or {}
    -- Default: Textur am Parent (Listen-Wasserzeichen unter den Zeilen).
    -- onHolder=true: Textur am Holder, hoher FrameLevel, Maus durchlässig
    -- (MATCH-Brett: Logo liegt über dem Spielfeld, Klicks gehen ans Spiel).
    local onHolder = cfg.onHolder == true
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetAllPoints(parent)
    holder:EnableMouse(false)
    if parent.GetFrameStrata then holder:SetFrameStrata(parent:GetFrameStrata()) end
    local base = (parent.GetFrameLevel and parent:GetFrameLevel()) or 1
    holder.onHolder = onHolder
    holder.levelAdd = cfg.levelAdd or (onHolder and 25 or 1)
    holder:SetFrameLevel(base + holder.levelAdd)
    if onHolder and holder.SetMouseClickEnabled then
        holder:SetMouseClickEnabled(false)
    end

    local point    = cfg.point or "CENTER"
    local relPoint = cfg.relativePoint or point
    local layer    = cfg.drawLayer or (onHolder and "OVERLAY" or "ARTWORK")
    local subLevel = cfg.subLevel or 0

    -- Sitzungsliste: Textur am Panel (über Backdrop, unter den Zeilen).
    -- MATCH-Brett (onHolder): Textur am Holder, sonst liegt sie hinter dem Spielfeld.
    local tex
    if onHolder then
        tex = holder:CreateTexture(nil, layer, nil, subLevel)
        tex:SetPoint(point, holder, relPoint, cfg.x or 0, cfg.y or 0)
    else
        tex = parent:CreateTexture(nil, layer, nil, subLevel)
        tex:SetPoint(point, parent, relPoint, cfg.x or 0, cfg.y or 0)
    end
    tex:SetAlpha(cfg.alpha or 0.28)
    if tex.SetBlendMode then
        tex:SetBlendMode("BLEND")
    end
    tex:Hide()

    holder.tex  = tex
    holder.boxW = cfg.w or 260
    holder.boxH = cfg.h or 260
    holder.fit  = cfg.fit ~= false

    local function ApplySize()
        if holder.fit then
            UI.FitTextureInBox(tex, holder.boxW, holder.boxH)
        else
            tex:SetSize(holder.boxW, holder.boxH)
        end
    end

    function holder:SetLogo(assetPath)
        if self._path == assetPath and tex:IsShown() then return end
        self._path = assetPath
        self:SetScript("OnUpdate", nil)
        if self.onHolder then
            local p = self:GetParent()
            if p and p.GetFrameLevel then
                self:SetFrameLevel((p:GetFrameLevel() or 1) + (self.levelAdd or 1))
            end
        end
        if not assetPath or assetPath == "" then
            tex:Hide()
            return
        end
        if tex.SetTexCoord then
            tex:SetTexCoord(0, 1, 0, 1)
        end
        tex:SetTexture(assetPath)
        tex:Show()
        holder:Show()
        if not self.fit then
            tex:SetSize(self.boxW, self.boxH)
            return
        end
        if not UI.FitTextureInBox(tex, self.boxW, self.boxH) then
            self._fitTries = 0
            self:SetScript("OnUpdate", function(frame)
                frame._fitTries = (frame._fitTries or 0) + 1
                if UI.FitTextureInBox(tex, frame.boxW, frame.boxH) or frame._fitTries > 12 then
                    frame:SetScript("OnUpdate", nil)
                end
            end)
        end
    end

    holder:SetScript("OnSizeChanged", function()
        if tex:IsShown() then ApplySize() end
    end)

    return holder
end

-- ============================================================
-- CreateDivider
-- ============================================================
-- Erstellt einen horizontalen oder vertikalen Divider.
-- Goldene Linie (WHITE8X8, WoW-Gold-Farbton).

--
-- orientation: "H" (horizontal) | "V" (vertikal)
-- parent:      Parent-Frame
-- config:      optionale Tabelle:
--   {
--     w         = Breite  (H: Länge,  V: Dicke,  Default H=400 V=2)
--     h         = Höhe    (H: Dicke,  V: Länge,  Default H=16  V=200)
--     x         = SetPoint x-Offset (Default 0)
--     y         = SetPoint y-Offset (Default 0)
--     anchor    = Ankerpunkt am parent (Default "CENTER")
--     relAnchor = relativer Ankerpunkt am parent (Default = anchor)
--   }
-- Rückgabe: divider-Frame

function UI.CreateDivider(parent, orientation, config)
    local cfg       = config or {}
    local isH       = (orientation ~= "V")
    local w         = cfg.w        or (isH and 400 or 2)
    local h         = cfg.h        or (isH and 2   or 200)
    local x         = cfg.x        or 0
    local y         = cfg.y        or 0
    local anchor    = cfg.anchor   or "CENTER"
    local relAnchor = cfg.relAnchor or anchor

    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f:SetPoint(anchor, parent, relAnchor, x, y)

    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(f)
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    local col = cfg.color
    if col then
        tex:SetVertexColor(col[1] or 0.60, col[2] or 0.50, col[3] or 0.20, col[4] or 0.9)
    else
        tex:SetVertexColor(0.60, 0.50, 0.20, 0.9)
    end

    return f
end

-- ============================================================
-- ShowChoicePopup / HideChoicePopup
-- ============================================================
-- Zentraler 2-Button-Dialog für Spielstart, Pause, Fortsetzen etc.
-- config:
--   parent      – Anker-Frame (Pflicht)
--   title       – Titelzeile
--   titleColor  – {r,g,b} (Default Gold)
--   body        – optionaler Fließtext
--   anchor      – Anker am parent (Default "CENTER")
--   x, y        – Offset (Default 0, 0)
--   width, height – Popup-Größe (Default 260×148)
--   buttons     – { { label, onClick, enabled=true }, ... } (max 2)
--   pageNav     – optional { prev={onClick,enabled,tooltip}, next={...} }
--                 Pfeile links/rechts vom sichtbaren Textbutton (Schließen)

UI._choicePopups = UI._choicePopups or {}

local function CreateChoicePageArrow(parent, direction)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(32, 32)
    local prefix = "Interface\\Buttons\\UI-SpellbookIcon-"
        .. (direction == "prev" and "PrevPage-" or "NextPage-")
    btn:SetNormalTexture(prefix .. "Up")
    btn:SetPushedTexture(prefix .. "Down")
    btn:SetDisabledTexture(prefix .. "Disabled")
    btn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    btn:SetScript("OnEnter", function(self)
        if not self:IsEnabled() or not self._tip or self._tip == "" then return end
        UI.ShowFrameTooltip(self, self._tip)
    end)
    btn:SetScript("OnLeave", function()
        UI.HideFrameTooltip()
    end)
    btn:Hide()
    return btn
end

local function BindChoicePageArrow(btn, cfg, anchor, point, relPoint, x)
    if not btn then return end
    if type(cfg) ~= "table" then
        btn:Hide()
        return
    end
    btn._tip = cfg.tooltip
    btn:SetScript("OnClick", cfg.onClick or function() end)
    if cfg.enabled == false then btn:Disable() else btn:Enable() end
    btn:ClearAllPoints()
    btn:SetPoint(point, anchor, relPoint, x, 0)
    btn:Show()
end

local function FitChoiceButton(btn, width, height)
    btn:SetSize(width, height)
    if btn.content then btn.content:SetSize(width, height) end
    if btn.text then btn.text:SetWidth(math.max(8, width - 16)) end
end

local function LayoutChoiceButtons(popup, pageNav, layout)
    popup.btn1:ClearAllPoints()
    popup.btn2:ClearAllPoints()
    FitChoiceButton(popup.btn1, 140, 32)
    FitChoiceButton(popup.btn2, 140, 32)
    if popup.prevBtn then popup.prevBtn:Hide() end
    if popup.nextBtn then popup.nextBtn:Hide() end
    if layout == "pair" and popup.btn1:IsShown() and popup.btn2:IsShown() then
        FitChoiceButton(popup.btn1, 150, 32)
        FitChoiceButton(popup.btn2, 170, 32)
        popup.btn1:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 18, 16)
        popup.btn2:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -18, 16)
        return
    end
    if type(pageNav) ~= "table" then
        popup.btn1:SetPoint("BOTTOM", popup, "BOTTOM", 0, 50)
        popup.btn2:SetPoint("BOTTOM", popup, "BOTTOM", 0, 14)
        return
    end
    local anchor = popup.btn1
    if popup.btn1:IsShown() and popup.btn2:IsShown() then
        popup.btn1:SetPoint("BOTTOM", popup, "BOTTOM", 0, 52)
        popup.btn2:SetPoint("BOTTOM", popup, "BOTTOM", 0, 16)
        anchor = popup.btn2
    elseif popup.btn2:IsShown() then
        popup.btn2:SetPoint("BOTTOM", popup, "BOTTOM", 0, 16)
        anchor = popup.btn2
    else
        popup.btn1:SetPoint("BOTTOM", popup, "BOTTOM", 0, 16)
    end
    BindChoicePageArrow(popup.prevBtn, pageNav.prev, anchor, "RIGHT", "LEFT", -8)
    BindChoicePageArrow(popup.nextBtn, pageNav.next, anchor, "LEFT", "RIGHT", 8)
end

local function EnsureChoicePopup(parent)
    local popup = UI._choicePopups[parent]
    if popup then return popup end

    popup = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    popup:SetFrameStrata("DIALOG")
    popup:SetToplevel(true)
    popup:EnableMouse(true)
    popup:SetBackdrop({
        bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, edgeSize = 16,
        insets = { left = 5, right = 5, top = 5, bottom = 5 },
    })
    popup:SetBackdropBorderColor(0.9, 0.75, 0.3, 1)

    popup.titleFS = popup:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    popup.titleFS:SetPoint("TOP", popup, "TOP", 0, -16)

    popup.bodyFS = popup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    popup.bodyFS:SetPoint("TOP", popup.titleFS, "BOTTOM", 0, -8)
    popup.bodyFS:SetWidth(240)
    popup.bodyFS:SetTextColor(1, 1, 1, 1)
    popup.bodyFS:SetJustifyH("CENTER")

    popup.btn1 = UI.CreateArcadiaButton(popup, "", 140, 32)
    popup.btn1:SetPoint("BOTTOM", popup, "BOTTOM", 0, 50)

    popup.btn2 = UI.CreateArcadiaButton(popup, "", 140, 32)
    popup.btn2:SetPoint("BOTTOM", popup, "BOTTOM", 0, 14)

    popup.prevBtn = CreateChoicePageArrow(popup, "prev")
    popup.nextBtn = CreateChoicePageArrow(popup, "next")

    popup:Hide()
    -- Die Rückfrage hängt am Hub und wäre im Fokusmodus sonst unsichtbar und für die Maus gesperrt.
    if UI.FocusMode then UI.FocusMode.Exempt(popup) end
    UI._choicePopups[parent] = popup
    return popup
end

local function SetChoiceButtonLabel(btn, text)
    if btn.SetLabel then
        btn:SetLabel(text)
    else
        btn:SetText(text)
    end
end

function UI.ShowChoicePopup(config)
    if not config or not config.parent then return end
    local parent = config.parent
    local popup  = EnsureChoicePopup(parent)

    local w = config.width  or 280
    local h = config.height or 172
    popup:SetSize(w, h)
    popup:ClearAllPoints()
    local rel = config.anchorFrame or parent
    popup:SetPoint(config.anchor or "CENTER", rel, config.anchor or "CENTER",
        config.x or 0, config.y or 0)

    local parentLevel = parent.GetFrameLevel and parent:GetFrameLevel() or 1
    popup:SetFrameStrata("DIALOG")
    popup:SetFrameLevel(parentLevel + 80)

    local tc = config.titleColor or { 1, 0.82, 0 }
    popup.titleFS:SetText(config.title or "")
    popup.titleFS:SetTextColor(tc[1], tc[2], tc[3], 1)

    local body = config.body
    if body and body ~= "" then
        popup.bodyFS:SetWidth(w - 32)
        popup.bodyFS:SetText(body)
        popup.bodyFS:Show()
    else
        popup.bodyFS:SetText("")
        popup.bodyFS:Hide()
    end

    local buttons = config.buttons or {}
    for i = 1, 2 do
        local btnCfg = buttons[i]
        local btn    = (i == 1) and popup.btn1 or popup.btn2
        if btnCfg and btnCfg.label then
            SetChoiceButtonLabel(btn, btnCfg.label)
            btn:SetScript("OnClick", btnCfg.onClick or function() end)
            if btnCfg.enabled == false then btn:Disable() else btn:Enable() end
            btn:Show()
        else
            btn:Hide()
        end
    end

    LayoutChoiceButtons(popup, config.pageNav, config.layout)

    if config.owner then popup._anOwner = config.owner end
    local already = popup.IsShown and popup:IsShown()
    popup:Show()
    popup:Raise()
    -- config.cover: über diesen Frame heben und ihn abschirmen (UI/Core/ChoiceCover.lua, M-09).
    if UI.ApplyChoiceCover then UI.ApplyChoiceCover(popup, config.cover) end

    if config._restoreOnly then
        popup._choiceConfig = config
        return popup
    end

    if not already then UI.PushInputOverlay(popup) end
    popup._choiceConfig = config
    return popup
end

function UI.ChoicePopupOwner(parent)
    local popup = parent and UI._choicePopups and UI._choicePopups[parent]
    return popup and popup._anOwner or nil
end

-- K-02 (PLAN_ARCHITEKTUR_PAKET9 Schritt 2): GameRegistry fragt die Verlassen-Bestätigung über diese Anmeldung ab,
-- statt UI._choicePopups selbst zu lesen. Gilt nur für den Dialog genau dieses Spiels und dieser Sitzung.
local function ConfirmOwnedBy(parent, gameId, sessionId)
    local owner = UI.ChoicePopupOwner(parent)
    return owner ~= nil and owner.gameId == gameId and owner.sessionId == sessionId
end
if ArcadiaNexus.GameRegistry and ArcadiaNexus.GameRegistry.SetConfirmView then
    ArcadiaNexus.GameRegistry.SetConfirmView({
        isOpen = function(parent, gameId, sessionId)
            local popup = UI._choicePopups and UI._choicePopups[parent]
            return popup ~= nil and popup:IsShown() and ConfirmOwnedBy(parent, gameId, sessionId)
        end,
        hide = function(parent, gameId, sessionId)
            if ConfirmOwnedBy(parent, gameId, sessionId) then UI.HideChoicePopup(parent) end
        end,
    })
end

function UI.HideChoicePopup(parent)
    if not parent then return end
    local popup = UI._choicePopups and UI._choicePopups[parent]
    if popup then
        popup:Hide()
        UI.PopInputOverlay(popup)
    end
end

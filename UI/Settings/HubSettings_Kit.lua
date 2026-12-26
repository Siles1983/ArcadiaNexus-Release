--[[
    ArcadiaNexus – SettingsPanel-Baukasten
    UI/Settings/HubSettings_Kit.lua

    Roadmap 1.5, Schritt 0 (docs/rebuild/PLAN_ROADMAP_1.5.md, Abschnitt 11):
        - Kit.Layout: Boxen eines Reiters zeilenweise anordnen (eine Box = volle Breite,
          mehrere Boxen teilen sich die Zeile). Liefert die Inhaltshöhe für den ScrollFrame.
        - Kit.Tooltip: Tooltip-Pflicht für jedes Bedienelement (Titel + Erklärung, UI-Sprachschlüssel).
        - Kit.Checkbox / Kit.Button / Kit.Dropdown / Kit.EditBox / Kit.SliderInput: Bausteine mit Tooltip.

    PLAN_SETTINGSPANEL Schritt 2:
        - Kit.Page: Seite in einer Spalte wie die WoW-Einstellungen (Section, Row, Note, Finish).
        - Kit.Button = flacher WoW-Knopf (UI.CreatePanelButton), Kit.Checkbox mit WoW-Atlas (Kit.StyleCheckbox).
        - Kit.Layout bleibt für große Bereiche (Doppelliste, Controller-Bild, Textfelder) und fremde Reiter.

    Sprachschlüssel: Label wie bisher, Tooltip-Text "<schlüssel>_tt".
    Ladereihenfolge: nach HubSettings_Core.lua, vor den Reitern.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI = ArcadiaNexus.UI

local Kit = {}
ArcadiaNexus.SettingsKit = Kit

Kit.GAP = 8

-- Echter Text oder nil (U-14): Rückfälle `L(x) or …` greifen; fehlende Schlüssel zeigen nicht mehr "[key]".
local function L(key)
    return ArcadiaNexus.LocaleText("UI", key)
end

--- Hängt einen Tooltip an ein Bedienelement; vorhandene OnEnter/OnLeave-Skripte bleiben erhalten.
--- @param titleKey string UI-Sprachschlüssel für die Überschrift (meist das Label)
--- @param textKey string UI-Sprachschlüssel für die Erklärung
--- @param textArg number|string|nil Wert für einen Platzhalter in der Erklärung (z. B. %d)
function Kit.Tooltip(widget, titleKey, textKey, textArg)
    if not widget then return widget end
    widget._settingTip = { titleKey = titleKey, textKey = textKey }
    local enter, leave = widget:GetScript("OnEnter"), widget:GetScript("OnLeave")
    widget:SetScript("OnEnter", function(self, ...)
        if enter then enter(self, ...) end
        local text = L(textKey) or ""
        if textArg ~= nil then text = string.format(text, textArg) end
        UI.ShowFrameTooltip(self, L(titleKey) or "", text)
    end)
    widget:SetScript("OnLeave", function(self, ...)
        if leave then leave(self, ...) end
        UI.HideFrameTooltip()
    end)
    for _, b in ipairs(widget._steppers or {}) do Kit.Tooltip(b, titleKey, textKey, textArg) end -- Pfeile am Regler
    return widget
end

-- Atlas-Teile der WoW-Checkbox (`SettingsCheckboxTemplate`, Befund B-2; E-SP8: nur die Optik wechselt).
local CB_ATLAS         = "checkbox-minimal"
local CB_ATLAS_CHECKED = "checkmark-minimal"
local CB_ATLAS_DIS     = "checkmark-minimal-disabled"

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil or false
end

--- Gibt einer Checkbox die Optik der WoW-Einstellungen; fehlt der Atlas im Client, bleibt sie, wie sie ist.
function Kit.StyleCheckbox(cb)
    if not (cb and HasAtlas(CB_ATLAS) and HasAtlas(CB_ATLAS_CHECKED)) then return cb end
    local function Set(getter, atlas)
        local tex = cb[getter] and cb[getter](cb)
        if tex and tex.SetAtlas then tex:SetAtlas(atlas, false) end
    end
    Set("GetNormalTexture", CB_ATLAS)
    Set("GetPushedTexture", CB_ATLAS)
    Set("GetCheckedTexture", CB_ATLAS_CHECKED)
    if HasAtlas(CB_ATLAS_DIS) then Set("GetDisabledCheckedTexture", CB_ATLAS_DIS) end
    cb._wowStyle = true
    return cb
end

--- Checkbox mit Tooltip, Optik der WoW-Einstellungen.
function Kit.Checkbox(parent, labelKey, fallback, textKey)
    local cb = UI.CreateCheckbox(parent, L(labelKey) or fallback, 0, 0)
    Kit.StyleCheckbox(cb)
    return Kit.Tooltip(cb, labelKey, textKey)
end

--- Flacher WoW-Knopf mit Tooltip (PLAN_SETTINGSPANEL Schritt 2: kein Arcadia-Knopf im SettingsPanel).
--- w: feste Breite (nil = folgt dem Text); h wird ignoriert, alle Knöpfe sind 22 px hoch wie bei WoW.
function Kit.Button(parent, labelKey, fallback, w, _, textKey)
    local btn = UI.CreatePanelButton(parent, L(labelKey) or fallback, w)
    return Kit.Tooltip(btn, labelKey, textKey)
end

--- Dropdown im Arcadia-Stil mit Tooltip. options = { { key, label }, ... } wird beim Öffnen
--- jedes Mal neu gelesen: die Tabelle darf an Ort und Stelle aufgefüllt werden.
function Kit.Dropdown(parent, w, options, getCurrent, onChange, labelKey, textKey)
    local dd = UI.CreateSimpleDropdown(parent, 0, 0, w, nil, options, getCurrent, onChange,
        { title = L(labelKey) or "", text = L(textKey) or "" })
    dd._settingTip = { titleKey = labelKey, textKey = textKey }
    return dd
end

-- `InputBoxTemplate` zeichnet seinen linken Rand 5 px neben das Feld; Page:Row rückt das erste Element darum ein.
local EDIT_INSET = 5

--- Eingabefeld (eine Zeile) mit Tooltip; Enter und ESC nehmen nur den Fokus. w = sichtbare Breite samt Rand.
function Kit.EditBox(parent, w, maxLetters, labelKey, textKey)
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(maxLetters or 24)
    eb:SetSize(w - EDIT_INSET, 22)
    eb._rowInset = EDIT_INSET
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return Kit.Tooltip(eb, labelKey, textKey)
end

--- Mehrzeiliges Textfeld mit Rollbalken (Export/Import). Rückgabe: editBox, scrollFrame (Position setzt der Aufrufer
--- am scrollFrame; die Breite des Textfelds folgt ihm).
function Kit.TextArea(parent, height, labelKey, textKey)
    local sf = CreateFrame("ScrollFrame", nil, parent)
    sf:SetHeight(height)
    local bg = sf:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    bg:SetVertexColor(0, 0, 0, 0.45)
    bg:SetAllPoints(sf)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(0)
    eb:SetFontObject("ChatFontNormal")
    eb:SetWidth(200)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sf:SetScrollChild(eb)
    -- Gleiche Bildlaufleiste wie in allen Listen, rechts neben dem Feld; sie erscheint nur, wenn der Text nicht passt.
    local bar = UI.CreateNexusScrollbar(sf, sf)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT",    sf, "TOPRIGHT",    8, 0)
    bar:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 8, 0)
    sf:SetScript("OnScrollRangeChanged", function() UI.UpdateScrollbar(sf, eb) end)
    sf:SetScript("OnSizeChanged", function(_, w)
        if w and w > 0 then eb:SetWidth(w) end
        UI.UpdateScrollbar(sf, eb)
    end)
    sf:SetScript("OnMouseDown", function() eb:SetFocus() end)
    return Kit.Tooltip(eb, labelKey, textKey), sf
end

--- Slider mit gekoppeltem Eingabefeld (Plan 4.1). get() liefert den gespeicherten Wert, set(v) speichert und
--- liefert den tatsächlich gespeicherten (gerundeten) Wert oder nil bei ungültiger Eingabe. Ungültige Eingaben
--- setzen das Feld auf den letzten gültigen Wert zurück. Rückgabe: slider, editBox (Position setzt der Aufrufer).
function Kit.SliderInput(parent, labelKey, fallback, textKey, minV, maxV, step, get, set)
    local edit
    local slider = UI.CreateSlider(parent, L(labelKey) or fallback, minV, maxV, step, get(), function(v)
        local saved = set(v)
        if saved and edit then edit:SetText(tostring(saved)) end
    end, true)
    Kit.Tooltip(slider, labelKey, textKey)
    edit = Kit.EditBox(parent, 49, 3, labelKey, textKey)
    edit:SetText(tostring(get()))
    local function Commit(self)
        local saved = set(self:GetText())
        if saved then slider:SetValue(saved) end
        self:SetText(tostring(saved or get()))
    end
    edit:SetScript("OnEnterPressed", function(self) Commit(self); self:ClearFocus() end)
    edit:SetScript("OnEditFocusLost", Commit)
    edit:SetScript("OnEscapePressed", function(self) self:SetText(tostring(get())); self:ClearFocus() end)
    return slider, edit
end

-- ============================================================
-- SEITE IN EINER SPALTE (PLAN_SETTINGSPANEL Schritt 2, Befund B-2)
-- ============================================================
-- Aufteilung nach `SettingsListElementTemplate` (Beschriftung bis Mitte −85, Bedienelement ab Mitte −80, Hover Weiß 10 %).
-- Anders als bei WoW liegt jeder Abschnitt auf einer dunklen Fläche (Siles, 2026-12-03): Der Hub-Hintergrund ist unruhig,
-- ohne Flächen war nicht zu sehen, was zusammengehört. Kopfstreifen 30 px, Zeile 34 px, 12 px zwischen den Flächen.
Kit.PAGE = { HEAD_H = 30, ROW_H = 34, CARD_GAP = 12, CARD_PAD = 4, EDGE = 4, PAD = 8, TITLE_X = 12,
    LABEL_X = 16, LABEL_END = -85, CONTROL_X = -80 }

--- Dunkle, halbtransparente Fläche mit dem abgerundeten Goldrahmen des Content-Bereichs (`ArcadiaNexus_ContentChrome`).
--- Rückgabe: der Rahmen; Lage und Größe setzt der Aufrufer. Die Fläche selbst ist eine Textur auf `frame`, damit
--- Texte von `frame` darüber liegen; der Rahmen trägt darum keinen Hintergrund.
function Kit.Panel(frame)
    local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    border:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16 })
    border:SetBackdropBorderColor(0.90, 0.75, 0.30, 1)
    local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
    bg:SetColorTexture(0, 0, 0, 0.5)
    bg:SetPoint("TOPLEFT",     border, "TOPLEFT",      Kit.PAGE.EDGE, -Kit.PAGE.EDGE)
    bg:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", -Kit.PAGE.EDGE,  Kit.PAGE.EDGE)
    return border
end

local Page = {}
Page.__index = Page

--- Neue Seite auf `parent` (Seitenrahmen des Reiters). Elemente werden der Reihe nach angehängt, `Finish(width)` setzt sie.
--- opts.shift: Versatz der Bedienelemente aller Zeilen (negativ = weiter links, für Seiten mit breiten Zeilen).
function Kit.Page(parent, opts)
    return setmetatable({ parent = parent, items = {}, shift = opts and opts.shift or 0 }, Page)
end

--- Abschnitt: Fläche mit Kopfstreifen (größere weiße Schrift); alles Folgende steht darauf.
--- opts: { collapsible = true (Klick klappt den Abschnitt), open = offen beim Aufbau (Standard zu) }.
--- Der Klappzustand gilt bis zum Neuladen.
function Page:Section(labelKey, fallback, opts)
    local item = { kind = "section", card = Kit.Panel(self.parent) }
    item.strip = self.parent:CreateTexture(nil, "BACKGROUND", nil, -1)
    item.strip:SetColorTexture(0.55, 0.43, 0.16, 0.28)
    local host = self.parent
    if opts and opts.collapsible then
        local btn = CreateFrame("Button", nil, self.parent)
        btn:SetHeight(Kit.PAGE.HEAD_H - Kit.PAGE.EDGE)
        local hover = btn:CreateTexture(nil, "BACKGROUND")
        hover:SetAllPoints(btn)
        hover:SetColorTexture(1, 1, 1, 0.1)
        hover:Hide()
        local arrow = btn:CreateTexture(nil, "ARTWORK")
        arrow:SetSize(16, 16)
        arrow:SetPoint("LEFT", btn, "LEFT", Kit.PAGE.TITLE_X - Kit.PAGE.EDGE, 0)
        btn:SetScript("OnEnter", function() hover:Show() end)
        btn:SetScript("OnLeave", function() hover:Hide() end)
        btn:SetScript("OnClick", function() self:SetOpen(item, not item.open) end)
        item.btn, item.arrow, item.open = btn, arrow, opts.open == true
        host = btn
    end
    local fs = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    fs:SetJustifyH("LEFT")
    fs:SetText(L(labelKey) or fallback or "")
    if item.btn then fs:SetPoint("LEFT", item.btn, "LEFT", Kit.PAGE.TITLE_X - Kit.PAGE.EDGE + 22, 0) end
    item.fs = fs
    self.items[#self.items + 1] = item
    return fs, item
end

--- Aufklappbaren Abschnitt öffnen/schließen; Seite und Rollbalken folgen der neuen Höhe.
function Page:SetOpen(item, open)
    item.open = open and true or false
    self:Relayout()
    local HS = ArcadiaNexus.HubSettings
    if HS and HS._RefreshSettingsLayout then HS:_RefreshSettingsLayout() end
end

local function SetRowHover(row, on)
    if row._hover then
        if on then row._hover:Show() else row._hover:Hide() end
    end
end

--- Zeile: Beschriftung links, Bedienelemente ab der Mitte. Tooltip und Hover gelten für die ganze Zeile.
--- opts: { width = Breite des ersten Elements, gap = Abstand zwischen Elementen (8), y = senkrechter Versatz,
---         more = { weitere Elemente rechts daneben }, tip = fertiger Tooltip-Text statt textKey }
--- @return Frame row
function Page:Row(labelKey, fallback, textKey, widget, widget2, opts)
    opts = opts or {}
    local widgets = {}
    if widget then widgets[#widgets + 1] = widget end
    if widget2 then widgets[#widgets + 1] = widget2 end
    for _, w in ipairs(opts.more or {}) do widgets[#widgets + 1] = w end
    local row = CreateFrame("Frame", nil, self.parent)
    row:SetHeight(Kit.PAGE.ROW_H)
    if row.EnableMouse then row:EnableMouse(true) end
    local hover = row:CreateTexture(nil, "BACKGROUND")
    hover:SetPoint("TOPLEFT",     row, "TOPLEFT",      Kit.PAGE.EDGE, 0)
    hover:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -Kit.PAGE.EDGE, 0)
    hover:SetColorTexture(1, 1, 1, 0.1)
    hover:Hide()
    row._hover = hover

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", row, "LEFT", Kit.PAGE.LABEL_X, 0)
    label:SetPoint("RIGHT", row, "CENTER", Kit.PAGE.LABEL_END + self.shift, 0)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(true) -- lange Beschriftungen brechen in eine zweite Zeile um
    label:SetMaxLines(2)
    label:SetText(L(labelKey) or fallback or "")
    row._label = label

    row._settingTip = { titleKey = labelKey, textKey = textKey }
    row:SetScript("OnEnter", function(selfRow)
        SetRowHover(selfRow, true)
        UI.ShowFrameTooltip(selfRow, L(labelKey) or fallback or "", L(textKey) or opts.tip or "")
    end)
    row:SetScript("OnLeave", function(selfRow)
        SetRowHover(selfRow, false)
        UI.HideFrameTooltip()
    end)

    local prev
    for i, w in ipairs(widgets) do
        do
            if w.SetParent then w:SetParent(row) end
            w:ClearAllPoints()
            -- Eigene Beschriftung der Bausteine (Checkbox rechts, Slider oben) entfällt: die Zeile beschriftet.
            if w._label and w._label.Hide then w._label:Hide() end
            if i == 1 then
                w:SetPoint("LEFT", row, "CENTER", Kit.PAGE.CONTROL_X + self.shift + (w._rowInset or 0), opts.y or 0)
                -- Breite samt Pfeilen am Regler
                if opts.width and w.SetWidth then
                    w:SetWidth(opts.width - (w._rowOutset and w._rowInset + w._rowOutset or 0))
                end
                -- Slider-Wert: rechts daneben; mit Eingabefeld (zweites Element) zeigt das Feld den Wert.
                if w._valFS then
                    if #widgets > 1 then
                        w._valFS:Hide()
                    else
                        w._valFS:ClearAllPoints()
                        w._valFS:SetPoint("LEFT", w, "RIGHT", 10 + (w._rowOutset or 0), 0)
                    end
                end
            else
                w:SetPoint("LEFT", prev, "RIGHT", (opts.gap or 8) + (prev._rowOutset or 0), 0)
            end
            -- Zeilen-Hover bleibt an, solange die Maus auf dem Element steht (der Tooltip kommt vom Element selbst).
            local function KeepHover(f)
                if not f.HookScript then return end
                f:HookScript("OnEnter", function() SetRowHover(row, true) end)
                f:HookScript("OnLeave", function() SetRowHover(row, false) end)
            end
            KeepHover(w)
            for _, b in ipairs(w._steppers or {}) do KeepHover(b) end
            prev = w
        end
    end
    row._widgets = widgets
    local line = self.parent:CreateTexture(nil, "BORDER")
    line:SetColorTexture(1, 1, 1, 0.07)
    self.items[#self.items + 1] = { kind = "row", frame = row, line = line }
    return row
end

--- Großer Bereich in der Spalte (Doppelliste, Controller-Bild, Textfeld). height: Zahl oder function(width).
--- opts: { x = linker Rand (16), right = rechter Rand (16) }
function Page:Block(frame, height, opts)
    opts = opts or {}
    self.items[#self.items + 1] = { kind = "block", frame = frame, height = height,
        x = opts.x or 16, right = opts.right or 16 }
    return frame
end

--- Hinweiszeile (nur, was man vor dem Klicken wissen muss). fs: eigener FontString (Farbe bleibt) oder nil.
function Page:Note(textKey, fallback, fs)
    if not fs then
        fs = self.parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetTextColor(0.75, 0.70, 0.55)
    end
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    if textKey or fallback then fs:SetText(L(textKey) or fallback or "") end
    self.items[#self.items + 1] = { kind = "note", fs = fs }
    return fs
end

--- Setzt alle Elemente untereinander. Rückgabe: Inhaltshöhe (auch als parent._contentHeight).
--- Jeder Abschnitt liegt auf einer eigenen Fläche, zwischen den Zeilen steht eine feine Linie.
function Page:Finish(width)
    local P = Kit.PAGE
    local parent = self.parent
    local y = 0
    local section        -- Abschnitt, in dem das Element steht
    local filled = false -- steht unter dem Kopf schon etwas?

    local function CloseCard()
        if not section then return end
        y = y + P.CARD_PAD
        section.card:ClearAllPoints()
        section.card:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -section.top)
        section.card:SetSize(width, y - section.top)
    end

    for _, it in ipairs(self.items) do
        if it.kind == "section" then
            if section then CloseCard(); y = y + P.CARD_GAP end
            section, filled = it, false
            it.top = y
            it.strip:ClearAllPoints()
            it.strip:SetPoint("TOPLEFT", parent, "TOPLEFT", P.EDGE, -(y + P.EDGE))
            it.strip:SetSize(width - P.EDGE * 2, P.HEAD_H - P.EDGE)
            if it.btn then
                it.arrow:SetTexture(it.open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
                it.btn:ClearAllPoints()
                it.btn:SetPoint("TOPLEFT", parent, "TOPLEFT", P.EDGE, -(y + P.EDGE))
                it.btn:SetWidth(width - P.EDGE * 2)
            else
                it.fs:ClearAllPoints()
                it.fs:SetPoint("LEFT", parent, "TOPLEFT", P.TITLE_X, -(y + (P.HEAD_H + P.EDGE) / 2))
            end
            y = y + P.HEAD_H
        else
            local closed = section and section.btn and not section.open
            local obj = it.frame or it.fs
            if section and section.btn then
                if closed then obj:Hide() else obj:Show() end
            end
            if it.line then
                if filled and not closed then
                    it.line:ClearAllPoints()
                    it.line:SetPoint("TOPLEFT", parent, "TOPLEFT", P.EDGE, -y)
                    it.line:SetSize(width - P.EDGE * 2, 1)
                    it.line:Show()
                else
                    it.line:Hide()
                end
            end
            if not closed then
                obj:ClearAllPoints()
                if it.kind == "row" then
                    obj:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
                    obj:SetWidth(width)
                    y = y + P.ROW_H
                elseif it.kind == "block" then
                    local w = width - it.x - it.right
                    local h = type(it.height) == "function" and it.height(w) or it.height
                    obj:SetPoint("TOPLEFT", parent, "TOPLEFT", it.x, -(y + P.PAD))
                    obj:SetSize(w, h)
                    y = y + h + P.PAD * 2
                else
                    local top = filled and 2 or P.PAD
                    obj:SetPoint("TOPLEFT", parent, "TOPLEFT", P.LABEL_X, -(y + top))
                    obj:SetWidth(width - P.LABEL_X * 2)
                    local h = obj.GetStringHeight and obj:GetStringHeight() or 0
                    y = y + top + math.max(14, h) + P.PAD
                end
                filled = true
            end
        end
    end
    CloseCard()
    parent._contentHeight = y
    self.width = width
    return y
end

--- Erneut setzen mit der letzten Breite (z. B. wenn ein Block seine Höhe ändert).
function Page:Relayout()
    if self.width then return self:Finish(self.width) end
end

--- Ordnet die Boxen eines Reiters an.
--- @param rows table { { height = number, boxes = { box, box? } }, ... }
--- @return number Inhaltshöhe (auch als parent._contentHeight gesetzt)
function Kit.Layout(parent, width, rows)
    local P, GAP = UI.BOX_PAD, Kit.GAP
    local inner = width - P * 2
    local y = 0
    for _, row in ipairs(rows) do
        local list = {}
        for _, box in ipairs(row.boxes) do list[#list + 1] = box end
        local n = #list
        if n > 0 then
            local w = math.floor((inner - (n - 1) * GAP) / n)
            for i, box in ipairs(list) do
                box:ClearAllPoints()
                box:SetSize(w, row.height)
                box:SetPoint("TOPLEFT", parent, "TOPLEFT", P + (i - 1) * (w + GAP), -y)
            end
            y = y + row.height + GAP
        end
    end
    local height = math.max(y - GAP, 0)
    parent._contentHeight = height
    return height
end

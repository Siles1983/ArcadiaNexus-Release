--[[
    ArcadiaNexus – Bildschirmtastatur für die Gamepad-Fokus-Navigation
    UI/Core/GamepadKeyboard.lua

    Roadmap 1.5, Schritt 6.6.4 (docs/rebuild/PLAN_ROADMAP_1.5.md, Abschnitt 9.5).
    Drückt man im Fokusmodus Kreuz/A auf einem Eingabefeld (EditBox, z. B. Gallywix „Lösen“), öffnet sich diese
    Tastatur unter dem Feld. Sie ist ein angemeldeter Dialog (UI.PushInputOverlay), die Fokus-Navigation bedient
    deshalb nur ihre Tasten. Buchstaben schreiben direkt ins Feld; „OK“ löst das OnEnterPressed des Feldes aus
    (wie die Eingabetaste), „Abbrechen“/Kreis schließt ohne Absenden, Viereck löscht das letzte Zeichen.
    Buchstaben-Buttons, die ein Spiel selbst zeigt (Hangman, Gallywix), brauchen die Tastatur nicht.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI = ArcadiaNexus.UI

local KB = {}
UI.GamepadKeyboard = KB

KB.ROWS = { "1234567890", "ABCDEFGHIJ", "KLMNOPQRST", "UVWXYZ-'.?" }
local KEY_W, KEY_H, GAP, PAD = 34, 30, 4, 8

local function L(key)
    local tbl = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("UI")
    return tbl and tbl[key] or key
end

local function Key(parent, label, w, x, y, fn)
    local b = UI.CreateArcadiaButton(parent, label, w, KEY_H)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    b:SetScript("OnClick", fn)
    return b
end

function KB:_Build()
    if self.frame then return self.frame end
    local cols = #KB.ROWS[1]
    local w = cols * KEY_W + (cols - 1) * GAP + 2 * PAD
    local top = 48
    local h = top + (#KB.ROWS + 1) * (KEY_H + GAP) - GAP + PAD
    local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    f:SetSize(w, h)
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(0.05, 0.05, 0.10, 0.97)
    f:SetBackdropBorderColor(0.90, 0.75, 0.30, 1)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:Hide()

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.title:SetPoint("TOP", f, "TOP", 0, -8)
    f.preview = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.preview:SetPoint("TOP", f, "TOP", 0, -26)
    f.preview:SetWidth(w - 2 * PAD)

    self.keys = {}
    for r, row in ipairs(KB.ROWS) do
        for c = 1, #row do
            local ch = row:sub(c, c)
            self.keys[ch] = Key(f, ch, KEY_W, PAD + (c - 1) * (KEY_W + GAP), -(top + (r - 1) * (KEY_H + GAP)),
                function() KB:Type(ch) end)
        end
    end
    local y = -(top + #KB.ROWS * (KEY_H + GAP))
    local quarter = (w - 2 * PAD - 3 * GAP) / 4
    local x = PAD
    for _, spec in ipairs({
        { "pad_kb_space", function() KB:Type(" ") end },
        { "pad_kb_delete", function() KB:Delete() end },
        { "pad_kb_ok", function() KB:Submit() end },
        { "pad_kb_cancel", function() KB:Close() end },
    }) do
        self.keys[spec[1]] = Key(f, L(spec[1]), quarter, x, y, spec[2])
        x = x + quarter + GAP
    end

    -- Hinweise für GamepadFocus: Startelement, Kreis, Viereck.
    f._padStart = self.keys.A
    f._padBack = function() KB:Close() end
    f._padRClick = function() KB:Delete() end
    -- Feld verschwindet (Runde vorbei, Fenster zu): Tastatur schließen.
    f:SetScript("OnUpdate", function()
        if not (KB.box and KB.box:IsVisible()) then KB:Close() end
    end)
    f:SetScript("OnHide", function() UI.PopInputOverlay(f) end)
    self.frame = f
    return f
end

function KB:_Refresh()
    local f = self.frame
    if not f then return end
    f.title:SetText(L("pad_kb_title"))
    f.preview:SetText((self.box and self.box:GetText() or "") .. "_")
end

--- Tastatur für ein Eingabefeld öffnen.
function KB:Open(box)
    if not box then return end
    local f = self:_Build()
    self.box = box
    f:ClearAllPoints()
    f:SetPoint("TOP", box, "BOTTOM", 0, -6)
    f:Show()
    f:Raise()
    UI.PushInputOverlay(f)
    self:_Refresh()
end

function KB:Type(ch)
    local box = self.box
    if not box then return end
    local text = box:GetText() or ""
    local max = box.GetMaxLetters and box:GetMaxLetters() or 0
    if max and max > 0 and #text >= max then return end
    box:SetText(text .. ch)
    self:_Refresh()
end

function KB:Delete()
    local box = self.box
    if not box then return end
    -- Letztes Zeichen (auch mehrbytig, UTF-8) entfernen.
    box:SetText(((box:GetText() or ""):gsub("[%z\1-\127\194-\244][\128-\191]*$", "")))
    self:_Refresh()
end

--- Absenden wie die Eingabetaste im Feld, danach schließen.
function KB:Submit()
    local box = self.box
    self:Close()
    local fn = box and box.GetScript and box:GetScript("OnEnterPressed")
    if fn then
        local ok, err = pcall(fn, box)
        if not ok and GH_LogError then GH_LogError("GamepadKeyboard", "OnEnterPressed: " .. tostring(err)) end
    end
end

--- Schließen ohne Absenden; der Fokusrahmen kehrt auf das Feld zurück.
function KB:Close()
    local box = self.box
    self.box = nil
    if self.frame and self.frame:IsShown() then self.frame:Hide() end
    if self.frame then UI.PopInputOverlay(self.frame) end
    local GF = UI.GamepadFocus
    if box and GF and GF.SetCurrent then GF:SetCurrent(box) end
end

function KB.IsOpen() return KB.box ~= nil end

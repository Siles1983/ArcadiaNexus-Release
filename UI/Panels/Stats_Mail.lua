--[[
    ArcadiaNexus – Profil-Reiter: Postfach
    UI/Panels/Stats_Mail.lua

    Dritte Ansicht des Profils neben „Übersicht | Verlauf“ (docs/GDD/Arcadia Postfach/, §3 und §4; Vorschau in vorschau/).
    Regeln und Speicher liegen in Core/MailManager.lua, hier wird nur gezeigt und bedient.
        - links die Liste, neueste zuerst, 7 Zeilen je Seite (festes Skelett), jede im Holzrahmen des Briefpapiers: Porträt,
          Name, Betreff, Datum, roter Punkt für ungelesen, Stern zum Anheften (dunkel = nicht angeheftet) und Papierkorb
        - Löschen fragt immer nach; Rechtsklick auf eine Zeile öffnet ein Menü mit Anheften und Löschen
        - rechts der Brief auf Pergament: Briefkopf, Text, Unterschrift, Antwortstempel oder deren Abdruck; darunter
          „Spiel starten“, „Anheften“, „Absender stummschalten“
        - ein Klick auf eine Zeile öffnet den Brief und liest ihn; beim Öffnen der Ansicht liegt der neueste Brief offen
    Sichtbar nur, solange MailManager.available gilt (für alle seit 1.3.2). Zahl der ungelesenen
    Briefe am Profil-Reiter und am Umschalter.
    Gamepad: Quelle „mail“ bei UI.GamepadInput, solange die Ansicht zu sehen ist. Stern und Papierkorb sind keine Ziele, der
    Fokus springt von Zeile zu Zeile; Viereck öffnet dort das Menü.

    Abhängigkeiten: Stats_UI.lua, Stats_History.lua (Umschalter), HubSettings_Kit.lua, HubSettings_Core.lua (Rückfrage), UI/Core/Menu.lua,
        Core/MailManager.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI    = ArcadiaNexus.UI
local Stats = ArcadiaNexus.StatsUI
local Kit   = ArcadiaNexus.SettingsKit
local MM    = ArcadiaNexus.MailManager

local ASSET     = "Interface\\AddOns\\ArcadiaNexus\\UI\\Assets\\Mail\\"
local MASK_TEX  = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local WHITE     = "Interface\\Buttons\\WHITE8X8"
local ROWS      = 7
local ROW_W     = 244
local ROW_H     = 54      -- an_mail_row.tga ist auf 244 × 54 gemalt (vorschau/bau_listenrahmen.py)
local ROW_STEP  = 58      -- mit Lücke
local ROW_RIM   = 6       -- Breite des Rahmens
local LIST_W    = 256
local GAP       = 8
local SWITCH_W  = 84
local INK       = { 0.21, 0.13, 0.06 }
local INK_SOFT  = { 0.46, 0.33, 0.17 }
local STAMP_RED = { 0.60, 0.14, 0.09 }

local M = {}          -- Bedienelemente der Ansicht
Stats._mail = M

local function L(key) return ArcadiaNexus.LocaleText("UI", key) end

function UI.MailVisible() return MM.available == true end

-- ============================================================
-- PORTRÄT
-- ============================================================

local function Disc(frame, layer, size, r, g, b)
    local t = frame:CreateTexture(nil, layer)
    t:SetTexture(WHITE)
    t:SetVertexColor(r, g, b, 1)
    t:SetSize(size, size)
    t:SetPoint("CENTER", frame, "CENTER", 0, 0)
    local mask = frame:CreateMaskTexture()
    mask:SetTexture(MASK_TEX)
    mask:SetAllPoints(t)
    t:AddMaskTexture(mask)
    return t
end

--- Rundes Porträt mit Goldrand, nimmt keine Maus. frame:SetAvatar(pfad, box), box = { b, h, links, oben, rechts, unten } | nil
function UI.CreateMailAvatar(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    Disc(f, "BACKGROUND", size, 0.72, 0.55, 0.22)
    Disc(f, "BORDER", size - 4, 0.24, 0.17, 0.11)
    f.art = Disc(f, "ARTWORK", size - 4, 1, 1, 1)
    function f:SetAvatar(path, box)
        self.art:SetTexture(path)
        if box then
            self.art:SetTexCoord(box[3] / box[1], box[5] / box[1], box[4] / box[2], box[6] / box[2])
        else
            self.art:SetTexCoord(0, 1, 0, 1)
        end
    end
    return f
end

-- ============================================================
-- LISTE
-- ============================================================

local function TogglePin(entry)
    if entry and not MM:SetPinned(entry, not entry.pin) then print("|cffffd100Arcadia Nexus:|r " .. L("mail_pin_full")) end
end

--- Nach dem Löschen des offenen Briefs: der nächste schon gelesene (erst ältere, dann neuere). Ungelesene öffnet nur ein Klick.
local function ReadNeighbour(entry)
    local list, at = MM:List(), nil
    for i, e in ipairs(list) do if e == entry then at = i end end
    if not at then return nil end
    for i = at + 1, #list do if list[i].read then return list[i] end end
    for i = at - 1, 1, -1 do if list[i].read then return list[i] end end
    return nil
end

local function AskDelete(entry)
    if not entry then return end
    Stats._deleteAsked = true
    local body = L("mail_delete_body"):format((MM:GetTexts(entry)), MM:GetSenderName(MM:GetLetter(entry.id).sender))
    if entry.pin then body = body .. "\n" .. L("mail_delete_pinned") end
    ArcadiaNexus.HubSettings:_ShowConfirm(L("mail_delete_title"), body, function()
        Stats._deleteAsked = nil
        if M.entry == entry then M.entry = ReadNeighbour(entry) end
        MM:Delete(entry)
    end)
end

local function OpenRowMenu(row)
    local entry = row.entry
    if not entry then return end
    UI.HideFrameTooltip()
    UI.Menu.OpenContext(row, {
        { title = (MM:GetTexts(entry)) },
        { text = L(entry.pin and "mail_unpin" or "mail_pin"), onClick = function() TogglePin(entry) end },
        { text = L("mail_delete"), onClick = function() AskDelete(entry) end },
    })
end

--- Kleines Symbol rechts unten in der Zeile, gedämpft bis die Maus darüber ist (wie der Stern der Spieleliste).
local function CreateRowIcon(row, x, titleKey, textKey, hoverColor, onClick)
    local btn = CreateFrame("Button", nil, row)
    btn:SetSize(18, 18)
    btn:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", x, ROW_RIM + 2)
    btn:SetFrameLevel(row:GetFrameLevel() + 3)
    btn.rowIcon = true
    btn.tex = btn:CreateTexture(nil, "ARTWORK")
    btn.tex:SetSize(13, 13)
    btn.tex:SetPoint("CENTER", btn, "CENTER", 0, 0)
    function btn:Paint(over)
        local c = over and hoverColor
        if c then self.tex:SetVertexColor(c[1], c[2], c[3], 1)
        elseif self.lit then self.tex:SetVertexColor(1, 1, 1, 1)
        else self.tex:SetVertexColor(0.60, 0.60, 0.60, 0.75) end
    end
    btn:SetScript("OnEnter", function(self)
        row:LockHighlight()
        self:Paint(not self.lit)
        UI.ShowFrameTooltip(self, L(self.lit and "mail_unpin" or titleKey), L(textKey))
    end)
    btn:SetScript("OnLeave", function(self)
        row:UnlockHighlight()
        self:Paint(false)
        UI.HideFrameTooltip()
    end)
    btn:SetScript("OnClick", function() onClick(row.entry) end)
    return btn
end

local function CreateRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(ROW_W, ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.frame = row:CreateTexture(nil, "BACKGROUND", nil, 0)
    row.frame:SetAllPoints(row)
    row.frame:SetTexture(ASSET .. "an_mail_row")
    local function Fill(layer, r, g, b, a)
        local t = row:CreateTexture(nil, layer, nil, 1)
        t:SetPoint("TOPLEFT", row, "TOPLEFT", ROW_RIM, -ROW_RIM)
        t:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -ROW_RIM, ROW_RIM)
        t:SetColorTexture(r, g, b, a)
        return t
    end
    row.active = Fill("BACKGROUND", 0.72, 0.52, 0.18, 0.40)
    Fill("HIGHLIGHT", 1, 1, 1, 0.08)

    row.avatar = UI.CreateMailAvatar(row, 38)
    row.avatar:SetPoint("LEFT", row, "LEFT", 9, 0)
    row.dot = Disc(row.avatar, "OVERLAY", 12, 0.80, 0.12, 0.08)
    row.dot:ClearAllPoints()
    row.dot:SetPoint("CENTER", row.avatar, "TOPRIGHT", -5, -5)

    row.date = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.date:SetPoint("TOPRIGHT", row, "TOPRIGHT", -11, -12)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.name:SetPoint("TOPLEFT", row.avatar, "TOPRIGHT", 7, -4)
    row.name:SetPoint("RIGHT", row.date, "LEFT", -4, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.subject = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.subject:SetPoint("BOTTOMLEFT", row.avatar, "BOTTOMRIGHT", 7, 4)
    row.subject:SetPoint("RIGHT", row, "RIGHT", -46, 0)
    row.subject:SetJustifyH("LEFT")
    row.subject:SetWordWrap(false)
    row.trash = CreateRowIcon(row, -ROW_RIM - 2, "mail_delete", "mail_delete_tt", { 1, 0.35, 0.25 }, AskDelete)
    row.trash.tex:SetTexture(ASSET .. "an_mail_trash")
    row.pin = CreateRowIcon(row, -ROW_RIM - 20, "mail_pin", "mail_pin_tt", { 1, 0.82, 0 }, TogglePin)
    row.pin.tex:SetAtlas("auctionhouse-icon-favorite", false)

    row:SetScript("OnClick", function(self, button)
        if button == "RightButton" then OpenRowMenu(self)
        elseif self.entry then Stats:_OpenLetter(self.entry) end
    end)
    row:SetScript("OnEnter", function(self)
        if self.entry then UI.ShowFrameTooltip(self, self.name:GetText(), (MM:GetTexts(self.entry))) end
    end)
    row:SetScript("OnLeave", function() UI.HideFrameTooltip() end)
    return row
end

local function BuildList(view, height)
    local box = UI.CreateBox(view, nil, 0, 0, LIST_W, height)
    Stats:_ThemedBorder(box)
    local title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -14)
    title:SetText(L("mail_list"))
    M.allBtn = Kit.Button(box, "mail_read_all", nil, 110, nil, "mail_read_all_tt")
    M.allBtn:SetPoint("TOPRIGHT", box, "TOPRIGHT", -8, -9)
    M.allBtn:SetScript("OnClick", function() MM:MarkAllRead() end)

    M.rows = {}
    for i = 1, ROWS do
        local row = CreateRow(box)
        row:SetPoint("TOPLEFT", box, "TOPLEFT", (LIST_W - ROW_W) / 2, -(38 + (i - 1) * ROW_STEP))
        M.rows[i] = row
    end
    M.empty = box:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    M.empty:SetPoint("TOPLEFT", box, "TOPLEFT", 16, -60)
    M.empty:SetPoint("RIGHT", box, "RIGHT", -16, 0)

    M.pageFS = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    M.pageFS:SetPoint("BOTTOM", box, "BOTTOM", 0, 18)
    M.prevBtn = Kit.Tooltip(UI.CreatePanelButton(box, "<", 32), "hubsettings_history_prev", "mail_prev_tt")
    M.prevBtn:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 40, 12)
    M.prevBtn:SetScript("OnClick", function() M.page = M.page - 1; Stats:_RefreshMail() end)
    M.nextBtn = Kit.Tooltip(UI.CreatePanelButton(box, ">", 32), "hubsettings_history_next", "mail_next_tt")
    M.nextBtn:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -40, 12)
    M.nextBtn:SetScript("OnClick", function() M.page = M.page + 1; Stats:_RefreshMail() end)
end

-- ============================================================
-- BRIEF
-- ============================================================

local function Ink(parent, font, color)
    local fs = parent:CreateFontString(nil, "ARTWORK", font)
    fs:SetTextColor(color[1], color[2], color[3])
    fs:SetShadowOffset(0, 0)
    fs:SetJustifyH("LEFT")
    return fs
end

--- Rahmen wie der Abdruck, nur gerade (vorschau/bau_stempelknopf.py). Die Enden behalten ihre Form, die Mitte folgt dem Text.
local BTN_H, BTN_CAP, BTN_MIN = 40, 22, 64
local CAP_U = BTN_CAP * 2 / 268 -- Bild 268 × 80, doppelte Anzeigegröße

local function CreateStampButton(parent)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetHeight(BTN_H)
    local function Part(u1, u2)
        local t = btn:CreateTexture(nil, "ARTWORK")
        t:SetTexture(ASSET .. "an_mail_stamp_btn")
        t:SetTexCoord(u1, u2, 0, 1)
        return t
    end
    local left, mid, right = Part(0, CAP_U), Part(CAP_U, 1 - CAP_U), Part(1 - CAP_U, 1)
    left:SetSize(BTN_CAP, BTN_H)
    left:SetPoint("LEFT", btn, "LEFT", 0, 0)
    right:SetSize(BTN_CAP, BTN_H)
    right:SetPoint("RIGHT", btn, "RIGHT", 0, 0)
    mid:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
    mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", 0, 0)
    local fill = btn:CreateTexture(nil, "HIGHLIGHT")
    fill:SetPoint("TOPLEFT", btn, "TOPLEFT", 5, -5)
    fill:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -5, 5)
    fill:SetColorTexture(STAMP_RED[1], STAMP_RED[2], STAMP_RED[3], 0.15)
    btn.text = Ink(btn, "QuestTitleFont", STAMP_RED)
    btn.text:SetPoint("CENTER", btn, "CENTER", 0, 0)
    Kit.Tooltip(btn, "mail_stamp", "mail_stamp_tt")
    btn:SetScript("OnClick", function(self)
        if MM:Answer(M.entry, self.stampId) and M.print.anim then M.print.anim:Play() end
    end)
    return btn
end

--- Abdruck: Rahmenbild, schon schräg gemalt; der Text wird im gleichen Winkel gedreht.
local function CreatePrint(paper)
    local f = CreateFrame("Frame", nil, paper)
    f:SetSize(240, 108)
    f:SetPoint("BOTTOMRIGHT", paper, "BOTTOMRIGHT", -14, 12)
    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(f)
    tex:SetTexture(ASSET .. "an_mail_stamp")
    f.text = f:CreateFontString(nil, "OVERLAY", "QuestTitleFont")
    f.text:SetTextColor(STAMP_RED[1], STAMP_RED[2], STAMP_RED[3])
    f.text:SetShadowOffset(0, 0)
    f.text:SetPoint("CENTER", f, "CENTER", 0, 0)
    if f.text.SetRotation then f.text:SetRotation(math.rad(9)) end
    if f.CreateAnimationGroup then
        local group = f:CreateAnimationGroup()
        local scale = group:CreateAnimation("Scale")
        scale:SetScaleFrom(1.7, 1.7)
        scale:SetScaleTo(1, 1)
        scale:SetDuration(0.18)
        local alpha = group:CreateAnimation("Alpha")
        alpha:SetFromAlpha(0)
        alpha:SetToAlpha(1)
        alpha:SetDuration(0.18)
        f.anim = group
    end
    return f
end

local function BuildLetter(view, width, height)
    local box = UI.CreateBox(view, nil, LIST_W + GAP, 0, width, height)
    Stats:_ThemedBorder(box)
    local paper = CreateFrame("Frame", nil, box)
    paper:SetPoint("TOPLEFT", box, "TOPLEFT", 10, -10)
    paper:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -10, 44)
    local bg = paper:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(paper)
    bg:SetTexture(ASSET .. "an_mail_paper")
    M.paper = paper

    local avatar = UI.CreateMailAvatar(paper, 96)
    avatar:SetPoint("TOPLEFT", paper, "TOPLEFT", 26, -22)
    M.avatar = avatar
    M.name = Ink(paper, "QuestTitleFont", INK)
    M.name:SetPoint("TOPLEFT", avatar, "TOPRIGHT", 16, -20)
    M.name:SetPoint("RIGHT", paper, "RIGHT", -84, 0)
    M.game = Ink(paper, "GameFontNormalSmall", INK_SOFT)
    M.game:SetPoint("TOPLEFT", M.name, "BOTTOMLEFT", 0, -5)
    M.game:SetPoint("RIGHT", paper, "RIGHT", -84, 0)
    M.date = Ink(paper, "GameFontNormalSmall", INK_SOFT)
    M.date:SetPoint("TOPLEFT", M.game, "BOTTOMLEFT", 0, -4)

    local seal = paper:CreateTexture(nil, "ARTWORK")
    seal:SetSize(52, 52)
    seal:SetPoint("TOPRIGHT", paper, "TOPRIGHT", -24, -22)
    seal:SetTexture(ASSET .. "an_mail_seal")

    local line = paper:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(INK_SOFT[1], INK_SOFT[2], INK_SOFT[3], 0.7)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", paper, "TOPLEFT", 26, -128)
    line:SetPoint("RIGHT", paper, "RIGHT", -26, 0)

    M.subject = Ink(paper, "QuestTitleFont", INK)
    M.subject:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -14)
    M.subject:SetPoint("RIGHT", paper, "RIGHT", -26, 0)
    M.text = Ink(paper, "QuestFont", INK)
    M.text:SetPoint("TOPLEFT", M.subject, "BOTTOMLEFT", 0, -10)
    M.text:SetPoint("RIGHT", paper, "RIGHT", -26, 0)
    M.text:SetSpacing(4)
    M.sign = Ink(paper, "QuestFont", INK_SOFT)
    M.sign:SetPoint("TOPLEFT", M.text, "BOTTOMLEFT", 0, -12)

    M.answer = Ink(paper, "GameFontNormalSmall", INK_SOFT)
    M.answer:SetPoint("BOTTOMLEFT", paper, "BOTTOMLEFT", 26, 34)
    M.answer:SetText(L("mail_answer"))
    M.stamps = { CreateStampButton(paper), CreateStampButton(paper) }
    M.stamps[1]:SetPoint("LEFT", M.answer, "RIGHT", 12, 0)
    M.stamps[2]:SetPoint("LEFT", M.stamps[1], "RIGHT", 12, 0)
    M.print = CreatePrint(paper)

    M.playBtn = Kit.Button(box, "mail_play", nil, 120, nil, "mail_play_tt")
    M.playBtn:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 10, 12)
    M.playBtn:SetScript("OnClick", function()
        local letter = M.entry and MM:GetLetter(M.entry.id)
        if letter and letter.play then UI.OpenGame(letter.play) end
    end)
    M.pinBtn = Kit.Button(box, "mail_pin", nil, 100, nil, "mail_pin_tt")
    M.pinBtn:SetScript("OnClick", function() TogglePin(M.entry) end)
    M.muteBtn = Kit.Button(box, "mail_mute", nil, 180, nil, "mail_mute_tt")
    M.muteBtn:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -10, 12)
    M.muteBtn:SetScript("OnClick", function()
        local id = MM:GetLetter(M.entry.id).sender.id
        MM:SetMuted(id, not MM:IsMuted(id))
    end)
end

-- ============================================================
-- ANZEIGE
-- ============================================================

local function ShowLetter()
    local entry = M.entry
    M.paper:SetShown(entry ~= nil)
    M.pinBtn:SetShown(entry ~= nil)
    M.muteBtn:SetShown(entry ~= nil)
    if not entry then
        M.playBtn:Hide()
        return
    end
    local letter = MM:GetLetter(entry.id)
    local sender, GR = letter.sender, ArcadiaNexus.GameRegistry
    M.avatar:SetAvatar(MM:GetAvatar(entry))
    M.name:SetText(MM:GetSenderName(sender))
    M.game:SetText(GR.GetLabel(letter.play or sender.games[1]) or "")
    M.date:SetText(ArcadiaNexus.Format.Date(entry.t, { year4 = true }))
    local subject, text, sign = MM:GetTexts(entry)
    M.subject:SetText(subject)
    M.text:SetText(text)
    M.sign:SetText(sign or "")

    local stamps, chosen = letter.stamps or {}, nil
    for i, btn in ipairs(M.stamps) do
        local stamp = stamps[i]
        btn:SetShown(stamp ~= nil and entry.answer == nil)
        if stamp then
            btn.stampId = stamp.id
            btn.text:SetText(MM:GetStampLabel(stamp))
            btn:SetWidth(math.max(BTN_MIN, math.ceil(btn.text:GetStringWidth() or 80) + 32))
        end
    end
    for _, stamp in ipairs(stamps) do if stamp.id == entry.answer then chosen = stamp end end
    M.answer:SetShown(#stamps > 0 and entry.answer == nil)
    M.print:SetShown(chosen ~= nil)
    if chosen then M.print.text:SetText(MM:GetStampLabel(chosen)) end

    local canPlay = letter.play ~= nil and GR.GetById(letter.play) ~= nil
    M.playBtn:SetShown(canPlay)
    M.pinBtn:ClearAllPoints()
    if canPlay then M.pinBtn:SetPoint("LEFT", M.playBtn, "RIGHT", 8, 0)
    else M.pinBtn:SetPoint("BOTTOMLEFT", M.playBtn, "BOTTOMLEFT", 0, 0) end
    M.pinBtn:SetLabel(L(entry.pin and "mail_unpin" or "mail_pin"))
    M.muteBtn:SetLabel(L(MM:IsMuted(sender.id) and "mail_unmute" or "mail_mute"))
end

function Stats:_RefreshMail()
    if not M.rows then return end
    local list, known = MM:List(), false
    for _, entry in ipairs(list) do known = known or entry == M.entry end
    if not known then M.entry = nil end
    local pages = math.max(1, math.ceil(#list / ROWS))
    M.page = math.max(1, math.min(M.page or 1, pages))
    local unread = false
    for _, entry in ipairs(list) do unread = unread or not entry.read end
    for i, row in ipairs(M.rows) do
        local entry = list[(M.page - 1) * ROWS + i]
        row.entry = entry
        row:SetShown(entry ~= nil)
        if entry then
            local letter = MM:GetLetter(entry.id)
            row.avatar:SetAvatar(MM:GetAvatar(entry))
            row.name:SetText(MM:GetSenderName(letter.sender))
            row.subject:SetText((MM:GetTexts(entry)))
            row.date:SetText(ArcadiaNexus.Format.Date(entry.t))
            row.name:SetTextColor(1, 0.82, 0, entry.read and 0.65 or 1)
            row.subject:SetTextColor(1, 1, 1, entry.read and 0.65 or 1)
            row.dot:SetShown(not entry.read)
            row.pin.lit = entry.pin == true
            row.pin:Paint(false)
            row.trash:Paint(false)
            row.active:SetShown(entry == M.entry)
            local tone = entry == M.entry and 1 or 0.78
            row.frame:SetVertexColor(tone, tone, tone, 1)
        end
    end
    M.empty:SetText(#list == 0 and L(MM:IsEnabled() and "mail_empty" or "mail_off") or "")
    M.pageFS:SetText((L("hubsettings_history_page") or "Seite %d / %d"):format(M.page, pages))
    M.prevBtn:SetEnabled(M.page > 1)
    M.nextBtn:SetEnabled(M.page < pages)
    M.allBtn:SetEnabled(unread)
    ShowLetter()
end

--- Öffnet einen Brief, er gilt damit als gelesen.
function Stats:_OpenLetter(entry)
    M.entry = entry
    if not MM:MarkRead(entry) then self:_RefreshMail() end -- sonst zeichnet MAIL_CHANGED neu
end

--- Von Stats:SetView, wenn die Ansicht aufgeht.
function Stats:_ShowMail()
    M.page, M.entry = 1, nil
    local newest = MM:List()[1]
    if newest then self:_OpenLetter(newest) else self:_RefreshMail() end
end

-- ============================================================
-- AUFBAU
-- ============================================================

M.PAD_DECL = { focus = {
    preferred = function() return M.rows[1]:IsShown() and M.rows[1] or nil end,
    back = function() Stats:SetView("overview") end,
    exclude = function(f) return f.rowIcon == true end, -- sonst läge der Stern zwischen zwei Zeilen im Weg
} }

--- Umschalter: Postfach rechts, die beiden anderen rücken nach links. Ohne Postfach bleibt alles wie vorher.
local function UpdateSwitch()
    local visible, hero = UI.MailVisible(), Stats._hero
    M.viewBtn:SetShown(visible)
    Stats._viewHistoryBtn:ClearAllPoints()
    if visible then Stats._viewHistoryBtn:SetPoint("RIGHT", M.viewBtn, "LEFT", -4, 0)
    else Stats._viewHistoryBtn:SetPoint("TOPRIGHT", hero, "TOPRIGHT", Stats.SWITCH_X, -14) end
    Stats:_SetHeroTextWidth(visible and SWITCH_W + 4 or 0)
    local unread = visible and MM:CountUnread() or 0
    M.badge:SetLabel(tostring(unread))
    M.badge:SetShown(unread > 0)
    if not visible and Stats._view == "mail" then Stats:SetView("overview") end
end

--- Wird von Stats:BuildPanel nach dem Verlauf gerufen.
function Stats:_BuildMailView(p)
    local hero, grid = self._hero, self._grid
    M.viewBtn = Kit.Button(hero, "stats_view_mail", nil, SWITCH_W, nil, "stats_view_mail_tt")
    M.viewBtn:SetPoint("TOPRIGHT", hero, "TOPRIGHT", self.SWITCH_X, -14)
    M.viewBtn:SetScript("OnClick", function() Stats:SetView("mail") end)
    self._viewMailBtn, self._tourBoxes[6] = M.viewBtn, M.viewBtn
    M.badge = UI.CreatePlaque(M.viewBtn)
    M.badge:SetPoint("CENTER", M.viewBtn, "TOPRIGHT", -6, -1)

    local view = CreateFrame("Frame", nil, p)
    self:_PlaceView(view)
    view:Hide()
    BuildList(view, grid:GetHeight())
    BuildLetter(view, self.VIEW_W - LIST_W - GAP, grid:GetHeight())
    self:_BindPad("mail", view, M.PAD_DECL)
    self._mailView = view
    UpdateSwitch()
end

ArcadiaNexus.Engine:On("MAIL_CHANGED", function()
    UI.Tabs.RefreshBadges()
    if not M.viewBtn then return end
    UpdateSwitch()
    if Stats._view == "mail" then Stats:_RefreshMail() end
end)

--[[
    ArcadiaNexus – HubSettings Seite: Einblendungen
    UI/Settings/HubSettings_TabNotices.lua

    PLAN_SETTINGSPANEL Schritt 3 (Abschnitt 3.1): eine Spalte wie die WoW-Einstellungen.
        Erfolgsmeldung:  anzeigen (showToast) · Position [Verschieben] [Vorschau] (toastAnchor)
        Spiel des Tages: Infozeile „Heute: …“ · Box anzeigen (showGotd) · Position [Verschieben] (gotdAnchor)
        Klänge:          bei Einblendungen (soundToast) · beim Levelaufstieg (soundLevelUp), je mit [Anhören]
        Arcadia-Postfach: an/aus · Schalter je Absender (MailManager), nur solange UI.MailVisible()
    „Standard“ (E-SP4): alle Schalter und beide Positionen. Die einzelnen Zurücksetzen-Knöpfe entfallen.
    Enthält außerdem die Anker zum Verschieben (bis 1.2.9 in HubSettings_TabGeneral.lua).

    Abhängigkeiten: HubSettings_Core.lua, HubSettings_Kit.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI          = ArcadiaNexus.UI
local HubSettings = ArcadiaNexus.HubSettings
local CS          = ArcadiaNexus.ClientSettingsStore
local Kit         = ArcadiaNexus.SettingsKit
local MM          = ArcadiaNexus.MailManager

local function L(key)
    return ArcadiaNexus.LocaleText("UI", key)
end

local function ApplyShowToast(val)
    CS.SetFlag("showToast", val)
    local TM = ArcadiaNexus.ToastManager
    if not val and TM and TM.ClearAll then TM:ClearAll() end
end

local SOUND_ROWS = { -- Schalter in ClientSettingsStore, Text, Vorgabe, Klang für „Anhören“
    { "soundToast",   "hubsettings_sound_toast", "Klang bei Einblendungen", "achievement" },
    { "soundLevelUp", "hubsettings_sound_level", "Klang beim Levelaufstieg", "levelUp" },
}

local function ApplyShowGotd(val)
    CS.SetFlag("showGotd", val)
    if ArcadiaNexus.UI and ArcadiaNexus.UI.UpdateBadge then ArcadiaNexus.SafeCall("HubSettings Notices", ArcadiaNexus.UI.UpdateBadge) end
end

--- Ziehrahmen: so groß wie die Einblendung selbst, bleibt am Bildschirmrand hängen.
local function SetupAnchorFrame(af)
    af:SetSize(UI.NOTICE_W, UI.NOTICE_H)
    af:SetClampedToScreen(true)
end

local function PlaceAnchorFrame(af, dbKey)
    local x, y = UI.GetNoticePos(dbKey)
    af:ClearAllPoints()
    af:SetPoint("TOP", UIParent, "TOP", x, y)
    af:Show()
end

-- ============================================================
-- SEITE
-- ============================================================

function HubSettings:_BuildTabNotices(parent)
    local page = Kit.Page(parent)
    self._noticesPage = page

    -- ── Erfolgsmeldung ────────────────────────────────────────
    page:Section("hubsettings_toast_section", "Erfolgsmeldung")

    local toastCB = Kit.Checkbox(parent, "hubsettings_toast_show", "Erfolgsmeldung anzeigen", "hubsettings_toast_show_tt")
    toastCB:SetChecked(CS.GetFlag("showToast", true))
    toastCB:SetScript("OnClick", function(cb) ApplyShowToast(cb:GetChecked() and true or false) end)
    page:Row("hubsettings_toast_show", "Erfolgsmeldung anzeigen", "hubsettings_toast_show_tt", toastCB)
    self._toastShowCB = toastCB

    local anchorBtn = Kit.Button(parent, "hubsettings_toast_anchor_show", "Verschieben", nil, nil, "hubsettings_toast_anchor_show_tt")
    anchorBtn:SetScript("OnClick", function() HubSettings:_ToggleAnchor() end)
    local previewBtn = Kit.Button(parent, "hubsettings_toast_preview", "Vorschau", nil, nil, "hubsettings_toast_preview_tt")
    previewBtn:SetScript("OnClick", function() HubSettings:_PreviewToast() end)
    page:Row("hubsettings_position_row", "Position", "hubsettings_toast_anchor_show_tt", anchorBtn, previewBtn)
    self._anchorBtn    = anchorBtn
    self._anchorBtnLbl = anchorBtn

    local coordFS = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    coordFS:SetTextColor(0.60, 0.60, 0.60)
    page:Note(nil, nil, coordFS)
    self._coordFS = coordFS

    -- ── Spiel des Tages ───────────────────────────────────────
    page:Section("hubsettings_gotd_section", "Spiel des Tages")

    local gotdNameFS = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    gotdNameFS:SetTextColor(0.40, 0.90, 0.40)
    page:Note(nil, nil, gotdNameFS)
    self._gotdNameFS = gotdNameFS

    local showCB = Kit.Checkbox(parent, "hubsettings_gotd_show", "Box anzeigen", "hubsettings_gotd_show_tt")
    showCB:SetChecked(CS.GetFlag("showGotd", true))
    showCB:SetScript("OnClick", function(cb) ApplyShowGotd(cb:GetChecked() and true or false) end)
    page:Row("hubsettings_gotd_show", "Box anzeigen", "hubsettings_gotd_show_tt", showCB)
    self._gotdShowCB = showCB

    local gotdAnchorBtn = Kit.Button(parent, "hubsettings_gotd_anchor_show", "Verschieben", nil, nil, "hubsettings_gotd_anchor_show_tt")
    gotdAnchorBtn:SetScript("OnClick", function() HubSettings:_ToggleGotdAnchor() end)
    page:Row("hubsettings_position_row", "Position", "hubsettings_gotd_anchor_show_tt", gotdAnchorBtn)
    self._gotdAnchorBtn    = gotdAnchorBtn
    self._gotdAnchorBtnLbl = gotdAnchorBtn

    -- ── Klänge ────────────────────────────────────────────────
    page:Section("hubsettings_sound_section", "Klänge")
    self._soundCBs, self._soundBtns = {}, {}
    for _, row in ipairs(SOUND_ROWS) do
        local flag, key, text, cue = row[1], row[2], row[3], row[4]
        local cb = Kit.Checkbox(parent, key, text, key .. "_tt")
        cb:SetChecked(CS.GetFlag(flag, true))
        cb:SetScript("OnClick", function(box) CS.SetFlag(flag, box:GetChecked() and true or false) end)
        local listenBtn = Kit.Button(parent, "hubsettings_sound_listen", "Anhören", nil, nil, "hubsettings_sound_listen_tt")
        listenBtn:SetScript("OnClick", function() UI.Sounds.Hub:Preview(cue) end)
        page:Row(key, text, key .. "_tt", cb, listenBtn)
        self._soundCBs[flag], self._soundBtns[flag] = cb, listenBtn
    end

    self:_BuildMailSection(parent)
    self:_FinishNotices(560) -- vorläufige Breite; refreshLayout setzt die echte
end

-- ============================================================
-- ARCADIA-POSTFACH
-- ============================================================
-- Eigene kleine Seite unter der übrigen, nur bei sichtbarem Postfach (UI.MailVisible).

local MAIL_COLS, MAIL_ROW_H, MAIL_AVATAR = 3, 46, 38

function HubSettings:_BuildMailSection(parent)
    local host = CreateFrame("Frame", nil, parent)
    host:SetHeight(1)
    local page = Kit.Page(host)
    self._mailHost, self._mailPage, self._mailSenders = host, page, {}
    page:Section("hubsettings_mail_section", "Arcadia-Postfach")

    local cb = Kit.Checkbox(host, "hubsettings_mail_show", "Briefe erhalten", "hubsettings_mail_show_tt")
    cb:SetScript("OnClick", function(box) MM:SetEnabled(box:GetChecked() and true or false) end)
    page:Row("hubsettings_mail_show", "Briefe erhalten", "hubsettings_mail_show_tt", cb)
    self._mailShowCB = cb

    local block = CreateFrame("Frame", nil, host)
    for i, sender in ipairs(MM:GetSenders()) do
        local box = UI.CreateCheckbox(block, "", 0, 0)
        Kit.StyleCheckbox(box)
        Kit.Tooltip(box, "hubsettings_mail_sender", "hubsettings_mail_sender_tt")
        box:SetScript("OnClick", function(self) MM:SetMuted(sender.id, not self:GetChecked()) end)
        local avatar = UI.CreateMailAvatar(block, MAIL_AVATAR)
        avatar:SetPoint("LEFT", box, "RIGHT", 6, 0)
        avatar:SetAvatar(MM:GetAvatar(sender))
        box._label:ClearAllPoints()
        box._label:SetPoint("LEFT", avatar, "RIGHT", 8, 0)
        box._label:SetText(MM:GetSenderName(sender))
        self._mailSenders[i] = { id = sender.id, box = box, avatar = avatar }
    end
    page:Block(block, function(width)
        for i, s in ipairs(HubSettings._mailSenders) do
            local col, row = (i - 1) % MAIL_COLS, math.floor((i - 1) / MAIL_COLS)
            s.box:ClearAllPoints()
            s.box:SetPoint("LEFT", block, "TOPLEFT", col * math.floor(width / MAIL_COLS), -(row + 0.5) * MAIL_ROW_H)
        end
        return math.ceil(#HubSettings._mailSenders / MAIL_COLS) * MAIL_ROW_H
    end)
    self:_RefreshMailSection()
end

function HubSettings:_RefreshMailSection()
    if not self._mailShowCB then return end
    local on = MM:IsEnabled()
    self._mailShowCB:SetChecked(on)
    for _, s in ipairs(self._mailSenders) do
        s.box:SetChecked(not MM:IsMuted(s.id))
        s.box:SetEnabled(on)
        s.box:SetAlpha(on and 1 or 0.45)
        s.avatar:SetAlpha(on and 1 or 0.45)
    end
end

--- Beide Teile untereinander setzen; der Rollbalken braucht die gemeinsame Höhe.
function HubSettings:_FinishNotices(width)
    local page, host = self._noticesPage, self._mailHost
    if not page then return end
    local y = page:Finish(width)
    local visible = UI.MailVisible()
    host:SetShown(visible)
    if visible then
        y = y + Kit.PAGE.CARD_GAP
        host:ClearAllPoints()
        host:SetPoint("TOPLEFT", page.parent, "TOPLEFT", 0, -y)
        local h = self._mailPage:Finish(width)
        host:SetSize(width, h)
        page.parent._contentHeight = y + h
    end
end

ArcadiaNexus.Engine:On("MAIL_CHANGED", function() HubSettings:_RefreshMailSection() end)

function HubSettings:_PreviewToast()
    local TM = ArcadiaNexus.ToastManager
    if TM and TM.PreviewStack then
        ArcadiaNexus.SafeCall("HubSettings Notices", function() TM:PreviewStack() end)
    elseif TM and TM.Show then
        ArcadiaNexus.SafeCall("HubSettings Notices", function()
            TM:Show({
                icon     = "Interface\\Icons\\Achievement_General_StayClassy",
                title_de = "Vorschau-Erfolg",  title_en = "Preview Achievement",
                desc_de  = "So sieht der Toast aus!", desc_en = "This is how the toast looks!",
                _preview = true,
            })
        end)
    end
end

--- „Standard“ (E-SP4): Einblendungen und ihre Klänge an, beide Positionen auf den Standard.
function HubSettings:_DefaultsNotices()
    if self._anchorActive then self:_HideAnchor() end
    if self._gotdAnchorActive then self:_HideGotdAnchor() end
    ApplyShowToast(true)
    CS.ResetAnchor("toastAnchor")
    local TM = ArcadiaNexus.ToastManager
    if TM and TM.UpdateAnchor then TM:UpdateAnchor() end
    for _, row in ipairs(SOUND_ROWS) do CS.SetFlag(row[1], true) end
    ApplyShowGotd(true)
    CS.ResetAnchor("gotdAnchor")
    UI.PlaceGotdBadge()
    if UI.MailVisible() then
        MM:SetEnabled(true)
        for _, sender in ipairs(MM:GetSenders()) do MM:SetMuted(sender.id, false) end
    end
    self:_UpdateCoordDisplay()
end

-- ============================================================
-- TOAST-ANKER
-- ============================================================

HubSettings._anchorActive = false
HubSettings._anchorFrame  = nil

function HubSettings:_ToggleAnchor()
    if self._anchorActive then self:_HideAnchor()
    else self:_ShowAnchor() end
end

function HubSettings:_ShowAnchor()
    self._anchorActive = true
    if self._anchorBtnLbl then
        self._anchorBtnLbl:SetLabel(L("hubsettings_toast_anchor_confirm") or "Position bestätigen")
    end

    if not self._anchorFrame then
        local af = CreateFrame("Frame", "ArcadiaNexus_ToastAnchorDrag", UIParent, "BackdropTemplate")
        SetupAnchorFrame(af)
        af:SetFrameStrata("TOOLTIP")
        af:SetFrameLevel(500)
        af:EnableMouse(true)
        af:SetMovable(true)
        af:RegisterForDrag("LeftButton")
        af:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile=true, tileEdge=true, edgeSize=16,
            insets={left=4,right=4,top=4,bottom=4},
        })
        af:SetBackdropColor(0.10, 0.05, 0.00, 0.70)
        af:SetBackdropBorderColor(1.00, 0.82, 0.00, 1)

        local hint = af:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        hint:SetAllPoints(af)
        hint:SetJustifyH("CENTER")
        hint:SetJustifyV("MIDDLE")
        hint:SetText(L("hubsettings_anchor_label") or "Toast-Anker  (Ziehen zum Positionieren)")
        hint:SetTextColor(1.00, 0.82, 0.00)

        af:SetScript("OnDragStart", function(self)
            self:StartMoving()
            self:SetScript("OnUpdate", function(f) HubSettings:_DragPreview(f, "toastAnchor") end)
        end)
        af:SetScript("OnDragStop", function(self)
            self:SetScript("OnUpdate", nil)
            self:StopMovingOrSizing()
            HubSettings:_SaveAnchorPos(self, "toastAnchor")
            HubSettings:_UpdateCoordDisplay()
            local TM = ArcadiaNexus.ToastManager
            if TM and TM.UpdateAnchor then TM:UpdateAnchor() end
        end)

        self._anchorFrame = af
    end

    PlaceAnchorFrame(self._anchorFrame, "toastAnchor")
end

function HubSettings:_HideAnchor()
    self._anchorActive = false
    if self._anchorFrame then self._anchorFrame:Hide() end
    if self._anchorBtnLbl then
        self._anchorBtnLbl:SetLabel(L("hubsettings_toast_anchor_show") or "Verschieben")
    end
    self:_UpdateCoordDisplay()
end

-- ============================================================
-- GOTD-ANKER
-- ============================================================

HubSettings._gotdAnchorActive = false
HubSettings._gotdAnchorFrame  = nil

function HubSettings:_ToggleGotdAnchor()
    if self._gotdAnchorActive then self:_HideGotdAnchor()
    else self:_ShowGotdAnchor() end
end

function HubSettings:_ShowGotdAnchor()
    self._gotdAnchorActive = true
    if self._gotdAnchorBtnLbl then
        self._gotdAnchorBtnLbl:SetLabel(L("hubsettings_toast_anchor_confirm") or "Position bestätigen")
    end

    if not self._gotdAnchorFrame then
        local af = CreateFrame("Frame", "ArcadiaNexus_GotdAnchorDrag", UIParent, "BackdropTemplate")
        SetupAnchorFrame(af)
        af:SetFrameStrata("TOOLTIP")
        af:SetFrameLevel(500)
        af:EnableMouse(true)
        af:SetMovable(true)
        af:RegisterForDrag("LeftButton")
        af:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile=true, tileEdge=true, edgeSize=12,
            insets={left=3,right=3,top=3,bottom=3},
        })
        af:SetBackdropColor(0.05, 0.05, 0.08, 0.90)
        af:SetBackdropBorderColor(0.90, 0.75, 0.30, 1)

        local hint = af:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hint:SetAllPoints(af)
        hint:SetJustifyH("CENTER")
        hint:SetJustifyV("MIDDLE")
        hint:SetText(L("hubsettings_gotd_anchor_label") or "GOTD-Anker  (Ziehen zum Positionieren)")
        hint:SetTextColor(1.00, 0.82, 0.00)

        af:SetScript("OnDragStart", function(self)
            self:StartMoving()
            self:SetScript("OnUpdate", function(f) HubSettings:_DragPreview(f, "gotdAnchor") end)
        end)
        af:SetScript("OnDragStop", function(self)
            self:SetScript("OnUpdate", nil)
            self:StopMovingOrSizing()
            HubSettings:_SaveAnchorPos(self, "gotdAnchor")
        end)

        self._gotdAnchorFrame = af
    end

    PlaceAnchorFrame(self._gotdAnchorFrame, "gotdAnchor")
end

function HubSettings:_HideGotdAnchor()
    self._gotdAnchorActive = false
    if self._gotdAnchorFrame then self._gotdAnchorFrame:Hide() end
    if self._gotdAnchorBtnLbl then
        self._gotdAnchorBtnLbl:SetLabel(L("hubsettings_gotd_anchor_show") or "Verschieben")
    end
end

-- ============================================================
-- ANKER-POSITION SPEICHERN
-- ============================================================

--- Position eines Anker-Rahmens relativ zu UIParent oben Mitte, wie sie gespeichert wird (immer im Bild).
function HubSettings:_AnchorPos(frame)
    local cx, cy = frame:GetCenter()
    if not cx then return nil end
    local uw = UIParent:GetWidth()
    local uh = UIParent:GetHeight()
    local fh = frame:GetHeight() or 0
    return UI.ClampNotice(cx - uw / 2, (cy + fh / 2) - uh)
end

function HubSettings:_SaveAnchorPos(frame, dbKey)
    local nx, ny = self:_AnchorPos(frame)
    if not nx then return end
    CS.SetAnchor(dbKey, nx, ny)
    if dbKey == "gotdAnchor" then UI.PlaceGotdBadge(nx, ny) end
end

--- Während des Ziehens: Anzeige mitführen, ohne zu speichern. Gespeichert wird nur in OnDragStop
--- (PLAN_AUDIT_2026-11-22, U-05). Das OnUpdate hängt nur zwischen OnDragStart und OnDragStop am Rahmen.
function HubSettings:_DragPreview(frame, dbKey)
    local nx, ny = self:_AnchorPos(frame)
    if not nx then return end
    if dbKey == "gotdAnchor" then UI.PlaceGotdBadge(nx, ny) else self:_UpdateCoordDisplay(nx, ny) end
end

-- ============================================================
-- REGISTRY
-- ============================================================

ArcadiaNexus.RegisterHubSettingsTab({
    id            = "NOTICES",
    labelKey      = "hubsettings_tab_notices",
    tooltipKey    = "hubsettings_tab_notices_tt",
    labelFallback = "Einblendungen",
    order         = 12,
    group         = "arcadia",
    buildContent  = function(parent) HubSettings:_BuildTabNotices(parent) end,
    refreshLayout = function(hs, pw)
        hs:_FinishNotices(pw)
    end,
    onSelect      = function(hs) hs:_RefreshAll(); hs:_RefreshMailSection() end,
    defaults      = function() HubSettings:_DefaultsNotices() end,
})

--[[
    ArcadiaNexus – Profil-Reiter: Verlauf
    UI/Panels/Stats_History.lua

    PLAN_SETTINGSPANEL Schritt 5 (E-SP1, Befund B-4): Umschalter „Übersicht | Verlauf“ im Profilkopf. „Verlauf“ zeigt an
    der Stelle des 2×2-Rasters die zuletzt erhaltenen Erfolge, Tavern-Gold-Buchungen und erledigten Daily-/Weekly-
    Challenges (Roadmap 1.5, Schritt 3; bis 1.2.9 ein Reiter der Einstellungen).
        - 20 Zeilen je Seite (festes Skelett, so viele passen in die Höhe des Rasters), Filter, Seiten
        - „Verlauf löschen“ mit Rückfrage, „Automatisch löschen“ (nie / 7 / 30 / 90 Tage, läuft beim Login)
        - Texte werden beim Anzeigen aus Art, ID und Sprache gebaut (R4)
    Die Ansicht wird nicht gespeichert: beim Verlassen des Reiters geht es zurück auf „Übersicht“.

    Abhängigkeiten: Stats_UI.lua, HubSettings_Core.lua (Rückfrage), HubSettings_Kit.lua, Core/HistoryLog.lua (HistoryStore),
                    Achievement_UI_Helpers.lua (Stufenname)
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI          = ArcadiaNexus.UI
local Stats       = ArcadiaNexus.StatsUI
local HubSettings = ArcadiaNexus.HubSettings
local Kit         = ArcadiaNexus.SettingsKit

local PAGE_SIZE = 20
local ROW_H     = 18
local HEAD_H    = 92   -- Bedienzeilen + Spaltenköpfe
local SWITCH_W  = 84

local KIND_COLOR = {
    ach    = { 1.00, 0.82, 0.00 },
    gold   = { 1.00, 0.70, 0.20 },
    daily  = { 0.45, 0.80, 1.00 },
    weekly = { 0.70, 0.55, 1.00 },
}

-- Echter Text oder nil (U-14): Rückfälle `L(x) or …` greifen; fehlende Schlüssel zeigen nicht mehr "[key]".
local function L(key)
    return ArcadiaNexus.LocaleText("UI", key)
end

local function Store() return ArcadiaNexus.HistoryStore end

local function IsGerman() return ArcadiaNexus.ActiveLocale == "deDE" end

local function Localized(def, field)
    if not def then return nil end
    local de, en = def[field .. "_de"], def[field .. "_en"]
    if IsGerman() then return de or en end
    return en or de
end

local function SignedValue(v, unit)
    if type(v) ~= "number" then return "" end
    return (v > 0 and "+" or "") .. tostring(v) .. " " .. unit
end

--- Anzeige eines Eintrags: Art, Text, Wert. Unbekannte IDs (entfernte Inhalte) zeigen die ID.
function Stats:_HistoryText(e)
    local kindLabel = L("hubsettings_history_kind_" .. e.k) or e.k
    local text, value
    if e.k == "ach" then
        local AM = ArcadiaNexus.AchievementManager
        local tier, group
        if AM and AM.FindTier then tier, group = AM:FindTier(e.id) end
        text = Localized(group, "title")
        if text and tier and tier.tierName then
            -- tierName ist der interne Name („Silber“); angezeigt wird die Übersetzung (N-021)
            text = text .. " (" .. ArcadiaNexus.AchUI_H.TierLabel(tier.tierName) .. ")"
        end
        value = SignedValue(e.v, "XP")
    elseif e.k == "gold" then
        text = L("hubsettings_history_gold_" .. e.id)
        value = SignedValue(e.v, L("hubsettings_history_unit_gold") or "Gold")
    else
        local CM = ArcadiaNexus.ChallengeManager
        local def = CM and CM.GetDefinition and CM:GetDefinition(e.id)
        text = Localized(def, "title")
        value = SignedValue(e.v, L("hubsettings_history_unit_gold") or "Gold")
    end
    return kindLabel, text or ("|cff888888" .. tostring(e.id) .. "|r"), value
end

local function FormatTime(t)
    return ArcadiaNexus.Format.Date(t, { year4 = true, time = true })
end

-- ============================================================
-- UMSCHALTER ÜBERSICHT | VERLAUF
-- ============================================================

local function MarkSwitch(btn, active)
    if active then btn:LockHighlight() else btn:UnlockHighlight() end
    btn:SetNormalFontObject(active and "GameFontHighlight" or "GameFontNormal")
end

--- Ansicht des Profil-Reiters: "overview" (2×2-Raster), "history" oder "mail" (Stats_Mail.lua). Nur im Speicher.
function Stats:SetView(view)
    if not self._historyView then return end
    if self._customize then self:_EndCustomize() end -- „Anpassen“ gilt nur der Übersicht (Stats_Customize.lua)
    local history = view == "history"
    local mail = view == "mail" and self._mailView ~= nil and UI.MailVisible()
    -- „Verlauf löschen?“ gilt nur dieser Ansicht und schließt mit ihr (Audit 1.3.0, N-025)
    if not history and self._clearAsked then
        self._clearAsked = nil
        local dialog = HubSettings._confirmDialog
        if dialog then dialog:Hide() end
    end
    -- ebenso „Brief löschen?“ im Postfach (Stats_Mail.lua)
    if not mail and self._deleteAsked then
        self._deleteAsked = nil
        local dialog = HubSettings._confirmDialog
        if dialog then dialog:Hide() end
    end
    self._view = history and "history" or mail and "mail" or "overview"
    self._grid:SetShown(self._view == "overview")
    self._historyView:SetShown(history)
    if history then self:_RefreshHistory() end
    if self._mailView then
        self._mailView:SetShown(mail)
        if mail then self:_ShowMail() end
        MarkSwitch(self._viewMailBtn, mail)
    end
    MarkSwitch(self._viewOverviewBtn, self._view == "overview")
    MarkSwitch(self._viewHistoryBtn, history)
    if self._customize then self:_EndCustomize() end -- noch einmal: Der Knopf „Anpassen“ folgt der neuen Ansicht
end

--- Wird von Stats:BuildPanel gerufen, wenn Kopf und Raster stehen.
function Stats:_BuildHistoryView(p)
    local hero, grid = self._hero, self._grid

    -- Rechts im Kopf, links neben Gold und Login-Serie
    local historyBtn = Kit.Button(hero, "stats_view_history", "Verlauf", SWITCH_W, nil, "stats_view_history_tt")
    historyBtn:SetPoint("TOPRIGHT", hero, "TOPRIGHT", self.SWITCH_X, -14)
    historyBtn:SetScript("OnClick", function() Stats:SetView("history") end)
    local overviewBtn = Kit.Button(hero, "stats_view_overview", "Übersicht", SWITCH_W, nil, "stats_view_overview_tt")
    overviewBtn:SetPoint("RIGHT", historyBtn, "LEFT", -4, 0)
    overviewBtn:SetScript("OnClick", function() Stats:SetView("overview") end)
    self._viewOverviewBtn, self._viewHistoryBtn = overviewBtn, historyBtn
    self._tourBoxes = self._tourBoxes or {}
    self._tourBoxes[5] = historyBtn

    local view = CreateFrame("Frame", nil, p)
    self:_PlaceView(view)
    self._historyView = view
    local box, content = UI.CreateBox(view, L("hubsettings_history_section") or "Verlauf", 0, 0, self.VIEW_W, grid:GetHeight())
    UI.CenterBoxTitle(box)
    self:_ThemedBorder(box)
    self:_BuildHistoryContent(content)
    self:_BindPad("history", view, { focus = { back = function() Stats:SetView("overview") end } })

    self:SetView("overview")
    p:HookScript("OnHide", function() Stats:SetView("overview") end)

    -- Neue Einträge erscheinen sofort; HistoryLog hört seit dem Login mit und schreibt vorher.
    local function Refresh()
        if view:IsVisible() then Stats:_RefreshHistory() end
    end
    for _, event in ipairs({ "ACHIEVEMENT_UNLOCKED", "GOLD_UPDATED", "CHALLENGE_COMPLETE" }) do
        ArcadiaNexus.Engine:On(event, Refresh)
    end
end

-- ============================================================
-- INHALT
-- ============================================================

function Stats:_BuildHistoryContent(content)
    self._historyFilter = "all"
    self._historyPage = 1

    -- Zeile 1: Filter, automatisch löschen
    local filterLbl = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    filterLbl:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -6)
    filterLbl:SetText(L("hubsettings_history_filter") or "Anzeigen")
    local filterOpts = {
        { key = "all",    label = L("hubsettings_history_filter_all") or "Alle" },
        { key = "ach",    label = L("hubsettings_history_kind_ach") or "Erfolg" },
        { key = "gold",   label = L("hubsettings_history_kind_gold") or "Gold" },
        { key = "daily",  label = L("hubsettings_history_kind_daily") or "Daily" },
        { key = "weekly", label = L("hubsettings_history_kind_weekly") or "Weekly" },
    }
    local filterDD = Kit.Dropdown(content, 130, filterOpts,
        function() return Stats._historyFilter end,
        function(key)
            Stats._historyFilter = key
            Stats._historyPage = 1
            Stats:_RefreshHistory()
        end,
        "hubsettings_history_filter", "hubsettings_history_filter_tt")
    filterDD:ClearAllPoints()
    filterDD:SetPoint("LEFT", filterLbl, "RIGHT", 8, 0)
    self._historyFilterDD = filterDD

    local pruneLbl = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pruneLbl:SetPoint("LEFT", filterDD, "RIGHT", 18, 0)
    pruneLbl:SetText(L("hubsettings_history_prune") or "Automatisch löschen")
    local pruneOpts = { { key = 0, label = L("hubsettings_history_prune_never") or "Nie" } }
    for _, d in ipairs(Store().PRUNE_DAYS) do
        pruneOpts[#pruneOpts + 1] = { key = d,
            label = string.format(L("hubsettings_history_prune_days") or "nach %d Tagen", d) }
    end
    local pruneDD = Kit.Dropdown(content, 130, pruneOpts,
        function() return Store().GetAutoPrune() or 0 end,
        function(key) Store().SetAutoPrune(key ~= 0 and key or nil) end,
        "hubsettings_history_prune", "hubsettings_history_prune_tt")
    pruneDD:ClearAllPoints()
    pruneDD:SetPoint("LEFT", pruneLbl, "RIGHT", 8, 0)
    self._historyPruneDD = pruneDD

    -- Zeile 2: Seiten, löschen
    local prevBtn = Kit.Tooltip(UI.CreatePanelButton(content, "<", 32), "hubsettings_history_prev", "hubsettings_history_prev_tt", PAGE_SIZE)
    prevBtn:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -36)
    prevBtn:SetScript("OnClick", function() Stats:_SetHistoryPage(Stats._historyPage - 1) end)
    local pageFS = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pageFS:SetPoint("LEFT", prevBtn, "RIGHT", 8, 0)
    pageFS:SetWidth(110)
    local nextBtn = Kit.Tooltip(UI.CreatePanelButton(content, ">", 32), "hubsettings_history_next", "hubsettings_history_next_tt", PAGE_SIZE)
    nextBtn:SetPoint("LEFT", pageFS, "RIGHT", 8, 0)
    nextBtn:SetScript("OnClick", function() Stats:_SetHistoryPage(Stats._historyPage + 1) end)
    self._historyPrev, self._historyNext, self._historyPageFS = prevBtn, nextBtn, pageFS

    local clearBtn = Kit.Button(content, "hubsettings_history_clear", "Verlauf löschen", 150, nil, "hubsettings_history_clear_tt")
    clearBtn:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -36)
    clearBtn:SetScript("OnClick", function()
        Stats._clearAsked = true
        HubSettings:_ShowConfirm(
            L("hubsettings_history_clear_title") or "Verlauf löschen?",
            L("hubsettings_history_clear_body") or "Alle Einträge des Verlaufs werden gelöscht. Erfolge und Gold bleiben erhalten.",
            function()
                Store().Clear()
                Stats._historyPage = 1
                Stats:_RefreshHistory()
            end)
    end)
    self._historyClear = clearBtn

    -- Spaltenköpfe
    local function Header(text, x, w)
        local fs = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", content, "TOPLEFT", x, -70)
        if w then fs:SetWidth(w) else fs:SetPoint("RIGHT", content, "RIGHT", -70, 0) end
        fs:SetJustifyH("LEFT")
        fs:SetText("|cffffd700" .. text .. "|r")
    end
    Header(L("hubsettings_history_col_time") or "Zeit", 0, 110)
    Header(L("hubsettings_history_col_kind") or "Art", 116, 60)
    Header(L("hubsettings_history_col_text") or "Eintrag", 182)
    local valHdr = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    valHdr:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -70)
    valHdr:SetWidth(70)
    valHdr:SetJustifyH("RIGHT")
    valHdr:SetText("|cffffd700" .. (L("hubsettings_history_col_value") or "Wert") .. "|r")

    -- Feste Zeilen
    self._historyRows = {}
    for i = 1, PAGE_SIZE do
        local y = -(HEAD_H + (i - 1) * ROW_H)
        local row = {}
        row.time = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.time:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
        row.time:SetWidth(110); row.time:SetJustifyH("LEFT")
        row.kind = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.kind:SetPoint("TOPLEFT", content, "TOPLEFT", 116, y)
        row.kind:SetWidth(60); row.kind:SetJustifyH("LEFT")
        row.text = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.text:SetPoint("TOPLEFT", content, "TOPLEFT", 182, y)
        row.text:SetPoint("RIGHT", content, "RIGHT", -76, 0)
        row.text:SetJustifyH("LEFT"); row.text:SetWordWrap(false)
        row.value = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.value:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
        row.value:SetWidth(70); row.value:SetJustifyH("RIGHT")
        self._historyRows[i] = row
    end
end

function Stats:_SetHistoryPage(page)
    self._historyPage = page
    self:_RefreshHistory()
end

--- Füllt die festen Zeilen für die aktuelle Seite.
function Stats:_RefreshHistory()
    local rows = self._historyRows
    if not rows then return end
    local f = self._historyFilter
    local list = Store().List(f ~= "all" and f or nil)
    local pages = math.max(1, math.ceil(#list / PAGE_SIZE))
    local page = math.max(1, math.min(self._historyPage or 1, pages))
    self._historyPage = page
    local first = (page - 1) * PAGE_SIZE
    for i, row in ipairs(rows) do
        local e = list[first + i]
        if e then
            local kindLabel, text, value = self:_HistoryText(e)
            local c = KIND_COLOR[e.k] or { 1, 1, 1 }
            row.time:SetText(FormatTime(e.t))
            row.kind:SetText(kindLabel)
            row.kind:SetTextColor(c[1], c[2], c[3])
            row.text:SetText(text)
            row.value:SetText(value)
        else
            row.time:SetText(""); row.kind:SetText(""); row.value:SetText("")
            row.text:SetText(i == 1 and first == 0 and ("|cff888888" .. (L("hubsettings_history_empty") or "Noch keine Einträge.") .. "|r") or "")
        end
    end
    self._historyPageFS:SetText(string.format(L("hubsettings_history_page") or "Seite %d / %d", page, pages))
    if page > 1 then self._historyPrev:Enable() else self._historyPrev:Disable() end
    if page < pages then self._historyNext:Enable() else self._historyNext:Disable() end
    if #Store().List() > 0 then self._historyClear:Enable() else self._historyClear:Disable() end
    if self._historyFilterDD.RefreshDisplay then self._historyFilterDD.RefreshDisplay() end
    if self._historyPruneDD.RefreshDisplay then self._historyPruneDD.RefreshDisplay() end
end

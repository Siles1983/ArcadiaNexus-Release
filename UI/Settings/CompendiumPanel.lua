-- Wiederverwendbare Such- und Artikelseite für die Hub-Einstellungen.
local ArcadiaNexus = _G.ArcadiaNexus
local A = _G.ArcadiaNexus
local UI = A.UI
local C = A.Compendium

local function L(key)
    return A.LocaleText("UI", key) or key
end

local ARTICLE_TOP = 88   -- Abstand der Artikelansicht vom oberen Rand

--- Seite gewechselt: Layout neu, Anzeige beginnt oben.
local function RefreshHost()
    local HS = A.HubSettings
    if HS and HS._activeTab == "HELP" and HS._RefreshSettingsLayout then
        HS:_RefreshSettingsLayout()
        if HS.ScrollToTop then HS:ScrollToTop() end
    end
end

--- Artikelansicht genau so hoch wie ihr Inhalt. WoW zählt Unterrahmen zum scrollbaren Bereich: Ein zu hoher
--- Rahmen ließe sich wegscrollen, bis die Seite leer ist.
local function FitArticleView(parent)
    parent._articleView:SetHeight(math.max(1, parent._article and parent._contentHeight - ARTICLE_TOP or 1))
end

local function ShowArticle(parent, article)
    parent._article = article
    parent._list:Hide()
    parent._articleView:Show()
    parent._articleTitle:SetText(article.title)
    if article.kind == "changelog" then
        -- PLAN_SPIELEBIBLIOTHEK Schritt 2: aufklappbare Versionen statt Fließtext (CompendiumChangelog.lua).
        parent._articleBody:SetText("")
        parent._articleBody:Hide()
        C.ShowChangelog(parent, parent._articleTitle)
        parent._contentHeight = 300
    else
        C.HideChangelog(parent)
        parent._articleBody:Show()
        parent._articleBody:SetText(article.body)
        parent._contentHeight = math.max(300, parent._articleBody:GetStringHeight() + 180)
    end
    FitArticleView(parent)
    RefreshHost()
end

local function ShowResults(parent)
    parent._article = nil
    parent._articleView:Hide()
    parent._list:Show()
    local results = C.Search(parent._search:GetText())
    for i, row in ipairs(parent._rows) do
        local article = results[i]
        if article then
            row._article = article
            row._title:SetText(article.title)
            row._summary:SetText(article.summary)
            row:Show()
        else
            row._article = nil
            row:Hide()
        end
    end
    parent._empty:SetShown(#results == 0)
    parent._restart:ClearAllPoints()
    parent._restart:SetPoint("TOPLEFT", parent._list, "TOPLEFT", 0, -(#results * 64 + 10))
    parent._list:SetHeight(#results * 64 + 40)
    parent._contentHeight = math.max(270, 102 + #results * 64 + 55)
    FitArticleView(parent)
    RefreshHost()
end

function C.BuildPanel(parent)
    if parent._compendiumBuilt then return end
    parent._compendiumBuilt = true
    parent._contentHeight = 500
    A.SettingsKit.Panel(parent):SetAllPoints(parent)

    local title = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -10)
    title:SetText(L("compendium_title"))

    local search = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    search:SetSize(300, 24)
    search:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -47)
    search:SetAutoFocus(false)
    search:SetMaxLetters(80)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    parent._search = search

    local hint = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetPoint("LEFT", search, "RIGHT", 12, 0)
    hint:SetText(L("compendium_search_hint"))
    hint:SetTextColor(0.75, 0.70, 0.55)
    parent._hint = hint

    local list = CreateFrame("Frame", nil, parent)
    list:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -83)
    list:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -10, -83)
    local pageCount = #C.GetPages()
    list:SetHeight(pageCount * 64 + 40)
    parent._list = list
    parent._rows = {}

    for i = 1, pageCount do
        local row = CreateFrame("Button", nil, list, "BackdropTemplate")
        row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(i - 1) * 64)
        row:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -(i - 1) * 64)
        row:SetHeight(58)
        row:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10, insets = {left=2, right=2, top=2, bottom=2}})
        row:SetBackdropColor(0.10, 0.08, 0.04, 0.85)
        row:SetBackdropBorderColor(0.45, 0.37, 0.18, 0.9)
        local rowTitle = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        rowTitle:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -8)
        rowTitle:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -8)
        rowTitle:SetJustifyH("LEFT")
        local summary = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        summary:SetPoint("TOPLEFT", rowTitle, "BOTTOMLEFT", 0, -3)
        summary:SetPoint("TOPRIGHT", rowTitle, "BOTTOMRIGHT", 0, -3)
        summary:SetJustifyH("LEFT")
        summary:SetTextColor(0.75, 0.70, 0.55)
        row._title, row._summary = rowTitle, summary
        row:SetScript("OnClick", function(self) if self._article then ShowArticle(parent, self._article) end end)
        parent._rows[i] = row
    end

    local empty = list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    empty:SetPoint("TOPLEFT", list, "TOPLEFT", 8, -8)
    empty:SetText(L("compendium_empty"))
    parent._empty = empty

    local restart = UI.CreatePanelButton(list, L("compendium_restart_tour"))
    restart:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(pageCount * 64 + 10))
    restart:SetScript("OnClick", function()
        if A.GuideTour then A.GuideTour:Restart() end
    end)
    parent._restart = restart

    local articleView = CreateFrame("Frame", nil, parent)
    articleView:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -ARTICLE_TOP)
    articleView:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -10, -ARTICLE_TOP)
    articleView:SetHeight(1)   -- Höhe folgt dem Inhalt (FitArticleView)
    articleView:Hide()
    parent._articleView = articleView

    local back = UI.CreatePanelButton(articleView, L("compendium_back"))
    back:SetPoint("TOPLEFT", articleView, "TOPLEFT", 0, 0)
    back:SetScript("OnClick", function() ShowResults(parent) end)

    local articleTitle = articleView:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    articleTitle:SetPoint("TOPLEFT", articleView, "TOPLEFT", 0, -40)
    articleTitle:SetPoint("TOPRIGHT", articleView, "TOPRIGHT", 0, -40)
    articleTitle:SetJustifyH("LEFT")
    parent._articleTitle = articleTitle

    local articleBody = articleView:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    articleBody:SetPoint("TOPLEFT", articleTitle, "BOTTOMLEFT", 0, -14)
    articleBody:SetPoint("RIGHT", articleView, "RIGHT", -4, 0)
    articleBody:SetJustifyH("LEFT")
    articleBody:SetJustifyV("TOP")
    articleBody:SetWordWrap(true)
    articleBody:SetTextColor(0.90, 0.84, 0.70)
    parent._articleBody = articleBody

    search:SetScript("OnTextChanged", function() ShowResults(parent) end)
    ShowResults(parent)
end

function C.RefreshLayout(parent, width)
    if not parent or not parent._compendiumBuilt then return end
    parent._search:SetWidth(math.min(300, math.max(170, width - 240)))
    parent._hint:SetShown(width >= 440)
    if parent._article and parent._article.kind == "changelog" then
        -- Artikelkopf + 40 (Titel) + 14 (Abstand) + Versionen + Rand unten
        parent._contentHeight = math.max(300, ARTICLE_TOP + 40 + 14 + C.LayoutChangelog(parent, width) + 20)
    elseif parent._article then
        parent._contentHeight = math.max(300, parent._articleBody:GetStringHeight() + 180)
    end
    FitArticleView(parent)
end

function C.Open(id)
    local HS = A.HubSettings
    if not HS then return end
    if ArcadiaNexus.UI.Tabs then ArcadiaNexus.UI.Tabs.SetActive("SETTINGS") end
    HS:SetActiveTab("HELP")
    local panel = HS._tabFrames and HS._tabFrames.HELP
    if not panel then return end
    if not id then ShowResults(panel); return end
    for _, page in ipairs(C.GetPages()) do
        if page.id == id then ShowArticle(panel, page); return end
    end
end

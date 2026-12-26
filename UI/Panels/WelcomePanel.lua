--[[
    ArcadiaNexus
    UI/WelcomePanel.lua

    Willkommens-Panel: Wird angezeigt wenn kein Spiel aktiv ist.
    Enthält: Logo und Spiel des Tages als Karte mit dem Spiel-Logo, darunter Name, Kategorie und Knopf „Spielen“
    (PLAN_BIBLIOTHEK_UMSCHALTER Schritt 3, E-UM6; Daten aus UI.GetGameOfDayInfo). Karte und Knopf starten das Spiel.
    „Neue Spiele“ und Changelog stehen seit PLAN_SPIELEBIBLIOTHEK Schritt 3 im Fenster „Was gibt's Neues?“
    (UI/Panels/WhatsNewWindow.lua) und im Kompendium.
    Spieleansicht „Raster“ (Schritt 5): Show zeigt statt der Box das Raster (UI/Panels/LibraryGrid.lua), Hide versteckt
    beides. So bleiben alle Wege, die heute die Startseite zeigen oder verstecken, unverändert.

    Exportiert:
        ArcadiaNexus.UI.WelcomePanel.Build(parent)
        ArcadiaNexus.UI.WelcomePanel.Show()
        ArcadiaNexus.UI.WelcomePanel.Hide()
        ArcadiaNexus.UI.WelcomePanel.RefreshView()   (Ansicht gewechselt: Box ↔ Raster, ohne Spiele zu stoppen)
        ArcadiaNexus.UI.WelcomePanel.IsActive()      (Startseite bzw. Raster ist gerade dran)

    Abhängigkeiten:
        UI/Panels/WelcomePanel_Logo.lua (UI.WelcomeLogo)
        Core/ChallengeManager  (ChallengeManager:GetGameOfDay)
        UI/Language.lua        (ArcadiaNexus.GetLocaleTable "UI")
]]

local ArcadiaNexus = _G.ArcadiaNexus

local _L = nil
local function L(key)
    if not _L then _L = ArcadiaNexus.GetLocaleTable("UI") end
    return _L[key] or key
end

-- ============================================================
-- MODULE
-- ============================================================
local WP = {}
ArcadiaNexus.UI.WelcomePanel = WP

WP._frame   = nil
WP._gotdBtn = nil

-- ============================================================
-- BUILD
-- ============================================================
function WP:Build(parent)
    if self._frame then return end

    local gamesW = ArcadiaNexus.Layout.GetGamesPanelSize()
    local boxW  = math.max(472, math.min(600, gamesW - 40))

    -- Wrapper: zentriert im content-Panel; Höhe folgt dem Inhalt (unten gesetzt)
    local wrapper = CreateFrame("Frame", "ArcadiaNexus_WelcomePanel", parent)
    wrapper:SetPoint("CENTER", parent, "CENTER", 0, 0)
    wrapper:Hide()
    self._frame = wrapper
    ArcadiaNexus.UI.CreateHubBackground(wrapper, parent)

    -- Box (BackdropTemplate) – füllt den Wrapper
    local box = CreateFrame("Frame", nil, wrapper, "BackdropTemplate")
    box:SetAllPoints(wrapper)
    box:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    box:SetBackdropColor(0.05, 0.05, 0.08, 0.85)
    box:SetBackdropBorderColor(0.90, 0.75, 0.30, 1)

    -- ── LOGO ────────────────────────────────────────────────
    local logoH = ArcadiaNexus.UI.WelcomeLogo:Build(box)

    -- Divider unter Logo
    local logoDivider = box:CreateTexture(nil, "ARTWORK", nil, 1)
    logoDivider:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Divider")
    logoDivider:SetPoint("TOPLEFT",  box, "TOPLEFT",   4, -(logoH + 10))
    logoDivider:SetPoint("TOPRIGHT", box, "TOPRIGHT", -4, -(logoH + 10))
    logoDivider:SetHeight(8)
    logoDivider:SetHorizTile(true)

    -- ── SPIEL DES TAGES ─────────────────────────────────────
    local GOTD_TOP = logoH + 25   -- 25px Abstand unter Logo

    local gotdHeader = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    gotdHeader:SetPoint("TOP", box, "TOP", 0, -GOTD_TOP)
    gotdHeader:SetWidth(boxW - 32)
    gotdHeader:SetJustifyH("CENTER")
    gotdHeader:SetText("|cffffd700" .. L("welcome_gotd_header") .. "|r")

    -- Karte mit dem Spiel-Logo (PLAN_BIBLIOTHEK_UMSCHALTER Schritt 3, E-UM6): ganze Karte anklickbar,
    -- ohne Logo der Name groß auf dunklem Grund wie bei den Rasterkacheln.
    local cardTop = GOTD_TOP + 22
    local card = CreateFrame("Button", "ArcadiaNexus_WelcomeGotdCard", box, "BackdropTemplate")
    card:SetSize(WP.CARD, WP.CARD)
    card:SetPoint("TOP", box, "TOP", 0, -cardTop)
    card:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    card:SetBackdropColor(0.05, 0.05, 0.08, 0.85)
    card:SetBackdropBorderColor(0.55, 0.45, 0.20, 0.9)
    ArcadiaNexus.UI.CreateGoldHover(card, 3, 3, 3, 3)
    card:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(1.00, 0.82, 0.00, 1) end)
    card:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.55, 0.45, 0.20, 0.9) end)
    local logo = card:CreateTexture(nil, "ARTWORK")
    logo:SetSize(WP.CARD - 12, WP.CARD - 12)
    logo:SetPoint("CENTER", card, "CENTER", 0, 0)
    card._logo = logo
    local big = card:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    big:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -10)
    big:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -10, 10)
    big:SetJustifyH("CENTER")
    big:SetJustifyV("MIDDLE")
    big:SetWordWrap(true)
    card._bigName = big
    card:SetScript("OnClick", function() WP:_StartGotd() end)

    local nameTop = cardTop + WP.CARD + 8
    local nameFS = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    nameFS:SetPoint("TOP", box, "TOP", 0, -nameTop)
    nameFS:SetWidth(boxW - 32)
    nameFS:SetJustifyH("CENTER")
    nameFS:SetWordWrap(false)
    local catFS = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    catFS:SetPoint("TOP", nameFS, "BOTTOM", 0, -3)
    catFS:SetWidth(boxW - 32)
    catFS:SetJustifyH("CENTER")

    local btnTop = nameTop + 20 + 3 + 14 + 10
    local gotdBtn = ArcadiaNexus.UI.CreateArcadiaButton(box, L("welcome_gotd_play"))
    gotdBtn:SetPoint("TOP", box, "TOP", 0, -btnTop)
    gotdBtn._gameId = nil
    gotdBtn:SetScript("OnClick", function() WP:_StartGotd() end)

    -- Höhe: Logo, Kopf, Karte, Name, Kategorie, Knopf und Rand unten
    local btnH = (gotdBtn.GetHeight and gotdBtn:GetHeight()) or 30
    if not btnH or btnH < 1 then btnH = 30 end
    wrapper:SetSize(boxW, btnTop + btnH + 24)

    self._gotdBtn  = gotdBtn
    self._gotdCard = card
    self._gotdName = nameFS
    self._gotdCat  = catFS
    self._box      = box
end

WP.CARD = 152   -- Kantenlänge der Karte (Logo 140 px)

--- Spiel des Tages starten (Karte und Knopf „Spielen“).
function WP:_StartGotd()
    local id = self._gotdBtn and self._gotdBtn._gameId
    if not id then return end
    local fn = ArcadiaNexus.UI._ActivateGameFn
    if fn then self:Hide(); fn(id) end
end

--- Karte, Name, Kategorie und Knopf aus UI.GetGameOfDayInfo() füllen.
function WP:_RefreshGotd()
    local btn, card = self._gotdBtn, self._gotdCard
    if not (btn and card) then return end
    local info = ArcadiaNexus.UI.GetGameOfDayInfo and ArcadiaNexus.UI.GetGameOfDayInfo()
    btn._gameId = info and info.id or nil
    if not info then
        card._logo:Hide()
        card._bigName:SetText("–")
        card._bigName:Show()
        card:Disable()
        self._gotdName:SetText("–")
        self._gotdCat:SetText("")
        btn:Disable()
        return
    end
    if info.logo then
        card._logo:SetTexture(info.logo)
        card._logo:Show()
        card._bigName:Hide()
    else
        card._logo:Hide()
        card._bigName:SetText(info.label)
        card._bigName:Show()
    end
    card:Enable()
    self._gotdName:SetText(info.label)
    self._gotdCat:SetText(info.category or "")
    btn:Enable()
end

-- ============================================================
-- SHOW / HIDE
-- ============================================================
function WP:Show()
    if not self._frame then return end

    -- Alle Spiel-Container verstecken (kein Spiel aktiv)
    if ArcadiaNexus.GameRegistry then
        ArcadiaNexus.GameRegistry.HideAllContainers()
    end
    ArcadiaNexus.UI.Tabs.StopAllGames()

    -- Content-Label verstecken solange WelcomePanel aktiv
    local F = ArcadiaNexus.UI.GetF and ArcadiaNexus.UI.GetF()
    if F and F.contentLabelFS then F.contentLabelFS:Hide() end

    -- GOTD aktualisieren
    self:_RefreshGotd()

    self._active = true
    self:_ShowView()
    -- Raster: ohne offenes Spiel kein Knopf „Bibliothek“ (PLAN_SPIELEBIBLIOTHEK Schritt 4)
    if ArcadiaNexus.UI.RefreshLibraryBack then ArcadiaNexus.UI.RefreshLibraryBack() end
end

-- Box oder Raster je nach Spieleansicht (PLAN_SPIELEBIBLIOTHEK Schritt 5)
function WP:_ShowView()
    local UI = ArcadiaNexus.UI
    local LG = UI.LibraryGrid
    local grid = LG and UI.GetLibraryView and UI.GetLibraryView() == "grid"
    if grid then
        self._frame:Hide()
        LG.Show()
    else
        if LG then LG.Hide() end
        self._frame:Show()
    end
end

--- Nach einem Wechsel der Spieleansicht: nur tauschen, wenn die Startseite gerade dran ist (kein StopAllGames).
function WP:RefreshView()
    if self._frame and self._active then self:_ShowView() end
end

function WP:IsActive()
    return self._active == true
end

function WP:Hide()
    if not self._frame then return end
    self._active = false
    self._frame:Hide()
    local LG = ArcadiaNexus.UI.LibraryGrid
    if LG then LG.Hide() end
    -- Content-Label wieder zeigen
    local F = ArcadiaNexus.UI.GetF and ArcadiaNexus.UI.GetF()
    if F and F.contentLabelFS then F.contentLabelFS:Show() end
    if ArcadiaNexus.UI.RefreshLibraryBack then ArcadiaNexus.UI.RefreshLibraryBack() end
end

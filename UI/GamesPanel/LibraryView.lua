local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus
    UI/GamesPanel/LibraryView.lua

    Rasteransicht im Reiter „Spiele“ (docs/rebuild/PLAN_SPIELEBIBLIOTHEK.md, Schritt 4):
        - Ankerart des Inhaltsbereichs: Liste = "sidebar", Raster = "center" (800 px mittig, E-SB2)
        - Knopf „« Bibliothek“ oben links im 42-px-Streifen des Inhaltsbereichs (E-SB9): nur im Raster, nur im Reiter
          „Spiele“ und nur bei offenem Spiel. Weg über Navigation.Request (Rückfrage beim Verlassen wie bei Reiter-
          und Spielwechsel), danach die Bibliothek (bis Schritt 5 die Startseite).
    Im Fokusmodus sperrt und dimmt FocusMode den Knopf wie die Leiste (B-14: alles außerhalb des Spielpfads).

    Exportiert:
        ArcadiaNexus.UI.GetGamesContentMode() → "sidebar" | "center"
        ArcadiaNexus.UI.ShowLibrary()          (Rückweg zur Bibliothek, mit Rückfrage bei laufender Partie)
        ArcadiaNexus.UI.RefreshLibraryBack()   (Knopf zeigen/verstecken; baut ihn beim ersten Bedarf)
        ArcadiaNexus.UI.LibraryBackShouldShow() → bool
]]

local A = ArcadiaNexus
local UI = A.UI

local function L(key)
    return A.LocaleText("UI", key)
end

function UI.GetGamesContentMode()
    return UI.GetLibraryView and UI.GetLibraryView() == "grid" and "center" or "sidebar"
end

function UI.LibraryBackShouldShow()
    if not (UI.GetLibraryView and UI.GetLibraryView() == "grid") then return false end
    if not (UI.Tabs and UI.Tabs.GetActive and UI.Tabs.GetActive() == "GAMES") then return false end
    return UI.TabState ~= nil and UI.TabState.activeCategory ~= nil
end

local function Present()
    UI.TabState.activeCategory = nil
    local F = UI.GetF and UI.GetF()
    if F and F.catBtns then
        for _, b in ipairs(F.catBtns) do if b.Refresh then b.Refresh() end end
    end
    local GR = A.GameRegistry
    if GR and GR.HideAllContainers then GR.HideAllContainers() end
    if UI.WelcomePanel then UI.WelcomePanel:Show() end
    if UI.Tabs and UI.Tabs.RefreshPanelVisibility then UI.Tabs.RefreshPanelVisibility() end
    UI.RefreshLibraryBack()
end

--- Zur Bibliothek. Läuft eine Partie, fragt Navigation.Request wie beim Reiter- oder Spielwechsel nach.
function UI.ShowLibrary()
    local Nav = UI.Navigation
    if Nav and not Nav._pass and Nav.Request({
        kind = "library",
        target = "LIBRARY",
        purpose = "leave",
        run = function()
            Nav._pass = true
            UI.ShowLibrary()
            Nav._pass = false
        end,
    }) then
        return
    end
    Present()
end

local function Build(content)
    local btn = UI.CreatePanelButton(content, L("library_back") or "« Library", nil, nil, nil, "ArcadiaNexus_LibraryBack")
    btn:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -6)
    btn:SetFrameLevel((content:GetFrameLevel() or 1) + 90) -- über dem Goldrahmen (ContentChrome +80)
    btn:SetScript("OnClick", function() UI.ShowLibrary() end)
    btn:SetScript("OnEnter", function(self)
        if UI.ShowFrameTooltip then UI.ShowFrameTooltip(self, L("library_back") or "", L("library_back_tt") or "") end
    end)
    btn:SetScript("OnLeave", function() if UI.HideFrameTooltip then UI.HideFrameTooltip() end end)
    btn:Hide()
    return btn
end

function UI.RefreshLibraryBack()
    local show = UI.LibraryBackShouldShow()
    local btn = UI._libraryBack
    if not btn then
        if not show then return end
        local F = UI.GetF and UI.GetF()
        if not (F and F.content) then return end
        btn = Build(F.content)
        UI._libraryBack = btn
    end
    if show then btn:Show() else btn:Hide() end
end

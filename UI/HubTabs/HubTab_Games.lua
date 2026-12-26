--[[
    UI/HubTabs/HubTab_Games.lua
    Registriert den GAMES Bottom-Tab.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local function L(key)
    local tbl = ArcadiaNexus.GetLocaleTable("UI")
    return tbl and tbl[key]
end

ArcadiaNexus.RegisterHubTab({
    id             = "GAMES",
    labelKey       = "tab_games",
    order          = 10,
    hasSidebar     = true,
    contentKey     = "games",
    sidebarKey     = "catPanel",
    alwaysActivate = true,

    -- PLAN_SPIELEBIBLIOTHEK Schritt 4: Liste = neben der Leiste, Raster = 800 px mittig ohne Leiste.
    contentMode = function()
        local fn = ArcadiaNexus.UI.GetGamesContentMode
        return fn and fn() or "sidebar"
    end,

    refreshVisibility = function(active, F)
        local UI = ArcadiaNexus.UI
        if F.games then
            if active then F.games:Show() else F.games:Hide() end
        end
        if F.catPanel then
            local grid = UI.GetLibraryView and UI.GetLibraryView() == "grid"
            if active and not grid then F.catPanel:Show() else F.catPanel:Hide() end
        end
        if UI.RefreshLibraryBack then UI.RefreshLibraryBack() end
    end,

    getContentLabel = function(state)
        local gameCatID = state.activeCategory
        local GR = ArcadiaNexus.GameRegistry
        local gameLabel = GR and GR.GetLabel(gameCatID) or gameCatID
        return gameLabel or L("label_games")
    end,

    onSelect = function(tab, prevTab, gameId)
        local UI = ArcadiaNexus.UI
        -- gameId: gewünschtes Spiel (Spiel des Tages, Profil), kommt mit der Rückfrage durch Tabs.SetActive.
        if gameId then
            local fn = UI._ActivateGameFn
            if fn then
                ArcadiaNexus.SafeCall("HubTab Games", fn, gameId)
            end
            return
        end
        local LC = ArcadiaNexus.Lifecycle
        local activeId = LC and LC.GetActiveGame and LC:GetActiveGame()
        if activeId and prevTab and prevTab.id == "GAMES" then
            return
        end
        local GR = ArcadiaNexus.GameRegistry
        local cat = ArcadiaNexus.UI.TabState.activeCategory
        local eng = cat and GR and GR.GetEngine and GR.GetEngine(cat)
        if eng and eng.state and eng.state ~= "IDLE" and eng.mode == "hotseat" then
            local wp = UI and UI.WelcomePanel
            if wp then wp:Hide() end
            if GR.HideAllContainers then GR.HideAllContainers() end
            if GR.ShowContainer then GR.ShowContainer(cat) end
            return
        end
        ArcadiaNexus.UI.TabState.activeCategory = nil
        -- Markierung des zuletzt offenen Spiels in der Leiste lösen (Audit 1.3.0, N-023), wie LibraryView.
        local F = UI.GetF and UI.GetF()
        for _, b in ipairs(F and F.catBtns or {}) do if b.Refresh then b.Refresh() end end
        C_Timer.After(0, function()
            local wp = ArcadiaNexus.UI.WelcomePanel
            if wp then wp:Show() end
        end)
    end,

    onDeselect = function(tab, nextTab)
        if nextTab and nextTab.id ~= "GAMES" and nextTab.id ~= "MATCH" then
            if ArcadiaNexus.UI.Tabs.LeaveActiveGame() == false then return false end
        end
        local wp = ArcadiaNexus.UI.WelcomePanel
        if wp then wp:Hide() end
    end,
})

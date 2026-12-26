--[[
    ArcadiaNexus – GamesPanel: Spiele-Kategorie-Panel
    UI/GamesPanel/GamesPanel_Games.lua

    Enthält:
        - BuildCategoryPanel (Sidebar für den Spiele-Tab)
        - Chromie's Gambit Shuffle-Button

    Abhängigkeiten:
        UI/GamesPanel/GamesPanel_Core.lua → ArcadiaNexus.UI.BuildSidebarPanel,
                                            ArcadiaNexus.UI.GetGamesPanelFrameRefs
]]

local ArcadiaNexus = _G.ArcadiaNexus
--- Aussehen des Knopfs „Chromie's Gambit“ (Leiste und Raster): Rahmen, Symbol, Text, Hover.
function ArcadiaNexus.UI.DecorateGambitButton(btn)
    btn:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    btn:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
    btn:SetBackdropBorderColor(0.90, 0.75, 0.30, 1)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("LEFT", btn, "LEFT", 6, 0)
    icon:SetTexture("Interface/AddOns/ArcadiaNexus/UI/Assets/chromies_gambit")

    local lbl = btn:CreateFontString(nil, "OVERLAY")
    lbl:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
    lbl:SetPoint("LEFT",  icon, "RIGHT", 5, 0)
    lbl:SetPoint("RIGHT", btn,  "RIGHT", -6, 0)
    lbl:SetJustifyH("LEFT")
    lbl:SetTextColor(1, 0.82, 0)
    lbl:SetShadowOffset(1, -1)
    lbl:SetShadowColor(0, 0, 0, 1)
    lbl:SetText("Chromie's Gambit")

    ArcadiaNexus.UI.CreateGoldHover(btn, 2, 2, 2, 2)
    return btn
end

local function BuildCategoryPanel(parent)
    local F = ArcadiaNexus.UI.GetGamesPanelFrameRefs()

    local function ActivateGame(catID)
        local LC = ArcadiaNexus.Lifecycle
        local activeId = LC and LC.GetActiveGame and LC:GetActiveGame()
        if activeId and catID == activeId then
            ArcadiaNexus.UI.TabState.activeCategory = catID
            if F.catBtns then
                for _, b in ipairs(F.catBtns) do b.Refresh() end
            end
            local GR = ArcadiaNexus.GameRegistry
            if GR and GR.ShowContainer then GR.ShowContainer(catID) end
            local rnd = GR and GR.GetRenderer and GR.GetRenderer(catID)
            if rnd and rnd.Render then ArcadiaNexus.SafeCall("GamesPanel Render", rnd.Render, rnd) end
            if ArcadiaNexus.UI.WelcomePanel then ArcadiaNexus.UI.WelcomePanel:Hide() end
            return
        end
        -- Dev-Spiele nur im DevMode (PLAN_AUDIT_2026-11-22, A-04). FILTER_REGISTRY prüft nur die DevMode-Regel:
        -- vom Nutzer ausgeblendete Spiele lassen sich weiter öffnen (z. B. als Spiel des Tages).
        local GRV = ArcadiaNexus.GameRegistry
        local target = GRV and GRV.GetById and GRV.GetById(catID)
        if target and not GRV.IsVisible(target, GRV.FILTER_REGISTRY) then
            local L = ArcadiaNexus.GetLocaleTable("UI")
            print("|cffffaa00[Arcadia]|r " .. tostring(L.nav_dev_only))
            return
        end
        local Nav = ArcadiaNexus.UI and ArcadiaNexus.UI.Navigation
        if Nav and not Nav._pass and Nav.Request({
            kind = "game",
            target = catID,
            purpose = "leave",
            run = function()
                Nav._pass = true
                ActivateGame(catID)
                Nav._pass = false
            end,
        }) then
            return
        end
        local gameShown = false
        local previousCategory = ArcadiaNexus.UI.TabState.activeCategory
        ArcadiaNexus.UI.TabState.activeCategory = catID
        if F.catBtns then
            for _, b in ipairs(F.catBtns) do b.Refresh() end
        end
        ArcadiaNexus.UI.Tabs.RefreshPanelVisibility()
        if ArcadiaNexus and ArcadiaNexus.GameRegistry then
            local GR = ArcadiaNexus.GameRegistry
            local eng = GR.GetEngine(catID)
            local engRunning = eng and eng.state and eng.state ~= "IDLE"
            GR.HideAllContainers()
            if not engRunning and ArcadiaNexus.UI.Tabs.StopAllGames() == false then
                local LC = ArcadiaNexus.Lifecycle
                local blocked = LC and LC:GetActiveGame() or previousCategory
                ArcadiaNexus.UI.TabState.activeCategory = blocked
                if F.catBtns then
                    for _, b in ipairs(F.catBtns) do b.Refresh() end
                end
                if blocked and GR.ShowContainer then GR.ShowContainer(blocked) end
                return
            end
            local info = GR.GetById(catID)
            if info then
                local shown = GR.ShowContainer(catID)
                if shown then
                    gameShown = true
                    local rnd = GR.GetRenderer(catID)
                    if rnd and rnd.EnterIdleState and not engRunning then
                        local ok, err = pcall(rnd.EnterIdleState, rnd)
                        if not ok then
                            GH_LogError("GamesPanel", "EnterIdleState fehlgeschlagen ["
                                .. tostring(catID) .. "]: " .. tostring(err))
                        end
                    elseif rnd and rnd.Render and engRunning then
                        ArcadiaNexus.SafeCall("GamesPanel Render", rnd.Render, rnd)
                    end
                end
            end
        end
        -- Willkommens-Panel ausblenden wenn ein Spiel aktiviert wird
        if ArcadiaNexus.UI.WelcomePanel then
            if gameShown then
                ArcadiaNexus.UI.WelcomePanel:Hide()
            else
                ArcadiaNexus.UI.WelcomePanel:Show()
            end
        end
    end
    -- Export damit WelcomePanel den GOTD-Button verknüpfen kann
    ArcadiaNexus.UI._ActivateGameFn = ActivateGame

    --- Overlay-GOTD: Spiel öffnen, ohne den Spiele-Tab-Klick (Willkommen) auszulösen.
    function ArcadiaNexus.UI.OpenGameFromOverlay(gameId)
        if not gameId then return end
        local main = ArcadiaNexus.UI.GetF and ArcadiaNexus.UI.GetF().main
        if main and not main:IsShown() then
            if ArcadiaNexus.UI.UpdateBadge then ArcadiaNexus.UI.UpdateBadge() end
            main:Show()
        end
        if not (ArcadiaNexus.UI.Tabs and ArcadiaNexus.UI.Tabs.GetActive) or ArcadiaNexus.UI.Tabs.GetActive() == "GAMES" then
            ActivateGame(gameId)
            return
        end
        ArcadiaNexus.UI.Tabs.SetActive("GAMES", gameId)
    end

    --- Hotseat: laufendes Spiel auf dem Spiele-Canvas. MP-Brett hängt an MatchShell.PresentBoard.
    function ArcadiaNexus.UI.RevealRunningGame(gameId)
        if not gameId then return end
        local GR = ArcadiaNexus.GameRegistry
        if not GR then return end
        ArcadiaNexus.UI.TabState.activeCategory = gameId
        if F.catBtns then
            for _, b in ipairs(F.catBtns) do b.Refresh() end
        end
        ArcadiaNexus.UI.Tabs.RefreshPanelVisibility()
        GR.HideAllContainers()
        GR.ShowContainer(gameId)
        if ArcadiaNexus.UI.WelcomePanel then
            ArcadiaNexus.UI.WelcomePanel:Hide()
        end
        local rnd = GR.GetRenderer(gameId)
        if rnd and rnd.Render then
            ArcadiaNexus.SafeCall("GamesPanel Render", rnd.Render, rnd)
        end
    end

    --- Chromie's Gambit: zufälliges sichtbares Spiel (ausgeblendete nicht), möglichst nicht das offene.
    --- Gemeinsam für Leiste und Raster (PLAN_SPIELEBIBLIOTHEK Schritt 5, E-SB11).
    function ArcadiaNexus.UI.ChromiesGambit()
        local GR = ArcadiaNexus.GameRegistry
        if not GR then return end
        local current = ArcadiaNexus.UI.TabState and ArcadiaNexus.UI.TabState.activeCategory
        local filter = {
            includeDevOnly   = GR.FILTER_SIDEBAR.includeDevOnly,
            respectHidden    = true,
            requireContainer = true,
            excludeId        = current,
        }
        local pick = GR.GetRandom(filter)
        if not pick then
            filter.excludeId = nil
            pick = GR.GetRandom(filter)
        end
        if pick and pick.id then
            ActivateGame(pick.id)
        end
    end

    local cp = ArcadiaNexus.UI.BuildSidebarPanel(parent, {
        frameName        = "NexusCategoryPanel",
        scrollName       = "NexusGameCatScroll",
        groupStatePrefix = "",
        includeGeneral   = false,
        arrowKey         = "_arrow",
        hdrKey           = "_headerBtn",
        grpFramePrefix   = "NexusCatGrp_",
        btnPrefix        = "NexusCategoryBtn_",
        gameBtnsKey      = "_gameBtns",
        emptyHintKey     = "_emptyHint",
        favBtnPrefix     = "NexusCategoryBtnFav_",
        btnListRef       = F.catBtns,
        getActiveId      = function() return ArcadiaNexus.UI.TabState.activeCategory end,
        setActiveId      = function(id) ArcadiaNexus.UI.TabState.activeCategory = id end,
        activateCallback = ActivateGame,
        initialHide      = false,   -- Spiele-Panel startet sichtbar
        withSearchBar    = true,
        viewToggle       = true,    -- Umschalter Liste/Raster (PLAN_BIBLIOTHEK_UMSCHALTER, E-UM4)
        relayoutKey      = "GamesPanelRelayout",

        afterBuild = function(cp, sf, sc, groups, RelayoutAll)
            -- Chromie's Gambit: fest unten verankert, scrollt nicht mit
            local SHUFFLE_H     = 30
            local SHUFFLE_INSET = 7

            -- sf unten kuerzen damit Platz fuer den Button bleibt
            sf:SetPoint("BOTTOMRIGHT", cp, "BOTTOMRIGHT", -28, SHUFFLE_H + 10)

            -- Scrollbar ebenfalls anpassen
            C_Timer.After(0, function()
                if sf.ScrollBar then
                    sf.ScrollBar:ClearAllPoints()
                    sf.ScrollBar:SetPoint("TOPRIGHT",    cp, "TOPRIGHT",    -10, -(18 + 28))
                    sf.ScrollBar:SetPoint("BOTTOMRIGHT", cp, "BOTTOMRIGHT",  -6,  SHUFFLE_H + 10)
                end
            end)

            local shuffleBtn, reused = ArcadiaNexus.UI.AcquireNamedFrame(
                "Button", "NexusShuffleBtn", cp, "BackdropTemplate")
            shuffleBtn:SetPoint("BOTTOMLEFT",  cp, "BOTTOMLEFT",  SHUFFLE_INSET, 7)
            shuffleBtn:SetPoint("BOTTOMRIGHT", cp, "BOTTOMRIGHT", -SHUFFLE_INSET, 7)
            shuffleBtn:SetHeight(SHUFFLE_H)

            if not reused then
                -- Trennlinie ueber dem Button
                local div = cp:CreateTexture(nil, "ARTWORK", nil, 0)
                div:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Divider")
                div:SetPoint("BOTTOMLEFT",  cp, "BOTTOMLEFT",  10, SHUFFLE_H + 8)
                div:SetPoint("BOTTOMRIGHT", cp, "BOTTOMRIGHT", -10, SHUFFLE_H + 8)
                div:SetHeight(8); div:SetHorizTile(true)
                ArcadiaNexus.UI.DecorateGambitButton(shuffleBtn)
            end

            -- Klick: zufälliges sichtbares Spiel (hiddenGames werden nicht durchlaufen)
            shuffleBtn:SetScript("OnClick", function() ArcadiaNexus.UI.ChromiesGambit() end)
        end,
    })
    F.catPanel = cp
    if not cp._hubWelcomeScheduled then
        cp._hubWelcomeScheduled = true
        C_Timer.After(0, function()
            local wp = ArcadiaNexus.UI.WelcomePanel
            if wp and F.content then
                if not wp._frame then wp:Build(F.content) end
                wp:Show()
            end
        end)
    end
    return cp
end

ArcadiaNexus.UI.BuildCategoryPanel = BuildCategoryPanel

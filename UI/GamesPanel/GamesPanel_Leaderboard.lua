--[[
    ArcadiaNexus – GamesPanel: Leaderboard-Kategorie-Panel
    UI/GamesPanel/GamesPanel_Leaderboard.lua

    Enthält:
        - BuildLeaderboardCategoryPanel (Sidebar für den Bestenliste-Tab)

    Abhängigkeiten:
        UI/GamesPanel/GamesPanel_Core.lua → ArcadiaNexus.UI.BuildSidebarPanel,
                                            ArcadiaNexus.UI.GetGamesPanelFrameRefs
]]

local ArcadiaNexus = _G.ArcadiaNexus
local function BuildLeaderboardCategoryPanel(parent)
    local F = ArcadiaNexus.UI.GetGamesPanelFrameRefs()

    local function ActivateScoreGame(catID)
        ArcadiaNexus.UI.TabState.activeScoreGame = catID
        for _, b in ipairs(F.lbCatBtns) do b.Refresh() end
        ArcadiaNexus.UI.Tabs.RefreshPanelVisibility()
        if ArcadiaNexus.LB and ArcadiaNexus.LB.ShowGame then
            ArcadiaNexus.LB.ShowGame(catID)
        end
    end

    local cp = ArcadiaNexus.UI.BuildSidebarPanel(parent, {
        frameName        = "NexusLBCategoryPanel",
        scrollName       = "NexusLeaderboardCatScroll",
        groupStatePrefix = "lb_",
        includeGeneral   = false,
        arrowKey         = "_lbArrow",
        hdrKey           = "_lbHeaderBtn",
        grpFramePrefix   = "NexusLBCatGrp_",
        btnPrefix        = "NexusLBCatBtn_",
        gameBtnsKey      = "_lbGameBtns",
        emptyHintKey     = "_emptyHint",
        favBtnPrefix     = "NexusLBBtnFav_",
        btnListRef       = F.lbCatBtns,
        getActiveId      = function() return ArcadiaNexus.UI.GetActiveScoreGame() end,
        setActiveId      = function(id) ArcadiaNexus.UI.TabState.activeScoreGame = id end,
        activateCallback = ActivateScoreGame,
        withSearchBar    = true,
        relayoutKey      = "LBPanelRelayout",
    })
    F.lbCatPanel = cp
    ArcadiaNexus.UI.ActivateScoreGame = ActivateScoreGame   -- Sprung aus dem Kontextmenü (HubTab_Scoreboard)
    return cp
end

ArcadiaNexus.UI.BuildLeaderboardCategoryPanel = BuildLeaderboardCategoryPanel

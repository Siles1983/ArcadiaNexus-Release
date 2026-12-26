--[[
    UI/HubTabs/HubTab_Scoreboard.lua
    Registriert den SCOREBOARD Bottom-Tab.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local function L(key)
    local tbl = ArcadiaNexus.GetLocaleTable("UI")
    return tbl and tbl[key]
end

ArcadiaNexus.RegisterHubTab({
    id          = "SCOREBOARD",
    labelKey    = "tab_scoreboard",
    order       = 20,
    hasSidebar  = true,
    contentKey  = "scoreboard",
    sidebarKey  = "lbCatPanel",

    getContentLabel = function(state)
        local scoreCatID = state.activeScoreGame or (ArcadiaNexus.UI.GetActiveScoreGame and ArcadiaNexus.UI.GetActiveScoreGame())
        local GR = ArcadiaNexus.GameRegistry
        local scoreLabel = GR and GR.GetLabel(scoreCatID) or scoreCatID
        return scoreLabel or L("tab_scoreboard")
    end,

    -- gameId: Sprungziel aus dem Kontextmenü; ohne Ziel bleibt das zuletzt gezeigte Spiel (Leaderboard_UI).
    onSelect = function(tab, prevTab, gameId)
        local UI = ArcadiaNexus.UI
        if not (gameId and UI.ActivateScoreGame) then return end
        UI.ActivateScoreGame(gameId)
        if UI.RevealSidebarGame then UI.RevealSidebarGame("lbCatBtns", gameId) end
    end,
})

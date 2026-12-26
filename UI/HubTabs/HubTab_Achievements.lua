--[[
    UI/HubTabs/HubTab_Achievements.lua
    Registriert den ACHIEVEMENTS Bottom-Tab.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local function L(key)
    local tbl = ArcadiaNexus.GetLocaleTable("UI")
    return tbl and tbl[key]
end

ArcadiaNexus.RegisterHubTab({
    id             = "ACHIEVEMENTS",
    labelKey       = "tab_achievements",
    order          = 30,
    hasSidebar     = true,
    contentKey     = "achievements",
    sidebarKey     = "achCatPanel",
    alwaysActivate = true,

    onBeforeSelect = function(tab, prevTab, gameId)
        if gameId then return end
        ArcadiaNexus.UI.TabState.activeAchCategory = "ZUSAMMENFASSUNG"
    end,

    getContentLabel = function(state)
        local achGameId = state.activeAchCategory
        if achGameId == "ZUSAMMENFASSUNG" then
            return L("tab_achievements") or "Erfolge"
        end
        local GR = ArcadiaNexus.GameRegistry
        local achLabel = GR and GR.GetLabel(achGameId) or achGameId
        return achLabel or L("tab_achievements") or "Erfolge"
    end,

    onSelect = function(tab, prevTab, gameId, groupId)
        local activate = ArcadiaNexus.UI and ArcadiaNexus.UI.ActivateAchCategory
        -- gameId: Sprungziel aus Kontextmenü oder Erfolgs-Toast (dort mit groupId, der aufzuklappenden Gruppe). Vor ShowSummary abzweigen: Die Zusammenfassung baut sich beim ersten
        -- Öffnen verzögert auf und würde die Seite des Spiels sonst wieder überdecken.
        if gameId and activate then
            local AUI = ArcadiaNexus.AchievementUI
            if AUI then AUI._pendingFocusGroup = groupId end
            activate(gameId)
            if ArcadiaNexus.UI.AchPanelRelayout then ArcadiaNexus.SafeCall("HubTab Achievements", ArcadiaNexus.UI.AchPanelRelayout) end
            if ArcadiaNexus.UI.RevealSidebarGame then ArcadiaNexus.UI.RevealSidebarGame("achCatBtns", gameId) end
            if groupId then
                C_Timer.After(0.08, function()
                    if AUI and AUI.FocusGroup then
                        ArcadiaNexus.SafeCall("HubTab Achievements", AUI.FocusGroup, AUI, groupId)
                    end
                end)
            end
            return
        end
        local AUI = ArcadiaNexus.AchievementUI
        if activate then
            activate("ZUSAMMENFASSUNG")   -- löst auch die Markierung des zuletzt gezeigten Spiels in der Leiste
        elseif AUI and AUI.ShowSummary then
            ArcadiaNexus.SafeCall("HubTab Achievements", function() AUI:ShowSummary() end)
        end
        if ArcadiaNexus.UI and ArcadiaNexus.UI.AchPanelRelayout then
            ArcadiaNexus.SafeCall("HubTab Achievements", ArcadiaNexus.UI.AchPanelRelayout)
        end
    end,
})

--[[
    UI/HubTabs/HubTab_Settings.lua
    Registriert den SETTINGS Bottom-Tab (HubSettings + Spiel-Settings).
]]

local ArcadiaNexus = _G.ArcadiaNexus
local function L(key)
    local tbl = ArcadiaNexus.GetLocaleTable("UI")
    return tbl and tbl[key]
end

ArcadiaNexus.RegisterHubTab({
    id             = "SETTINGS",
    labelKey       = "tab_settings",
    order          = 50,
    hasSidebar     = true,
    contentKey     = "settings",
    sidebarKey     = "settingsCatPanel",
    alwaysActivate = true,

    -- gameId: Sprungziel aus dem Kontextmenü, sonst die Hub-Einstellungen.
    onBeforeSelect = function(tab, prevTab, gameId)
        ArcadiaNexus.UI.TabState.activeSettingsCategory = gameId
    end,

    getContentLabel = function(state)
        return L("tab_settings") or "Einstellungen"
    end,

    onBuild = function(main, F)
        local HS = ArcadiaNexus.HubSettings
        if HS and HS.BuildPanel and F.content then
            HS:BuildPanel(F.content)
        end
    end,

    refreshVisibility = function(active, F, state)
        if F.settingsCatPanel then
            if active then F.settingsCatPanel:Show() else F.settingsCatPanel:Hide() end
        end

        if not active then
            if F.settings then F.settings:Hide() end
            local HS = ArcadiaNexus.HubSettings
            if HS and HS.Hide then ArcadiaNexus.SafeCall("HubTab Settings", function() HS:Hide() end) end
            return
        end

        local hasCat = state.activeSettingsCategory ~= nil
        if F.settings then
            if hasCat then F.settings:Show() else F.settings:Hide() end
        end

        local HS = ArcadiaNexus.HubSettings
        if not HS then return end
        if hasCat then
            if HS.Hide then ArcadiaNexus.SafeCall("HubTab Settings", function() HS:Hide() end) end
        else
            if HS.Show then ArcadiaNexus.SafeCall("HubTab Settings", function() HS:Show() end) end
        end
    end,

    onSelect = function(tab, prevTab, gameId)
        local UI = ArcadiaNexus.UI
        if gameId and UI.ActivateSettingsGame then
            UI.ActivateSettingsGame(gameId)
            if UI.RevealSidebarGame then UI.RevealSidebarGame("settingsCatBtns", gameId) end
            return
        end
        -- Markierung des zuletzt gezeigten Spiels in der Leiste lösen
        local F = UI.GetGamesPanelFrameRefs and UI.GetGamesPanelFrameRefs()
        for _, b in ipairs(F and F.settingsCatBtns or {}) do b.Refresh() end
        local HS = ArcadiaNexus.HubSettings
        if HS and HS.Show then
            ArcadiaNexus.SafeCall("HubTab Settings", function() HS:Show() end)
        end
    end,

    onDeselect = function(tab, nextTab)
        local HS = ArcadiaNexus.HubSettings
        if HS and HS.Hide then
            ArcadiaNexus.SafeCall("HubTab Settings", function() HS:Hide() end)
        end
    end,
})

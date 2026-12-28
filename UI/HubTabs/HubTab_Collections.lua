--[[
    UI/HubTabs/HubTab_Collections.lua
    Registriert den Reiter SAMMLUNGEN (volle Breite, UI/Panels/CollectionsPanel.lua; docs/GDD/Sammlungen/01_KONZEPT.md).

    Für alle sichtbar seit 1.3.1 (Siles, 2026-12-28). UI.CollectionsVisible() ist der eine Schalter;
    auch Toast, Chatzeile und Zahl am Reiter fragen ihn.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI = ArcadiaNexus.UI

function UI.CollectionsVisible()
    return true
end

ArcadiaNexus.RegisterHubTab({
    id               = "COLLECTIONS",
    labelKey         = "tab_collections",
    order            = 35, -- zwischen Erfolgen und Profil
    hasSidebar       = false,
    externalPanelKey = "collections",
    isVisible        = UI.CollectionsVisible,

    getBadge = function()
        return (select(2, ArcadiaNexus.CollectionManager:GetCounts())) -- bereit zum Enthüllen
    end,

    getContentLabel = function()
        return ArcadiaNexus.LocaleText("UI", "tab_collections")
    end,

    onBuild = function(main, F)
        if not UI.CollectionsVisible() then return end
        local panel = UI.CollectionsPanel.Build(main)
        local x, y, right, bottom = ArcadiaNexus.Layout.GetFullWidthPanelAnchors()
        panel:SetPoint("TOPLEFT", main, "TOPLEFT", x, y)
        panel:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT", right, bottom)
        -- Wie das Profil eine Ebene über dem Inhaltsbereich, sonst überdeckt dessen Hintergrund das Tab.
        if F.content then panel:SetFrameLevel(F.content:GetFrameLevel() + 1) end
        F.collections = panel
        UI.CollectionNotice.OnHubBuilt()
    end,

    -- trophyId: Sprungziel aus dem Toast (reist mit der Rückfrage einer laufenden Partie mit)
    onSelect = function(_, _, trophyId)
        if trophyId then UI.CollectionsPanel.Focus(trophyId) end
    end,

    onDeselect = function()
        UI.CollectionsPanel.ClearSearch()
    end,
})

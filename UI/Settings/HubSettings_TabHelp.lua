-- Dünne Registry-Anbindung; Suche und Artikel leben im Kompendium-Helper.
local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.RegisterHubSettingsTab({
    id = "HELP",
    labelFallback = (GetLocale and GetLocale() == "deDE") and "Kompendium" or "Compendium",
    order = 35,
    nav = false, -- E-SP2: kein Eintrag in der Leiste, erreichbar über „?“ (Compendium.Open)
    tooltipKey = "hubsettings_tab_help_tt",
    buildContent = function(parent)
        ArcadiaNexus.Compendium.BuildPanel(parent)
    end,
    refreshLayout = function(hs, width)
        ArcadiaNexus.Compendium.RefreshLayout(hs._tabFrames.HELP, width)
    end,
})

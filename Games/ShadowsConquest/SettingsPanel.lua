--[[
    Shadows Conquest – Settings Panel
    Layout: P2 (Sound full + Guide) via GameSettingsBuilder
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings
local UI = ArcadiaNexus.UI

local function BuildShadowsConquestSettingsPanel(parent)
    local S = ArcadiaNexus.SC_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("SHADOWSCONQUEST")

    local sections = {
        GS.GuideSection(nil, L, { "guide_1", "guide_2", "guide_3", "guide_4", "guide_5", "guide_6", "guide_7", "guide_8", "guide_9", "guide_10" }),
    }
    local guide = { sections = sections }
    local measured = GS.MeasureGuide(parent, sections)
    if measured then
        guide.minHeight = measured
        if GS.ComputeGuideBoxHeight(guide) > measured then guide.fitContent = true end
    end

    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "noTheme",
        sound = {
            masterLabel = L.sound_enabled,
            rowSpacing  = 28,
            items = {
                { key = "soundOnToggle", label = L.sound_toggle },
                { key = "soundOnWin",    label = L.sound_win    },
                { key = "soundOnLose",   label = L.sound_lose   },
            },
        },
        guide = guide,
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["SHADOWSCONQUEST"] = BuildShadowsConquestSettingsPanel

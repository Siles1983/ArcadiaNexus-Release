--[[
    Azeroth's Tiny Guardians – Settings Panel
    Layout: Sound | Visuals + Guide via BuildSoundVisualGuide
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings
local UI = ArcadiaNexus.UI

local function BuildATGSettingsPanel(parent)
    local S = ArcadiaNexus.ATG_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("AZEROTHTINYGUARDIANS") or {}

    local sections = {
        GS.GuideSection(nil, L, {
            "guide_1", "guide_2", "guide_3", "guide_4",
            "guide_5", "guide_6", "guide_7", "guide_8", "guide_9", "guide_10", "guide_11",
        }),
    }
    local guide = { sections = sections }
    local measured = GS.MeasureGuide(parent, sections)
    if measured then
        guide.minHeight = measured
        if GS.ComputeGuideBoxHeight(guide) > measured then guide.fitContent = true end
    end

    GS.BuildSoundVisualGuide(parent, {
        settings = S,
        locale   = L,
        sound = {
            masterLabel = L.sound_enabled,
            rowSpacing  = 26,
            items = {
                { key = "soundOnInteract", label = L.sound_interact },
                { key = "soundOnEvolve",   label = L.sound_evolve   },
                { key = "soundOnComment",  label = L.sound_comment  },
            },
        },
        visuals = {
            title = L.box_visual,
            items = {
                { key = "showSpeechBubble", label = L.lbl_show_bubbles },
                { key = "showEmotes",       label = L.lbl_show_emotes  },
            },
        },
        guide = guide,
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["AZEROTHTINYGUARDIANS"] = BuildATGSettingsPanel

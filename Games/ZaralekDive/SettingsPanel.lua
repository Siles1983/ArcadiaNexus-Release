local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ZaralekDive/SettingsPanel.lua

local GS = ArcadiaNexus.GameSettings

local function Build(parent)
    local S = ArcadiaNexus.ZD_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("ZARALEKDIVE")
    GS.BuildSoundVisualGuide(parent, {
        settings = S,
        locale = L,
        sound = {
            masterLabel = L.sound_enabled,
            items = { { key = "soundOnFlight", label = L.sound_flight } },
        },
        visuals = {
            title = L.box_visuals,
            items = { { key = "backgroundMotion", label = L.lbl_background_motion } },
        },
        guide = {
            sections = { GS.GuideSection(nil, L, { "guide_goal", "guide_controls", "guide_boost", "guide_hazards", "guide_rewards" }) },
        },
    })
end

ArcadiaNexus.SettingsPanel = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["ZARALEKDIVE"] = Build

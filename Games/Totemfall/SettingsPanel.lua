local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Totemfall/SettingsPanel.lua

local GS = ArcadiaNexus.GameSettings

local function Build(parent)
    local S = ArcadiaNexus.TF_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("TOTEMFALL")
    GS.BuildSoundVisualGuide(parent, {
        settings = S,
        locale = L,
        sound = {
            masterLabel = L.sound_enabled,
            items = { { key = "soundOnGame", label = L.sound_game }, { key = "soundOnHits", label = L.sound_hits } },
        },
        visuals = {
            title = L.box_visuals,
            items = { { key = "screenShake", label = L.lbl_shake } },
        },
        guide = {
            sections = { GS.GuideSection(nil, L, { "guide_goal", "guide_controls", "guide_elements", "guide_enemies", "guide_save" }) },
        },
    })
end

ArcadiaNexus.SettingsPanel = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["TOTEMFALL"] = Build

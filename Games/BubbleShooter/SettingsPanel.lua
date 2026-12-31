--[[
    ArcadiaNexus – Bubble Shooter
    Games/BubbleShooter/SettingsPanel.lua
    Layout: Sound | Visuals + Guide
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings

local function BuildBubbleShooterSettingsPanel(parent)
    local S = ArcadiaNexus.BS_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("BUBBLESHOOTER")

    GS.BuildSoundVisualGuide(parent, {
        settings = S,
        locale   = L,
        sound = {
            masterLabel = L.sound_enabled,
            rowSpacing  = 24,
            items = {
                { key = "soundOnStart",      label = L.sound_start },
                { key = "soundOnShoot",      label = L.sound_shoot },
                { key = "soundOnBounce",     label = L.sound_bounce },
                { key = "soundOnPop",        label = L.sound_pop },
                { key = "soundOnDrop",       label = L.sound_drop },
                { key = "soundOnPower",      label = L.sound_power },
                { key = "soundOnOvercharge", label = L.sound_overcharge },
                { key = "soundOnWin",        label = L.sound_win },
                { key = "soundOnLose",       label = L.sound_lose },
            },
        },
        visuals = {
            items = {
                { key = "screenFlash", label = L.lbl_screen_flash },
                { key = "colorblind",  label = L.lbl_colorblind },
            },
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, {
                    "guide_goal", "guide_aim", "guide_modes", "guide_combo",
                    "guide_power", "guide_special", "guide_over", "guide_drop", "guide_color", "guide_slots",
                }),
            },
        },
    })
end

ArcadiaNexus.SettingsPanel = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["BUBBLESHOOTER"] = BuildBubbleShooterSettingsPanel

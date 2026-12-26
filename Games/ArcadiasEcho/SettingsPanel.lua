--[[
    ArcadiaNexus – Arcadia's Echo
    Games/ArcadiasEcho/SettingsPanel.lua
    Layout: Sound und Anleitung über den GameSettingsBuilder. Die Auswahl der Symbolsets ist mit dem einen Runenset entfallen.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings

local function BuildArcadiasEchoSettingsPanel(parent)
    local S = ArcadiaNexus.AE_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("ARCADIASECHO")

    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "noTheme",
        sound = {
            masterLabel = L.sound_enabled,
            rowSpacing  = 26,
            items = {
                { key = "soundOnFlash", label = L.sound_flash },
                { key = "soundOnInput", label = L.sound_input },
                { key = "runeTones",    label = L.sound_tones },
                { key = "soundOnWin",   label = L.sound_win   },
                { key = "soundOnLose",  label = L.sound_lose  },
            },
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, {
                    "guide_goal", "guide_flow", "guide_diff",
                    "guide_seq", "guide_fail", "guide_tip",
                }),
            },
        },
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["ARCADIASECHO"] = BuildArcadiasEchoSettingsPanel

-- ArcadiaNexus – Games/MrglBash/SettingsPanel.lua
-- Settings-Panel von Mrgl-Bash: Sound und Anleitung. Die Murloc-Flut schaltet das Häkchen in der Steuerleiste.

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings

local function BuildMrglBashSettingsPanel(parent)
    local S = ArcadiaNexus.MBH_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("MRGLBASH")

    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "noTheme",
        sound = {
            rowSpacing = 26,
            items = {
                { key = "soundOnStart",   label = L.sound_start },
                { key = "soundOnHit",     label = L.sound_hit },
                { key = "soundOnTimer",   label = L.sound_timer },
                { key = "soundOnBomb",    label = L.sound_bomb },
                { key = "soundOnSpecial", label = L.sound_special },
                { key = "soundOnFail",  label = L.sound_fail },
                { key = "soundOnEvent", label = L.sound_event },
                { key = "soundOnRound", label = L.sound_round },
            },
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, {
                    "guide_goal", "guide_click", "guide_combo", "guide_timer", "guide_bomb",
                    "guide_feint", "guide_cookie", "guide_finley", "guide_overflow",
                }),
            },
        },
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["MRGLBASH"] = BuildMrglBashSettingsPanel

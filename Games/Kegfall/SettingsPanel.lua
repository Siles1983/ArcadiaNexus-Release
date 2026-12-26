local ArcadiaNexus = _G.ArcadiaNexus
-- Kegfall: Einstellungen (Sound und Anleitung)
local GS = ArcadiaNexus.GameSettings

local function BuildPanel(parent)
    local S = ArcadiaNexus.KF_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("KEGFALL")
    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "noTheme",
        sound = {
            masterLabel = L.sound_enabled,
            rowSpacing  = 26,
            items = {
                { key = "soundOnGear",  label = L.sound_gear },
                { key = "soundOnScore", label = L.sound_score },
                { key = "soundOnHit",   label = L.sound_hit },
                { key = "soundOnWin",   label = L.sound_win },
            },
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, { "guide_goal", "guide_controls", "guide_ladders", "guide_kegs", "guide_gear", "guide_planks", "guide_fall", "guide_hall2", "guide_hall3", "guide_endless",
                    "guide_stars", "guide_score", "guide_diff" }),
            },
        },
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["KEGFALL"] = BuildPanel

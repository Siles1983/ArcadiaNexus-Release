--[[
    Argus Orbit Defense – Settings Panel
    Layout: Sound | Visuals + Guide via BuildSoundVisualGuide
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings

local function BuildArgusOrbitDefenseSettingsPanel(parent)
    local S = ArcadiaNexus.AOD_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("ARGUSORBDEFENSE") or {}

    GS.BuildSoundVisualGuide(parent, {
        settings = S,
        locale   = L,
        sound = {
            masterLabel = L.sound_master,
            rowSpacing  = 26,
            items = {
                { key = "soundOnShoot",         label = L.sound_shoot          },
                { key = "soundOnExplode",       label = L.sound_explode        },
                { key = "soundOnWarn",          label = L.sound_warn           },
                { key = "soundOnPowerUpBomb",   label = L.sound_powerup_bomb   },
                { key = "soundOnPowerUpLife",   label = L.sound_powerup_life   },
                { key = "soundOnPowerUpShield", label = L.sound_powerup_shield },
                { key = "soundOnEngine",        label = L.sound_engine         },
                { key = "soundOnLifeLost",      label = L.sound_life_lost      },
                { key = "soundOnWaveClear",     label = L.sound_waveclear      },
                { key = "soundOnWin",           label = L.sound_win            },
                { key = "soundOnLose",          label = L.sound_lose           },
            },
        },
        visuals = {
            items = {
                { key = "screenFlash",  label = L.lbl_screen_flash },
                { key = "shipParallax", label = L.lbl_ship_parallax },
            },
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, {
                    "guide_1", "guide_2", "guide_3", "guide_4", "guide_5",
                    "guide_6", "guide_7", "guide_8", "guide_9",
                }),
            },
        },
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["ARGUSORBDEFENSE"] = BuildArgusOrbitDefenseSettingsPanel

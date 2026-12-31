--[[
    BlockBreaker – Settings Panel
    Layout: Sound | Visuals + Guide via BuildSoundVisualGuide
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings

local function BuildBlockBreakerSettingsPanel(parent)
    local S = ArcadiaNexus.BB_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")

    GS.BuildSoundVisualGuide(parent, {
        settings = S,
        locale   = L,
        sound = {
            masterLabel = L.sound_enabled,
            rowSpacing  = 26,
            items = {
                { key = "soundOnBounce",   label = L.sound_bounce   },
                { key = "soundOnBreak",    label = L.sound_break    },
                { key = "soundOnDamage",   label = L.sound_damage   },
                { key = "soundOnBlast",    label = L.sound_blast    },
                { key = "soundOnGate",     label = L.sound_gate     },
                { key = "soundOnPowerUp",  label = L.sound_powerup  },
                { key = "soundOnLifeLost", label = L.sound_lifelost },
                { key = "soundOnWin",      label = L.sound_win      },
                { key = "soundOnLose",     label = L.sound_lose     },
            },
        },
        visuals = {
            items = {
                { key = "screenFlash",    label = L.lbl_screen_flash    },
                { key = "reducedMotion",  label = L.lbl_reduced_motion  },
            },
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, { "guide_1", "guide_2", "guide_3", "guide_4", "guide_5", "guide_6", "guide_7", "guide_8", "guide_9", "guide_10", "guide_11", "guide_12" }),
            },
        },
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["BLOCKBREAKER"] = BuildBlockBreakerSettingsPanel

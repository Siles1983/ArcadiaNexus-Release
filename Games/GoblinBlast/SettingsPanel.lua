--[[
    ArcadiaNexus – Goblin Blast
    Games/GoblinBlast/SettingsPanel.lua
    Layout: P2 (Sound full + Guide) via GameSettingsBuilder
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings

local function BuildGoblinBlastSettingsPanel(parent)
    local S = ArcadiaNexus.GB_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("GOBLINBLAST")

    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "noTheme",
        sound = {
            masterLabel = L.sound_enabled,
            rowSpacing  = 26,
            items = {
                { key = "soundOnStart",   label = L.sound_start   },
                { key = "soundOnBomb",    label = L.sound_bomb    },
                { key = "soundOnExplode", label = L.sound_explode },
                { key = "soundOnPowerup", label = L.sound_powerup },
                { key = "soundOnShield",  label = L.sound_shield  },
                { key = "soundOnDie",     label = L.sound_die     },
                { key = "soundOnWin",     label = L.sound_win     },
                { key = "soundOnLose",    label = L.sound_lose    },
            },
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, {
                    "guide_goal", "guide_controls", "guide_bombs",
                    "guide_powerups", "guide_levels", "guide_blocks", "guide_timer",
                    "guide_score", "guide_diff", "guide_hint",
                }),
            },
        },
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["GOBLINBLAST"] = BuildGoblinBlastSettingsPanel

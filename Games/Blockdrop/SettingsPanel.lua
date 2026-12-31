--[[
    BlockDrop – Settings Panel
    Layout: P1 (Sound | Theme + Guide) via GameSettingsBuilder
    Sound: Hauptschalter und Einzelschalter
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings

local TYPES = { "I", "O", "T", "L", "J", "S", "Z" }

local function BuildBlockdropSettingsPanel(parent)
    local S = ArcadiaNexus.BLD_Settings
    local T = ArcadiaNexus.BLD_Themes
    if not S or not T then return end
    local L = ArcadiaNexus.GetLocaleTable("BLOCKDROP")

    local preview = {}
    local function ShowPreview()
        local theme = T:Get(S:Get("theme"))
        for ptype, tex in pairs(preview) do
            local entry = theme[ptype]
            tex:SetTexture(entry.path, "CLAMP", "CLAMP", "TRILINEAR")
            if entry.tint then tex:SetVertexColor(entry.r, entry.g, entry.b) else tex:SetVertexColor(1, 1, 1) end
        end
    end

    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "standard",
        sound = {
            masterLabel = L.sound_enabled,
            rowSpacing = 28,
            items = {
                { key = "snd_move",      label = L.snd_move      },
                { key = "snd_rotate",    label = L.snd_rotate    },
                { key = "snd_land",      label = L.snd_land      },
                { key = "snd_line",      label = L.snd_line      },
                { key = "snd_blockdrop", label = L.snd_blockdrop },
                { key = "snd_levelup",   label = L.snd_levelup   },
                { key = "snd_gameover",  label = L.snd_gameover  },
            },
        },
        theme = {
            minHeight = 170,
            dropdown = {
                label   = L.box_theme,
                key     = "theme",
                options = {
                    { key = "CARGO",  label = L.theme_cargo },
                    { key = "COLORS", label = L.theme_colors },
                },
                onChange = function()
                    ShowPreview()
                    ArcadiaNexus.BLD_Renderer:RefreshTheme()
                end,
            },
            build = function(c, _w, _settings, yOff, measureOnly)
                if measureOnly then return 68 end
                for i, ptype in ipairs(TYPES) do
                    local tex = c:CreateTexture(nil, "ARTWORK")
                    tex:SetSize(32, 32)
                    tex:SetPoint("TOPLEFT", c, "TOPLEFT", (i - 1) * 36, -(yOff + 4))
                    preview[ptype] = tex
                end
                ShowPreview()
                local hint = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                hint:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(yOff + 46))
                hint:SetText(L.hint_blocks)
                return 68
            end,
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, {
                    "guide_controls", "guide_keys", "guide_drop", "guide_empty",
                    "guide_scoring", "guide_score1", "guide_score2", "guide_mult",
                    "guide_empty2", "guide_levelup", "guide_highscore", "guide_sizes", "guide_pause", "guide_lock", "guide_harbor",
                }),
            },
        },
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["BLOCKDROP"] = BuildBlockdropSettingsPanel

--[[
    ArcadiaNexus – Snake
    Games/Snake/SettingsPanel.lua
    Layout: P2 (Sound full + Guide) via GameSettingsBuilder, darunter die Darstellung (Gleiten oder Springen)
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings
local UI = ArcadiaNexus.UI

local function BuildSnakeSettingsPanel(parent)
    local S = ArcadiaNexus.SNK_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("SNAKE")

    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "noTheme",
        sound = {
            masterLabel = L.sound_enabled,
            items = {
                { key = "soundOnEat",   label = L.sound_eat   },
                { key = "soundOnDie",   label = L.sound_die   },
                { key = "soundOnStart", label = L.sound_start },
            },
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, {
                    "guide_goal", "guide_controls", "guide_wrap",
                    "guide_score", "guide_diff", "guide_hint",
                }),
            },
        },
        extraBoxes = {
            {
                title  = L.box_display,
                height = 80,
                build = function(content, _w, settings)
                    local cb = UI.CreateCheckbox(content, L.opt_glide, 0, 0)
                    cb:SetChecked(settings:Get("glide") ~= false)
                    cb:SetScript("OnClick", function(self)
                        settings:Set("glide", self:GetChecked() and true or false)
                    end)
                    GS.TrackCheckbox(parent, cb, settings, "glide", "notfalse")
                    local hint = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    hint:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -28)
                    hint:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -28)
                    hint:SetJustifyH("LEFT")
                    hint:SetText(L.opt_glide_hint)
                    hint:SetTextColor(0.80, 0.75, 0.60)
                end,
            },
        },
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["SNAKE"] = BuildSnakeSettingsPanel

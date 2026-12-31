-- ArcadiaNexus – Games/Starweaver/SettingsPanel.lua
-- Settings-Panel von Starweaver: Sound, Anleitung, Darstellung (Linien-Glow, GDD 12).
-- Modus und Schwierigkeit liegen in der Steuerleiste, nicht hier (GDD 7.3).

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings
local UI = ArcadiaNexus.UI

local function BuildStarweaverSettingsPanel(parent)
    local S = ArcadiaNexus.SW_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("STARWEAVER")

    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "noTheme",
        sound = {
            masterLabel = L.sound_enabled,
            items = {
                { key = "soundOnDrop",    label = L.sound_drop    },
                { key = "soundOnBlocked", label = L.sound_blocked },
                { key = "soundOnSolved",  label = L.sound_solved  },
            },
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, { "guide_goal", "guide_moves", "guide_red", "guide_campaign", "guide_chaos", "guide_keys" }),
            },
        },
        extraBoxes = {
            {
                title  = L.box_lines,
                height = 80,
                build = function(content, _w, settings)
                    local cb = UI.CreateCheckbox(content, L.opt_glow, 0, 0)
                    cb:SetChecked(settings:Get("lineGlow") ~= false)
                    cb:SetScript("OnClick", function(self)
                        settings:Set("lineGlow", self:GetChecked() and true or false)
                    end)
                    GS.TrackCheckbox(parent, cb, settings, "lineGlow", "notfalse")
                    local hint = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    hint:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -28)
                    hint:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -28)
                    hint:SetJustifyH("LEFT")
                    hint:SetText(L.opt_glow_hint)
                    hint:SetTextColor(0.80, 0.75, 0.60)
                end,
            },
        },
    })
    parent:HookScript("OnShow", function() GS.RefreshPanel(parent) end)
    GS.RefreshPanel(parent)
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["STARWEAVER"] = BuildStarweaverSettingsPanel

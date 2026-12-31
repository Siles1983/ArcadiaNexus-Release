--[[
    2048 – Settings Panel
    Layout: P1 (Sound | Aussehen + Anleitung) via GameSettingsBuilder
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\2048\\assets\\"
local PREVIEW_VALUES = { 2, 8, 32, 128, 2048 }

local function Build2048SettingsPanel(parent)
    local S = ArcadiaNexus.TDG_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("2048")

    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "standard",
        sound = {
            masterLabel = L.sound_enabled,
            footer      = L.sound_hint,
            items = {
                { key = "soundOnSlide", label = L.sound_slide },
                { key = "soundOnMerge", label = L.sound_merge },
                { key = "soundOnGoal",  label = L.sound_goal },
                { key = "soundOnLoss",  label = L.sound_loss },
            },
        },
        theme = {
            title     = L.box_theme,
            minHeight = 160,
            footer    = L.theme_hint,
            build = function(c, _w, settings, yOff, measureOnly)
                if measureOnly then return 100 end
                local reduced = ArcadiaNexus.UI.CreateCheckbox(c, L.reduced_motion, 0, yOff)
                reduced:SetChecked(settings:Get("reducedMotion"))
                reduced:SetScript("OnClick", function(cb) settings:Set("reducedMotion", cb:GetChecked()) end)
                GS.TrackCheckbox(c, reduced, settings, "reducedMotion", "notfalse")

                local previewLabel = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                previewLabel:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(yOff + 34))
                previewLabel:SetText(L.theme_preview)
                previewLabel:SetTextColor(0.80, 0.75, 0.60)
                for i, value in ipairs(PREVIEW_VALUES) do
                    local vessel = c:CreateTexture(nil, "ARTWORK")
                    vessel:SetTexture(ASSET .. string.format("tdg_v%04d", value), "CLAMP", "CLAMP", "TRILINEAR")
                    vessel:SetSize(40, 40)
                    vessel:SetPoint("TOPLEFT", c, "TOPLEFT", (i - 1) * 42, -(yOff + 50))
                end
                return 100
            end,
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, {
                    "guide_1", "guide_2", "guide_3", "guide_4", "guide_5", "guide_6",
                }),
            },
        },
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
if ArcadiaNexus.SettingsPanel.RegisterBuilder then
    ArcadiaNexus.SettingsPanel.RegisterBuilder("2048", Build2048SettingsPanel)
else
    ArcadiaNexus.SettingsPanel._builders["2048"] = Build2048SettingsPanel
end

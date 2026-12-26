-- ArcadiaNexus – Games/MrglBash/SettingsPanel.lua
-- Settings-Panel von Mrgl-Bash: Sound, Anleitung, Regeln (Overflow, R-21).

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings
local UI = ArcadiaNexus.UI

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
        extraBoxes = {
            {
                title  = L.box_rules,
                height = 92,
                build = function(content, _w, settings)
                    local cb = UI.CreateCheckbox(content, L.opt_overflow, 0, 0)
                    cb:SetChecked(settings:Get("overflow") ~= false)
                    cb:SetScript("OnClick", function(self)
                        if not settings:Set("overflow", self:GetChecked() and true or false) then
                            self:SetChecked(settings:Get("overflow") ~= false)
                        end
                    end)
                    GS.TrackCheckbox(parent, cb, settings, "overflow", "notfalse")
                    GS.RegisterRefresh(parent, function() cb:SetEnabled(not settings:IsConfigLocked()) end)
                    local hint = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    hint:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -28)
                    hint:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -28)
                    hint:SetJustifyH("LEFT")
                    hint:SetText(L.opt_overflow_hint)
                    hint:SetTextColor(0.80, 0.75, 0.60)
                end,
            },
        },
    })
    -- Gecachte Panels zeigen beim erneuten Öffnen die aktuelle Sperre (Runde läuft).
    parent:HookScript("OnShow", function() GS.RefreshPanel(parent) end)
    GS.RefreshPanel(parent)
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["MRGLBASH"] = BuildMrglBashSettingsPanel

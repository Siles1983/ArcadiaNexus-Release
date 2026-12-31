local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/SettingsPanel.lua
-- Settings-Panel von „Arbeit, Arbeit!“ (01 §6): Sound (Hauptschalter + 6 Ereignisse) | Darstellung (reduzierte
-- Bewegung, Funken, schwebende Zahlen, Sprechblasen), Vorschau der sechs Stationen, Anleitung.

local GS = ArcadiaNexus.GameSettings

local ICON, GAP = 40, 6
local PREVIEW_H = 18 + ICON + 4

local function BuildWorkWorkSettingsPanel(parent)
    local S, R = ArcadiaNexus.WW_Settings, ArcadiaNexus.WW_Renderer
    if not S or not R then return end
    local L = ArcadiaNexus.GetLocaleTable("WORKWORK")

    local sections = {
        GS.GuideSection(nil, L, { "guide_goal", "guide_income", "guide_courier", "guide_away", "guide_shift",
            "guide_keys" }),
    }
    local guide = { sections = sections }
    local measured = GS.MeasureGuide(parent, sections, { start = 48 })
    if measured then
        guide.minHeight = measured
        if GS.ComputeGuideBoxHeight(guide) > measured then guide.fitContent = true end
    end

    GS.BuildSoundVisualGuide(parent, {
        settings = S,
        locale   = L,
        sound = {
            masterLabel = L.opt_sound,
            rowSpacing  = 26,
            items = {
                { key = "soundStrike",    label = L.opt_strike },
                { key = "soundPiece",     label = L.opt_piece },
                { key = "soundBuy",       label = L.opt_buy },
                { key = "soundMilestone", label = L.opt_milestone },
                { key = "soundCourier",   label = L.opt_courier },
                { key = "soundDoor",      label = L.opt_door },
            },
        },
        visuals = {
            title = L.box_visuals,
            items = {
                { key = "reducedMotion", label = L.opt_motion },
                { key = "particles",     label = L.opt_particles },
                { key = "floatNumbers",  label = L.opt_floats },
                { key = "speech",        label = L.opt_speech },
            },
        },
        theme = {
            title = L.tab_stations,
            build = function(c, _w, _settings, y, measureOnly)
                if measureOnly then return PREVIEW_H end
                local label = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                label:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y)
                label:SetText(L.stage_3)
                for i = 1, 6 do
                    local t = c:CreateTexture(nil, "ARTWORK")
                    t:SetTexture(R.StationTexture(i, 2))
                    t:SetSize(ICON, ICON)
                    t:SetPoint("TOPLEFT", c, "TOPLEFT", (i - 1) * (ICON + GAP), -(y + 18))
                end
                return PREVIEW_H
            end,
        },
        guide = guide,
    })
    parent:HookScript("OnShow", function() GS.RefreshPanel(parent) end)
    GS.RefreshPanel(parent)
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["WORKWORK"] = BuildWorkWorkSettingsPanel

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/SettingsPanel.lua
-- Settings-Panel von Rune Puzzle (GDD §6, 02 §7): Sound (Hauptschalter + 4 Ereignisse) | Darstellung (reduzierte
-- Bewegung, Funken), Vorschau der zwölf Runenfarben mit denselben Kacheln wie auf der Tafel, Anleitung.

local GS = ArcadiaNexus.GameSettings

local CELL, GAP = 26, 6
local PREVIEW_H = 18 + 2 * (CELL + GAP) + 4

local function BuildRunePuzzleSettingsPanel(parent)
    local S, R, Lg = ArcadiaNexus.RP_Settings, ArcadiaNexus.RP_Renderer, ArcadiaNexus.RP_Logic
    if not S or not R or not Lg then return end
    local CFG = R.CFG
    local L = ArcadiaNexus.GetLocaleTable("RUNEPUZZLE")

    local sections = {
        GS.GuideSection(nil, L, { "guide_goal", "guide_mouse", "guide_keys", "guide_points", "guide_combo", "guide_rules" }),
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
            masterLabel = L.sound_enabled,
            rowSpacing  = 26,
            items = {
                { key = "soundOnPlace",    label = L.sound_place },
                { key = "soundOnClear",    label = L.sound_clear },
                { key = "soundOnCombo",    label = L.sound_combo },
                { key = "soundOnGameOver", label = L.sound_gameover },
            },
        },
        visuals = {
            title = L.box_visuals,
            items = {
                { key = "reducedMotion", label = L.lbl_reduced_motion },
                { key = "particles",     label = L.lbl_particles },
            },
        },
        theme = {
            title = L.box_colors,
            build = function(c, _w, _settings, y, measureOnly)
                if measureOnly then return PREVIEW_H end
                local label = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                label:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y)
                label:SetText(L.label_colors)
                for fam = 1, #Lg.FAMILIES do
                    local col = CFG.colors[fam]
                    local row, idx = math.floor((fam - 1) / 6), (fam - 1) % 6
                    local f = CreateFrame("Frame", nil, c)
                    f:SetSize(CELL, CELL)
                    f:SetPoint("TOPLEFT", c, "TOPLEFT", idx * (CELL + GAP), -(y + 18 + row * (CELL + GAP)))
                    local tile = f:CreateTexture(nil, "ARTWORK")
                    tile:SetTexture(CFG.media.tile)
                    tile:SetAllPoints(f)
                    tile:SetVertexColor(col[1], col[2], col[3])
                    local rim = f:CreateTexture(nil, "ARTWORK", nil, 1)
                    rim:SetTexture(CFG.media.rim)
                    rim:SetAllPoints(f)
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
ArcadiaNexus.SettingsPanel._builders["RUNEPUZZLE"] = BuildRunePuzzleSettingsPanel

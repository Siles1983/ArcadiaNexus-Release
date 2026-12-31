--[[
    Mosaic of Azeroth (Sliding Puzzle) – Settings Panel
    Layout: P2 (Sound full + Guide) via GameSettingsBuilder
    Schwierigkeits-Info als zweite Guide-Sektion
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings
local UI = ArcadiaNexus.UI

local function BuildSlidingPuzzleSettingsPanel(parent)
    local S = ArcadiaNexus.SLP_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("MOSAICOFAZEROTH")
    local sections = {
        GS.GuideSection(nil, L, {
            "guide_1", "guide_2", "guide_3",
            "guide_4", "guide_5", "guide_6", "guide_7", "guide_8",
        }),
        GS.GuideSection(L.box_difficulty, L, {
            "diff_info_1", "diff_info_2", "diff_info_3", "diff_info_4",
        }, 15),
    }
    local guide = { sections = sections }
    local measured = GS.MeasureGuide(parent, sections)
    if measured then
        guide.minHeight = measured
        if GS.ComputeGuideBoxHeight(guide) > measured then guide.fitContent = true end
    end

    GS.BuildSoundVisualGuide(parent, {
        settings  = S,
        locale    = L,
        layout    = "noTheme",
        sound = {
            masterLabel = L.sound_enabled,
            rowSpacing  = 28,
            items = {
                { key = "soundOnMove",   label = L.sound_move   },
                { key = "soundOnLoosen", label = L.sound_loosen },
                { key = "soundOnWin",    label = L.sound_win    },
            },
        },
        visuals = { title=L.box_visuals, items={{key="showNumbers",label=L.show_numbers}} },
        guide = guide,
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["MOSAICOFAZEROTH"] = BuildSlidingPuzzleSettingsPanel

--[[
    Chess – Settings Panel
    Layout: Sound | Figuren-Übersicht + Anleitung (KI)
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Chess\\assets\\"

-- Bildname (che_<name>_w hell, …_b dunkel) und zugleich Textschlüssel: piece_<name>, piece_<name>_desc
local PIECES = { "king", "queen", "rook", "knight", "pawn" }

local ICON_SIZE = 40
local ROW_H     = 52

local function BuildChessSettingsPanel(parent)
    local S = ArcadiaNexus.Chess_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable("CHESS")

    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "standard",
        sound = {
            masterLabel = L.sound_enabled,
            rowSpacing  = 26,
            items = {
                { key = "soundOnMove",         label = L.sound_move          },
                { key = "soundOnCaptureEnemy", label = L.sound_capture_enemy },
                { key = "soundOnCaptureOwn",   label = L.sound_capture_own   },
                { key = "soundOnCheck",        label = L.sound_check         },
                { key = "soundOnWin",          label = L.sound_win           },
                { key = "soundOnLoss",         label = L.sound_loss          },
                { key = "soundOnDraw",         label = L.sound_draw          },
            },
        },
        theme = {
            title     = L.box_legend,
            minHeight = 280,
            build = function(cA, innerW, _settings, yOff, measureOnly)
                local h = #PIECES * ROW_H
                if measureOnly then return h end

                for i, name in ipairs(PIECES) do
                    local rowY = (yOff or 0) + (i - 1) * ROW_H

                    for side, army in ipairs({ "_w", "_b" }) do
                        local icon = cA:CreateTexture(nil, "ARTWORK")
                        icon:SetSize(ICON_SIZE, ICON_SIZE)
                        icon:SetPoint("TOPLEFT", cA, "TOPLEFT", (side - 1) * ICON_SIZE, -rowY)
                        icon:SetTexture(ASSET .. "che_" .. name .. army, "CLAMP", "CLAMP", "TRILINEAR")
                    end

                    local nameFS = cA:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    nameFS:SetPoint("TOPLEFT", cA, "TOPLEFT", ICON_SIZE * 2 + 10, -rowY)
                    nameFS:SetText("|cffffff00" .. L["piece_" .. name] .. "|r")

                    local descFS = cA:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    descFS:SetPoint("TOPLEFT", cA, "TOPLEFT", ICON_SIZE * 2 + 10, -(rowY + 16))
                    descFS:SetWidth(innerW - ICON_SIZE * 2 - 20)
                    descFS:SetText(L["piece_" .. name .. "_desc"])
                    descFS:SetTextColor(0.80, 0.75, 0.60)
                    descFS:SetJustifyH("LEFT")
                end
                return h
            end,
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, {
                    "guide_1", "guide_2", "guide_3", "guide_4", "guide_5",
                }),
                GS.GuideSection(L.box_ki, L, {
                    "info_classic_title", "info_classic_text", "info_classic_text2",
                    "info_pro_title", "info_pro_text1", "info_pro_text2",
                    "info_insane_title", "info_insane_text1", "info_insane_text2",
                    "info_diff_hint",
                }, 15),
            },
        },
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["CHESS"] = BuildChessSettingsPanel

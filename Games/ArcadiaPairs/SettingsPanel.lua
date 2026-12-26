--[[
    Gaming Hub – Arcadia Pairs (Memory)
    Games/ArcadiaPairs/SettingsPanel.lua
    Layout: P1 (Sound | Theme + Guide) via GameSettingsBuilder
]]

local ArcadiaNexus = _G.ArcadiaNexus
local GS = ArcadiaNexus.GameSettings
local UI = ArcadiaNexus.UI

local PREVIEWS = 6

--- Kleine Karte: Grundbild, darüber auf Wunsch ein Motiv.
local function CreateCardPreview(parent, x, y, size, withMotif)
    local card = parent:CreateTexture(nil, "ARTWORK", nil, 0)
    card:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    card:SetSize(size, size)
    if not withMotif then return card end
    local motif = parent:CreateTexture(nil, "ARTWORK", nil, 1)
    motif:SetAllPoints(card)
    return card, motif
end

local function BuildArcadiaPairsSettingsPanel(parent)
    local S  = ArcadiaNexus.AP_Settings
    local SR = ArcadiaNexus.AP_SymbolResolver
    if not S or not SR then return end
    local L = ArcadiaNexus.GetLocaleTable("ARCADIAPAIRS")

    local backPreviewTex, themePreviewTexs = nil, {}

    local deckOpts = {}
    for _, d in ipairs(S:GetDeckList()) do
        deckOpts[#deckOpts + 1] = { key = d.key, label = d.name }
    end

    local backOpts = {}
    for _, mode in ipairs({ "AUTO", "ALLIANCE", "HORDE", "NEUTRAL" }) do
        backOpts[#backOpts + 1] = { key = mode, label = L["back_" .. mode:lower()] }
    end

    local function UpdateBackPreview()
        if not backPreviewTex then return end
        backPreviewTex:SetTexture(SR:GetCardBack(S:GetAll()))
    end

    local function UpdateThemePreview()
        local deck = ArcadiaNexus.AP_Logic:GetDeckIcons(S:Get("theme"))
        for i, tex in ipairs(themePreviewTexs) do
            tex:SetTexture(SR:GetMotif(deck[i]))
        end
    end

    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "standard",
        sound = {
            masterLabel = L.sound_enabled,
            rowSpacing  = 28,
            items = {
                { key = "soundOnFlip",     label = L.sound_flip     },
                { key = "soundOnMatch",    label = L.sound_match    },
                { key = "soundOnMismatch", label = L.sound_mismatch },
                { key = "soundOnWin",      label = L.sound_win      },
                { key = "soundOnLose",     label = L.sound_lose     },
            },
        },
        theme = {
            minHeight = 255,
            dropdown = {
                label   = L.label_theme_deck,
                key     = "theme",
                options = deckOpts,
                onChange = function()
                    UpdateThemePreview()
                end,
            },
            build = function(c, w, _settings, yOff, measureOnly)
                if measureOnly then return 148 end

                local backGet = function() return S:Get("cardBackMode") end
                local backDD = UI.CreateSimpleDropdown(c, 0, yOff + 4, w - UI.PAD * 2 - 24, L.label_card_back,
                    backOpts,
                    backGet,
                    function(key)
                        S:Set("cardBackMode", key)
                        UpdateBackPreview()
                    end
                )
                if GS.TrackDropdown then
                    GS.TrackDropdown(c, backDD, backGet, function()
                        UpdateBackPreview()
                    end)
                end

                local backLbl = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                backLbl:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(yOff + 56))
                backLbl:SetText(L.label_back_prev)
                backLbl:SetTextColor(0.75, 0.70, 0.55)

                backPreviewTex = CreateCardPreview(c, 0, yOff + 68, 36)

                local themeLbl = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                themeLbl:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(yOff + 104))
                themeLbl:SetText(L.label_theme_prev)
                themeLbl:SetTextColor(0.75, 0.70, 0.55)

                for i = 1, PREVIEWS do
                    local card, motif = CreateCardPreview(c, (i - 1) * 31, yOff + 117, 30, true)
                    card:SetTexture(SR.FRONT)
                    themePreviewTexs[i] = motif
                end

                UpdateBackPreview()
                UpdateThemePreview()
                return 148
            end,
            refresh = function()
                UpdateBackPreview()
                UpdateThemePreview()
            end,
        },
        guide = {
            sections = {
                GS.GuideSection(nil, L, {
                    "guide_goal", "guide_click", "guide_match",
                    "guide_miss", "guide_timer", "guide_hint", "guide_mp",
                }),
            },
        },
    })
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["ARCADIAPAIRS"] = BuildArcadiaPairsSettingsPanel

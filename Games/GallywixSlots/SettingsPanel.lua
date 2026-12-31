local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/SettingsPanel.lua
-- Settings-Panel von „Gallywix - Fistful of Fortune“ (GDD §13/§14, 02 §7): Sound (Hauptschalter + 4 Gruppen) |
-- Darstellung (reduzierte Bewegung, schnelle Walzen, Freidrehungen automatisch, Kommentare, Modell), Symboltabelle mit
-- denselben Symbolbildern wie auf den Walzen, Spielhilfe. Keine Einstellung ändert Ergebnis oder Wahrscheinlichkeit.

local GS = ArcadiaNexus.GameSettings

local ICON, ROW, COLS = 22, 26, 2
local ROWS = 6                       -- 11 Symbole in 2 Spalten

local function SymbolText(L, D, i, factor)
    if i > D.WIN_SYMBOLS then
        local bonus = (i == D.CLOCK and L.bonus_free) or (i == D.VAULT and L.bonus_vault) or L.bonus_dyn
        return string.format("%s  |cffaaaaaa%s: %s|r", L["sym_" .. i], L.label_bonus3, bonus)
    end
    local s = string.format("%s  |cffffd100%s|r", L["sym_" .. i], factor(D.THREE_Q[i]))
    if i <= D.COINS then s = s .. string.format("  |cffaaaaaa· %s|r", factor(D.PAIR_Q[i])) end
    return s
end

local function BuildGallywixSlotsSettingsPanel(parent)
    local S, R, D = ArcadiaNexus.GWS_Settings, ArcadiaNexus.GWS_Renderer, ArcadiaNexus.GWS_Data
    if not S or not R or not D or not R.FactorText then return end
    local CFG = R.CFG
    local L = ArcadiaNexus.GetLocaleTable("GALLYWIXSLOTS")
    local tableH = 18 + ROWS * ROW + 4

    local sections = {
        GS.GuideSection(nil, L, { "guide_goal", "guide_bet", "guide_lines", "guide_strike", "guide_rule",
            "guide_bonus", "guide_bankrupt", "guide_keys", "guide_fair" }),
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
                { key = "soundLever",  label = L.sound_lever },
                { key = "soundBet",    label = L.sound_bet },
                { key = "soundReels",  label = L.sound_reels },
                { key = "soundStrike", label = L.sound_strike },
                { key = "soundWin",    label = L.sound_win },
                { key = "soundBonus",  label = L.sound_bonus },
                { key = "soundResult", label = L.sound_result },
            },
        },
        visuals = {
            title = L.box_visuals,
            items = {
                { key = "reducedMotion",    label = L.lbl_reduced_motion },
                { key = "fastReels",        label = L.lbl_fast_reels },
                { key = "autoFreeSpins",    label = L.lbl_auto_free },
                { key = "gallywixComments", label = L.lbl_comments },
                { key = "showModel",        label = L.lbl_show_model },
            },
        },
        theme = {
            title = L.box_symbols,
            build = function(c, w, _settings, y, measureOnly)
                if measureOnly then return tableH end
                local label = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                label:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -y)
                label:SetText(L.label_symbols)
                local colW = math.floor((w or 400) / COLS)
                for i = 1, #D.SYMBOLS do
                    local col, row = math.floor((i - 1) / ROWS), (i - 1) % ROWS
                    local f = CreateFrame("Frame", nil, c)
                    f:SetSize(colW, ICON)
                    f:SetPoint("TOPLEFT", c, "TOPLEFT", col * colW, -(y + 18 + row * ROW))
                    local icon = f:CreateTexture(nil, "ARTWORK")
                    icon:SetTexture(CFG.sym_prefix .. CFG.sym_files[i])
                    icon:SetSize(ICON, ICON)
                    icon:SetPoint("LEFT", f, "LEFT", 0, 0)
                    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    fs:SetPoint("LEFT", icon, "RIGHT", 6, 0)
                    fs:SetPoint("RIGHT", f, "RIGHT", -4, 0)
                    fs:SetJustifyH("LEFT")
                    fs:SetText(SymbolText(L, D, i, R.FactorText))
                end
                return tableH
            end,
        },
        guide = guide,
    })
    parent:HookScript("OnShow", function() GS.RefreshPanel(parent) end)
    GS.RefreshPanel(parent)
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders["GALLYWIXSLOTS"] = BuildGallywixSlotsSettingsPanel

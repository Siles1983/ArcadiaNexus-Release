local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/SettingsPanel.lua
-- Settings-Panel von Titan's Seal (docs/GDD/TitansSeal/06_Umsetzungsplan.md Schritt 2):
-- Sound | Darstellung (reduzierte Bewegung, Protokoll), Runenvorschau mit den Zuständen, Anleitung mit
-- Auswertungsbeispiel. Die Schwierigkeit liegt in der Steuerleiste. Zustände mit denselben Grafiken und Farben
-- wie am Runenring (TS_Renderer.CFG, Config.lua).

local GS = ArcadiaNexus.GameSettings

local CELL, GAP = 32, 6
-- Auswertungsbeispiel (02 §3.3): Code 1-2-2-4, Versuch 2-2-7-2 → Gelb, Grün, Rot, Rot.
-- Die letzte 2 ist rot, weil keine 2 mehr übrig ist. Marken rechnet TS_Logic, nicht das Panel.
local EXAMPLE_SECRET, EXAMPLE_GUESS = { 1, 2, 2, 4 }, { 2, 2, 7, 2 }
local PREVIEW_H = 22 + CELL + 26 + CELL + 18
local EXAMPLE_H = 2 * (CELL + 8) + 16

--- Ein Runenfeld wie am Runenring: Fassung (ts_socket), Zustandsrand (ts_socket_states) und Formmarke (ts_marks)
--- in der Zustandsfarbe. state: 0/1/2 (Logik-Marke), "select" (Auswahlrahmen) oder nil (leer).
local function Cell(c, x, y, rune, state, tooltip)
    local R = ArcadiaNexus.TS_Renderer
    local CFG = R.CFG
    local f = CreateFrame("Frame", nil, c)
    f:SetSize(CELL, CELL)
    f:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y)
    local socket = f:CreateTexture(nil, "BORDER")
    socket:SetTexture(CFG.media.socket)
    socket:SetAllPoints(f)
    f.icon = f:CreateTexture(nil, "ARTWORK", nil, 1)
    f.icon:SetPoint("CENTER")
    f.icon:SetSize(CELL * CFG.rune_size / CFG.socket_tex, CELL * CFG.rune_size / CFG.socket_tex)
    ArcadiaNexus.TS_Runes.Apply(f.icon, rune, "light")
    if f.icon.SetDesaturated then f.icon:SetDesaturated(CFG.rune_desaturate and true or false) end
    if state ~= nil then
        local col = state == "select" and CFG.color_select or R.MarkColor(state)
        f.rim = f:CreateTexture(nil, "ARTWORK")
        f.rim:SetAllPoints(f)
        R.SetCell(f.rim, CFG.media.socket_states, state == "select" and R.CELL_SELECT or R.MARK_CELL[state])
        f.rim:SetVertexColor(col[1], col[2], col[3], 1)
        if state ~= "select" then
            f.mark = f:CreateTexture(nil, "OVERLAY")
            f.mark:SetSize(CELL * 0.4, CELL * 0.4)
            f.mark:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 2, -2)
            R.SetCell(f.mark, CFG.media.marks, R.MARK_CELL[state])
            f.mark:SetVertexColor(col[1], col[2], col[3], 1)
        end
    end
    if tooltip then
        f:EnableMouse(true)
        f:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(tooltip[1])
            if tooltip[2] then GameTooltip:AddLine(tooltip[2], 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return f
end

local function Label(c, x, y, text, color)
    local fs = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", c, "TOPLEFT", x, -y)
    fs:SetText(text)
    local col = color or { 0.75, 0.70, 0.55 }
    fs:SetTextColor(col[1], col[2], col[3])
    return fs
end

local function BuildTitansSealSettingsPanel(parent)
    local S = ArcadiaNexus.TS_Settings
    if not S or not ArcadiaNexus.TS_Renderer or not ArcadiaNexus.TS_Logic then return end
    local L = ArcadiaNexus.GetLocaleTable("TITANSSEAL")
    local Runes = ArcadiaNexus.TS_Runes

    local sections = {
        GS.GuideSection(nil, L, { "guide_goal", "guide_input", "guide_marks", "guide_locked", "guide_rules", "guide_score" }),
    }
    local guide = {
        sections = sections,
        build = function(c, y, measureOnly)
            if measureOnly then return EXAMPLE_H end
            local marks = ArcadiaNexus.TS_Logic:EvaluatePositions(EXAMPLE_SECRET, EXAMPLE_GUESS, #EXAMPLE_SECRET)
            local labelW = 110
            Label(c, 0, y + 8, L.example_secret)
            Label(c, 0, y + CELL + 16, L.example_guess)
            for i = 1, #EXAMPLE_SECRET do
                local x = labelW + (i - 1) * (CELL + GAP)
                Cell(c, x, y, EXAMPLE_SECRET[i], nil, { Runes.Name(EXAMPLE_SECRET[i]) })
                Cell(c, x, y + CELL + 8, EXAMPLE_GUESS[i], marks[i], { Runes.Name(EXAMPLE_GUESS[i]), L["mark_" .. marks[i]] })
            end
            local note = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            note:SetPoint("TOPLEFT", c, "TOPLEFT", labelW + 4 * (CELL + GAP) + 8, -(y + 4))
            note:SetPoint("RIGHT", c, "RIGHT", 0, 0)
            note:SetJustifyH("LEFT")
            note:SetText(L.example_note)
            note:SetTextColor(0.85, 0.80, 0.65)
            return EXAMPLE_H
        end,
    }
    local measured = GS.MeasureGuide(parent, sections, { start = 48 + EXAMPLE_H })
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
                { key = "soundOnPlace",  label = L.sound_place  },
                { key = "soundOnSubmit", label = L.sound_submit },
                { key = "soundOnSpin",   label = L.sound_spin   },
                { key = "soundOnWin",    label = L.sound_win    },
                { key = "soundOnLose",   label = L.sound_lose   },
            },
        },
        visuals = {
            title = L.box_visuals,
            items = {
                { key = "reducedMotion", label = L.lbl_reduced_motion },
                { key = "showLog",       label = L.lbl_show_log },
            },
        },
        theme = {
            title = L.box_runes,
            build = function(c, _w, _settings, y, measureOnly)
                if measureOnly then return PREVIEW_H end
                Label(c, 0, y, L.label_runes)
                for rune = 1, Runes.COUNT do
                    Cell(c, (rune - 1) * (CELL + GAP), y + 18, rune, nil, { Runes.Name(rune) })
                end
                local sy = y + 22 + CELL + 4
                Label(c, 0, sy, L.label_states)
                local states = {
                    { 2, L.state_green, L.mark_2 }, { 1, L.state_yellow, L.mark_1 },
                    { 0, L.state_red, L.mark_0 }, { "select", L.state_select, L.slot_hint },
                }
                local colW = 96
                for i, st in ipairs(states) do
                    local x = (i - 1) * colW
                    Cell(c, x, sy + 18, 4, st[1], { st[2], st[3] })
                    Label(c, x + CELL + 6, sy + 18 + 8, st[2], { 0.85, 0.80, 0.65 })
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
ArcadiaNexus.SettingsPanel._builders["TITANSSEAL"] = BuildTitansSealSettingsPanel

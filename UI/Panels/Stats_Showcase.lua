--[[
    ArcadiaNexus – Profil-Reiter: Präsentationsbox
    UI/Panels/Stats_Showcase.lua

    „Make It Yours“, Schritt 3 (docs/GDD/Arcadia Profile/01_GDD.md §5). Die vierte Box zeigt eine Belegung:
        - klassische Titelbox (Standard, gezeichnet in Stats_UI.lua)
        - Trophäenvitrine: 1 bis 3 enthüllte Trophäen; bei einer stehen die Angaben daneben, sonst im Tooltip
        - Erfolge und Bestleistungen (Stats_ShowcaseRows.lua): eine Zeile je Inhalt, bis zu vier
        - weitere aus der Registry (Core/ProfileShowcase.lua): links ein Bild, rechts Name und Zeilen
    Gewählt wird im Fenster „Inhalt“ (beim Anpassen) oder über „Auswählen“ in der noch leeren Box. Was es nicht mehr gibt,
    wird nicht gezeigt, bleibt aber gespeichert. Alles steht still: keine Bewegung, kein Timer.

    Abhängigkeiten: Stats_UI.lua (_DrawBox4), Stats_Customize.lua (Fenster, C.area), TrophyCase.lua, HubSettings_Kit.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI    = ArcadiaNexus.UI
local Stats = ArcadiaNexus.StatsUI
local Kit   = ArcadiaNexus.SettingsKit
local Look  = ArcadiaNexus.ProfileLookStore
local PSC   = ArcadiaNexus.ProfileShowcase
local TC    = UI.TrophyCase
local C     = Stats._customize

local CASE_W, CASE_GAP, TOP = 144, 10, 5   -- drei Vitrinen passen nebeneinander in die Box (473 × 204)
local ART     = 190                        -- Kantenlänge des Bilds
local TEXT_GAP = 18
local ROW_H, ROW_GAP, ICON, BOX_H = 46, 4, 36, 204   -- vier Zeilen füllen die Box (196 von 204)
local WINDOW_W, ROWS, LINE_H, LIST_Y = 380, 8, 24, 108
local ALL = "all"

local V = {}          -- Bedienelemente der Box (cases, rows, art, title, text, empty, pick) und des Fensters
Stats._showcase = V

local function L(key) return ArcadiaNexus.LocaleText("UI", key) end

-- ============================================================
-- BELEGUNGEN DES HUBS
-- ============================================================

ArcadiaNexus.RegisterProfileShowcase({
    id = "titles", order = 10, locale = "UI", labelKey = "stats_case_titles", headerKey = "stats_header_titles",
})

local function RevealedTrophies()
    local CM, out = ArcadiaNexus.CollectionManager, {}
    for _, group in ipairs(CM:GetGroups()) do
        for _, trophy in ipairs(group.trophies) do
            if CM:GetState(trophy.id) == "revealed" then
                out[#out + 1] = { id = trophy.id, label = TC.Text(trophy, "title"), group = TC.GroupLabel(group.id), nr = trophy.nr }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.group ~= b.group then return a.group < b.group end
        return a.nr < b.nr
    end)
    return out
end

ArcadiaNexus.RegisterProfileShowcase({
    id = "trophies", order = 20, max = 3, locale = "UI",
    labelKey = "stats_case_trophies", emptyKey = "stats_case_trophies_empty", noneKey = "stats_case_trophies_none",
    list = RevealedTrophies,
    get = function(id)
        local CM = ArcadiaNexus.CollectionManager
        local trophy = CM:GetTrophy(id)
        if not trophy or CM:GetState(id) ~= "revealed" then return nil end
        return { title = TC.Text(trophy, "title"), trophy = trophy,
            lines = { TC.RarityText(trophy), TC.GroupLabel(trophy.group), TC.EarnedText(trophy) } }
    end,
})

-- ============================================================
-- STAND
-- ============================================================

--- Gewählte Belegung; ist sie unbekannt, die Titelbox.
local function CurrentKind()
    return PSC:GetById(Look.Get().showcase.kind) or PSC:GetById(Look.KIND)
end

--- Was davon gezeigt wird: { { id, item }, … }, höchstens info.max. Nicht mehr Vorhandenes fehlt.
local function Picked(info)
    local out = {}
    for _, id in ipairs(info.max and Look.GetPicks(info.id) or {}) do
        local item = #out < info.max and PSC:Get(info, id)
        if item then out[#out + 1] = { id = id, item = item } end
    end
    return out
end

-- ============================================================
-- BOX
-- ============================================================

local function CreateCase(parent)
    local tile = CreateFrame("Button", nil, parent)
    TC.AddBack(tile)
    UI.CreateGoldHover(tile, 3, 3, 3, 3)
    TC.AddArt(tile)
    tile:SetScript("OnClick", function(self) UI.Tabs.SetActive("COLLECTIONS", self._trophy.id) end)
    tile:SetScript("OnEnter", function(self)
        UI.ShowFrameTooltip(self, self._item.title, table.concat(self._item.lines, "\n") .. "\n|cff999999" .. L("stats_case_open_tt") .. "|r")
    end)
    tile:SetScript("OnLeave", UI.HideFrameTooltip)
    return tile
end

local function CreateRow(parent)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetHeight(ROW_H)
    row:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    row:SetBackdropColor(0, 0, 0, 0.35)
    Stats:_ThemedBorder(row, "inner")
    UI.CreateGoldHover(row, 3, 3, 3, 3)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON, ICON)
    row.icon:SetPoint("LEFT", row, "LEFT", 6, 0)
    row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.value:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    row.value:SetJustifyH("RIGHT")
    local function Line(font, y)
        local fs = row:CreateFontString(nil, "OVERLAY", font)
        fs:SetPoint("LEFT", row.icon, "RIGHT", 8, y)
        fs:SetPoint("RIGHT", row.value, "LEFT", -10, y)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        return fs
    end
    row.title, row.text = Line("GameFontNormal", 8), Line("GameFontHighlightSmall", -8)
    Stats:_Themed(function(colors) row.title:SetTextColor(unpack(colors.header)) end)
    row:SetScript("OnClick", function(self) self._item.open() end)
    row:SetScript("OnEnter", function(self)
        local item = self._item
        UI.ShowFrameTooltip(self, item.title, (item.tip and item.tip .. "\n" or "") .. item.lines[1]
            .. "\n|cff999999" .. L(item.openKey) .. "|r")
    end)
    row:SetScript("OnLeave", UI.HideFrameTooltip)
    return row
end

local function BuildBox(content)
    local root = CreateFrame("Frame", nil, content)
    root:SetAllPoints(content)
    V.root, V.cases, V.rows = root, {}, {}
    for i = 1, 3 do V.cases[i] = CreateCase(root) end
    for i = 1, 4 do V.rows[i] = CreateRow(root) end

    V.art = CreateFrame("Frame", nil, root, "BackdropTemplate")
    V.art:SetSize(ART, ART)
    V.art:SetPoint("TOPLEFT", root, "TOPLEFT", 8, -TOP)
    V.art:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    V.art:SetBackdropColor(0, 0, 0, 0.35)
    Stats:_ThemedBorder(V.art, "inner")
    V.art.tex = V.art:CreateTexture(nil, "ARTWORK")
    V.art.tex:SetPoint("TOPLEFT", 5, -5)
    V.art.tex:SetPoint("BOTTOMRIGHT", -5, 5)

    V.title = root:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    V.title:SetJustifyH("LEFT")
    Stats:_Themed(function(colors) V.title:SetTextColor(unpack(colors.header)) end)
    V.text = root:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    V.text:SetPoint("TOPLEFT", V.title, "BOTTOMLEFT", 0, -8)
    V.text:SetJustifyH("LEFT")
    V.text:SetSpacing(6)

    V.empty = root:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    V.empty:SetPoint("CENTER", root, "CENTER", 0, 18)
    V.empty:SetWidth(400)
    V.pick = Kit.Button(root, "stats_case_pick", nil, 120, nil, "stats_case_pick_tt")
    V.pick:SetPoint("TOP", V.empty, "BOTTOM", 0, -14)
    V.pick:SetScript("OnClick", function() Stats:_ToggleContent("showcase") end)
end

local function InnerWidth() return Stats._box4Frame:GetWidth() - 2 * UI.PAD end

--- Name und Zeilen rechts neben Bild oder Vitrine, ab x bis zum rechten Rand.
local function PlaceText(item, x)
    local w = InnerWidth() - x - 6
    V.title:ClearAllPoints()
    V.title:SetPoint("TOPLEFT", V.root, "TOPLEFT", x, -34)
    V.title:SetWidth(w)
    V.title:SetText(item.title)
    V.text:SetWidth(w)
    V.text:SetText(table.concat(item.lines or {}, "\n"))
end

--- Eine Zeile je Inhalt, als Block mittig in der Höhe.
local function DrawRows(picked)
    local h = #picked * ROW_H + (#picked - 1) * ROW_GAP
    local top = (BOX_H - h) / 2
    for i, row in ipairs(V.rows) do
        local item = picked[i] and picked[i].item
        row:SetShown(item ~= nil)
        if item then
            row._item = item
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", V.root, "TOPLEFT", 4, -(top + (i - 1) * (ROW_H + ROW_GAP)))
            row:SetPoint("RIGHT", V.root, "RIGHT", -4, 0)
            if item.icon then
                ArcadiaNexus.AchUI_H.ApplyAchievementIcon(row.icon, item.icon)
            else
                row.icon:SetTexture(item.logo)
                row.icon:SetTexCoord(0, 1, 0, 1)
            end
            row.title:SetText(item.title)
            row.text:SetText(item.lines[1])
            row.value:SetText(item.value)
        end
    end
end

--- Belegung zeichnen. Rückgabe: true, wenn die klassische Titelbox gefragt ist (Stats_UI.lua zeichnet sie).
function Stats:_DrawShowcase()
    local info = CurrentKind()
    self._box4Title:SetText(PSC:Text(info, info.headerKey and "headerKey" or "labelKey"))
    if not V.root then BuildBox(self._box4Content) end
    V.root:SetShown(info.max ~= nil)
    if not info.max then return true end

    local picked = Picked(info)
    local first = picked[1] and picked[1].item
    local cases = first and first.trophy and #picked or 0
    local left = (InnerWidth() - cases * CASE_W - (cases - 1) * CASE_GAP) / 2
    if cases == 1 then left = 8 end
    for i, tile in ipairs(V.cases) do
        tile:SetShown(i <= cases)
        if i <= cases then
            tile._item = picked[i].item
            TC.ShowStill(tile, picked[i].item.trophy, CASE_W)
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", V.root, "TOPLEFT", left + (i - 1) * (CASE_W + CASE_GAP), -TOP)
        end
    end
    DrawRows(info.rows and picked or {})
    local art = first ~= nil and cases == 0 and not info.rows
    V.art:SetShown(art)
    if art then V.art.tex:SetTexture(first.art) end

    local single = first ~= nil and #picked == 1 and not info.rows
    V.title:SetShown(single)
    V.text:SetShown(single)
    if single then PlaceText(first, 8 + (cases == 1 and CASE_W or ART) + TEXT_GAP) end

    V.empty:SetShown(first == nil)
    local any = first == nil and #PSC:List(info) > 0
    if first == nil then V.empty:SetText(PSC:Text(info, any and "emptyKey" or "noneKey")) end
    V.pick:SetShown(any)
    return false
end

-- ============================================================
-- FENSTER „INHALT“: Belegung und Auswahl
-- ============================================================

--- Einträge nach dem Filter. Füllt nebenbei die Auswahl des Filters; verschwindet die gewählte Gruppe, gilt wieder „Alle“.
local function Filtered(list)
    wipe(V.groups)
    V.groups[1] = { key = ALL, label = L("stats_case_all") }
    local seen = {}
    for _, entry in ipairs(list) do
        if entry.group and not seen[entry.group] then
            seen[entry.group] = true
            V.groups[#V.groups + 1] = { key = entry.group, label = entry.group }
        end
    end
    if not seen[V.group] then V.group = ALL end
    if V.group == ALL then return list end
    local out = {}
    for _, entry in ipairs(list) do if entry.group == V.group then out[#out + 1] = entry end end
    return out
end

local function RefreshWindow()
    local info = CurrentKind()
    local list = PSC:List(info)
    local filtered, picked, on = Filtered(list), Picked(info), {}
    for _, p in ipairs(picked) do on[p.id] = true end
    V.kind.RefreshDisplay()
    V.group_dd.RefreshDisplay()
    local grouped = #V.groups > 2
    V.group_dd:SetShown(grouped)
    V.groupLabel:SetShown(grouped)
    V.count:SetShown(#list > 0)
    V.count:SetText(L("stats_case_count"):format(#picked, info.max or 0))

    local pages = math.max(1, math.ceil(#filtered / ROWS))
    V.page = math.max(1, math.min(V.page, pages))
    for i, cb in ipairs(V.checks) do
        local entry = filtered[(V.page - 1) * ROWS + i]
        cb.entry = entry and entry.id
        cb:SetShown(entry ~= nil)
        if entry then
            local group = entry.group and V.group == ALL and not info.groupInLabel and "  |cff999999" .. entry.group .. "|r" or ""
            cb._label:SetText(entry.label .. group)
            UI.SetCheckboxValue(cb, on[entry.id] == true)
        end
    end
    local paged = #list > ROWS -- nach der ganzen Liste, damit das Fenster beim Filtern nicht springt
    for _, f in ipairs({ V.prev, V.next, V.pageFS }) do f:SetShown(paged) end
    V.pageFS:SetText(L("hubsettings_history_page"):format(V.page, pages))
    V.prev:SetEnabled(V.page > 1)
    V.next:SetEnabled(V.page < pages)

    V.note:SetShown(#list == 0)
    V.note:SetText(info.max and PSC:Text(info, "noneKey") or L("stats_case_titles_note"))
    local listH = #list == 0 and 40 or math.min(ROWS, #list) * LINE_H + (paged and 32 or 0)
    V.window:SetHeight((#list == 0 and LIST_Y - 28 or LIST_Y) + listH + 66)
end

local function TogglePick(cb)
    local info, id = CurrentKind(), cb.entry
    local picks, want = Look.GetPicks(info.id), UI.GetCheckboxValue(cb)
    V.window.hint:SetText("")
    if not want then
        for i = #picks, 1, -1 do if picks[i] == id then table.remove(picks, i) end end
    elseif info.max == 1 then
        picks = { id }
    elseif #Picked(info) >= info.max then
        UI.SetCheckboxValue(cb, false)
        V.window.hint:SetText(L("stats_case_full"):format(info.max))
        return
    else
        picks[#picks + 1] = id
    end
    Look.SetPicks(info.id, picks, info.max == 1)
    Stats:_Rebuild()
    RefreshWindow()
end

local function Turn(step)
    V.page = V.page + step
    V.window.hint:SetText("")
    RefreshWindow()
end

local function Label(f, key, y)
    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -y)
    fs:SetText(L(key))
    return fs
end

--- Wird von Stats:_BuildCustomize gerufen.
function Stats:_BuildShowcaseWindow(p)
    local f = C.MakeWindow(p)
    f:SetWidth(WINDOW_W)
    f.title:SetText(L("stats_custom_title_showcase"))
    V.window, V.groups, V.group, V.page, V.checks = f, {}, ALL, 1, {}

    Label(f, "stats_case_kind", 46)
    local kinds = {}
    for i, info in ipairs(PSC:GetAll()) do kinds[i] = { key = info.id, label = PSC:Text(info, "labelKey") } end
    V.kind = Kit.Dropdown(f, 200, kinds, function() return CurrentKind().id end, function(id)
        Look.SetShowcase(id)
        V.page, V.group = 1, ALL
        f.hint:SetText("")
        Stats:_Rebuild()
        RefreshWindow()
    end, "stats_case_kind", "stats_case_kind_tt")
    V.kind:ClearAllPoints()
    V.kind:SetPoint("TOPLEFT", f, "TOPLEFT", 120, -38)

    V.groupLabel = Label(f, "stats_case_filter", 80)
    V.group_dd = Kit.Dropdown(f, 200, V.groups, function() return V.group end, function(group)
        V.page, V.group = 1, group
        RefreshWindow()
    end, "stats_case_filter", "stats_case_filter_tt")
    V.group_dd.maxMenuHeight = 300 -- bis zu ein Eintrag je Spiel
    V.group_dd:ClearAllPoints()
    V.group_dd:SetPoint("TOPLEFT", f, "TOPLEFT", 120, -72)
    V.count = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    V.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -20, -80)

    for i = 1, ROWS do
        local cb = Kit.StyleCheckbox(UI.CreateCheckbox(f, "", 16, LIST_Y + (i - 1) * LINE_H))
        cb._label:SetWidth(WINDOW_W - 66)
        cb._label:SetJustifyH("LEFT")
        cb._label:SetWordWrap(false)
        cb:SetScript("OnClick", TogglePick)
        V.checks[i] = cb
    end
    V.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    V.note:SetPoint("TOP", f, "TOP", 0, -84)
    V.note:SetWidth(WINDOW_W - 50)

    V.pageFS = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    V.pageFS:SetPoint("TOP", f, "TOP", 0, -(LIST_Y + ROWS * LINE_H + 9))
    V.prev = Kit.Tooltip(UI.CreatePanelButton(f, "<", 32), "hubsettings_history_prev", "stats_case_prev_tt")
    V.prev:SetPoint("RIGHT", V.pageFS, "LEFT", -12, 0)
    V.prev:SetScript("OnClick", function() Turn(-1) end)
    V.next = Kit.Tooltip(UI.CreatePanelButton(f, ">", 32), "hubsettings_history_next", "stats_case_next_tt")
    V.next:SetPoint("LEFT", V.pageFS, "RIGHT", 12, 0)
    V.next:SetScript("OnClick", function() Turn(1) end)
    f._padStart = V.kind
end

function Stats:_OpenShowcaseWindow()
    V.page, V.group = 1, ALL
    V.window.hint:SetText("")
    RefreshWindow()
    C.PlaceWindow(V.window, "showcase")
    V.window:Show()
end

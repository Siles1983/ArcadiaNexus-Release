--[[
    Gaming Hub
    UI/Leaderboard_UI.lua
    Version: 4.0.0

    Generischer Score-View-Renderer für das Leaderboard.
    Layout und Metriken kommen aus LeaderboardRegistry (RegisterLeaderboard).
    Wird aufgerufen via ArcadiaNexus.LB.ShowGame(gameId)

    Gliederung nach Modus (PLAN_BESTENLISTE_REITER): globale Kästen oben, dann je Modus ein aufklappbarer Kopf
    mit seinen Kästen (LR.GetVariantBlocks). Ein Spiel mit nur einem Modus zeigt die Kästen ohne Kopf.
    Klappzustand nur im Speicher: LB.IsExpanded / LB.SetExpanded / LB.ExpandAll; optionale Gruppen
    (RegisterLeaderboard{ groups }) über LB.IsGroupExpanded / LB.SetGroupExpanded.

    Aussehen wie das Statistikfenster der WoW-Erfolge (Siles, 2026-12-17): rote Balken (Gruppe, Modus, Kasten ohne
    Modus-Kopf) und abwechselnd getönte Zeilen aus UI-Achievement-Stat-Buttons auf dem Pergament des Fensters.
    TexCoords, Höhen und Wertfarbe stammen aus Blizzards AchievementStatTemplate. Alle Werte haben dieselbe Farbe.
    Nur die Top 3 sind Gold/Silber/Bronze; `valueColor` aus den Schemas wird hier darum nicht ausgewertet.
    Das Spiel-Logo liegt als blasses Wasserzeichen fest auf dem Pergament, hinter Balken und Zeilen.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local LR = ArcadiaNexus.LeaderboardRegistry

local function L(key, gameId)
    if gameId and ArcadiaNexus.GetLocaleTable then
        local gameTbl = ArcadiaNexus.GetLocaleTable(gameId)
        local gv = gameTbl and gameTbl[key]
        if gv and gv ~= "" and gv ~= key and gv ~= ("[" .. key .. "]") then
            return gv
        end
    end
    local tbl = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("UI")
    return (tbl and tbl[key]) or key
end

-- ============================================================
-- Layout Konstanten
-- ============================================================

local ROW_HEIGHT     = 24
local SUBTITLE_HEIGHT = 22
local HEADER_HEIGHT  = 24
local HEADER_GAP     = 2
local BLOCK_GAP      = 4   -- unter den Zeilen eines offenen Modus bzw. am Ende einer offenen Gruppe
local MEMBER_INDENT  = 20  -- Texteinzug eines Modus in einer Gruppe; die Balken selbst laufen über die volle Breite
local ROW_INDENT     = 10
local TOOLBAR_HEIGHT = 22
local PAD            = 8

local TEX_STATS    = "Interface\\AchievementFrame\\UI-Achievement-Stat-Buttons"
local EMPTY_VALUE  = "--"
-- Wasserzeichen: Anzeigegröße (Quelle 512×512) und Deckkraft. Höher = kräftiger, aber Zeilen schlechter lesbar.
local LOGO_SIZE  = 400
local LOGO_ALPHA = 0.5

local RANK_COLORS = {
    [1] = { 1.00, 0.82, 0.00 },
    [2] = { 0.90, 0.90, 0.92 },
    [3] = { 0.95, 0.65, 0.38 },
}
local VALUE_COLOR = { 1.00, 0.97, 0.60 }
local TITLE_COLOR = { 1.00, 0.82, 0.00 }
local EMPTY_COLOR = { 0.66, 0.58, 0.44 }

-- ============================================================
-- Score-View Renderer
-- ============================================================

local LB = {}
ArcadiaNexus.LB = LB

local _panel         = nil
local _scroll        = nil
local _scrollChild   = nil
local _sectionBoxPool = nil
local _headerPool    = nil
local _logo          = nil
local _shownGame     = nil
-- Klappzustand je Spiel, nur im Speicher bis /reload (E-BR3; leaderboardUIState ist bewusst entfernt).
-- [gameId] = { touched = bool, open = { [variantId] = true } }. Solange `touched` fehlt, gilt der Standard (E-BR2).
local _state         = {}

local function GetPanel()
    if _panel then return _panel end
    _panel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetScoreboardPanel and
             ArcadiaNexus.UI.Hub.GetScoreboardPanel()
    return _panel
end

local function EnsureScrollFrame()
    if _scroll then return _scrollChild end

    local panel = GetPanel()
    if not panel then return nil end

    local sf = CreateFrame("ScrollFrame", "ArcadiaNexus_LBScoreScroll", panel)
    sf:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6)
    sf:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -26, 6)
    _scroll = sf

    if ArcadiaNexus.UI.CreateNexusScrollbar then
        ArcadiaNexus.UI.CreateNexusScrollbar(sf, panel)
    end

    local sc = CreateFrame("Frame", "ArcadiaNexus_LBScoreScrollChild", sf)
    sc:SetWidth(sf:GetWidth() or 600)
    sc:SetHeight(1)
    sf:SetScrollChild(sc)
    _scrollChild = sc

    sf:SetScript("OnSizeChanged", function(self, w)
        if _scrollChild then
            _scrollChild:SetWidth(math.max((w or self:GetWidth() or 0) - 2, 10))
        end
    end)

    -- Pergament über die ganze Inhaltsfläche, auch über den Streifen oberhalb des Panels. Die Textur gehört dem
    -- Panel und verschwindet darum mit dem Reiter.
    ArcadiaNexus.UI.CreateHubBackground(panel, panel:GetParent())

    _logo = panel:CreateTexture(nil, "BACKGROUND", nil, -7)
    _logo:SetSize(LOGO_SIZE, LOGO_SIZE)
    _logo:SetPoint("CENTER", sf, "CENTER", 0, 0)
    _logo:SetAlpha(LOGO_ALPHA)
    _logo:Hide()
    return sc
end

local function ApplyGameLogo(gameId)
    local GR = ArcadiaNexus.GameRegistry
    local path = GR and GR.GetLogo and GR.GetLogo(gameId)
    if path and path ~= "" then
        _logo:SetTexture(path)
        _logo:Show()
    else
        _logo:Hide()
    end
end

local function SetColor(region, c)
    region:SetTextColor(c[1], c[2], c[3])
end

local function ResetBoxRegions(box)
    for _, row in ipairs(box._rows) do
        row.bg:Hide()
        row.label:Hide()
        row.value:Hide()
        row.label:SetText("")
        row.value:SetText("")
    end
    box._usedRows = 0
    box._title:Hide()
    box._title:SetText("")
    box._title:ClearAllPoints()
    for _, part in ipairs(box._bar) do part:Hide() end
end

--- Nächste Zeile des Kastens (Hintergrund, Name links, Wert rechts); Zeilen werden wiederverwendet.
local function AcquireRow(box)
    box._usedRows = box._usedRows + 1
    local row = box._rows[box._usedRows]
    if not row then
        row = {
            bg    = box:CreateTexture(nil, "BACKGROUND"),
            label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight"),
            value = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight"),
        }
        row.bg:SetTexture(TEX_STATS)
        row.bg:SetHeight(ROW_HEIGHT)
        row.label:SetJustifyH("LEFT")
        row.value:SetJustifyH("RIGHT")
        row.value:SetPoint("RIGHT", row.bg, "RIGHT", -ROW_INDENT, 0)
        box._rows[box._usedRows] = row
    end
    row.bg:Show()
    row.label:Show()
    row.value:Show()
    return row
end

local function CreateSectionBoxPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "Leaderboard.SectionBoxes",
        create = function(poolParent)
            poolParentRef = poolParent
            local box = CreateFrame("Frame", nil, poolParent)
            box._bar      = ArcadiaNexus.UI.CreateRedBar(box)
            box._title    = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            box._rows     = {}
            box._usedRows = 0
            return box
        end,
        onRelease = function(box)
            ResetBoxRegions(box)
            box:Hide()
            box:ClearAllPoints()
            if poolParentRef then box:SetParent(poolParentRef) end
        end,
    })
end

local function EnsureSectionBoxPool()
    if not _sectionBoxPool then _sectionBoxPool = CreateSectionBoxPool() end
end

local function ClearView()
    if _sectionBoxPool then _sectionBoxPool:ReleaseAll() end
    if _headerPool then _headerPool:ReleaseAll() end
    if LB._toggleAllBtn then LB._toggleAllBtn:Hide(); LB._toggleAllBtn._gameId = nil end
    -- Reset-Knopf gehört zum gerade gezeigten Spiel; ShowGame blendet ihn bei Bedarf neu ein. Ohne das blieb er
    -- bei einem Spiel ohne Schema sichtbar und hätte das vorher gezeigte Spiel zurückgesetzt (PLAN_AUDIT_2026-11-22, U-06).
    if LB._resetBtn then LB._resetBtn:Hide(); LB._resetBtn._gameId = nil end
    if _scrollChild then
        _scrollChild:SetHeight(1)
        if _scroll then _scroll:SetVerticalScroll(0) end
    end
end

local function MakeBox(parent, yOffset)
    EnsureSectionBoxPool()
    local box = _sectionBoxPool:Acquire({})
    box:SetParent(parent)
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT",  parent, "TOPLEFT",  PAD,  -yOffset)
    box:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -PAD, -yOffset)
    local parentLevel = (parent.GetFrameLevel and parent:GetFrameLevel()) or 1
    box:SetFrameLevel(parentLevel + 3)
    ResetBoxRegions(box)
    box:Show()
    return box
end

local function GetScoreEntry(SM, gameId, diffId)
    if diffId == "_global" then
        local entries = SM.GetAllEntries and SM:GetAllEntries(gameId) or {}
        if LR and LR.MergeEntries then
            return LR.MergeEntries(entries)
        end
        return entries[1] or {}
    end
    local diff = (diffId ~= "default") and diffId or nil
    return SM:GetScores(gameId, diff)
end

-- ── Zeilen ──────────────────────────────────────────────────
-- `view` = { box, y, stripe, indent }: Zeichenstand eines Kastens. `stripe` zählt die Zeilen für die Tönung.

local function AddRow(view, labelText, valueText, color)
    local row = AcquireRow(view.box)
    row.bg:ClearAllPoints()
    row.bg:SetPoint("TOPLEFT",  view.box, "TOPLEFT",  0, -view.y)
    row.bg:SetPoint("TOPRIGHT", view.box, "TOPRIGHT", 0, -view.y)
    view.stripe = view.stripe + 1
    if view.stripe % 2 == 1 then
        row.bg:SetTexCoord(0, 1, 0.1875, 0.3671875)
        row.bg:SetBlendMode("BLEND")
        row.bg:SetAlpha(1)
    else
        row.bg:SetTexCoord(0, 1, 0.375, 0.5390625)
        row.bg:SetBlendMode("ADD")
        row.bg:SetAlpha(0.5)
    end
    row.label:ClearAllPoints()
    row.label:SetPoint("LEFT", row.bg, "LEFT", ROW_INDENT + view.indent, 0)
    row.label:SetText(labelText)
    row.value:SetText(valueText or EMPTY_VALUE)
    SetColor(row.value, color or VALUE_COLOR)
    view.y = view.y + ROW_HEIGHT
end

local function RenderTopScores(view, section, entry)
    local hs = entry[section.field or "highscores"] or {}
    for rank = 1, section.count or 3 do
        local text
        if hs[rank] then
            local value = section.resultField and hs[rank].value or hs[rank]
            text = LR.FormatValue(value, { format = section.format or "score" })
        end
        AddRow(view, string.format("#%d", rank), text, text and RANK_COLORS[rank])
    end
end

local function RenderStats(view, section, entry, gameId)
    for _, row in ipairs(section.rows or {}) do
        if not row.hideIfEmpty or LR.HasAnyData(entry, row) then
            AddRow(view, L(row.labelKey or row.id or "", gameId), LR.FormatValue(LR.ResolveRowValue(entry, row), row))
        end
    end
end

local function UpdateScrollbar(contentHeight)
    if not _scroll or not _scroll.ScrollBar then return end
    local viewHeight = _scroll:GetHeight()
    _scroll.ScrollBar.visibleExtentPercentage = viewHeight / contentHeight

    local show = contentHeight > viewHeight
    if show then
        _scroll.ScrollBar:Show()
        if _scroll.ScrollBar.Track then _scroll.ScrollBar.Track:Show() end
        if _scroll.ScrollBar.TrackBG then _scroll.ScrollBar.TrackBG:Show() end
    else
        _scroll.ScrollBar:Hide()
        if _scroll.ScrollBar.Track then _scroll.ScrollBar.Track:Hide() end
        if _scroll.ScrollBar.TrackBG then _scroll.ScrollBar.TrackBG:Hide() end
    end
end

-- ============================================================
-- Zurücksetzen der Bestenliste eines Spiels (persistentes Skelett, ein Button)
-- ============================================================

function LB._EnsureResetButton(parent)
    if LB._resetBtn then return LB._resetBtn end
    local UI = ArcadiaNexus.UI
    if not (UI and UI.CreateButton) then return nil end
    local btn = UI.CreateButton(parent, L("lb_reset_btn"), 200, 24)
    btn:SetScript("OnEnter", function(self)
        UI.ShowFrameTooltip(self, L("lb_reset_btn"), L("lb_reset_btn_tt"))
    end)
    btn:SetScript("OnLeave", function() UI.HideFrameTooltip() end)
    btn:SetScript("OnClick", function(self)
        local gameId = self._gameId
        local panel = GetPanel()
        if not gameId or not panel then return end
        local GR = ArcadiaNexus.GameRegistry
        local name = GR and GR.GetLabel and GR.GetLabel(gameId) or gameId
        UI.ShowChoicePopup({
            parent = panel,
            title  = L("lb_reset_title"),
            body   = string.format(L("lb_reset_body"), tostring(name)),
            buttons = {
                { label = L("btn_confirm"), onClick = function()
                    UI.HideChoicePopup(panel)
                    if ArcadiaNexus.StatsStore.ResetGameLeaderboard(gameId) then LB.ShowGame(gameId) end
                end },
                { label = L("btn_cancel"), onClick = function() UI.HideChoicePopup(panel) end },
            },
        })
    end)
    btn:Hide()
    LB._resetBtn = btn
    return btn
end

-- ============================================================
-- ShowGame — Haupt-Renderer
-- ============================================================

-- ============================================================
-- Modus-Abschnitte (PLAN_BESTENLISTE_REITER, E-BR1…E-BR6)
-- ============================================================

local function IsMeaningful(v)
    return v ~= nil and v ~= 0 and v ~= false and v ~= ""
end

local function SectionHasData(SM, gameId, section, diffId)
    local entry = GetScoreEntry(SM, gameId, diffId)
    if section.type == "top_scores" then
        return #(entry[section.field or "highscores"] or {}) > 0
    end
    for _, row in ipairs(section.rows or {}) do
        if IsMeaningful(LR.ResolveRowValue(entry, row)) then return true end
    end
    return false
end

local function BlockHasData(SM, gameId, block)
    for _, section in ipairs(block.sections) do
        if SectionHasData(SM, gameId, section, block.id) then return true end
    end
    return false
end

--- #1 der ersten Top-Liste des Modus als Text, sonst nil (E-BR6).
local function BlockSummary(SM, gameId, block)
    for _, section in ipairs(block.sections) do
        if section.type == "top_scores" then
            local hs = GetScoreEntry(SM, gameId, block.id)[section.field or "highscores"] or {}
            if not hs[1] then return nil end
            local value = section.resultField and hs[1].value or hs[1]
            return "#1  " .. tostring(LR.FormatValue(value, { format = section.format or "score" }))
        end
    end
    return nil
end

local function GetState(gameId)
    local st = _state[gameId]
    if not st then
        st = { open = {}, groups = {} }
        _state[gameId] = st
    end
    return st
end

--- Standard (E-BR2): solange der Spieler nichts geklappt hat, ist der erste Modus mit Daten offen (samt Gruppe).
local function ApplyDefaultState(SM, gameId, blocks)
    local st = GetState(gameId)
    if st.touched then return end
    st.open, st.groups = {}, {}
    for _, block in ipairs(blocks) do
        if BlockHasData(SM, gameId, block) then
            st.open[block.id] = true
            if block.group then st.groups[block.group] = true end
            return
        end
    end
end

local function Rerender(gameId)
    if _shownGame ~= gameId then return end
    local offset = _scroll and _scroll.GetVerticalScroll and _scroll:GetVerticalScroll()
    LB.ShowGame(gameId)
    if type(offset) == "number" and _scroll and _scrollChild then
        local maxOffset = math.max((_scrollChild:GetHeight() or 0) - (_scroll:GetHeight() or 0), 0)
        _scroll:SetVerticalScroll(math.min(offset, maxOffset))
    end
end

function LB.IsExpanded(gameId, variantId)
    local st = _state[gameId]
    return st and st.open[variantId] == true or false
end

function LB.SetExpanded(gameId, variantId, expanded)
    if not gameId or not variantId then return end
    local st = GetState(gameId)
    st.touched = true
    st.open[variantId] = expanded and true or nil
    Rerender(gameId)
end

function LB.IsGroupExpanded(gameId, groupId)
    local st = _state[gameId]
    return st and st.groups[groupId] == true or false
end

function LB.SetGroupExpanded(gameId, groupId, expanded)
    if not gameId or not groupId then return end
    local st = GetState(gameId)
    st.touched = true
    st.groups[groupId] = expanded and true or nil
    Rerender(gameId)
end

function LB.ExpandAll(gameId, expanded)
    if not gameId then return end
    local st = GetState(gameId)
    st.touched = true
    st.open, st.groups = {}, {}
    if expanded then
        for _, block in ipairs(LR.GetVariantBlocks(gameId).blocks) do
            st.open[block.id] = true
            if block.group then st.groups[block.group] = true end
        end
    end
    Rerender(gameId)
end

local function CreateHeaderPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "Leaderboard.VariantHeaders",
        create = function(poolParent)
            poolParentRef = poolParent
            local h = CreateFrame("Button", nil, poolParent)
            h._bar = ArcadiaNexus.UI.CreateRedBar(h)
            h._icon = h:CreateTexture(nil, "ARTWORK")
            h._icon:SetSize(14, 14)
            h._label = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            h._value = h:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            h._value:SetPoint("RIGHT", h, "RIGHT", -ROW_INDENT, 0)
            h._value:SetJustifyH("RIGHT")
            ArcadiaNexus.UI.CreateGoldHover(h, 3, 4, 3, 2)
            h:SetScript("OnClick", function(self)
                if not self._gameId then return end
                if self._groupId then
                    LB.SetGroupExpanded(self._gameId, self._groupId, not LB.IsGroupExpanded(self._gameId, self._groupId))
                elseif self._variantId then
                    LB.SetExpanded(self._gameId, self._variantId, not LB.IsExpanded(self._gameId, self._variantId))
                end
            end)
            h:SetScript("OnEnter", function(self)
                local UI = ArcadiaNexus.UI
                if UI.ShowFrameTooltip then UI.ShowFrameTooltip(self, self._label:GetText(), L("lb_toggle_tt")) end
            end)
            h:SetScript("OnLeave", function()
                local UI = ArcadiaNexus.UI
                if UI.HideFrameTooltip then UI.HideFrameTooltip() end
            end)
            return h
        end,
        onRelease = function(h)
            h:Hide()
            h:ClearAllPoints()
            h._gameId, h._variantId, h._groupId = nil, nil, nil
            if poolParentRef then h:SetParent(poolParentRef) end
        end,
    })
end

--- Kopf für einen Modus (`item` = Block) oder eine Gruppe (`item.isGroup`). Erste Ebene: Name groß in der Mitte wie
--- in WoW. Modus in einer Gruppe (`isMember`): schwächerer Balken, Name links eingerückt.
local function MakeHeader(parent, yOffset, isMember, gameId, item, labelKey, expanded, hasData, summary)
    if not _headerPool then _headerPool = CreateHeaderPool() end
    local h = _headerPool:Acquire({})
    h:SetParent(parent)
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT",  parent, "TOPLEFT",  PAD,  -yOffset)
    h:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -PAD, -yOffset)
    h:SetHeight(HEADER_HEIGHT)
    local parentLevel = (parent.GetFrameLevel and parent:GetFrameLevel()) or 1
    h:SetFrameLevel(parentLevel + 3)
    h._gameId = gameId
    if item.isGroup then
        h._groupId, h._variantId = item.id, nil
    else
        h._groupId, h._variantId = nil, item.id
    end
    for _, part in ipairs(h._bar) do part:SetAlpha(isMember and 0.6 or 1) end
    h._icon:ClearAllPoints()
    h._icon:SetPoint("LEFT", h, "LEFT", ROW_INDENT + (isMember and MEMBER_INDENT or 0), -1)
    ArcadiaNexus.UI.SetPlusMinus(h._icon, expanded)
    h._label:ClearAllPoints()
    if isMember then
        h._label:SetFontObject("GameFontNormal")
        h._label:SetPoint("LEFT", h._icon, "RIGHT", 6, 0)
    else
        h._label:SetFontObject("GameFontNormalLarge")
        h._label:SetPoint("CENTER", h, "CENTER", 0, -1)
    end
    h._label:SetText(L(labelKey, gameId))
    SetColor(h._label, hasData and TITLE_COLOR or EMPTY_COLOR)
    h._value:SetText(summary or (hasData and "" or EMPTY_VALUE))
    SetColor(h._value, summary and RANK_COLORS[1] or EMPTY_COLOR)
    h:Show()
    return h
end

function LB._EnsureToggleAllButton(parent)
    if LB._toggleAllBtn then return LB._toggleAllBtn end
    local UI = ArcadiaNexus.UI
    if not (UI and UI.CreateButton) then return nil end
    local btn = UI.CreateButton(parent, L("lb_expand_all"), 160, TOOLBAR_HEIGHT)
    btn:SetScript("OnClick", function(self)
        if self._gameId then LB.ExpandAll(self._gameId, not self._allOpen) end
    end)
    btn:Hide()
    LB._toggleAllBtn = btn
    return btn
end

--- Braucht eine Sektion unter einem Modus-Kopf einen eigenen Titel? Top-Listen immer. Statistik nicht, wenn sie allein
--- unter dem Kopf steht oder ihre einzige Zeile genauso heißt („Gespielt“ / „Gespielt“).
local function NeedsTitle(section, sections, gameId)
    if section.type ~= "stats" then return true end
    if #sections == 1 then return false end
    local rows = section.rows or {}
    return not (#rows == 1 and L(rows[1].labelKey or rows[1].id or "", gameId) == L(section.titleKey or "lb_played", gameId))
end

--- Die Sektionen einer Variante ab `yOff` zeichnen; gibt das neue yOff zurück.
--- `underHeader`: Die Zeilen gehören zum Modus-Kopf direkt darüber. Sonst bekommt jede Sektion einen eigenen Balken.
local function RenderSections(sc, gameId, sections, diffId, SM, yOff, underHeader, indent)
    local entry = GetScoreEntry(SM, gameId, diffId)
    local stripe = 0
    for _, section in ipairs(sections) do
        if not (section.hideIfEmpty and #(entry[section.field or "highscores"] or {}) == 0) then
            local box = MakeBox(sc, yOff)
            local view = { box = box, y = 0, stripe = stripe, indent = indent }
            local title = box._title
            if not underHeader then
                for _, part in ipairs(box._bar) do part:Show() end
                title:SetFontObject("GameFontNormalLarge")
                title:SetPoint("CENTER", box, "TOP", 0, -HEADER_HEIGHT / 2 - 1)
                view.y = HEADER_HEIGHT
            elseif NeedsTitle(section, sections, gameId) then
                title:SetFontObject("GameFontNormal")
                title:SetPoint("LEFT", box, "TOPLEFT", ROW_INDENT + indent, -SUBTITLE_HEIGHT / 2)
                view.y = SUBTITLE_HEIGHT
            end
            if view.y > 0 then
                title:SetText(L(section.titleKey or "lb_played", gameId))
                SetColor(title, TITLE_COLOR)
                title:Show()
                view.stripe = 0
            end

            if section.type == "top_scores" then
                RenderTopScores(view, section, entry)
            elseif section.type == "stats" then
                RenderStats(view, section, entry, gameId)
            end
            box:SetHeight(math.max(view.y, 1))
            stripe = view.stripe
            yOff = yOff + view.y + (underHeader and 0 or BLOCK_GAP)
        end
    end
    return yOff
end

function LB.ShowGame(gameId)
    local sc = EnsureScrollFrame()
    if not sc then return end

    ClearView()
    ApplyGameLogo(gameId)
    _shownGame = gameId

    local SM = ArcadiaNexus.ScoreManager
    if not SM then return end

    local schema = LR and LR.GetSchema(gameId)
    if not schema or not schema.sections or #schema.sections == 0 then
        local hint = MakeBox(sc, PAD)
        hint:SetHeight(60)
        local lbl = hint._title
        lbl:SetFontObject("GameFontNormal")
        lbl:SetPoint("CENTER", hint, "CENTER", 0, 0)
        lbl:SetText(L("lb_no_data"))
        SetColor(lbl, TITLE_COLOR)
        lbl:Show()
        sc:SetHeight(76)
        UpdateScrollbar(76)
        return
    end

    local yOff  = PAD
    local vb    = LR.GetVariantBlocks(gameId)

    -- Sektionen ohne Modus (scope = "global") stehen immer offen oben.
    if #vb.globals > 0 then
        yOff = RenderSections(sc, gameId, vb.globals, "_global", SM, yOff, false, 0)
    end

    if #vb.blocks == 1 then
        -- Ein Modus (E-BR4): kein Aufklappen, jede Sektion mit eigenem Balken.
        yOff = RenderSections(sc, gameId, vb.blocks[1].sections, vb.blocks[1].id, SM, yOff, false, 0) + PAD - BLOCK_GAP
    elseif #vb.blocks > 1 then
        ApplyDefaultState(SM, gameId, vb.blocks)
        local allOpen = true
        for _, block in ipairs(vb.blocks) do
            if not LB.IsExpanded(gameId, block.id) then allOpen = false end
            if block.group and not LB.IsGroupExpanded(gameId, block.group) then allOpen = false end
        end

        local toggleBtn = LB._EnsureToggleAllButton(sc)
        if toggleBtn then
            toggleBtn._gameId, toggleBtn._allOpen = gameId, allOpen
            toggleBtn:SetLabel(L(allOpen and "lb_collapse_all" or "lb_expand_all"))
            toggleBtn:ClearAllPoints()
            toggleBtn:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -PAD, -yOff)
            toggleBtn:Show()
            yOff = yOff + TOOLBAR_HEIGHT + PAD
        end

        -- Ein Modus: Kopf + bei offenem Zustand direkt darunter seine Zeilen.
        local function RenderBlock(block, isMember, labelKey)
            local expanded = LB.IsExpanded(gameId, block.id)
            local hasData = BlockHasData(SM, gameId, block)
            MakeHeader(sc, yOff, isMember, gameId, block, labelKey, expanded, hasData, BlockSummary(SM, gameId, block))
            yOff = yOff + HEADER_HEIGHT
            if expanded then
                yOff = RenderSections(sc, gameId, block.sections, block.id, SM, yOff, true, isMember and MEMBER_INDENT or 0)
                yOff = yOff + BLOCK_GAP
            else
                yOff = yOff + HEADER_GAP
            end
        end

        for _, item in ipairs(vb.items) do
            if item.isGroup then
                local expanded = LB.IsGroupExpanded(gameId, item.id)
                local hasData = false
                for _, block in ipairs(item.blocks) do
                    if BlockHasData(SM, gameId, block) then hasData = true; break end
                end
                MakeHeader(sc, yOff, false, gameId, item, item.labelKey, expanded, hasData, nil)
                yOff = yOff + HEADER_HEIGHT + HEADER_GAP
                if expanded then
                    for _, block in ipairs(item.blocks) do
                        RenderBlock(block, true, block.memberLabelKey or block.labelKey)
                    end
                    yOff = yOff + BLOCK_GAP
                end
            else
                RenderBlock(item, false, item.labelKey)
            end
        end
        yOff = yOff + PAD - HEADER_GAP
    end

    -- Bestenliste dieses Spiels zurücksetzen (Roadmap 1.5, Abschnitt 8): nur mit Einträgen, nicht im laufenden Spiel.
    local resetBtn = LB._EnsureResetButton(sc)
    local SS = ArcadiaNexus.StatsStore
    if resetBtn and SS and SS.HasGameLeaderboard and SS.HasGameLeaderboard(gameId) then
        resetBtn._gameId = gameId
        resetBtn:ClearAllPoints()
        resetBtn:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -PAD, -yOff)
        local LCm = ArcadiaNexus.Lifecycle
        local running = LCm and LCm.GetActiveGame and LCm:GetActiveGame() == gameId
        if running then resetBtn:Disable() else resetBtn:Enable() end
        resetBtn:Show()
        yOff = yOff + 24 + PAD
    elseif resetBtn then
        resetBtn:Hide()
    end

    local contentH = math.max(yOff, 1)
    sc:SetHeight(contentH)
    UpdateScrollbar(contentH)
end

-- ============================================================
-- Tab-Listener
-- ============================================================

local function RegisterLBTabListener()
    if not ArcadiaNexus.UI.Tabs or not ArcadiaNexus.UI.Tabs.OnTabChanged then return end
    ArcadiaNexus.UI.Tabs.OnTabChanged(function(newTab)
        if newTab ~= "SCOREBOARD" then return end
        local gameId = ArcadiaNexus.UI.GetActiveScoreGame and ArcadiaNexus.UI.GetActiveScoreGame()
        if gameId then
            LB.ShowGame(gameId)
        end
    end)
end

if ArcadiaNexus.UI.Tabs and ArcadiaNexus.UI.Tabs.OnTabChanged then
    RegisterLBTabListener()
else
    local _lbInitF = CreateFrame("Frame")
    _lbInitF:RegisterEvent("PLAYER_ENTERING_WORLD")
    _lbInitF:SetScript("OnEvent", function(self)
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        RegisterLBTabListener()
    end)
end

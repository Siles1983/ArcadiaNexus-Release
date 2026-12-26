--[[
    ArcadiaNexus – HubSettings Tab: Spiele
    UI/Settings/HubSettings_TabGames.lua

    Enthält:
        - _BuildGameListsSection / _SaveGameList / _LoadGameList / _DeleteGameList
          (Spielelisten über GameListStore, Roadmap 1.5 Schritt 1)
        - _RefreshCategoryOptions (Kategoriefilter, filtert nur die Anzeige)
        - _BuildTabGames (Dual Listbox: Spiele ausblenden / einblenden)
        - _RefreshGamesList (Breiten + Listen befüllen, OnShow)
        - _ToggleGameVisibility (Doppelklick-Handler)

    Abhängigkeiten:
        UI/Settings/HubSettings_Core.lua → ArcadiaNexus.HubSettings
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI          = ArcadiaNexus.UI
local HubSettings = ArcadiaNexus.HubSettings
local Kit         = ArcadiaNexus.SettingsKit

-- Echter Text oder nil (U-14): Rückfälle `L(x) or …` greifen; fehlende Schlüssel zeigen nicht mehr "[key]".
local function L(key)
    return ArcadiaNexus.LocaleText("UI", key)
end

local function CopyHiddenGames(src)
    local t = {}
    if src then
        for id, v in pairs(src) do
            if v then t[id] = true end
        end
    end
    return t
end

function HubSettings:_CopyHiddenGames(src)
    return CopyHiddenGames(src)
end

function HubSettings:_EnsurePendingHiddenGames()
    if not self._pendingHiddenGames then
        self._pendingHiddenGames = CopyHiddenGames(
            ArcadiaNexus.HiddenGamesStore.Get())
    end
end

function HubSettings:_ApplyPendingHiddenGames()
    self:_EnsurePendingHiddenGames()
    ArcadiaNexus.HiddenGamesStore.Replace(self._pendingHiddenGames)
end

local function CreateGameListBtnPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "HubSettings.GameListButtons",
        create = function(poolParent)
            poolParentRef = poolParent
            local btn = CreateFrame("Button", nil, poolParent, "BackdropTemplate")
            btn:SetBackdrop({
                bgFile   = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile=true, tileEdge=true, edgeSize=10,
                insets={left=2,right=2,top=2,bottom=2},
            })
            local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            lbl:SetPoint("LEFT",  btn, "LEFT",  6, 0)
            lbl:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
            lbl:SetJustifyH("LEFT")
            btn._lbl = lbl
            return btn
        end,
        onRelease = function(btn)
            btn:Hide()
            btn:ClearAllPoints()
            btn:Enable()
            btn:SetScript("OnEnter", nil)
            btn:SetScript("OnLeave", nil)
            btn:SetScript("OnClick", nil)
            btn._lastClick = nil
            btn._entryID   = nil
            btn._isVisible = nil
            if btn._lbl then btn._lbl:SetText("") end
            if poolParentRef then btn:SetParent(poolParentRef) end
        end,
    })
end

-- ============================================================
-- TAB: SPIELE – Dual Listbox
-- ============================================================

local CAT_ALL = "ALL"

local function GameCategory(info)
    return info.category or "SONSTIGE"
end

--- Abschnitt Spielelisten: gespeicherte Liste (Dropdown, Laden, Löschen), Speichern unter (Name, Speichern), Status.
function HubSettings:_BuildGameListsSection(page, content)
    page:Section("hubsettings_gamelists_section", "Spielelisten")
    self._gameListOptions = {}
    self._selectedGameList = nil

    local nameBox
    local dd = Kit.Dropdown(content, 200, self._gameListOptions,
        function() return HubSettings._selectedGameList end,
        function(key)
            HubSettings._selectedGameList = key
            local e = ArcadiaNexus.GameListStore.List()[key]
            if e and nameBox then nameBox:SetText(e.name) end
            HubSettings:_RefreshGameListsBox()
        end,
        "hubsettings_gamelists_dd", "hubsettings_gamelists_dd_tt")
    self._gameListDD = dd

    local loadBtn = Kit.Button(content, "hubsettings_gamelists_load", "Laden", 80, nil, "hubsettings_gamelists_load_tt")
    loadBtn:SetScript("OnClick", function() HubSettings:_LoadGameList(HubSettings._selectedGameList) end)
    self._gameListLoadBtn = loadBtn

    local deleteBtn = Kit.Button(content, "hubsettings_gamelists_delete", "Löschen", 80, nil, "hubsettings_gamelists_delete_tt")
    deleteBtn:SetScript("OnClick", function()
        local idx = HubSettings._selectedGameList
        local e = idx and ArcadiaNexus.GameListStore.List()[idx]
        if not e then return end
        HubSettings:_ShowConfirm(
            L("hubsettings_gamelists_delete_title") or "Liste löschen?",
            string.format(L("hubsettings_gamelists_delete_body") or "Die Liste „%s“ wird gelöscht.", e.name),
            function() HubSettings:_DeleteGameList(idx) end)
    end)
    self._gameListDeleteBtn = deleteBtn
    page:Row("hubsettings_gamelists_dd", "Gespeicherte Liste", "hubsettings_gamelists_dd_tt", dd, loadBtn,
        { more = { deleteBtn } })

    nameBox = Kit.EditBox(content, 200, 24, "hubsettings_gamelists_name", "hubsettings_gamelists_name_tt")
    self._gameListNameBox = nameBox
    local saveBtn = Kit.Button(content, "hubsettings_gamelists_save", "Speichern", 80, nil, "hubsettings_gamelists_save_tt")
    saveBtn:SetScript("OnClick", function() HubSettings:_SaveGameList(nameBox:GetText()) end)
    self._gameListSaveBtn = saveBtn
    page:Row("hubsettings_gamelists_name", "Speichern unter", "hubsettings_gamelists_name_tt", nameBox, saveBtn,
        { y = 0, gap = 8 })

    local status = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    status:SetText("")
    page:Note(nil, nil, status)
    status:SetTextColor(0.75, 0.70, 0.55)
    self._gameListStatus = status
end

function HubSettings:_SetGameListStatus(key, fallback, ...)
    if not self._gameListStatus then return end
    local text = L(key) or fallback
    if select("#", ...) > 0 then text = string.format(text, ...) end
    self._gameListStatus:SetText(text)
end

--- Dropdown-Einträge und Button-Zustände an den Store angleichen.
function HubSettings:_RefreshGameListsBox()
    local opts = self._gameListOptions
    if not opts then return end
    local lists = ArcadiaNexus.GameListStore.List()
    for i = #opts, 1, -1 do opts[i] = nil end
    for i, e in ipairs(lists) do opts[i] = { key = i, label = e.name } end
    if self._selectedGameList and not lists[self._selectedGameList] then self._selectedGameList = nil end
    if self._gameListDD then
        self._gameListDD.RefreshDisplay()
        if not self._selectedGameList then
            self._gameListDD:SetText(#lists > 0 and (L("hubsettings_gamelists_pick") or "Liste wählen …")
                or (L("hubsettings_gamelists_none") or "Keine Listen gespeichert"))
        end
    end
    local has = self._selectedGameList ~= nil
    for _, btn in ipairs({ self._gameListLoadBtn, self._gameListDeleteBtn }) do
        if has then btn:Enable() else btn:Disable() end
    end
end

--- Speichert die Zwischenkopie unter einem Namen; gleicher Name fragt vor dem Überschreiben nach.
function HubSettings:_SaveGameList(rawName, confirmed)
    local GLS = ArcadiaNexus.GameListStore
    local name = GLS.NormalizeName(rawName)
    if not name then
        self:_SetGameListStatus("hubsettings_gamelists_err_name", "Bitte einen Namen eingeben.")
        return
    end
    self:_EnsurePendingHiddenGames()
    if GLS.Find(name) and not confirmed then
        self:_ShowConfirm(
            L("hubsettings_gamelists_overwrite_title") or "Liste überschreiben?",
            string.format(L("hubsettings_gamelists_overwrite_body") or "Es gibt schon eine Liste „%s“. Überschreiben?", name),
            function() HubSettings:_SaveGameList(name, true) end)
        return
    end
    local idx, reason = GLS.Save(name, self._pendingHiddenGames)
    if not idx then
        if reason == "full" then
            self:_SetGameListStatus("hubsettings_gamelists_err_full", "Höchstens %d Listen. Bitte zuerst eine löschen.", GLS.MAX_LISTS)
        end
        return
    end
    self._selectedGameList = idx
    self:_RefreshGameListsBox()
    self:_SetGameListStatus("hubsettings_gamelists_saved", "Liste „%s“ gespeichert.", name)
end

--- Lädt eine Liste in die Zwischenkopie. Übernommen wird erst mit „Bestätigen & Neu laden“.
function HubSettings:_LoadGameList(index)
    local map = index and ArcadiaNexus.GameListStore.Load(index)
    if not map then return end
    self._pendingHiddenGames = map
    self:_RefreshGamesList()
    local e = ArcadiaNexus.GameListStore.List()[index]
    self:_SetGameListStatus("hubsettings_gamelists_loaded", "Liste „%s“ geladen. Mit „Bestätigen & Neu laden“ übernehmen.", e and e.name or "")
end

function HubSettings:_DeleteGameList(index)
    local e = ArcadiaNexus.GameListStore.List()[index]
    if not (e and ArcadiaNexus.GameListStore.Delete(index)) then return end
    self._selectedGameList = nil
    self:_RefreshGameListsBox()
    self:_SetGameListStatus("hubsettings_gamelists_deleted", "Liste „%s“ gelöscht.", e.name)
end

--- Kategorie-Dropdown: „Alle“ plus jede Kategorie, die verwaltbare Spiele hat.
function HubSettings:_RefreshCategoryOptions()
    local opts = self._gamesCatOptions
    if not opts then return end
    for i = #opts, 1, -1 do opts[i] = nil end
    opts[1] = { key = CAT_ALL, label = L("hubsettings_games_cat_all") or "Alle Kategorien" }
    local used = {}
    local GR = ArcadiaNexus.GameRegistry
    if GR then GR.Iterate(GR.FILTER_HUB_MANAGE, function(info) used[GameCategory(info)] = true end) end
    local CR = ArcadiaNexus.CategoryRegistry
    local seen = {}
    if CR then
        for _, def in ipairs(CR.GetDefs()) do
            if used[def.id] then
                opts[#opts + 1] = { key = def.id, label = CR.GetLabel(def.id, L) }
                seen[def.id] = true
            end
        end
    end
    for id in pairs(used) do
        if not seen[id] then opts[#opts + 1] = { key = id, label = CR and CR.GetLabel(id, L) or id } end
    end
    local cur = self._gamesCatFilter or CAT_ALL
    if cur ~= CAT_ALL and not used[cur] then self._gamesCatFilter = CAT_ALL end
    if self._gamesCatDD then self._gamesCatDD.RefreshDisplay() end
end

local LIST_H = 300   -- Höhe der Doppelliste (Kopfzeile + Liste)

--- Seite „Spiele“ (PLAN_SETTINGSPANEL Schritt 4): erst Sichtbare Spiele (das Wichtige), dann Spielelisten.
function HubSettings:_BuildTabGames(parent)
    local page = Kit.Page(parent, { shift = -60 })
    self._gamesPage = page

    -- ── Sichtbare Spiele ──────────────────────────────────────
    page:Section("hubsettings_games_section", "Sichtbare Spiele")

    -- Kategoriefilter (nur Anzeige, nicht die Daten)
    self._gamesCatFilter = CAT_ALL
    self._gamesCatOptions = {}
    local catDD = Kit.Dropdown(parent, 200, self._gamesCatOptions,
        function() return HubSettings._gamesCatFilter end,
        function(key)
            HubSettings._gamesCatFilter = key
            HubSettings:_RefreshGamesList()
        end,
        "hubsettings_games_cat", "hubsettings_games_cat_tt")
    page:Row("hubsettings_games_cat", "Kategorie", "hubsettings_games_cat_tt", catDD)
    self._gamesCatDD = catDD

    -- Bedienung und Neuladen muss man vor dem Klicken wissen: bleibt sichtbar.
    page:Note(nil, (L("hubsettings_games_desc") or "Doppelklick auf ein Spiel zum Ausblenden oder Einblenden.") ..
        " " .. (L("hubsettings_games_reload_hint") or "|cffffaa00Änderungen werden erst nach /reload sichtbar.|r"))

    local listContent = CreateFrame("Frame", nil, parent)
    page:Block(listContent, LIST_H)

    local confirmBtn = Kit.Button(parent, "hubsettings_games_confirm_btn", "Übernehmen & neu laden", nil, nil, "hubsettings_games_confirm_btn_tt")
    confirmBtn:SetScript("OnClick", function()
        HubSettings:_EnsurePendingHiddenGames()
        HubSettings:_ShowReloadConfirm(
            L("hubsettings_games_confirm_title") or "Änderungen übernehmen?",
            L("hubsettings_games_confirm_body")  or
                "Das Addon wird neu geladen. Versteckte Spiele werden erst danach nicht mehr angezeigt.",
            function()
                HubSettings:_ApplyPendingHiddenGames()
            end
        )
    end)

    local resetHiddenBtn = Kit.Button(parent, "hubsettings_games_reset_btn", "Alle einblenden", nil, nil, "hubsettings_games_reset_btn_tt")
    resetHiddenBtn:SetScript("OnClick", function()
        -- Alle Spiele wieder als sichtbar markieren (wirkt erst nach Übernehmen & neu laden)
        HubSettings._pendingHiddenGames = {}
        HubSettings:_RefreshGamesList()
    end)
    page:Row("hubsettings_games_apply_row", "Änderungen", "hubsettings_games_apply_row_tt", confirmBtn, resetHiddenBtn)

    self._gamesListContent = listContent

    -- ── Spielelisten ──────────────────────────────────────────
    self:_BuildGameListsSection(page, parent)

    page:Finish(560) -- vorläufige Breite; refreshLayout setzt die echte

    -- ── Spalten-Header ────────────────────────────────────────
    local leftHdr = listContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    leftHdr:SetText("|cffffd700" .. (L("hubsettings_games_visible") or "Sichtbar") .. "|r")
    self._gamesLeftHdr = leftHdr

    local rightHdr = listContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    rightHdr:SetJustifyH("CENTER")
    rightHdr:SetText("|cff888888" .. (L("hubsettings_games_hidden") or "Versteckt") .. "|r")
    self._gamesRightHdr = rightHdr

    -- ── Trennlinie zwischen Spalten ───────────────────────────
    local midDiv = listContent:CreateTexture(nil, "ARTWORK")
    midDiv:SetTexture("Interface\\Buttons\\WHITE8X8")
    midDiv:SetVertexColor(0.55, 0.45, 0.20, 0.8)
    midDiv:SetWidth(2)
    self._gamesMidDiv = midDiv

    -- ── Header-Divider (unter Labels) ────────────────────────
    local hdrDiv = listContent:CreateTexture(nil, "ARTWORK")
    hdrDiv:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Divider")
    hdrDiv:SetHeight(8)
    hdrDiv:SetHorizTile(true)
    self._gamesHdrDiv = hdrDiv

    -- ── Linke ScrollFrame ─────────────────────────────────────
    local leftSF = CreateFrame("ScrollFrame", nil, listContent)
    leftSF:EnableMouseWheel(true)
    self._gamesLeftSF = leftSF

    local leftSC = CreateFrame("Frame", nil, leftSF)
    leftSC:SetHeight(1)
    leftSF:SetScrollChild(leftSC)
    self._gamesLeftSC = leftSC

    -- ── Rechte ScrollFrame ────────────────────────────────────
    local rightSF = CreateFrame("ScrollFrame", nil, listContent)
    rightSF:EnableMouseWheel(true)
    self._gamesRightSF = rightSF

    local rightSC = CreateFrame("Frame", nil, rightSF)
    rightSC:SetHeight(1)
    rightSF:SetScrollChild(rightSC)
    self._gamesRightSC = rightSC
end

-- ============================================================
-- DUAL-LISTBOX: Breiten + Listen befüllen (OnShow)
-- ============================================================

--- Scrollposition nach dem Neuaufbau einer Liste, begrenzt auf ihre neue Länge; die Leiste zieht mit.
local function RestoreScroll(sf, sc, bar, offset)
    sf:UpdateScrollChildRect()   -- Scrollbereich gilt sonst erst im nächsten Frame
    local range = math.max(0, sc:GetHeight() - sf:GetHeight())
    offset = math.min(offset, range)
    sf:SetVerticalScroll(offset)
    if bar then bar:SetScrollPercentage(range > 0 and offset / range or 0) end
end

function HubSettings:_RefreshGamesList()
    local lc = self._gamesListContent
    if not lc then return end

    self:_EnsurePendingHiddenGames()
    self:_RefreshCategoryOptions()
    self:_RefreshGameListsBox()

    local totalW = lc:GetWidth()
    if not totalW or totalW < 50 then
        totalW = (self._sf and self._sf:GetWidth()) or 540
    end

    local SB_W  = 16
    local GAP   = 4
    local DIV_W = 2
    local COL_OUTER_W = math.floor((totalW - DIV_W) / 2)
    local SF_W  = COL_OUTER_W - SB_W - GAP
    local HDR_Y = 4
    local SF_Y  = HDR_Y + 20

    local leftX  = 0
    local divX   = COL_OUTER_W
    local rightX = COL_OUTER_W + DIV_W

    -- ── Scrollbars initialisieren (einmalig) ──────────────────
    for _, side in ipairs({ "Left", "Right" }) do
        if not self["_games" .. side .. "SB"] then
            local bar = ArcadiaNexus.UI.CreateNexusScrollbar(self["_games" .. side .. "SF"], lc)
            bar:SetHideIfUnscrollable(true)
            self["_games" .. side .. "SB"] = bar
        end
    end

    if self._gamesMidDiv then
        self._gamesMidDiv:ClearAllPoints()
        self._gamesMidDiv:SetPoint("TOPLEFT",    lc, "TOPLEFT",  divX,  -(SF_Y - 4))
        self._gamesMidDiv:SetPoint("BOTTOMLEFT", lc, "BOTTOMLEFT", divX, 0)
    end

    if self._gamesLeftHdr then
        self._gamesLeftHdr:ClearAllPoints()
        self._gamesLeftHdr:SetPoint("TOP", lc, "TOPLEFT", leftX + SF_W / 2, -(HDR_Y - 2))
        self._gamesLeftHdr:SetJustifyH("CENTER")
    end
    if self._gamesRightHdr then
        self._gamesRightHdr:ClearAllPoints()
        self._gamesRightHdr:SetPoint("TOP", lc, "TOPLEFT", rightX + SF_W / 2, -(HDR_Y - 2))
    end

    if self._gamesHdrDiv then
        self._gamesHdrDiv:ClearAllPoints()
        self._gamesHdrDiv:SetPoint("TOPLEFT",  lc, "TOPLEFT",  0, -(SF_Y - 6))
        self._gamesHdrDiv:SetPoint("TOPRIGHT", lc, "TOPRIGHT", 0, -(SF_Y - 6))
    end

    self._gamesLeftSF:ClearAllPoints()
    self._gamesLeftSF:SetPoint("TOPLEFT",    lc, "TOPLEFT",  leftX,  -SF_Y)
    self._gamesLeftSF:SetPoint("BOTTOMLEFT", lc, "BOTTOMLEFT", leftX, 0)
    self._gamesLeftSF:SetWidth(SF_W)
    self._gamesLeftSC:SetWidth(SF_W - 4)

    self._gamesLeftSB:ClearAllPoints()
    self._gamesLeftSB:SetPoint("TOPRIGHT",    lc, "TOPLEFT",  divX - GAP, -(SF_Y))
    self._gamesLeftSB:SetPoint("BOTTOMRIGHT", lc, "BOTTOMLEFT", divX - GAP, 0)

    self._gamesRightSF:ClearAllPoints()
    self._gamesRightSF:SetPoint("TOPLEFT",    lc, "TOPLEFT",  rightX, -SF_Y)
    self._gamesRightSF:SetPoint("BOTTOMLEFT", lc, "BOTTOMLEFT", rightX, 0)
    self._gamesRightSF:SetWidth(SF_W)
    self._gamesRightSC:SetWidth(SF_W - 4)

    self._gamesRightSB:ClearAllPoints()
    self._gamesRightSB:SetPoint("TOPRIGHT",    lc, "TOPRIGHT",  -(GAP), -(SF_Y))
    self._gamesRightSB:SetPoint("BOTTOMRIGHT", lc, "BOTTOMRIGHT", -(GAP), 0)

    -- Der Neuaufbau (Doppelklick, jeder Layout-Lauf) lässt die Listen stehen, nur ein anderer Filter beginnt oben (U-08)
    local catFilter = self._gamesCatFilter or CAT_ALL
    local sameFilter = self._gamesListFilter == catFilter
    self._gamesListFilter = catFilter
    local leftOffset  = sameFilter and self._gamesLeftSF:GetVerticalScroll() or 0
    local rightOffset = sameFilter and self._gamesRightSF:GetVerticalScroll() or 0

    -- ── Buttons-Listen aufräumen ──────────────────────────────
    if not self._gameListBtnPool then
        self._gameListBtnPool = CreateGameListBtnPool()
    end
    self._gameListBtnPool:ReleaseAll()
    self._gamesVisibleBtns = {}
    self._gamesHiddenBtns  = {}

    -- ── Registry aufteilen ────────────────────────────────────
    local hidden = self._pendingHiddenGames or {}
    local visible, hiddenList = {}, {}
    local GR = ArcadiaNexus and ArcadiaNexus.GameRegistry
    if GR then
        GR.Iterate(GR.FILTER_HUB_MANAGE, function(info)
            if catFilter ~= CAT_ALL and GameCategory(info) ~= catFilter then
                return
            elseif hidden[info.id] then
                table.insert(hiddenList, { id = info.id, label = info.label })
            else
                table.insert(visible, { id = info.id, label = info.label })
            end
        end)
        if GR.SortByLabel then
            GR.SortByLabel(visible)
            GR.SortByLabel(hiddenList)
        end
    end

    local BTN_H = 22
    local BTN_GAP = 2

    local function SetupListBtn(parent, scWidth, entry, isVisible)
        local btn = self._gameListBtnPool:Acquire({})
        btn:SetParent(parent)
        btn:SetHeight(BTN_H)
        btn:SetWidth(scWidth - 4)
        btn:SetBackdropColor(0.08, 0.07, 0.04, 0.85)
        btn:SetBackdropBorderColor(0.40, 0.35, 0.15, 0.8)
        btn._lbl:SetText(entry.label)
        btn._lbl:SetTextColor(isVisible and 0.90 or 0.55,
                             isVisible and 0.85 or 0.55,
                             isVisible and 0.70 or 0.55)
        btn:SetScript("OnEnter", function(self2)
            self2:SetBackdropBorderColor(1.00, 0.82, 0.00, 1)
            self2._lbl:SetTextColor(1, 0.9, 0.4)
        end)
        btn:SetScript("OnLeave", function(self2)
            self2:SetBackdropBorderColor(0.40, 0.35, 0.15, 0.8)
            self2._lbl:SetTextColor(isVisible and 0.90 or 0.55,
                                    isVisible and 0.85 or 0.55,
                                    isVisible and 0.70 or 0.55)
        end)
        btn._lastClick = 0
        btn._entryID   = entry.id
        btn._isVisible = isVisible
        btn:SetScript("OnClick", function(self2)
            local now = GetTime()
            if now - self2._lastClick < 0.4 then
                HubSettings:_ToggleGameVisibility(self2._entryID, self2._isVisible)
            end
            self2._lastClick = now
        end)
        btn:Enable()
        btn:Show()
        return btn
    end

    local scW = self._gamesLeftSC:GetWidth()
    if scW < 10 then scW = SF_W - 4 end

    local yOff = 0
    for _, entry in ipairs(visible) do
        local btn = SetupListBtn(self._gamesLeftSC, scW, entry, true)
        btn:SetPoint("TOPLEFT", self._gamesLeftSC, "TOPLEFT", 0, -yOff)
        table.insert(self._gamesVisibleBtns, btn)
        yOff = yOff + BTN_H + BTN_GAP
    end
    self._gamesLeftSC:SetHeight(math.max(yOff, 1))
    ArcadiaNexus.UI.UpdateScrollbar(self._gamesLeftSF, self._gamesLeftSC)
    RestoreScroll(self._gamesLeftSF, self._gamesLeftSC, self._gamesLeftSB, leftOffset)

    yOff = 0
    for _, entry in ipairs(hiddenList) do
        local btn = SetupListBtn(self._gamesRightSC, scW, entry, false)
        btn:SetPoint("TOPLEFT", self._gamesRightSC, "TOPLEFT", 0, -yOff)
        table.insert(self._gamesHiddenBtns, btn)
        yOff = yOff + BTN_H + BTN_GAP
    end
    self._gamesRightSC:SetHeight(math.max(yOff, 1))
    ArcadiaNexus.UI.UpdateScrollbar(self._gamesRightSF, self._gamesRightSC)
    RestoreScroll(self._gamesRightSF, self._gamesRightSC, self._gamesRightSB, rightOffset)
end

-- ============================================================
-- TOGGLE GAME VISIBILITY
-- ============================================================

function HubSettings:_ToggleGameVisibility(gameID, currentlyVisible)
    self:_EnsurePendingHiddenGames()
    if currentlyVisible then
        self._pendingHiddenGames[gameID] = true
    else
        self._pendingHiddenGames[gameID] = nil
    end
    self:_RefreshGamesList()
end

-- ============================================================
-- REGISTRY
-- ============================================================

ArcadiaNexus.RegisterHubSettingsTab({
    id            = "GAMES",
    labelKey      = "hubsettings_tab_games",
    tooltipKey    = "hubsettings_tab_games_tt",
    labelFallback = "Spiele",
    order         = 20,
    group         = "arcadia",
    buildContent  = function(parent)
        HubSettings:_BuildTabGames(parent)
    end,
    refreshLayout = function(hs, pw)
        if hs._gamesPage then hs._gamesPage:Finish(pw) end
        if hs._RefreshGamesList then hs:_RefreshGamesList() end
    end,
    onSelect = function(hs)
        hs._pendingHiddenGames = CopyHiddenGames(
            ArcadiaNexus.HiddenGamesStore.Get())
        C_Timer.After(0, function() hs:_RefreshSettingsLayout() end)
    end,
})

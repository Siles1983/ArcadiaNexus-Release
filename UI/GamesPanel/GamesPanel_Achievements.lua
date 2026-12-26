--[[
    ArcadiaNexus – GamesPanel: Achievement-Kategorie-Panel
    UI/GamesPanel/GamesPanel_Achievements.lua

    Enthält:
        - BuildAchievementCategoryPanel (Sidebar für den Erfolge-Tab)
        - Zusammenfassung-Button (sumBtn)
        - ArcadiaNexus.UI.ActivateAchCategory Export
        - ArcadiaNexus.UI.OpenAchievementFromToast

    Abhängigkeiten:
        UI/GamesPanel/GamesPanel_Core.lua → ArcadiaNexus.UI.BuildSidebarPanel,
                                            ArcadiaNexus.UI.GetGamesPanelFrameRefs
]]

local ArcadiaNexus = _G.ArcadiaNexus

-- ============================================================
-- Vorschau beim Überfahren (PLAN_ERFOLGE_WAPPEN Schritt 2, E-EW6)
-- Wie Blizzard AchievementFrameCategory_StatusBarTooltip: Name + Balken „erreicht/gesamt“.
-- Gezählt werden Stufen (AchievementManager); Heldentaten zeigen nur ihre Anzahl.
-- Die Zahlen werden bei jedem Überfahren frisch berechnet.
-- ============================================================
local FEATS_ID = "HELDENTATEN"
local Preview = {}
ArcadiaNexus.UI.AchPreview = Preview

--- Summe über Seiten-IDs; Heldentaten zählen nie mit (wie der Gesamtbalken).
function Preview.Counts(ids)
    local AM = ArcadiaNexus.AchievementManager
    local done, total = 0, 0
    for _, id in ipairs(ids) do
        if id ~= FEATS_ID then
            local d, t = AM:GetGameCounts(id)
            done, total = done + d, total + t
        end
    end
    return done, total
end

--- entry = { name, done, total } oder { name, feats }
function Preview.Show(owner, entry)
    local L = ArcadiaNexus.GetLocaleTable("UI")
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if GameTooltip.SetMinimumWidth then GameTooltip:SetMinimumWidth(128, true) end
    GameTooltip:SetText(entry.name or "", 1, 1, 1, nil, true)
    if entry.feats then
        GameTooltip:AddLine(string.format(L.ach_preview_feats, entry.feats), 1, 0.82, 0)
    elseif (entry.total or 0) <= 0 then
        GameTooltip:AddLine(L.ach_preview_none, 0.6, 0.6, 0.6)
    elseif GameTooltip_ShowStatusBar then
        GameTooltip_ShowStatusBar(GameTooltip, 0, entry.total, entry.done, entry.done .. "/" .. entry.total)
    else
        GameTooltip:AddLine(entry.done .. "/" .. entry.total, 1, 1, 1)
    end
    GameTooltip:Show()
end

function Preview.Hide()
    if GameTooltip.SetMinimumWidth then GameTooltip:SetMinimumWidth(0, false) end
    GameTooltip:Hide()
end

function Preview.ShowGame(btn)
    local id = btn.catID
    local name = btn._labelText or (btn.lbl and btn.lbl:GetText()) or id
    if id == FEATS_ID then
        Preview.Show(btn, { name = name, feats = ArcadiaNexus.AchievementManager:GetFeatCount() })
    else
        local done, total = ArcadiaNexus.AchievementManager:GetGameCounts(id)
        Preview.Show(btn, { name = name, done = done, total = total })
    end
end

function Preview.ShowGroup(hdr, label, ids)
    local done, total = Preview.Counts(ids)
    Preview.Show(hdr, { name = label, done = done, total = total })
end

function Preview.ShowOverall(owner, label)
    local done, total = ArcadiaNexus.AchievementManager:GetOverallCounts()
    Preview.Show(owner, { name = label, done = done, total = total })
end

local function BuildAchievementCategoryPanel(parent)
    local F = ArcadiaNexus.UI.GetGamesPanelFrameRefs()

    -- Eigene Button-Liste NUR fuer den Zusammenfassung-Button
    -- (getrennt von F.achCatBtns damit er nicht in anderen Panels auftaucht)
    local sumBtns = {}

    local function ActivateAchGame(gameId)
        ArcadiaNexus.UI.TabState.activeAchCategory = gameId
        for _, b in ipairs(F.achCatBtns) do b.Refresh() end
        for _, b in ipairs(sumBtns)      do b.Refresh() end
        ArcadiaNexus.UI.Tabs.RefreshPanelVisibility()
        local AUI = ArcadiaNexus and ArcadiaNexus.AchievementUI
        if AUI then
            if gameId == "ZUSAMMENFASSUNG" then
                if AUI.ShowSummary then
                    local ok, err = pcall(function() AUI:ShowSummary() end)
                    if not ok and DEFAULT_CHAT_FRAME then
                        DEFAULT_CHAT_FRAME:AddMessage("|cffff4444ArcadiaNexus|r AUI:ShowSummary error: " .. tostring(err))
                    end
                end
            elseif AUI.ShowGame then
                local ok, err = pcall(function() AUI:ShowGame(gameId) end)
                if not ok and DEFAULT_CHAT_FRAME then
                    DEFAULT_CHAT_FRAME:AddMessage("|cffff4444ArcadiaNexus|r AchUI:ShowGame error: " .. tostring(err))
                end
            end
        end
    end

    local cp = ArcadiaNexus.UI.BuildSidebarPanel(parent, {
        frameName        = "NexusAchCategoryPanel",
        scrollName       = "NexusAchCatScroll",
        groupStatePrefix = "ach_",
        includeGeneral   = true,
        arrowKey         = "_achArrow",
        hdrKey           = "_achHeaderBtn",
        grpFramePrefix   = "NexusAchCatGrp_",
        btnPrefix        = "NexusAchBtn_",
        gameBtnsKey      = "_achGameBtns",
        emptyHintKey     = "_achEmptyHint",
        favBtnPrefix     = "NexusAchBtnFav_",
        btnListRef       = F.achCatBtns,
        getActiveId      = function() return ArcadiaNexus.UI.TabState.activeAchCategory end,
        setActiveId      = function(id) ArcadiaNexus.UI.TabState.activeAchCategory = id end,
        activateCallback = ActivateAchGame,
        withSearchBar    = true,
        relayoutKey      = "AchPanelRelayout",
        onEnterGame      = Preview.ShowGame,
        onEnterGroup     = Preview.ShowGroup,
        onLeave          = Preview.Hide,
        afterBuild       = function(cp2, sf2, sc2, groups, RelayoutAll2)
            local L        = ArcadiaNexus.GetLocaleTable("UI")
            local Layout   = ArcadiaNexus.Layout
            local sumLabel = L["summary_title"] or "Zusammenfassung"
            local CAT_W    = Layout.sidebar.width

            -- sumBtn: 1:1 visuell wie CategoryHeader (BuildGroupHeader),
            -- aber ohne Plus/Minus, ohne Stern, ohne Rechtsklick
            local sumBtn, reused = ArcadiaNexus.UI.AcquireNamedFrame(
                "Button", "NexusAchSumBtn_ZUSAMMENFASSUNG", cp2)
            sumBtn:SetSize(CAT_W - 30, 24)
            sumBtn.catID = "ZUSAMMENFASSUNG"
            sumBtn._labelText = sumLabel

            if not reused then
                -- Roter Balken wie CategoryHeader; Aktiv-Markierung steuert RefreshSumBtn
                ArcadiaNexus.UI.CreateRedBar(sumBtn)
                ArcadiaNexus.UI.CreateGoldHover(sumBtn, 3, 4, 3, 2)
                sumBtn.activeBG = ArcadiaNexus.UI.CreateGoldActive(sumBtn, 3, 4, 3, 2)

                -- Label
                local lbl = sumBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                lbl:SetPoint("LEFT",  sumBtn, "LEFT",  6, -1)
                lbl:SetPoint("RIGHT", sumBtn, "RIGHT", -6, -1)
                lbl:SetTextColor(1.00, 0.82, 0.00, 1)
                lbl:SetWordWrap(false)
                lbl:SetJustifyH("CENTER")
                sumBtn.lbl = lbl

                -- Trennlinie unter sumBtn
                local sep = cp2:CreateTexture(nil, "OVERLAY", nil, 7)
                sep:SetTexture("Interface\\Buttons\\WHITE8X8")
                sep:SetVertexColor(0.35, 0.28, 0.15, 0.5)
                sumBtn._sep = sep
            end

            if sumBtn.lbl then sumBtn.lbl:SetText(sumLabel) end

            -- Position: sumBtn sitzt ÜBER dem sf2, am cp2 verankert
            local SUM_BTN_Y = -35
            local SUM_SEP_Y = SUM_BTN_Y - 26   -- 26 = Btn-Höhe 24 + 2px Gap
            sumBtn:ClearAllPoints()
            sumBtn:SetPoint("TOPLEFT",  cp2, "TOPLEFT",   10, SUM_BTN_Y)
            sumBtn:SetPoint("TOPRIGHT", cp2, "TOPRIGHT",  -28, SUM_BTN_Y)
            sumBtn:Show()

            if sumBtn._sep then
                sumBtn._sep:ClearAllPoints()
                sumBtn._sep:SetPoint("TOPLEFT",  cp2, "TOPLEFT",   10, SUM_SEP_Y)
                sumBtn._sep:SetPoint("TOPRIGHT", cp2, "TOPRIGHT",  -28, SUM_SEP_Y)
                sumBtn._sep:SetHeight(1)
            end

            -- sf2 direkt unter der Trennlinie
            sf2:ClearAllPoints()
            sf2:SetPoint("TOPLEFT",     cp2, "TOPLEFT",      10, SUM_SEP_Y - 3)
            sf2:SetPoint("BOTTOMRIGHT", cp2, "BOTTOMRIGHT", -28, 6)
            if sf2.ScrollBar then
                sf2.ScrollBar:ClearAllPoints()
                sf2.ScrollBar:SetPoint("TOPRIGHT",    cp2, "TOPRIGHT",    -10, SUM_SEP_Y - 3 - 8)
                sf2.ScrollBar:SetPoint("BOTTOMRIGHT", cp2, "BOTTOMRIGHT",  -6,  18)
            end

            local function RefreshSumBtn()
                local active = ArcadiaNexus.UI.TabState.activeAchCategory == "ZUSAMMENFASSUNG"
                sumBtn.activeBG:SetAlpha(active and 1.0 or 0)
                sumBtn.lbl:SetTextColor(1.00, 0.82, 0.00, 1)
            end
            sumBtn.Refresh = RefreshSumBtn
            sumBtn:SetScript("OnClick", function(self) ActivateAchGame(self.catID) end)
            sumBtn:SetScript("OnEnter", function(self) Preview.ShowOverall(self, self._labelText) end)
            sumBtn:SetScript("OnLeave", Preview.Hide)
            table.insert(sumBtns, sumBtn)
            RefreshSumBtn()
        end,
    })
    F.achCatPanel = cp
    -- Export für Summary-Navigation (Recent + Progress Klick)
    ArcadiaNexus.UI.ActivateAchCategory = ActivateAchGame

    --- Öffnet den Hub auf dem Erfolge-Tab und zeigt die passende Gruppe.
    function ArcadiaNexus.UI.OpenAchievementFromToast(ach)
        if not ach then return end
        -- Die Gruppenregistrierung ist die maßgebliche Zuordnung. Das hält
        -- Toasts auch dann beim richtigen Spiel, wenn ein Event aus einer
        -- älteren Quelle kein gameId mitliefert.
        local gameId
        if ach.groupId and ArcadiaNexus.AchievementData then
            for _, group in ipairs(ArcadiaNexus.AchievementData) do
                if group.id == ach.groupId then
                    gameId = group.gameId
                    break
                end
            end
        end
        gameId = gameId or ach.gameId or "ALLGEMEIN"

        local main = ArcadiaNexus.UI.GetF and ArcadiaNexus.UI.GetF().main
        if main and not main:IsShown() then
            if ArcadiaNexus.UI.UpdateBadge then ArcadiaNexus.UI.UpdateBadge() end
            main:Show()
        end

        -- Das Ziel geht mit dem Wechsel mit und verfällt, wenn der Spieler die Rückfrage ablehnt (Audit 1.3.0, N-020).
        ArcadiaNexus.UI.Tabs.SetActive("ACHIEVEMENTS", gameId, ach.groupId)
    end

    return cp
end

ArcadiaNexus.UI.BuildAchievementCategoryPanel = BuildAchievementCategoryPanel

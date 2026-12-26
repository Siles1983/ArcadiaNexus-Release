local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Kegfall
    Games/Kegfall/Renderer.lua
    Fenster nach docs/GDD/Kegfall/01_GDD.md §10: Kopfzeile, Öffnung 560 × 436, darin das Feld (448 × 416) und rechts die
    Anzeigenspalte mit der Braumeisterin. Das Feld zeichnet Sprites.lua.

    Gemalt sind die drei Hallen (mit fünf leeren Schildern) und die Braumeisterin mit drei Stimmungen.
    Dazu Rahmen, Schriftzug und je Halle eine Kartenseite.

    Ablauf: Logo → Speichermenü → Karte → Besprechung → Feld → Ergebnis → Karte.
    Endlos-Modus: Speichermenü → Besprechung → Feld → CLEARED → nächste Besprechung … → Ergebnis → Speichermenü.
    R.state: IDLE | MENU | MAP | BRIEFING | PLAYING | PAUSED | CLEARED | WON | LOST
]]

ArcadiaNexus.KF_Renderer = {}
local R = ArcadiaNexus.KF_Renderer

local CFG = {
    -- Öffnung auf der Leinwand; Lagen darunter gelten in der Öffnung
    field_x = 20, field_y = 36, field_w = 560, field_h = 436,
    grid_x = 4, grid_y = 10, grid_w = 448, grid_h = 416,
    col_x = 460, col_y = 10, col_w = 96, col_h = 54, col_gap = 7,
    frame_w = 620, frame_h = 514, logo = 400,
    head_y = 235,                 -- Mitte der Kopfzeile, ab Mitte der Leinwand
    dd_w = 120, btn_w = 144, btn_h = 32,
}
local ROWS = { "lives", "goal", "time", "score", "extra" }      -- extra: Druck, Endlos-Level oder Rekord
local ART = "Interface\\AddOns\\ArcadiaNexus\\Games\\Kegfall\\assets\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local HEART = "|TInterface\\AddOns\\ArcadiaNexus\\Shared\\Lives\\heart.tga:14:16|t"
local STAR  = "|A:auctionhouse-icon-favorite:16:16|a"
-- Acht Knoten einer Kartenseite (Anteile von Breite und Höhe), von unten links nach oben
local MAP_NODES = { { 0.14, 0.80 }, { 0.38, 0.80 }, { 0.62, 0.80 }, { 0.86, 0.72 }, { 0.72, 0.53 }, { 0.46, 0.50 }, { 0.20, 0.42 }, { 0.50, 0.26 } }
local MAP_NODES_MIRRORED = {}      -- Seite 2: Der gemalte Weg läuft andersherum
for i, node in ipairs(MAP_NODES) do MAP_NODES_MIRRORED[i] = { 1 - node[1], node[2] } end

R.state = "IDLE"

local function Loc() return ArcadiaNexus.GetLocaleTable("KEGFALL") end
local function Clock(seconds) return ArcadiaNexus.Format.SecondsMMSS(math.floor(seconds or 0), false) end
local function LevelText(def, key) return def[key .. (GetLocale and GetLocale() == "deDE" and "_de" or "_en")] or "" end

-- ============================================================
-- AUFBAU
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    if not self.frame then return end
    self:_CreateFieldFrame()
    self:_CreateBorderFrame()
    self:_CreateHUD()
    self:_CreateControls()
    self:_CreateOverlays()
    self:_CreateSlotMenu()
    self:_CreateMap()
    self:_CreateKeyFrame()
    self:EnterIdleState()
end

function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, { outerName = "ArcadiaNexus_KF_Container", designW = 600, designH = 498 })
    local f = viewport.outer
    f:Hide()
    self.frame, self._canvas = f, viewport.canvas
    ArcadiaNexus._kfContainer = f
    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide("KEGFALL", ArcadiaNexus.KF_Engine, function(E)
            if E.state == "PLAYING" or E.state == "PAUSED" or E.state == "BRIEFING" or E.state == "CLEARED" then E:SaveAndPause() end
        end)
        if ArcadiaNexus.KF_Engine.state == "IDLE" then R:EnterIdleState() end
    end)
end

local function Art(parent, layer, name)
    local tex = parent:CreateTexture(nil, layer)
    tex:SetTexture(ART .. name, "CLAMP", "CLAMP", "TRILINEAR")
    return tex
end

function R:_CreateFieldFrame()
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field
    self._hall = Art(field, "BACKGROUND", "kf_hall_1")
    self._hall:SetAllPoints(field)

    -- Fässer rollen seitlich hinaus: Der Halter schneidet am Feldrand ab, gezeichnet wird in seinem Kind.
    local holder = CreateFrame("Frame", nil, field)
    holder:SetSize(CFG.grid_w, CFG.grid_h)
    holder:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.grid_x, -CFG.grid_y)
    holder:SetClipsChildren(true)
    holder:Hide()
    local grid = CreateFrame("Frame", nil, holder)
    grid:SetAllPoints(holder)
    self._gridHolder = holder
    self._view = ArcadiaNexus.KF_Sprites.New(grid)

    -- Mitte des Spielfelds, damit der Schriftzug die Anzeigenspalte nicht berührt
    local logo = Art(field, "OVERLAY", "kf_logo")
    logo:SetSize(CFG.logo, CFG.logo)
    logo:SetPoint("CENTER", field, "TOPLEFT", CFG.grid_x + CFG.grid_w / 2, -CFG.field_h / 2)
    self._logo = logo
end

--- Rahmen um das ganze Fenster, außerhalb der Öffnung deckend; oben die Kopfzeile.
function R:_CreateBorderFrame()
    local canvas = self._canvas
    local bf = CreateFrame("Frame", nil, canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 10)
    self._borderFrame = bf
    Art(bf, "ARTWORK", "kf_frame"):SetAllPoints(bf)

    self._headFS = bf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w - 60)
end

--- Kopfzeile: „Halle 1 · Level 5 · Umleitung“; ohne Level nur der Spielname.
function R:_SetHead(board)
    local L = Loc()
    if board and board.run then
        self._headFS:SetText(string.format(L.head_endless, board.run.cleared + 1, LevelText(board.def, "name")))
        return
    end
    self._headFS:SetText(board and string.format(L.head_campaign, board.def.hall, ArcadiaNexus.KF_Levels:LevelInHall(board.level),
        LevelText(board.def, "name")) or L.menu_title)
end

local KEYS = { W = true, A = true, S = true, D = true, UP = true, DOWN = true, LEFT = true, RIGHT = true, SPACE = true, E = true, ESCAPE = true, P = true }

function R:_CreateKeyFrame()
    if self.keyFrame then return end
    local kf = CreateFrame("Frame", nil, self._canvas)
    kf:SetAllPoints(self._canvas)
    ArcadiaNexus.UI.SetKeyPropagation(kf, false)
    kf:EnableKeyboard(false)
    kf:SetScript("OnKeyDown", function(_, key)
        ArcadiaNexus.UI.SetKeyPropagation(kf, not KEYS[key] or GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() ~= nil
            or ArcadiaNexus.KF_Engine:DialogOpen())
        if KEYS[key] then ArcadiaNexus.KF_Engine:HandleKeyDown(key) end
    end)
    kf:SetScript("OnKeyUp", function(_, key)
        if KEYS[key] then ArcadiaNexus.KF_Engine:HandleKeyUp(key) end
    end)
    self.keyFrame = kf
end

-- ============================================================
-- BRAUMEISTERIN
-- ============================================================
-- Alle drei Bilder sind immer geladen, damit beim Wechsel keines kurz fehlt.
local MOODS = { calm = "kf_brewmistress_order", joy = "kf_brewmistress_joy", angry = "kf_brewmistress_shock" }

local function CreatePortrait(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.moods = {}
    for name, art in pairs(MOODS) do
        f.moods[name] = Art(f, "ARTWORK", art)
        f.moods[name]:SetAllPoints(f)
    end
    function f:SetMood(name)
        if self.mood == name then return end
        self.mood = name
        for mood, tex in pairs(self.moods) do tex:SetShown(mood == name) end
    end
    f:SetMood("calm")
    return f
end

-- ============================================================
-- ANZEIGENSPALTE
-- ============================================================
function R:_CreateHUD()
    self._hudBox, self._hud = {}, {}
    for i, key in ipairs(ROWS) do
        -- Das Schild selbst ist in die Halle gemalt.
        local box = CreateFrame("Frame", nil, self._fieldFrame)
        box:SetSize(CFG.col_w, CFG.col_h)
        box:SetPoint("TOPLEFT", self._fieldFrame, "TOPLEFT", CFG.col_x, -(CFG.col_y + (i - 1) * (CFG.col_h + CFG.col_gap)))
        box:Hide()
        local fs = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetPoint("CENTER")
        fs:SetWidth(CFG.col_w - 8)
        fs:SetJustifyH("CENTER")
        self._hudBox[key], self._hud[key] = box, fs
    end
    self._portrait = CreatePortrait(self._fieldFrame, CFG.col_w)
    self._portrait:SetPoint("BOTTOMLEFT", self._fieldFrame, "BOTTOMLEFT", CFG.col_x, 10)
    self._portrait:Hide()
end

function R:_ShowHUD(board)
    local on = board ~= nil
    for _, box in pairs(self._hudBox) do box:SetShown(on) end
    self._portrait:SetShown(on)
end

function R:_Stat(key, label, value) self._hud[key]:SetText(label .. "\n|cffffffff" .. value .. "|r") end

function R:UpdateHUD(board)
    local L = Loc()
    local open = ArcadiaNexus.KF_Logic:ExitOpen(board)
    self:_Stat("lives", L.lbl_lives, string.rep(HEART, math.max(0, board.lives)))
    local goal, done, need = board.def.goal, ArcadiaNexus.KF_Logic:Goal(board)
    self:_Stat("goal", L["lbl_" .. (goal == "pressure" and "valves" or goal)], open and "|cff40ff40" .. L.exit_open or string.format("%d / %d", done, need))
    if goal == "pressure" then
        local p = math.floor(board.pressure * 100)
        self:_Stat("extra", L.lbl_pressure, (p >= 75 and "|cffff4444" or p >= 50 and "|cffffb040" or "") .. p .. " %")
    elseif board.run then self:_Stat("extra", L.lbl_endless, tostring(board.run.cleared + 1))
    else self:_Stat("extra", L.lbl_record, tostring(ArcadiaNexus.KF_Settings:BestScore(ArcadiaNexus.KF_Engine.activeSlot, board.level) or "–")) end
    self._hud.time:SetText(string.format("%s\n|cff%s%s|r / %s", L.lbl_time, board.levelTime > board.def.par and "ff6666" or "ffffff",
        Clock(board.levelTime), Clock(board.def.par)))
    self:_Stat("score", L.lbl_score, tostring(board.score + (board.run and board.run.score or 0)))
    self._portrait:SetMood((board.player.invuln > 0 or board.state == "LOST" or board.pressure > 0.75) and "angry" or open and "joy" or "calm")
end

-- ============================================================
-- BEDIENLEISTE
-- ============================================================
--- Auf der Karte und im Level gehört die Schwierigkeit zum Speicherplatz; sonst gilt die Einstellung.
function R:_ShownDifficulty()
    local S, E = ArcadiaNexus.KF_Settings, ArcadiaNexus.KF_Engine
    if E.board and E.state ~= "IDLE" then return E.board.difficulty end
    local campaign = self.state == "MAP" and S:GetCampaign(self._mapSlot)
    return campaign and campaign.difficulty or S:Get("difficulty")
end

function R:_CreateControls()
    local L, UI, S = Loc(), ArcadiaNexus.UI, ArcadiaNexus.KF_Settings
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf
    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._diffDropdown = UI.CreateSimpleDropdown(ddAnchor, 0, 0, CFG.dd_w, "", {
        { key = "easy",   label = L.diff_easy },
        { key = "normal", label = L.diff_normal },
        { key = "hard",   label = L.diff_hard },
    }, function() return R:_ShownDifficulty() end, function(key) S:Set("difficulty", key) end)
    local function Button(label, seg, onClick)
        local btn = UI.CreateArcadiaButton(cf, label, CFG.btn_w, CFG.btn_h)
        btn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[seg], bar.y.button)
        btn:SetScript("OnClick", onClick)
        return btn
    end
    self._startBtn = Button(L.btn_start, 2, function() R:EnterSlotMenu() end)
    self._exitBtn = Button(L.btn_exit, 2, function() R:_OnExit() end)
    self._pauseBtn = Button(L.btn_pause, 3, function() ArcadiaNexus.KF_Engine:TogglePause() end)
end

--- Ein Schritt zurück: Level → Karte → Speichermenü → Logo.
function R:_OnExit()
    if self.state == "MENU" then self:EnterIdleState()
    elseif self.state == "MAP" then self:EnterSlotMenu()
    elseif ArcadiaNexus.KF_Engine.state ~= "IDLE" then ArcadiaNexus.KF_Engine:StopGame() end
end

--- playing: Ein Level läuft oder ist pausiert.
function R:_SyncControls(playing)
    local L, state = Loc(), self.state
    local endless = ArcadiaNexus.KF_Engine.board and ArcadiaNexus.KF_Engine.board.run
    self._diffDropdown:SetEnabled(state == "IDLE" or state == "MENU")
    self._diffDropdown:RefreshDisplay()
    self._pauseBtn:SetShown(playing == true)
    self._startBtn:SetShown(state == "IDLE")
    self._exitBtn:SetShown(state ~= "IDLE")
    self._exitBtn:SetLabel(state == "MAP" and L.btn_slots or (state == "MENU" or endless) and L.btn_exit or L.btn_map)
end

-- ============================================================
-- PAUSE UND BESPRECHUNG
-- ============================================================
function R:_CreateOverlays()
    local L, field = Loc(), self._fieldFrame
    local function Cover(kind, alpha)
        local f = CreateFrame(kind, nil, field)
        f:SetAllPoints(field); f:SetFrameLevel(field:GetFrameLevel() + 20)
        local shade = f:CreateTexture(nil, "BACKGROUND")
        shade:SetAllPoints(f); shade:SetColorTexture(0, 0, 0, alpha)
        f:Hide()
        return f
    end
    local pause = Cover("Frame", 0.75)
    local text = pause:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    text:SetPoint("CENTER"); text:SetText(L.pause_hint)
    self._pauseOverlay = pause

    local brief = Cover("Button", 0.72)
    brief:SetScript("OnClick", function() ArcadiaNexus.KF_Engine:EndBriefing() end)
    CreatePortrait(brief, 150):SetPoint("LEFT", brief, "LEFT", 30, 10)
    local function Line(font, y)
        local fs = brief:CreateFontString(nil, "OVERLAY", font)
        fs:SetPoint("TOPLEFT", brief, "TOPLEFT", 200, y)
        fs:SetWidth(330); fs:SetJustifyH("LEFT")
        return fs
    end
    brief._title = Line("GameFontNormalLarge", -110)
    brief._goal  = Line("GameFontHighlightLarge", -145)
    brief._tip   = Line("GameFontHighlight", -200)
    brief._par   = Line("GameFontNormal", -260)
    brief._go    = Line("GameFontDisable", -300)
    brief._go:SetText(L.brief_continue)
    self._briefing = brief

    -- Braumeisterin neben dem Ergebnis; liegt über dem Dialog, reicht aber nicht bis zu dessen Knöpfen.
    local mood = CreatePortrait(field, 130)
    mood:SetFrameStrata("FULLSCREEN_DIALOG")
    mood:SetPoint("BOTTOMLEFT", field, "BOTTOMLEFT", -10, 6)
    mood:Hide()
    self._resultPortrait = mood
end

function R:_GoalText(def) return string.format(Loc()["brief_" .. def.goal], def.need or 0) end

function R:ShowBriefing(board)
    local L, brief, def = Loc(), self._briefing, board.def
    self.state = "BRIEFING"
    brief._title:SetText(board.run and string.format(L.head_endless, board.run.cleared + 1, LevelText(def, "name"))
        or string.format(L.brief_title, ArcadiaNexus.KF_Levels:LevelInHall(board.level), LevelText(def, "name")))
    brief._goal:SetText(self:_GoalText(def) .. (board.lifeBack and "\n|cff40ff40" .. L.life_back .. "|r" or ""))
    brief._tip:SetText(LevelText(def, "tip"))
    brief._par:SetText(string.format(L.brief_par, Clock(def.par)))
    brief:Show()
    self:_SyncControls(false)
end

function R:OnBriefingEnd(board)
    self.state = "PLAYING"
    self._briefing:Hide()
    self:_SyncControls(true)
    self:UpdateHUD(board)
end

function R:ShowPause()
    self.state = "PAUSED"
    self._pauseOverlay:Show()
    self._pauseBtn:SetLabel(Loc().btn_resume)
    self:_SyncControls(true)
end

function R:HidePause()
    self._pauseOverlay:Hide()
    self._pauseBtn:SetLabel(Loc().btn_pause)
    self.state = ArcadiaNexus.KF_Engine.state
end

-- ============================================================
-- SPEICHERMENÜ
-- ============================================================
function R:_CreateSlotMenu()
    local UI, text, S, E = ArcadiaNexus.UI, Loc(), ArcadiaNexus.KF_Settings, ArcadiaNexus.KF_Engine
    if not UI.CreateSaveSlotMenu then return end
    local menu = UI.CreateSaveSlotMenu({
        parent      = self._fieldFrame,
        maxSlots    = S.MAX_SLOTS,
        L           = text,
        title       = text.menu_title,
        loadSlot    = function(slot) return S:GetSlotOverview(slot) end,
        deleteSlot  = function(slot) S:ClearSlot(slot) end,
        canContinue = function(save) return save.campaign ~= nil end,
        formatInfo  = function(save)
            local L, c, parts = Loc(), save.campaign, {}
            if c then
                parts[1] = string.format(L.slot_info, c.currentLevel, ArcadiaNexus.CampaignProgress.TotalStars(c)) .. " " .. STAR .. " · " .. L["diff_" .. c.difficulty]
            end
            if save.endless then
                parts[#parts + 1] = string.format(L.slot_endless, (tonumber(save.endless.run.cleared) or 0) + 1)
                -- Schwierigkeit des Endlos-Laufs nur, wenn sie nicht schon bei der Kampagne steht: Die Zeile ist schmal.
                local diff = save.endless.difficulty
                if ArcadiaNexus.KF_Logic.DIFFS[diff or ""] and not (c and c.difficulty == diff) then parts[#parts + 1] = L["diff_" .. diff] end
            end
            return table.concat(parts, " · ")
        end,
        onContinue  = function(slot)
            if not E:Continue(slot) then S:SetActiveSlot(slot); R:ShowMap(slot) end
        end,
    })
    self._slotMenu = menu
    menu._newBtn:SetScript("OnClick", function()
        local slot, L = menu:GetSelected(), Loc()
        local function Start() if E:NewCampaign(slot, S:Get("difficulty")) then R:ShowMap(slot) end end
        if not S:GetCampaign(slot) then Start(); return end
        UI.ShowChoicePopup({ parent = menu.frame, title = L.confirm_overwrite, body = string.format(L.confirm_overwrite_body, slot), buttons = {
            { label = L.btn_yes, onClick = function() UI.HideChoicePopup(menu.frame); Start() end },
            { label = L.btn_no, onClick = function() UI.HideChoicePopup(menu.frame) end },
        } })
    end)

    local endless = UI.CreateArcadiaButton(menu.frame, text.btn_endless, CFG.btn_w, CFG.btn_h)
    endless:SetPoint("BOTTOM", menu.frame, "BOTTOM", 0, 110)
    endless:SetScript("OnClick", function()
        local slot, L = menu:GetSelected(), Loc()
        local function New() E:StartEndless(slot, S:Get("difficulty")) end
        local save = S:GetEndless(slot)
        if not save then New(); return end
        UI.ShowChoicePopup({ parent = menu.frame, title = L.endless_title, body = string.format(L.endless_body, slot, (tonumber(save.run.cleared) or 0) + 1), buttons = {
            { label = L.btn_resume, onClick = function()
                UI.HideChoicePopup(menu.frame)
                if not E:ContinueEndless(slot) then R:EnterSlotMenu() end
            end },
            { label = L.btn_restart, onClick = function() UI.HideChoicePopup(menu.frame); New() end },
        } })
    end)
    self._endlessBtn = endless
end

function R:EnterSlotMenu()
    self:_HideField()
    self.state = "MENU"
    self:_SetHead(nil)
    if self._slotMenu then self._slotMenu:SetSelected(ArcadiaNexus.KF_Settings:GetActiveSlot()); self._slotMenu:Show() end
    self:_SyncControls(false)
end

-- ============================================================
-- KARTE
-- ============================================================
function R:_CreateMap()
    local UI = ArcadiaNexus.UI
    if not UI.CreateCampaignMap then return end
    local S, E, LV = ArcadiaNexus.KF_Settings, ArcadiaNexus.KF_Engine, ArcadiaNexus.KF_Levels
    self._map = UI.CreateCampaignMap({
        parent = self._canvas,
        pageSize = LV.HALL_SIZE,
        getPage = function(page)
            return { texture = ART .. "kf_map_" .. page, title = Loc()["hall_" .. page], nodes = page % 2 == 1 and MAP_NODES or MAP_NODES_MIRRORED }
        end,
        getView = function()
            local L, c = Loc(), S:GetCampaign(R._mapSlot)
            if not c then return {} end
            local count = LV:CampaignCount()
            return {
                levelCount = count, currentLevel = c.currentLevel,
                subtitle = string.format(L.map_progress, ArcadiaNexus.CampaignProgress.TotalStars(c), count * 3, L["diff_" .. c.difficulty]),
                actionLabel = c.run and string.format(L.btn_resume_level, tonumber(c.run.level) or 1) or nil,
                getLevel = function(level)
                    local def, best = LV:GetCampaignLevel(level), c.best[level]
                    local lines = { R:_GoalText(def), string.format(L.brief_par, Clock(def.par)) }
                    if best then lines[#lines + 1] = string.format(L.map_best, best.score, Clock(best.timeMs / 1000)) end
                    return {
                        unlocked = S:IsLevelUnlocked(R._mapSlot, level), stars = ArcadiaNexus.CampaignProgress.GetStars(c, level),
                        tooltipTitle = string.format(L.brief_title, LV:LevelInHall(level), LevelText(def, "name")),
                        tooltipText = table.concat(lines, "\n"),
                    }
                end,
            }
        end,
        onSelect = function(level) E:StartLevel(R._mapSlot, level) end,
        onAction = function() if not E:Continue(R._mapSlot) then R:ShowMap(R._mapSlot) end end,
    })
end

function R:ShowMap(slot)
    local campaign = ArcadiaNexus.KF_Settings:GetCampaign(slot)
    if not campaign or not self._map then self:EnterIdleState(); return end
    self:_HideField()
    self.state, self._mapSlot = "MAP", slot
    self:_SetHead(nil)
    self:_SyncControls(false)
    self._map:Show(campaign.run and tonumber(campaign.run.level) or campaign.currentLevel)
end

-- ============================================================
-- FELD
-- ============================================================
--- Alles aus, was zu einem Level, der Karte, dem Menü oder dem Logo gehört. Danach baut der Aufrufer seine Ansicht auf.
function R:_HideField()
    self:HidePause()
    self._briefing:Hide()
    self._resultPortrait:Hide()
    self._logo:Hide()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    if self._slotMenu then self._slotMenu:Hide() end
    if self._map then self._map:Hide() end
    self._view:Clear()
    self._gridHolder:Hide()
    self:_ShowHUD(nil)
    self.keyFrame:EnableKeyboard(false)
    self.keyFrame:Hide()
end

function R:OnGameStarted(board)
    self:_HideField()
    self.state = "PLAYING"
    self:_SetHead(board)
    self:_SyncControls(true)
    self:_ShowHUD(board)
    self.keyFrame:Show()
    self.keyFrame:EnableKeyboard(true)
    self._gridHolder:Show()
    self._hall:SetTexture(ART .. "kf_hall_" .. board.def.hall, "CLAMP", "CLAMP", "TRILINEAR")
    self._view:Rebuild(board)
    self:UpdateHUD(board)
end

function R:OnFrame(board, events, dt)
    self._view:Sync(board, events, dt)
    self:UpdateHUD(board)
end

--- Endlos-Modus: Das geschaffte Level bleibt kurz stehen.
function R:OnEndlessCleared(board)
    self.state = "CLEARED"
    self:_SyncControls(false)
    self._view:Banner(string.format(Loc().endless_cleared, board.run.cleared + 1, board.score))
end

function R:EnterIdleState()
    self:_HideField()
    self.state = "IDLE"
    self:_SetHead(nil)
    self._logo:Show()
    self:_SyncControls(false)
end

-- ============================================================
-- ERGEBNIS
-- ============================================================
local CAUSE = { FALL = "result_fall", STEAM = "result_steam", PRESSURE = "result_pressure" }

function R:_ShowEndlessResult(board)
    local L, UI, E = Loc(), ArcadiaNexus.UI, ArcadiaNexus.KF_Engine
    local data = board.resultData or {}
    local st, score = data.stats, data.score
    self.state = "LOST"
    self:_SyncControls(false)
    UI.ShowArcadeResult(self._fieldFrame, {
        title = L.result_endless_title, titleColor = { 1, 0.84, 0 }, score = score, gameId = "KEGFALL", difficulty = board.difficulty, result = data.result,
        newHighscore = score > (board.oldBest or 0), xp = data.awardedXP or 0, gold = data.awardedGold or 0, L = L,
        lines = { L[CAUSE[board.cause] or "result_keg"], string.format(L.result_levels, st.cleared), string.format(L.result_time, Clock(st.timeMs / 1000)),
            string.format(L.result_jumped, st.jumped), string.format(L.result_steered, st.smashed + st.loaded) },
        onShow = function() R:_ShowMood(st.cleared >= 5 and "joy" or "calm") end,
        isCurrent = function() return E.board == board and E.state == "GAMEOVER" end,
        onRetry = function() E:RetryLevel(board) end,
        onExit = function() E:StopGame() end,
    })
end

function R:_ShowMood(name)
    local mood = self._resultPortrait
    mood:SetMood(name)
    mood:SetFrameLevel(math.min(9000, self._fieldFrame:GetFrameLevel() + 2000))
    mood:Show()
end

function R:ShowResult(board)
    if board.run then self:_ShowEndlessResult(board); return end
    local L, UI, E = Loc(), ArcadiaNexus.UI, ArcadiaNexus.KF_Engine
    local won = board.runResult == "WIN"
    self.state = won and "WON" or "LOST"
    self:_SyncControls(false)
    local lines = {}
    if won then
        local _, fast, clean = ArcadiaNexus.KF_Logic:Stars(board)
        local function Mark(ok, text) lines[#lines + 1] = (ok and STAR .. " |cffffffff" or "|cff777777") .. text .. "|r" end
        Mark(true, L.star_done)
        Mark(fast, string.format(L.star_time, Clock(board.levelTime), Clock(board.def.par)))
        Mark(clean, L.star_clean)
        if board.record and board.record.newScore then lines[#lines + 1] = "|cffffd700" .. L.new_best .. "|r" end
    else
        lines[1] = L[CAUSE[board.cause] or "result_keg"]
        lines[2] = string.format(L.result_time, Clock(board.levelTime))
    end
    lines[#lines + 1] = string.format(L.result_jumped, board.stats.jumped)
    lines[#lines + 1] = string.format(L.result_steered, board.stats.smashed + board.stats.loaded)
    local data = board.resultData or {}
    local hasNext = won and board.level < ArcadiaNexus.KF_Levels:CampaignCount()
    UI.ShowArcadeResult(self._fieldFrame, {
        title = won and L.result_win_title or L.result_loss_title, titleColor = won and { 0.3, 1, 0.3 } or { 1, 0.3, 0.3 },
        score = board.score, gameId = "KEGFALL", difficulty = board.difficulty, result = won and "WIN" or "LOSS",
        hideHighscore = true, xp = data.awardedXP or 0, gold = data.awardedGold or 0, lines = lines, L = L,
        onShow = function() R:_ShowMood(won and "joy" or "angry") end,
        isCurrent = function() return E.board == board and E.state == "GAMEOVER" end,
        buttons = UI.ResultDialogButtons.Campaign(L, hasNext and function() E:NextLevel(board) end or nil,
            function() E:StopGame() end, function() E:RetryLevel(board) end,
            function() E:StopGame(); R:EnterIdleState() end),
    })
end

-- ============================================================
-- REGISTRIERUNG (Datei-Ebene)
-- ============================================================
-- [GAMEHUB_REGISTERED]
ArcadiaNexus.RegisterGame({ save = { slots = 3 }, slash = { "/kegfall" },
    id        = "KEGFALL",
    label     = "Kegfall",
    renderer  = "KF_Renderer",
    engine    = "KF_Engine",
    container = "_kfContainer",
    category  = "ARCADE",
    addedIn   = "1.3.0",
    logo      = ART .. "kf_logo",
    xp        = 12,
    -- Gamepad: derselbe Weg wie die Tastatur (E:HandleKeyDown/Up, eigenes Token).
    input = {
        actions = {
            { id = "UP",    key = "UP",    pad = "PADDUP",     hold = true, labelKey = "pad_action_up" },
            { id = "DOWN",  key = "DOWN",  pad = "PADDDOWN",   hold = true, labelKey = "pad_action_down" },
            { id = "LEFT",  key = "LEFT",  pad = "PADDLEFT",   hold = true, labelKey = "pad_action_left" },
            { id = "RIGHT", key = "RIGHT", pad = "PADDRIGHT",  hold = true, labelKey = "pad_action_right" },
            { id = "JUMP",  key = "SPACE", pad = "PAD1",       labelKey = "pad_action_jump" },
            { id = "USE",   key = "E",     pad = "PAD2",       hold = true, labelKey = "pad_action_use" },
            { id = "PAUSE", key = "P",     pad = "PADFORWARD", labelKey = "pad_action_pause" },
        },
        send = function(key, down)
            local E = ArcadiaNexus.KF_Engine
            if down then E:HandleKeyDown(key, "PAD:" .. key) else E:HandleKeyUp(key, "PAD:" .. key) end
        end,
    },
})

local ArcadiaNexus = _G.ArcadiaNexus
-- ============================================================
--  ArcadiaNexus
--  Games/GoblinBlast/Renderer.lua
--
--  Fenster nach docs/GDD/GoblinBlast/01_GDD.md §2, für Kampagne und Endlos-Modus gleich:
--    Rahmen 620×514 mit Kopfzeile, Öffnung 560×436, darin Feld 13×11 zu 36 px und rechts die Anzeigenspalte.
--  Das Feld selbst zeichnet Sprites.lua. Rahmen, Hintergrund und Vorarbeiter sind Platzhalter (Entwurf §12 Schritt 4).
--
--  Ablauf: Logo → Speichermenü → Karte (Kampagne) oder direkt ins Feld (Endlos).
--  R.state: IDLE | MENU | MAP | BRIEFING | PLAYING | PAUSED | LEVELWIN | WON | LOST
-- ============================================================

ArcadiaNexus.GB_Renderer = {}
local R = ArcadiaNexus.GB_Renderer

local CFG = {
    -- Öffnung auf der Leinwand; Lagen darunter gelten in der Öffnung
    field_x = 20, field_y = 36, field_w = 560, field_h = 436,
    grid_x = 4, grid_y = 20, tile = 36,
    col_x = 480, col_y = 22, col_w = 76, col_h = 44, col_gap = 5,
    frame_w = 620, frame_h = 514,
    head_y = 235,                 -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo = 400,
    dd_w = 120, btn_w = 144, btn_h = 32,
}

local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\GoblinBlast\\assets\\"
local WHITE  = "Interface\\Buttons\\WHITE8X8"
local HEART  = "|TInterface\\AddOns\\ArcadiaNexus\\Shared\\Lives\\heart.tga:14:16|t"
local STAR   = "|A:auctionhouse-icon-favorite:16:16|a"
-- Knoten auf dem Gang der Kartenseiten (Anteile von Breite und Höhe), berechnet von docs/GDD/GoblinBlast/bau_kartenvorlagen.py.
-- Die Seiten 2 und 4 sind gespiegelt gemalt.
local MAP_NODES = { { 0.166, 0.787 }, { 0.550, 0.787 }, { 0.904, 0.694 }, { 0.664, 0.602 }, { 0.322, 0.602 },
    { 0.096, 0.509 }, { 0.342, 0.416 }, { 0.684, 0.416 }, { 0.894, 0.336 }, { 0.500, 0.256 } }
local MAP_NODES_MIRRORED = {}
for i, node in ipairs(MAP_NODES) do MAP_NODES_MIRRORED[i] = { 1 - node[1], node[2] } end

-- Anzeigenspalte je Spielart, von oben nach unten
local ROWS = {
    campaign = { "lives", "score", "bombs", "radius", "speed", "gear", "goal", "time" },
    endless  = { "lives", "score", "best", "bombs", "radius", "goal", "time", "total" },
}

R.state = "IDLE"

local function Loc() return ArcadiaNexus.GetLocaleTable("GOBLINBLAST") end
local function Clock(seconds) return ArcadiaNexus.Format.SecondsMMSS(math.floor(seconds or 0), false) end
--- Auftrag in einem Satz; beim Boss mit seinem Namen.
local function BriefText(def)
    local key = def.goal == "boss" and ArcadiaNexus.GB_LevelFormat.BOSS[def.hall] or def.goal
    return Loc()["brief_" .. key]
end
local function LevelText(def, key)
    return def[key .. (GetLocale and GetLocale() == "deDE" and "_de" or "_en")] or ""
end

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
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end

    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_GB_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    ArcadiaNexus._gbContainer = f

    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide("GOBLINBLAST", ArcadiaNexus.GB_Engine, function(E)
            if E.state == "PLAYING" or E.state == "LEVELWIN" or E.state == "PAUSED" or E.state == "BRIEFING" then
                E:SaveAndPause()
            end
        end)
        if ArcadiaNexus.GB_Engine.state == "IDLE" then R:EnterIdleState() end
    end)
end

function R:_CreateFieldFrame()
    local Logic = ArcadiaNexus.GB_Logic
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    local bg = field:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetTexture(ASSETS .. "gb_window")
    bg:SetAllPoints(field)
    self._bgTex = bg

    local holder = CreateFrame("Frame", nil, field)
    holder:SetSize(Logic.GRID_W * CFG.tile, Logic.GRID_H * CFG.tile)
    holder:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.grid_x, -CFG.grid_y)
    holder:Hide()
    self._gridHolder = holder
    self._view = ArcadiaNexus.GB_Sprites.New(holder, CFG.tile)

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, ASSETS .. "gb_logo", { w = CFG.logo, h = CFG.logo, x = 0, y = 0 })
end

--- Rahmen um das ganze Fenster, außerhalb der Öffnung deckend; oben die Kopfzeile.
function R:_CreateBorderFrame()
    local canvas = self._canvas
    local bf = CreateFrame("Frame", nil, canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 10)
    self._borderFrame = bf
    local art = bf:CreateTexture(nil, "ARTWORK")
    art:SetTexture(ASSETS .. "gb_frame")
    art:SetAllPoints(bf)

    self._headFS = bf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w - 60)   -- zwischen den Eckbeschlägen
end

--- Kopfzeile: „Halle 1 · Level 3 · Ausgang finden“ oder „Endlos · Level 5“; ohne Level nur der Spielname.
function R:_SetHead(board)
    local L = Loc()
    if not board then self._headFS:SetText(L.menu_title)
    elseif board.mode == "campaign" then
        self._headFS:SetText(string.format(L.head_campaign, board.def.hall,
            ArcadiaNexus.GB_Levels:LevelInHall(board.level), L["goal_" .. board.goal]))
    else self._headFS:SetText(string.format(L.head_endless, board.level)) end
end

function R:_CreateKeyFrame()
    if self.keyFrame then return end
    local kf = CreateFrame("Frame", nil, self._canvas)
    kf:SetAllPoints(self._canvas)
    ArcadiaNexus.UI.SetKeyPropagation(kf, false)
    kf:EnableKeyboard(false)
    kf:SetScript("OnKeyDown", function(_, key)
        local mapped = {
            w = "W", a = "A", s = "S", d = "D",
            W = "W", A = "A", S = "S", D = "D",
            UP = "UP", DOWN = "DOWN", LEFT = "LEFT", RIGHT = "RIGHT",
            SPACE = "SPACE", E = "E", e = "E", ESCAPE = "ESCAPE", P = "P", p = "P",
        }
        local k = mapped[key]
        ArcadiaNexus.UI.SetKeyPropagation(kf, not k or GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()~=nil
            or ArcadiaNexus.GB_Engine:DialogOpen())
        if k then ArcadiaNexus.GB_Engine:HandleKeyDown(k) end
    end)
    kf:SetScript("OnKeyUp", function(_, key)
        local mapped = {
            SPACE="SPACE", E="E", e="E", ESCAPE="ESCAPE", P="P", p="P",
            w = "W", a = "A", s = "S", d = "D",
            W = "W", A = "A", S = "S", D = "D",
            UP = "UP", DOWN = "DOWN", LEFT = "LEFT", RIGHT = "RIGHT",
        }
        local k = mapped[key]
        if k then ArcadiaNexus.GB_Engine:HandleKeyUp(k) end
    end)
    self.keyFrame = kf
end

-- ============================================================
-- ANZEIGENSPALTE
-- ============================================================
function R:_CreateHUD()
    local UI, L = ArcadiaNexus.UI, Loc()
    self._hudBox, self._hud = {}, {}
    for _, list in pairs(ROWS) do
        for _, key in ipairs(list) do
            if not self._hudBox[key] then
                local box, fs = UI.CreateHudStatBox(self._fieldFrame, {
                    w = CFG.col_w, h = CFG.col_h, point = "TOPLEFT", relativePoint = "TOPLEFT", x = CFG.col_x, y = -CFG.col_y,
                    alpha = 0.75, shown = false, font = "GameFontNormalSmall", justifyH = "CENTER",
                    frameLevel = self._fieldFrame:GetFrameLevel() + 3,
                })
                fs:SetWidth(CFG.col_w - 4)
                self._hudBox[key], self._hud[key] = box, fs
            end
        end
    end
    for _, key in ipairs({ "bombs", "radius", "speed", "gear" }) do
        local box = self._hudBox[key]
        box:EnableMouse(true)
        box:SetScript("OnEnter", function() if UI.ShowFrameTooltip then UI.ShowFrameTooltip(box, L["lbl_" .. key], key == "gear" and L.gear_tooltip or L.hud_tooltip) end end)
        box:SetScript("OnLeave", function() if UI.HideFrameTooltip then UI.HideFrameTooltip() end end)
    end

    -- Zündschnur als schrumpfender Balken unter der Restzeit
    local bar = self._hudBox.goal:CreateTexture(nil, "OVERLAY")
    bar:SetTexture(WHITE)
    bar:SetVertexColor(1, 0.55, 0.15)
    bar:SetPoint("BOTTOMLEFT", self._hudBox.goal, "BOTTOMLEFT", 4, 3)
    bar:SetSize(CFG.col_w - 8, 4)
    bar:Hide()
    self._fuseBar = bar
end

--- mode = "campaign", "endless" oder nil (Spalte aus)
function R:_ShowHUD(mode)
    for _, box in pairs(self._hudBox) do box:Hide() end
    for i, key in ipairs(mode and ROWS[mode] or {}) do
        local box = self._hudBox[key]
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", self._fieldFrame, "TOPLEFT", CFG.col_x, -(CFG.col_y + (i - 1) * (CFG.col_h + CFG.col_gap)))
        box:Show()
    end
end

-- Highscore fürs HUD höchstens einmal pro Sekunde lesen; UpdateHUD läuft in jedem Frame (PLAN_AUDIT_2026-11-22, G-30).
local hsCache = { diff = nil, value = 0, at = -1 }
local function BestScore(difficulty)
    local now = GetTime and GetTime() or 0
    if hsCache.diff ~= difficulty or now >= hsCache.at then
        local SM = ArcadiaNexus.ScoreManager
        hsCache.diff, hsCache.at = difficulty, now + 1
        hsCache.value = SM and SM:GetBestScore("GOBLINBLAST", difficulty) or 0
    end
    return hsCache.value
end

function R:_Stat(key, label, value) self._hud[key]:SetText(label .. "\n|cffffffff" .. value .. "|r") end

function R:UpdateHUD(board)
    local L, p = Loc(), board.player
    self:_Stat("lives", L.lbl_lives, string.rep(HEART, math.max(0, board.lives or 0)))
    self:_Stat("score", L.lbl_score, tostring(board.score or 0))
    self:_Stat("bombs", L.lbl_bombs, string.format("%d/%d", math.max(0, p.bombsMax - p.bombsActive), p.bombsMax))
    self:_Stat("radius", L.lbl_radius, tostring(p.radius))
    if board.mode == "campaign" then
        self:_Stat("speed", L.lbl_speed, string.format("%.1f", p.speed))
        local gear = {}
        for _, key in ipairs(ArcadiaNexus.GB_LevelFormat.GEAR) do if p[key] then gear[#gear + 1] = L["gear_" .. key] end end
        self:_Stat("gear", L.lbl_gear, #gear > 0 and table.concat(gear, " ") or "–")
        self._fuseBar:Hide()
        local boss = board.goal == "boss" and ArcadiaNexus.GB_Logic:GetBoss(board)
        if board.goal == "boss" then
            self:_Stat("goal", L.lbl_boss, (boss and boss.hp or 0) .. " " .. HEART)
        elseif board.goal == "exit" then
            self:_Stat("goal", L.lbl_exit, ArcadiaNexus.GB_Logic:ExitOpen(board) and L.exit_open or L.exit_hidden)
        elseif board.goal == "target" then
            local left = 0
            for _ in pairs(board.targets) do left = left + 1 end
            self:_Stat("goal", L.lbl_target, string.format("%d / %d", board.targetCount - left, board.targetCount))
        elseif board.goal == "escape" then
            local left = math.max(0, board.fuse - board.levelTime)
            self:_Stat("goal", L.lbl_fuse, Clock(left))
            self._fuseBar:SetWidth(math.max(1, (CFG.col_w - 8) * left / board.fuse))
            self._fuseBar:Show()
        else self:_Stat("goal", L.lbl_enemies, tostring(#board.enemies)) end
        local late = board.levelTime > board.lvl.parTime
        self._hud.time:SetText(string.format("%s\n|cff%s%s|r / %s", L.lbl_time, late and "ff6666" or "ffffff",
            Clock(board.levelTime), Clock(board.lvl.parTime)))
    else
        self._fuseBar:Hide()
        self:_Stat("best", L.lbl_highscore, tostring(BestScore(board.difficulty)))
        self:_Stat("goal", L.lbl_enemies, tostring(#board.enemies))
        self:_Stat("time", L.lbl_level_time, Clock(board.levelTime))
        self:_Stat("total", L.lbl_total_time, Clock(board.time))
    end
end

-- ============================================================
-- BEDIENLEISTE
-- ============================================================
--- Die laufende Schwierigkeit gehört zum Lauf bzw. auf der Karte zum Speicherplatz; sonst gilt die Einstellung.
function R:_ShownDifficulty()
    local E, S = ArcadiaNexus.GB_Engine, ArcadiaNexus.GB_Settings
    local campaign = self.state == "MAP" and self._mapSlot and S:GetCampaign(self._mapSlot)
    if campaign then return campaign.difficulty end
    return E.board and E.state ~= "IDLE" and E.state ~= "GAMEOVER" and E.board.difficulty or S:Get("difficulty")
end

function R:_CreateControls()
    local L, UI, S = Loc(), ArcadiaNexus.UI, ArcadiaNexus.GB_Settings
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
    self._exitBtn:Hide()
    self._pauseBtn = Button(L.btn_pause, 3, function() ArcadiaNexus.GB_Engine:TogglePause() end)
    self._pauseBtn:Hide()
end

--- Ein Schritt zurück: Level → Karte → Speichermenü → Logo; der Endlos-Modus geht direkt zum Logo.
function R:_OnExit()
    local E = ArcadiaNexus.GB_Engine
    if self.state == "MENU" then self:EnterIdleState()
    elseif self.state == "MAP" then self:EnterSlotMenu()
    elseif E.state ~= "IDLE" then E:StopGame() end
end

function R:_SyncControls(locked)
    local L, E = Loc(), ArcadiaNexus.GB_Engine
    self._diffDropdown:SetEnabled(not locked and self.state ~= "MAP"); self._diffDropdown:RefreshDisplay()
    if locked then self._pauseBtn:Show() else self._pauseBtn:Hide() end
    self._exitBtn:SetLabel(self.state == "MAP" and L.btn_slots
        or self.state ~= "IDLE" and self.state ~= "MENU" and E:IsCampaign() and L.btn_map or L.btn_exit)
end

-- ============================================================
-- PAUSE UND EINSATZBESPRECHUNG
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
    brief:SetScript("OnClick", function() ArcadiaNexus.GB_Engine:EndBriefing() end)
    local foreman = brief:CreateTexture(nil, "ARTWORK")
    foreman:SetTexture(ASSETS .. "gb_foreman_calm")
    foreman:SetSize(150, 150)
    foreman:SetPoint("LEFT", brief, "LEFT", 30, 10)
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

    -- Vorarbeiter neben dem Ergebnis; liegt über dem Dialog, reicht aber nicht bis zu dessen Knöpfen.
    local mood = CreateFrame("Frame", nil, field)
    mood:SetFrameStrata("FULLSCREEN_DIALOG")
    mood:SetSize(130, 130)
    mood:SetPoint("BOTTOMLEFT", field, "BOTTOMLEFT", -10, 6)
    mood.tex = mood:CreateTexture(nil, "ARTWORK")
    mood.tex:SetAllPoints(mood)
    mood:Hide()
    self._foreman = mood
end

--- Nach einem Sieg jubelt der Vorarbeiter, nach einer Niederlage tobt er. Aufruf über onShow des Dialogs.
function R:_ShowForeman(won)
    local mood = self._foreman
    mood.tex:SetTexture(ASSETS .. (won and "gb_foreman_joy" or "gb_foreman_angry"))
    mood:SetFrameLevel(math.min(9000, self._fieldFrame:GetFrameLevel() + 2000))
    mood:Show()
end

function R:ShowBriefing(board)
    local L, brief, def = Loc(), self._briefing, board.def
    self.state = "BRIEFING"
    brief._title:SetText(string.format(L.brief_title, ArcadiaNexus.GB_Levels:LevelInHall(board.level), LevelText(def, "name")))
    brief._goal:SetText(BriefText(def))
    brief._tip:SetText(LevelText(def, "tip"))
    brief._par:SetText(string.format(L.brief_par, Clock(def.par)))
    brief:Show()
    self._pauseBtn:Hide()
end

function R:OnBriefingEnd(board)
    self.state = "PLAYING"
    self._briefing:Hide()
    self:_SyncControls(true)
    self:UpdateHUD(board)
end

function R:ShowPause()
    self.state = "PAUSED"
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self._foreman:Hide()          -- kommt mit dem Ergebnis zurück (ShowLevelWin)
    self._pauseOverlay:Show()
    self._pauseBtn:SetLabel(Loc().btn_resume)
    self:_SyncControls(true)
end

function R:HidePause()
    self._pauseOverlay:Hide()
    self._pauseBtn:SetLabel(Loc().btn_pause)
    self.state = ArcadiaNexus.GB_Engine.state
end

-- ============================================================
-- SPEICHERMENÜ
-- ============================================================
local function Ask(parent, title, body, yes, onYes, no, onNo)
    local UI = ArcadiaNexus.UI
    local function Close(fn) return function() UI.HideChoicePopup(parent); if fn then fn() end end end
    UI.ShowChoicePopup({ parent = parent, title = title, body = body,
        buttons = { { label = yes, onClick = Close(onYes) }, no and { label = no, onClick = Close(onNo) } or nil } })
end

function R:ShowInvalidSave()
    local L = Loc()
    local parent = self._slotMenu and self._slotMenu:IsShown() and self._slotMenu.frame or self._fieldFrame
    Ask(parent, L.invalid_save_title, L.invalid_save_body, L.btn_exit)
end

function R:_CreateSlotMenu()
    local UI, text, S, E = ArcadiaNexus.UI, Loc(), ArcadiaNexus.GB_Settings, ArcadiaNexus.GB_Engine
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
            local parts, c, L = {}, save.campaign, Loc()
            if c then
                parts[1] = string.format(L.slot_info, c.currentLevel, ArcadiaNexus.CampaignProgress.TotalStars(c)) .. " " .. STAR
                    .. " · " .. L["diff_" .. c.difficulty]
            end
            if save.endless then
                parts[#parts + 1] = string.format(L.slot_endless, tonumber(save.endless.level) or 1)
                -- Schwierigkeit des Endlos-Laufs nur, wenn sie nicht schon bei der Kampagne steht: Die Zeile ist schmal.
                local diff = save.endless.diff or save.endless.difficulty
                if ArcadiaNexus.GB_Logic.DIFFS[diff or ""] and not (c and c.difficulty == diff) then parts[#parts + 1] = L["diff_" .. diff] end
            end
            return table.concat(parts, " · ")
        end,
        onContinue  = function(slot)
            if not E:ContinueCampaign(slot) then S:SetActiveSlot(slot); R:ShowMap(slot) end
        end,
    })
    self._slotMenu = menu

    -- Rückfrage nur, wenn wirklich eine Kampagne überschrieben würde. Ein Endlos-Lauf im selben Platz bleibt.
    menu._newBtn:SetScript("OnClick", function()
        local slot, L = menu:GetSelected(), Loc()
        local function Start() if E:NewCampaign(slot, S:Get("difficulty")) then R:ShowMap(slot) end end
        if S:GetCampaign(slot) then
            Ask(menu.frame, L.confirm_overwrite, string.format(L.confirm_overwrite_body, slot), L.btn_yes, Start, L.btn_no)
        else Start() end
    end)

    local endless = UI.CreateArcadiaButton(menu.frame, text.btn_endless, CFG.btn_w, CFG.btn_h)
    endless:SetPoint("BOTTOM", menu.frame, "BOTTOM", 0, 110)
    endless:SetScript("OnClick", function()
        local slot, L = menu:GetSelected(), Loc()
        local function New() E:StartGame({ slot = slot, mode = "new", difficulty = S:Get("difficulty") }) end
        if S:LoadSlot(slot) then
            Ask(menu.frame, L.endless_title, string.format(L.endless_body, slot),
                L.btn_resume, function() E:StartGame({ slot = slot, mode = "continue" }) end, L.btn_restart, New)
        else New() end
    end)
    self._endlessBtn = endless
end

function R:EnterSlotMenu()
    self:_HideField()
    self.state = "MENU"
    self:_SetHead(nil)
    self._logoTex:Hide(); self._startBtn:Hide(); self._exitBtn:Show()
    if self._slotMenu then self._slotMenu:SetSelected(ArcadiaNexus.GB_Settings:GetActiveSlot()); self._slotMenu:Show() end
    self:_SyncControls(false)
end

-- ============================================================
-- KARTE
-- ============================================================
function R:_CreateMap()
    local UI = ArcadiaNexus.UI
    if not UI.CreateCampaignMap then return end
    local S, E, LV = ArcadiaNexus.GB_Settings, ArcadiaNexus.GB_Engine, ArcadiaNexus.GB_Levels
    self._map = UI.CreateCampaignMap({
        parent = self._canvas,
        pageSize = LV.HALL_SIZE,
        getPage = function(page)
            return { texture = ASSETS .. "gb_map_" .. page, title = Loc()["hall_" .. page],
                nodes = page % 2 == 1 and MAP_NODES or MAP_NODES_MIRRORED }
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
                    local lines = { BriefText(def), string.format(L.brief_par, Clock(def.par)) }
                    if best then lines[#lines + 1] = string.format(L.map_best, best.score, Clock(best.timeMs / 1000)) end
                    return {
                        unlocked = S:IsLevelUnlocked(R._mapSlot, level), stars = ArcadiaNexus.CampaignProgress.GetStars(c, level),
                        special = def.goal == "boss", tooltipTitle = string.format(L.brief_title, LV:LevelInHall(level), LevelText(def, "name")),
                        tooltipText = table.concat(lines, "\n"),
                    }
                end,
            }
        end,
        onSelect = function(level) E:StartLevel(R._mapSlot, level) end,
        onAction = function() if not E:ContinueCampaign(R._mapSlot) then R:ShowMap(R._mapSlot) end end,
    })
end

function R:ShowMap(slot)
    local campaign = ArcadiaNexus.GB_Settings:GetCampaign(slot)
    if not campaign or not self._map then self:EnterIdleState(); return end
    self:_HideField()
    self.state, self._mapSlot = "MAP", slot
    self:_SetHead(nil)
    self._logoTex:Hide(); self._startBtn:Hide(); self._exitBtn:Show()
    self:_SyncControls(false)
    self._map:Show(campaign.run and tonumber(campaign.run.level) or campaign.currentLevel)
end

-- ============================================================
-- FELD
-- ============================================================
--- Alles aus, was zu einem Level, der Karte oder dem Menü gehört. Danach baut der Aufrufer seine Ansicht auf.
function R:_HideField()
    self:HidePause()
    self._briefing:Hide()
    self._foreman:Hide()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    if self._slotMenu then self._slotMenu:Hide() end
    if self._map then self._map:Hide() end
    self._view:Clear()
    self._gridHolder:Hide()
    self:_ShowHUD(nil)
    self.keyFrame:EnableKeyboard(false)
    self.keyFrame:Hide()
end

function R:_ShowField(board)
    self:_HideField()
    self.state = "PLAYING"
    self:_SetHead(board)
    self._logoTex:Hide(); self._startBtn:Hide(); self._exitBtn:Show()
    self:_SyncControls(true)
    self:_ShowHUD(board.mode == "campaign" and "campaign" or "endless")
    self.keyFrame:Show()
    self.keyFrame:EnableKeyboard(true)
    self._gridHolder:Show()
    self._view:Rebuild(board)
    self._view:Sync(board)
    self:UpdateHUD(board)
end

function R:OnGameStarted(board) self:_ShowField(board) end
function R:OnLevelAdvanced(board) self:_ShowField(board) end

function R:OnFrame(board, events)
    for _, ev in ipairs(events) do
        if ev.type == "wall" then self._view:Rebuild(board); break end
    end
    self._view:Sync(board)
    self:UpdateHUD(board)
end

function R:EnterIdleState()
    self:_HideField()
    self.state = "IDLE"
    self:_SetHead(nil)
    self._logoTex:Show()
    self._exitBtn:Hide()
    self._startBtn:Show()
    self:_SyncControls(false)
end

-- ============================================================
-- ERGEBNISSE
-- ============================================================
local function Rewards(board)
    local data = board.resultData
    return data and data.awardedXP or 0, data and data.awardedGold or 0
end

function R:ShowCampaignResult(board)
    local L, UI, E = Loc(), ArcadiaNexus.UI, ArcadiaNexus.GB_Engine
    local won = board.runResult == "WIN"
    self.state = won and "WON" or "LOST"
    self:_SyncControls(false)
    local lines = {}
    if won then
        local _, fast, clean = ArcadiaNexus.GB_Logic:CampaignStars(board)
        local function Mark(ok, text) lines[#lines + 1] = (ok and STAR .. " |cffffffff" or "|cff777777") .. text .. "|r" end
        Mark(true, L.star_done)
        Mark(fast, string.format(L.star_time, Clock(board.levelTime), Clock(board.lvl.parTime)))
        Mark(clean, L.star_clean)
        if board.record and board.record.newScore then lines[#lines + 1] = "|cffffd700" .. L.new_best .. "|r" end
    else
        lines[1] = board.burned and L.result_burned or BriefText(board.def)
        lines[2] = string.format(L.result_time, Clock(board.levelTime))
    end
    lines[#lines + 1] = string.format(L.result_crates, board.stats.walls)
    lines[#lines + 1] = string.format(L.result_enemies, board.stats.enemies)
    local xp, gold = Rewards(board)
    local hasNext = won and board.level < ArcadiaNexus.GB_Levels:CampaignCount()
    UI.ShowArcadeResult(self._fieldFrame, {
        title = won and (board.goal == "boss" and L.result_boss_title or L.result_level_win_title) or L.result_level_loss_title,
        titleColor = won and { 0.3, 1, 0.3 } or { 1, 0.3, 0.3 },
        score = board.score, gameId = "GOBLINBLAST", difficulty = board.difficulty, result = won and "WIN" or "LOSS",
        hideHighscore = true, xp = xp, gold = gold, lines = lines, L = L, onShow = function() R:_ShowForeman(won) end,
        isCurrent = function() return E.board == board and E.state == "GAMEOVER" end,
        buttons = UI.ResultDialogButtons.Campaign(L, hasNext and function() E:NextLevel(board) end or nil,
            function() E:StopGame() end, function() E:RetryLevel(board) end,
            function() E:StopGame(); R:EnterIdleState() end),
    })
end

local function EndlessLines(board, withTimeBonus)
    local L = Loc()
    local lines = {
        string.format(L.result_level, board.level),
        string.format(L.result_walls, board.stats.walls),
        string.format(L.result_enemies, board.stats.enemies),
        string.format(L.result_time, Clock(board.time)),
    }
    if withTimeBonus and (board.lastTimeBonus or 0) > 0 then
        lines[#lines + 1] = string.format(L.result_time_bonus, board.lastTimeBonus)
    end
    return lines
end

function R:ShowLevelWin(board)
    local L, UI, E = Loc(), ArcadiaNexus.UI, ArcadiaNexus.GB_Engine
    self.state = "LEVELWIN"; self:_SyncControls(true)
    UI.ShowArcadeResult(self._fieldFrame, {
        title = L.result_level_win_title, titleColor = { 0.3, 1, 0.3 }, score = board.score, result = "WIN", xp = 0, gold = 0,
        hideHighscore = true, lines = EndlessLines(board, true), L = L, onShow = function() R:_ShowForeman(true) end,
        isCurrent = function() return E.board == board and E.state == "LEVELWIN" end,
        buttons = { { label = L.btn_next_level, onClick = function() E:ContinueToNextLevel(board) end },
            { label = L.btn_exit, onClick = function() E:StopGame() end } },
    })
end

function R:_ShowEndlessEnd(board, won, isNewHighscore)
    local L, E = Loc(), ArcadiaNexus.GB_Engine
    self.state = won and "WON" or "LOST"; self:_SyncControls(false)
    local xp, gold = Rewards(board)
    ArcadiaNexus.UI.ShowArcadeResult(self._fieldFrame, {
        title = won and L.result_final_win_title or L.result_loss_title,
        titleColor = won and { 1, 0.84, 0 } or { 1, 0.3, 0.3 },
        score = board.score, gameId = "GOBLINBLAST", difficulty = board.difficulty, result = won and "WIN" or "LOSS",
        newHighscore = isNewHighscore, xp = xp, gold = gold, lines = EndlessLines(board, won), L = L,
        onShow = function() R:_ShowForeman(won) end,
        isCurrent = function() return E.board == board and E.state == "GAMEOVER" end,
        onRetry = function()
            E:StartGame({ slot = E.activeSlot or 1, mode = "new", difficulty = board.difficulty })
        end,
        onExit = function() E:StopGame() end,
    })
end

function R:ShowFinalWin(board, isNewHighscore) self:_ShowEndlessEnd(board, true, isNewHighscore) end
function R:OnGameLost(board, isNewHighscore) self:_ShowEndlessEnd(board, false, isNewHighscore) end

-- ============================================================
-- REGISTRIERUNG (Datei-Ebene)
-- ============================================================
-- [GAMEHUB_REGISTERED]
ArcadiaNexus.RegisterGame({ save = { slots = 3 }, slash = { "/goblinblast", "/gblast" },
    id        = "GOBLINBLAST",
    label     = "Goblin Blast",
    renderer  = "GB_Renderer",
    engine    = "GB_Engine",
    container = "_gbContainer",
    category  = "ARCADE",
    logo      = "Interface\\AddOns\\ArcadiaNexus\\Games\\GoblinBlast\\assets\\gb_logo",
    xp        = 12,
    -- Gamepad (Roadmap 1.5, Schritt 6): derselbe Weg wie die Tastatur (E:HandleKeyDown/Up, eigenes Token).
    input = {
        actions = {
            { id = "UP",    key = "UP",    pad = "PADDUP",     hold = true, labelKey = "pad_action_up" },
            { id = "DOWN",  key = "DOWN",  pad = "PADDDOWN",   hold = true, labelKey = "pad_action_down" },
            { id = "LEFT",  key = "LEFT",  pad = "PADDLEFT",   hold = true, labelKey = "pad_action_left" },
            { id = "RIGHT", key = "RIGHT", pad = "PADDRIGHT",  hold = true, labelKey = "pad_action_right" },
            { id = "BOMB",  key = "SPACE", pad = "PAD1",       labelKey = "pad_action_bomb" },
            { id = "DETONATE", key = "E",  pad = "PAD2",       labelKey = "pad_action_detonate" },
            { id = "PAUSE", key = "P",     pad = "PADFORWARD", labelKey = "pad_action_pause" },
        },
        send = function(key, down)
            local E = ArcadiaNexus.GB_Engine
            if down then E:HandleKeyDown(key, "PAD:" .. key) else E:HandleKeyUp(key, "PAD:" .. key) end
        end,
    },
})

--[[
    ArcadiaNexus
    Games/ShadowsConquest/Renderer.lua
    Nachtgärten von Suramar (docs/GDD/ShadowsConquest/01_GDD.md)

    Aufbau von hinten nach vorn: Garten (shc_garden) mit vier Schildern, Laternenfeld, Wärterin auf der Mauer, Funken, Rahmen,
    Kopfzeile. Karte, Speichermenü und Ergebnisdialog liegen darüber.

    Eine Zelle zeigt von hinten nach vorn: ruhigen Schein, Runenring (Vorschau), Laterne, Lichtschein oder Rauch beim Umschalten.
    Das Laternenbild wechselt immer sofort; Effekte laufen nebenher, und kein Klick wartet auf sie.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local R = {}
ArcadiaNexus.SC_Renderer = R

local Animate, StopAnimation = ArcadiaNexus.GameLoop.Animate, ArcadiaNexus.GameLoop.StopAnimation
local _dialogGuard = ArcadiaNexus.TimerGuard.New()

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x     = 20,
    field_y     = 36,
    field_w     = 560,
    field_h     = 436,
    board_x     = 10,            -- Laternenfeld: linke obere Ecke und Kantenlänge
    board_y     = 8,
    board       = 420,
    sign_x      = 496,           -- Schilder: Mitte und Größe
    sign_w      = 116,
    sign_h      = 40,
    puzzle_y    = 30,
    moves_y     = 76,
    best_y      = 122,
    optimal_y   = 168,
    sign_label  = 7,             -- Beschriftung über, Wert unter der Mitte des Schilds
    sign_value  = -6,
    warden_x    = 488.5,         -- Wärterin: Mitte und Unterkante des Bilds, so stehen die Füße bei y 398 auf der Mauer
    warden_y    = 403.5,
    warden      = 206,
    breath      = 0.02,          -- so viel höher wird sie beim Einatmen, die Füße bleiben stehen
    breath_time = 3.2,
    worry_moves = 2,             -- ab so wenigen übrigen Zügen ist sie besorgt (nur mit Zuglimit)
    preview_near = 0.7,          -- Deckung des Runenrings auf den Nachbarn
    glow        = 1.4,           -- ruhiger Schein brennender Laternen, Größe in Zellen
    glow_alpha  = 0.22,
    light_grow  = 0.15,          -- Anzünden: Schein wächst, dann klingt er ab
    fx_time     = 0.4,
    win_in      = 0.8,           -- so viel später kommt der Ergebnisdialog; gebucht ist dann längst
    loss_in     = 0.4,
    sparks      = 18,
    spark_time  = 1.4,
    head_y      = 235,           -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo        = 300,
    frame_w     = 620,           -- Rahmen um das ganze Fenster
    frame_h     = 514,
    dd_w        = 120,
    btn_w       = 144,
    btn_h       = 32,
    chk_size    = 20,
}

-- Raster: Laterne, Abstand, Rand zum Laternenfeld
local GRID = {
    [3] = { cell = 128, gap = 12, pad = 6 },
    [5] = { cell = 76,  gap = 8,  pad = 4 },
    [7] = { cell = 54,  gap = 5,  pad = 6 },
}

local GLOW_COLOR = { 1.00, 0.76, 0.36 }
local CLR_LABEL  = { 0.68, 0.71, 0.84 }
local CLR_VALUE  = { 0.96, 0.90, 0.72 }
local CLR_HEAD   = { 1.00, 0.91, 0.69 }
local CLR_GOOD   = { 0.40, 1.00, 0.55 }
local CLR_BAD    = { 1.00, 0.45, 0.35 }

local ADDON_PATH = "Interface\\AddOns\\ArcadiaNexus\\"
local ASSET      = ADDON_PATH .. "Games\\ShadowsConquest\\assets\\"
local LOGO       = ASSET .. "shc_logo"
local PRELOAD    = { "shc_lantern_on", "shc_lantern_off", "shc_ring", "shc_fx_glow", "shc_fx_smoke", "shc_fx_spark",
    "shc_warden_calm", "shc_warden_happy", "shc_warden_worried" }

-- State-Felder
R.frame           = nil
R.state           = "IDLE"
R._fieldFrame     = nil
R._borderFrame    = nil
R._logo           = nil
R._controlsFrame  = nil
R._startBtn       = nil
R._resumeBtn      = nil
R._moveLimitChk   = nil
R._cells          = {}
R._boardHolder    = nil
R._cellSize       = 0
R._cellPool       = nil

local function Text() return ArcadiaNexus.GetLocaleTable("SHADOWSCONQUEST") end

local function SetArt(tex, name) tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

local function CreateCellPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "ShadowsConquest.Cells",
        create = function(poolParent)
            poolParentRef = poolParent
            local wrap = CreateFrame("Frame", nil, poolParent)
            wrap._glow = Art(wrap, "BACKGROUND", "shc_fx_glow")
            wrap._glow:SetBlendMode("ADD")
            wrap._glow:SetVertexColor(GLOW_COLOR[1], GLOW_COLOR[2], GLOW_COLOR[3])
            wrap._glow:SetAlpha(CFG.glow_alpha)
            wrap._glow:SetPoint("CENTER", wrap, "CENTER", 0, 0)
            wrap._preview = Art(wrap, "BORDER", "shc_ring")
            wrap._preview:SetAllPoints(wrap)
            wrap._bg = Art(wrap, "ARTWORK")
            wrap._bg:SetAllPoints(wrap)
            wrap._flash = Art(wrap, "OVERLAY", "shc_fx_glow")
            wrap._flash:SetBlendMode("ADD")
            wrap._flash:SetVertexColor(GLOW_COLOR[1], GLOW_COLOR[2], GLOW_COLOR[3])
            wrap._flash:SetPoint("CENTER", wrap, "CENTER", 0, 0)
            wrap._smoke = Art(wrap, "OVERLAY", "shc_fx_smoke")
            wrap._btn = CreateFrame("Button", nil, wrap)
            wrap._btn:SetAllPoints(wrap)
            wrap._preview:Hide()
            wrap._flash:Hide()
            wrap._smoke:Hide()
            return wrap
        end,
        onRelease = function(wrap)
            wrap:Hide()
            wrap:ClearAllPoints()
            wrap._btn:SetScript("OnClick", nil)
            wrap._btn:SetScript("OnEnter", nil)
            wrap._btn:SetScript("OnLeave", nil)
            wrap._btn._row = nil
            wrap._btn._col = nil
            wrap._preview:Hide()
            wrap._flash:Hide()
            wrap._smoke:Hide()
            if poolParentRef then wrap:SetParent(poolParentRef) end
        end,
    })
end

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    self:_CreateFieldFrame()
    self:_CreateBorderFrame()
    self:_CreateSigns()
    self:_CreateWarden()
    self:_CreateControls()
    self:EnterIdleState()
end

-- ============================================================
-- MAIN FRAME
-- ============================================================
function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_SC_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    _G.ArcadiaNexus._scContainer = f

    f:EnableKeyboard(false)

    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide("SHADOWSCONQUEST", ArcadiaNexus.SC_Engine, function(E)
            E:SaveAndPause()
        end)
        local E=ArcadiaNexus.SC_Engine
        if E and not E._sessionId and E.state~="IDLE" then E:StopGame() end
        R:EnterIdleState()
    end)
end

-- ============================================================
-- GARTEN, LOGO, RAHMEN
-- ============================================================
function R:_CreateFieldFrame()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    -- Vorab laden: Alle Bilder liegen einmal verdeckt hinter dem deckenden Garten, so wartet kein Wechsel auf eine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "shc_garden", 0):SetAllPoints(field)

    self._logo = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.board_x + CFG.board / 2 - CFG.field_w / 2,
        y = CFG.field_h / 2 - CFG.board_y - CFG.board / 2,
    })
end

function R:_CreateBorderFrame()
    if self._borderFrame then return end
    local bf = CreateFrame("Frame", nil, self._canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 10)
    Art(bf, "ARTWORK", "shc_frame"):SetAllPoints(bf)
    self._borderFrame = bf
end

-- ============================================================
-- SCHILDER, KOPFZEILE, FUNKEN
-- ============================================================
function R:_CreateSigns()
    if self._headFS then return end
    local field, L = self._fieldFrame, Text()
    self._signLabels = {}
    local function Sign(y, label)
        local title = field:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        title:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -y + CFG.sign_label)
        title:SetText(label)
        title:SetTextColor(CLR_LABEL[1], CLR_LABEL[2], CLR_LABEL[3])
        self._signLabels[#self._signLabels + 1] = title
        local value = field:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        value:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -y + CFG.sign_value)
        value:SetTextColor(CLR_VALUE[1], CLR_VALUE[2], CLR_VALUE[3])
        return value
    end
    self.puzzleFS  = Sign(CFG.puzzle_y, L.sign_puzzle)
    self.movesFS   = Sign(CFG.moves_y, L.lbl_moves)
    self.bestFS    = Sign(CFG.best_y, L.sign_best)
    self.optimalFS = Sign(CFG.optimal_y, L.sign_optimal)

    local map = CreateFrame("Button", nil, field)
    map:SetSize(CFG.sign_w, CFG.sign_h)
    map:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -CFG.puzzle_y)
    local shine = map:CreateTexture(nil, "HIGHLIGHT")
    shine:SetAllPoints(map)
    shine:SetColorTexture(0.75, 0.80, 1.00, 0.12)
    map:SetScript("OnClick", function() ArcadiaNexus.SC_Engine:ShowMap() end)
    map:Hide()
    self._mapHudBtn = map

    self._sparkFrame = CreateFrame("Frame", nil, field)
    self._sparkFrame:SetAllPoints(field)
    self._sparkFrame:SetFrameLevel(field:GetFrameLevel() + 7)
    self._sparkFrame:Hide()
    self._sparks = {}
    for i = 1, CFG.sparks do
        local spark = Art(self._sparkFrame, "OVERLAY", "shc_fx_spark")
        spark:SetBlendMode("ADD")
        spark:SetVertexColor(0.78, 0.84, 1.00)
        self._sparks[i] = spark
    end

    local head = CreateFrame("Frame", nil, self._canvas)
    head:SetAllPoints(self._canvas)
    head:SetFrameLevel(field:GetFrameLevel() + 11)
    self._headFS = head:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self._headFS:SetPoint("CENTER", self._canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.field_w)
end

function R:_Head(text, color)
    color = color or CLR_HEAD
    self._headFS:SetText(text)
    self._headFS:SetTextColor(color[1], color[2], color[3])
end

--- Schilder: Startansicht und Spiel zeigen sie, hinter Karte und Speichermenü sind sie leer.
function R:_SetSigns(puzzle, moves, best, optimal)
    for _, label in ipairs(self._signLabels) do label:SetShown(puzzle ~= nil) end
    self.puzzleFS:SetText(puzzle or "")
    self.movesFS:SetText(moves or "")
    self.bestFS:SetText(best or "")
    self.optimalFS:SetText(optimal or "")
end

-- ============================================================
-- WÄRTERIN
-- ============================================================
function R:_CreateWarden()
    if self._wardenFrame then return end
    local f = CreateFrame("Frame", nil, self._fieldFrame)
    f:SetSize(CFG.warden, CFG.warden)
    f:SetPoint("BOTTOM", self._fieldFrame, "TOPLEFT", CFG.warden_x, -CFG.warden_y)
    f:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 6)
    self._wardenFrame = f
    self._warden = Art(f, "ARTWORK")
    self._warden:SetSize(CFG.warden, CFG.warden)
    self._warden:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
end

function R:_SetMood(mood)
    if mood == self._mood then return end
    self._mood = mood
    SetArt(self._warden, "shc_warden_" .. mood)
end

--- Stimmung allein aus dem Spielstand; die Engine meldet dafür nichts Eigenes.
local function MoodFor(gs, state)
    if state == "WIN" then return "happy" end
    if state == "GAMEOVER" then return "worried" end
    return gs.moveLimitActive and gs.movesLeft and gs.movesLeft <= CFG.worry_moves and "worried" or "calm"
end

--- Atmen in der Startansicht: Das Bild hängt an der Unterkante, darum stehen die Füße fest auf der Mauer.
function R:_SetBreath(on)
    StopAnimation(self._wardenFrame)
    self._warden:SetHeight(CFG.warden)
    if not on then return end
    local t = 0
    Animate(self._wardenFrame, function(dt)
        t = (t + dt) % CFG.breath_time
        self._warden:SetHeight(CFG.warden * (1 + CFG.breath * (1 - math.cos(t / CFG.breath_time * 2 * math.pi)) / 2))
    end)
end

-- ============================================================
-- ANZEIGE ZUM SPIELSTAND
-- ============================================================
--- Levelname in der Sprache des Clients; die Leveldaten nennen ihn deutsch. nil ohne Namen.
local function PuzzleName(name)
    if not name or name == "" then return nil end
    local LocaleText = ArcadiaNexus.LocaleText
    return LocaleText and LocaleText("SHADOWSCONQUEST", "pname_" .. name) or name
end

function R:UpdateHUD(gs)
    if not gs then return end
    local A = ArcadiaNexus
    local E, L = A.SC_Engine, Text()
    local book = A.SC_Settings:LoadSlot(E._slot)
    local best = book and book.bests[gs.puzzleIndex]
    self:_SetSigns(gs.puzzleIndex .. " / 50",
        gs.moveCount .. (gs.movesLeft and " · " .. gs.movesLeft .. " " .. L.lbl_left or ""),
        best and tostring(best.moves) or "--", tostring(gs.puzzleOptimal))
    self._mapHudBtn:Show()

    local mode = L[gs.moveLimitActive and "mode_limit" or "mode_free"]
    local name = PuzzleName(gs.puzzleName)
    if name then mode = name .. " · " .. mode end
    self:_Head(mode)
    self:_SetMood(MoodFor(gs, E.state))
end

--- Gelöst oder verloren: Die Anzeige steht sofort, der Dialog kommt etwas später, damit man den letzten Zug noch sieht.
function R:ShowResult(d)
    local A=ArcadiaNexus; local E=A.SC_Engine; local loc=Text()
    local won=d.result=='WIN'
    self:ClearPreview()
    self:_Head(won and loc.state_win or loc.state_gameover_moves, won and CLR_GOOD or CLR_BAD)
    if won then self:_PlaySparks() end
    local function owned() return E._runId==d.runId and (E.state=='WIN' or E.state=='GAMEOVER') end
    _dialogGuard:Cancel()
    _dialogGuard:After(won and CFG.win_in or CFG.loss_in, function()
        if owned() then R:_ShowResultDialog(d, owned) end
    end)
end

function R:_ShowResultDialog(d, owned)
    local A=ArcadiaNexus; local E=A.SC_Engine; local loc=Text(); local b=A.SC_Settings:LoadSlot(d.slot)
    local best=b.bests[d.gameState.puzzleIndex]
    local lines={string.format(loc.result_moves,d.stats.moves,d.gameState.puzzleOptimal),string.format(loc.result_stars,d.stars,d.bestStars or A.CampaignProgress.GetStars(b,d.gameState.puzzleIndex))}
    if best then lines[#lines+1]=loc.lbl_best_moves..': '..best.moves end
    local nextFn=nil
    if d.result=='WIN' and not d.campaignCompleted and b and A.SC_Settings:IsUnlocked(b,d.gameState.puzzleIndex+1) then
        nextFn=function() E:NextPuzzle() end
    end
    A.UI.ShowArcadeResult(self._canvas,{gameId='SHADOWSCONQUEST',difficulty=d.difficulty,title=d.result=='WIN' and d.campaignCompleted and loc.campaign_done or d.result=='WIN' and loc.state_win or loc.state_gameover_moves,result=d.result,score=d.score,xp=d.awardedXP,gold=d.awardedGold,newHighscore=d.newHighscore,lines=lines,L=loc,
        isCurrent=owned,
        buttons=A.UI.ResultDialogButtons.Campaign(loc,nextFn,function() E:ShowMap() end,function() E:RetryPuzzle() end,function() E:StopGame() end)})
end
function R:ShowPending(d)
    local A=ArcadiaNexus; local E=A.SC_Engine; local loc=A.GetLocaleTable('SHADOWSCONQUEST'); self:ClearPreview(); self:_UpdateControlLabels()
    A.UI.ShowArcadeResult(self._canvas,{title=loc.msg_pending,result='LOSS',xp=0,hideHighscore=true,L=loc,
        isCurrent=function() return E._runId==d.runId and E.state=='RESULT_PENDING' end,
        onRetry=function() E:RetryResult() end,onExit=function() E:StopGame() end})
end
function R:ShowConfirmReset(confirm)
    local A=ArcadiaNexus; local E=A.SC_Engine; local loc=A.GetLocaleTable('SHADOWSCONQUEST'); local run,rev=E._runId,E._revision
    A.UI.ShowArcadeResult(self._canvas,{title=loc.reset_title,subtitle=loc.reset_text,result='DRAW',xp=0,hideHighscore=true,L=loc,
        isCurrent=function() return E.state=='PLAYING' and E._runId==run and E._revision==rev end,
        buttons={{label=loc.btn_reset,onClick=confirm},{label=loc.btn_cancel,onClick=function() end}}})
end

-- ============================================================
-- STEUERLEISTE
-- ============================================================
function R:_CreateControls()
    if self._controlsFrame then return end
    local L  = ArcadiaNexus.GetLocaleTable("SHADOWSCONQUEST")
    local UI = ArcadiaNexus.UI
    local S  = ArcadiaNexus.SC_Settings

    local bar = UI.CreateGameControlsBar(self.frame, "wide")
    local cf = bar.frame
    self._controlsFrame = cf

    -- Segment 1: Dropdown Schwierigkeit
    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)

    local diffOptions = {
        { label = L["diff_easy"]   or "Einfach", key = "easy"   },
        { label = L["diff_normal"] or "Normal",  key = "normal" },
        { label = L["diff_hard"]   or "Schwer",  key = "hard"   },
    }
    self._diffDropdown = UI.CreateSimpleDropdown(ddAnchor, 0, 0, CFG.dd_w, "",
        diffOptions,
        function()
            return ArcadiaNexus.SC_Engine._book and ArcadiaNexus.SC_Engine._book.difficulty or S:Get("difficulty")
        end,
        function(val)
            if S then S:Set("difficulty", val) end
        end
    )

    -- Segment 2: Start/Beenden Toggle-Button
    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"] or "Spiel starten", CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.SC_Engine
        if not E then return end
        if E.state~="IDLE" and E.state~="SLOT_MENU" then E:SaveAndPause() else E:ShowSlots() end
    end)
    self._startBtn = startBtn

    -- Segment 3: Weiterspielen/Zurücksetzen Toggle-Button
    local resumeBtn = UI.CreateArcadiaButton(cf, L["btn_resume"] or "Weiterspielen", CFG.btn_w, CFG.btn_h)
    resumeBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    resumeBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.SC_Engine
        if not E then return end
        if E.state == "PLAYING" then
            E:ResetPuzzle()
        else
            E:ShowMap()
        end
    end)
    resumeBtn:Hide()
    self._resumeBtn = resumeBtn

    -- Segment 4: Zug-Limit Checkbox
    local chkHolder, chk = UI.CreateBarCheckbox(cf, L["lbl_moves_check"] or "Zug-Limit", { w = 130, h = 36, size = CFG.chk_size })
    chkHolder:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[4], bar.y.checkbox)
    chk:SetScript("OnShow", function()
        chk:SetChecked(S and S:Get("moveLimitActive") or false)
    end)
    chk:SetScript("OnClick", function()
        if S then S:Set("moveLimitActive", chk:GetChecked()) end
        R:_UpdateControlLabels()
    end)
    self._moveLimitChk = chk
end

-- ============================================================
-- TOGGLE-BUTTON LABELS
-- ============================================================
function R:_UpdateControlLabels()
    local A=ArcadiaNexus; local E=A.SC_Engine; local loc=A.GetLocaleTable('SHADOWSCONQUEST'); if not E then return end
    local lock=E:IsConfigLocked()
    if self._diffDropdown then self._diffDropdown:SetEnabled(not lock); self._diffDropdown:RefreshDisplay() end
    if self._moveLimitChk then self._moveLimitChk:SetEnabled(not lock); self._moveLimitChk:SetChecked(E._book and E._book.moveLimitActive or not E._book and A.SC_Settings:Get('moveLimitActive')) end
    if self._startBtn then self._startBtn:SetLabel(lock and loc.btn_stop or loc.btn_start) end
    if self._resumeBtn then
        if E.state=='PLAYING' then self._resumeBtn:SetLabel(loc.btn_reset); self._resumeBtn:Show()
        elseif E.state=='WIN' or E.state=='GAMEOVER' then self._resumeBtn:SetLabel(loc.btn_map); self._resumeBtn:Show()
        else self._resumeBtn:Hide() end
    end
end

function R:RenderGame(gs)
    self:HideMap(); self:HideSlotMenu(); self:_ShowPlayArea()
    self:_BuildGrid(gs)
    self:UpdateHUD(gs)
    self:_UpdateControlLabels()
end

-- ============================================================
-- LATERNENFELD
-- ============================================================
function R:_EnsureCellPool()
    if not self._cellPool then self._cellPool = CreateCellPool() end
end

function R:_BuildGrid(gs)
    self:_ClearGrid()
    self:_EnsureCellPool()

    local holder = self._boardHolder
    if not holder then
        holder = CreateFrame("Frame", nil, self._fieldFrame)
        holder:SetSize(CFG.board, CFG.board)
        holder:SetPoint("TOPLEFT", self._fieldFrame, "TOPLEFT", CFG.board_x, -CFG.board_y)
        holder:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 2)
        self._boardHolder = holder
    end
    holder:Show()

    local n, grid = gs.gridSize, GRID[gs.gridSize]
    local cell = grid.cell
    self._cells, self._cellSize = {}, cell
    for r = 1, n do
        self._cells[r] = {}
        for c = 1, n do
            local wrap = self._cellPool:Acquire({})
            wrap:SetParent(holder)
            wrap:SetSize(cell, cell)
            wrap:SetPoint("TOPLEFT", holder, "TOPLEFT",
                grid.pad + (c - 1) * (cell + grid.gap), -(grid.pad + (r - 1) * (cell + grid.gap)))
            wrap._glow:SetSize(cell * CFG.glow, cell * CFG.glow)
            wrap._btn._row = r
            wrap._btn._col = c
            wrap._btn:SetScript("OnClick", function(btn)
                local E = ArcadiaNexus.SC_Engine
                if E then E:HandleClick(btn._row, btn._col) end
            end)
            wrap._btn:SetScript("OnEnter", function(btn) R:ShowPreview(btn._row, btn._col) end)
            wrap._btn:SetScript("OnLeave", function() R:ClearPreview() end)
            wrap:Show()

            self._cells[r][c] = { wrap = wrap, btn = wrap._btn }
            self:_UpdateCell(gs, r, c)
        end
    end
end

--- Räumt das Feld ab, samt laufenden Effekten und einem noch ausstehenden Ergebnisdialog.
function R:_ClearGrid()
    _dialogGuard:Cancel()
    self:_StopEffects()
    StopAnimation(self._sparkFrame)
    self._sparkFrame:Hide()
    if self._cellPool then self._cellPool:ReleaseAll() end
    self._cells = {}
    if self._boardHolder then self._boardHolder:Hide() end
end

--- Neuer Stand: Bilder sofort wechseln, dann Schein oder Rauch auf genau den Laternen, die sich geändert haben.
function R:UpdateGrid(gs)
    if ArcadiaNexus.SC_Engine.state=="PLAYING" then ArcadiaNexus.UI.HideResultDialog(self._canvas) end
    self:_StopEffects()
    local changed = {}
    for r, row in ipairs(self._cells) do
        for c, cell in ipairs(row) do
            if self:_UpdateCell(gs, r, c) then changed[#changed + 1] = cell end
        end
    end
    if #changed > 0 then self:_PlayEffects(changed) end
end

--- true, wenn die Laterne ihren Zustand gewechselt hat.
function R:_UpdateCell(gs, r, c)
    local cell, lit = self._cells[r][c], gs.grid[r][c] == 1
    if cell.lit == lit then return false end
    cell.lit = lit
    SetArt(cell.wrap._bg, lit and "shc_lantern_on" or "shc_lantern_off")
    cell.wrap._glow:SetShown(lit)
    return true
end

-- ============================================================
-- EFFEKTE
-- ============================================================
function R:_StopEffects()
    if self._boardHolder then StopAnimation(self._boardHolder) end
    for _, row in ipairs(self._cells) do
        for _, cell in ipairs(row) do
            cell.wrap._flash:Hide()
            cell.wrap._smoke:Hide()
        end
    end
end

--- Anzünden: Schein wächst und klingt ab. Löschen: Rauch steigt auf.
function R:_PlayEffects(cells)
    local size, t = self._cellSize, 0
    local function Draw()
        local u = t / CFG.fx_time
        local grow = math.min(1, t / CFG.light_grow)
        local fade = math.min(1, (CFG.fx_time - t) / (CFG.fx_time - CFG.light_grow))
        for _, cell in ipairs(cells) do
            local wrap = cell.wrap
            if cell.lit then
                wrap._flash:SetSize(size * (0.9 + 0.7 * grow), size * (0.9 + 0.7 * grow))
                wrap._flash:SetAlpha(0.75 * grow * fade)
            else
                wrap._smoke:SetPoint("CENTER", wrap, "CENTER", 0, size * (0.05 + 0.30 * u))
                wrap._smoke:SetAlpha(0.85 * math.min(1, u * 5) * (1 - u))
            end
        end
    end
    for _, cell in ipairs(cells) do
        cell.wrap._smoke:SetSize(size * 0.9, size * 0.9)
        cell.wrap._flash:SetShown(cell.lit)
        cell.wrap._smoke:SetShown(not cell.lit)
    end
    Draw()
    Animate(self._boardHolder, function(dt)
        t = t + dt
        if t >= CFG.fx_time then
            self:_StopEffects()
            return false
        end
        Draw()
    end)
end

--- Gelöst: Funken steigen aus dem dunklen Feld.
function R:_PlaySparks()
    for _, spark in ipairs(self._sparks) do
        local size = math.random(12, 20)
        spark:SetSize(size, size)
        spark:SetAlpha(0)
        spark._x = CFG.board_x + CFG.board * (0.08 + 0.84 * math.random())
        spark._y = CFG.board_y + CFG.board * (0.35 + 0.60 * math.random())
        spark._life = 0.7 + math.random() * 0.3
        spark._from = math.random() * (CFG.spark_time - spark._life)
    end
    self._sparkFrame:Show()
    local t = 0
    Animate(self._sparkFrame, function(dt)
        t = t + dt
        if t >= CFG.spark_time then
            self._sparkFrame:Hide()
            return false
        end
        for _, spark in ipairs(self._sparks) do
            local u = (t - spark._from) / spark._life
            if u > 0 and u < 1 then
                spark:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", spark._x, -(spark._y - 110 * u))
                spark:SetAlpha(math.sin(u * math.pi))
            else
                spark:SetAlpha(0)
            end
        end
    end)
end

-- ============================================================
-- ANSICHTEN
-- ============================================================
function R:EnterIdleState()
    self.state = "IDLE"
    self:HideMap(); self:HideSlotMenu(); self:_ClearGrid()
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    self._mapHudBtn:Hide()
    self:_SetSigns("--", "--", "--", "--")
    self:_Head(Text().state_idle)
    self:_SetMood("calm")
    self._wardenFrame:Show()
    self:_SetBreath(true)

    if self._logo then self._logo:Show() end

    local S = ArcadiaNexus.SC_Settings
    if self._moveLimitChk and S then
        self._moveLimitChk:SetChecked(S:Get("moveLimitActive"))
    end

    self:_UpdateControlLabels()
end

function R:_ShowPlayArea()
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    if self._logo then self._logo:Hide() end
    self:_SetBreath(false)
    self._wardenFrame:Show()
end

--- Karte und Speichermenü: nur der leere Garten bleibt dahinter stehen.
function R:_ShowBackdrop()
    self:_ClearGrid()
    self._mapHudBtn:Hide()
    self._wardenFrame:Hide()
    self:_SetSigns(nil)
    self:_Head("")
    if self._logo then self._logo:Hide() end
end

-- ============================================================
-- REGISTRIERUNG
-- ============================================================
-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    leave = "SaveAndPause",
}
ArcadiaNexus.RegisterGame({ save = { slots = 3 }, lifecycle = LIFECYCLE,
    id        = "SHADOWSCONQUEST",
    label     = "Shadows Conquest",
    category  = "RAETSEL",
    renderer  = "SC_Renderer",
    engine    = "SC_Engine",
    container = "_scContainer",
    logo      = LOGO,
    xp        = 10,
})

function R:ClearPreview()
    for _,row in pairs(self._cells or {}) do for _,cell in pairs(row) do cell.wrap._preview:Hide() end end
end
--- Runenring unter allen Laternen, die ein Klick umschaltet: voll auf dem berührten Feld, schwächer auf den Nachbarn.
function R:ShowPreview(r,c)
    self:ClearPreview(); local A=ArcadiaNexus; local E=A.SC_Engine
    if E.state~='PLAYING' then return end
    for _,p in ipairs(A.SC_Logic:Targets(E._gameState,r,c) or {}) do
        local cell=self._cells[p[1]] and self._cells[p[1]][p[2]]
        if cell then
            cell.wrap._preview:SetAlpha(p[1]==r and p[2]==c and 1 or CFG.preview_near)
            cell.wrap._preview:Show()
        end
    end
end
function R:ShowSlotMenu()
    local A=ArcadiaNexus; local S=A.SC_Settings; local loc=A.GetLocaleTable('SHADOWSCONQUEST'); self:_ShowBackdrop(); self:HideMap()
    if not self._slotMenu then self._slotMenu=A.UI.CreateSaveSlotMenu({parent=self._canvas,maxSlots=3,L=loc,
        loadSlot=function(i) local raw=S:LoadSlot(i); if raw==nil then return end if type(raw)~='table' then return {invalid=true} end local copy=A.SC_Logic:Copy(raw); if not A.SC_Logic:Int(copy.timestamp,2147483647) then copy.timestamp=nil end return copy end,
        deleteSlot=function(i) S:DeleteSlot(i) end,
        formatInfo=function(b) if not A.SC_Logic.DiffConfig[b.difficulty] or type(b.moveLimitActive)~='boolean' then return loc.msg_invalid_save end return loc['diff_'..b.difficulty]..' / '..loc[b.moveLimitActive and 'mode_limit' or 'mode_free'] end,
        isPaused=function(b) return b.inProgress~=nil end,canContinue=function() return true end,
        formatPaused=function(b) return string.format(loc.slot_info,b.mapLevel or 1,A.CampaignProgress.TotalStars(b)) end,
        onNewGame=function(i) A.SC_Engine:StartGame({slot=i,action='new'}) end,onContinue=function(i) A.SC_Engine:StartGame({slot=i,action='continue'}) end}) end
    self._slotMenu:Show()
end
function R:HideSlotMenu() if self._slotMenu then self._slotMenu:Hide() end end
function R:ShowFeedback(key) self:_Head(Text()[key], CLR_BAD) end
function R:ShowMap(b)
    local A=ArcadiaNexus; local loc=A.GetLocaleTable('SHADOWSCONQUEST'); self:_ShowBackdrop(); self:HideSlotMenu(); A.UI.HideResultDialog(self._canvas)
    if not self._map then self._map=A.UI.CreateCampaignMap({parent=self._canvas,getPage=A.SC_CampaignMap.GetPage,
        getView=function()
            local book=A.SC_Engine._book; if not book then return {levelCount=50} end
            return {levelCount=50,currentLevel=book.mapLevel,titleFormat=loc.map_title,subtitle=loc['diff_'..book.difficulty]..' · '..string.format(loc.map_progress,A.CampaignProgress.TotalStars(book))..' · '..loc[book.moveLimitActive and 'mode_limit' or 'mode_free'],lockedText=loc.map_locked,
                actionLabel=book.inProgress and loc.btn_resume or nil,
                getLevel=function(i)
                    local e=A.SC_Catalog[book.difficulty][i]; local name=PuzzleName(e.name); local stars=A.CampaignProgress.GetStars(book,i); local best=book.bests[i]
                    return {unlocked=A.SC_Settings:IsUnlocked(book,i),stars=stars,tooltipTitle=loc.lbl_puzzle..' '..i..(name and ' · '..name or ''),tooltipText=string.format(loc.map_details,e.optimalMoves,e.twoStars,e.moveLimit)..(best and '\n'..loc.lbl_best_moves..': '..best.moves or '')}
                end}
        end,onSelect=function(i) A.SC_Engine:SelectLevel(i) end,onAction=function() A.SC_Engine:ResumeSelectedLevel() end}) end
    self._map:Show(b.mapLevel)
end
function R:HideMap() if self._map then self._map:Hide() end end

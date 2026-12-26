--[[
    ArcadiaNexus
    Games/Snake/Renderer.lua
    Version: 4.1.0 (Schlangentempel von Zul'Gurub, docs/GDD/Snake/01_GDD.md)

    Aufbau von hinten nach vorn: Tempel (snk_temple) mit Schildern und Trollpriester, Grube mit gekacheltem Boden, Beute, Schwanz, Körper,
    Beulen, Kopf, Effekte, Rahmen (snk_frame) mit der Kopfzeile. Die Grube ist nur während einer Partie sichtbar und schneidet ab, was übersteht.

    Die Schlange besteht aus vier Bildern, die das Spiel in 90°-Schritten dreht. Richtungen: 0 oben, 1 rechts, 2 unten, 3 links.
    Kopf und Schwanz gleiten von Feld zu Feld, der Körper dazwischen liegt still. Der Renderer hat keine eigene Uhr: Der Fortschritt
    kommt aus board.tickRemainder, darum steht die Bewegung in der Pause und geht danach an derselben Stelle weiter.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.SNK_Renderer = {}
local R = ArcadiaNexus.SNK_Renderer

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x    = 20,
    field_y    = 36,
    field_w    = 560,
    field_h    = 436,
    pit        = 420,            -- Grube, quadratisch
    pit_x      = 220,            -- Mitte der Grube
    pit_y      = 218,
    sign_x     = 498,            -- Schilder: Mitte
    length_y   = 46,
    best_y     = 114,
    sign_label = 11,             -- Beschriftung über, Wert unter der Mitte des Schilds
    sign_value = -7,
    head_y     = 235,            -- Mitte der Kopfzeile, ab Mitte der Leinwand
    logo       = 360,
    frame_w    = 620,            -- Rahmen um das ganze Fenster
    frame_h    = 514,
    priest_y   = 226,            -- Trollpriester in der Nische, x wie die Schilder
    priest     = 108,
    cheer_time = 1.2,
    cheer_each = 5,              -- Jubel nach jeder fünften Beute
    shock_time = 0.5,            -- Mindestdauer, sonst flackert sein Gesicht auf „Schwer“
    loss_delay = 0.8,            -- so lange ist das Ende zu sehen, bevor der Dialog kommt
    win_delay  = 1.2,
    mouth      = 2,              -- Beute so viele Felder voraus: Maul offen
    bulge_last = 10,             -- bis zu diesem Glied ist die gefressene Beute als Beule zu sehen
    prey       = 1.15,           -- Größe der Beute in Feldern
    bite       = 0.45,           -- so weit ist der Kopf unterwegs, wenn er die Beute erreicht
    dd_w       = 120,
    btn_w      = 144,
    btn_h      = 32,
}

-- Maße der Bilder in Feldern, siehe 02_CODEX_Auftrag_Stilprobe.md
local PART      = 128 / 112      -- Körper, Kurve, Schwanz
local HEAD      = 256 / 160
local HALF      = PART / 2       -- Feldmitte bis Bildrand
local COVER     = 0.36           -- halbe Körperbreite; bis hier verdeckt der Kopf den Hals auch am Anfang eines Schritts
local SKULL     = 0.3            -- Feldmitte bis Hinterkopf
local LAP       = 0.07           -- so weit liegen zwei Bilder mindestens übereinander
local CURVE     = 0.146          -- so weit liegt die Mitte des Körpers in einer Kurve neben der Feldmitte, in beide Richtungen
local TAIL_TURN = 0.3            -- ab hier liegt der Schwanz nach einer Kurve schon in der neuen Richtung

local DX = { [0] = 0, 1, 0, -1 }
local DY = { [0] = -1, 0, 1, 0 }

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Snake\\assets\\"
local LOGO = ASSET .. "snk_logo"

R.state = "IDLE"
R._timers = ArcadiaNexus.TimerGuard.New()
R._time, R._cheerLeft, R._shockLeft = 0, 0, 0

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end
    tex:SetSnapToPixelGrid(false)   -- sonst ruckelt das Gleiten auf ganze Bildpunkte
    tex:SetTexelSnappingBias(0)
    return tex
end

local function SetArt(tex, name)
    if tex._name == name then return end
    tex._name = name
    tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR")
end

--- Richtung vom Feld a zum Nachbarfeld b, auch über den Rand.
local function DirTo(a, b, g)
    local dr, dc = (b.r - a.r) % g, (b.c - a.c) % g
    if dr == 1 then return 2 elseif dr == g - 1 then return 0 end
    return dc == 1 and 1 or 3
end

--- Punkt im Bild, der nach `turns` Vierteldrehungen im Uhrzeigersinn bei (x, y) zu sehen ist.
local function Unturn(turns, x, y)
    x, y = x - 0.5, y - 0.5
    for _ = 1, turns do x, y = y, -x end
    return x + 0.5, y + 0.5
end

--- Zeichnet ein gedrehtes Bild mit der Mitte (x, y). In Richtung dir bleibt nur der Anteil von lo bis hi sichtbar.
local function Draw(tex, parent, x, y, size, turns, dir, lo, hi)
    lo, hi = math.max(0, lo or 0), math.min(1, hi or 1)
    if hi <= lo then tex:Hide(); return end
    local x0, x1, y0, y1 = 0, 1, 0, 1
    if dir == 0 then y0, y1 = 1 - hi, 1 - lo
    elseif dir == 1 then x0, x1 = lo, hi
    elseif dir == 2 then y0, y1 = lo, hi
    elseif dir == 3 then x0, x1 = 1 - hi, 1 - lo end
    tex:SetSize(size * (x1 - x0), size * (y1 - y0))
    tex:SetPoint("CENTER", parent, "TOPLEFT", x + ((x0 + x1) / 2 - 0.5) * size, -(y + ((y0 + y1) / 2 - 0.5) * size))
    local ulx, uly = Unturn(turns, x0, y0)
    local llx, lly = Unturn(turns, x0, y1)
    local urx, ury = Unturn(turns, x1, y0)
    local lrx, lry = Unturn(turns, x1, y1)
    tex:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
    tex:Show()
end

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    self:_CreatePlayfield()
    self:_CreateSigns()
    self:_CreateControls()
    self:_CreateSlotMenu()
    self:_CreateKeyFrame()
    self:EnterIdleState()
end

-- ============================================================
-- FRAME-AUFBAU
-- ============================================================
function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end

    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_SNK_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    ArcadiaNexus._snkContainer = f

    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide("SNAKE", ArcadiaNexus.SNK_Engine, function(E)
            if E.activeGame then
                E:SaveAndPause()
            end
        end)
        if ArcadiaNexus.SNK_Engine.state == "IDLE" then R:EnterIdleState() end
    end)
end

function R:_CreatePlayfield()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    Art(field, "BACKGROUND", "snk_temple"):SetAllPoints(field)
    self._fieldFrame = field

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO,
        { w = CFG.logo, h = CFG.logo, x = CFG.pit_x - CFG.field_w / 2 })

    local pit = CreateFrame("Frame", nil, field)
    pit:SetPoint("CENTER", field, "TOPLEFT", CFG.pit_x, -CFG.pit_y)
    pit:SetFrameLevel(field:GetFrameLevel() + 2)
    pit:SetClipsChildren(true)
    pit:Hide()
    self._pit = pit

    -- Ein gekacheltes Bild statt bis zu 400 Texturen: keine Haarlinien zwischen den Feldern bei krummer Skalierung
    self._floor = pit:CreateTexture(nil, "BACKGROUND")
    self._floor:SetTexture(ASSET .. "snk_floor", "REPEAT", "REPEAT", "TRILINEAR")
    self._floor:SetAllPoints(pit)

    -- Beschnitten werden nur Kind-Rahmen, darum liegt die Schlange auf einem eigenen
    local snake = CreateFrame("Frame", nil, pit)
    snake:SetAllPoints(pit)
    self._snake = snake
    self._prey = Art(snake, "BORDER")
    self._eaten = Art(snake, "BORDER")              -- gefressene Beute, bis der Kopf sie erreicht
    self._parts = {}                                -- Körper, Nummer wie in board.snake
    -- Je zwei Bilder: Am Rand ist eins auf jeder Seite der Grube zu sehen
    self._tail = { Art(snake, "ARTWORK", "snk_tail", 0), Art(snake, "ARTWORK", "snk_tail", 0) }
    self._head = { Art(snake, "OVERLAY"), Art(snake, "OVERLAY") }
    self._bulges, self._bulgeTex = {}, {}
    -- Jeder Effekt ist höchstens einmal zu sehen; ein neuer Auslöser startet ihn neu
    local function Fx(name, layer, sub, life, from, to, r, g, b)
        local tex = Art(snake, layer, name, sub)
        tex:SetVertexColor(r, g, b)
        if name == "snk_fx_glow" then tex:SetBlendMode("ADD") end   -- Licht statt Farbe
        tex:Hide()
        return { tex = tex, life = life, from = from, to = to }
    end
    self._fx = {
        spawn = Fx("snk_fx_glow", "BORDER", -1, 0.6, 1.2, 3, 1, 0.85, 0.44),
        dust  = Fx("snk_fx_dust", "OVERLAY", 1, 0.35, 1, 1.9, 1, 1, 1),
        win   = Fx("snk_fx_glow", "OVERLAY", 2, 1.6, 0.6, 1.5, 1, 0.85, 0.44),
    }

    local overlay = CreateFrame("Frame", nil, field)
    overlay:SetSize(CFG.pit, CFG.pit)
    overlay:SetPoint("CENTER", field, "TOPLEFT", CFG.pit_x, -CFG.pit_y)
    overlay:SetFrameLevel(field:GetFrameLevel() + 20)
    local shade = overlay:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints(overlay)
    shade:SetColorTexture(0, 0, 0, 0.72)
    self._pauseFS = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    self._pauseFS:SetWidth(380)
    self._pauseFS:SetPoint("CENTER")
    overlay:Hide()
    self._pauseOverlay = overlay

    local border = CreateFrame("Frame", nil, self._canvas)
    border:SetSize(CFG.frame_w, CFG.frame_h)
    border:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    border:SetFrameLevel(field:GetFrameLevel() + 40)
    Art(border, "ARTWORK", "snk_frame"):SetAllPoints(border)
end

--- Schilder und Priester an der Tempelwand; Kopfzeile auf dem Rahmen: Punkte in der Partie, sonst der Hinweis zum Start.
function R:_CreateSigns()
    local L = ArcadiaNexus.GetLocaleTable("SNAKE")
    local field = self._fieldFrame
    local function Sign(y, text)
        local label = field:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -y + CFG.sign_label)
        label:SetText(text)
        local value = field:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        value:SetPoint("CENTER", field, "TOPLEFT", CFG.sign_x, -y + CFG.sign_value)
        return value
    end
    self._lengthFS = Sign(CFG.length_y, L.lbl_length)
    self._hsFS = Sign(CFG.best_y, L.lbl_highscore)

    self._priest = Art(field, "ARTWORK")
    self._priest:SetSize(CFG.priest, CFG.priest)

    local head = CreateFrame("Frame", nil, self._canvas)
    head:SetAllPoints(self._canvas)
    head:SetFrameLevel(field:GetFrameLevel() + 41)
    local function Head(font)
        local fs = head:CreateFontString(nil, "OVERLAY", font)
        fs:SetPoint("CENTER", self._canvas, "CENTER", 0, CFG.head_y)
        return fs
    end
    self._scoreFS = Head("GameFontNormalLarge")
    self._hintFS = Head("GameFontNormal")
    self._hintFS:SetText(L.hint_start)
end

function R:_CreateKeyFrame()
    if self.keyFrame then return end
    local kf = CreateFrame("Frame", nil, self._canvas)
    kf:SetAllPoints(self._canvas)
    ArcadiaNexus.UI.SetKeyPropagation(kf, false)
    kf:EnableKeyboard(false)
    kf:SetScript("OnKeyDown", function(_, key)
        local mapped = {
            w="W", a="A", s="S", d="D",
            W="W", A="A", S="S", D="D",
            UP="UP", DOWN="DOWN", LEFT="LEFT", RIGHT="RIGHT", P="P", p="P", ESCAPE="ESCAPE",
        }
        local k = mapped[key]
        ArcadiaNexus.UI.SetKeyPropagation(kf, not k or GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()~=nil
            or ArcadiaNexus.SNK_Engine:DialogOpen())
        if k then ArcadiaNexus.SNK_Engine:HandleKeyDown(k) end
    end)
    kf:SetScript("OnKeyUp",function(_,key) ArcadiaNexus.SNK_Engine:HandleKeyUp(string.upper(key)) end)
    self.keyFrame = kf
end

-- ============================================================
-- CONTROLS
-- ============================================================
function R:_CreateControls()
    local L  = ArcadiaNexus.GetLocaleTable("SNAKE")
    local UI = ArcadiaNexus.UI
    local S  = ArcadiaNexus.SNK_Settings

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._diffDropdown = UI.CreateSimpleDropdown(
        ddAnchor, 0, 0, CFG.dd_w, "",
        {
            { key = "easy",   label = L["diff_easy"]   },
            { key = "normal", label = L["diff_normal"] },
            { key = "hard",   label = L["diff_hard"]   },
        },
        function() return S:Get("difficulty") end,
        function(key)
            if S:Set("difficulty", key) and R.state == "IDLE" then R:UpdateScore() end
        end
    )

    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"], CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.SNK_Engine
        if E.state == "PLAYING" or E.state == "PAUSED" then E:StopGame()
        elseif R.state == "MENU" then R:EnterIdleState()
        else R:EnterSlotMenu() end
    end)
    self._startBtn = startBtn

    local pauseBtn = UI.CreateArcadiaButton(cf, L.btn_pause, CFG.btn_w, CFG.btn_h)
    pauseBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    pauseBtn:SetScript("OnClick", function() ArcadiaNexus.SNK_Engine:TogglePause() end)
    pauseBtn:Hide()
    self._pauseBtn = pauseBtn
end

function R:_SyncControls(locked)
    self._diffDropdown:SetEnabled(not locked)
    self._diffDropdown:RefreshDisplay()
    self._pauseBtn:SetShown(locked)
end

function R:ShowPause(reason)
    local L = ArcadiaNexus.GetLocaleTable("SNAKE")
    self.state = "PAUSED"
    self._pauseFS:SetText(reason=="STALL" and L.pause_stall or reason=="FOCUS" and L.pause_focus or L.pause_hint)
    self._pauseOverlay:Show()
    self._pauseBtn:SetLabel(L.btn_resume)
    self:_SyncControls(true)
    self:_UpdatePriest(0)
end

function R:HidePause()
    self._pauseOverlay:Hide()
    self._pauseBtn:SetLabel(ArcadiaNexus.GetLocaleTable("SNAKE").btn_pause)
    self.state = ArcadiaNexus.SNK_Engine.state
end

function R:ShowInvalidSave()
    local L=ArcadiaNexus.GetLocaleTable("SNAKE")
    ArcadiaNexus.UI.ShowChoicePopup({parent=self._fieldFrame,title=L.invalid_save_title,body=L.invalid_save_body,
        buttons={{label=L.btn_exit,onClick=function() ArcadiaNexus.UI.HideChoicePopup(self._fieldFrame) end}}})
end

function R:_CreateSlotMenu()
    local S,UI,L=ArcadiaNexus.SNK_Settings,ArcadiaNexus.UI,ArcadiaNexus.GetLocaleTable("SNAKE")
    self._slotMenu=UI.CreateSaveSlotMenu({parent=self._fieldFrame,confirmParent=self._fieldFrame,maxSlots=3,L=L,title=L.menu_title,
        loadSlot=function(slot) return S:LoadSlot(slot) end,deleteSlot=function(slot) S:DeleteSlot(slot) end,
        isPaused=function() return true end,
        formatInfo=function(save,loc) return string.format(loc.slot_info,loc["diff_"..(save.difficulty or "easy")] or "?",save.score or 0) end,
        onNewGame=function(slot) ArcadiaNexus.SNK_Engine:StartGame({mode="new",slot=slot,difficulty=S:Get("difficulty")}) end,
        onContinue=function(slot) ArcadiaNexus.SNK_Engine:StartGame({mode="continue",slot=slot}) end})
end

-- ============================================================
-- ZEICHNEN
-- ============================================================
--- Länge, Highscore und Punkte. Ohne Brett (Startansicht) gilt die gewählte Schwierigkeit.
function R:UpdateScore(board)
    local L = ArcadiaNexus.GetLocaleTable("SNAKE")
    local Score = ArcadiaNexus.Format.Score
    local difficulty = board and board.difficulty or ArcadiaNexus.SNK_Settings:Get("difficulty")
    self._lengthFS:SetText(board and string.format("%d/%d", #board.snake, board.gridSize ^ 2) or "–")
    local best = ArcadiaNexus.ScoreManager:GetBestScore("SNAKE", difficulty) or 0
    self._hsFS:SetText(Score(math.max(best, board and board.score or 0)))
    self._scoreFS:SetText(L.lbl_score .. "  |cffffffff" .. Score(board and board.score or 0) .. "|r")
end

function R:BuildGrid(board)
    local g = board.gridSize
    self._board = board
    self._cell = math.floor(CFG.pit / g)
    self._tickRate = ArcadiaNexus.SNK_Themes:GetDiff(board.difficulty).tickRate
    self._oldTail, self._eatenAt, self._time, self._endTime = nil, nil, 0, nil
    self._cheerLeft, self._shockLeft = 0, 0
    -- Jubel, sobald dieser Wert übertroffen ist. Beim ersten Spiel gibt es nichts zu übertreffen.
    local best = ArcadiaNexus.ScoreManager:GetBestScore("SNAKE", board.difficulty) or 0
    self._record = best > 0 and board.score <= best and best or nil
    for i = #self._bulges, 1, -1 do self._bulges[i] = nil end
    for _, fx in pairs(self._fx) do fx.t = nil; fx.tex:Hide() end
    self:_ShadeBody(1)
    self._pit:SetSize(g * self._cell, g * self._cell)
    self._floor:SetTexCoord(0, g, 0, g)
    self:_DrawBody()
    self:_DrawMotion()
    self._pit:Show()
    ArcadiaNexus.GameLoop.Animate(self._snake, function(dt)
        self._time = self._time + dt
        self:_DrawMotion()
        self:_DrawFx(dt)
        self:_UpdatePriest(dt)
    end, { stateCheck = function() return self.state ~= "PAUSED" end })
end

function R:ClearGrid()
    ArcadiaNexus.GameLoop.StopAnimation(self._snake)
    self._pit:Hide()
    self._board = nil
end

--- Körperstück i, offen zu den Richtungen ahead und back. dir, lo und hi beschneiden es wie in Draw.
function R:_DrawPart(i, ahead, back, dir, lo, hi)
    local tex = self._parts[i]
    if not tex then
        tex = Art(self._snake, "ARTWORK", nil, 1)
        self._parts[i] = tex
    end
    local turns
    if (ahead - back) % 2 == 0 then
        SetArt(tex, "snk_body")
        turns = ahead % 2
    else
        -- Ungedreht verbindet die Kurve rechts (1) und unten (2)
        SetArt(tex, "snk_turn")
        turns = ((back - ahead) % 4 == 1 and ahead or back) - 1
    end
    local seg, cell = self._board.snake[i], self._cell
    Draw(tex, self._snake, (seg.c - 0.5) * cell, (seg.r - 0.5) * cell, cell * PART, turns % 4, dir, lo, hi)
end

--- Alle Körperstücke, die im laufenden Takt still liegen. Hals (2) und letztes Glied zeichnet _DrawMotion.
function R:_DrawBody()
    local snake, g = self._board.snake, self._board.gridSize
    for i = 3, #snake - 1 do
        self:_DrawPart(i, DirTo(snake[i], snake[i - 1], g), DirTo(snake[i], snake[i + 1], g))
    end
    for i = #snake, #self._parts do
        if self._parts[i] then self._parts[i]:Hide() end
    end
    self:_DrawBulges()
end

--- Beulen: ein rundes Bild je Beute, dunkel und größer unter dem Körper als Kontur und in normaler Größe darüber.
--- Sie schrumpfen auf dem Weg nach hinten, damit die letzte nicht plötzlich verschwindet.
function R:_DrawBulges()
    local snake, g, cell = self._board.snake, self._board.gridSize, self._cell
    local shown = 0
    for _, i in ipairs(self._bulges) do
        if i > 1 and i < #snake then
            shown = shown + 1
            local pair = self._bulgeTex[shown]
            if not pair then
                pair = { Art(self._snake, "ARTWORK", "snk_bulge", -1), Art(self._snake, "ARTWORK", "snk_bulge", 2) }
                pair[1]:SetVertexColor(0.28, 0.30, 0.55)
                self._bulgeTex[shown] = pair
            end
            local seg = snake[i]
            local ahead, back = DirTo(seg, snake[i - 1], g), DirTo(seg, snake[i + 1], g)
            local x = (seg.c - 0.5 + CURVE * (DX[ahead] + DX[back])) * cell
            local y = (seg.r - 0.5 + CURVE * (DY[ahead] + DY[back])) * cell
            local size = cell * PART * (1 - 0.03 * (i - 2))
            Draw(pair[1], self._snake, x, y, size * 1.15, 0)
            Draw(pair[2], self._snake, x, y, size, 0)
        end
    end
    for k = shown + 1, #self._bulgeTex do
        self._bulgeTex[k][1]:Hide()
        self._bulgeTex[k][2]:Hide()
    end
end

--- Nach einer Niederlage wird alles außer dem Kopf dunkler. Über Deckkraft ginge das nicht: Überlappungen wären zu sehen.
function R:_ShadeBody(v)
    for _, tex in pairs(self._parts) do tex:SetVertexColor(v, v, v) end
    for _, tex in ipairs(self._tail) do tex:SetVertexColor(v, v, v) end
    for _, pair in ipairs(self._bulgeTex) do pair[2]:SetVertexColor(v, v, v) end
end

--- Effekt am Feld at (Mitte in Feldern), Größen in Feldern mal scale.
function R:_PlayFx(name, at, scale)
    local fx = self._fx[name]
    fx.t, fx.x, fx.y, fx.cell = 0, (at.c - 0.5) * self._cell, (at.r - 0.5) * self._cell, self._cell * (scale or 1)
end

function R:_DrawFx(dt)
    for _, fx in pairs(self._fx) do
        if fx.t then
            fx.t = fx.t + dt
            local p = fx.t / fx.life
            if p >= 1 then
                fx.t = nil
                fx.tex:Hide()
            else
                local size = fx.cell * (fx.from + (fx.to - fx.from) * p)
                fx.tex:SetSize(size, size)
                fx.tex:SetPoint("CENTER", self._snake, "TOPLEFT", fx.x, -fx.y)
                fx.tex:SetAlpha(math.sin(math.pi * math.sqrt(p)))
                fx.tex:Show()
            end
        end
    end
end

--- Der Kopf erreicht die gefressene Beute.
function R:_Bite()
    self:_PlayFx("dust", self._eatenAt)
    self._eatenAt = nil
end

--- Maul offen, wenn Beute kurz voraus liegt oder gerade geschnappt wird; benommen nach dem Biss in den eigenen Körper.
function R:_HeadArt(ahead)
    local board = self._board
    if self.state == "LOST" then return "snk_head_dizzy" end
    if self._eatenAt then return "snk_head_open" end
    local head, food, g = board.snake[1], board.food, board.gridSize
    for d = 1, food and CFG.mouth or 0 do
        if (head.r + DY[ahead] * d - food.r) % g == 0 and (head.c + DX[ahead] * d - food.c) % g == 0 then
            return "snk_head_open"
        end
    end
    return "snk_head"
end

--- Liegt direkt vor dem Kopf der eigene Körper? Das letzte Glied zählt nicht, es rückt im nächsten Takt weg.
function R:_InDanger(board)
    local head, g = board.snake[1], board.gridSize
    local dir = board.dirQueue[1] or board.dir
    for i = 3, #board.snake - 1 do
        local seg = board.snake[i]
        if (head.r + dir.dr - seg.r) % g == 0 and (head.c + dir.dc - seg.c) % g == 0 then return true end
    end
    return false
end

--- Stimmung des Priesters: erschrocken vor jubelnd vor ruhig. In Pause, Menü und Startansicht ist er ruhig.
function R:_UpdatePriest(dt)
    local state, mood = self.state, "calm"
    if state == "PLAYING" then
        self._cheerLeft, self._shockLeft = self._cheerLeft - dt, self._shockLeft - dt
        mood = self._shockLeft > 0 and "shock" or self._cheerLeft > 0 and "cheer" or "calm"
    elseif state == "LOST" then mood = "shock"
    elseif state == "WON" then mood = "cheer" end
    SetArt(self._priest, "snk_priest_" .. mood)
    local x, y = 0, 0
    if mood == "cheer" then y = 4 * math.abs(math.sin(self._time * 9))
    elseif mood == "shock" then x = math.sin(self._time * 40) end
    self._priest:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", CFG.sign_x + x, -CFG.priest_y + y)
end

--- Kopf oder Schwanz um `shift` Felder in Richtung dir neben dem Feld seg, am Rand auf beiden Seiten der Grube.
function R:_DrawEnd(pair, seg, dir, shift, size, turns, lo, hi)
    local cell, width = self._cell, self._board.gridSize * self._cell
    local x, y = (seg.c - 0.5 + DX[dir] * shift) * cell, (seg.r - 0.5 + DY[dir] * shift) * cell
    Draw(pair[1], self._snake, x, y, size * cell, turns, dir, lo, hi)
    local pos = dir % 2 == 1 and x or y
    local side = pos < HEAD / 2 * cell and 1 or pos > width - HEAD / 2 * cell and -1
    if side then
        local ox, oy = dir % 2 == 1 and side * width or 0, dir % 2 == 0 and side * width or 0
        Draw(pair[2], self._snake, x + ox, y + oy, size * cell, turns, dir, lo, hi)
    else
        pair[2]:Hide()
    end
end

--- Alles, was sich zwischen zwei Takten bewegt: Kopf mit Hals, Schwanz mit letztem Glied, Beute.
function R:_DrawMotion()
    local board = self._board
    if not board then return end
    local snake, g, n = board.snake, board.gridSize, #board.snake
    local p = 1
    if board.alive and ArcadiaNexus.SNK_Settings:Get("glide") then p = math.min(1, board.tickRemainder / self._tickRate) end
    if self._eatenAt and p >= CFG.bite then self:_Bite() end
    if self.state == "LOST" then
        -- Der Kopf prallt kurz zurück
        local t = self._time - self._endTime
        p = 1 - 0.25 * math.exp(-5 * t) * math.abs(math.sin(12 * t))
    end

    -- Kopf: gleitet vom zweiten Glied zum ersten. Der Hals ist nur bis unter den Kopf zu sehen.
    local ahead, back = DirTo(snake[2], snake[1], g), DirTo(snake[2], snake[3], g)
    local reach = math.min(HALF, math.max(COVER, p))
    self:_DrawPart(2, ahead, back, ahead, 0, 0.5 + reach / PART)
    -- Der Halsansatz am Kopf reicht nur so weit zurück wie nötig, sonst läge er in einer Kurve gerade über der Biegung
    local neck = math.max(SKULL, p - reach + LAP)
    local art = self:_HeadArt(ahead)
    SetArt(self._head[1], art)
    SetArt(self._head[2], art)
    self:_DrawEnd(self._head, snake[2], ahead, p, HEAD, ahead, 0.5 - neck / HEAD)

    -- Schwanz: gleitet auf geraden Stücken, in einer Kurve schaltet er früh um
    local body = DirTo(snake[n], snake[n - 1], g)
    local move = self._oldTail and DirTo(self._oldTail, snake[n], g)
    if move and p < (move == body and 1 or TAIL_TURN) then
        local straight = move == body
        self:_DrawPart(n, body, (move + 2) % 4, move, straight and 0.5 + (p - 0.5) / PART or 0)
        -- Vor einer Kurve endet der Schwanz dort, wo die Biegung beginnt
        self:_DrawEnd(self._tail, snake[n], move, p - 1, PART, (move + 2) % 4, 0, not straight and 0.5 + (1 - HALF + LAP - p) / PART)
    else
        if self._parts[n] then self._parts[n]:Hide() end
        self:_DrawEnd(self._tail, snake[n], body, 0, PART, (body + 2) % 4)
    end

    self:_DrawPrey(self._prey, board.food, board.fruitsEaten)
    self:_DrawPrey(self._eaten, self._eatenAt, board.fruitsEaten - 1)
end

function R:_DrawPrey(tex, at, number)
    tex:SetShown(at and true or false)
    if not at then return end
    SetArt(tex, ArcadiaNexus.SNK_Themes:GetPrey(number))
    local cell = self._cell
    local size = cell * CFG.prey * (1 + 0.05 * math.sin(self._time * 5))
    tex:SetSize(size, size)
    tex:SetPoint("CENTER", self._snake, "TOPLEFT", (at.c - 0.5) * cell, -(at.r - 0.5) * cell)
end

--- Von der Engine nach jedem Takt. oldTail ist das Feld, das der Schwanz verlassen hat.
function R:OnTick(board, result, oldTail)
    if self._board ~= board then return end
    if self._eatenAt then self:_Bite() end      -- bei wenigen Bildern je Sekunde kam der Biss noch nicht dran
    self._oldTail = result == "moved" and oldTail or nil
    if result == "moved" or result == "ate" then
        -- Beulen liegen fest auf ihrem Feld, ihre Nummer im Körper steigt mit jedem Schritt
        for i = #self._bulges, 1, -1 do
            self._bulges[i] = self._bulges[i] + 1
            if self._bulges[i] > CFG.bulge_last then table.remove(self._bulges, i) end
        end
        if self:_InDanger(board) then self._shockLeft = CFG.shock_time end
    end
    if result == "ate" then
        self._eatenAt = board.snake[1]
        self._bulges[#self._bulges + 1] = 1
        self:_PlayFx("spawn", board.food)
        local record = self._record and board.score > self._record
        if record then self._record = nil end
        if record or board.fruitsEaten % CFG.cheer_each == 0 then self._cheerLeft = CFG.cheer_time end
    end
    self:_DrawBody()
    self:_DrawMotion()
    if result ~= "moved" then self:UpdateScore(board) end
end

-- ============================================================
-- ZUSTÄNDE
-- ============================================================
--- Gemeinsam für Startansicht, Speichermenü und Partie: Was der Zustand nicht zeigt, ist aus.
function R:_SetView(state)
    local L = ArcadiaNexus.GetLocaleTable("SNAKE")
    local playing = state == "PLAYING"
    self._timers:Cancel()
    self:HidePause()
    self.state = state
    self:_SyncControls(playing)
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    if not playing then self:ClearGrid() end
    if state == "MENU" then self._slotMenu:Show() else self._slotMenu:Hide() end
    self._logoTex:SetShown(state == "IDLE")
    self._hintFS:SetShown(state == "IDLE")
    self._scoreFS:SetShown(playing)
    self._startBtn:SetLabel(state == "IDLE" and L.btn_start or L.btn_exit)
    self.keyFrame:EnableKeyboard(playing)
    self.keyFrame:SetShown(playing)
    self:_UpdatePriest(0)
end

function R:EnterIdleState()
    self:_SetView("IDLE")
    self:UpdateScore()
end

function R:EnterSlotMenu()
    self:_SetView("MENU")
end

function R:OnGameStarted(board)
    self:_SetView("PLAYING")
    self:BuildGrid(board)
    self:UpdateScore(board)
end

function R:_OnGameOver(board, won, isNewHighscore)
    self.state = won and "WON" or "LOST"
    self:_SyncControls(false)
    self.keyFrame:EnableKeyboard(false)
    self._startBtn:SetLabel(ArcadiaNexus.GetLocaleTable("SNAKE").btn_start)
    self._endTime = self._time
    if won then
        local middle = (board.gridSize + 1) / 2
        self:_PlayFx("win", { r = middle, c = middle }, board.gridSize)
    else
        self:_ShadeBody(0.5)
    end
    -- Gebucht ist schon. Wer vorher geht oder neu startet, bekommt keinen Dialog mehr.
    -- Eine offene Rückfrage geht vor: Das Ergebnis läge sonst über ihr.
    local function ShowResult()
        if ArcadiaNexus.SNK_Engine:DialogOpen() then self._timers:After(0.2, ShowResult); return end
        self:ShowOverlay(won, board, isNewHighscore)
    end
    self._timers:After(won and CFG.win_delay or CFG.loss_delay, ShowResult)
end

function R:OnGameLost(board, isNewHighscore) self:_OnGameOver(board, false, isNewHighscore) end
function R:OnGameWon(board, isNewHighscore) self:_OnGameOver(board, true, isNewHighscore) end

function R:_StartNewGame(board)
    local E,S=ArcadiaNexus.SNK_Engine,ArcadiaNexus.SNK_Settings
    E:StartGame({mode="new",slot=E.activeSlot or S:GetActiveSlot(),difficulty=board and board.difficulty or S:Get("difficulty")})
end

function R:ShowOverlay(won, board, isNewHighscore)
    local L = ArcadiaNexus.GetLocaleTable("SNAKE")
    ArcadiaNexus.UI.ShowArcadeResult(self._fieldFrame, {
        gameId       = "SNAKE",
        difficulty   = board.difficulty,
        result       = won and "WIN" or "LOSS",
        score        = board.score,
        newHighscore = isNewHighscore,
        xp=board.resultData and board.resultData.awardedXP or 0,
        gold=board.resultData and board.resultData.awardedGold or 0,
        isCurrent=function() local E=ArcadiaNexus.SNK_Engine; return E.state=="GAMEOVER" and E.activeGame and E.activeGame.board==board end,
        titleKeys    = {
            WIN  = { "result_win_title" },
            LOSS = { "result_loss_title" },
        },
        lines = { string.format("|cffaaaaaa %s:|r |cffffff00%d|r",
            L["lbl_length"] or "Länge", #board.snake),won and L.win_explanation or L.loss_explanation },
        L = L,
        onRetry = function()
            R:_StartNewGame(board)
        end,
        onExit = function()
            local E = ArcadiaNexus.SNK_Engine
            if E then E:StopGame() end
        end,
    })
end

-- ============================================================
-- REGISTRIERUNG (Datei-Ebene)
-- ============================================================
-- [GAMEHUB_REGISTERED]
ArcadiaNexus.RegisterGame({ save = { slots = 3 },
    id        = "SNAKE",
    label     = "Snake",
    renderer  = "SNK_Renderer",
    engine    = "SNK_Engine",
    container = "_snkContainer",
    category  = "ARCADE",
    logo      = LOGO,
    xp        = 10,
    -- Gamepad (Roadmap 1.5, Schritt 6): Aktionen lösen denselben Weg aus wie die Tastatur.
    input = {
        actions = {
            { id = "UP",    key = "UP",    pad = "PADDUP",     hold = true, labelKey = "pad_action_up" },
            { id = "DOWN",  key = "DOWN",  pad = "PADDDOWN",   hold = true, labelKey = "pad_action_down" },
            { id = "LEFT",  key = "LEFT",  pad = "PADDLEFT",   hold = true, labelKey = "pad_action_left" },
            { id = "RIGHT", key = "RIGHT", pad = "PADDRIGHT",  hold = true, labelKey = "pad_action_right" },
            { id = "PAUSE", key = "P",     pad = "PADFORWARD", labelKey = "pad_action_pause" },
        },
        send = function(key, down)
            local E = ArcadiaNexus.SNK_Engine
            if down then E:HandleKeyDown(key, "PAD:" .. key) else E:HandleKeyUp(key, "PAD:" .. key) end
        end,
    },
})

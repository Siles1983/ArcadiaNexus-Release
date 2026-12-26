-- ArcadiaNexus – Games/Starweaver/Renderer.lua
-- Darstellung von Starweaver (PLAN_STARWEAVER Schritt 1: Gerüst, Schritt 3: Brett und Ziehen, Schritt 4: Karte).
-- Idle: Logo, Hintergrund, Rahmen. „Spiel starten“ → Slot-Menü (3 Slots) → Brett mit HUD → „Beenden“.
-- Steuerleiste: Modus | Start/Beenden | Schwierigkeit (nur Chaos); beide Dropdowns ab Spielstart gesperrt.
-- Brett: Knoten (Buttons, 4 Zustände) und Fäden (CreateLine, Schein dahinter), Ziehen über GameLoop, Farbe und Form
-- (glatt/zerfasert) aus Logic.BadEdges. Keine Spielregeln hier; Lagen in Feldeinheiten 0..1000 aus der Engine, Maße aus
-- SW_Config. _fieldFrame ist das ganze Fenster (daran hängen auch die Dialoge), _board das Feld darin.

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.SW_Renderer = {}
local R = ArcadiaNexus.SW_Renderer
local CFG = ArcadiaNexus.SW_Config
local GAME_ID = "STARWEAVER"   -- = CFG.GAME_ID; als Literal, weil die Registry-Tests die ID im Renderer lesen

R.state = "IDLE"
R._nodes, R._lines = {}, {}

local LEVEL = { weaver = 3, board = 5, sparks = 8, node = 10, reveal = 20, border = 30 }   -- node/reveal/sparks ab _board
local STAR = "|A:auctionhouse-icon-favorite:16:16|a"

local function L() return ArcadiaNexus.GetLocaleTable(GAME_ID) end
local function E() return ArcadiaNexus.SW_Engine end
local function S() return ArcadiaNexus.SW_Settings end

local function SetArt(tex, path) tex:SetTexture(path, "CLAMP", "CLAMP", "TRILINEAR") end
local function Clamp01(v) return math.max(0, math.min(1, v)) end

-- ============================================================
-- Init
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    if not self.frame then return end
    self:_CreateField()
    self:_CreateBoard()
    self:_CreateHUD()
    self:_CreateWeaver()
    self:_CreateControls()
    self:_CreateSlotMenu()
    self:_CreateMap()
    self:ApplyLayout()
    self:EnterIdleState()
end

function R:_CreateMainFrame()
    if self.frame then return end
    local UI = ArcadiaNexus.UI
    local gamesPanel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_SW_Container",
        designW = CFG.layout.design_w,
        designH = CFG.layout.design_h,
    })
    local f = viewport.outer
    f:Hide()
    self.frame, self._canvas = f, viewport.canvas
    ArcadiaNexus._swContainer = f
    -- Tastatur (GDD 6.2): nur während eines laufenden Rätsels und beim Sternbild (überspringen); sonst und bei offenem Dialog geht jede Taste weiter.
    f:EnableKeyboard(true)
    ArcadiaNexus.UI.SetKeyPropagation(f, true)   -- gleich beim Kampfwächter anmelden (N-041)
    local KEYS = { UP = true, DOWN = true, LEFT = true, RIGHT = true, SPACE = true, ESCAPE = true }
    local function OnKey(frame, key, down)
        local UI, eng = ArcadiaNexus.UI, E()
        local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        if not KEYS[key] or (eng.state ~= "PLAYING" and not R._skipReveal) or (focus and focus ~= frame)
            or (UI.IsInputOverlayOpen and UI.IsInputOverlayOpen()) then
            UI.SetKeyPropagation(frame, true)
            return
        end
        local used = R:PadInput(key, down)
        UI.SetKeyPropagation(frame, not used)
    end
    f:SetScript("OnKeyDown", function(frame, key) OnKey(frame, key, true) end)
    f:SetScript("OnKeyUp", function(frame, key) OnKey(frame, key, false) end)
    f:SetScript("OnHide", function()
        -- Fenster zu = speichern und Sitzung beenden; ein false (Speichern gescheitert) geht an die Registry zurück.
        local eng = E()
        if eng.state == "MAP" then eng:SaveAndPause() end   -- Karte hat keine Sitzung: nur schließen
        return ArcadiaNexus.GameSession:HandleRendererHide(GAME_ID, eng, function(e)
            if e._run then return e:SaveAndPause() end
        end)
    end)
end

function R:_CreateField()
    local canvas = self._canvas
    local ff = CreateFrame("Frame", nil, canvas)
    self._fieldFrame = ff

    -- Vorab laden: liegen einmal verdeckt hinter dem deckenden Himmel, so wartet kein Wechsel auf eine Datei.
    local M = CFG.media
    for _, path in ipairs({ M.node.default, M.node.hover, M.node.dragging, M.node.solved, M.thread.smooth, M.thread.frayed,
        M.thread.glow, M.weaver.glow, M.weaver.startle, M.spark, M.stardust }) do
        local tex = ff:CreateTexture(nil, "BACKGROUND", nil, -8)
        SetArt(tex, path)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", ff, "CENTER", 0, 0)
    end
    local bg = ff:CreateTexture(nil, "BACKGROUND", nil, -1)
    SetArt(bg, M.bg)
    bg:SetAllPoints(ff)
    self._bgTex = bg

    self:_CreateBorder()

    -- Spielfeld (Knoten und Linien). Im Idle unsichtbar (Vertrag: Idle nur Logo).
    local board = CreateFrame("Frame", nil, ff)
    board:SetFrameLevel(ff:GetFrameLevel() + LEVEL.board)
    board:Hide()
    self._board = board

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(ff, M.logo, { w = CFG.layout.logo_w, h = CFG.layout.logo_h,
        x = CFG.layout.field_ofs_x, y = CFG.layout.field_ofs_y })

    -- Die Kampagnenkarte ist schmaler als das Fenster: Was daneben vorsteht, tritt zurück.
    local dim = CreateFrame("Frame", nil, ff)
    dim:SetAllPoints(ff)
    dim:SetFrameLevel(ff:GetFrameLevel() + LEVEL.border - 2)
    local dtex = dim:CreateTexture(nil, "BACKGROUND")
    dtex:SetAllPoints(dim)
    dtex:SetColorTexture(0.01, 0.02, 0.05, 0.7)
    dim:Hide()
    self._mapDim = dim
end

--- Gemalter Rahmen, außerhalb der Öffnung deckend. Die Kopfzeile steht im oberen Band.
function R:_CreateBorder()
    local bf = CreateFrame("Frame", nil, self._canvas)
    bf:SetFrameLevel(self._fieldFrame:GetFrameLevel() + LEVEL.border)
    self._borderFrame = bf
    self._borderTex = bf:CreateTexture(nil, "ARTWORK")
    SetArt(self._borderTex, CFG.media.border)
    self._borderTex:SetAllPoints(bf)

    local head = bf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetWidth(CFG.layout.win_w - 40)
    head:SetJustifyH("CENTER")
    self._headFS = head
end

--- Kopfzeile: Gegend des Levels bzw. Chaos-Stufe, im Leerlauf der Hinweis.
function R:_UpdateHead(run)
    local t = L()
    local text = t.hint_start
    if run and run.mode == "CAMPAIGN" then
        text = string.format(t.hud_level, run.level) .. " · " .. t["region_" .. math.ceil(run.level / 10)]
    elseif run then
        text = t.mode_chaos .. " · " .. t["diff_" .. run.difficulty:lower()]
    end
    self._headFS:SetText(text)
    self._headFS:SetAlpha(1)
    self._headFS:Show()
end

--- Schrift auf der gemalten Tafel.
function R:_CreateHUD()
    local box = CreateFrame("Frame", nil, self._fieldFrame)
    box:SetFrameLevel(self._fieldFrame:GetFrameLevel() + LEVEL.weaver)
    local fs = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetAllPoints(box)
    fs:SetJustifyH("CENTER")
    fs:SetJustifyV("MIDDLE")
    fs:SetSpacing(4)
    fs:SetTextColor(0.94, 0.90, 0.82)
    box:Hide()
    self._hudBox, self._hudFS = box, fs
end

-- ============================================================
-- Sternenweberin: muse (sinnt), glow (gelöst), startle (Stern springt zurück, danach wieder muse)
-- ============================================================
function R:_CreateWeaver()
    local holder = CreateFrame("Frame", nil, self._fieldFrame)
    holder:SetFrameLevel(self._fieldFrame:GetFrameLevel() + LEVEL.weaver)
    holder:SetAllPoints(self._fieldFrame)
    self._weaverFrame = holder
    self._weaver = holder:CreateTexture(nil, "ARTWORK")
    self:_SetMood("muse")
    local t = 0
    ArcadiaNexus.GameLoop.Animate(holder, function(dt)
        local fx = CFG.fx
        t = (t + dt) % fx.breath_time
        local swell = (1 - math.cos(t / fx.breath_time * 2 * math.pi)) / 2
        R._weaver:SetHeight(CFG.layout.weaver_h * (1 + fx.breath * swell))
        if R._moodLeft then
            R._moodLeft = R._moodLeft - dt
            if R._moodLeft <= 0 then R:_SetMood("muse") end
        end
    end)
end

function R:_SetMood(mood, seconds)
    self._moodLeft = seconds
    if self._mood == mood then return end
    self._mood = mood
    SetArt(self._weaver, CFG.media.weaver[mood])
end

-- ============================================================
-- Brett: Knoten und Linien (Skelett wächst bis zur größten Knoten-/Kantenzahl und wird wiederverwendet)
-- ============================================================
function R:_CreateBoard()
    self._dragLoop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_SW_DragLoop", self._board)
    self._padLoop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_SW_PadLoop", self._board)
    self._padHeld = {}
    self._flickLoop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_SW_FlickLoop", self._board)
    self._flickTime = 0
    -- Funken (Spur, Ablegen): fester Vorrat, liegt unter den Sternen.
    local sf = CreateFrame("Frame", nil, self._board)
    sf:SetAllPoints(self._board)
    sf:SetFrameLevel(self._board:GetFrameLevel() + LEVEL.sparks)
    self._sparkFrame, self._sparks = sf, {}
    -- Sternbild-Reveal (GDD 8): Figur hinter den Fäden, Sternenstaub darüber, Lore auf einem Band unten im Feld.
    local figure = self._board:CreateTexture(nil, "BACKGROUND")
    figure:SetAllPoints(self._board)
    local fx = CreateFrame("Frame", nil, self._board)
    fx:SetAllPoints(self._board)
    fx:SetFrameLevel(self._board:GetFrameLevel() + LEVEL.reveal)
    local shimmer = fx:CreateTexture(nil, "ARTWORK")
    SetArt(shimmer, CFG.media.stardust)
    shimmer:SetBlendMode("ADD")
    shimmer:SetPoint("CENTER", fx, "CENTER", 0, 0)
    local band = CreateFrame("Frame", nil, fx)
    band:SetPoint("BOTTOMLEFT", fx, "BOTTOMLEFT", 0, -8)
    band:SetPoint("BOTTOMRIGHT", fx, "BOTTOMRIGHT", 0, -8)
    band:SetHeight(38)
    local shade = band:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints(band)
    shade:SetColorTexture(0.02, 0.03, 0.08, 0.82)
    local lore = band:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lore:SetPoint("CENTER", band, "CENTER", 0, 0)
    lore:SetJustifyH("CENTER")
    lore:SetTextColor(0.80, 0.88, 1)
    -- Klick irgendwo im Fenster überspringt; liegt nur während des Reveals über den Sternen.
    local skip = CreateFrame("Button", nil, fx)
    skip:SetAllPoints(self._fieldFrame)
    skip:SetFrameLevel(fx:GetFrameLevel() + 2)
    skip:SetScript("OnClick", function() R:SkipReveal() end)
    skip._swNode = true                               -- kein Ziel der Fokus-Navigation
    self._figureTex, self._shimmerTex, self._loreBand, self._revealLore, self._skipBtn = figure, shimmer, band, lore, skip
    self:_HideReveal()
end

function R:_HideReveal()
    if not self._skipBtn then return end
    self._skipReveal = nil
    self._skipBtn:Hide()
    self._figureTex:Hide()
    self._shimmerTex:Hide()
    self._loreBand:Hide()
    self._revealLore:SetText("")
end

function R:SkipReveal()
    if self._skipReveal then self._skipReveal() end
end

--- Alle Bewegungen beenden und Effekte verbergen (Start, Karte, Leerlauf).
function R:_StopEffects()
    ArcadiaNexus.GameLoop.StopAnimation(self._board)
    ArcadiaNexus.GameLoop.StopAnimation(self._sparkFrame)
    for _, node in ipairs(self._nodes) do ArcadiaNexus.GameLoop.StopAnimation(node) end
    for _, p in ipairs(self._sparks) do p.left = nil; p.tex:Hide() end
    self._flickLoop:Stop()
    self._pulse = nil
    self:_HideReveal()
end

-- ============================================================
-- Funken: x, y, Richtung (px je Sekunde), Größe, Lebensdauer; der Vorrat wächst bis zum größten Bedarf.
-- ============================================================
function R:_Spark(x, y, vx, vy, size, life)
    local p
    for _, q in ipairs(self._sparks) do if not q.left then p = q; break end end
    if not p then
        p = { tex = self._sparkFrame:CreateTexture(nil, "ARTWORK") }
        SetArt(p.tex, CFG.media.spark)
        p.tex:SetBlendMode("ADD")
        self._sparks[#self._sparks + 1] = p
    end
    p.x, p.y, p.vx, p.vy, p.size, p.life, p.left = x, y, vx, vy, size, life, life
    self:_DrawSpark(p)
    p.tex:Show()
    ArcadiaNexus.GameLoop.Animate(self._sparkFrame, function(dt) return R:_SparkTick(dt) end)
end

function R:_DrawSpark(p)
    local u = p.left / p.life
    local size = p.size * (0.4 + 0.6 * u)
    p.tex:SetSize(size, size)
    p.tex:SetAlpha(u)
    p.tex:ClearAllPoints()
    p.tex:SetPoint("CENTER", self._board, "TOPLEFT", p.x, p.y)
end

function R:_SparkTick(dt)
    local alive = false
    for _, p in ipairs(self._sparks) do
        if p.left then
            p.left = p.left - dt
            if p.left <= 0 then p.left = nil; p.tex:Hide()
            else
                p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
                self:_DrawSpark(p)
                alive = true
            end
        end
    end
    return alive
end

local function UnitsToPx(u, size)
    return u * size / CFG.geo.FIELD
end

function R:_EnsureNode(i)
    local node = self._nodes[i]
    if node then return node end
    local px = CFG.layout.node_px
    node = CreateFrame("Button", nil, self._board)
    node:SetSize(px, px)
    node:SetFrameLevel(self._board:GetFrameLevel() + LEVEL.node)
    node:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    local tex = node:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(node)
    SetArt(tex, CFG.media.node.default)
    node._tex, node._index, node._swNode = tex, i, true   -- _swNode: kein Ziel der Fokus-Navigation
    node:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then R:BeginDrag(i) end end)
    node:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then R:EndDrag() end end)
    node:SetScript("OnEnter", function() R._hover = i; R:_PaintNode(i) end)
    node:SetScript("OnLeave", function() if R._hover == i then R._hover = nil end; R:_PaintNode(i) end)
    node:Hide()
    self._nodes[i] = node
    return node
end

function R:_EnsureLine(i)
    local line = self._lines[i]
    if line then return line end
    local board = self._board
    local glow = board:CreateLine(nil, "BORDER")
    glow:SetThickness(CFG.layout.glow_w)
    glow:SetTexture(CFG.media.thread.glow, "REPEAT", "CLAMP", "TRILINEAR")
    local main = board:CreateLine(nil, "ARTWORK")
    main:SetThickness(CFG.layout.line_w)
    line = { glow = glow, main = main, length = CFG.layout.line_tile }
    self:_SetFrayed(line, false)
    self._lines[i] = line
    return line
end

--- Fadenbild: glatt (frei, gelöst) oder zerfasert (kreuzt). Es wiederholt sich längs, darum hängt der Ausschnitt an der Länge.
function R:_SetFrayed(line, frayed)
    if line.frayed == frayed then return end
    line.frayed = frayed
    line.main:SetTexture(frayed and CFG.media.thread.frayed or CFG.media.thread.smooth, "REPEAT", "CLAMP", "TRILINEAR")
    line.main:SetTexCoord(0, line.length / CFG.layout.line_tile, 0, 1)
end

function R:_PaintNode(i)
    local node, eng = self._nodes[i], E()
    if not node then return end
    local run = eng and eng._run
    local media = CFG.media.node
    local key = "default"
    if run and run.solved then key = "solved"
    elseif eng and eng._drag and eng._drag.v == i then key = "dragging"
    elseif self._hover == i or (self._padVisible and self._padSel == i) then key = "hover" end
    SetArt(node._tex, media[key])
    local size = CFG.layout.node_px * (key == "dragging" and CFG.fx.drag_scale or 1) * (self._pulse or 1)
    node:SetSize(size, size)
end

function R:_PlaceNode(i, p, ofsX)
    local node = self._nodes[i]
    local w, h = CFG.layout.field_w, CFG.layout.field_h
    node:ClearAllPoints()
    node:SetPoint("CENTER", self._board, "TOPLEFT", UnitsToPx(p[1], w) + (ofsX or 0), -UnitsToPx(p[2], h))
end

function R:_PlaceLine(k, a, b)
    local line = self._lines[k]
    local w, h = CFG.layout.field_w, CFG.layout.field_h
    local ax, ay = UnitsToPx(a[1], w), -UnitsToPx(a[2], h)
    local bx, by = UnitsToPx(b[1], w), -UnitsToPx(b[2], h)
    for _, l in ipairs({ line.glow, line.main }) do
        l:SetStartPoint("TOPLEFT", self._board, ax, ay)
        l:SetEndPoint("TOPLEFT", self._board, bx, by)
    end
    line.length = math.max(1, math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2))
    line.main:SetTexCoord(0, line.length / CFG.layout.line_tile, 0, 1)
end

local function SetLineColor(line, c, glowOn, alpha)
    alpha = alpha or 1
    line.main:SetVertexColor(c[1], c[2], c[3], alpha)
    line.glow:SetVertexColor(c[1], c[2], c[3], CFG.layout.glow_alpha * alpha)
    if glowOn then line.glow:Show() else line.glow:Hide() end
    line.main:Show()
end

--- Deckkraft eines kreuzenden Fadens: ruhiges Pulsieren, je Faden versetzt.
function R:_FlickerAlpha(k)
    local lo = CFG.fx.flicker_min
    return lo + (1 - lo) * (1 + math.sin(2 * math.pi * (self._flickTime * CFG.fx.flicker_hz + k * 0.37))) / 2
end

function R:_FlickTick(dt)
    self._flickTime = (self._flickTime + dt) % (1 / CFG.fx.flicker_hz)
    local c, glowOn = CFG.colors.bad, S():Get("lineGlow") ~= false
    for k = 1, #E()._run.edges do
        local line = self._lines[k]
        if line and line.frayed then SetLineColor(line, c, glowOn, self:_FlickerAlpha(k)) end
    end
end

--- Alle Fäden: rot und zerfasert (Konflikt), blau (frei), gold (gelöst).
function R:_ColorLines(run)
    local bad = run.solved and {} or ArcadiaNexus.SW_Logic.BadEdges(run.pos, run.edges)
    local glowOn = S():Get("lineGlow") ~= false
    for k = 1, #run.edges do
        local c = run.solved and CFG.colors.solved or (bad[k] and CFG.colors.bad or CFG.colors.free)
        self:_SetFrayed(self._lines[k], bad[k] and true or false)
        SetLineColor(self._lines[k], c, glowOn, bad[k] and self:_FlickerAlpha(k))
    end
end

--- Ganzes Brett aus dem Stand der Engine zeichnen.
function R:DrawBoard(run)
    if not run then return end
    for i = 1, math.max(run.n, #self._nodes) do
        if i <= run.n then
            local node = self:_EnsureNode(i)
            self:_PlaceNode(i, run.pos[i])
            self:_PaintNode(i)
            node:Show()
        elseif self._nodes[i] then
            self._nodes[i]:Hide()
        end
    end
    for k = 1, math.max(#run.edges, #self._lines) do
        if k <= #run.edges then
            self:_EnsureLine(k)
            local e = run.edges[k]
            self:_PlaceLine(k, run.pos[e[1]], run.pos[e[2]])
        elseif self._lines[k] then
            self._lines[k].main:Hide()
            self._lines[k].glow:Hide()
        end
    end
    self:_ColorLines(run)
    self:UpdateHUD(run)
end

function R:_HideBoard()
    for _, node in ipairs(self._nodes) do node:Hide() end
    for _, line in ipairs(self._lines) do line.main:Hide(); line.glow:Hide() end
end

-- ============================================================
-- Ziehen (GDD 6.1): Maus → Feldeinheiten → Engine; nur die Kanten am Knoten werden neu gelegt.
-- ============================================================
function R:_CursorUnits()
    local board = self._board
    local scale = board:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    local x = (cx / scale - board:GetLeft()) * CFG.geo.FIELD / CFG.layout.field_w
    local y = (board:GetTop() - cy / scale) * CFG.geo.FIELD / CFG.layout.field_h
    return x, y
end

--- Lage des gezogenen Sterns: Der Abstand zwischen Mausklick und Sternmitte bleibt erhalten (Audit 1.3.0, N-042).
function R:_DragUnits()
    local x, y = self:_CursorUnits()
    return x - self._grabX, y - self._grabY
end

function R:BeginDrag(i)
    local eng = E()
    if not eng:BeginDrag(i) then return end
    local x, y = self:_CursorUnits()
    local p = eng._run.pos[i]
    self._grabX, self._grabY = x - p[1], y - p[2]
    self:_PadHide()
    self._dragEdges = ArcadiaNexus.SW_Logic.EdgesAt(eng._run.edges, i)
    self:_PaintNode(i)
    self._trailX = nil
    self._dragLoop:Start(function(dt) R:_DragTick(dt) end, { stateCheck = function() return E():IsDragging() end })
end

function R:_MoveDragged()
    local eng = E()
    if not eng._run or not eng._drag then return end
    if not eng:DragTo(self:_DragUnits()) then return end
    self:_ShowDragged()
end

--- Funkenspur: nur solange sich der Stern bewegt.
function R:_TrailTick(dt)
    local eng = E()
    local d = eng._drag
    local p = d and eng._run and eng._run.pos[d.v]
    if not p then return end
    self._trailWait = (self._trailWait or 0) - dt
    local x, y = UnitsToPx(p[1], CFG.layout.field_w), -UnitsToPx(p[2], CFG.layout.field_h)
    local lx, ly = self._trailX, self._trailY
    if not lx then self._trailX, self._trailY = x, y; return end
    if self._trailWait > 0 or (x - lx) ^ 2 + (y - ly) ^ 2 < 9 then return end
    self._trailWait, self._trailX, self._trailY = CFG.fx.spark_every, x, y
    self:_Spark(lx + math.random(-6, 6), ly + math.random(-6, 6), 0, -18, CFG.fx.spark_px, CFG.fx.spark_life)
end

--- Funkenring an der neuen Stelle.
function R:_PlayRing(p)
    local fx = CFG.fx
    local x, y = UnitsToPx(p[1], CFG.layout.field_w), -UnitsToPx(p[2], CFG.layout.field_h)
    local speed = (fx.ring_to - fx.ring_from) / fx.ring_life
    for i = 1, fx.ring do
        local a = 2 * math.pi * i / fx.ring
        local cx, cy = math.cos(a), math.sin(a)
        self:_Spark(x + cx * fx.ring_from, y + cy * fx.ring_from, cx * speed, cy * speed, fx.ring_px, fx.ring_life)
    end
end

--- Rücksprung: Der Stern zittert an seiner alten Stelle.
function R:_PlayShake(v)
    local run, t = E()._run, 0
    ArcadiaNexus.GameLoop.Animate(self._nodes[v], function(dt)
        local eng, fx = E(), CFG.fx
        if eng._run ~= run or (eng._drag and eng._drag.v == v) then return false end
        t = t + dt
        local left = 1 - t / fx.shake_time
        R:_PlaceNode(v, run.pos[v], left > 0 and fx.shake_px * left * math.sin(t * 60) or 0)
        return left > 0
    end)
end

--- Gezogenen Stern und seine Linien neu legen, Farben und HUD auffrischen (Maus und Gamepad).
function R:_ShowDragged()
    local eng = E()
    local run, d = eng._run, eng._drag
    if not run or not d then return end
    self:_PlaceNode(d.v, run.pos[d.v])
    for _, k in ipairs(self._dragEdges or {}) do
        local e = run.edges[k]
        self:_PlaceLine(k, run.pos[e[1]], run.pos[e[2]])
    end
    self:_ColorLines(run)
    self:UpdateHUD(run)
end

function R:_DragTick(dt)
    -- Taste außerhalb des Knotens losgelassen (kein OnMouseUp angekommen): wie Ablegen behandeln.
    if not IsMouseButtonDown("LeftButton") then self:EndDrag(); return end
    self:_MoveDragged()
    self:_TrailTick(dt)
end

function R:EndDrag()
    local eng = E()
    if not eng:IsDragging() or self._padDrag then return end   -- Gamepad-Zug legt nur per Bestätigen ab
    self:_MoveDragged()
    self._dragLoop:Stop()
    eng:EndDrag(self:_DragUnits())
end

function R:CancelDrag()
    if self._dragLoop then self._dragLoop:Stop() end
    if self._padLoop then self._padLoop:Stop() end
    self._padDrag = false
    local eng = E()
    if eng and eng:IsDragging() then
        eng:CancelDrag()
        if eng._run then self:DrawBoard(eng._run) end
    end
end

--- Engine meldet das Ablegen: neu zeichnen (Rücksprung bei „same“/„blocked“), bei Lösung Gold und Ergebnis.
--- Dev-Addon hat das Rätsel gelöst (E:DevSolve): Brett in Ziellage, dann wie nach dem letzten Zug.
function R:OnDevSolved(run)
    self._dragEdges = nil
    if self._dragLoop then self._dragLoop:Stop() end
    self:_PadReset()
    self:DrawBoard(run)
    self:OnSolved(run)
end

function R:OnDropped(v, result, solved)
    local run = E()._run
    if not run then return end
    self._dragEdges = nil
    if self._padDrag then self._padDrag = false; self._padLoop:Stop(); self._padSel = v end
    self:DrawBoard(run)
    if solved then self:OnSolved(run)
    elseif result == "moved" then self:_PlayRing(run.pos[v])
    elseif result == "blocked" then
        self:_PlayShake(v)
        self:_SetMood("startle", CFG.fx.startle_time)
    end
end

-- ============================================================
-- Gamepad und Tastatur (GDD 6.2, Schritt 7): Richtung wählt den nächsten Stern, Bestätigen nimmt ihn auf, Richtung
-- (halten) verschiebt ihn, Bestätigen legt ab, Abbrechen setzt ihn zurück. Die Auswahl zeigt den Hover-Zustand und
-- erscheint erst nach der ersten Eingabe (Mausspieler sehen nichts davon).
-- Tasten: UP/DOWN/LEFT/RIGHT, SPACE (Aufnehmen/Ablegen), ESCAPE (Abbrechen), QUIT (Beenden, nur Gamepad).
-- ============================================================
local DIRS = { UP = { 0, -1 }, DOWN = { 0, 1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }

function R:_PadReset()
    if self._padLoop then self._padLoop:Stop() end
    self._padDrag, self._padVisible, self._padSel, self._padHeld = false, false, nil, {}
end

function R:_PadHide()
    if not self._padVisible then return end
    self._padVisible = false
    if self._padSel then self:_PaintNode(self._padSel) end
end

--- Auswahl sichtbar machen (erste Eingabe): Stern nahe der Feldmitte.
function R:_PadShow(run)
    if not self._padSel or not run.pos[self._padSel] then
        local best, bestD
        for i, p in ipairs(run.pos) do
            local d = (p[1] - 500) ^ 2 + (p[2] - 500) ^ 2
            if not bestD or d < bestD then best, bestD = i, d end
        end
        self._padSel = best
    end
    self._padVisible = true
    self:_PaintNode(self._padSel)
end

--- Nächster Stern in Richtung dir (wie die Strahl-Navigation): Abstand in Richtung + cross·Querabweichung.
function R:PadNearest(run, from, dir)
    local p, best, bestScore = run.pos[from], nil, nil
    for i, q in ipairs(run.pos) do
        if i ~= from then
            local dx, dy = q[1] - p[1], q[2] - p[2]
            local along = dx * dir[1] + dy * dir[2]
            if along > 0 then
                local score = along + CFG.pad.cross * math.abs(dx * dir[2] - dy * dir[1])
                if not bestScore or score < bestScore then best, bestScore = i, score end
            end
        end
    end
    return best
end

--- Aufgenommenen Stern je Bild bewegen, solange eine Richtung gehalten wird.
function R:_PadTick(dt)
    local eng = E()
    local run, d = eng._run, eng._drag
    if not run or not d then return end
    local vx, vy = 0, 0
    for key, dir in pairs(DIRS) do
        if self._padHeld[key] then vx, vy = vx + dir[1], vy + dir[2] end
    end
    if vx == 0 and vy == 0 then self._padHoldTime = 0; return end
    self._padHoldTime = (self._padHoldTime or 0) + dt
    local speed = self._padHoldTime > CFG.pad.fastAfter and CFG.pad.fastSpeed or CFG.pad.speed
    -- Genaue Lage mitführen: DragTo rundet auf ganze Feldeinheiten, kleine Schritte (hohe Bildrate) gingen sonst verloren.
    local acc = self._padAcc
    local lo, hi = CFG.geo.MARGIN, CFG.geo.FIELD - CFG.geo.MARGIN
    acc[1] = math.max(lo, math.min(hi, acc[1] + vx * speed * dt))
    acc[2] = math.max(lo, math.min(hi, acc[2] + vy * speed * dt))
    if not eng:DragTo(acc[1], acc[2]) then return end
    self:_ShowDragged()
    self:_TrailTick(dt)
end

function R:PadInput(key, down)
    local eng = E()
    if self._skipReveal then
        if down then self:SkipReveal() end
        return true
    end
    local run = eng._run
    if eng.state ~= "PLAYING" or not run then return false end
    local dir = DIRS[key]
    if dir then
        self._padHeld[key] = down or nil
        if not down then return true end
        if self._padDrag then
            self._padHoldTime = 0
            return true
        end
        if not self._padVisible or not run.pos[self._padSel or 0] then self:_PadShow(run); return true end
        local nxt = self:PadNearest(run, self._padSel, dir)
        if nxt then
            local old = self._padSel
            self._padSel = nxt
            self:_PaintNode(old)
            self:_PaintNode(nxt)
        end
        return true
    end
    if not down then return true end
    if key == "SPACE" then
        if not self._padVisible or not run.pos[self._padSel or 0] then self:_PadShow(run); return true end
        if self._padDrag then
            local p = run.pos[eng._drag.v]
            eng:EndDrag(p[1], p[2])              -- OnDropped beendet den Gamepad-Zug
            return true
        end
        if not eng:BeginDrag(self._padSel) then return false end
        self._padDrag, self._padHoldTime, self._trailX = true, 0, nil
        self._padAcc = { run.pos[self._padSel][1], run.pos[self._padSel][2] }
        self._dragEdges = ArcadiaNexus.SW_Logic.EdgesAt(run.edges, self._padSel)
        self:_PaintNode(self._padSel)
        self._padLoop:Start(function(dt) R:_PadTick(dt) end, { stateCheck = function() return R._padDrag end })
        return true
    elseif key == "ESCAPE" then
        if not self._padDrag then return false end   -- nichts aufgenommen: Taste geht weiter (Hub schließen)
        self._padDrag = false
        self._padLoop:Stop()
        eng:CancelDrag()
        self:DrawBoard(run)
        return true
    elseif key == "QUIT" then
        return eng:SaveAndPause()
    end
    return false
end

-- ============================================================
-- Gelöst (GDD 8, ohne Sternbild-Reveal): Linien gleiten nach Gold, die Sterne pulsieren einmal, kurz danach der Dialog.
-- ============================================================
function R:OnSolved(run)
    self.state = "SOLVED"
    self:RefreshControls()
    self:_SetMood("glow")
    local const = run.mode == "CAMPAIGN" and ArcadiaNexus.SW_Catalog.ForLevel(run.level)
    if const then return self:_RevealConstellation(run, const) end
    local from, to = CFG.colors.free, CFG.colors.solved
    local t, dur = 0, CFG.layout.solve_fade
    local glowOn = S():Get("lineGlow") ~= false
    local eng, sid = E(), E()._sessionId
    ArcadiaNexus.GameLoop.Animate(self._board, function(dt)
        if eng._run ~= run then return false end
        t = t + dt
        local f = dur > 0 and math.min(1, t / dur) or 1
        local c = { from[1] + (to[1] - from[1]) * f, from[2] + (to[2] - from[2]) * f, from[3] + (to[3] - from[3]) * f }
        for k = 1, #run.edges do SetLineColor(self._lines[k], c, glowOn) end
        self:_SetPulse(run, f)
        if t >= dur + CFG.layout.solve_hold then
            if ArcadiaNexus.GameSession:IsSession(eng, sid) then R:ShowSolved(run) end
            return false
        end
    end)
end

--- Alle Sterne einmal größer und zurück (f von 0 bis 1).
function R:_SetPulse(run, f)
    local pulse = 1 + CFG.fx.pulse * math.sin(math.pi * f)
    if self._pulse == pulse then return end
    self._pulse = pulse
    local size = CFG.layout.node_px * pulse
    for i = 1, run.n do self._nodes[i]:SetSize(size, size) end
end

local function Lerp(a, b, f) return a + (b - a) * f end
local function Ease(f) return f * f * (3 - 2 * f) end

--- Sternbild-Reveal (GDD 8): Linien gold, Sterne gleiten auf die Sternbild-Koordinaten, Zusatzlinien blenden aus,
--- Figurlinien werden weiß-blau, der Name erscheint in der Kopfzeile, die gemalte Figur hinter den Sternen, Sternenstaub,
--- Lore, dann das Ergebnis. Gebucht ist schon (V4).
function R:_RevealConstellation(run, const)
    local t, eng, sid = L(), E(), E()._sessionId
    local T, C = CFG.reveal, CFG.colors
    local glowOn = S():Get("lineGlow") ~= false
    local from = ArcadiaNexus.SW_Logic.CopyPositions(run.pos)
    local to = const.nodes
    local cur = ArcadiaNexus.SW_Logic.CopyPositions(run.pos)
    local art = CFG.media.figures[const.id]
    if art then
        SetArt(self._figureTex, art)
        self._figureTex:SetAlpha(0)
        self._figureTex:Show()
    end
    self._shimmerTex:SetAlpha(0)
    self._shimmerTex:Show()
    self._loreBand:SetAlpha(0)
    self._loreBand:Show()
    self._skipBtn:Show()
    local named = false
    self._revealLore:SetText(t["const_" .. const.id .. "_lore"] or "")
    local time = 0
    self._skipReveal = function() time = math.max(time, T.resultAt) end
    ArcadiaNexus.GameLoop.Animate(self._board, function(dt)
        if eng._run ~= run then return false end
        time = time + dt
        -- Sterne gleiten (nur Anzeige; das Rätsel ist gelöst und nicht mehr im Slot).
        local g = Ease(Clamp01((time - T.glideFrom) / (T.glideTo - T.glideFrom)))
        for i = 1, run.n do
            cur[i] = { Lerp(from[i][1], to[i][1], g), Lerp(from[i][2], to[i][2], g) }
            self:_PlaceNode(i, cur[i])
        end
        -- Linien: erst blau → gold, dann Figur → weiß-blau, Zusatzlinien blenden aus.
        local fg = math.min(1, time / T.gold)
        for k, e in ipairs(run.edges) do
            self:_PlaceLine(k, cur[e[1]], cur[e[2]])
            local line, c, a = self._lines[k], nil, 1
            if g <= 0 then
                c = { Lerp(C.free[1], C.solved[1], fg), Lerp(C.free[2], C.solved[2], fg), Lerp(C.free[3], C.solved[3], fg) }
            elseif const.isFigure[k] then
                c = { Lerp(C.solved[1], C.figure[1], g), Lerp(C.solved[2], C.figure[2], g), Lerp(C.solved[3], C.figure[3], g) }
            else
                c, a = C.solved, 1 - g
            end
            SetLineColor(line, c, glowOn, a)
        end
        self:_SetPulse(run, fg)
        if time >= T.nameAt then
            if not named then named = true; self._headFS:SetText(t["const_" .. const.id .. "_name"] or const.id) end
            self._headFS:SetAlpha(Clamp01((time - T.nameAt) / T.fade))
        end
        self._loreBand:SetAlpha(Clamp01((time - T.loreAt) / T.fade))
        self._figureTex:SetAlpha(T.figureAlpha * Clamp01((time - T.figureAt) / T.figureFade))
        -- Sternenstaub zieht einmal größer werdend über das Feld.
        local s = Clamp01((time - T.shimmerAt) / T.shimmerLen)
        local size = CFG.layout.field_w * (0.85 + 0.25 * s)
        self._shimmerTex:SetSize(size, size)
        self._shimmerTex:SetAlpha(0.8 * math.sin(s * math.pi))
        if time >= T.resultAt then
            self._skipReveal = nil
            self._skipBtn:Hide()
            if ArcadiaNexus.GameSession:IsSession(eng, sid) then R:ShowSolved(run) end
            return false
        end
    end)
end

function R:ShowSolved(run)
    local t, eng = L(), E()
    local sid = eng._sessionId
    local lines, buttons = {}, {}
    local res = run.result or {}
    if run.mode == "CAMPAIGN" then
        lines[#lines + 1] = string.format(t.result_level, run.level, run.par)
        local const = ArcadiaNexus.SW_Catalog.ForLevel(run.level)
        if const then lines[#lines + 1] = string.format(t.reveal_constellation, t["const_" .. const.id .. "_name"]) end
        if not res.dev then
            lines[#lines + 1] = string.format(t.result_stars, string.rep(STAR, res.stars or 0), res.stars or 0)
        end
        if res.improved and not res.firstClear then lines[#lines + 1] = t.result_more_stars end
        if res.newBestMoves then lines[#lines + 1] = t.result_best end
        if res.firstClear and run.level < ArcadiaNexus.SW_Levels.COUNT then
            lines[#lines + 1] = string.format(t.result_unlocked, run.level + 1)
        end
        if run.level < ArcadiaNexus.SW_Levels.COUNT then
            buttons[#buttons + 1] = { label = t.btn_next_level, onClick = function() eng:Next() end }
        end
        buttons[#buttons + 1] = { label = t.btn_replay, onClick = function() eng:Replay() end }
        buttons[#buttons + 1] = { label = t.btn_map, onClick = function() eng:BackToMap() end }
    else
        lines[#lines + 1] = t.mode_chaos .. " · " .. t["diff_" .. run.difficulty:lower()]
        buttons[1] = { label = t.btn_new_puzzle, onClick = function() eng:Next() end }
        buttons[2] = { label = t.btn_exit, onClick = function() eng:SaveAndPause() end }
    end
    -- Buchung gescheitert: Ergebnis ist gesichert und wird beim nächsten Start nachgeholt.
    if not res.processed then lines[#lines + 1] = t.result_pending end
    if res.dev then lines[#lines + 1] = t.result_dev end
    ArcadiaNexus.UI.ShowArcadeResult(self._fieldFrame, {
        title = t.result_title, titleColor = { 1, 0.84, 0 },
        result = "WIN", gameId = GAME_ID, hideHighscore = true,
        score = run.moves, scoreLabel = t.lbl_moves, xp = res.xp, gold = res.gold,
        lines = lines, L = t,
        isCurrent = function()
            return eng._run == run and eng.state == "SOLVED" and ArcadiaNexus.GameSession:IsSession(eng, sid)
        end,
        buttons = buttons,
    })
end

local function ModeOptions(t)
    local out = {}
    for _, key in ipairs(CFG.MODES) do
        out[#out + 1] = { key = key, label = t["mode_" .. key:lower()], tooltip = t["tip_" .. key:lower()] }
    end
    return out
end

local function DifficultyOptions(t)
    local out = {}
    for _, key in ipairs(CFG.DIFFICULTIES) do
        out[#out + 1] = { key = key, label = t["diff_" .. key:lower()], tooltip = t["tip_diff_" .. key:lower()] }
    end
    return out
end

function R:_CreateControls()
    local UI, t = ArcadiaNexus.UI, L()
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    local function Dropdown(seg, options, current, change)
        local anchor = CreateFrame("Frame", nil, cf)
        anchor:SetSize(CFG.layout.dd_w, CFG.layout.btn_h)
        anchor:SetPoint("CENTER", cf, "CENTER", bar.segX[seg], bar.y.dropdownOfs)
        return UI.CreateSimpleDropdown(anchor, 0, 0, CFG.layout.dd_w, "", options, current, change)
    end
    self._modeDD = Dropdown(1, ModeOptions(t), function()
        local run = E()._run
        return run and run.mode or S():NormalizeMode(S():Get("mode"))
    end, function(key) S():Set("mode", key) end)
    self._difficultyDD = Dropdown(3, DifficultyOptions(t), function()
        local run = E()._run
        return run and run.difficulty or S():NormalizeDifficulty(S():Get("difficulty"))
    end, function(key) S():Set("difficulty", key) end)

    local btn = UI.CreateArcadiaButton(cf, t.btn_start, CFG.layout.btn_w, CFG.layout.btn_h)
    btn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    btn:SetScript("OnClick", function() R:OnStartClicked() end)
    self._startBtn = btn
end

function R:_CreateSlotMenu()
    local UI, t, eng = ArcadiaNexus.UI, L(), E()
    self._slotMenu = UI.CreateSaveSlotMenu({
        parent = self._fieldFrame, maxSlots = S().MAX_SLOTS, L = t, title = t.slot_title,
        loadSlot = function(slot) return S():LoadSlot(slot) end,
        deleteSlot = function(slot) S():DeleteSlot(slot) end,
        canContinue = function(save) return eng:CanContinueSave(save) end,
        formatInfo = function(save) return R:FormatSlot(save) end,
        isPaused = function(save) return S():ValidateSave(save) and save.run ~= nil end,
        onNewGame = function(slot) R:OpenSlot(slot, "new") end,
        onContinue = function(slot) R:OpenSlot(slot, "continue") end,
    })
end

--- Slot wählen: Kampagne → Karte, Chaos → Rätsel (laufendes fortsetzen, sonst neu; anderes laufendes Rätsel nur
--- nach Rückfrage verwerfen, E-SW1).
function R:OpenSlot(slot, action)
    local eng = E()
    if S():NormalizeMode(S():Get("mode")) == "CAMPAIGN" then
        eng:OpenMap(slot, action)
        return
    end
    local ok, why = eng:StartGame({ slot = slot, mode = action, overwrite = true })
    if not ok and why == "confirm" then
        self:ConfirmDiscard(function()
            eng:StartGame({ slot = slot, mode = action, overwrite = true, discard = true })
        end)
    end
end

--- Rückfrage: laufendes Rätsel des Slots verwerfen?
function R:ConfirmDiscard(onYes)
    local UI, t = ArcadiaNexus.UI, L()
    local parent = self._fieldFrame
    UI.ShowChoicePopup({
        parent = parent, title = t.confirm_title, body = t.confirm_body, width = 300, height = 190,
        buttons = {
            { label = t.btn_discard, onClick = function() UI.HideChoicePopup(parent); onYes() end },
            { label = t.btn_cancel, onClick = function() UI.HideChoicePopup(parent) end },
        },
    })
end

--- Text mit Zugzahl; für genau einen Zug gibt es je Schlüssel einen eigenen Text (Audit 1.3.0, N-092).
local function MovesText(t, key, moves, ...)
    if moves == 1 then return string.format(t[key .. "_one"], ...) end
    local args = { ... }
    args[#args + 1] = moves
    return string.format(t[key], unpack(args))
end

--- Slot-Zeile: „Level 12 · 34/300 Sterne“, dazu das laufende Rätsel.
function R:FormatSlot(save)
    local t = L()
    if not S():ValidateSave(save) then return t.slot_invalid end
    local CP = ArcadiaNexus.CampaignProgress
    local label = string.format(t.slot_campaign, save.campaign.currentLevel, CP.TotalStars(save.campaign),
        ArcadiaNexus.SW_Levels.COUNT * 3)
    local run = save.run
    if run then
        if run.mode == "CAMPAIGN" then
            label = label .. " · " .. MovesText(t, "slot_running_level", run.moves, run.level)
        else
            label = label .. " · " .. MovesText(t, "slot_running_chaos", run.moves, t["diff_" .. run.difficulty:lower()])
        end
    end
    return label
end

-- ============================================================
-- Kampagnenkarte (GDD 3.1/7.4): gemeinsamer Helper mit den zehn Kartenbildern, Sterne unter den Knoten,
-- Sternbild-Level mit eigenem Ring (special), Tooltips mit Bestwert, Par und Schwellen.
-- ============================================================
function R:_CreateMap()
    local UI = ArcadiaNexus.UI
    self._campaignMap = UI.CreateCampaignMap({
        parent = self._canvas,
        getPage = ArcadiaNexus.SW_CampaignMap.GetPage,
        getView = function() return R:_MapView() end,
        onSelect = function(level) R:OnMapSelect(level) end,
        onAction = function() R:OnMapResume() end,
    })
end

function R:_MapView()
    local t, eng = L(), E()
    local save = eng:GetSave()
    local LV, CP, Logic = ArcadiaNexus.SW_Levels, ArcadiaNexus.CampaignProgress, ArcadiaNexus.SW_Logic
    local count = LV.COUNT
    if not save then return { levelCount = count } end
    local opts = eng.CPOpts()
    local run = save.run
    local current = run and run.mode == "CAMPAIGN" and run.level or save.campaign.currentLevel
    return {
        levelCount = count,
        currentLevel = current,
        titleFormat = t.map_title,
        subtitle = string.format(t.map_stars, CP.TotalStars(save.campaign), count * 3),
        lockedText = "—",
        actionLabel = run and t.btn_resume or nil,
        getLevel = function(level)
            local lv = LV.Get(level)
            local unlocked = CP.IsLevelUnlocked(save.campaign, level, opts)
            local data = { unlocked = unlocked, stars = CP.GetStars(save.campaign, level),
                special = lv and lv.constellation or false }
            if unlocked and lv then
                local t3, t2 = Logic.StarLimits(lv.par)
                local lines = {}
                if save.best[level] then lines[#lines + 1] = MovesText(t, "tip_best", save.best[level]) end
                lines[#lines + 1] = string.format(t.tip_par, lv.par, t3, t2)
                if run and run.mode == "CAMPAIGN" and run.level == level then
                    lines[#lines + 1] = MovesText(t, "tip_running", run.moves)
                end
                local const = lv.constellation and ArcadiaNexus.SW_Catalog.ForLevel(level)
                if const and data.stars > 0 then   -- Name erst nach dem Lösen (GDD 2)
                    data.tooltipTitle = string.format(t.tip_constellation_named, level, t["const_" .. const.id .. "_name"])
                else
                    data.tooltipTitle = string.format(lv.constellation and t.tip_constellation or t.tip_level, level)
                end
                data.tooltipText = table.concat(lines, "\n")
            end
            return data
        end,
    }
end

function R:ShowMap(save, focus)
    self.state = "MAP"
    if not self._fieldFrame then return end
    self:_DropConfirm()
    self:CancelDrag()
    self:_StopEffects()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self._slotMenu:Hide()
    self:_HideBoard()
    self._board:Hide()
    self._hudBox:Hide()
    if self._logoTex then self._logoTex:Hide() end
    -- Das Kartenfenster ist etwas höher als das Fenster und ragt in die Kopfzeile.
    self._headFS:Hide()
    self._weaverFrame:Hide()
    self._mapDim:Show()
    self._campaignMap:Show(focus or (save and save.campaign.currentLevel) or 1)
    self:RefreshControls()
end

--- Eine offene Rückfrage „Rätsel verwerfen?“ gilt nur der Ansicht und dem Spielstand, aus denen sie kam (N-043).
function R:_DropConfirm()
    ArcadiaNexus.UI.HideChoicePopup(self._fieldFrame)
end

--- Läuft bei jedem Verlassen der Karte: Spielstart, Slot-Menü, Leerlauf.
function R:_LeaveMap()
    self:_DropConfirm()
    self._campaignMap:Hide()
    self._mapDim:Hide()
    self._weaverFrame:Show()
end

function R:OnMapSelect(level)
    local eng = E()
    local ok, why = eng:SelectLevel(level)
    if not ok and why == "confirm" then
        self:ConfirmDiscard(function() eng:SelectLevel(level, true) end)
    end
end

--- „Fortsetzen“ auf der Karte: laufendes Rätsel des Slots (Kampagne oder Chaos).
function R:OnMapResume()
    local eng = E()
    local save = eng:GetSave()
    local run = save and save.run
    if not run then return end
    if run.mode == "CAMPAIGN" then eng:SelectLevel(run.level)
    else eng:StartGame({ slot = eng.activeSlot, mode = "continue", gameMode = "CHAOS" }) end
end

-- ============================================================
-- Steuerung
-- ============================================================
function R:OnStartClicked()
    local eng = E()
    if eng._run then eng:SaveAndPause()
    elseif eng.state == "MAP" then
        eng:CloseMap()
        self:_LeaveMap()
        self:_UpdateHead()
        self:ShowSlotMenu()
    elseif self.state == "SLOT_MENU" then self:EnterIdleState()
    else self:ShowSlotMenu() end
end

function R:ShowSlotMenu()
    if E()._run then return end
    self.state = "SLOT_MENU"
    if self._logoTex then self._logoTex:Hide() end
    self._slotMenu:Show()
    self:RefreshControls()
end

function R:RefreshControls()
    if not self._startBtn then return end
    local t, eng = L(), E()
    local run = eng and eng._run
    local mode = run and run.mode or S():NormalizeMode(S():Get("mode"))
    local locked = S():IsConfigLocked()   -- Rätsel läuft oder Karte offen
    self._modeDD:SetEnabled(not locked)
    self._modeDD:RefreshDisplay()
    -- Schwierigkeit gilt nur im Chaos-Modus (GDD 7.3).
    self._difficultyDD:SetEnabled(not locked and mode == "CHAOS")
    self._difficultyDD:RefreshDisplay()
    local back = self.state == "SLOT_MENU" or (eng and eng.state == "MAP")
    self._startBtn:SetLabel(run and t.btn_exit or (back and t.btn_back or t.btn_start))
    -- Linien-Glow sofort umschalten (Settings ruft RefreshControls).
    if run and self._board:IsShown() then self:_ColorLines(run) end
end

-- ============================================================
-- Layout (auch für die spätere Layout-Vorschau im Dev-Addon)
-- ============================================================
function R:ApplyLayout()
    local c, canvas = CFG.layout, self._canvas
    local ff = self._fieldFrame
    local function Place(frame, id, parent)
        frame:SetSize(c[id .. "_w"], c[id .. "_h"])
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", parent, "CENTER", c[id .. "_ofs_x"], c[id .. "_ofs_y"])
    end
    Place(ff, "win", canvas)
    Place(self._borderFrame, "border", ff)
    Place(self._board, "field", ff)
    Place(self._hudBox, "hud", ff)
    self._headFS:ClearAllPoints()
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, c.head_y)
    -- An den Füßen verankert: Beim Atmen wächst sie nur nach oben.
    self._weaver:SetSize(c.weaver_w, c.weaver_h)
    self._weaver:ClearAllPoints()
    self._weaver:SetPoint("BOTTOM", ff, "CENTER", c.weaver_ofs_x, c.weaver_ofs_y - c.weaver_h / 2)
    if self._logoTex then
        self._logoTex:SetSize(c.logo_w, c.logo_h)
        self._logoTex:ClearAllPoints()
        self._logoTex:SetPoint("CENTER", self._board, "CENTER", 0, 0)
    end
    -- Brett (für den Layout-Editor im Dev-Addon): Knotengröße, Linienstärken, Lore-Breite.
    for _, node in ipairs(self._nodes or {}) do node:SetSize(c.node_px, c.node_px) end
    for _, line in ipairs(self._lines or {}) do
        line.glow:SetThickness(c.glow_w)
        line.main:SetThickness(c.line_w)
    end
    if self._revealLore then self._revealLore:SetWidth(c.field_w - 16) end
end

--- Vorschau für den Layout-Editor im Dev-Addon: Startlage von Kampagnenlevel `level` auf dem Brett, HUD sichtbar,
--- Logo und Hinweis aus. Nur im Leerlauf; EnterIdleState beendet die Vorschau.
function R:ShowLayoutPreview(level)
    local lv = ArcadiaNexus.SW_Levels.Get(level or 1)
    if E().state ~= "IDLE" or not lv or not self._fieldFrame then return false end
    self:ApplyLayout()
    local run = { n = lv.n, edges = lv.edges, pos = lv.start, mode = "CAMPAIGN", level = lv.level, par = lv.par,
        moves = 0 }
    if self._logoTex then self._logoTex:Hide() end
    self:_UpdateHead(run)
    self._board:Show()
    self:DrawBoard(run)
    self._hudBox:Show()
    return true
end

-- ============================================================
-- Zustände (Engine ruft direkt auf)
-- ============================================================
function R:EnterIdleState()
    self.state = "IDLE"
    if not self._fieldFrame then return end
    self:CancelDrag()
    self:_PadReset()
    self:_StopEffects()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self._slotMenu:Hide()
    self:_LeaveMap()
    self:_SetMood("muse")
    self:_HideBoard()
    self._board:Hide()
    self._hudBox:Hide()
    if self._logoTex then self._logoTex:Show() end
    self:_UpdateHead()
    self:RefreshControls()
end

function R:OnGameStarted(run)
    self.state = "PLAYING"
    if not self._fieldFrame then return end
    self:_StopEffects()
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self._slotMenu:Hide()
    self:_LeaveMap()
    self:_SetMood("muse")
    if self._logoTex then self._logoTex:Hide() end
    self:_UpdateHead(run)
    self._hover = nil
    self:_PadReset()
    self._board:Show()
    self._hudBox:Show()
    self:DrawBoard(run)
    self._flickLoop:Start(function(dt) R:_FlickTick(dt) end,
        { stateCheck = function() return E().state == "PLAYING" and E()._run ~= nil end })
    self:RefreshControls()
end

function R:UpdateHUD(run)
    if not self._hudFS or not run then return end
    local t = L()
    local conflicts = run.solved and 0 or ArcadiaNexus.SW_Logic.ConflictCount(run.pos, run.edges)
    local text = string.format("%s: %d\n%s: %d", t.lbl_moves, run.moves, t.lbl_conflicts, conflicts)
    if run.mode == "CAMPAIGN" then
        text = text .. "\n" .. string.format(t.hud_level, run.level) .. "\n" .. string.format(t.hud_par, run.par)
    else
        text = text .. "\n" .. t.mode_chaos .. "\n" .. t["diff_" .. run.difficulty:lower()]
    end
    if run.devTouched then text = text .. "\n|cffff9900[DEV]|r" end
    self._hudFS:SetText(text)
end

-- ============================================================
-- Registrierung
-- ============================================================
ArcadiaNexus.RegisterGame({ save = { slots = 3 }, lifecycle = { leave = "SaveAndPause" },
    id        = "STARWEAVER",
    label     = "Starweaver",
    renderer  = "SW_Renderer",
    engine    = "SW_Engine",
    container = "_swContainer",
    category  = "RAETSEL",
    logo      = CFG.media.logo,
    addedIn   = "1.3.0",
    xp        = 12,
    -- Gamepad (GDD 6.2, S-3, Schritt 7): im laufenden Rätsel Stern wählen/aufnehmen/verschieben/ablegen;
    -- Karte, Slot-Menü und Dialoge bedient die allgemeine Fokus-Navigation (Sterne sind dort kein Ziel).
    input = {
        actions = {
            { id = "UP",     key = "UP",     pad = "PADDUP",    hold = true, labelKey = "pad_action_up" },
            { id = "DOWN",   key = "DOWN",   pad = "PADDDOWN",  hold = true, labelKey = "pad_action_down" },
            { id = "LEFT",   key = "LEFT",   pad = "PADDLEFT",  hold = true, labelKey = "pad_action_left" },
            { id = "RIGHT",  key = "RIGHT",  pad = "PADDRIGHT", hold = true, labelKey = "pad_action_right" },
            { id = "PICK",   key = "SPACE",  pad = "PAD1",      labelKey = "pad_action_pick" },
            { id = "CANCEL", key = "ESCAPE", pad = "PAD2",      labelKey = "pad_action_cancel" },
            { id = "QUIT",   key = "QUIT",   pad = "PAD4",      labelKey = "pad_action_quit" },
        },
        send = function(key, down) ArcadiaNexus.SW_Renderer:PadInput(key, down) end,
        focus = {
            exclude = function(f) return f._swNode == true end,
        },
    },
})

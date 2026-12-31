local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Renderer.lua
-- Renderer von „Gallywix - Fistful of Fortune“: Szene in der Öffnung 560 × 436 (docs/GDD/GallywixSlots/10_Ueberarbeitung.md,
-- Maße in Config.lua). Ein Einstieg R:RenderView(view, event); keine Regel, keine Buchung hier. Das Skelett entsteht
-- einmal in R:Init. RenderView setzt erst den Endzustand der Ansicht (statisch) und startet dann zum Ereignis die
-- Darstellung (Schritt 4: Walzen GWS_Reels, Effekte GWS_Fx, Gallywix GWS_Host, Ton). Alle Animationen laufen in
-- einem GameLoop (R._loop), der im Leerlauf steht; eine kleine Ablaufsteuerung (_At/_Tween) ordnet die Schritte.
-- Die Engine wird nur aus Animationsschritten gerufen (Reveal, automatische Freidrehung), nie aus RenderView selbst,
-- und nur, wenn Fenster, Sitzung und Ereignisnummer noch passen (_Live). Überspringen (Klick ins Walzenfenster)
-- kürzt nur die Darstellung. Tastatur und Gamepad (Schritt 5, 02 §8.2) über R:PadInput: dieselben Knöpfe wie mit der
-- Maus, nur wenn sie gerade frei sind; die Haupttaste (Leertaste/A) schlägt und sichert nie (E-GS12). Tresorwahl per
-- Tastatur mit Cursor bzw. 1–5, im Gamepad über die Fokus-Navigation (input.focus.when/root).

local R = ArcadiaNexus.GWS_Renderer
local CFG = R.CFG

local GAME_ID = "GALLYWIXSLOTS"

local function Loc() return ArcadiaNexus.GetLocaleTable(GAME_ID) end
local function Engine() return ArcadiaNexus.GWS_Engine end
local function D() return ArcadiaNexus.GWS_Data end
local function Fmt(n) return ArcadiaNexus.Format.Score(n or 0) end
local function S() return ArcadiaNexus.GWS_Settings end
local floor = math.floor
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- ============================================================
-- Bausteine
-- ============================================================
--- Setzt Größe und Lage aus einem Rechteck { x, y, b, h } (Design-Punkte, links oben) relativ zu `rel`.
local function Place(region, rel, rect, dx, dy)
    region:SetSize(rect[3], rect[4])
    region:SetPoint("TOPLEFT", rel, "TOPLEFT", rect[1] + (dx or 0), -(rect[2] + (dy or 0)))
end

-- Lage aus dem CFG (02 §10): Jede Platzierung beim Aufbau wird als Schritt gemerkt; R:ApplyLayout führt alle erneut
-- aus, nachdem der Dev-Layout-Editor Werte im CFG geändert hat. Rechtecke darum als Funktion: K("cabinet") liest
-- CFG.cabinet erst beim Ausführen.
local layoutSteps = {}
local function Lay(fn) layoutSteps[#layoutSteps + 1] = fn; fn() end
local function K(key) return function() return CFG[key] end end

--- Wie Place, aber gemerkt; rect = Rechteck oder Funktion, die eines liefert.
local function LayPlace(region, rel, rect)
    if type(rect) ~= "function" then return Place(region, rel, rect) end
    Lay(function() Place(region, rel, rect()) end)
end

local function Tex(parent, file, rect, rel, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
    t:SetTexture(file)
    if rect then LayPlace(t, rel or parent, rect) end
    return t
end

local function Text(parent, size, color, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetFont(FONT, size, flags or "")
    fs:SetTextColor(color[1], color[2], color[3])
    return fs
end

--- Waagrechter Atlas mit `n` gleich breiten Bildern: Bild i (1-basiert), optional mit senkrechtem Zuschnitt.
local function Cell(tex, i, n, top, bottom)
    tex:SetTexCoord((i - 1) / n, i / n, top or 0, bottom or 1)
end

--- Ebene als Frame über die ganze Fläche von `host` mit FrameLevel base + Ebene.
local function Layer(host, base, level)
    local f = CreateFrame("Frame", nil, host)
    f:SetAllPoints(host)
    f:SetFrameLevel(base + level)
    return f
end

local function SetEnabled(btn, on)
    if on then btn:Enable() else btn:Disable() end
    if btn._refresh then btn:_refresh() end
end

--- Messingplatte GWS-22 (Atlas 1 × 4: normal, hover, gedrückt, gesperrt) mit Laufzeittext.
local function PlateButton(parent, rect, onClick)
    local b = CreateFrame("Button", nil, parent)
    LayPlace(b, parent, rect)
    b._art = Tex(b, CFG.media.button_secure)
    b._art:SetAllPoints(b)
    b._label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    b._label:SetPoint("CENTER", b, "CENTER", 0, 1)
    b._state = 1
    function b:_refresh()
        local row = not self:IsEnabled() and 4 or self._state
        self._art:SetTexCoord(0, 1, (row - 1) / 4, row / 4)
        self._label:SetAlpha(self:IsEnabled() and 1 or 0.5)
    end
    function b:SetText(s) self._label:SetText(s) end
    b:SetScript("OnEnter", function(self) self._state = 2; self:_refresh() end)
    b:SetScript("OnLeave", function(self) self._state = 1; self:_refresh() end)
    b:SetScript("OnMouseDown", function(self) if self:IsEnabled() then self._state = 3; self:_refresh() end end)
    b:SetScript("OnMouseUp", function(self) self._state = 1; self:_refresh() end)
    b:SetScript("OnClick", onClick)
    b:_refresh()
    return b
end

local MACHINE_LAYERS = { gears = true, reels = true, win = true, glass = true, bonus = true, cabinet = true, parts = true,
    damage = true }

-- ============================================================
-- Aufbau
-- ============================================================
function R:Init()
    self:CreateMainFrame()
    if not self.frame then return end
    local canvas, M, LV = self._canvas, CFG.media, CFG.level
    local base = canvas:GetFrameLevel()
    self._guard = ArcadiaNexus.TimerGuard.New()

    -- Hinterzimmer in der Öffnung; die Szene darüber wackelt, das Zimmer nicht
    local field = CreateFrame("Frame", nil, canvas)
    LayPlace(field, canvas, K("field"))
    field:SetFrameLevel(base)
    self._field = field
    Tex(Layer(field, base, LV.bg), M.bg, nil, nil, "BACKGROUND"):SetAllPoints(field)
    self:_CreateFrameArt(canvas, base)

    local play = CreateFrame("Frame", nil, field)
    play:SetSize(CFG.field[3], CFG.field[4])
    play:SetPoint("CENTER", field, "CENTER", 0, 0)
    play:SetFrameLevel(base + 1)
    self._play = play
    local Ly = {}
    -- Der Automat steht in einem eigenen Rahmen: er ruckt und zittert, Hebel, Handschuh und Gallywix nicht.
    local machine = CreateFrame("Frame", nil, play)
    machine:SetSize(CFG.field[3], CFG.field[4])
    self._machine, self._joltX, self._trembleX = machine, 0, 0
    self:_PlaceMachine()
    for name, lv in pairs(LV) do
        if lv >= 1 and lv <= LV.host then Ly[name] = Layer(MACHINE_LAYERS[name] and machine or play, base, lv) end
    end
    self._layers = Ly

    self:_CreateMachine(Ly)
    self:_CreateReels(Ly)
    self:_CreateControlsRight(Ly)
    self:_CreateSide(Ly)
    self:_CreateBonus(Ly)
    self:_CreateAnimation(Ly)

    local logoHost = Layer(field, base, LV.host)
    self._logoHost = logoHost
    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(logoHost, M.logo,
        { w = CFG.logo_w, h = CFG.logo_h, x = CFG.logo_ofs_x, y = CFG.logo_ofs_y, alpha = CFG.logo_alpha })
    Lay(function()
        R._logoTex:SetSize(CFG.logo_w, CFG.logo_h)
        R._logoTex:SetPoint("CENTER", logoHost, "CENTER", CFG.logo_ofs_x, CFG.logo_ofs_y)
        R._logoTex:SetAlpha(CFG.logo_alpha)
    end)

    local dialogHost = Layer(canvas, base, LV.dialog)
    self._dialogHost = dialogHost
    self._devText = dialogHost:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
    self._devText:SetPoint("BOTTOM", canvas, "BOTTOM", 0, 6)

    self:_CreateSlotMenu()
    self:_CreateControls()
    self:EnterIdleState()

    self.frame:SetScript("OnHide", function()
        R._guard:Cancel()
        R:_StopAnim()
        ArcadiaNexus.GameSession:HandleRendererHide(GAME_ID, Engine(), function(E)
            if E.slot then return E:SaveAndPause() end
        end)
    end)

    local Bus = ArcadiaNexus.Engine
    Bus:On("GWS_STARTED", function(view) R:OnStarted(view) end)
    Bus:On("GWS_VIEW", function(view, event, roundView) R:RenderView(view, event, roundView) end)
    Bus:On("GWS_PARTIE_DONE", function(view, data) R:OnPartieDone(view, data) end)
    Bus:On("GWS_STOPPED", function() R:EnterIdleState() end)
    Bus:On("GWS_RESULT_FAILED", function() R:OnResultFailed() end)
    Bus:On("GWS_SETTING", function(key)
        if (key == "showModel" or key == "gallywixComments" or key == "reducedMotion") and R._play:IsShown() then R._host:Refresh() end
    end)
end

function R:CreateMainFrame()
    if self.frame then return end
    local UI = ArcadiaNexus.UI
    local panel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not panel then return end
    local viewport = UI.CreateGameViewport(panel, {
        outerName = "ArcadiaNexus_GWS_Container", designW = CFG.design_w, designH = CFG.design_h,
        offsetY = CFG.design_ofs_y,
    })
    viewport.outer:Hide()
    self.frame, self._canvas = viewport.outer, viewport.canvas
    ArcadiaNexus._gwsContainer = viewport.outer
    -- Tastatur (02 §8.2): nur bei eigener Sitzung, ohne Chatfokus und ohne offenen Dialog; sonst geht jede Taste weiter.
    local f = viewport.outer
    f:EnableKeyboard(true)
    UI.SetKeyPropagation(f, true)   -- gleich beim Kampfwächter anmelden (N-041)
    local function OnKey(frame, key, down)
        local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        -- Dev-Taste (F8) übernimmt nur ein angemeldetes Dev-Addon im DevMode (PLAN_DEVMODE Schritt 7, E-D4).
        if down and not focus and ArcadiaNexus.DevKey and ArcadiaNexus.DevKey(GAME_ID, key) then
            UI.SetKeyPropagation(frame, false)
            return
        end
        local E = Engine()
        local owns = E._sessionId and ArcadiaNexus.GameSession:IsSession(E, E._sessionId)
        if not R:IsPadKey(key) or not owns or (focus and focus ~= frame)
            or (UI.IsInputOverlayOpen and UI.IsInputOverlayOpen()) then
            UI.SetKeyPropagation(frame, true)
            return
        end
        UI.SetKeyPropagation(frame, not R:PadInput(key, down))
    end
    f:SetScript("OnKeyDown", function(frame, key) OnKey(frame, key, true) end)
    f:SetScript("OnKeyUp", function(frame, key) OnKey(frame, key, false) end)
end

--- Rahmen um die Öffnung (deckend bis zum Bildrand) und darüber die Kopfzeile mit vier Werten.
function R:_CreateFrameArt(canvas, base)
    local art = CreateFrame("Frame", nil, canvas)
    art:SetSize(CFG.frame_w, CFG.frame_h)
    art:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    art:SetFrameLevel(base + CFG.level.frame)
    self._frameTex = art
    Tex(art, CFG.media.frame):SetAllPoints(art)

    local head = Layer(canvas, base, CFG.level.frame + 1)
    self._head, self._hud = head, {}
    for i = 1, #CFG.head_cols do
        local fs = Text(head, CFG.head_size, CFG.label_on)
        Lay(function() fs:SetPoint("CENTER", canvas, "TOPLEFT", CFG.field[1] + CFG.head_cols[i], CFG.head_y) end)
        self._hud[i] = fs
    end
end

--- Lage und Größen aus dem CFG erneut anwenden (Dev-Layout-Editor, 02 §10). Ändert keinen Spielzustand; ein
--- sichtbares Bild wird mit den neuen Maßen neu gezeichnet.
function R:ApplyLayout()
    if not self._play then return false end
    for _, fn in ipairs(layoutSteps) do fn() end
    if self._view then self:_ApplyStatic(self._view) end
    return true
end

--- Gehäuse, Zahnräder, Schild mit Drucklampen und Faktoren, Linienlampen, Druckanzeige, Anzeige, Schäden und Ausfall.
function R:_CreateMachine(Ly)
    local M = CFG.media
    self._gears = { Tex(Ly.gears, M.gear, K("gear_l"), nil, "BACKGROUND"),
        Tex(Ly.gears, M.gear, K("gear_s"), nil, "BACKGROUND") }
    Tex(Ly.cabinet, M.cabinet, K("cabinet"))

    self._lineLamps = {}
    for i = 1, #CFG.line_lamps do
        local t = Tex(Ly.parts, M.lamp, function()
            local p = CFG.line_lamps[i]
            return { p[1], p[2], CFG.line_lamp, CFG.line_lamp }
        end)
        Cell(t, 1, 2)
        self._lineLamps[i] = t
    end
    self._stageLamps = {}
    for i = 1, #CFG.stage_lamps do
        local t = Tex(Ly.parts, M.lamp, function()
            local p = CFG.stage_lamps[i]
            return { p[1], p[2], CFG.stage_lamp, CFG.stage_lamp }
        end)
        Cell(t, 1, 2)
        self._stageLamps[i] = t
    end
    self:_CreateFactors(Ly.parts)
    Tex(Ly.parts, M.gauge, K("gauge"))
    self._needle = Tex(Ly.parts, M.gauge_needle, K("gauge"), nil, "OVERLAY")

    local dc, sc = CFG.display_color, CFG.display_sub_color
    self._displayText = Text(Ly.parts, CFG.display_big, dc)
    self._subText = Text(Ly.parts, CFG.display_sub, sc)
    for _, fs in ipairs({ self._displayText, self._subText }) do
        fs:SetWordWrap(false)
        fs:SetJustifyH("CENTER")
    end
    Lay(function() R:_PlaceDisplay() end)

    self._damage = {}
    for i = 1, 3 do
        local d = Tex(Ly.damage, M["damage_" .. i], K("cabinet"), nil, "ARTWORK", i)
        d:Hide()
        self._damage[i] = d
    end
    self._bustGlass = Tex(Ly.damage, M.bust_glass, K("reels"), nil, "OVERLAY")
end

--- Faktoren ×1,5, ×2, ×5 unter den Drucklampen. Jeder sitzt in einem eigenen Rahmen, damit er beim Treffer aufspringen kann.
function R:_CreateFactors(parent)
    self._factors = {}
    for i = 1, #CFG.stage_lamps do
        local spot = CreateFrame("Frame", nil, parent)
        spot:SetSize(1, 1)
        Lay(function()
            spot:SetPoint("CENTER", parent, "TOPLEFT", CFG.stage_lamps[i][1] + CFG.stage_lamp / 2, -CFG.factor_y)
        end)
        local f = CreateFrame("Frame", nil, spot)
        f:SetSize(48, 16)
        f:SetPoint("CENTER", spot, "CENTER", 0, 0)
        f.text = Text(f, CFG.factor_size, CFG.factor_off, "OUTLINE")
        f.text:SetPoint("CENTER", f, "CENTER", 0, 0)
        f.text:SetText(Loc()["stage_" .. (i + 1)])
        self._factors[i] = f
    end
end

--- Faktoren zur Stufe k: erreichter hell, `nextUp` = der nächste glimmt (Entscheidung offen), übrige grau.
--- Was der nächste Schlag brächte, steht fest; ob er gelingt, verrät nichts.
function R:_ShowFactors(k, nextUp)
    local GL = ArcadiaNexus.GameLoop
    for i, f in ipairs(self._factors) do
        local glow = nextUp and i == k + 1
        local c = (i == k and CFG.factor_on) or (glow and CFG.factor_next) or CFG.factor_off
        f.text:SetTextColor(c[1], c[2], c[3])
        f:SetScale(1)
        f.state = (i == k and "on") or (glow and "next") or "off"
        local g = CFG.factor_glimmer
        if glow and not S():Get("reducedMotion") then
            local t = 0
            f:SetAlpha(g[1])
            GL.Animate(f, function(dt)
                t = t + dt
                f:SetAlpha(g[1] + (g[2] - g[1]) * (0.5 - 0.5 * math.cos(t / CFG.factor_glimmer_time * 2 * math.pi)))
            end)
        else
            GL.StopAnimation(f)
            f:SetAlpha(glow and (g[1] + g[2]) / 2 or 1)
        end
    end
end

--- Zwei Zeilen in der Anzeige; ohne zweite Zeile steht die erste in der Mitte.
function R:_PlaceDisplay()
    local d, two = CFG.display, (self._subText:GetText() or "") ~= ""
    local w = d[3] - CFG.display_pad * 2
    self._displayText:SetSize(w, 22)
    self._displayText:SetPoint("CENTER", self._layers.parts, "TOPLEFT", d[1] + d[3] / 2, -(d[2] + (two and CFG.display_y or d[4] / 2)))
    self._subText:SetSize(w, 14)
    self._subText:SetPoint("CENTER", self._layers.parts, "TOPLEFT", d[1] + d[3] / 2, -(d[2] + CFG.display_sub_y))
end

--- Walzen (Symbole in GWS_Reels), Gewinnrahmen, Glas und Ausfall-Kreuze.
--- Zelle pos = (Zeile − 1) · 3 + Walze.
function R:_CreateReels(Ly)
    local M = CFG.media
    for col = 1, 3 do
        Tex(Ly.reels, M.reel_strip, function()
            local r = CFG.reels
            return { r[1] + (col - 1) * (CFG.reel_w + CFG.reel_gap), r[2], CFG.reel_w, r[4] }
        end, nil, "BACKGROUND")
    end
    self._reels = ArcadiaNexus.GWS_Reels.New(Ly.reels, CFG, function(s) return CFG.sym_prefix .. CFG.sym_files[s] end)
    Lay(function() R._reels:ApplyLayout() end)
    self._cells = {}
    for pos = 1, 9 do
        local row, col = math.floor((pos - 1) / 3), (pos - 1) % 3
        local c = {}
        local function Cell0()
            local cell = CFG.cell
            local x, y = CFG.reels[1] + col * (CFG.reel_w + CFG.reel_gap), CFG.reels[2] + row * cell
            c.cx, c.cy = x + cell / 2, y + cell / 2
            return x, y, cell
        end
        c.win = Tex(Ly.win, M.win_frame, function() local x, y, cell = Cell0(); return { x, y, cell, cell } end)
        c.win:SetBlendMode("ADD")
        local wc = CFG.win_color
        c.win:SetVertexColor(wc[1], wc[2], wc[3])
        c.x = Tex(Ly.damage, M.bust_x, function()
            local x, y, cell = Cell0()
            local m = CFG.bust_x
            return { x + (cell - m) / 2, y + (cell - m) / 2, m, m }
        end, nil, "OVERLAY", 2)
        self._cells[pos] = c
    end
    Tex(Ly.glass, M.reel_glass, K("reels"))
end

--- Rechte Spalte: Hebel mit Sockel, Boxhandschuh mit Leuchten, Sichern-/Weiter-Platte.
function R:_CreateControlsRight(Ly)
    local M = CFG.media
    local lever = CreateFrame("Button", nil, Ly.side)
    LayPlace(lever, Ly.side, K("lever"))
    lever._art = Tex(lever, M.lever)
    lever._art:SetAllPoints(lever)
    lever:SetScript("OnClick", function() if not R:SkipToResult() then Engine():Pull() end end)
    self._leverBtn = lever
    self._leverLabel = Text(Ly.side, 13, CFG.label_on, "OUTLINE")
    self._leverLabel:SetText(Loc().btn_lever)
    self._gloveLabel = Text(Ly.side, 13, CFG.label_on, "OUTLINE")
    self._gloveLabel:SetText(Loc().btn_strike)
    Lay(function()
        local a, b = CFG.lever_label, CFG.glove_label
        R._leverLabel:SetPoint("CENTER", Ly.side, "TOPLEFT", a[1], -a[2])
        R._gloveLabel:SetPoint("CENTER", Ly.side, "TOPLEFT", b[1], -b[2])
    end)

    local top = CreateFrame("Frame", nil, Ly.side)
    top:SetAllPoints(Ly.side)
    top:SetFrameLevel(Ly.side:GetFrameLevel() + 2)
    Tex(top, M.lever_base, K("lever_base"), Ly.side)

    local glow = Tex(Ly.side, M.fx_glow, nil, nil, "BACKGROUND")
    Lay(function()
        local g = CFG.glove
        glow:SetSize(CFG.glove_glow, CFG.glove_glow)
        glow:SetPoint("CENTER", Ly.side, "TOPLEFT", g[1] + g[3] / 2, -(g[2] + g[4] / 2))
    end)
    glow:SetBlendMode("ADD")
    local gc = CFG.glow_color
    glow:SetVertexColor(gc[1], gc[2], gc[3])
    self._gloveGlow = glow
    local glove = CreateFrame("Button", nil, top)
    LayPlace(glove, Ly.side, K("glove"))
    glove._art = Tex(glove, M.glove)
    glove._art:SetAllPoints(glove)
    Cell(glove._art, 1, 3, CFG.glove_crop[1], CFG.glove_crop[2])
    glove:SetScript("OnClick", function() Engine():Strike() end)
    self._strikeBtn = glove

    -- Sichern und Weiter sitzen am Automaten und bewegen sich mit ihm
    local plate = Layer(Ly.parts, Ly.parts:GetFrameLevel(), 2)
    self._secureBtn = PlateButton(plate, K("secure"), function() Engine():Secure() end)
    self._secureBtn:SetText(Loc().btn_secure)
    self._nextBtn = PlateButton(plate, K("secure"), function() Engine():Advance() end)
end

--- Linke Spalte: Gallywix mit Sprechblase (GWS_Host), Abbruch/Neustart, Einsatz-Chips; in der Partie nur der gesetzte.
function R:_CreateSide(Ly)
    local UI, M, host = ArcadiaNexus.UI, CFG.media, Ly.host
    self._host = ArcadiaNexus.GWS_Host.New(host, CFG, Loc, S(), function(frame, fn)
        local GL = ArcadiaNexus.GameLoop
        if fn then GL.Animate(frame, fn) else GL.StopAnimation(frame) end
    end)
    Lay(function() R._host:ApplyLayout() end)

    local L, s = Loc(), CFG.side_buttons
    self._abortBtn = UI.CreateArcadiaButton(host, L.btn_abort, s[3], s[4])
    LayPlace(self._abortBtn, host, K("side_buttons"))
    self._abortBtn:SetScript("OnClick", function() R:ConfirmAbort() end)
    self._resetBtn = UI.CreateArcadiaButton(host, L.btn_reset, s[3], s[4])
    LayPlace(self._resetBtn, host, K("side_buttons"))
    self._resetBtn:SetScript("OnClick", function() if not R:SkipToResult() then R:ConfirmReset() end end)

    -- Chips: 25 grün, 50 rot, 100 blau, 200 = zwei blaue versetzt (02 §8.3); gesperrte Stufen entsättigt
    local CC = UI.CasinoChips
    local function Stack(f, bet)
        local stack = bet == 200 and 2 or 1
        for k = 1, stack do
            local t = f:CreateTexture(nil, "ARTWORK", nil, k)
            t:SetPoint("CENTER", f, "CENTER", (k - 1) * 4 - (stack - 1) * 2, (k - 1) * 4 - (stack - 1) * 2)
            CC.SetVariant(t, CFG.chip_colors[bet], k)
            f._chips[k] = t
        end
        return stack
    end
    self._betBtns = {}
    for i, bet in ipairs(D().BETS) do
        local btn = CreateFrame("Button", nil, host)
        btn._sel = Tex(btn, M.fx_glow, nil, nil, "BACKGROUND")
        btn._sel:SetPoint("CENTER")
        btn._sel:SetBlendMode("ADD")
        btn._chips = {}
        local stack = Stack(btn, bet)
        Lay(function()
            local ch, size = CFG.chips, CFG.chip
            Place(btn, host, { ch[1] + (i - 1) % 2 * (ch[3] - size), ch[2] + floor((i - 1) / 2) * (ch[4] - size), size, size })
            btn._sel:SetSize(size * 1.5, size * 1.5)
            for _, t in ipairs(btn._chips) do t:SetSize(size - stack * 2, size - stack * 2) end
        end)
        btn._value = Text(btn, 13, { 1, 1, 1 }, "OUTLINE")
        btn._value:SetPoint("CENTER", btn, "CENTER", 0, 0)
        btn._value:SetText(tostring(bet))
        btn.bet = bet
        btn:SetScript("OnClick", function() if not R:SkipToResult() then Engine():SetBet(bet) end end)
        self._betBtns[i] = btn
    end

    -- Während der Partie: „Einsatz“ und der gesetzte Chip
    local shown = CreateFrame("Frame", nil, host)
    shown:SetAllPoints(host)
    shown:Hide()
    shown._label = Text(shown, 13, CFG.label_on, "OUTLINE")
    shown._label:SetText(Loc().hud_bet)
    shown._bets = {}
    for _, bet in ipairs(D().BETS) do
        local f = CreateFrame("Frame", nil, shown)
        f._chips = {}
        local stack = Stack(f, bet)
        f._value = Text(f, 13, { 1, 1, 1 }, "OUTLINE")
        f._value:SetPoint("CENTER", f, "CENTER", 0, 0)
        f._value:SetText(tostring(bet))
        Lay(function()
            local at, size = CFG.bet_chip, CFG.chip
            Place(f, host, { at[1], at[2], size, size })
            for _, t in ipairs(f._chips) do t:SetSize(size - stack * 2, size - stack * 2) end
        end)
        shown._bets[bet] = f
    end
    Lay(function() shown._label:SetPoint("CENTER", host, "TOPLEFT", CFG.bet_label[1], -CFG.bet_label[2]) end)
    self._betShown = shown
end

--- Tresor im Walzenfenster: die Walzen verdunkeln sich, davor fünf Türen (drei oben, zwei unten).
function R:_CreateBonus(Ly)
    local M, bonus = CFG.media, Ly.bonus
    local panel = CreateFrame("Frame", nil, bonus)
    LayPlace(panel, bonus, K("reels"))
    local shade, vs = panel:CreateTexture(nil, "BACKGROUND"), CFG.vault_shade
    shade:SetColorTexture(vs[1], vs[2], vs[3], vs[4])
    shade:SetAllPoints(panel)
    self._vault = panel
    self._doors = {}
    for d = 1, D().VAULT_DOORS do
        local b = CreateFrame("Button", nil, panel)
        b._art = Tex(b, M.vault_door)
        b._art:SetAllPoints(b)
        Cell(b._art, 1, 2)
        b._value = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        b._value:SetPoint("CENTER", b, "CENTER", 0, -4)
        -- Tastatur-Cursor (Pfeiltasten + Leertaste)
        b._cursor = Tex(b, M.fx_glow, nil, nil, "OVERLAY")
        b._cursor:SetPoint("CENTER")
        Lay(function()
            local at, dw = CFG.vault_doors[d], CFG.vault_door
            Place(b, bonus, { at[1], at[2], dw[1], dw[2] })
            b._cursor:SetSize(dw[1] * 1.5, dw[2] * 1.4)
        end)
        b._cursor:SetBlendMode("ADD")
        b._cursor:Hide()
        b:SetScript("OnClick", function() Engine():PickVault(d) end)
        self._doors[d] = b
    end
end

--- Animation: Effektebene, Faktor-Texte der Linien, Überspringen-Fläche über dem Walzenfenster, ein GameLoop.
function R:_CreateAnimation(Ly)
    -- Effekte nur innerhalb der Szene (Münzregen fällt nicht über den Rand hinaus)
    Ly.fx:SetClipsChildren(true)
    self._fx = ArcadiaNexus.GWS_Fx.New(Ly.fx, CFG, self._play)
    self._lineText = {}
    local fc = CFG.factor_color
    for i = 1, #D().LINES do
        local fs = Ly.fx:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        fs:SetTextColor(fc[1], fc[2], fc[3])
        fs:Hide()
        self._lineText[i] = fs
    end
    local skip = CreateFrame("Button", nil, Ly.fx)
    LayPlace(skip, Ly.fx, K("reels"))
    skip:SetFrameLevel(Ly.fx:GetFrameLevel() + 5)
    skip:SetScript("OnClick", function() R:Skip() end)
    skip:EnableMouse(false)
    self._skipBtn = skip
    self._loop = ArcadiaNexus.GameLoop.Create(nil, self._play)
    self._steps, self._tweens, self._clock, self._gen, self._gearAngle = {}, {}, 0, 0, 0
end

function R:_CreateSlotMenu()
    local UI, L, S = ArcadiaNexus.UI, Loc(), ArcadiaNexus.GWS_Settings
    self._slotMenu = UI.CreateSaveSlotMenu({
        parent = self._canvas, maxSlots = S.MAX_SLOTS, L = L, title = L.slot_title,
        loadSlot = function(n) return S:LoadSlot(n) end,
        deleteSlot = function(n) S:DeleteSlot(n) end,
        canContinue = function(save) return ArcadiaNexus.GWS_Logic.ValidateSave(save) == true end,
        formatInfo = function(save) return R:FormatSlot(save) end,
        isPaused = function(save) return type(save) == "table" and save.partie ~= nil end,
        onNewGame = function(n) R:OpenSlot(n, "new") end,
        onContinue = function(n) R:OpenSlot(n, "continue") end,
    })
end

function R:FormatSlot(save)
    local L = Loc()
    if ArcadiaNexus.GWS_Logic.ValidateSave(save) ~= true then return L.slot_corrupt end
    if save.partie then
        return string.format(L.slot_info_partie, Fmt(save.capital), save.partie.round, D().ROUNDS)
    end
    return string.format(L.slot_info, Fmt(save.capital), Fmt(save.peakCapital))
end

function R:OpenSlot(n, mode)
    local UI, L = ArcadiaNexus.UI, Loc()
    self._slotMenu:Hide()
    local ok, why = Engine():StartGame({ slot = n, mode = mode })
    if not ok then
        if why == "corrupt" then
            UI.ShowChoicePopup({ parent = self._dialogHost, title = L.slot_corrupt, body = L.slot_corrupt_body,
                buttons = { { label = L.btn_cancel, onClick = function()
                    UI.HideChoicePopup(R._dialogHost); R._slotMenu:Show()
                end } } })
        else
            self._slotMenu:Show()
        end
    end
end

function R:_CreateControls()
    local L, UI = Loc(), ArcadiaNexus.UI
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    self._startBtn = UI.CreateArcadiaButton(bar.frame, L.btn_start, 160, 32)
    self._startBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    self._startBtn:SetScript("OnClick", function()
        if Engine().slot then Engine():SaveAndPause() else R:ShowSlotMenu() end
    end)
    self:RefreshControls()
end

function R:RefreshControls()
    if not self._startBtn then return end
    local L = Loc()
    self._startBtn:SetLabel(Engine().slot and L.btn_pause or L.btn_start)
end


-- ============================================================
-- Zustände
-- ============================================================
function R:ShowSlotMenu()
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    self._logoHost:Hide()
    self._slotMenu:Refresh()
    self._slotMenu:Show()
end

function R:EnterIdleState()
    self._preview = nil
    self._guard:Cancel()
    self._pendingResult = nil
    self._keysUsed, self._doorCursor = nil, nil
    self:_StopAnim()
    self:_Tremble(0)
    self._host:Hide()
    self._view = nil
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    ArcadiaNexus.UI.HideChoicePopup(self._dialogHost)
    if self._slotMenu then self._slotMenu:Hide() end
    self._play:Hide()
    self._head:Hide()
    self._devText:SetText("")
    self._logoHost:Show()
    self._logoTex:Show()
    self:RefreshControls()
end

function R:OnStarted(view)
    self._guard:Cancel()
    self._pendingResult = nil
    ArcadiaNexus.UI.HideResultDialog(self._dialogHost)
    ArcadiaNexus.UI.HideChoicePopup(self._dialogHost)
    self._slotMenu:Hide()
    self._logoHost:Hide()
    self._play:Show()
    self._head:Show()
    self._host:Show()
    self._host:Refresh()
    self:RefreshControls()
    self._view = nil
    self:RenderView(view, nil)
    if view and view.phase == "READY" then self._host:Say("idle", true) end
end

local function BonusNames(list)
    local L, out = Loc(), {}
    for _, kind in ipairs(list or {}) do out[#out + 1] = L["bonus_" .. kind] end
    return table.concat(out, ", ")
end

--- „Bonus folgt: …“; bei allen drei Boni nur die Namen, sonst wird die Zeile zu lang.
local function BonusNext(list)
    if #list > 2 then return BonusNames(list) end
    return string.format(Loc().hud_bonus_next, BonusNames(list))
end

local function Label(fs, on)
    local c = on and CFG.label_on or CFG.label_off
    fs:SetTextColor(c[1], c[2], c[3])
end

local function Lamp(tex, on, color, w)
    Cell(tex, on and 2 or 1, 2)
    if on then tex:SetVertexColor(color[1], color[2], color[3]) else tex:SetVertexColor(w or 1, w or 1, w or 1) end
end

local function ActiveBonus(view)
    for _, q in ipairs(view.queue or {}) do if q.active then return q end end
end

--- Ruhebild ohne Partie (kosmetisch, nie ein Ergebnis).
local IDLE_GRID = { 3, 8, 3, 6, 8, 6, 1, 8, 1 }

-- ============================================================
-- Ablaufsteuerung (ein GameLoop für Walzen, Effekte und Schritte)
-- ============================================================
local function ByTime(a, b) if a.t ~= b.t then return a.t < b.t end return a.n < b.n end

--- Schritt nach `delay` Sekunden Darstellungszeit. keep = bleibt beim Überspringen stehen (automatische Freidrehung).
function R:_At(delay, fn, keep)
    self._stepN = (self._stepN or 0) + 1
    self._steps[#self._steps + 1] = { t = self._clock + delay, fn = fn, keep = keep, n = self._stepN }
    self:_Kick()
end

--- Verlauf über `dur` Sekunden nach `delay`: fn(p) mit p = 0 … 1; fn(0) sofort, fn(1) am Ende und beim Überspringen.
function R:_Tween(key, dur, fn, delay)
    self._tweens[key] = { t = -(delay or 0), dur = math.max(dur, 0.001), fn = fn }
    fn(0)
    self:_Kick()
end

function R:_Kick()
    if self._running then return end
    self._running = true
    self._skipBtn:EnableMouse(true)
    self._loop:Start(function(dt) R:_Tick(dt) end)
end

--- Ein Bild. Rückgabe: true, solange noch etwas läuft.
function R:_Tick(dt)
    self._clock = self._clock + dt
    local gen, due, keep = self._gen, {}, {}
    for _, st in ipairs(self._steps) do
        if st.t <= self._clock then due[#due + 1] = st else keep[#keep + 1] = st end
    end
    self._steps = keep
    table.sort(due, ByTime)
    for _, st in ipairs(due) do
        if self._gen ~= gen then break end
        st.fn()
    end
    for key, tw in pairs(self._tweens) do
        tw.t = tw.t + dt
        if tw.t >= 0 then
            local p = math.min(1, tw.t / tw.dur)
            if p >= 1 then self._tweens[key] = nil end
            tw.fn(p)
        end
    end
    local reels = self._reels:Update(dt)
    if reels then
        self._gearAngle = self._gearAngle + dt * CFG.gear_speed
        self._gears[1]:SetRotation(self._gearAngle)
        self._gears[2]:SetRotation(-self._gearAngle * 1.7)
    end
    local fx = self._fx:Update(dt)
    local busy = reels or fx or #self._steps > 0 or next(self._tweens) ~= nil
    if not busy then self:_Idle() end
    return busy
end

function R:_Idle()
    self._running = false
    self._loop:Stop()
    self._skipBtn:EnableMouse(false)
    -- Ergebnisdialog erst nach der Darstellung der letzten Runde
    local pend = self._pendingResult
    if pend then
        self._pendingResult = nil
        self:OnPartieDone(pend[1], pend[2])
    end
end

function R:IsAnimating() return self._running == true end

--- Darstellung abbrechen ohne ihre Schritte (Neuaufbau, Verlassen). Walzen springen auf ihr Endbild.
function R:_StopAnim()
    if not self._loop then return end
    self._gen = self._gen + 1
    self._steps, self._tweens = {}, {}
    if self._reels:IsActive() then
        self._reels.opts.onDone, self._reels.opts.onStop = nil, nil
        self._reels:Finish(false)
    end
    self._fx:Clear()
    self._joltX = 0
    self:_PlaceMachine()
    self:_StopReelSound()
    for _, fs in ipairs(self._lineText) do fs:Hide() end
    if self._host.dancing then self._host:Dance(false) end
    self:_Idle()
end

--- Überspringen (Klick ins Walzenfenster): Walzen sofort auf das Endbild, Schritte jetzt ausführen, Verläufe ans Ende,
--- Effekte weg. Schritte mit keep (automatische Freidrehung) laufen ihre Zeit weiter. Ändert nie den Spielzustand
--- selbst: die Schritte rufen dieselben Meldungen wie ohne Überspringen, nur früher. Startet ein Schritt eine neue
--- Darstellung (Reveal → Vorschau), läuft diese normal weiter.
function R:Skip()
    if not self._running then return false end
    local gen = self._gen
    for _ = 1, 20 do
        self._reels:Finish(true)
        if self._gen ~= gen then return true end
        local due, keep = {}, {}
        for _, st in ipairs(self._steps) do
            if st.keep then keep[#keep + 1] = st else due[#due + 1] = st end
        end
        if #due == 0 and not self._reels:IsActive() then break end
        self._steps = keep
        table.sort(due, ByTime)
        for _, st in ipairs(due) do
            st.fn()
            if self._gen ~= gen then return true end
        end
    end
    for key, tw in pairs(self._tweens) do
        self._tweens[key] = nil
        tw.fn(1)
    end
    self._fx:Clear()
    if #self._steps == 0 then self:_Idle() end
    return true
end

--- Wartet nach der letzten Runde noch ein Ergebnis, zählt der erste Griff zu Hebel, Einsatz oder „Konto zurücksetzen“ als
--- Überspringen: Der Ergebnisdialog erscheint sofort (Audit 1.3.0, N-038). Rückgabe: true = Klick verbraucht.
function R:SkipToResult()
    if not self._pendingResult then return false end
    for _ = 1, 5 do
        if not self:Skip() or not self._pendingResult then break end
    end
    return true
end

--- Darf ein Animationsschritt die Engine rufen? Fenster sichtbar, Sitzung läuft, Ereignisnummer unverändert.
function R:_Live(seq)
    local E = Engine()
    local p = E.slot and E.slot.partie
    return self.frame:IsShown() and E.state == "PLAYING" and p ~= nil and p.seq == seq
end

function R:_Reveal(seq)
    if self:_Live(seq) then Engine():Reveal(seq) end
end

function R:_Cue(key) return Engine():PlayCue(key) end

function R:_Laugh()
    if self._host:Laugh() then Engine().own:Touch() end
end

function R:_StopReelSound()
    if self._reelSound then
        Engine():StopCue(self._reelSound)
        self._reelSound = nil
    end
end

local function Opts(base)
    local f = S():Get("fastReels") and CFG.fast_factor or 1
    return { spin = base.spin * f, gap = base.gap * f, speed = base.speed, land_min = base.land_min * f,
        land_max = base.land_max * f }
end

-- ============================================================
-- Endzustand (statisch)
-- ============================================================
--- Erste Zeile der Anzeige. Beträge groß, Anleitungen (small) in kleinerer Schrift.
function R:_SetDisplay(text, dim, small)
    self._displayText:SetFont(FONT, small and CFG.display_small or CFG.display_big, "")
    self._displayText:SetText(text or "")
    self._displayText:SetAlpha(dim and CFG.display_dim or 1)
end

--- Zweite Zeile: Anleitung oder Bonus; nil = leer.
function R:_SetSub(text)
    self._subText:SetText(text or "")
    self:_PlaceDisplay()
end

function R:_ShowWon(amount)
    self._shownWon = amount
    self:_SetDisplay(string.format(Loc().display_won, Fmt(amount)))
end

--- Gewinnrahmen und Linienlampen für `lines` (nil = alle aus); alpha je Linie optional.
function R:_ShowLines(lines, alpha)
    local win = {}
    for i, q in ipairs(lines or {}) do
        if q > 0 then
            local a = alpha and alpha[i] or 1
            for _, pos in ipairs(D().LINES[i]) do win[pos] = math.max(win[pos] or 0, a) end
        end
    end
    for pos = 1, 9 do
        local c = self._cells[pos]
        c.win:SetShown(win[pos] ~= nil)
        c.win:SetAlpha(win[pos] or 1)
    end
    for i, lamp in ipairs(self._lineLamps) do
        Lamp(lamp, lines ~= nil and (lines[i] or 0) > 0, CFG.line_lamp_color)
    end
end

--- Automat an seiner Stelle, versetzt um Ruck und Zittern.
function R:_PlaceMachine()
    self._machine:SetPoint("CENTER", self._play, "CENTER", self._joltX + self._trembleX, 0)
end

--- Ruck zur Seite um `px` (weg vom Handschuh), schwingt aus; startet nach `delay`.
function R:_Jolt(px, delay)
    if S():Get("reducedMotion") then return end
    self:_Tween("jolt", CFG.jolt_time, function(p)
        R._joltX = p > 0 and p < 1 and -px * (1 - p) ^ 2 * math.cos(p * 3 * math.pi) or 0
        R:_PlaceMachine()
    end, delay)
end

--- Leichtes Zittern in Schüben, solange Druck auf dem Automaten steht (ab Stufe 2).
function R:_Tremble(k)
    local GL, amp = ArcadiaNexus.GameLoop, CFG.tremble[k] or 0
    if S():Get("reducedMotion") then amp = 0 end
    if amp == self._trembleAmp then return end
    self._trembleAmp = amp
    if amp > 0 then
        local t = 0
        GL.Animate(self._machine, function(dt)
            t = t + dt
            R._trembleX = amp * math.max(0, math.sin(t / CFG.tremble_period * 2 * math.pi)) * math.sin(t * 70)
            R:_PlaceMachine()
        end)
    else
        GL.StopAnimation(self._machine)
        self._trembleX = 0
        self:_PlaceMachine()
    end
end

function R:_NeedleAngle(k) return -math.rad(CFG.gauge_angles[math.min(k, 3) + 1]) end

--- Einziger Darstellungseinstieg. Erst Endzustand der Ansicht, dann (nur mit Ereignis) die Darstellung dazu.
--- Ohne Ereignis (Wiederaufnahme, Neuaufbau) wird SPINNING/STRIKING im nächsten Bild aufgelöst.
--- roundView = Ansicht der gerade abgeschlossenen Runde (Sichern ohne Bonus, Ausfall): die Partie steht dann schon in
--- ROUND_READY oder ist geschlossen; Darstellung und Maschinenbild kommen aus dieser Ansicht.
function R:RenderView(view, event, roundView)
    if not view or not self._play then return end
    local prev = self._view
    self._view = view
    if roundView then
        self._machineView = roundView
    elseif view.round ~= nil or view.phase == "READY" then
        self._machineView = nil
    end
    self._prevWon = self._shownWon
    self:_StopAnim()
    self._fx:SetReduced(S():Get("reducedMotion"))
    self:_ApplyStatic(view)
    local ph, seq = view.phase, view.seq
    if roundView and event then
        self:_PresentRound(roundView, event, prev)
    elseif ph == "SPINNING" or ph == "STRIKING" then
        if event then
            self:_Present(view, event, prev)
        else
            self:_At(0, function() R:_Reveal(seq) end)
        end
    elseif event then
        self:_Present(view, event, prev)
    end
    if ph == "BANKRUPT" and (not prev or prev.phase ~= "BANKRUPT") then
        self._host:Say("bankrupt")
        self._host:Mood("laugh")
        self:_Laugh()
        self:_Cue("Bankrupt")
    end
end

--- Endbild einer abgeschlossenen Runde: Raster und Linien des letzten Ergebnisses (Dynamit-Raster vor gesichertem).
local function FinalGrid(mv)
    if mv.bust or not mv.secured then return mv.grid, nil end
    for _, q in ipairs(mv.queue or {}) do
        if q.kind == "dyn" and q.grid then return q.grid, ArcadiaNexus.GWS_Logic.Evaluate(q.grid).lines end
    end
    return mv.secured.grid, mv.secured.lines
end

function R:_ApplyStatic(view)
    local L = Loc()
    local ph = view.phase
    local active = ActiveBonus(view)
    -- Maschinenbild: nach dem Rundenende bleibt das letzte Ergebnis (Raster, Linien, Schäden, Ausfall) bis zum
    -- nächsten Hebel stehen; ist die Partie schon geschlossen, aus der Ansicht der letzten Runde.
    local mv = (view.round == nil and self._machineView) or view
    local done = mv.round ~= nil and (mv.phase == "ROUND_DONE" or mv.phase == "ROUND_READY"
        or mv.phase == "PARTIE_DONE")
    -- Raster: Bonusraster (Dynamit, Freidrehung) vor gesichertem vor aktuellem
    local grid, lines = mv.grid, mv.lines
    if done then
        grid, lines = FinalGrid(mv)
    elseif active and active.kind == "dyn" and active.grid then
        grid = active.grid
    elseif active and active.kind == "free" and active.i and active.i > 0 then
        grid = active.grids[active.i]
        lines = ArcadiaNexus.GWS_Logic.Evaluate(grid).lines
    elseif view.secured and (ph == "SECURED" or ph == "BONUS_VAULT" or ph == "BONUS_FREE") then
        grid, lines = view.secured.grid, view.secured.lines
    end
    local hidden = ph == "SPINNING" or ph == "STRIKING"
    local bust = ph == "BUST" or (done and mv.bust == true)
    local inRound = mv.round ~= nil and mv.phase ~= "PARTIE_DONE" or done
    if not inRound or hidden or bust then lines = nil end
    if not hidden then self._reels:SetGrid(grid or IDLE_GRID) end
    self:_ShowLines(lines)
    for pos = 1, 9 do self._cells[pos].x:SetShown(bust); self._cells[pos].x:SetAlpha(1) end
    for _, fs in ipairs(self._lineText) do fs:Hide() end

    -- Druck: erfolgreiche Schläge k (Lampen, Zeiger, Schadensbilder); Ausfall zeigt die volle Stufe
    local k = inRound and (mv.k or 0) or 0
    for i, lamp in ipairs(self._stageLamps) do
        Lamp(lamp, i <= k, CFG.stage_lamp_colors[i])
        lamp:SetAlpha(1)
    end
    self:_ShowFactors(bust and 0 or k, ph == "PREVIEW" and k < D().MAX_STRIKES)
    self:_Tremble((bust or done) and 0 or k)
    self._needle:SetRotation(self:_NeedleAngle(bust and 3 or k))
    for i, t in ipairs(self._damage) do
        t:SetShown(i <= k or bust)
        t:SetAlpha(1)
    end
    self._bustGlass:SetShown(bust)
    self._bustGlass:SetAlpha(1)
    Cell(self._strikeBtn._art, 1, 3, CFG.glove_crop[1], CFG.glove_crop[2])
    Cell(self._leverBtn._art, 1, 4)
    self._vault:SetAlpha(1)

    -- Anzeige: Vorschau gedimmt, Gewinn der Runde, sonst Anleitung zur Phase
    if ph == "PREVIEW" and view.preview then
        self._shownWon = nil
        if view.preview.blank then
            self:_SetDisplay(L.display_blank, true, true)
        else
            self:_SetDisplay(string.format(L.display_possible, Fmt(view.preview.payout)), true)
        end
    elseif view.secured and (ph == "SECURED" or ph == "BONUS_VAULT" or ph == "BONUS_FREE"
        or ph == "BONUS_DYNAMITE") then
        self:_ShowWon(view.roundPayout or view.secured.payout)
    elseif done and (mv.roundPayout or 0) > 0 then
        self:_ShowWon(mv.roundPayout)
    elseif bust then
        self._shownWon = nil
        self:_SetDisplay(L.phase_BUST, false, true)
    else
        self._shownWon = nil
        self:_SetDisplay(ph == "BANKRUPT" and L.phase_BROKE or L["phase_" .. ph], false, true)
    end

    -- Zweite Zeile: Bonus vor Anleitung; allein stehende Anleitungen brauchen keine
    local sub
    if ph == "BONUS_DYNAMITE" and active then sub = string.format(L.banner_dyn, Fmt(active.payout))
    elseif ph == "BONUS_VAULT" and active then
        sub = active.done and (L.bonus_vault .. ": +" .. Fmt(active.payout)) or L.banner_vault
    elseif ph == "BONUS_FREE" and active then sub = string.format(L.banner_free, active.i or 0, D().FREE_SPINS)
    elseif ph == "PREVIEW" and view.preview and #view.preview.bonuses > 0 then
        sub = BonusNext(view.preview.bonuses)
    elseif ph == "PREVIEW" and view.preview and not view.preview.blank then
        sub = L.phase_PREVIEW
    elseif ph == "SECURED" and view.queue and #view.queue > 0 then
        local kinds = {}
        for _, q in ipairs(view.queue) do kinds[#kinds + 1] = q.kind end
        sub = BonusNext(kinds)
    elseif (ph == "ROUND_READY" or ph == "READY" or ph == "BANKRUPT") and (bust or self._shownWon) then
        sub = ph == "BANKRUPT" and L.phase_BROKE or L["phase_" .. ph]
    end
    self:_SetSub(sub)

    -- Kopfzeile
    local h = self._hud
    h[1]:SetText(L.hud_capital .. " " .. Fmt(view.capital))
    h[2]:SetText(view.bet and (L.hud_bet .. " " .. Fmt(view.bet)) or "")
    h[3]:SetText(view.round and (L.hud_round .. " " .. view.round .. "/" .. view.rounds)
        or (L.hud_peak .. " " .. Fmt(view.peakCapital)))
    h[4]:SetText(view.net and (L.hud_net .. " " .. (view.net > 0 and "+" or "") .. Fmt(view.net)) or "")
    self._devText:SetText(view.devTouched and L.hud_dev or "")

    self:_ApplyControls(view, active)

    local vault = ph == "BONUS_VAULT" and active
    self._vault:SetShown(vault and true or false)
    for d, b in ipairs(self._doors) do
        b:SetShown(vault and true or false)
        if vault then
            local val = active.values and active.values[d]
            local picked = false
            for _, x in ipairs(active.picks or {}) do if x == d then picked = true end end
            Cell(b._art, val and 2 or 1, 2)
            b._value:SetText(val and R.FactorText(val * 2) or "")
            b._value:SetAlpha(picked and 1 or 0.6)
            SetEnabled(b, not active.done and not picked)
        end
    end
    self:_UpdateDoorCursor()
end

--- Bedienung je Phase. locked = Darstellung läuft noch (Schlagen/Sichern erst nach der vollen Anzeige).
function R:_ApplyControls(view, active, locked)
    local L, ph = Loc(), view.phase
    local idle = view.round == nil
    local decide = ph == "PREVIEW" and not locked
    for i, b in ipairs(self._betBtns) do
        local bet = D().BETS[i]
        local can = idle and bet <= view.capital
        b:SetShown(idle)
        SetEnabled(b, can)
        b._sel:SetShown(bet == view.bet)
        for _, t in ipairs(b._chips) do t:SetDesaturated(not can) end
    end
    self._betShown:SetShown(not idle)
    for bet, f in pairs(self._betShown._bets) do f:SetShown(bet == view.bet) end
    -- Hebel: nächste Runde, auch bei einer Niete in der Vorschau (E-GS12 präzisiert, Siles 2026-12-12)
    local blank = decide and view.preview ~= nil and view.preview.blank == true
    local leverOn = (idle and view.bet ~= nil) or ph == "ROUND_READY" or blank
    SetEnabled(self._leverBtn, leverOn)
    self._leverBtn._art:SetDesaturated(not leverOn and ph ~= "SPINNING")
    Label(self._leverLabel, leverOn)
    SetEnabled(self._strikeBtn, decide)
    self._strikeBtn._art:SetDesaturated(ph ~= "PREVIEW")
    Label(self._gloveLabel, ph == "PREVIEW")
    self._gloveGlow:SetShown(ph == "PREVIEW")
    self._gloveGlow:SetAlpha(1)
    local bust = ph == "BUST"
    local canNext = bust or ph == "SECURED" or ph == "BONUS_DYNAMITE" or ph == "BONUS_FREE"
        or (ph == "BONUS_VAULT" and active and active.done)
    SetEnabled(self._secureBtn, decide)
    self._secureBtn:SetShown(not canNext)
    self._nextBtn:SetShown(canNext and true or false)
    SetEnabled(self._nextBtn, (canNext and not locked) and true or false)
    self._nextBtn:SetText((ph == "BONUS_FREE" and active and not active.done) and L.btn_free or L.btn_next)
    self._abortBtn:SetShown(view.canAbort == true)
    self._resetBtn:SetShown(idle)
end

-- ============================================================
-- Darstellung je Ereignis (GDD §11)
-- ============================================================
function R:_Present(view, event, prev)
    local ph = view.phase
    if event == "pull" and ph == "SPINNING" then return self:_PresentPull(view) end
    if event == "strike" and (ph == "STRIKING" or ph == "BUST") then return self:_PresentStrike(view, prev) end
    if event == "reveal" and ph == "PREVIEW" then return self:_PresentPreview(view) end
    if ph == "SECURED" and (event == "reveal" or event == "secure") then return self:_PresentSecured(view, prev) end
    if event == "bonus" and ph == "BONUS_DYNAMITE" then return self:_PresentDynamite(view, prev) end
    if event == "bonus" and ph == "BONUS_VAULT" then
        self._host:Say("vault")
        self:_Cue("Bonus")
        self:_Tween("vault", CFG.vault_fade, function(p) R._vault:SetAlpha(p) end)
        return
    end
    if event == "vault" and ph == "BONUS_VAULT" then return self:_PresentVaultPick(view, prev) end
    if event == "bonus" and ph == "BONUS_FREE" then
        self._host:Say("free")
        self:_Cue("Clock")
        self:_AutoFree(view)
        return
    end
    if event == "free" and ph == "BONUS_FREE" then return self:_PresentFreeSpin(view, prev) end
end

--- Darstellung zu einem Befehl, der die Runde abgeschlossen hat (rv = Ansicht der Runde, Phase ROUND_DONE).
function R:_PresentRound(rv, event, prev)
    if event == "strike" and rv.bust then return self:_PresentStrike(rv, prev) end
    if (event == "reveal" or event == "secure" or event == "strike") and rv.secured then
        -- Niete gesichert (auch über den Hebel): nichts zu zeigen
        if rv.secured.payout == 0 and event == "secure" then return end
        return self:_PresentSecured(rv, prev)
    end
end

--- Hebel: Bilder des Hebel-Atlas nacheinander.
function R:_LeverAnim()
    local frames, ft = CFG.lever_frames, CFG.lever_frame_time
    self:_Tween("lever", #frames * ft, function(p)
        local i = math.min(#frames, 1 + floor(p * #frames))
        Cell(R._leverBtn._art, p >= 1 and 1 or frames[i], 4)
    end)
end

--- Walzenlauf auf `grid`; onDone nach dem letzten Stopp. quiet = Sekunden bis zum Klang der Walzen.
function R:_SpinReels(grid, base, onDone, quiet)
    local o = Opts(base)
    self:_StopReelSound()
    if quiet then
        self:_At(quiet, function() if R._reels:IsActive() then R._reelSound = R:_Cue("ReelLoop") end end)
    else
        self._reelSound = self:_Cue("ReelLoop")
    end
    o.onStop = function(col)
        R:_Cue("ReelStop")
        if col == 3 then R:_StopReelSound() end
    end
    o.onDone = function()
        R:_StopReelSound()
        onDone()
    end
    self._reels:Spin(grid, o)
    self:_Kick()
end

function R:_PresentPull(view)
    local seq = view.seq
    self:_LeverAnim()
    self._host:Say("pull")
    self._host:Mood(nil)
    self:_SpinReels(view.grid, CFG.spin, function() R:_Reveal(seq) end, CFG.lever_sound)
end

--- Mitte des Walzenfensters und eines Feldes (Design-Punkte der Szene).
local function ReelsCenter()
    local r = CFG.reels
    return r[1] + r[3] / 2, r[2] + r[4] / 2
end

--- Explosion, Funken und Rauch des Totalausfalls um (cx, cy).
function R:_BustFx(cx, cy)
    self._fx:Explosion(cx, cy, CFG.boom_bust)
    self._fx:Sparks(cx, cy, 40)
    for i = 1, 3 do self._fx:Smoke(cx + (i - 2) * CFG.smoke_step, cy + CFG.smoke_step / 2, CFG.smoke_bust) end
end

--- Münzen über dem Walzenfenster, seitlich um `spread` breiter.
function R:_Coins(n, spread)
    local r = CFG.reels
    self._fx:Coins(n, r[1] - spread, r[1] + r[3] + spread)
end

--- Boxhandschuh schlägt; Wirkung je Stufe (GDD §11) oder Ausfall, danach (bei Erfolg) kurzer Neulauf.
function R:_PresentStrike(view, prev)
    local seq, bust, k = view.seq, view.phase == "BUST" or view.bust == true, view.k or 0
    local pu, glove = CFG.punch, self._strikeBtn._art
    local function Frame(i) Cell(glove, i, 3, CFG.glove_crop[1], CFG.glove_crop[2]) end
    Frame(2)
    self:_At(pu.windup, function() Frame(3) end)
    self:_At(pu.back, function() Frame(1) end)
    local cx, cy = ReelsCenter()
    local gx, gy = CFG.gauge[1] + CFG.gauge[3] / 2, CFG.gauge[2] + CFG.gauge[4] / 2
    local lostJackpot = prev and (prev.jackpotLines or 0) > 0
    if bust then
        self._bustGlass:SetAlpha(0)
        for pos = 1, 9 do self._cells[pos].x:SetAlpha(0) end
        for i = 1, 3 do self._damage[i]:SetAlpha(i <= (prev and prev.k or 0) and 1 or 0) end
        local from = self:_NeedleAngle(prev and prev.k or 0)
        self._needle:SetRotation(from)
        self:_At(pu.hit, function()
            local c = CFG.bust_color
            R._fx:Flash(c[1], c[2], c[3], 0.55, 0.6)
            R._fx:Shake(10, 0.7)
            R:_BustFx(cx, cy)
            R._host:Say(lostJackpot and "jackpot_lost" or "bust")
            R._host:Mood("rage", "laugh")
            R:_Laugh()
        end)
        self:_Jolt(CFG.jolt_bust, pu.hit)
        self:_Tween("bust", 0.35, function(p)
            R._bustGlass:SetAlpha(p)
            for pos = 1, 9 do R._cells[pos].x:SetAlpha(p) end
            for i = 1, 3 do R._damage[i]:SetAlpha(math.max(R._damage[i]:GetAlpha(), p)) end
            R._needle:SetRotation(from + (R:_NeedleAngle(3) - from) * p)
        end, pu.hit)
        return
    end
    -- Erfolg: Schaden, Lampe und Zeiger erscheinen beim Treffer
    local dmg, lamp = self._damage[k], self._stageLamps[k]
    local from = self:_NeedleAngle(k - 1)
    self._needle:SetRotation(from)
    if dmg then dmg:SetAlpha(0) end
    if lamp then Lamp(lamp, false, CFG.stage_lamp_colors[k]) end
    self:_ShowFactors(k - 1, false)
    self:_Tremble(k - 1)
    self:_Jolt(CFG.jolt[k] or CFG.jolt[1], pu.hit)
    self:_At(pu.hit, function()
        R:_Tremble(k)
        if lamp then Lamp(lamp, true, CFG.stage_lamp_colors[k]) end
        R:_ShowFactors(k, false)
        R._fx:Sparks(gx, gy + 20, ({ 12, 20, 35 })[k] or 12)
        R._fx:Shake(({ 3, 5, 8 })[k] or 3, 0.4)
        if k >= 2 then R._fx:Smoke(gx, gy, CFG.smoke_gauge) end
        if k >= 3 then
            R._fx:Flash(1, 1, 1, 0.35, 0.35)
            R._fx:Smoke(cx - CFG.reels[3] / 2, cy - CFG.reels[4] / 2, CFG.smoke_bust)
            R._fx:Sparks(cx, CFG.reels[2], 30)
        end
        R._host:Say(lostJackpot and "jackpot_lost" or ("strike_ok_" .. k))
        R._host:Mood(lostJackpot and "rage" or "cheer")
    end)
    self:_Tween("needle", 0.25, function(p)
        R._needle:SetRotation(from + (R:_NeedleAngle(k) - from) * p)
        if dmg then dmg:SetAlpha(p) end
    end, pu.hit)
    local factor = self._factors[k]
    if factor and not S():Get("reducedMotion") then
        self:_Tween("factor", CFG.factor_pop_time, function(p)
            factor:SetScale(p > 0 and 1 + CFG.factor_pop * (1 - p) ^ 2 or 1)
        end, pu.hit)
    end
    if k >= 2 then
        -- Lampen flackern (Stufe 2) bzw. stark (Stufe 3)
        self:_Tween("flicker", 0.9, function(p)
            local a = p >= 1 and 1 or (math.random() < (k >= 3 and 0.5 or 0.3) and 0.25 or 1)
            for i = 1, k do R._stageLamps[i]:SetAlpha(a) end
        end, pu.hit)
    end
    self:_At(pu.back, function()
        R:_SpinReels(view.grid, CFG.respin, function() R:_Reveal(seq) end)
    end)
end

--- Strahl, Faktortext und Rahmen für Linie i; text = "×2,25" bzw. "+×1".
function R:_FlashLine(i, text, dur)
    local L3 = D().LINES[i]
    local a, c = self._cells[L3[1]], self._cells[L3[3]]
    self._fx:Beam(a.cx, a.cy, c.cx, c.cy, CFG.win_color, dur or 0.6)
    local fs = self._lineText[i]
    fs:ClearAllPoints()
    fs:SetPoint("CENTER", self._layers.fx, "TOPLEFT", c.cx + CFG.line_text[1], -(c.cy - CFG.line_text[2]))
    fs:SetText(text)
    fs:Show()
    self:_Tween("linetext" .. i, 1.2, function(p)
        fs:SetAlpha(p < 0.7 and 1 or (1 - p) / 0.3)
        if p >= 1 then fs:Hide() end
    end)
end

local function Factor(q)
    local s = string.format("%g", q / 4)
    if GetLocale and GetLocale() == "deDE" then s = s:gsub("%.", ",") end
    return "×" .. s
end
R.FactorText = Factor    -- auch für die Symboltabelle im SettingsPanel

--- Linien nacheinander zeigen. lines[i] in Vierteln; prefix für Dynamit-Differenzen ("+").
--- Rückgabe: Zeit bis zur letzten Linie.
function R:_LinesInOrder(lines, prefix, start, alpha)
    local order = {}
    for i, q in ipairs(lines or {}) do if q > 0 then order[#order + 1] = i end end
    local shown = {}
    self:_ShowLines(nil)
    for j, i in ipairs(order) do
        self:_At((start or 0.1) + (j - 1) * CFG.line_step, function()
            shown[i] = lines[i]
            R:_ShowLines(shown, alpha)
            R:_FlashLine(i, (prefix or "") .. Factor(lines[i]))
            if j == 1 then R:_Cue("Win") end
        end)
    end
    return (start or 0.1) + #order * CFG.line_step
end

function R:_PresentPreview(view)
    local seq, k = view.seq, view.k or 0
    local active = ActiveBonus(view)
    self:_ApplyControls(view, active, true)
    local t = self:_LinesInOrder(view.lines)
    self:_At(t, function()
        R:_ShowLines(view.lines)
        if R._view and R._view.seq == seq then R:_ApplyControls(view, active, false) end
    end)
    if k == 0 then
        local high = (view.jackpotLines or 0) > 0 or (view.preview and view.preview.payout >= 2 * view.bet)
        self._host:Say(high and "preview_high" or "preview_low")
    end
end

--- Münzregen und Anzeige hochzählen; Rückgabe: true bei großem Gewinn.
function R:_PayOut(from, to, amount, bet)
    local ratio = bet and bet > 0 and amount / bet or 0
    local big = ratio >= CFG.big_ratio
    if amount > 0 then
        local n = 0
        for _, tier in ipairs(CFG.coin_tiers) do
            if ratio < tier[1] then n = tier[2]; break end
        end
        self:_Coins(n, CFG.coin_spread)
        self:_Cue(big and "BigWin" or "Win")
    end
    local dur = big and CFG.count_time_big or CFG.count_time
    self:_Tween("count", dur, function(p) R:_ShowWon(floor(from + (to - from) * p + 0.5)) end)
    return big
end

function R:_PresentSecured(view, prev)
    local s = view.secured
    if not s then return end
    local from = (prev and prev.phase ~= "PREVIEW" and self._prevWon) or 0
    local big = self:_PayOut(from, view.roundPayout or s.payout, s.payout, view.bet)
    if (s.jackpotLines or 0) > 0 then
        local cx, cy = ReelsCenter()
        self._fx:Rays(cx, cy, CFG.rays, CFG.jackpot_time)
        local c = CFG.jackpot_color
        self._fx:Flash(c[1], c[2], c[3], 0.5, 0.8)
        self:_Coins(60, CFG.coin_spread_jackpot)
        self:_Cue("Jackpot")
        self._host:Say("jackpot")
        self._host:Dance(true)
        self:_At(CFG.jackpot_time, function() R._host:Dance(false) end)
    elseif s.payout > 0 then
        self._host:Say(big and "secure_big" or "secure_small")
        self._host:Mood(big and "cheer" or "laugh")
    end
    if prev and prev.phase ~= "PREVIEW" then self:_LinesInOrder(s.lines, nil, 0.05) end
end

function R:_PresentDynamite(view, prev)
    local active = ActiveBonus(view)
    local old = view.secured and view.secured.grid
    if not (active and active.grid and old) then return end
    local cells = {}
    for pos = 1, 9 do if old[pos] == D().DYNAMITE then cells[#cells + 1] = pos end end
    self._reels:SetGrid(old)
    self._host:Say("dyn")
    self:_Cue("Bonus")
    local oldLines, diffs = view.secured.lines, active.diffs or {}
    -- erst alte Linien gedimmt
    local dim = {}
    for i in ipairs(oldLines) do dim[i] = 0.4 end
    self:_ShowLines(oldLines, dim)
    self:_ApplyControls(view, active, true)
    for j, pos in ipairs(cells) do
        local c = self._cells[pos]
        self:_At(0.15 + (j - 1) * 0.25, function()
            R._fx:Explosion(c.cx, c.cy, CFG.boom_cell)
            R._fx:Shake(4, 0.3)
            R:_Cue("Explosion")
        end)
        self:_At(0.4 + (j - 1) * 0.25, function() R._reels:SetCell(pos, active.grid[pos]) end)
    end
    local t = 0.5 + #cells * 0.25
    self:_At(t, function()
        local lines, alpha = {}, {}
        local new = ArcadiaNexus.GWS_Logic.Evaluate(active.grid).lines
        for i, q in ipairs(new) do
            lines[i] = q
            alpha[i] = (diffs[i] or 0) > 0 and 1 or 0.4
        end
        R:_ShowLines(lines, alpha)
        local n = 0
        for i, d in ipairs(diffs) do
            if d > 0 then
                R:_At(n * CFG.line_step, function() R:_FlashLine(i, "+" .. Factor(d)) end)
                n = n + 1
            end
        end
        local from = R._prevWon or 0
        R:_PayOut(from, view.roundPayout or from, active.payout or 0, view.bet)
        if (active.jackpotLines or 0) > 0 then
            R._host:Say("jackpot")
            R._host:Dance(true)
            local cx, cy = ReelsCenter()
            R._fx:Rays(cx, cy, CFG.rays, CFG.jackpot_time)
            R:_Cue("Jackpot")
            R:_At(CFG.jackpot_time, function() R._host:Dance(false) end)
        end
        R:_ApplyControls(view, active, false)
    end)
    -- Anzeige erst mit dem Ergebnis hochzählen
    self:_ShowWon(self._prevWon or 0)
end

local function DoorCenter(d)
    local at, dw = CFG.vault_doors[d], CFG.vault_door
    return at[1] + dw[1] / 2, at[2] + dw[2] / 2
end

function R:_PresentVaultPick(view, prev)
    local active = ActiveBonus(view)
    if not active or not active.picks or #active.picks == 0 then return end
    local d = active.picks[#active.picks]
    local door = self._doors[d]
    Cell(door._art, 1, 2)
    door._value:SetAlpha(0)
    self:_Cue("Vault")
    self:_At(0.15, function()
        Cell(door._art, 2, 2)
        local x, y = DoorCenter(d)
        R._fx:Sparks(x, y, 14)
    end)
    self:_Tween("door" .. d, 0.3, function(p) door._value:SetAlpha(p) end, 0.15)
    if active.done then
        -- übrige Türen zeigen („Rest zeigen“), gedimmt
        local n = 0
        for i, b in ipairs(self._doors) do
            local picked = false
            for _, x in ipairs(active.picks) do if x == i then picked = true end end
            if not picked then
                Cell(b._art, 1, 2)
                b._value:SetAlpha(0)
                local at = 0.6 + n * 0.2
                self:_At(at, function() Cell(b._art, 2, 2) end)
                self:_Tween("door" .. i, 0.3, function(p) b._value:SetAlpha(0.6 * p) end, at)
                n = n + 1
            end
        end
        local from = self._prevWon or 0
        self:_ShowWon(from)
        self:_At(0.6 + n * 0.2, function()
            R:_PayOut(from, view.roundPayout or from, active.payout or 0, view.bet)
        end)
    end
end

--- Automatische Freidrehung nach auto_free_delay (Einstellung autoFreeSpins); bleibt beim Überspringen stehen.
function R:_AutoFree(view)
    local active = ActiveBonus(view)
    if not active or active.done or not S():Get("autoFreeSpins") then return end
    local seq = view.seq
    self:_At(CFG.auto_free_delay, function()
        if R:_Live(seq) then Engine():Advance() end
    end, true)
end

function R:_PresentFreeSpin(view, prev)
    local active = ActiveBonus(view)
    if not active or not active.i or active.i < 1 then return end
    local grid, pay = active.grids[active.i], active.payouts and active.payouts[active.i] or 0
    local lines = ArcadiaNexus.GWS_Logic.Evaluate(grid).lines
    local from = self._prevWon or 0
    self:_ShowWon(from)
    self:_ShowLines(nil)
    self:_ApplyControls(view, active, true)
    self:_SpinReels(grid, CFG.free_spin, function()
        local t = R:_LinesInOrder(lines, nil, 0.05)
        R:_At(t, function()
            R:_ShowLines(lines)
            R:_PayOut(from, view.roundPayout or from, pay, view.bet)
            R:_ApplyControls(view, active, false)
            R:_AutoFree(view)
        end)
    end)
end


-- ============================================================
-- Tastatur und Gamepad (02 §8.2, GDD §10)
-- ============================================================
-- Enter bleibt beim Chat (Rückmeldung Siles 2026-12-12): Sichern nur mit S bzw. Y.
local PAD_KEYS = { SPACE = true, F = true, S = true, LEFT = true, RIGHT = true, BACKSPACE = true,
    ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true, ["5"] = true }

function R:IsPadKey(key) return PAD_KEYS[key] == true end

local function Usable(btn) return btn:IsShown() and btn:IsEnabled() end

--- Tresorwahl offen (Türen wählbar)?
function R:VaultOpen()
    local v = self._view
    if not v or v.phase ~= "BONUS_VAULT" then return false end
    local active = ActiveBonus(v)
    return active ~= nil and not active.done
end

--- Pleite (Kapital < kleinster Einsatz, keine Partie): Gamepad wechselt in die Fokus-Navigation, damit
--- „Konto zurücksetzen“ erreichbar ist (Rückmeldung Siles 2026-12-12).
function R:IsBankrupt()
    local v = self._view
    return v ~= nil and v.phase == "BANKRUPT" and self._play:IsShown() and Usable(self._resetBtn)
end

--- Erste wählbare Tür (Fokusziel und Cursor-Ersatz).
function R:FirstDoor()
    for d, b in ipairs(self._doors) do if Usable(b) then return d, b end end
end

--- Cursor auf eine wählbare Tür ziehen; sichtbar nur nach Tastaturbedienung.
function R:_UpdateDoorCursor()
    local open = self:VaultOpen()
    if open and not (self._doorCursor and self._doors[self._doorCursor] and Usable(self._doors[self._doorCursor])) then
        self._doorCursor = self:FirstDoor()
    end
    for d, b in ipairs(self._doors) do
        b._cursor:SetShown(open and self._keysUsed == true and d == self._doorCursor)
    end
end

function R:_MoveDoorCursor(dir)
    local n, d = #self._doors, self._doorCursor or 1
    for _ = 1, n do
        d = (d - 1 + dir) % n + 1
        if Usable(self._doors[d]) then self._doorCursor = d; break end
    end
end

--- Einsatz per Pfeiltaste: nächste wählbare Stufe (nur ohne Partie).
function R:_StepBet(dir)
    if self:SkipToResult() then return end
    local v, bets = self._view, D().BETS
    local cur = 1
    for i, b in ipairs(bets) do if b == v.bet then cur = i end end
    local i = cur
    for _ = 1, #bets do
        i = i + dir
        if i < 1 or i > #bets then return end
        if Usable(self._betBtns[i]) then return Engine():SetBet(bets[i]) end
    end
end

--- Eine Taste (Tastatur oder Gamepad über input.send). Rückgabe: true = vom Spiel verbraucht.
--- Jede Aktion geht nur über einen gerade freien Knopf (dieselbe Sperre wie mit der Maus).
--- SPACE/A: Überspringen, sonst Tresortür am Cursor, „Weiter“/Freidrehung oder Hebel – nie Schlag, nie Sichern (E-GS12).
function R:PadInput(key, down)
    if not self:IsPadKey(key) then return false end
    local E = Engine()
    if E.state ~= "PLAYING" or not E.slot or not self._view or not self._play:IsShown() then return false end
    if not down then return true end
    local v = self._view
    local vault = self:VaultOpen()
    if key == "SPACE" then
        if self:Skip() then return true end
        if vault then
            self._keysUsed = true
            local b = self._doors[self._doorCursor or 0]
            if b and Usable(b) then E:PickVault(self._doorCursor) end
        elseif Usable(self._nextBtn) then
            E:Advance()
        elseif Usable(self._leverBtn) then
            E:Pull()
        end
    elseif key == "F" then
        if Usable(self._strikeBtn) then E:Strike() end
    elseif key == "S" then
        if Usable(self._secureBtn) then E:Secure() end
    elseif key == "LEFT" or key == "RIGHT" then
        local dir = key == "LEFT" and -1 or 1
        if vault then
            self._keysUsed = true
            self:_MoveDoorCursor(dir)
            self:_UpdateDoorCursor()
        elseif v.round == nil then
            self:_StepBet(dir)
        end
    elseif key == "BACKSPACE" then
        if Usable(self._abortBtn) then self:ConfirmAbort() end
    else
        local d = tonumber(key)
        if vault and d and self._doors[d] and Usable(self._doors[d]) then
            self._keysUsed = true
            self._doorCursor = d
            E:PickVault(d)
        end
    end
    return true
end

-- ============================================================
-- Dev-Schnittstelle (02 §10): Vorschau und Effekte für den Layout-Editor im Dev-Addon. Nur im Leerlauf mit offenem
-- Editor (E._layoutEditing); ruft die Engine nie, ändert keinen Spielstand.
-- ============================================================
local PREVIEW_PHASES = { READY = true, BANKRUPT = true, PREVIEW = true, BUST = true, SECURED = true, ROUND_READY = true,
    BONUS_DYNAMITE = true, BONUS_VAULT = true, BONUS_FREE = true }

function R:CanPreview()
    local E = Engine()
    return self._play ~= nil and E.state == "IDLE" and E._layoutEditing == true and not E.slot
end

--- Testansicht (Format von GWS_Logic.View) statisch zeigen. Nur ruhende Phasen, keine laufenden Walzen.
function R:ShowPreview(view)
    if not self:CanPreview() or type(view) ~= "table" or not PREVIEW_PHASES[view.phase] then return false end
    self._preview = true
    self:_StopAnim()
    self._slotMenu:Hide()
    self._logoHost:Hide()
    self._play:Show()
    self._head:Show()
    self._host:Show()
    self._view, self._machineView = nil, nil
    self:RenderView(view, nil)
    return true
end

--- Vorschau beenden: zurück in den Leerlauf (Logo).
function R:EndPreview()
    if not self._preview then return false end
    self._preview = nil
    self:EnterIdleState()
    return true
end

--- Orte der Effekte (Design-Punkte der Szene) für die Kreuze im Editor.
function R:DevEmitters()
    local r, g, out = CFG.reels, CFG.gauge, {}
    local cx, cy = ReelsCenter()
    out[1] = { id = "reels", x = cx, y = cy }
    out[2] = { id = "gauge", x = g[1] + g[3] / 2, y = g[2] + g[4] / 2 }
    out[3] = { id = "coins_l", x = r[1] - CFG.coin_spread, y = r[2] }
    out[4] = { id = "coins_r", x = r[1] + r[3] + CFG.coin_spread, y = r[2] }
    for i = 1, D().VAULT_DOORS do
        local x, y = DoorCenter(i)
        out[#out + 1] = { id = "door" .. i, x = x, y = y }
    end
    return out
end

--- Effekt an seinem Ort abspielen: "coins", "jackpot", "strike", "bust", "door". Nur in der Vorschau.
function R:DevFx(kind)
    if not self._preview or not self:CanPreview() then return false end
    local cx, cy = ReelsCenter()
    local g = CFG.gauge
    if kind == "coins" then
        self:_Coins(40, CFG.coin_spread)
    elseif kind == "jackpot" then
        local c = CFG.jackpot_color
        self._fx:Rays(cx, cy, CFG.rays, CFG.jackpot_time)
        self._fx:Flash(c[1], c[2], c[3], 0.5, 0.8)
        self:_Coins(60, CFG.coin_spread_jackpot)
    elseif kind == "strike" then
        local gx, gy = g[1] + g[3] / 2, g[2] + g[4] / 2
        self._fx:Sparks(gx, gy + 20, 35)
        self._fx:Smoke(gx, gy, CFG.smoke_gauge)
        self._fx:Shake(8, 0.4)
    elseif kind == "bust" then
        local c = CFG.bust_color
        self._fx:Flash(c[1], c[2], c[3], 0.55, 0.6)
        self._fx:Shake(10, 0.7)
        self:_BustFx(cx, cy)
    elseif kind == "door" then
        for _, e in ipairs(self:DevEmitters()) do
            if e.id:find("^door") then self._fx:Sparks(e.x, e.y, 14) end
        end
    else
        return false
    end
    self:_Kick()
    return true
end

-- ============================================================
-- Rückfragen und Ergebnis
-- ============================================================
function R:_Confirm(title, body, onYes)
    local UI, L = ArcadiaNexus.UI, Loc()
    UI.ShowChoicePopup({
        parent = self._dialogHost, title = title, body = body,
        buttons = {
            { label = title, onClick = function() UI.HideChoicePopup(R._dialogHost); onYes() end },
            { label = L.btn_cancel, onClick = function() UI.HideChoicePopup(R._dialogHost) end },
        },
    })
end

function R:ConfirmAbort()
    local L = Loc()
    self:_Confirm(L.abort_title, L.abort_body, function() Engine():Abort() end)
end

function R:ConfirmReset()
    local L = Loc()
    self:_Confirm(L.reset_title, L.reset_body, function() Engine():ResetSlot() end)
end

function R:OnPartieDone(view, data)
    local UI, L = ArcadiaNexus.UI, Loc()
    if self:IsAnimating() then
        self._pendingResult = { view, data }
        return
    end
    if not data or data.dev then
        UI.ShowArcadeResult(self._dialogHost, { title = L.phase_PARTIE_DONE, subtitle = L.result_dev,
            hideHighscore = true, buttons = self:_ResultButtons() })
        return
    end
    Engine().own:Follow(data.result, 0.35)
    local st = data.stats
    local title = (st.brokeEarly == 1 and L.result_broke)
        or (data.result == "WIN" and L.result_win) or (data.result == "LOSS" and L.result_loss) or L.result_draw
    local entry = ArcadiaNexus.ScoreManager:GetScores(GAME_ID, data.difficulty)
    UI.ShowArcadeResult(self._dialogHost, {
        title = title, subtitle = string.format(L.result_sub, Fmt(data.bet), data.round),
        gameId = GAME_ID, difficulty = data.difficulty, result = data.result, score = data.score,
        highscore = entry and entry.highscores and entry.highscores[1] or 0, newHighscore = data.newHighscore,
        xp = data.awardedXP or 0, gold = data.awardedGold or 0,
        lines = {
            string.format(L.result_net, (st.net > 0 and "+" or "") .. Fmt(st.net)),
            string.format(L.result_capital, Fmt(data.finalCapital)),
            string.format(L.result_best, Fmt(st.bestPayout)),
            string.format(L.result_strikes, st.strikeOk, st.busts),
        },
        buttons = R:_ResultButtons(),
    })
end

--- Knöpfe am Partieende (GDD §8): neue Partie im selben Konto, Slot-Menü, Beenden.
function R:_ResultButtons()
    local UI, L = ArcadiaNexus.UI, Loc()
    return {
        { label = L.btn_new_partie, onClick = function() UI.HideResultDialog(R._dialogHost) end },
        { label = L.btn_slots, onClick = function()
            if Engine():SaveAndPause() then R:ShowSlotMenu() end
        end },
        { label = L.btn_exit, onClick = function() Engine():SaveAndPause() end },
    }
end

function R:OnResultFailed()
    local L = Loc()
    ArcadiaNexus.UI.ShowArcadeResult(self._dialogHost, {
        title = L.result_pending, subtitle = L.result_retry, hideHighscore = true,
        buttons = {
            { label = L.btn_retry_result, onClick = function() Engine():RetryResult() end },
            { label = L.btn_pause, onClick = function() Engine():SaveAndPause() end },
        },
    })
end

ArcadiaNexus.RegisterGame({
    save      = { slots = 3 },
    -- 02 §8.2: sechs Aktionen mit Pad-Taste, Tresortüren 1–5 nur Tastatur; Tresor im Gamepad über die Fokus-Navigation.
    input = {
        actions = {
            { id = "LEVER",    key = "SPACE",     pad = "PAD1",      labelKey = "pad_action_lever" },
            { id = "STRIKE",   key = "F",         pad = "PAD3",      labelKey = "pad_action_punch" },
            { id = "SECURE",   key = "S",         pad = "PAD4",      labelKey = "pad_action_secure" },
            { id = "BET_PREV", key = "LEFT",      pad = "PADDLEFT",  labelKey = "pad_action_bet_prev" },
            { id = "BET_NEXT", key = "RIGHT",     pad = "PADDRIGHT", labelKey = "pad_action_bet_next" },
            { id = "BACK",     key = "BACKSPACE", pad = "PAD2",      labelKey = "pad_action_abort" },
            { id = "VAULT_1",  key = "1", labelKey = "pad_action_vault_1" },
            { id = "VAULT_2",  key = "2", labelKey = "pad_action_vault_2" },
            { id = "VAULT_3",  key = "3", labelKey = "pad_action_vault_3" },
            { id = "VAULT_4",  key = "4", labelKey = "pad_action_vault_4" },
            { id = "VAULT_5",  key = "5", labelKey = "pad_action_vault_5" },
        },
        -- Wie die Tastatur: bei Eingabefokus (Chat, Suchfeld) keine Spielaktion.
        send = function(key, down)
            if down and GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
            ArcadiaNexus.GWS_Renderer:PadInput(key, down)
        end,
        focus = {
            when      = function()
                local r = ArcadiaNexus.GWS_Renderer
                return r:VaultOpen() or r:IsBankrupt()
            end,
            root      = function()
                local r = ArcadiaNexus.GWS_Renderer
                return r:VaultOpen() and r._vault or nil
            end,
            preferred = function()
                local r = ArcadiaNexus.GWS_Renderer
                if r:IsBankrupt() then return r._resetBtn end
                if not r:VaultOpen() then return nil end
                local _, b = r:FirstDoor()
                return b
            end,
            exclude   = function(f) return f == ArcadiaNexus.GWS_Renderer._skipBtn end,
        },
    },
    id        = GAME_ID,
    lifecycle = { leave = "SaveAndPause" },
    label     = "Gallywix - Fistful of Fortune",
    renderer  = "GWS_Renderer",
    engine    = "GWS_Engine",
    container = "_gwsContainer",
    category  = "KARTEN",
    logo      = CFG.media.logo,
    addedIn   = "1.3.0",
    xp        = 10,
})

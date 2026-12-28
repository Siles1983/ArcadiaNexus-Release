-- Solitaire – Renderer.lua
-- Winterhütte der Tuskarr: Tisch, Karten, Ziehen und Ablegen, Schilder und Knöpfe. Keine Spielregeln. Konzept: docs/GDD/Solitaire/01_GDD.md
-- Jede der 52 Karten hat genau einen Frame. Refresh rechnet aus, wo jede Karte liegen soll, und bewegt nur den Unterschied;
-- gespielt und gebucht ist dann schon. Bild, Gleiten und Umdrehen kommen aus UI/Core/PlayingCards.lua.

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.SOL_Renderer = {}
local R = ArcadiaNexus.SOL_Renderer
local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\Solitaire\\assets\\"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

ArcadiaNexus.RegisterGame({ save = { slots = 3 },
    id        = "SOLITAIRE",
    label     = "Solitaire",
    category  = "KARTEN",
    renderer  = "SOL_Renderer",
    engine    = "SOL_Engine",
    container = "_solContainer",
    logo      = ASSETS .. "logo\\logo_solitaire",
    xp        = 10,
    -- Gamepad-Fokus (Roadmap 1.5, 6.6.5): Kreuz auf einer Karte wählt sie (wie Klick), Kreuz auf dem Ziel legt ab;
    -- zweimal schnell = automatisch auf die Ablage (Doppelklick). Verdeckte Karten und die Plätze unter belegten Spalten
    -- sind keine Ziele. Kreis hebt die Auswahl auf (wie Escape).
    input = {
        focus = {
            exclude = function(f)
                if f._card and not f._card.faceUp then return true end
                local gs = ArcadiaNexus.SOL_Engine.gameState
                return f._column ~= nil and gs ~= nil and #gs.tableau[f._column] > 0
            end,
            back = function()
                if ArcadiaNexus.SOL_Engine.gameState then R:ClearSelection() end
            end,
        },
    },
})

-- Maße in Spiel-px, Lagen ab der Ecke oben links der Öffnung (560 × 436), y nach unten (01_GDD §4, bau_vorlagen.py).
local CFG = {
    field_x = 20, field_y = 36, field_w = 560, field_h = 436,
    frame_w = 620, frame_h = 514, head_y = -14,
    card_w = 56, card_h = 80,
    stock = { x = 4, y = 8 }, waste = { x = 64, y = 8, step = 20 }, found = { x = 184, y = 8, step = 60 },
    column = { x = 4, y = 100, step = 60, h = 320, down = 8, up = 22, min = 16 },
    table_w = 424, row_split = 94,                           -- oberhalb liegen Stapel und Ablagen, darunter die Spalten
    icon = 36,
    tuskarr = { x = 437, y = 8, w = 117, h = 168 },
    score = { x = 435, y = 184, w = 120, h = 44 }, time = { x = 435, y = 236, w = 120, h = 44 }, pass = { x = 435, y = 288, w = 120, h = 44 },
    auto = { x = 435, y = 340, w = 120, h = 44 }, forfeit = { x = 435, y = 392, w = 120, h = 36 },
    logo = { w = 300, h = 300, x = 212, y = 218 },
    -- Bewegung in Sekunden (01_GDD §6).
    motion = { move = 0.18, draw = 0.2, draw_gap = 0.05, recycle = 0.22, back = 0.14, auto = 0.24, flip = 0.2,
        deal = 0.22, deal_gap = 0.02, smile = 1.5, snow = 0.9, result = 0.6 },
    breath = { size = 0.015, t = 4.6 },
    snow = 130,
    drag_from = 8, double = 0.35, drop_guard = 0.08,
    warn_pass = 3,                                           -- ab hier kostet das nächste Neumischen Punkte (nur 3 Karten)
}
R.CFG = CFG
local GOLD, CREAM, RED = { 1, 0.84, 0.35 }, { 0.94, 0.88, 0.75 }, { 1, 0.25, 0.2 }
local FOUND_KEYS, FOUND_ART = { "C", "D", "H", "S" }, { "club", "diamond", "heart", "spade" }
-- So viele oberste Karten eines Haufens sind sichtbar; darunter genügt es, ihre Lage zu kennen.
local SHOW = { stock = 2, found = 4, waste = 6 }
-- Ebenen über dem Feld: liegende Karten (bis 40), fliegende, gezogene.
local REST, FLY, DRAG = 4, 48, 100
local PRELOAD = { "sol_tuskarr_smile", "sol_tuskarr_clap", "sol_fx_snow" }

local resultGuard, moodGuard = ArcadiaNexus.TimerGuard.New(), ArcadiaNexus.TimerGuard.New()
R.cards = {}                                                 -- "herz:A" → Frame, höchstens 52
local lastClick, pending, drag, droppedAt = nil, nil, nil, 0

-- Gemeinsame Bausteine; sie laden nach den Spielen, darum erst beim Aufruf holen.
local function Cards() return ArcadiaNexus.UI.PlayingCards end
local function Engine() return ArcadiaNexus.SOL_Engine end
local function Logic() return ArcadiaNexus.SOL_Logic end
local function Settings() return ArcadiaNexus.SOL_Settings end
local function Locale() return ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("SOLITAIRE") or {} end
local function L(key) return Locale()[key] or key end

local function SetArt(tex, name) tex:SetTexture(ASSETS .. name, "CLAMP", "CLAMP", "TRILINEAR") end
local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    SetArt(tex, name)
    return tex
end
local function PlaceAt(region, parent, x, y, w, h)
    region:SetSize(w, h)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
end
local function Label(parent, size, color, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetFont(FONT, size, flags or "")
    fs:SetTextColor(color[1], color[2], color[3])
    fs:SetWordWrap(false)
    return fs
end
--- Heller Rand um eine Karte, eine Spalte oder ein Schild.
local function Edge(parent, color)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
    f:SetBackdropBorderColor(color[1], color[2], color[3], 1)
    f:EnableMouse(false)
    f:Hide()
    return f
end

--- Oberkante jeder Karte einer Spalte: so weit wie möglich aufgefächert, erst bei Platzmangel enger, nie unter 16 px.
function R.ColumnOffsets(down, up)
    local cfg, out = CFG.column, {}
    local step = cfg.up
    if up > 1 then step = math.max(cfg.min, math.min(cfg.up, (cfg.h - CFG.card_h - down * cfg.down) / (up - 1))) end
    for i = 1, down do out[i] = (i - 1) * cfg.down end
    for i = 1, up do out[down + i] = down * cfg.down + math.floor((i - 1) * step + 0.5) end
    return out
end

-- ── Aufbau ────────────────────────────────────────────────────
function R:Init()
    if self.frame then return end
    local UI = ArcadiaNexus.UI
    local gamesPanel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = UI.CreateGameViewport(gamesPanel, { outerName = "ArcadiaNexus_SOL_Container", designW = 600, designH = 498 })
    self.frame, self.canvas = viewport.outer, viewport.canvas
    ArcadiaNexus._solContainer = self.frame
    self.frame:Hide()
    self:_CreateHut()
    self:_CreateSlots()
    self:_CreateSide()
    self:_CreateControls()
    self.frame:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide("SOLITAIRE", Engine(), function(E)
            if E.gameState then E:SaveAndPause() end
        end)
        if R._uiState == "MENU" then R:SetState("IDLE") end
        lastClick = nil
        R:EndDrag()
    end)
    self.frame:SetScript("OnShow", function()
        if not Engine().gameState then R:SetState("IDLE") end
    end)
end

function R:_CreateHut()
    local c = self.canvas
    local field = CreateFrame("Frame", nil, c)
    PlaceAt(field, c, CFG.field_x, CFG.field_y, CFG.field_w, CFG.field_h)
    self.field, self.level = field, field:GetFrameLevel()
    for _, name in ipairs(PRELOAD) do PlaceAt(Art(field, "BACKGROUND", name, -8), field, 180, 180, 64, 64) end
    Art(field, "BACKGROUND", "sol_hut", 0):SetAllPoints(field)

    local cfg = CFG.tuskarr
    local tuskarr = CreateFrame("Frame", nil, field)
    PlaceAt(tuskarr, field, cfg.x, cfg.y, cfg.w, cfg.h)
    tuskarr:SetFrameLevel(self.level + 1)
    tuskarr.tex = Art(tuskarr, "ARTWORK", "sol_tuskarr_watch")
    tuskarr.tex:SetPoint("BOTTOM", tuskarr, "BOTTOM", 0, 0)
    tuskarr.tex:SetSize(cfg.w, cfg.h)
    self.tuskarr, self._mood = tuskarr, "watch"
    local time = 0
    ArcadiaNexus.GameLoop.Animate(tuskarr, function(dt)      -- er atmet: unten fest, oben ein wenig höher
        time = (time + dt) % CFG.breath.t
        tuskarr.tex:SetHeight(cfg.h * (1 + CFG.breath.size * (1 - math.cos(time / CFG.breath.t * 2 * math.pi)) / 2))
    end)
    self.logo = ArcadiaNexus.UI.CreateGameLogo(field, ASSETS .. "logo\\logo_solitaire", { w = CFG.logo.w, h = CFG.logo.h,
        x = CFG.logo.x - CFG.field_w / 2, y = CFG.field_h / 2 - CFG.logo.y })

    local bf = CreateFrame("Frame", nil, c)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", c, "CENTER", 0, 0)
    bf:SetFrameLevel(self.level + 30)
    Art(bf, "ARTWORK", "sol_frame"):SetAllPoints(bf)
    self.head = Label(bf, 15, GOLD)
    self.head:SetPoint("CENTER", c, "TOP", 0, CFG.head_y)

    local fx = CreateFrame("Frame", nil, field)              -- Schneeglitzern über den Ablagen
    fx:SetAllPoints(field)
    fx:SetFrameLevel(self.level + DRAG + 30)
    self.fx, self.snow = fx, {}
    for i = 1, 4 do
        local tex = Art(fx, "ARTWORK", "sol_fx_snow", i)
        tex:SetBlendMode("ADD")
        tex:Hide()
        self.snow[i] = tex
    end
end

--- Alles auf dem Tisch, was keine Karte ist: Kartenplätze, Farbzeichen, Pfeil, Ränder und Lichtscheine.
function R:_CreateSlots()
    local under = CreateFrame("Frame", nil, self.field)
    under:SetAllPoints(self.field)
    under:SetFrameLevel(self.level + 1)
    self.under = under

    local function Slot(x, y)
        local b = CreateFrame("Button", nil, under)
        PlaceAt(b, self.field, x, y, CFG.card_w, CFG.card_h)
        b:SetFrameLevel(self.level + 2)
        Art(b, "BACKGROUND", "sol_slot"):SetAllPoints(b)
        b.x, b.y = x, y
        return b
    end
    local function Icon(b, name)
        local tex = Art(b, "ARTWORK", name)
        tex:SetSize(CFG.icon, CFG.icon)
        tex:SetPoint("CENTER", b, "CENTER", 0, 0)
        return tex
    end
    local function Pointer(b, zone, index)
        b:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" and zone == "foundation" then R:_StartPointer(zone, index) end end)
        b:SetScript("OnMouseUp", function(_, btn) if btn == "LeftButton" then R:_EndPointer(zone, index) end end)
    end

    self.stockSlot = Slot(CFG.stock.x, CFG.stock.y)
    self.stockSlot.icon = Icon(self.stockSlot, "sol_recycle")
    self.stockSlot:RegisterForClicks("LeftButtonUp")
    self.stockSlot:SetScript("OnClick", function() Engine():OnStockClick() end)
    self.foundSlots, self.columnSlots, self.marks = {}, {}, {}
    for i = 1, 4 do
        local b = Slot(CFG.found.x + (i - 1) * CFG.found.step, CFG.found.y)
        b.icon = Icon(b, "sol_suit_" .. FOUND_ART[i])
        Pointer(b, "foundation", i)
        self.foundSlots[i] = b
    end
    for i = 1, 7 do
        local b = Slot(CFG.column.x + (i - 1) * CFG.column.step, CFG.column.y)
        b._column = i
        b:SetHitRectInsets(0, 0, 0, CFG.card_h - CFG.column.h)   -- die ganze Spalte zählt als Ziel
        Pointer(b, "tableau", i)
        self.columnSlots[i] = b
    end
    for i = 1, 11 do                                         -- mögliche Ziele: vier Ablagen, sieben Spalten
        local edge = Edge(self.field, { 1, 0.95, 0.72 })
        edge.glow = CreateFrame("Frame", nil, self.field)
        edge.glow:EnableMouse(false)
        local tex = Art(edge.glow, "ARTWORK", "sol_fx_glow")
        tex:SetAllPoints(edge.glow)
        tex:SetVertexColor(1, 0.72, 0.3)
        tex:SetBlendMode("ADD")
        edge.glow:Hide()
        self.marks[i] = edge
    end
    self.selectEdge, self.hoverEdge = Edge(self.field, { 1, 0.82, 0 }), Edge(self.field, { 1, 0.92, 0.65 })
    self.dragShadow = CreateFrame("Frame", nil, self.field)
    self.dragShadow:SetFrameLevel(self.level + DRAG - 1)
    local shade = Art(self.dragShadow, "ARTWORK", "sol_fx_glow")
    shade:SetAllPoints(self.dragShadow)
    shade:SetVertexColor(0, 0, 0, 0.6)
    self.dragShadow:Hide()

    -- Nur beim Austeilen: fängt den Klick ab, der die Bewegung beendet. Kein Knopf, damit das Gamepad ihn nicht ansteuert.
    local skip = CreateFrame("Frame", nil, self.field)
    skip:SetAllPoints(self.field)
    skip:SetFrameLevel(self.level + DRAG + 20)
    skip:EnableMouse(true)
    skip:SetScript("OnMouseDown", function() R:_FinishMotion() end)
    skip:Hide()
    self.skip = skip
    self.watch = CreateFrame("Frame", nil, self.frame)       -- trägt nur die Schleife, die der Maus beim Ziehen folgt
end

function R:_CreateSide()
    local UI, hud = ArcadiaNexus.UI, CreateFrame("Frame", nil, self.field)
    hud:SetAllPoints(self.field)
    hud:SetFrameLevel(self.level + 2)
    self.hud = hud
    for key, title in pairs({ score = "lbl_score", time = "lbl_time", pass = "lbl_pass" }) do
        local f, cfg = CreateFrame("Frame", nil, hud), CFG[key]
        PlaceAt(f, self.field, cfg.x, cfg.y, cfg.w, cfg.h)
        Art(f, "BACKGROUND", "sol_plaque"):SetAllPoints(f)
        f.title, f.value = Label(f, 11, CREAM), Label(f, 14, GOLD)
        f.title:SetPoint("CENTER", f, "CENTER", 0, 8)
        f.value:SetPoint("CENTER", f, "CENTER", 0, -7)
        f.title:SetText(L(title))
        self[key .. "Sign"] = f
    end
    self.passEdge = Edge(self.passSign, RED)
    self.passEdge:SetPoint("TOPLEFT", self.passSign, "TOPLEFT", -2, 2)
    self.passEdge:SetPoint("BOTTOMRIGHT", self.passSign, "BOTTOMRIGHT", 2, -2)

    local function Button(key, label, run)
        local cfg = CFG[key]
        local b = UI.CreateArcadiaButton(hud, L(label), cfg.w, cfg.h)
        PlaceAt(b, self.field, cfg.x, cfg.y, cfg.w, cfg.h)
        b:SetScript("OnClick", run)
        b:Hide()
        return b
    end
    self.autoBtn = Button("auto", "btn_auto_complete", function() Engine():OnAutoComplete() end)
    self.autoBtn.text:SetWidth(CFG.auto.w - 14)              -- zwei Zeilen
    self.autoBtn.text:SetWordWrap(true)
    self.forfeitBtn = Button("forfeit", "btn_forfeit", function() Engine():RequestForfeit() end)
end

function R:_CreateControls()
    local UI, S = ArcadiaNexus.UI, Settings()
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    local anchor = CreateFrame("Frame", nil, cf)
    anchor:SetSize(120, 32)
    anchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self.modeDD = UI.CreateSimpleDropdown(anchor, 0, 0, 120, "",
        { { key = "1card", label = L("mode_1card") }, { key = "3card", label = L("mode_3card") } },
        function() return S:Get("mode") end, function(key) S:Set("mode", key) end)

    local function Button(seg, label, run)
        local b = UI.CreateArcadiaButton(cf, L(label), 144, 32)
        b:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[seg], bar.y.button)
        b:SetScript("OnClick", run)
        return b
    end
    self.startBtn = Button(2, "btn_start", function() R:EnterSlotMenu() end)
    self.exitBtn = Button(2, "btn_exit", function()
        if R._uiState == "MENU" then R:SetState("IDLE") else Engine():SaveAndPause() end
    end)
    self.undoBtn = Button(3, "btn_undo", function() Engine():OnUndo() end)
    self.exitBtn:Hide()
    self.undoBtn:Hide()

    self.frame:EnableKeyboard(true)
    UI.SetKeyPropagation(self.frame, true)
    self.frame:SetScript("OnKeyDown", function(frame, key)
        local E, Hub = Engine(), ArcadiaNexus.UI
        Hub.SetKeyPropagation(frame, true)
        if not frame:IsShown() or not E:CanInteract() then return end
        if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
        if Hub.IsInputOverlayOpen and Hub.IsInputOverlayOpen() then return end
        if IsAltKeyDown and IsAltKeyDown() or IsShiftKeyDown and IsShiftKeyDown() then return end
        local used = false
        if key == "SPACE" then
            if not drag then used = E:OnStockClick() end
        elseif key == "Z" and IsControlKeyDown and IsControlKeyDown() then
            if not drag then used = E:OnUndo() end
        elseif key == "ESCAPE" and (E.gameState.selected or drag or pending) then
            R:ClearSelection()
            used = true
        end
        if used then Hub.SetKeyPropagation(frame, false) end
    end)
end

-- ── Karten auslegen ───────────────────────────────────────────
function R:_Card(card)
    local key = card.suit .. ":" .. card.rank
    local f = self.cards[key]
    if not f then
        f = Cards().Attach(CreateFrame("Frame", nil, self.field))
        f:SetScript("OnMouseDown", function(me, btn) if btn == "LeftButton" then R:_StartPointer(me._zone, me._index, me._row) end end)
        f:SetScript("OnMouseUp", function(me, btn) if btn == "LeftButton" then R:_EndPointer(me._zone, me._index, me._row) end end)
        f:SetScript("OnEnter", function(me)
            if drag or not Engine():CanInteract() then return end
            local edge = R.hoverEdge
            edge:SetFrameLevel(me:GetFrameLevel() + 1)
            edge:ClearAllPoints()
            edge:SetPoint("TOPLEFT", me, "TOPLEFT", -2, 2)
            edge:SetPoint("BOTTOMRIGHT", me, "BOTTOMRIGHT", 2, -2)
            edge:Show()
        end)
        f:SetScript("OnLeave", function() R.hoverEdge:Hide() end)
        self.cards[key] = f
    end
    return f
end

--- Wo jede Karte nach dem Stand `gs` liegt.
local function Layout(gs)
    local list = {}
    local function Add(card, x, y, zone, index, row, level, show)
        list[#list + 1] = { card = card, x = x, y = y, zone = zone, index = index, row = row, level = level, show = show }
    end
    local n = #gs.stock
    for i, card in ipairs(gs.stock) do Add(card, CFG.stock.x, CFG.stock.y, "stock", 1, i, math.max(1, i - n + SHOW.stock), i > n - SHOW.stock) end
    n = #gs.waste
    local fan = math.min(n, gs.mode == "3card" and 3 or 1)
    for i, card in ipairs(gs.waste) do
        local x = CFG.waste.x + math.max(0, i - (n - fan) - 1) * CFG.waste.step
        Add(card, x, CFG.waste.y, "waste", n, i, math.max(1, i - n + SHOW.waste), i > n - SHOW.waste)
    end
    for k, key in ipairs(FOUND_KEYS) do
        local pile = gs.foundation[key]
        for i, card in ipairs(pile) do
            Add(card, CFG.found.x + (k - 1) * CFG.found.step, CFG.found.y, "foundation", k, i, i, i > #pile - SHOW.found)
        end
    end
    for col, pile in ipairs(gs.tableau) do
        local down = 0
        for _, card in ipairs(pile) do if not card.faceUp then down = down + 1 end end
        local offsets = R.ColumnOffsets(down, #pile - down)
        for i, card in ipairs(pile) do
            Add(card, CFG.column.x + (col - 1) * CFG.column.step, CFG.column.y + offsets[i], "tableau", col, i, i, true)
        end
    end
    return list
end

local function Face(f, up)
    if up then Cards().SetFace(f, f._card) else Cards().SetBack(f, Settings():Get("theme")) end
end

--- Karte ist angekommen: auf ihre Ebene legen, und verdecken, was unter einem Haufen verschwindet.
local function Rest(f)
    local spot = f._spot
    f:SetFrameLevel(R.level + REST + 2 * spot.level)
    f:SetShown(spot.show)
    if f._cheer then
        f._cheer = nil
        R:_Smile()
    end
end

local function Launch(f, dur)
    local PC, spot = Cards(), f._spot
    f:Show()
    f:SetFrameLevel(R.level + FLY + 2 * spot.level)
    PC.Glide(f, spot.x, spot.y, CFG.card_w, CFG.card_h, dur, Rest)
end

local function Turn(f, dur, onDone)
    Cards().Flip(f, dur, function() Face(f, f._up) end, onDone)
end

--- Dauer des Wegs von `old` nach `spot`.
local function Duration(f, old, spot, n)
    local M = CFG.motion
    if f._lifted then return spot.zone == old.zone and spot.index == old.index and M.back or M.move end
    if Engine().state ~= "PLAYING" then return M.auto end
    if old.zone == "stock" and spot.zone == "waste" then return M.draw + math.max(0, 2 - (n - spot.row)) * M.draw_gap end
    if old.zone == "waste" and spot.zone == "stock" then return M.recycle end
    return M.move
end

--- Setzt alle offenen Bewegungen ans Ziel, auch das Austeilen.
function R:_FinishMotion()
    if self._dealing then
        ArcadiaNexus.GameLoop.StopAnimation(self.skip)
        self._dealing = nil
        self.skip:Hide()
        for _, f in pairs(self.cards) do
            local spot = f._spot
            if spot and not Cards().IsMoving(f) then
                Cards().Put(f, self.field, spot.x, spot.y, CFG.card_w, CFG.card_h)
                Face(f, f._up)
                Rest(f)
            end
        end
    end
    for _, f in pairs(self.cards) do
        if Cards().IsMoving(f) then Cards().Finish(f) end
    end
end

--- Austeilen: reihum vom Stapel, die letzte Karte jeder Spalte dreht sich unterwegs um.
function R:_Deal()
    local queue, M, time, next = {}, CFG.motion, 0, 1
    for _, f in pairs(self.cards) do
        if f._spot.zone == "tableau" then
            queue[#queue + 1] = f
            Cards().Put(f, self.field, CFG.stock.x, CFG.stock.y, CFG.card_w, CFG.card_h)
            Face(f, false)
            f:SetFrameLevel(self.level + REST)
        end
    end
    table.sort(queue, function(a, b)
        if a._spot.row ~= b._spot.row then return a._spot.row < b._spot.row end
        return a._spot.index < b._spot.index
    end)
    self._dealing = true
    self.skip:Show()
    ArcadiaNexus.GameLoop.Animate(self.skip, function(dt)
        time = time + dt
        while queue[next] and time >= (next - 1) * M.deal_gap do
            local f = queue[next]
            next = next + 1
            Launch(f, M.deal)
            if f._up then Turn(f, M.deal) end
        end
        if time >= (#queue - 1) * M.deal_gap + M.deal then
            R:_FinishMotion()
            return false
        end
    end)
end

--- Bringt den Tisch auf den Stand `gs`. Karten, deren Platz sich nicht ändert, bleiben unberührt, auch wenn sie noch fliegen.
function R:_ShowCards(gs)
    local PC, list, live, changed = Cards(), Layout(gs), self._live, false
    for _, spot in ipairs(list) do
        local f = self:_Card(spot.card)
        local old = f._spot
        spot.f = f
        spot.moved = not old or old.x ~= spot.x or old.y ~= spot.y or f._lifted
        spot.turned = f._up ~= spot.card.faceUp
        changed = changed or spot.moved or spot.turned
    end
    -- Ein neuer Stand setzt offene Bewegungen ans Ziel; nur beim automatischen Abschluss fliegen die Karten zu Ende.
    if changed and (not live or Engine().state == "PLAYING") then self:_FinishMotion() end
    for _, spot in ipairs(list) do
        local f, old = spot.f, spot.f._spot
        f._card, f._zone, f._index, f._row, f._spot = spot.card, spot.zone, spot.index, spot.row, spot
        f._up = spot.card.faceUp
        if not (drag and f._held) then
            if live and old and (spot.moved or spot.turned) and (spot.show or f:IsShown()) then
                f._cheer = spot.zone == "foundation" and old.zone ~= "foundation" or nil
                local dur = Duration(f, old, spot, #gs.waste)
                if spot.moved then Launch(f, dur) end
                if spot.turned then
                    if spot.moved then Turn(f, dur) else Turn(f, CFG.motion.flip, Rest) end
                end
            elseif spot.moved or spot.turned then
                PC.Put(f, self.field, spot.x, spot.y, CFG.card_w, CFG.card_h)
                Face(f, f._up)
                Rest(f)
            elseif not PC.IsMoving(f) then Rest(f) end
            f._lifted = nil
        end
        spot.f, spot.moved, spot.turned = nil, nil, nil
    end
end

function R:Refresh(gs)
    if not gs or not self.frame then return end
    self:_ShowCards(gs)
    if self._dealNext then
        self._dealNext = nil
        self:_Deal()
    end
    -- Bewegt wird erst ab dem zweiten Stand: Beim Fortsetzen liegt alles sofort am Platz, ein fertiges Ergebnis auch.
    if gs.phase == "PLAYING" then self._live = true end
    self:_UpdateMarks(gs)
    self:_UpdateInteraction(gs)
end

-- ── Auswahl und Ziele ─────────────────────────────────────────
local function Around(edge, field, x, y, w, h, grow)
    PlaceAt(edge, field, x - grow, y - grow, w + 2 * grow, h + 2 * grow)
    edge:Show()
end

--- Rand um die gewählten Karten, warmer Lichtschein mit hellem Rand um jedes mögliche Ziel.
function R:_UpdateMarks(gs)
    local sel, logic, w, h = gs.selected, Logic(), CFG.card_w, CFG.card_h
    self.hoverEdge:Hide()
    self.selectEdge:Hide()
    if sel and not drag then
        local pile = sel.zone == "waste" and gs.waste or sel.zone == "tableau" and gs.tableau[sel.index] or gs.foundation[FOUND_KEYS[sel.index]]
        local last = pile and pile[#pile] and self:_Card(pile[#pile])._spot
        local first = pile and self:_Card(pile[sel.zone == "tableau" and sel.cardIndex or #pile] or pile[#pile])._spot
        if last and first then
            self.selectEdge:SetFrameLevel(self.level + REST + 2 * last.level + 1)
            Around(self.selectEdge, self.field, first.x, first.y, w, last.y - first.y + h, 2)
        end
    end
    local suit = sel and logic:FoundationTarget(gs, sel)
    for i, mark in ipairs(self.marks) do
        local slot, pile, on
        if i <= 4 then
            slot, pile, on = self.foundSlots[i], gs.foundation[FOUND_KEYS[i]], suit == FOUND_KEYS[i]
        else
            slot, pile = self.columnSlots[i - 4], gs.tableau[i - 4]
            on = sel and logic:CanMove(gs, sel, { zone = "tableau", index = i - 4 })
        end
        mark:SetShown(on and true or false)
        mark.glow:SetShown(on and true or false)
        if on then
            local top = pile[#pile] and self:_Card(pile[#pile])._spot
            local level = self.level + REST + (top and 2 * top.level or 0)
            mark:SetFrameLevel(level + 1)
            mark.glow:SetFrameLevel(level - 1)
            Around(mark, self.field, slot.x, top and top.y or slot.y, w, h, 3)
            Around(mark.glow, self.field, slot.x, top and top.y or slot.y, w, h, 14)
        end
    end
end

function R:_UpdateInteraction(gs)
    local manual = Engine():CanInteract()
    for _, f in pairs(self.cards) do
        local spot = f._spot
        f:EnableMouse(manual and f._up and (spot.zone == "tableau" or spot.zone == "waste" and spot.row == #gs.waste))
    end
    local any = #gs.stock > 0 or #gs.waste > 0
    self.stockSlot:EnableMouse(manual and any)
    self.stockSlot.icon:SetAlpha(any and 1 or 0.3)
    for _, b in ipairs(self.foundSlots) do b:EnableMouse(manual) end
    for _, b in ipairs(self.columnSlots) do b:EnableMouse(manual) end
    self.forfeitBtn:SetShown(manual)
    self:_UpdateUndo(gs)
end

function R:ClearSelection()
    local gs = Engine().gameState
    self:EndDrag()
    gs.selected = nil
    self:Refresh(gs)
end

-- ── Klick, Doppelklick, Ziehen ────────────────────────────────
--- Mauszeiger in Spiel-px ab der Ecke oben links der Öffnung.
function R:_Cursor()
    local field = self.field
    local left, top, scale = field:GetLeft(), field:GetTop(), field:GetEffectiveScale()
    if not left or not top or not scale or scale == 0 then return nil end
    local x, y = GetCursorPosition()
    return x / scale - left, top - y / scale
end

--- Ziel an einer Stelle des Tischs: über jeder Ablage, irgendwo in einer Spalte oder zurück auf den offenen Karten.
local function TargetAt(gs, x, y)
    if not x or x < 0 or x >= CFG.table_w or y < 0 or y > CFG.field_h then return nil end
    if y < CFG.row_split then
        if x >= CFG.found.x - 4 then
            return { zone = "foundation", index = math.max(1, math.min(4, math.floor((x - CFG.found.x + 2) / CFG.found.step) + 1)) }
        end
        if x >= CFG.waste.x and x < CFG.waste.x + CFG.card_w + 2 * CFG.waste.step then return { zone = "waste", index = #gs.waste } end
        return nil
    end
    return { zone = "tableau", index = math.max(1, math.min(7, math.floor((x - CFG.column.x + 2) / CFG.column.step) + 1)) }
end

function R:_StartPointer(zone, index, row)
    local E, logic = Engine(), Logic()
    if drag or not E:CanInteract() or not logic:IsSelectable(E.gameState, zone, index, row) then return end
    local cards, first = logic:GetSelectedCards(E.gameState, zone, index, row)
    local x, y = GetCursorPosition()
    pending = { zone = zone, index = index, cardIndex = first, cards = cards, x = x, y = y }
    ArcadiaNexus.GameLoop.Animate(self.watch, function() return R:_FollowMouse() end, { maxDt = 1 })
end

function R:_EndPointer(zone, index, row)
    if drag then return end
    pending = nil
    ArcadiaNexus.GameLoop.StopAnimation(self.watch)
    local E, now = Engine(), GetTime()
    if now - droppedAt < CFG.drop_guard or not E:CanInteract() then return end
    -- Die freie Fläche unter einer belegten Spalte ist nur Ziel; sie wählt keine Karte aus.
    if zone == "tableau" and not row and #E.gameState.tableau[index] > 0 and not E.gameState.selected then return end
    local last = lastClick
    if last and now - last.t <= CFG.double and last.zone == zone and last.index == index and last.row == row then
        lastClick = nil
        E:OnCardDoubleClick(zone, index, row)
        return
    end
    lastClick = { t = now, zone = zone, index = index, row = row }
    E:OnCardClick(zone, index, row)
end

--- Läuft, solange eine Karte gedrückt oder gezogen wird; `false` beendet die Schleife.
function R:_FollowMouse()
    if pending then
        if not IsMouseButtonDown("LeftButton") then return false end   -- ein Klick: OnMouseUp der Karte wertet aus
        local x, y = GetCursorPosition()
        if math.abs(x - pending.x) > CFG.drag_from or math.abs(y - pending.y) > CFG.drag_from then self:_Lift() end
        return
    end
    if not drag then return false end
    self:_MoveDrag()
    if IsMouseButtonDown("LeftButton") then return end
    local E, x, y = Engine(), self:_Cursor()
    local source = { zone = drag.zone, index = drag.index, cardIndex = drag.cardIndex }
    local target = E.gameState and (TargetAt(E.gameState, x, y)
        or TargetAt(E.gameState, drag.frames[1]._x + CFG.card_w / 2, drag.frames[1]._y + CFG.card_h / 2))
    droppedAt = GetTime()
    self:EndDrag()
    E:OnDragDrop(source, target)
    return false
end

--- Karten aufnehmen: Sie hängen an der Stelle an der Maus, an der sie gegriffen wurden.
function R:_Lift()
    local gs = Engine().gameState
    self:_FinishMotion()
    drag, pending, lastClick = pending, nil, nil
    drag.frames = {}
    for i, card in ipairs(drag.cards) do
        local f = self:_Card(card)
        f._held = true
        f:SetFrameLevel(self.level + DRAG + i)
        drag.frames[i] = f
    end
    local x, y = self:_Cursor()
    local scale = self.field:GetEffectiveScale()
    if x then
        local nowX, nowY = GetCursorPosition()
        drag.dx = drag.frames[1]._x - (x - (nowX - drag.x) / scale)
        drag.dy = drag.frames[1]._y - (y + (nowY - drag.y) / scale)
    end
    gs.selected = { zone = drag.zone, index = drag.index, cardIndex = drag.cardIndex }
    self:Refresh(gs)
    self:_MoveDrag()
end

function R:_MoveDrag()
    local x, y = self:_Cursor()
    if not x or not drag.dx then return end
    x, y = x + drag.dx, y + drag.dy
    for i, f in ipairs(drag.frames) do
        Cards().Put(f, self.field, x, y + (i - 1) * CFG.column.up, CFG.card_w, CFG.card_h)
    end
    Around(self.dragShadow, self.field, x + 5, y + 7, CFG.card_w, CFG.card_h + (#drag.frames - 1) * CFG.column.up, 12)
end

--- Beendet das Ziehen. Die Karten bleiben, wo sie sind, und gleiten mit dem nächsten Refresh an ihren Platz.
function R:EndDrag()
    if self.watch then ArcadiaNexus.GameLoop.StopAnimation(self.watch) end
    pending = nil
    if not drag then return end
    for _, f in ipairs(drag.frames) do f._held, f._lifted = nil, true end
    drag = nil
    self.dragShadow:Hide()
    local gs = Engine().gameState
    if gs then gs.selected = nil end
end

-- ── Anzeigen ──────────────────────────────────────────────────
local function Set(sign, text)
    if sign.text == text then return end                     -- läuft in jedem Bild: nur Änderungen schreiben
    sign.text = text
    sign.value:SetText(text)
end

function R:UpdateHUD(gs)
    if not gs or not self.frame then return end
    Set(self.scoreSign, tostring(gs.score))
    Set(self.timeSign, ArcadiaNexus.Format.SecondsMMSS(gs.elapsed))
    Set(self.passSign, tostring(gs.wastePass))
end

function R:_UpdateUndo(gs)
    if Engine():CanInteract() and #gs.undoStack > 0 then self.undoBtn:Enable() else self.undoBtn:Disable() end
end

function R:SetAutoCompleteVisible(visible) self.autoBtn:SetShown(visible and true or false) end

--- "watch" schaut zu, "smile" schmunzelt (Karte auf der Ablage), "clap" klatscht (gelöst).
function R:_SetMood(mood)
    if self._mood == mood then return end
    self._mood = mood
    SetArt(self.tuskarr.tex, "sol_tuskarr_" .. mood)
end

function R:_Smile()
    if self._mood == "clap" then return end
    self:_SetMood("smile")
    moodGuard:Cancel()
    moodGuard:After(CFG.motion.smile, function() R:_SetMood("watch") end)
end

function R:_Cheer()
    moodGuard:Cancel()
    self:_SetMood("clap")
end

--- Schneeglitzern über den vier Ablagen, eine nach der anderen.
function R:_PlaySnow()
    local time, last = 0, CFG.motion.snow
    ArcadiaNexus.GameLoop.Animate(self.fx, function(dt)
        time = time + dt
        for i, tex in ipairs(self.snow) do
            local slot, u = self.foundSlots[i], (time - (i - 1) * 0.08) / (last - 0.24)
            tex:SetShown(u > 0 and u < 1)
            if u > 0 and u < 1 then
                local size = CFG.snow * (0.45 + 0.55 * math.sin(u * math.pi / 2))
                PlaceAt(tex, self.fx, slot.x + (CFG.card_w - size) / 2, slot.y + (CFG.card_h - size) / 2, size, size)
                tex:SetAlpha(math.min(1, (1 - u) * 2))
            end
        end
        if time >= last then return false end
    end)
end

-- ── Zustände ──────────────────────────────────────────────────
function R:ClearBoard()
    ArcadiaNexus.GameLoop.StopAnimation(self.skip)
    ArcadiaNexus.GameLoop.StopAnimation(self.fx)
    self._dealing, self._live = nil, false
    resultGuard:Cancel()
    moodGuard:Cancel()
    self:_SetMood("watch")
    for _, f in pairs(self.cards) do
        Cards().Stop(f)
        f._spot, f._up, f._lifted, f._held, f._cheer = nil, nil, nil, nil, nil
        f:Hide()
    end
    for _, tex in ipairs(self.snow) do tex:Hide() end
    for _, mark in ipairs(self.marks) do mark:Hide(); mark.glow:Hide() end
    for _, f in ipairs({ self.skip, self.selectEdge, self.hoverEdge, self.dragShadow, self.under, self.hud, self.autoBtn, self.forfeitBtn, self.undoBtn }) do
        f:Hide()
    end
    self.head:SetText("")
end

--- Leerlauf für GameRegistry.IdleRenderer (Verlassen des Spiels).
function R:EnterIdle()
    return self:SetState("IDLE")
end

function R:SetState(state)
    local UI, idle = ArcadiaNexus.UI, state == "IDLE"
    if not self.frame then return end
    self:EndDrag()
    self._uiState = state
    self.modeDD:SetEnabled(idle)
    self.modeDD:RefreshDisplay()
    if self.slotMenu then self.slotMenu:Hide() end
    self.startBtn:SetShown(idle)
    self.exitBtn:SetShown(not idle)
    self.logo:SetShown(idle)
    if idle then
        lastClick = nil
        self:ClearBoard()
        UI.HideResultDialog(self.canvas)
        UI.HideChoicePopup(self.canvas)
        return
    end
    local gs = Engine().gameState
    local three = gs ~= nil and gs.mode == "3card"
    self.under:Show()
    self.hud:Show()
    self.undoBtn:Show()
    self.passSign:SetShown(three)
    self.passEdge:SetShown(three and gs.wastePass >= CFG.warn_pass)
    self.head:SetText(L("game_title") .. " – " .. L("mode_" .. (gs and gs.mode or "1card")))
    if state == "PLAYING" or state == "AUTO" then UI.HideResultDialog(self.canvas) end
end

function R:EnterSlotMenu()
    self:SetState("IDLE")
    self._uiState = "MENU"
    self.modeDD:SetEnabled(false)
    self.logo:Hide()
    self.startBtn:Hide()
    self.exitBtn:Show()
    if not self.slotMenu then
        local S = Settings()
        self.slotMenu = ArcadiaNexus.UI.CreateSaveSlotMenu({
            parent = self.canvas, confirmParent = self.canvas, maxSlots = S.MAX_SLOTS, L = Locale(), title = L("menu_title"),
            prepare = function() S:CleanSlots() end,
            loadSlot = function(slot) return S:LoadSlot(slot) end,
            deleteSlot = function(slot) S:DeleteSlot(slot) end,
            formatInfo = function(save)
                local phase = save.midGame and save.midGame.phase
                local info = string.format(L("slot_info"), L("mode_" .. (save.mode or "1card")), ArcadiaNexus.Format.Score(save.score or 0))
                return (phase == "WIN" or phase == "LOSS") and info .. " · " .. L("slot_completed") or info
            end,
            canContinue = function(save) return Engine():CanContinueSave(save) end,
            isPaused = function(save) return Engine():CanContinueSave(save) end,
            onNewGame = function(slot)
                R._dealNext = true                           -- nur ein neues Spiel wird ausgeteilt, Fortsetzen nicht
                Engine():StartGame({ slot = slot, mode = "new", cardMode = S:Get("mode"), overwrite = true })
                R._dealNext = nil
            end,
            onContinue = function(slot) Engine():StartGame({ slot = slot, mode = "continue" }) end,
        })
    end
    self.slotMenu:Show()
end

--- Rückseite gewechselt: im laufenden Spiel sofort zeigen, ohne eine Bewegung zu stören.
function R:RefreshBacks()
    if not self.frame or not Engine().gameState then return end
    for _, f in pairs(self.cards) do
        if f._spot and not f._up and not f._flip then Face(f, false) end
    end
end

-- ── Aufgeben und Ergebnis ─────────────────────────────────────
function R:ConfirmForfeit(sid, runId)
    local UI, canvas = ArcadiaNexus.UI, self.canvas
    UI.ShowChoicePopup({ parent = canvas, title = L("confirm_forfeit"), body = L("confirm_forfeit_body"), buttons = {
        { label = L("btn_forfeit"), onClick = function() UI.HideChoicePopup(canvas); Engine():ConfirmForfeit(sid, runId) end },
        { label = L("btn_cancel"), onClick = function() UI.HideChoicePopup(canvas) end },
    } })
end

function R:ShowResultPending()
    ArcadiaNexus.UI.ShowArcadeResult(self.canvas, { title = L("result_pending"), hideHighscore = true, L = Locale(), buttons = {
        { label = L("btn_retry"), onClick = function() Engine():RetryResult() end },
        { label = L("btn_exit"), onClick = function() Engine():SaveAndPause() end },
    } })
end

function R:ShowResult(result, score)
    local E = Engine()
    local gs, data, won = E.gameState, E._lastResult or {}, result == "WIN"
    local mode, sid = gs.mode, E._sessionId
    local scores = ArcadiaNexus.ScoreManager:GetScores("SOLITAIRE", mode)
    local records = scores and scores.winScores or {}
    local function Show()
        ArcadiaNexus.UI.ShowArcadeResult(R.canvas, {
            title = won and L("state_win") or L("state_gameover"),
            score = score, scoreLabel = L("lbl_score"), gameId = "SOLITAIRE", difficulty = mode, result = result, L = Locale(),
            xp = data.awardedXP or 0, gold = data.awardedGold or 0, hideHighscore = not won,
            highscore = records[1] and records[1].value or 0,
            newHighscore = data.newMetricRecords and data.newMetricRecords.winScores or false,
            onRetry = function() E:SaveAndPause(); Settings():Set("mode", mode); R:EnterSlotMenu() end,
            onExit = function() E:SaveAndPause() end,
        })
    end
    if won then self:_Cheer() end
    if not won or not self._live then Show(); return end
    -- Gebucht ist schon; der Dialog wartet nur, bis man die letzte Karte und den Tuskarr gesehen hat.
    self:_PlaySnow()
    resultGuard:After(CFG.motion.result, function()
        if ArcadiaNexus.GameSession:IsSession(E, sid) and E.gameState == gs then Show() end
    end)
end

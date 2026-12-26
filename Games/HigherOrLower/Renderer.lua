-- Higher or Lower – Renderer.lua
-- Horst des Sehers: Karten, Serienleiter, Chips, Schild und Knöpfe. Keine Spielregeln. Konzept: docs/GDD/HigherOrLower/01_GDD.md
-- Karten und Chips kommen aus UI/Core/PlayingCards.lua und CasinoChips.lua. Angezeigt wird immer der Zustand der Engine.

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.HOL_Renderer = {}
local R = ArcadiaNexus.HOL_Renderer
local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\HigherOrLower\\assets\\"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

ArcadiaNexus.RegisterGame({ save = { slots = 1 },
    id        = "HIGHERORLOWER",
    label     = "Higher or Lower",
    category  = "KARTEN",
    renderer  = "HOL_Renderer",
    engine    = "HOL_Engine",
    container = "_holContainer",
    logo      = ASSETS .. "logo\\logo_hol",
    xp        = 10,
    -- Gamepad (Roadmap 1.5, Schritt 6): Raten/Austeilen wie die Tastatur (E:HandleKey); Einsatz über die Chip-Auswahl
    -- (links/rechts wählt 25/50/100/500, R1 setzt, L1 nimmt zurück – wie Links-/Rechtsklick auf den Chip).
    input = {
        actions = {
            { id = "HIGHER",    key = "UP",         pad = "PADDUP",       labelKey = "pad_action_higher" },
            { id = "LOWER",     key = "DOWN",       pad = "PADDDOWN",     labelKey = "pad_action_lower" },
            { id = "CONFIRM",   key = "SPACE",      pad = "PAD1",         labelKey = "pad_action_deal_cashout" },
            { id = "CHIP_PREV", key = "CHIP_PREV",  pad = "PADDLEFT",     labelKey = "pad_action_chip_prev" },
            { id = "CHIP_NEXT", key = "CHIP_NEXT",  pad = "PADDRIGHT",    labelKey = "pad_action_chip_next" },
            { id = "BET_UP",    key = "ADD_BET",    pad = "PADRSHOULDER", labelKey = "pad_action_bet_up" },
            { id = "BET_DOWN",  key = "REMOVE_BET", pad = "PADLSHOULDER", labelKey = "pad_action_bet_down" },
        },
        send = function(key, down)
            local E = ArcadiaNexus.HOL_Engine
            if not down or not E or not E.gameState then return end
            if not ArcadiaNexus.GameSession:IsSession(E, E._sessionId) then return end
            if key == "CHIP_PREV" then R:FocusChip(-1)
            elseif key == "CHIP_NEXT" then R:FocusChip(1)
            elseif key == "ADD_BET" then R:BetFocusedChip(1)
            elseif key == "REMOVE_BET" then R:BetFocusedChip(-1)
            else E:HandleKey(key) end
            R:_UpdateChipFocus()
        end,
    },
})

-- Maße in Spiel-px, Lagen ab der Ecke oben links der Öffnung (560 × 436), y nach unten (01_GDD §4, bau_vorlagen.py).
local CFG = {
    field_x = 20, field_y = 36, field_w = 560, field_h = 436,
    frame_w = 620, frame_h = 514, head_y = -14,
    seer   = { x = 4,   y = 6,   w = 136, h = 136 },
    prev   = { x = 40,  y = 160, w = 64,  h = 92 },
    card   = { x = 148, y = 8,   w = 140, h = 201 },
    stack  = { x = 304, y = 30,  w = 110, h = 158, layers = 5, step = 2 },
    lower  = { x = 148, y = 222, w = 130, h = 68 },
    higher = { x = 284, y = 222, w = 130, h = 68 },
    main   = { x = 148, y = 302, w = 266, h = 40 },
    rung   = { x = 425, y = 6,   w = 128, h = 32, step = 34, count = 10 },   -- Stufe 1 unten
    chips  = { x = 12,  y = 372, size = 44, step = 52 },
    bowl   = { x = 232, y = 370, w = 96, h = 48, cx = 48, cy = 20, rx = 27, ry = 6, chip = 26, max = 24, rise = 0.5 },
    money  = { x = 400, y = 370, w = 148, h = 48 },
    prev_label  = { x = 30,  y = 254, w = 84 },
    stack_label = { x = 304, y = 191, w = 110 },
    logo   = { w = 300, h = 300, x = 280, y = 178 },
    -- Bewegung in Sekunden (01_GDD §5). Die Engine löst einen Tipp nach 0,3 s auf, bis dahin liegt die neue Karte.
    motion = { deal = 0.28, chip = 0.22, pay = 0.38, pay_gap = 0.03, hit = 0.5, out = 0.45, twinkle = 0.55, feather = 0.55, nudge = 0.06,
        result = 0.6 },
    pay    = { seer = { x = 72, y = 92 }, money = { x = 474, y = 394 }, chip = 30, max = 8 },
    feather = 190,
    breath = { size = 0.02, t = 4.2 },
    toggle = { w = 144, h = 32 },
}
R.CFG = CFG
local GOLD, CREAM, GRAY = { 1, 0.84, 0.35 }, { 0.94, 0.88, 0.75 }, { 0.62, 0.58, 0.55 }
local CHIP_STACK = { { "green", 25 }, { "red", 50 }, { "blue", 100 }, { "yellow", 500 } }
local CHIP_VALUE, STACK_X = {}, {}
for i, def in ipairs(CHIP_STACK) do CHIP_VALUE[def[1]], STACK_X[def[1]] = def[2], CFG.chips.x + (i - 1) * CFG.chips.step end
local TERMINAL = { RESULT_PENDING = true, ROUND_RESULT = true, GAMEOVER = true }
-- Bilder, die erst später gebraucht werden: beim Aufbau laden, damit sie im Spiel sofort da sind.
local PRELOAD = { "hol_seer_nod", "hol_seer_ruffle", "hol_fx_feather", "hol_rung_lit" }

local guard = ArcadiaNexus.TimerGuard.New()   -- nur für den verzögerten Ergebnisdialog
R.cards = {}                                  -- liegende Karten: old (nur während der Bewegung), prev, cur
R.betPile = {}                                -- Chips in der Schale: color, value, variant, x, y; der neueste zuletzt
R._chipFocus = 1

-- Gemeinsame Bausteine; sie laden nach den Spielen, darum erst beim Aufruf holen.
local function Cards() return ArcadiaNexus.UI.PlayingCards end
local function Chips() return ArcadiaNexus.UI.CasinoChips end
local function Engine() return ArcadiaNexus.HOL_Engine end
local function Logic() return ArcadiaNexus.HOL_Logic end

local function L(key)
    local tbl = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("HIGHERORLOWER")
    return (tbl and tbl[key]) or key
end
local function Fill(key, value) return (L(key):gsub("{0}", function() return tostring(value) end)) end
local function Money(units) return ArcadiaNexus.Format.HalfUnits(units) end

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
--- `dim`: gesperrt und abgedunkelt; während des Aufdeckens bleiben gesperrte Knöpfe hell, damit nichts flackert.
local function SetEnabled(button, yes, dim)
    if yes then button:Enable() else button:Disable() end
    button:SetAlpha(dim and 0.45 or 1)
end

-- ── Aufbau ────────────────────────────────────────────────────
function R:Init()
    if self.frame then return end
    local UI = ArcadiaNexus.UI
    local gamesPanel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = UI.CreateGameViewport(gamesPanel, { outerName = "ArcadiaNexus_HOL_Container", designW = 600, designH = 498 })
    self.frame, self.canvas = viewport.outer, viewport.canvas
    ArcadiaNexus._holContainer = self.frame
    self.frame:Hide()
    self.frame:SetScript("OnHide", function()
        local outcome = ArcadiaNexus.GameSession:HandleRendererHide("HIGHERORLOWER", Engine(), function(E)
            if E.state ~= "IDLE" then return E:SaveAndPause() end
        end)
        if outcome == "clear" then R:EnterIdleState() end
    end)
    self:_CreateNest()
    self:_CreateLadder()
    self:_CreateButtons()
    self:_CreateChips()
    self:_CreateControls()
    self:EnterIdleState()
end

--- Weicher Schatten unter einem Gegenstand: der Schein, dunkel gefärbt.
local function Shadow(parent, spot, grow)
    local tex = Art(parent, "BORDER", "hol_fx_glow")
    tex:SetVertexColor(0.01, 0.03, 0.03, 0.55)
    PlaceAt(tex, parent, spot.x - grow, spot.y - grow + 6, spot.w + 2 * grow, spot.h + 2 * grow)
    return tex
end

function R:_CreateNest()
    local c = self.canvas
    local field = CreateFrame("Frame", nil, c)
    PlaceAt(field, c, CFG.field_x, CFG.field_y, CFG.field_w, CFG.field_h)
    self.field = field
    for _, name in ipairs(PRELOAD) do PlaceAt(Art(field, "BACKGROUND", name, -8), field, 240, 200, 64, 64) end
    Art(field, "BACKGROUND", "hol_nest", 0):SetAllPoints(field)

    local cfg = CFG.seer
    local seer = CreateFrame("Frame", nil, field)
    PlaceAt(seer, field, cfg.x, cfg.y, cfg.w, cfg.h)
    seer:SetFrameLevel(field:GetFrameLevel() + 1)
    seer.tex = Art(seer, "ARTWORK", "hol_seer_wait")
    seer.tex:SetPoint("BOTTOM", seer, "BOTTOM", 0, 0)
    seer.tex:SetSize(cfg.w, cfg.h)
    self.seer, self._mood = seer, "wait"
    local time = 0
    ArcadiaNexus.GameLoop.Animate(seer, function(dt)      -- er atmet: unten fest, oben ein wenig höher
        time = (time + dt) % CFG.breath.t
        seer.tex:SetHeight(cfg.h * (1 + CFG.breath.size * (1 - math.cos(time / CFG.breath.t * 2 * math.pi)) / 2))
    end)
    self._logo = ArcadiaNexus.UI.CreateGameLogo(field, ASSETS .. "logo\\logo_hol", { w = CFG.logo.w, h = CFG.logo.h,
        x = CFG.logo.x - CFG.field_w / 2, y = CFG.field_h / 2 - CFG.logo.y })

    -- Alles, was nur während einer Partie zu sehen ist: unter den Karten der Stapel, darüber Leiter, Knöpfe und Schrift.
    local under = CreateFrame("Frame", nil, field)
    under:SetAllPoints(field)
    under:SetFrameLevel(field:GetFrameLevel() + 2)
    self.under, self.stack = under, {}
    self.stackShadow = Shadow(under, CFG.stack, 16)
    self.cardShadow = Shadow(under, CFG.card, 10)
    for i = 1, CFG.stack.layers do                          -- unterste Karte zuerst
        local tex = under:CreateTexture(nil, "ARTWORK", nil, i)
        PlaceAt(tex, under, CFG.stack.x, CFG.stack.y - (i - 1) * CFG.stack.step, CFG.stack.w, CFG.stack.h)
        self.stack[i] = tex
    end
    self._cardPool = self._cardPool or Cards().NewPool("HigherOrLower.Cards")

    local hud = CreateFrame("Frame", nil, field)
    hud:SetAllPoints(field)
    hud:SetFrameLevel(field:GetFrameLevel() + 12)
    self.hud = hud
    for key, size in pairs({ prev_label = 11, stack_label = 11 }) do
        local fs, spot = Label(hud, size, CREAM, "OUTLINE"), CFG[key]
        fs:SetPoint("CENTER", field, "TOPLEFT", spot.x + spot.w / 2, -spot.y - 9)
        self[key] = fs
    end
    self.prev_label:SetText(L("previous_card"))

    local bf = CreateFrame("Frame", nil, c)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", c, "CENTER", 0, 0)
    bf:SetFrameLevel(field:GetFrameLevel() + 30)
    Art(bf, "ARTWORK", "hol_frame"):SetAllPoints(bf)
    self.stateLabel = Label(bf, 15, GOLD)
    self.stateLabel:SetPoint("CENTER", c, "TOP", 0, CFG.head_y)
end

--- "wait" lauscht, "nod" nickt wissend (Treffer, Auszahlung), "ruffle" plustert sich auf (Verlust).
function R:_SetMood(mood)
    if self._mood == mood then return end
    self._mood = mood
    SetArt(self.seer.tex, "hol_seer_" .. mood)
end

--- Zehn Stufen an den Seilen: `lit` ist die Glut, `flash` ihr Aufleuchten.
function R:_CreateLadder()
    local cfg = CFG.rung
    self.rungs = {}
    for i = 1, cfg.count do
        local f = CreateFrame("Frame", nil, self.hud)
        PlaceAt(f, self.field, cfg.x, cfg.y + (cfg.count - i) * cfg.step, cfg.w, cfg.h)
        f.tex, f.lit, f.flash = Art(f, "BORDER", "hol_rung"), Art(f, "ARTWORK", "hol_rung_lit"), Art(f, "ARTWORK", "hol_rung_lit", 1)
        for _, tex in ipairs({ f.tex, f.lit, f.flash }) do tex:SetAllPoints(f) end
        f.flash:SetBlendMode("ADD")
        f.flash:Hide()
        f.no, f.gain = Label(f, 13, CREAM, "OUTLINE"), Label(f, 13, CREAM, "OUTLINE")
        f.no:SetPoint("CENTER", f, "LEFT", 34, 0)
        f.gain:SetPoint("CENTER", f, "LEFT", 75, 0)
        self.rungs[i] = f
    end
    local mark = CreateFrame("Frame", nil, self.hud, "BackdropTemplate")   -- heller Rand um die nächste Stufe
    mark:SetSize(cfg.w + 6, cfg.h + 4)
    mark:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
    mark:SetBackdropBorderColor(1, 0.92, 0.6, 1)
    mark:SetFrameLevel(self.hud:GetFrameLevel() + 4)
    self.nextMark = mark
end

--- Brett aus hol_plaque: Die Ecken mit den Knochennägeln behalten ihre Größe, gestreckt wird nur die Mitte.
local function Board(parent, w, h)
    local cap, part = 24, 20
    local cols = { { 0, 24 / 148, 0, cap }, { 24 / 148, 124 / 148, cap, w - 2 * cap }, { 124 / 148, 1, w - cap, cap } }
    local rows = { { 0, 20 / 48, 0, part }, { 20 / 48, 28 / 48, part, h - 2 * part }, { 28 / 48, 1, h - part, part } }
    local parts = {}
    for _, row in ipairs(rows) do
        for _, col in ipairs(cols) do
            local tex = Art(parent, "BACKGROUND", "hol_plaque")
            tex:SetTexCoord(col[1], col[2], row[1], row[2])
            PlaceAt(tex, parent, col[3], row[3], col[4], row[4])
            parts[#parts + 1] = tex
        end
    end
    return parts
end

function R:_CreateButtons()
    local field = self.field
    self.actionBtns = {}
    for _, def in ipairs({ { "lower", "down", "LOWER" }, { "higher", "up", "HIGHER" } }) do
        local key, cfg = def[1], CFG[def[1]]
        local b = CreateFrame("Button", nil, self.hud)
        PlaceAt(b, field, cfg.x, cfg.y, cfg.w, cfg.h)
        b.parts = Board(b, cfg.w, cfg.h)
        b.arrow = Art(b, "ARTWORK", "hol_arrow_" .. def[2])
        b.arrow:SetSize(44, 44)
        b.text = Label(b, 13, CREAM, "OUTLINE")
        b.text:SetPoint("CENTER", b, "BOTTOM", 0, 13)
        b.text:SetText(L("btn_" .. key))
        local function Draw(hover, down)
            local light = hover and 1.0 or 0.86
            for _, tex in ipairs(b.parts) do tex:SetVertexColor(light, light, light) end
            local color = hover and GOLD or CREAM
            b.text:SetTextColor(color[1], color[2], color[3])
            b.arrow:ClearAllPoints()
            b.arrow:SetPoint("TOP", b, "TOP", 0, down and -5 or -3)
        end
        b:SetScript("OnEnter", function() Draw(b:IsEnabled()) end)
        b:SetScript("OnLeave", function() Draw() end)
        b:SetScript("OnMouseDown", function() Draw(b:IsEnabled(), b:IsEnabled()) end)
        b:SetScript("OnMouseUp", function() Draw(b:IsEnabled()) end)
        b:SetScript("OnClick", function() Engine():Guess(def[3]) end)
        Draw()
        self.actionBtns[key] = b
    end
    local main = ArcadiaNexus.UI.CreateArcadiaButton(self.hud, L("btn_draw"), CFG.main.w, CFG.main.h)
    PlaceAt(main, field, CFG.main.x, CFG.main.y, CFG.main.w, CFG.main.h)
    main:SetScript("OnClick", function()
        local E = Engine()
        if E.state == "BETTING" then E:DealFirstCard() elseif E.state == "PLAYING" then E:CashOut() end
    end)
    self.actionBtns.main = main

    local money = CreateFrame("Frame", nil, self.hud)
    PlaceAt(money, field, CFG.money.x, CFG.money.y, CFG.money.w, CFG.money.h)
    Board(money, CFG.money.w, CFG.money.h)
    self.money, self.capitalDisplay, self.betDisplay = money, Label(money, 12, CREAM), Label(money, 12, CREAM)
    self.capitalDisplay:SetPoint("CENTER", money, "CENTER", 0, 8)
    self.betDisplay:SetPoint("CENTER", money, "CENTER", 0, -8)
end

function R:_CreateChips()
    local field, hud = self.field, self.hud
    self.chipBtns, self.betChips, self.flyers = {}, {}, {}
    for i, def in ipairs(CHIP_STACK) do
        local color, value = def[1], def[2]
        local b = CreateFrame("Button", nil, hud)
        PlaceAt(b, field, STACK_X[color], CFG.chips.y, CFG.chips.size, CFG.chips.size)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints(b)
        Chips().SetVariant(b.tex, color)
        local fs = Label(b, 14, { 1, 1, 1 }, "THICKOUTLINE")
        fs:SetPoint("CENTER", b, "CENTER", 0, 0)
        fs:SetText(tostring(value))
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(_, button) Engine():AdjustBet(button == "RightButton" and -value or value) end)
        self.chipBtns[i] = b
    end
    self.bowl = CreateFrame("Frame", nil, hud)               -- nur die Chips; die Schale ist im Hintergrund gemalt
    PlaceAt(self.bowl, field, CFG.bowl.x, CFG.bowl.y, CFG.bowl.w, CFG.bowl.h)
    for i = 1, CFG.bowl.max do
        -- Je Ebene gibt es nur 16 Unterebenen (-8 bis 7); der neueste Chip liegt oben.
        local tex = self.bowl:CreateTexture(nil, i <= 16 and "ARTWORK" or "OVERLAY", nil, (i - 1) % 16 - 8)
        tex:Hide()
        self.betChips[i] = tex
    end
    self:_CreateChipFocus()

    local fx = CreateFrame("Frame", nil, field)              -- fliegende Chips, Schein an der Leiter, Federn
    fx:SetAllPoints(field)
    fx:SetFrameLevel(field:GetFrameLevel() + 24)
    self.fx = fx
    for i = 1, CFG.pay.max do
        local tex = fx:CreateTexture(nil, "ARTWORK", nil, i - 1)
        tex:Hide()
        self.flyers[i] = tex
    end
    self.glow, self.feathers = Art(fx, "BORDER", "hol_fx_glow"), Art(fx, "BORDER", "hol_fx_feather")
    self.glow:SetVertexColor(1, 0.62, 0.25)
    for _, tex in ipairs({ self.glow, self.feathers }) do tex:SetBlendMode("ADD"); tex:Hide() end
end

function R:_CreateControls()
    local UI = ArcadiaNexus.UI
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local toggle = UI.CreateArcadiaButton(bar.frame, L("btn_start"), CFG.toggle.w, CFG.toggle.h)
    toggle:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    toggle:SetScript("OnClick", function()
        if Engine().gameState then Engine():SaveAndPause()
        elseif R.state == "SLOT_MENU" then R:EnterIdleState()
        else R:ShowSlots() end
    end)
    self._toggleBtn = toggle
    -- Die Tastatur gilt nur für dieses sichtbare Spiel und nie über offene Fenster hinweg.
    self.frame:EnableKeyboard(true)
    UI.SetKeyPropagation(self.frame, true)
    self.frame:SetScript("OnKeyDown", function(frame, key)
        local E = Engine()
        ArcadiaNexus.UI.SetKeyPropagation(frame, true)
        if not ArcadiaNexus.GameSession:IsSession(E, E._sessionId) or not E.gameState then return end
        if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
        if ArcadiaNexus.UI.IsInputOverlayOpen and ArcadiaNexus.UI.IsInputOverlayOpen() then return end
        if E:HandleKey(key) then ArcadiaNexus.UI.SetKeyPropagation(frame, false) end
    end)
end

-- ── Chip-Auswahl per Gamepad ──────────────────────────────────
-- Goldrahmen und hüpfender Pfeil nur, solange das Gamepad dieses Spiel steuert und gesetzt werden kann.
function R:_CreateChipFocus()
    local f = CreateFrame("Frame", nil, self.hud, "BackdropTemplate")
    f:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
    f:SetBackdropBorderColor(1, 0.82, 0, 1)
    f:EnableMouse(false)
    f:Hide()
    local arrow = f:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\Buttons\\UI-MicroStream-Yellow")
    arrow:SetSize(20, 20)
    arrow:SetPoint("BOTTOM", f, "TOP", 0, 0)
    local bounce = arrow:CreateAnimationGroup()
    local move = bounce:CreateAnimation("Translation")
    move:SetOffset(0, 6)
    move:SetDuration(0.35)
    move:SetSmoothing("IN_OUT")
    bounce:SetLooping("BOUNCE")
    f._bounce = bounce
    self._chipFocusFrame = f
end

function R:_UpdateChipFocus()
    local f, gs, GI = self._chipFocusFrame, Engine().gameState, ArcadiaNexus.UI.GamepadInput
    if not f then return end
    local btn = self.chipBtns[self._chipFocus]
    if not (btn and gs and gs.phase == "BETTING" and GI and GI.IsActiveFor and GI.IsActiveFor("HIGHERORLOWER")) then
        f:Hide(); f._bounce:Stop()
        return
    end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", btn, "TOPLEFT", -4, 4)
    f:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 4, -4)
    f:SetFrameLevel(btn:GetFrameLevel() + 5)
    f:Show()
    if not f._bounce:IsPlaying() then f._bounce:Play() end
end

--- Gewählten Chip wechseln (nur in der Einsatzphase). Rückgabe: true = gewechselt.
function R:FocusChip(delta)
    local gs = Engine().gameState
    if not (gs and gs.phase == "BETTING") then return false end
    local i = math.max(1, math.min(#CHIP_STACK, self._chipFocus + delta))
    if i == self._chipFocus then return false end
    self._chipFocus = i
    self:_UpdateChipFocus()
    return true
end

--- Gewählten Chip setzen (+1) oder zurücknehmen (-1), wie Links-/Rechtsklick auf den Chip.
function R:BetFocusedChip(sign)
    local E = Engine()
    if E.state ~= "BETTING" or not E.gameState then return false end
    return E:AdjustBet(sign * CHIP_STACK[self._chipFocus][2])
end

-- ── Karten und Stapel ─────────────────────────────────────────
--- Legt Karten nach dem Stand aus und bewegt nur den Unterschied. Nach einem Tipp gleitet die aktuelle Karte schon zur
--- vorherigen, und die nächste kommt verdeckt vom Stapel; ihr Bild wechselt erst, wenn sie auf der Kante steht.
function R:_ShowCards(gs)
    local PC, M, live = Cards(), CFG.motion, self._live
    local revealing = live and gs.phase == "REVEALING"
    local want = revealing and { old = gs.previousCard, prev = gs.currentCard, cur = gs.deck[gs.deckIndex] }
        or { prev = gs.previousCard, cur = gs.currentCard }
    local lying, level = {}, self.field:GetFrameLevel()
    for _, f in pairs(self.cards) do lying[f._card] = f end
    self.cards = {}
    for i, role in ipairs({ "old", "prev", "cur" }) do
        local card, spot = want[role], role == "cur" and CFG.card or CFG.prev
        if card then
            local f = lying[card]
            lying[card] = nil
            if not f then
                f = self._cardPool:Acquire()
                f._card = card
                if live then
                    PC.Put(f, self.field, CFG.stack.x, CFG.stack.y, CFG.stack.w, CFG.stack.h)
                    PC.SetBack(f, ArcadiaNexus.HOL_Settings:Get("theme"))
                    PC.Glide(f, spot.x, spot.y, spot.w, spot.h, M.deal)
                    PC.Flip(f, M.deal, function() PC.SetFace(f, card) end)
                else
                    PC.Put(f, self.field, spot.x, spot.y, spot.w, spot.h)
                    PC.SetFace(f, card)
                end
            elseif f._spot ~= spot or PC.IsMoving(f) then
                PC.Finish(f)                                 -- jeder neue Stand setzt offene Bewegungen ans Ziel
                if f._spot ~= spot then PC.Glide(f, spot.x, spot.y, spot.w, spot.h, M.deal) end
            end
            f._spot = spot
            f:SetFrameLevel(level + 3 + i)
            local shade = role == "cur" and 1 or role == "prev" and revealing and 1 or 0.72
            f._tex:SetVertexColor(shade, shade, shade)
            f:Show()
            self.cards[role] = f
        end
    end
    for _, f in pairs(lying) do self._cardPool:Release(f) end

    local rest = #gs.deck - gs.deckIndex + (revealing and 0 or 1)
    local layers = math.min(CFG.stack.layers, math.ceil(rest / 10))
    for i, tex in ipairs(self.stack) do
        tex:SetTexture(PC.BackPath(ArcadiaNexus.HOL_Settings:Get("theme")))
        tex:SetShown(i <= layers)
    end
    self.stackShadow:SetShown(rest > 0)
    self.cardShadow:SetShown(want.cur ~= nil)
    self.prev_label:SetShown(want.prev ~= nil)
    self.stack_label:SetText(Fill("lbl_cards_left", rest))
end

--- Gleichstand: Die Karte wippt kurz zur Seite.
function R:_Nudge(f)
    local PC, t, spot = Cards(), CFG.motion.nudge, CFG.card
    local function To(dx, after) PC.Glide(f, spot.x + dx, spot.y, spot.w, spot.h, t, after) end
    To(6, function() To(-6, function() To(3, function() To(0) end) end) end)
end

-- ── Leiter ────────────────────────────────────────────────────
local function FactorText(series)
    local text = tostring(Logic():GetMultiplier(series))
    if ArcadiaNexus.ActiveLocale == "deDE" then text = text:gsub("%.", ",") end
    return "× " .. text
end

--- `lit` Stufen glühen; `mark` ist die nächste Stufe (heller Rand) oder nil.
function R:_DrawLadder(gs, lit, mark)
    local count = CFG.rung.count
    for i, f in ipairs(self.rungs) do
        local on, near = i <= lit, i == mark
        f.lit:SetShown(on)
        local light = (on or near) and 1 or 0.62
        f.tex:SetVertexColor(light, light, light)
        local text = gs.bet2 > 0 and "+" .. Money(Logic():CalcCashOut(gs.bet2, i) - gs.bet2) or FactorText(i)
        f.no:SetText(i == count and lit >= count and count .. "+" or tostring(i))
        f.gain:SetText(text)
        f.gain:SetFont(FONT, #text > 9 and 9 or #text > 7 and 11 or 13, "OUTLINE")
        local color = (on or near) and CREAM or GRAY
        f.no:SetTextColor(color[1], color[2], color[3])
        f.gain:SetTextColor(color[1], color[2], color[3])
    end
    self.nextMark:SetShown(mark ~= nil)
    if mark then
        self.nextMark:ClearAllPoints()
        self.nextMark:SetPoint("CENTER", self.rungs[mark], "CENTER", 0, 0)
    end
end

-- ── Chips in der Schale ───────────────────────────────────────
--- Freie Stelle für einen neuen Chip: der von acht Zufallsplätzen, der am weitesten von den letzten Chips liegt.
local function ScatterSpot(pile)
    local cfg = CFG.bowl
    local bestX, bestY, best
    for _ = 1, 8 do
        local angle, r = math.random() * 2 * math.pi, math.sqrt(math.random())
        local x, y = cfg.cx + cfg.rx * r * math.cos(angle) - cfg.chip / 2, cfg.cy + cfg.ry * r * math.sin(angle) - cfg.chip / 2
        local near = math.huge
        for i = math.max(1, #pile - 4), #pile do near = math.min(near, (pile[i].x - x) ^ 2 + (pile[i].y - y) ^ 2) end
        if not best or near > best then bestX, bestY, best = x, y, near end
    end
    return bestX, bestY
end

--- Bringt die Chips auf den Einsatz. Liegende Chips bleiben liegen und werden nicht aufgewertet; nur wenn ein Betrag
--- zurückgenommen wird, der so nicht liegt, wird ein größerer Chip gewechselt.
function R:_SyncPile(total)
    local pile, sum, glides = self.betPile, 0, false
    for _, chip in ipairs(pile) do sum = sum + chip.value end
    while sum > total do
        local need, pick = sum - total, nil
        for i = #pile, 1, -1 do
            local value, best = pile[i].value, pick and pile[pick].value
            if not best or (value <= need and (best > need or value > best)) or (value > need and best > need and value < best) then
                pick = i
            end
        end
        sum = sum - table.remove(pile, pick).value
    end
    for _, color in ipairs(Chips().Split(total - sum)) do
        local x, y = ScatterSpot(pile)
        pile[#pile + 1] = { color = color, value = CHIP_VALUE[color], variant = math.random(1, 9), x = x, y = y, t = self._live and 0 or 1 }
        glides = self._live
    end
    self:_DrawPile()
    if glides then
        ArcadiaNexus.GameLoop.Animate(self.bowl, function(dt)
            local moving = false
            for _, chip in ipairs(self.betPile) do
                if chip.t < 1 then
                    chip.t = math.min(1, chip.t + dt / CFG.motion.chip)
                    moving = moving or chip.t < 1
                end
            end
            self:_DrawPile()
            if not moving then return false end
        end)
    end
end

function R:_DrawPile()
    local cfg, stack = CFG.bowl, CFG.chips
    local first = math.max(0, #self.betPile - cfg.max)       -- bei sehr vielen Chips die neuesten
    for i, tex in ipairs(self.betChips) do
        local chip = self.betPile[first + i]
        tex:SetShown(chip ~= nil)
        if chip then
            local back, y = (1 - chip.t) ^ 2, chip.y - (i - 1) * cfg.rise   -- schnell los, sanft ankommen; der Haufen wächst
            local size = cfg.chip + (stack.size - cfg.chip) * back
            Chips().SetVariant(tex, chip.color, chip.variant)
            PlaceAt(tex, self.bowl, chip.x + (STACK_X[chip.color] - cfg.x - chip.x) * back, y + (stack.y - cfg.y - y) * back, size, size)
        end
    end
end

-- ── Effekte ───────────────────────────────────────────────────
--- Bricht den offenen Ergebnisdialog und alle Effekte ab.
function R:_StopEffects()
    guard:Cancel()
    ArcadiaNexus.GameLoop.StopAnimation(self.fx)
    self.glow:Hide()
    self.feathers:Hide()
    for _, tex in ipairs(self.flyers) do tex:Hide() end
    for _, f in ipairs(self.rungs) do f.flash:Hide() end
end

--- Spielt `draw(zeit)` für `last` Sekunden.
function R:_PlayFx(last, draw)
    local time = 0
    draw(0)
    ArcadiaNexus.GameLoop.Animate(self.fx, function(dt)
        time = math.min(last, time + dt)
        draw(time)
        if time >= last then return false end
    end)
end

local function Flash(f, u)
    f.flash:SetShown(u > 0 and u < 1)
    f.flash:SetAlpha(math.sin(math.max(0, math.min(1, u)) * math.pi))
end

--- Treffer: Die neue Stufe leuchtet auf.
function R:_PlayHit(rung)
    local f, cfg, last = self.rungs[rung], CFG.rung, CFG.motion.hit
    PlaceAt(self.glow, self.fx, cfg.x - 26, cfg.y + (cfg.count - rung) * cfg.step - 24, cfg.w + 52, cfg.h + 48)
    self:_PlayFx(last, function(time)
        local u = time / last
        Flash(f, 0.3 + 0.7 * u)
        self.glow:SetShown(u < 1)
        self.glow:SetAlpha(1 - u)
    end)
end

--- Rundenende: Bei Auszahlung funkelt die Leiter und die Chips gleiten zum Kapital; bei Verlust erlöschen die Stufen von
--- oben nach unten, die Chips gleiten zum Seher und Federn fliegen.
function R:_PlayResult(gs)
    local M, cfg, list = CFG.motion, CFG.pay, {}
    local lost, reached = gs.reason == "LOSS", math.min(gs.roundBest, CFG.rung.count)
    local first = math.max(1, #self.betPile - cfg.max + 1)
    if lost then
        for i = first, #self.betPile do list[#list + 1] = { color = self.betPile[i].color, variant = self.betPile[i].variant, pile = self.betPile[i] } end
    else
        for i, color in ipairs(Chips().Split(gs.return2 / 2, cfg.max)) do list[i] = { color = color, pile = self.betPile[first + i - 1] } end
    end
    local goal = lost and cfg.seer or cfg.money
    for i, chip in ipairs(list) do
        Chips().SetVariant(self.flyers[i], chip.color, chip.variant)
        chip.x = CFG.bowl.x + (chip.pile and chip.pile.x + CFG.bowl.chip / 2 or CFG.bowl.cx)
        chip.y = CFG.bowl.y + (chip.pile and chip.pile.y + CFG.bowl.chip / 2 or CFG.bowl.cy)
    end
    local last = math.max(M.pay + (#list - 1) * M.pay_gap, lost and M.feather or M.twinkle)
    self:_PlayFx(last, function(time)
        for i, chip in ipairs(list) do
            local u, tex = (time - (i - 1) * M.pay_gap) / M.pay, self.flyers[i]
            tex:SetShown(u < 1)
            u = math.max(0, math.min(1, u))
            u = u * u * (3 - 2 * u)
            PlaceAt(tex, self.fx, chip.x + (goal.x - chip.x) * u - cfg.chip / 2, chip.y + (goal.y - chip.y) * u - cfg.chip / 2, cfg.chip, cfg.chip)
        end
        if lost then
            for i = 1, reached do self.rungs[i].lit:SetShown(time < (reached - i + 1) / reached * M.out) end
            local u = time / M.feather
            self.feathers:SetShown(u < 1)
            local size = CFG.feather * (0.45 + 0.55 * math.sin(math.min(1, u) * math.pi / 2))
            PlaceAt(self.feathers, self.fx, cfg.seer.x - size / 2, cfg.seer.y - size / 2, size, size)
            self.feathers:SetAlpha(u < 0.4 and 1 or math.max(0, 1 - u) / 0.6)
        else
            local gap = (M.twinkle - 0.3) / math.max(1, reached - 1)
            for i = 1, reached do Flash(self.rungs[i], (time - (i - 1) * gap) / 0.3) end
        end
    end)
end

-- ── Ablauf ────────────────────────────────────────────────────
function R:OnStateChanged(state) self.state = state end

function R:OnGameStarted()
    self._live, self._phase = false, nil
    self._logo:Hide()
    self.hud:Show()
    self.under:Show()
    self._toggleBtn:SetLabel(L("btn_exit"))
end

function R:OnGameStopped() self:EnterIdleState() end

--- Haltung des Sehers: hängt nur vom letzten Ergebnis ab, nie von der nächsten Karte.
local function MoodFor(gs)
    if TERMINAL[gs.phase] then return gs.net2 > 0 and "nod" or gs.net2 < 0 and "ruffle" or "wait" end
    return gs.phase == "PLAYING" and gs.lastOutcome == "WIN" and "nod" or "wait"
end

local function StateText(gs)
    if gs.phase ~= "PLAYING" then return L("state_" .. string.lower(gs.phase)) end
    local text = L(gs.lastOutcome == "PUSH" and "result_push" or "state_playing")
    return gs.currentCard.rank == "A" and text .. " · " .. L("ace_high") or text
end

function R:RestoreBoard(gs)
    local resolved = self._live and self._phase == "REVEALING" and gs.phase == "PLAYING"
    self:_StopEffects()
    if self._slotMenu then self._slotMenu:Hide() end
    ArcadiaNexus.UI.HideResultDialog(self.field)
    self.state = gs.phase
    self:_SetMood(MoodFor(gs))
    self:_ShowCards(gs)
    self.bowl:Show()
    self:_SyncPile(gs.bet2 / 2)
    self:UpdateHUD(gs)
    if resolved and gs.lastOutcome == "WIN" then self:_PlayHit(math.min(gs.streak, CFG.rung.count))
    elseif resolved and gs.lastOutcome == "PUSH" then self:_Nudge(self.cards.cur) end
    self._phase = gs.phase
    -- Bewegt wird erst ab dem zweiten Stand: Beim Fortsetzen liegt alles sofort am Platz, ein fertiges Ergebnis auch.
    if not TERMINAL[gs.phase] then self._live = true end
end

function R:UpdateHUD(gs)
    local betting, playing, revealing = gs.phase == "BETTING", gs.phase == "PLAYING", gs.phase == "REVEALING"
    self.capitalDisplay:SetText(L("lbl_capital") .. ": " .. Money(gs.chips2))
    self.betDisplay:SetText(L("lbl_bet") .. ": " .. (gs.bet2 > 0 and Money(gs.bet2) or "--"))
    self.stateLabel:SetText(StateText(gs))
    local count = CFG.rung.count
    self:_DrawLadder(gs, math.min(gs.streak, count), not TERMINAL[gs.phase] and math.min(gs.streak + 1, count) or nil)
    for _, b in ipairs(self.chipBtns) do
        b:SetAlpha(betting and 1 or 0.35)
        b:EnableMouse(betting)
    end
    self:_UpdateChipFocus()
    local btns = self.actionBtns
    SetEnabled(btns.lower, playing, not playing and not revealing)
    SetEnabled(btns.higher, playing, not playing and not revealing)
    if betting then
        btns.main:SetLabel(L("btn_draw"))
        SetEnabled(btns.main, gs.bet2 >= 50, gs.bet2 < 50)
    else
        btns.main:SetLabel(gs.streak > 0 and Fill("btn_cashout_amount", Money(gs.payout2)) or L("btn_cashout"))
        SetEnabled(btns.main, playing and gs.streak > 0, gs.streak == 0 or TERMINAL[gs.phase])
    end
end

function R:EnterIdleState()
    self.state, self._live, self._phase = "IDLE", false, nil
    self:_StopEffects()
    ArcadiaNexus.GameLoop.StopAnimation(self.bowl)
    self:_SetMood("wait")
    if self._slotMenu then self._slotMenu:Hide() end
    ArcadiaNexus.UI.HideResultDialog(self.field)
    for _, f in pairs(self.cards) do self._cardPool:Release(f) end
    self.cards, self.betPile = {}, {}
    self.stateLabel:SetText("")
    self:_UpdateChipFocus()
    self.hud:Hide()
    self.under:Hide()
    self._logo:Show()
    self._toggleBtn:SetLabel(L("btn_start"))
end

function R:ShowSlots()
    self:EnterIdleState()
    self._logo:Hide()
    self.state = "SLOT_MENU"
    self._toggleBtn:SetLabel(L("btn_exit"))
    -- Einmal bauen, danach nur zeigen (PLAN_AUDIT_2026-11-22, G-31).
    if not self._slotMenu then
        local S = ArcadiaNexus.HOL_Settings
        self._slotMenu = ArcadiaNexus.UI.CreateSaveSlotMenu({
            parent = self.canvas, maxSlots = S.MAX_SLOTS, L = ArcadiaNexus.GetLocaleTable("HIGHERORLOWER"),
            loadSlot = function(slot) return S:LoadSlot(slot) end,
            deleteSlot = function(slot) return S:DeleteSlot(slot) end,
            canContinue = function(save) return Engine():CanContinueSave(save) end,
            formatInfo = function(save)
                if not Logic():ValidateSave(save) then return L("slot_invalid") end
                return Money(save.chips2) .. " " .. L("lbl_gold") .. " · " .. L("state_" .. string.lower(save.phase))
            end,
            isPaused = function(save) return save.phase ~= "GAMEOVER" end,
            onNewGame = function(slot) return Engine():StartGame({ slot = slot, overwrite = true }) end,
            onContinue = function(slot) return Engine():StartGame({ slot = slot, mode = "continue" }) end,
        })
    end
    self._slotMenu:Show()
end

-- ── Ergebnis ──────────────────────────────────────────────────
function R:ShowResultPending()
    ArcadiaNexus.UI.ShowResultDialog({ parent = self.field, title = L("state_result_pending"), subtitle = L("result_retry"),
        gameId = "HIGHERORLOWER", hideHighscore = true, buttons = {
            { label = L("btn_retry"), onClick = function() Engine():RetryResult() end },
            { label = L("btn_exit"), onClick = function() Engine():SaveAndPause() end },
        } })
end

function R:ShowResult(gs)
    local UI, E = ArcadiaNexus.UI, Engine()
    local loc, awarded, bankrupt = ArcadiaNexus.GetLocaleTable("HIGHERORLOWER"), E._lastResult or {}, gs.phase == "GAMEOVER"
    local function Exit() E:SaveAndPause() end
    local config = { parent = self.field, title = L(bankrupt and "state_gameover" or "result_" .. string.lower(gs.reason)),
        subtitle = L("lbl_bet") .. ": " .. Money(gs.bet2) .. " · " .. L("lbl_pending") .. ": " .. Money(gs.return2)
            .. "\n" .. L("lbl_net") .. ": " .. (gs.net2 > 0 and "+" or "") .. Money(gs.net2)
            .. " · " .. L("lbl_capital") .. ": " .. Money(gs.chips2) .. " " .. L("lbl_gold")
            .. "\n" .. L("lbl_streak") .. ": " .. gs.roundBest,
        gameId = "HIGHERORLOWER", difficulty = gs.difficulty, hideHighscore = true,
        xp = awarded.awardedXP or 0, gold = awarded.awardedGold or 0,
        result = gs.net2 > 0 and "WIN" or gs.net2 < 0 and "LOSS" or "DRAW",
        buttons = bankrupt and UI.ResultDialogButtons.Bankrupt(loc, function() Exit(); R:ShowSlots() end, Exit)
            or UI.ResultDialogButtons.Round(loc, function() E:NewRound() end, Exit),
    }
    self.bowl:Hide()                                         -- der Einsatz ist verloren oder zurück beim Kapital
    if not self._live then UI.ShowResultDialog(config); return end
    -- Gebucht ist schon; der Dialog wartet nur, bis man Leiter, Chips und Reaktion gesehen hat.
    self:_PlayResult(gs)
    local sid = E._sessionId
    guard:After(CFG.motion.result, function()
        if ArcadiaNexus.GameSession:IsSession(E, sid) and E.gameState == gs then UI.ShowResultDialog(config) end
    end)
end

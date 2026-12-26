-- Blackjack – Renderer.lua
-- Salon der Astralen: Tisch, Karten, Chips, Schilder und Knöpfe. Keine Spielregeln. Konzept: docs/GDD/Blackjack/01_GDD.md
-- Karten und Chips kommen aus UI/Core/PlayingCards.lua und CasinoChips.lua. Angezeigt wird immer der Zustand der Engine.

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BJ_Renderer = {}
local R = ArcadiaNexus.BJ_Renderer
local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\Blackjack\\assets\\"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    leave = "SaveAndPause",
}
ArcadiaNexus.RegisterGame({ save = { slots = 1 }, lifecycle = LIFECYCLE,
    id        = "BLACKJACK",
    label     = "Blackjack",
    category  = "KARTEN",
    renderer  = "BJ_Renderer",
    engine    = "BJ_Engine",
    container = "_bjContainer",
    logo      = ASSETS .. "logo\\logo_bj",
    xp        = 10,
})

-- Maße in Spiel-px, Lagen ab der Ecke oben links der Öffnung (560 × 436), y nach unten (01_GDD §3 und §4).
-- cards: Bereich x, y, w einer Hand, Kartengröße cw × ch, Versatz step.
local CFG = {
    field_x = 20, field_y = 36, field_w = 560, field_h = 436,
    frame_w = 620, frame_h = 514, head_y = -14,
    dealer = { x = 224, y = 0, size = 112 },
    shoe   = { x = 364, y = 118, size = 64, shadow = { x = 356, y = 158, w = 84, h = 30 } },   -- steht auf dem Tuch neben der Bank
    guests = { { x = 36, y = 56 }, { x = 468, y = 56 } }, guest_size = 56,
    logo   = { w = 330, h = 293, x = 280, y = 270 },
    cards = {
        dealer  = { x = 194, y = 112, w = 172, cw = 56, ch = 80, step = 34 },
        ai1     = { x = 8,   y = 118, w = 120, cw = 40, ch = 57, step = 20 },
        ai2     = { x = 432, y = 118, w = 120, cw = 40, ch = 57, step = 20 },
        player  = { x = 130, y = 224, w = 300, cw = 64, ch = 92, step = 40 },
        split1  = { x = 12,  y = 224, w = 260, cw = 64, ch = 92, step = 32 },
        split2  = { x = 288, y = 224, w = 260, cw = 64, ch = 92, step = 32 },
    },
    plates = {
        dealer  = { x = 230, y = 196, w = 100, h = 22 },
        ai1     = { x = 8,   y = 179, w = 120, h = 20 },
        ai2     = { x = 432, y = 179, w = 120, h = 20 },
        player  = { x = 210, y = 318, w = 140, h = 22 },
        split1  = { x = 72,  y = 318, w = 140, h = 22 },
        split2  = { x = 348, y = 318, w = 140, h = 22 },
        money   = { x = 400, y = 342, w = 148, h = 48 },
    },
    chips  = { x = 14, y = 344, size = 44, step = 52 },
    bet    = { x = 220, y = 342, w = 172, h = 52, chip = 38, inset = 8, max = 24 },   -- max: höchstens so viele Chips sichtbar
    -- Bewegung in Sekunden (01_GDD §6); alles endet, bevor die Engine den nächsten Schritt macht.
    motion = { deal = 0.22, shift = 0.15, flip = 0.25, chip = 0.22, pay = 0.38, pay_gap = 0.03, sparkle = 0.6, result = 0.6 },
    mouth  = { x = 362, y = 150, w = 28, h = 40 },       -- Schlitz des Schlittens, dort kommen die Karten heraus
    pay    = { dealer = { x = 280, y = 84 }, money = { x = 474, y = 366 }, chip = 32, max = 8 },
    breath = { size = 0.02, t = 3.6 },
    sparkle = 190,
    button = { y = 398, h = 30, w = 120, step = 136, wide = 180 },
    toggle = { w = 144, h = 32 }, dropdown = { w = 120, h = 32 },
}
R.CFG = CFG
local GOLD, CREAM, GRAY, RED = { 1, 0.84, 0.35 }, { 0.94, 0.88, 0.75 }, { 0.6, 0.56, 0.64 }, { 1, 0.45, 0.36 }
local CHIP_STACK = { { "green", 25 }, { "red", 50 }, { "blue", 100 }, { "yellow", 500 } }
local CHIP_VALUE, STACK_X = {}, {}
for i, def in ipairs(CHIP_STACK) do CHIP_VALUE[def[1]], STACK_X[def[1]] = def[2], CFG.chips.x + (i - 1) * CFG.chips.step end
local AREAS = { "dealer", "player", "player2", "ai1", "ai2" }

-- Bilder, die erst später gebraucht werden: beim Aufbau laden, damit sie im Spiel sofort da sind.
local PRELOAD = { "bj_dealer_bow", "bj_dealer_shrug", "bj_fx_glow", "bj_fx_sparkle" }

local guard = ArcadiaNexus.TimerGuard.New()   -- nur für den verzögerten Ergebnisdialog
R.actionBtns = {}
R.betPile = {}   -- gestreute Chips im Einsatzfeld: color, value, variant, x, y; der neueste zuletzt
R.cardFrames = { player = {}, dealer = {}, player2 = {}, ai1 = {}, ai2 = {} }

-- Gemeinsame Bausteine; sie laden nach den Spielen, darum erst beim Aufruf holen.
local function Cards() return ArcadiaNexus.UI.PlayingCards end
local function Chips() return ArcadiaNexus.UI.CasinoChips end
local function Engine() return ArcadiaNexus.BJ_Engine end

local function L(key)
    local tbl = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("BLACKJACK")
    return (tbl and tbl[key]) or key
end
local function Money(units) return ArcadiaNexus.Format.HalfUnits(units) end
local function GetTheme() return ArcadiaNexus.BJ_Settings:Get("theme") end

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
local function SetEnabled(button, yes)
    if yes then button:Enable() else button:Disable() end
    button:SetAlpha(yes and 1 or 0.45)
end

-- ── Aufbau ────────────────────────────────────────────────────
function R:Init()
    if self.frame then return end
    local UI = ArcadiaNexus.UI
    local gamesPanel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = UI.CreateGameViewport(gamesPanel, { outerName = "ArcadiaNexus_BJ_Container", designW = 600, designH = 498 })
    self.frame, self.canvas = viewport.outer, viewport.canvas
    ArcadiaNexus._bjContainer = self.frame
    self.frame:Hide()
    self.frame:SetScript("OnHide", function()
        local outcome = ArcadiaNexus.GameSession:HandleRendererHide("BLACKJACK", Engine(), function(E)
            if E.state ~= "IDLE" then return E:StopGame() end
        end)
        if outcome == "clear" then R:EnterIdleState() end
    end)
    self:_CreateSalon()
    self:_CreateTable()
    self:_CreateButtons()
    self:_CreateControls()
    self:EnterIdleState()
end

function R:_CreateSalon()
    local c = self.canvas
    local field = CreateFrame("Frame", nil, c)
    PlaceAt(field, c, CFG.field_x, CFG.field_y, CFG.field_w, CFG.field_h)
    self.field = field
    for _, name in ipairs(PRELOAD) do PlaceAt(Art(field, "BACKGROUND", name, -8), field, 240, 200, 64, 64) end
    Art(field, "BACKGROUND", "bj_salon", 0):SetAllPoints(field)
    self:_CreateDealer()
    local shoe = CFG.shoe
    local shadow = Art(field, "BORDER", "bj_fx_glow")   -- der weiche Schein, dunkel gefärbt
    shadow:SetVertexColor(0.03, 0.02, 0.08, 0.6)
    PlaceAt(shadow, field, shoe.shadow.x, shoe.shadow.y, shoe.shadow.w, shoe.shadow.h)
    self.shoe, self.shoeShadow = Art(field, "ARTWORK", "bj_shoe", 2), shadow
    PlaceAt(self.shoe, field, shoe.x, shoe.y, shoe.size, shoe.size)
    self.guests = { Art(field, "ARTWORK", "bj_guest_tortollan"), Art(field, "ARTWORK", "bj_guest_sethrak") }
    for i, tex in ipairs(self.guests) do PlaceAt(tex, field, CFG.guests[i].x, CFG.guests[i].y, CFG.guest_size, CFG.guest_size) end
    self._logo = ArcadiaNexus.UI.CreateGameLogo(field, ASSETS .. "logo\\logo_bj", { w = CFG.logo.w, h = CFG.logo.h,
        x = CFG.logo.x - CFG.field_w / 2, y = CFG.field_h / 2 - CFG.logo.y })

    local bf = CreateFrame("Frame", nil, c)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", c, "CENTER", 0, 0)
    bf:SetFrameLevel(field:GetFrameLevel() + 30)
    Art(bf, "ARTWORK", "bj_frame"):SetAllPoints(bf)
    self.stateLabel = Label(bf, 15, GOLD)
    self.stateLabel:SetPoint("CENTER", c, "TOP", 0, CFG.head_y)
end

--- Der Kartengeber steht hinter dem Tisch: unten fest, er wird beim Schweben nur ein wenig höher.
function R:_CreateDealer()
    local cfg = CFG.dealer
    local f = CreateFrame("Frame", nil, self.field)
    PlaceAt(f, self.field, cfg.x, cfg.y, cfg.size, cfg.size)
    f:SetFrameLevel(self.field:GetFrameLevel() + 1)
    f.tex = Art(f, "ARTWORK", "bj_dealer_shuffle")
    f.tex:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
    f.tex:SetSize(cfg.size, cfg.size)
    self.dealer, self._mood = f, "shuffle"
    local time = 0
    ArcadiaNexus.GameLoop.Animate(f, function(dt)
        time = (time + dt) % CFG.breath.t
        f.tex:SetHeight(cfg.size * (1 + CFG.breath.size * (1 - math.cos(time / CFG.breath.t * 2 * math.pi)) / 2))
    end)
end

--- "shuffle" mischt, "bow" verneigt sich (Spieler gewinnt), "shrug" hebt die Hände (Bank gewinnt).
function R:_SetMood(mood)
    if self._mood == mood then return end
    self._mood = mood
    SetArt(self.dealer.tex, "bj_dealer_" .. mood)
end

--- Schild aus bj_plaque: Die Enden behalten ihre Form, gestreckt wird nur die Mitte (beim Kapital auch in der Höhe).
function R:_CreatePlate(name, size)
    local cfg = CFG.plates[name]
    local p = CreateFrame("Frame", nil, self.hud)
    PlaceAt(p, self.field, cfg.x, cfg.y, cfg.w, cfg.h)
    local tall = cfg.h > 33
    local cap = tall and 22 or cfg.h
    local cols = { { 0, 0.25, 0, cap }, { 0.25, 0.75, cap, cfg.w - 2 * cap }, { 0.75, 1, cfg.w - cap, cap } }
    local rows = { { 0, 1, 0, cfg.h } }
    if tall then
        local part = cap * 0.45
        rows = { { 0, 0.45, 0, part }, { 0.45, 0.55, part, cfg.h - 2 * part }, { 0.55, 1, cfg.h - part, part } }
    end
    p.parts = {}
    for _, row in ipairs(rows) do
        for _, col in ipairs(cols) do
            local tex = Art(p, "BACKGROUND", "bj_plaque")
            tex:SetTexCoord(col[1], col[2], row[1], row[2])
            PlaceAt(tex, p, col[3], row[3], col[4], row[4])
            p.parts[#p.parts + 1] = tex
        end
    end
    p.text = Label(p, size, CREAM)
    p.text:SetPoint("CENTER", p, "CENTER", 0, 0)
    return p
end

function R:_CreateTable()
    local field = self.field
    self._cardPool = self._cardPool or Cards().NewPool("Blackjack.Cards")
    self.glow = Art(field, "ARTWORK", "bj_fx_glow", 1)   -- hinter den Karten der aktiven Hand
    self.glow:SetBlendMode("ADD")
    self.glow:SetVertexColor(1, 0.78, 0.36, 0.75)
    self.glow:Hide()
    -- Alles, was nur während einer Partie zu sehen ist
    local hud = CreateFrame("Frame", nil, field)
    hud:SetAllPoints(field)
    hud:SetFrameLevel(field:GetFrameLevel() + 16)
    self.hud = hud
    self.plates = {}
    for _, name in ipairs({ "dealer", "ai1", "ai2", "player", "split1", "split2" }) do
        self.plates[name] = self:_CreatePlate(name, CFG.plates[name].h > 20 and 13 or 11)
    end
    local money = self:_CreatePlate("money", 13)
    self.plates.money, self.capitalDisplay, self.betDisplay = money, money.text, Label(money, 13, CREAM)
    self.capitalDisplay:ClearAllPoints()
    self.capitalDisplay:SetPoint("CENTER", money, "CENTER", 0, 10)
    self.betDisplay:SetPoint("CENTER", money, "CENTER", 0, -10)

    self.chipBtns, self.betChips = {}, {}
    for i, def in ipairs(CHIP_STACK) do
        local color, value = def[1], def[2]
        local b = CreateFrame("Button", nil, hud)
        PlaceAt(b, field, CFG.chips.x + (i - 1) * CFG.chips.step, CFG.chips.y, CFG.chips.size, CFG.chips.size)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints(b)
        Chips().SetVariant(b.tex, color)
        local fs = Label(b, 14, { 1, 1, 1 }, "THICKOUTLINE")
        fs:SetPoint("CENTER", b, "CENTER", 0, 0)
        fs:SetText(tostring(value))
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(_, button)
            local E = Engine()
            if button == "RightButton" then E:RemoveLastBetOfColor(color, value)
            elseif E:SetBet(value) then Chips().SetVariant(b.tex, color) end
        end)
        self.chipBtns[i] = b
    end
    PlaceAt(Art(hud, "BACKGROUND", "bj_betfield"), field, CFG.bet.x, CFG.bet.y, CFG.bet.w, CFG.bet.h)
    self.betField = CreateFrame("Frame", nil, hud)      -- nur die Chips; die Stickerei bleibt immer liegen
    PlaceAt(self.betField, field, CFG.bet.x, CFG.bet.y, CFG.bet.w, CFG.bet.h)
    for i = 1, CFG.bet.max do
        -- Je Ebene gibt es nur 16 Unterebenen (-8 bis 7); der neueste Chip liegt oben.
        local tex = self.betField:CreateTexture(nil, i <= 16 and "ARTWORK" or "OVERLAY", nil, (i - 1) % 16 - 8)
        tex:Hide()
        self.betChips[i] = tex
    end

    -- Chips, die beim Ergebnis fliegen, und das Funkeln bei einem Blackjack
    local fx = CreateFrame("Frame", nil, field)
    fx:SetAllPoints(field)
    fx:SetFrameLevel(field:GetFrameLevel() + 24)
    self.fx, self.flyers = fx, {}
    for i = 1, CFG.pay.max do
        local tex = fx:CreateTexture(nil, "ARTWORK", nil, i - 1)
        tex:Hide()
        self.flyers[i] = tex
    end
    self.sparkle = Art(fx, "OVERLAY", "bj_fx_sparkle")
    self.sparkle:SetBlendMode("ADD")
    self.sparkle:Hide()
end

function R:_CreateButtons()
    local UI = ArcadiaNexus.UI
    local calls = {
        newRound  = function(E) if E.state == "BETTING" then E:StartRound() else E:NewRound() end end,
        hit       = function(E) E:PlayerHit() end,
        stand     = function(E) E:PlayerStand() end,
        double    = function(E) E:PlayerDouble() end,
        split     = function(E) E:PlayerSplit() end,
        insurance = function(E) E:PlayerInsurance() end,
        decline   = function(E) E:DeclineInsurance() end,
    }
    local function Row(keys, w, gap)
        local x = (CFG.field_w - #keys * w - (#keys - 1) * gap) / 2
        for i, key in ipairs(keys) do
            local b = UI.CreateArcadiaButton(self.hud, L(key == "newRound" and "btn_deal" or "btn_" .. key), w, CFG.button.h)
            PlaceAt(b, self.field, x + (i - 1) * (w + gap), CFG.button.y, w, CFG.button.h)
            b:SetScript("OnClick", function() calls[key](Engine()) end)
            b:Hide()
            self.actionBtns[key] = b
        end
    end
    Row({ "newRound" }, CFG.button.wide, 0)
    Row({ "insurance", "decline" }, CFG.button.wide, 16)
    Row({ "hit", "stand", "double", "split" }, CFG.button.w, CFG.button.step - CFG.button.w)
    for _, key in ipairs({ "hit", "stand", "double", "split", "insurance" }) do
        local btn = self.actionBtns[key]
        if btn.SetMotionScriptsWhileDisabled then btn:SetMotionScriptsWhileDisabled(true) end
        btn:HookScript("OnEnter", function(b)
            local E = Engine()
            local gs = E.gameState
            GameTooltip:SetOwner(b, "ANCHOR_TOP")
            GameTooltip:SetText(L("tip_" .. key))
            if gs then
                if key == "double" or key == "split" or key == "insurance" then
                    local cost = key == "insurance" and gs.bet2 / 2 or gs.handBets2[gs.activeHand] or gs.bet2
                    GameTooltip:AddLine(L("lbl_bet") .. ": " .. Money(cost) .. " " .. L("lbl_gold"), 1, 0.82, 0)
                end
                if not E:CanAction(key) then GameTooltip:AddLine(L(E:ActionBlockReason(key)), 1, 0.5, 0.4, true) end
            end
            GameTooltip:Show()
        end)
        btn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
end

function R:_CreateControls()
    local UI, S = ArcadiaNexus.UI, ArcadiaNexus.BJ_Settings
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local anchor = CreateFrame("Frame", nil, bar.frame)
    anchor:SetSize(CFG.dropdown.w, CFG.dropdown.h)
    anchor:SetPoint("CENTER", bar.frame, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._aiDD = UI.CreateSimpleDropdown(anchor, 0, 0, CFG.dropdown.w, "",
        { { key = "0", label = L("ai_0") }, { key = "1", label = L("ai_1") }, { key = "2", label = L("ai_2") } },
        function() return tostring(S:Get("aiCount")) end,
        function(key) Engine():SetAICount(tonumber(key)) end)
    local toggle = UI.CreateArcadiaButton(bar.frame, L("btn_start"), CFG.toggle.w, CFG.toggle.h)
    toggle:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    toggle:SetScript("OnClick", function()
        local E = Engine()
        if R.state == "SLOT_MENU" then R:EnterIdleState()
        elseif E.state == "IDLE" then R:ShowSlots()
        else E:StopGame() end
    end)
    self._toggleBtn = toggle
end

-- ── Karten und Schilder ───────────────────────────────────────
--- Legt die Karten einer Hand aus und bewegt nur den Unterschied zum Tisch. `lying` sind die Frames der schon
--- liegenden Karten (nach Karte); so findet beim Teilen auch die zweite Karte ihren Weg zur neuen Hand.
function R:_ShowHand(area, hand, cfg, shade, lying)
    local PC, M, live = Cards(), CFG.motion, self._live
    local frames, count = {}, hand and #hand or 0
    self.cardFrames[area] = frames
    for i = 1, count do
        local card = hand[i]
        local x, covered = PC.FanX(i, count, cfg.x, cfg.w, cfg.cw, cfg.step), card.hidden and true or false
        local f = lying[card]
        lying[card] = nil
        local new = not f
        if new then f = self._cardPool:Acquire() end
        if not live then
            PC.Put(f, self.field, x, cfg.y, cfg.cw, cfg.ch)
        elseif new then
            PC.Put(f, self.field, CFG.mouth.x, CFG.mouth.y, CFG.mouth.w, CFG.mouth.h)
            PC.Glide(f, x, cfg.y, cfg.cw, cfg.ch, M.deal)
        elseif f._goalX ~= x or f._area ~= area then
            PC.Finish(f)
            PC.Glide(f, x, cfg.y, cfg.cw, cfg.ch, f._area == area and M.shift or M.deal)
        end
        if live and not new and f._covered and not covered then
            PC.Flip(f, M.flip, function() PC.SetFace(f, card) end)
        elseif new or not live or f._covered ~= covered then
            if covered then PC.SetBack(f, GetTheme()) else PC.SetFace(f, card) end
        end
        f._card, f._covered, f._goalX, f._area = card, covered, x, area
        f:SetFrameLevel(self.field:GetFrameLevel() + 1 + math.min(i, 14))
        f._tex:SetVertexColor(shade, shade, shade)
        f:Show()
        frames[i] = f
    end
end

--- Verdeckte Karten nach einem Wechsel der Rückseite in den Einstellungen.
function R:RefreshCardBacks()
    for _, area in ipairs(AREAS) do
        for _, f in ipairs(self.cardFrames[area]) do
            if f._card.hidden then Cards().SetBack(f, GetTheme()) end
        end
    end
end

function R:_SetPlate(name, text, color, active)
    local p = self.plates[name]
    p:SetShown(text ~= nil)
    if not text then return end
    color = color or CREAM
    p.text:SetText(text)
    p.text:SetTextColor(color[1], color[2], color[3])
    local light = active and 1 or 0.78                   -- der Rand der Hand am Zug leuchtet heller
    for _, tex in ipairs(p.parts) do tex:SetVertexColor(light, light, light) end
end

--- Kartenwert; zählt ein Ass als 11, solange die Hand spielt, beide Werte.
local function ValueText(hand, playing)
    local Logic = ArcadiaNexus.BJ_Logic
    local v = Logic:EvalHand(hand)
    if v > 21 then return v .. " " .. L("result_bust"), true end
    if playing and v < 21 and Logic:IsSoftHand(hand) then return (v - 10) .. " / " .. v end
    return tostring(v)
end

--- Weicher Schein hinter der aktiven Hand, so breit wie ihr Fächer.
function R:_PlaceGlow(cfg, count)
    local w = (cfg.cw + (count - 1) * Cards().FanStep(count, cfg.cw, cfg.step, cfg.w)) + 120
    local h = cfg.ch + 110
    PlaceAt(self.glow, self.field, cfg.x + (cfg.w - w) / 2, cfg.y + (cfg.ch - h) / 2, w, h)
    self.glow:Show()
end

function R:UpdateBoard(gs)
    local split = #gs.playerHands == 2
    local playing = gs.phase == "PLAYING"
    local lying = {}
    for _, frames in pairs(self.cardFrames) do
        for _, f in ipairs(frames) do lying[f._card] = f end
    end
    if playing or gs.phase == "BETTING" or gs.phase == "DEALING" then
        self:_SetMood("shuffle")
        self.betField:Show()
    end
    self.glow:Hide()
    for i = 1, 2 do
        local hand, name = gs.playerHands[i], split and "split" .. i or "player"
        local active = playing and not gs.insuranceOpen and gs.activeHand == i
        self:_ShowHand(i == 1 and "player" or "player2", hand, CFG.cards[name], split and playing and not active and 0.6 or 1, lying)
        if active and hand and #hand > 0 then self:_PlaceGlow(CFG.cards[name], #hand) end
        if hand and #hand > 0 then
            local text, bust = ValueText(hand, playing and gs.handStates[i] == "playing")
            self:_SetPlate(name, (active and "> " or "") .. text .. " · " .. Money(gs.handBets2[i] or 0),
                bust and RED or split and playing and not active and GRAY or CREAM, active)
        elseif i == 1 then self:_SetPlate("player") end
    end
    if split then self:_SetPlate("player") else self:_SetPlate("split1"); self:_SetPlate("split2") end

    self:_ShowHand("dealer", gs.dealerHand, CFG.cards.dealer, 1, lying)
    if #gs.dealerHand > 0 then
        local text, bust = ValueText(gs.dealerHand)
        if gs.dealerHand[2] and gs.dealerHand[2].hidden then text = "?" end
        self:_SetPlate("dealer", text, bust and RED or CREAM, gs.phase == "DEALER_TURN")
    else self:_SetPlate("dealer") end

    for i = 1, 2 do
        local name, seated = "ai" .. i, i <= gs.aiCount
        local hand = seated and gs.aiHands[i] or nil
        local turn = gs.phase == "DEALER_TURN" and gs.dealerRevealed and gs.aiTurn == i
        local bust = false
        self:_ShowHand(name, hand, CFG.cards[name], 1, lying)
        if hand and #hand > 0 then
            local text
            text, bust = ValueText(hand)
            self:_SetPlate(name, text .. " · " .. gs.aiBets[i], bust and RED or CREAM, turn)
        else self:_SetPlate(name) end
        local face = self.guests[i]
        if face then
            local light = turn and 1 or 0.82
            face:SetShown(seated)
            face:SetDesaturated(bust and true or false)
            face:SetVertexColor(light, light, light)
        end
    end
    for _, f in pairs(lying) do self._cardPool:Release(f) end
    self.capitalDisplay:SetText(L("lbl_capital") .. ": " .. Money(gs.chips2))
    self:UpdateBetDisplay(gs)
    self:UpdateActionButtons(gs)
end

--- Einsatz aller Hände in halben Chips; vor dem Austeilen der gesetzte Betrag.
local function TotalBet(gs)
    if #gs.handBets2 == 0 then return gs.bet2 end
    local sum = 0
    for _, v in ipairs(gs.handBets2) do sum = sum + v end
    return sum
end

--- Freie Stelle für einen neuen Chip: der von acht Zufallsplätzen, der am weitesten von den letzten Chips liegt.
local function ScatterSpot(pile)
    local cfg = CFG.bet
    local bestX, bestY, best
    for _ = 1, 8 do
        local x, y = math.random(cfg.inset, cfg.w - cfg.chip - cfg.inset), math.random(0, cfg.h - cfg.chip)
        local near = math.huge
        for i = math.max(1, #pile - 7), #pile do
            near = math.min(near, (pile[i].x - x) ^ 2 + (pile[i].y - y) ^ 2)
        end
        if not best or near > best then bestX, bestY, best = x, y, near end
    end
    return bestX, bestY
end

--- Bringt die gestreuten Chips auf den Betrag. Schon liegende Chips bleiben liegen und werden nicht aufgewertet;
--- nur wenn ein Betrag zurückgenommen wird, der so nicht liegt, wird ein größerer Chip gewechselt.
--- Im laufenden Spiel gleiten neue Chips vom Vorrat an ihren Platz.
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
    if glides then
        ArcadiaNexus.GameLoop.Animate(self.betField, function(dt)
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
    local cfg, stack = CFG.bet, CFG.chips
    local first = math.max(0, #self.betPile - cfg.max)   -- bei sehr vielen Chips die neuesten
    for i, tex in ipairs(self.betChips) do
        local chip = self.betPile[first + i]
        tex:SetShown(chip ~= nil)
        if chip then
            local back = (1 - chip.t) ^ 2                -- schnell los, sanft ankommen
            local size = cfg.chip + (stack.size - cfg.chip) * back
            Chips().SetVariant(tex, chip.color, chip.variant)
            PlaceAt(tex, self.betField, chip.x + (STACK_X[chip.color] - cfg.x - chip.x) * back, chip.y + (stack.y - cfg.y - chip.y) * back, size, size)
        end
    end
end

--- Einsatz im Schild und die Chips im Einsatzfeld. Die Chips ergeben zusammen immer den Betrag.
function R:UpdateBetDisplay(gs)
    local total = TotalBet(gs)
    self.betDisplay:SetText(L("lbl_bet") .. ": " .. (total > 0 and Money(total) or "--")
        .. (gs.insurance2 > 0 and " + " .. Money(gs.insurance2) or ""))
    self:_SyncPile(total / 2)
    self:_DrawPile()
end

--- Nur die Knöpfe der Phase sind zu sehen; nicht erlaubte Aktionen bleiben im eigenen Zug sichtbar, aber gesperrt.
function R:UpdateActionButtons(gs)
    local E, btns = Engine(), self.actionBtns
    local betting, result, playing = gs.phase == "BETTING", gs.phase == "ROUND_RESULT", gs.phase == "PLAYING"
    btns.newRound:SetShown(betting or result)
    btns.newRound:SetLabel(L(result and "btn_new_round" or "btn_deal"))
    SetEnabled(btns.newRound, result or gs.bet2 >= 50)
    for _, key in ipairs({ "hit", "stand", "double", "split" }) do
        btns[key]:SetShown(playing and not gs.insuranceOpen)
        SetEnabled(btns[key], E:CanAction(key))
        -- Die kurze Sperre nach einer Aktion (0,15 s) soll die Reihe nicht flackern lassen.
        btns[key]:SetAlpha(ArcadiaNexus.BJ_Logic:CanAction(gs, key) and 1 or 0.45)
    end
    btns.insurance:SetShown(playing and gs.insuranceOpen)
    btns.insurance:SetLabel(string.format(L("btn_insure"), Money(gs.bet2 / 2)))
    SetEnabled(btns.insurance, E:CanAction("insurance"))
    btns.decline:SetShown(playing and gs.insuranceOpen)
    for _, b in ipairs(self.chipBtns) do
        b:SetAlpha(betting and 1 or 0.35)
        b:EnableMouse(betting)
    end
    self._aiDD:SetEnabled(betting or result)
end

function R:OnStateChanged(newState)
    local gs = Engine().gameState
    local text = ""
    if newState == "PLAYING" and gs and gs.insuranceOpen then text = L("state_insurance")
    elseif newState ~= "ROUND_RESULT" and newState ~= "IDLE" then text = L("state_" .. string.lower(newState)) end
    self.stateLabel:SetText(text)
end

-- ── Ablauf ────────────────────────────────────────────────────
--- Bricht den offenen Ergebnisdialog, fliegende Chips und das Funkeln ab.
function R:_StopResult()
    guard:Cancel()
    ArcadiaNexus.GameLoop.StopAnimation(self.fx)
    self.sparkle:Hide()
    for _, tex in ipairs(self.flyers) do tex:Hide() end
end

--- Chips fliegen: bei Gewinn vom Kartengeber zum Kapital, bei Verlust vom Einsatzfeld zum Kartengeber.
--- `hand` ist der Bereich einer Hand mit Blackjack, dort funkelt es.
function R:_PlayResult(net2, hand)
    local M, cfg, list = CFG.motion, CFG.pay, {}
    if net2 > 0 then
        for i, color in ipairs(Chips().Split(net2 / 2, cfg.max)) do
            list[i] = { color = color, from = cfg.dealer, to = cfg.money }
        end
    elseif net2 < 0 then
        for i = math.max(1, #self.betPile - cfg.max + 1), #self.betPile do
            local chip = self.betPile[i]
            list[#list + 1] = { color = chip.color, variant = chip.variant, to = cfg.dealer,
                from = { x = CFG.bet.x + chip.x + CFG.bet.chip / 2, y = CFG.bet.y + chip.y + CFG.bet.chip / 2 } }
        end
    end
    for i, chip in ipairs(list) do Chips().SetVariant(self.flyers[i], chip.color, chip.variant) end
    local time = 0
    local function Draw()
        for i, chip in ipairs(list) do
            local u = (time - (i - 1) * M.pay_gap) / M.pay
            local tex = self.flyers[i]
            tex:SetShown(u < 1 and (u >= 0 or net2 < 0))
            u = math.max(0, math.min(1, u))
            u = u * u * (3 - 2 * u)
            PlaceAt(tex, self.fx, chip.from.x + (chip.to.x - chip.from.x) * u - cfg.chip / 2,
                chip.from.y + (chip.to.y - chip.from.y) * u - cfg.chip / 2, cfg.chip, cfg.chip)
        end
        local u = time / M.sparkle
        self.sparkle:SetShown(hand ~= nil and u < 1)
        if hand and u < 1 then
            local size = CFG.sparkle * (0.4 + 0.6 * math.sin(u * math.pi / 2))
            PlaceAt(self.sparkle, self.fx, hand.x + (hand.w - size) / 2, hand.y + (hand.ch - size) / 2, size, size)
            self.sparkle:SetAlpha(u < 0.4 and 1 or (1 - u) / 0.6)
        end
    end
    local last = math.max(hand and M.sparkle or 0, #list > 0 and M.pay + (#list - 1) * M.pay_gap or 0)
    Draw()
    ArcadiaNexus.GameLoop.Animate(self.fx, function(dt)
        time = time + dt
        Draw()
        if time >= last then return false end
    end)
end

function R:OnGameStarted()
    self._live = false
    self:_StopResult()
    ArcadiaNexus.UI.HideResultDialog(self.field)
    self._logo:Hide()
    self.shoe:Show(); self.shoeShadow:Show()
    self.hud:Show()
    self._toggleBtn:SetLabel(L("btn_exit"))
    self._aiDD:RefreshDisplay()
end

function R:OnGameStopped() self:EnterIdleState() end

function R:OnNewRound()
    self:_StopResult()
    ArcadiaNexus.UI.HideResultDialog(self.field)
end

function R:RestoreBoard(gs)
    if self._slotMenu then self._slotMenu:Hide() end
    self.state = gs.phase
    self:OnStateChanged(gs.phase)
    self:UpdateBoard(gs)
    -- Bewegt wird erst ab dem zweiten Stand: Beim Fortsetzen liegt alles sofort am Platz, ein fertiges Ergebnis auch.
    if gs.phase == "BETTING" or gs.phase == "DEALING" or gs.phase == "PLAYING" or gs.phase == "DEALER_TURN" then self._live = true end
end

function R:EnterIdleState()
    self.state, self._live = "IDLE", false
    self:_StopResult()
    ArcadiaNexus.GameLoop.StopAnimation(self.betField)
    self:_SetMood("shuffle")
    self.glow:Hide()
    if self._slotMenu then self._slotMenu:Hide() end
    ArcadiaNexus.UI.HideResultDialog(self.field)
    for area, frames in pairs(self.cardFrames) do
        for _, f in ipairs(frames) do self._cardPool:Release(f) end
        self.cardFrames[area] = {}
    end
    self.betPile = {}
    self.stateLabel:SetText("")
    self.hud:Hide()
    for _, face in ipairs(self.guests) do face:Hide() end
    self.shoe:Hide(); self.shoeShadow:Hide()             -- dort liegt das Logo
    self._logo:Show()
    self._aiDD:SetEnabled(true)
    self._toggleBtn:SetLabel(L("btn_start"))
end

function R:ShowSlots()
    self:EnterIdleState()
    self._logo:Hide()
    self.state="SLOT_MENU"
    self._toggleBtn:SetLabel(L("btn_exit"))
    local S,A=ArcadiaNexus.BJ_Settings,ArcadiaNexus
    local loc=A.GetLocaleTable("BLACKJACK")
    -- Einmal bauen, danach nur zeigen (Show frischt auf); vorher entstand bei jedem Öffnen ein neuer Frame-Baum
    -- (PLAN_AUDIT_2026-11-22, G-31).
    if not self._slotMenu then self._slotMenu= A.UI.CreateSaveSlotMenu({
        parent=self.canvas,maxSlots=S.MAX_SLOTS,L=loc,
        loadSlot=function(slot) return S:LoadSlot(slot) end,
        deleteSlot=function(slot) S:DeleteSlot(slot) end,
        canContinue=function(save) return A.BJ_Engine:CanContinueSave(save) end,
        formatInfo=function(save)
            if not A.BJ_Logic:ValidateSave(save) then return loc.slot_invalid end
            return A.Format.HalfUnits(save.chips2).." "..loc.lbl_gold.." · "..loc["state_"..string.lower(save.phase)]
        end,
        isPaused=function(save) return save.phase~="GAMEOVER" end,
        onNewGame=function(slot) A.BJ_Engine:StartGame({slot=slot,overwrite=true}) end,
        onContinue=function(slot) A.BJ_Engine:StartGame({slot=slot,mode="continue"}) end,
    }) end
    self._slotMenu:Show()
end

-- ── Round Result Overlay ──────────────────────────────────────
function R:ShowRoundResult(gs,results,bankrupt)
    if not self.field then return end
    local UI=ArcadiaNexus.UI; local loc=ArcadiaNexus.GetLocaleTable("BLACKJACK")
    local result=gs.net2>0 and "WIN" or gs.net2<0 and "LOSS" or "DRAW"
    local lines={}
    local function money(v) return ArcadiaNexus.Format.HalfUnits(v).." "..L("lbl_gold") end
    for i,r in ipairs(results) do
        lines[#lines+1]=L("lbl_player").." "..i..": "..L("result_"..r.result).." · "..L("lbl_bet").." "..money(r.bet2)
            .." · "..L("lbl_return").." "..money(r.return2).." · "..L("lbl_net").." "..money(r.net2)
    end
    lines[#lines+1]=L("btn_insurance")..": "..L("lbl_bet").." "..money(gs.insurance2).." · "..L("lbl_return").." "..money(gs.insuranceReturn2)
    lines[#lines+1]=L("lbl_net")..": "..money(gs.net2)
    self._lastRoundLines=lines
    local data=ArcadiaNexus.BJ_Engine._lastResult or {}
    local buttons
    if bankrupt then
        buttons=UI.ResultDialogButtons.Bankrupt(loc,
            function() ArcadiaNexus.BJ_Engine:SaveAndPause(); R:ShowSlots() end,
            function() ArcadiaNexus.BJ_Engine:SaveAndPause() end)
    else
        buttons=UI.ResultDialogButtons.Round(loc,
            function() UI.HideResultDialog(R.field); ArcadiaNexus.BJ_Engine:NewRound() end,
            function() ArcadiaNexus.BJ_Engine:SaveAndPause() end)
    end
    local config={parent=self.field,title=L(bankrupt and "state_gameover" or result=="WIN" and "result_win" or result=="LOSS" and "result_lose" or "result_push"),
        titleColor=result=="WIN" and {0.3,0.9,0.3} or result=="LOSS" and {0.9,0.3,0.3} or {0.8,0.8,0.5},
        subtitle=L("lbl_capital")..": "..money(gs.chips2)..(bankrupt and (" · "..L("below_minimum")) or ""),gameId="BLACKJACK",difficulty="table",hideHighscore=true,
        result=result,lines=lines,xp=data.awardedXP or 0,gold=data.awardedGold or 0,
        buttons=buttons}
    self:_StopResult()
    self:_SetMood(result=="WIN" and "bow" or result=="LOSS" and "shrug" or "shuffle")
    self.betField:SetShown(result~="LOSS")
    if not self._live then UI.ShowResultDialog(config); return end
    -- Gebucht ist schon; der Dialog wartet nur, bis man Chips und Reaktion gesehen hat (BJ4).
    local natural
    for i,r in ipairs(results) do
        if r.result=="blackjack" then natural=CFG.cards[#results==2 and "split"..i or "player"] end
    end
    self:_PlayResult(gs.net2,natural)
    local E=ArcadiaNexus.BJ_Engine; local sid=E._sessionId
    guard:After(CFG.motion.result,function()
        if ArcadiaNexus.GameSession:IsSession(E,sid) and E.gameState==gs then UI.ShowResultDialog(config) end
    end)
end

function R:ShowGameOver(gs)
    self:ShowRoundResult(gs,gs.results,true)
end

function R:ShowResultPending(gs)
    self:_StopResult()
    local UI=ArcadiaNexus.UI
    UI.ShowResultDialog({parent=self.field,title=L("state_result_pending"),subtitle=L("result_retry"),
        gameId="BLACKJACK",hideHighscore=true,buttons={
            {label=L("btn_retry"),onClick=function() ArcadiaNexus.BJ_Engine:RetryResult() end},
            {label=L("btn_exit"),onClick=function() ArcadiaNexus.BJ_Engine:SaveAndPause() end},
        }})
end

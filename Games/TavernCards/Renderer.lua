-- Tavern Cards – Renderer.lua
-- Schenke in Gilneas: Tisch, Gäste, Karten, Schilder und Knöpfe. Keine Spielregeln. Konzept: docs/GDD/TavernCards/01_GDD.md
-- UpdateBoard vergleicht den neuen Stand mit dem zuletzt gezeigten und bewegt nur den Unterschied; das gilt für Solo und
-- Mehrspieler gleich. Gleiten und Umdrehen kommen aus UI/Core/PlayingCards.lua, die Kartenbilder aus Cards.lua.

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.TC_Renderer = {}
local R = ArcadiaNexus.TC_Renderer
local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\TavernCards\\assets\\"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    leave = "SaveAndPause",
}
ArcadiaNexus.RegisterGame({ save = { slots = 3 }, lifecycle = LIFECYCLE,
    id        = "TAVERNCARDS",
    label     = "Tavern Cards",
    category  = "KARTEN",
    renderer  = "TC_Renderer",
    engine    = "TC_Engine",
    container = "_tcContainer",
    matchSeats = 4,
    matchProto = ArcadiaNexus.TC_Logic.GAME_PROTO,
    logo      = ASSETS .. "logo\\tc_logo",
    xp        = 10,
})

-- Maße in Spiel-px, Lagen ab der Ecke oben links der Öffnung (560 × 436), y nach unten (01_GDD §3, bau_vorlagen.py).
-- Ein Platz: plate ist die Tafel im Tischbild, sign das Schild, cards die kleinen Rückseiten.
local CFG = {
    field_x = 20, field_y = 36, field_w = 560, field_h = 436,
    frame_w = 620, frame_h = 514, head_y = -14,
    logo   = { w = 384, h = 256, x = 280, y = 188 },
    seats  = {
        top   = { plate = { x = 238, y = 4 },   sign = { x = 328, y = 8, w = 108, h = 34 },   cards = { x = 328, y = 46 } },
        left  = { plate = { x = 8, y = 84 },    sign = { x = 8, y = 172, w = 108, h = 34 },   cards = { x = 8, y = 208 } },
        right = { plate = { x = 468, y = 84 },  sign = { x = 444, y = 172, w = 108, h = 34 }, cards = { x = 444, y = 208 } },
        own   = { plate = { x = 8, y = 290 },   sign = { x = 8, y = 376, w = 84, h = 18 } },
    },
    plate = 84, rim = 4, guest = 80,
    small = { w = 26, h = 38, area = 108, step = 17, max = 16 },
    round  = { x = 8, y = 8, w = 150, h = 40 },
    card_w = 64, card_h = 94,
    stock  = { x = 184, y = 104, label = 201 },
    pile   = { x = 268, y = 94, w = 84, h = 112, dx = 8, dy = 6, turn = 7, max = 3 },
    sign   = { x = 364, y = 106, size = 52 },
    penalty = { x = 364, y = 166, w = 52, h = 30 },
    arrows = { { x = 124, y = 92 }, { x = 372, y = 92 }, w = 64, h = 136 },   -- links aufwärts, rechts abwärts
    hand   = { x = 100, y = 246, w = 452, h = 142, step = 44, row = 42, one = 16, lift = 6 },
    hover  = { scale = 1.4, lift = 8 },
    mark   = { x = 3, y = 4, size = 15, sign_y = 21, sign = 14 },
    button = { y = 398, h = 30 },
    buttons = {
        forfeit = { x = 8, w = 100 }, rules = { x = 452, w = 100 },
        draw = { x = 220, w = 120 }, pass = { x = 220, w = 120 }, uno = { x = 220, w = 120 }, catch = { x = 220, w = 120 },
        challenge = { x = 166, w = 110 }, accept = { x = 284, w = 110 },
        GREEN = { x = 116, w = 103 }, BLUE = { x = 227, w = 103 }, RED = { x = 338, w = 103 }, YELLOW = { x = 449, w = 103 },
    },
    bell   = { x = 350, y = 397, size = 32, icon = 20, time = 3 },
    -- Bewegung in Sekunden (01_GDD §8). Karten einer Strafe kommen nacheinander an, zusammen in höchstens draw_max.
    motion = { play = 0.25, draw = 0.25, draw_gap = 0.05, draw_max = 0.6, shift = 0.15, turn = 0.3, pop = 0.25, shine = 1.1,
        event = 1.5, result = 0.6, spark = 0.6 },
    guest_fx = { bob = 0.02, bob_t = 1.4, hop = 9, hop_t = 0.6, shake = 3, shake_t = 0.5, skip_t = 0.9 },
    glow = 124, spark = 150,
    toggle = { w = 144, h = 32 }, dropdown = { w = 110, h = 32, ai = 80, gap = 10 },
}
R.CFG = CFG
local GOLD, CREAM = { 1, 0.84, 0.35 }, { 0.94, 0.88, 0.75 }
local SIGN = { RED = "tc_sign_flame", BLUE = "tc_sign_wave", GREEN = "tc_sign_leaf", YELLOW = "tc_sign_sun" }
local MARK_RGB = { RED = { 0.72, 0.2, 0.17 }, BLUE = { 0.17, 0.36, 0.7 }, GREEN = { 0.18, 0.5, 0.22 }, YELLOW = { 0.75, 0.54, 0.11 },
    WILD = { 0.16, 0.15, 0.19 } }
local MARK_TEXT, MARK_ART = { DRAW2 = "+2", WILD4 = "+4" }, { SKIP = "tc_mark_skip", REVERSE = "tc_mark_reverse", WILD = "tc_mark_wild" }
local COLORS = { "GREEN", "BLUE", "RED", "YELLOW" }
local COLOR_RANK = { GREEN = 1, BLUE = 2, RED = 3, YELLOW = 4, WILD = 5 }
local TYPE_RANK = { NUMBER = 0, SKIP = 10, REVERSE = 11, DRAW2 = 12, WILD = 13, WILD4 = 14 }
-- Der nächste Spieler im Uhrzeigersinn sitzt links, dann oben, dann rechts.
local SEATING = { [2] = { "top" }, [3] = { "left", "right" }, [4] = { "left", "top", "right" } }
local PLACES = { "top", "left", "right", "own" }
local LEVEL = { stock = 2, seats = 2, pile = 4, sign = 8, hud = 9, hand = 10, hover = 64, fly = 66, fx = 70, border = 80 }
local REACTIONS = { hop = CFG.guest_fx.hop_t, shake = CFG.guest_fx.shake_t, skipped = CFG.guest_fx.skip_t }
local PHASE_BUTTONS = { "draw", "pass", "uno", "catch", "challenge", "accept", "GREEN", "BLUE", "RED", "YELLOW" }

local guard = ArcadiaNexus.TimerGuard.New()   -- verzögerter Ergebnisdialog und die Ereigniszeile
R.state = "IDLE"
R.hand, R.pile, R.flyers = {}, {}, {}

-- Gemeinsamer Baustein; er lädt nach den Spielen, darum erst beim Aufruf holen.
local function PC() return ArcadiaNexus.UI.PlayingCards end
local function Engine() return ArcadiaNexus.TC_Engine end
local function L(key)
    local tbl = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("TAVERNCARDS")
    return (tbl and tbl[key]) or key
end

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
local function CountText(n) return n == 1 and L("lbl_card_one") or string.format(L("lbl_card_count"), n) end

-- ── Aufbau ────────────────────────────────────────────────────
function R:Init()
    if self.frame then return end
    local UI = ArcadiaNexus.UI
    local panel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not panel then return end
    local viewport = UI.CreateGameViewport(panel, { outerName = "ArcadiaNexus_TC_Container", designW = 600, designH = 498 })
    self.frame, self.canvas = viewport.outer, viewport.canvas
    ArcadiaNexus._tcContainer = self.frame
    self.frame:Hide()
    self.frame:SetScript("OnShow", function() R:_UpdateControlsBar() end)
    self.frame:SetScript("OnHide", function()
        if ArcadiaNexus.MatchShell and ArcadiaNexus.MatchShell._reparenting then return end
        R._live = false                                  -- beim Wiedereinstieg liegt alles sofort am Platz
        ArcadiaNexus.GameSession:HandleRendererHide("TAVERNCARDS", Engine(), function(E)
            if E.mode ~= "hotseat" and (E.state == "PLAYING" or E.state == "LOBBY" or E.state == "FINISHED" or E.state == "DEALING") then
                E:HideView()
            elseif E.state == "PLAYING" or E.state == "DEALING" then
                E:SaveAndPause()
            elseif E.state ~= "IDLE" then
                E:StopGame()
            end
        end)
    end)
    self:_CreateTavern()
    self:_CreateTable()
    self:_CreateSeats()
    self:_CreateHud()
    self:_CreateControls()
    self:_CreateSlotMenu()
    self:EnterIdleState()
end

function R:_CreateTavern()
    local c = self.canvas
    local field = CreateFrame("Frame", nil, c)
    PlaceAt(field, c, CFG.field_x, CFG.field_y, CFG.field_w, CFG.field_h)
    self.field = field
    -- Bilder, die erst später gebraucht werden: hinter dem Tisch laden, damit sie im Spiel sofort da sind.
    local preload = { "tc_fx_spark", "tc_mark_skip", "tc_mark_reverse", "tc_mark_wild" }
    for _, color in ipairs(COLORS) do preload[#preload + 1] = SIGN[color] end
    for _, key in ipairs(ArcadiaNexus.TC_Guests.LIST) do preload[#preload + 1] = "tc_guest_" .. key end
    for _, name in ipairs(preload) do PlaceAt(Art(field, "BACKGROUND", name, -8), field, 240, 200, 64, 64) end
    Art(field, "BACKGROUND", "tc_tavern", 0):SetAllPoints(field)
    self.logo = ArcadiaNexus.UI.CreateGameLogo(field, ASSETS .. "logo\\tc_logo", { w = CFG.logo.w, h = CFG.logo.h,
        x = CFG.logo.x - CFG.field_w / 2, y = CFG.field_h / 2 - CFG.logo.y })

    -- Alles, was nur während einer Partie zu sehen ist.
    local board = CreateFrame("Frame", nil, field)
    board:SetAllPoints(field)
    board:Hide()
    self.board = board

    local bf = CreateFrame("Frame", nil, c)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", c, "CENTER", 0, 0)
    bf:SetFrameLevel(field:GetFrameLevel() + LEVEL.border)
    Art(bf, "ARTWORK", "tc_frame"):SetAllPoints(bf)
    self.head = Label(bf, 15, GOLD)
    self.head:SetPoint("CENTER", c, "TOP", 0, CFG.head_y)
end

--- Eigene Ebene auf dem Tisch, so groß wie die Öffnung.
function R:_Layer(level)
    local f = CreateFrame("Frame", nil, self.board)
    f:SetAllPoints(self.field)
    f:SetFrameLevel(self.field:GetFrameLevel() + level)
    return f
end

function R:_CreateTable()
    local field, board = self.field, self.board
    self.arrows = {}
    for i, at in ipairs(CFG.arrows) do
        local tex = Art(board, "BACKGROUND", "tc_arrow", 1)
        PlaceAt(tex, field, at.x, at.y, CFG.arrows.w, CFG.arrows.h)
        self.arrows[i] = tex
    end
    self:_SetDirection(1)

    local stock = CreateFrame("Button", nil, board)
    PlaceAt(stock, field, CFG.stock.x, CFG.stock.y, CFG.card_w, CFG.card_h)
    stock:SetFrameLevel(field:GetFrameLevel() + LEVEL.stock)
    stock.layers = {}
    for i = 1, 3 do
        local tex = stock:CreateTexture(nil, "ARTWORK", nil, i)
        PlaceAt(tex, stock, (3 - i) * 2, (i - 3) * 2, CFG.card_w, CFG.card_h)
        stock.layers[i] = tex
    end
    stock:SetScript("OnClick", function() Engine():PlayerDraw(false) end)
    self.stock = stock
    self.stockLabel = Label(board, 11, CREAM, "OUTLINE")
    self.stockLabel:SetPoint("TOP", field, "TOPLEFT", CFG.stock.x + CFG.card_w / 2, -CFG.stock.label)

    local sign = self:_Layer(LEVEL.sign)
    self.colorSign = sign:CreateTexture(nil, "ARTWORK")
    self.signFrame = sign

    self.cardPool = PC().NewPool("TavernCards.Cards")
    self.handPool = self:_NewHandPool()
    self.fx = self:_Layer(LEVEL.fx)
    self.spark = Art(self.fx, "OVERLAY", "tc_fx_spark")
    self.spark:SetBlendMode("ADD")
    self.spark:Hide()
end

--- Handkarten: Bild, zwei Marken am linken Rand und ein Schein für gerade gezogene Karten.
function R:_NewHandPool()
    return ArcadiaNexus.UI.FramePool.New({
        name = "TavernCards.Hand",
        create = function(poolParent)
            local f = PC().Attach(CreateFrame("Button", nil, poolParent))
            f._home = poolParent
            f._edge = f:CreateTexture(nil, "OVERLAY", nil, 0)
            f._edge:SetColorTexture(0.95, 0.9, 0.78)
            f._ground = f:CreateTexture(nil, "OVERLAY", nil, 1)
            f._mark = f:CreateTexture(nil, "OVERLAY", nil, 2)
            f._sign = f:CreateTexture(nil, "OVERLAY", nil, 2)
            f._text = Label(f, 11, { 1, 1, 1 }, "OUTLINE")
            f._shine = Art(f, "OVERLAY", "tc_fx_glow", 3)
            f._shine:SetBlendMode("ADD")
            f._shine:SetVertexColor(1, 0.85, 0.45)
            f._shine:SetAllPoints(f)
            f:SetScript("OnClick", function(self) if self._playable then Engine():PlayerPlayCard(self._index, nil) end end)
            f:SetScript("OnEnter", function(self) R:_Hover(self, true) end)
            f:SetScript("OnLeave", function(self) R:_Hover(self, false) end)
            f:Hide()
            return f
        end,
        onRelease = function(f)
            f._on = nil
            PC().Stop(f)
            f:Hide(); f:ClearAllPoints()
            f._card, f._key, f._playable, f._index, f._spot, f._glow, f._hover, f._shaded = nil, nil, nil, nil, nil, nil, nil, nil
            f:SetParent(f._home)
        end,
    })
end

function R:_CreateSeats()
    local field = self.field
    self.seats = {}
    for _, place in ipairs(PLACES) do
        local cfg = CFG.seats[place]
        local s = CreateFrame("Frame", nil, self.board)
        PlaceAt(s, field, cfg.plate.x, cfg.plate.y, CFG.plate, CFG.plate)
        s:SetFrameLevel(field:GetFrameLevel() + LEVEL.seats)
        s.glow = Art(s, "BACKGROUND", "tc_fx_glow")
        s.glow:SetBlendMode("ADD")
        s.glow:SetVertexColor(1, 0.78, 0.36, 0.85)
        PlaceAt(s.glow, s, (CFG.plate - CFG.glow) / 2, (CFG.plate - CFG.glow) / 2, CFG.glow, CFG.glow)
        s.guest = s:CreateTexture(nil, "ARTWORK")
        s.sign = self:_CreatePlate(cfg.sign, place == "own" and 10 or 11, place ~= "own")
        s.backs = {}
        if cfg.cards then
            for i = 1, CFG.small.max do
                local tex = s:CreateTexture(nil, "ARTWORK", nil, i - 9)   -- je Ebene gibt es 16 Unterebenen (-8 bis 7)
                tex:Hide()
                s.backs[i] = tex
            end
        end
        s.place, s.time = place, 0
        self.seats[place] = s
    end
end

--- Schild aus tc_plaque: Die Enden behalten ihre Form, gestreckt wird nur die Mitte.
function R:_CreatePlate(cfg, size, two)
    local p = self:_Layer(LEVEL.hud)
    PlaceAt(p, self.field, cfg.x, cfg.y, cfg.w, cfg.h)
    local cap = math.min(cfg.h, cfg.w * 0.4)            -- eine Mitte ohne Breite zeigte der Client in voller Bildgröße
    p.parts = {}
    for i, col in ipairs({ { 0, 0.25, 0, cap }, { 0.25, 0.75, cap, cfg.w - 2 * cap }, { 0.75, 1, cfg.w - cap, cap } }) do
        local tex = Art(p, "BACKGROUND", "tc_plaque")
        tex:SetTexCoord(col[1], col[2], 0, 1)
        PlaceAt(tex, p, col[3], 0, col[4], cfg.h)
        p.parts[i] = tex
    end
    p.lines = {}
    for i = 1, two and 2 or 1 do
        local fs = Label(p, size, CREAM)
        fs:SetWidth(cfg.w - 10)                          -- zu lange Namen kürzt der Client mit Punkten
        fs:SetPoint("CENTER", p, "CENTER", 0, two and (i == 1 and 1 or -1) * cfg.h * 0.18 or 0)
        p.lines[i] = fs
    end
    return p
end

function R:_CreateHud()
    local UI, field = ArcadiaNexus.UI, self.field
    self.roundPlate = self:_CreatePlate(CFG.round, 11, true)
    self.penaltyPlate = self:_CreatePlate(CFG.penalty, 16)
    self.penaltyPlate.lines[1]:SetTextColor(1, 0.55, 0.4)

    local hud = self:_Layer(LEVEL.hud)
    self.hud, self.buttons = hud, {}
    local calls = {
        forfeit   = function(E) E:RequestForfeit() end,
        rules     = function() end,
        draw      = function(E) E:PlayerDraw(false) end,
        pass      = function(E) E:PlayerPassAfterDraw() end,
        uno       = function(E) E:PlayerCallUno() end,
        catch     = function(E) E:PlayerCatchUno() end,
        challenge = function(E) E:PlayerChallengeWild4() end,
        accept    = function(E) E:PlayerAcceptWild4() end,
    }
    local tips = { draw = "tip_draw", pass = "tip_pass", uno = "tip_uno", catch = "tip_catch", challenge = "guide_stack_challenge",
        accept = "tip_accept", forfeit = "confirm_forfeit_body" }
    for key, at in pairs(CFG.buttons) do
        local color = SIGN[key]
        local b = UI.CreateArcadiaButton(hud, L(color and "color_" .. key or key == "rules" and "box_rules" or "btn_" .. key), at.w, CFG.button.h)
        PlaceAt(b, field, at.x, CFG.button.y, at.w, CFG.button.h)
        b:SetScript("OnClick", function() if color then Engine():PlayerPickColor(key) else calls[key](Engine()) end end)
        if color then
            b.sign = Art(b, "OVERLAY", color, 7)
            PlaceAt(b.sign, b, 7, 5, 20, 20)
        end
        b:HookScript("OnEnter", function(frame)
            if key == "rules" then R:ShowRulesTooltip(frame) end
            if not tips[key] or not GameTooltip then return end
            GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
            GameTooltip:SetText(L(tips[key]), 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        b:Hide()
        self.buttons[key] = b
    end

    -- Glocke neben „Letzte Runde!“; der Ring darum läuft in drei Sekunden ab.
    local bell = CreateFrame("Frame", nil, hud)
    PlaceAt(bell, field, CFG.bell.x, CFG.bell.y, CFG.bell.size, CFG.bell.size)
    bell.icon = Art(bell, "ARTWORK", "tc_bell")
    bell.icon:SetPoint("CENTER", bell, "CENTER", 0, 0)
    bell.icon:SetSize(CFG.bell.icon, CFG.bell.icon)
    local ring = CreateFrame("Cooldown", nil, bell, "CooldownFrameTemplate")
    ring:SetAllPoints(bell)
    ring:SetSwipeTexture(ASSETS .. "tc_ring")
    ring:SetSwipeColor(1, 0.72, 0.25, 1)
    ring:SetDrawEdge(false)
    ring:SetDrawBling(false)
    ring:SetHideCountdownNumbers(true)
    ring.noCooldownCount = true                          -- keine Zahlen von Zusatz-Addons
    bell.ring = ring
    bell:Hide()
    self.bell = bell
end

function R:_CreateControls()
    local UI, S = ArcadiaNexus.UI, ArcadiaNexus.TC_Settings
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cfg = CFG.dropdown
    local function Dropdown(parent, w, key, options, read, write)
        local anchor = CreateFrame("Frame", nil, parent)
        anchor:SetSize(w, cfg.h)
        return anchor, UI.CreateSimpleDropdown(anchor, 0, 0, w, "", options,
            function() return read(S:Get(key)) end, function(value) S:Set(key, write(value)) end)
    end
    local function Same(value) return value end
    local pair = CreateFrame("Frame", nil, bar.frame)
    pair:SetSize(cfg.w + cfg.gap + cfg.ai, cfg.h)
    pair:SetPoint("CENTER", bar.frame, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    local diff, ai, mode
    diff, self._diffDD = Dropdown(pair, cfg.w, "difficulty", { { key = "easy", label = L("diff_easy") },
        { key = "normal", label = L("diff_normal") }, { key = "hard", label = L("diff_hard") } }, Same, Same)
    diff:SetPoint("LEFT", pair, "LEFT", 0, 0)
    ai, self._aiDD = Dropdown(pair, cfg.ai, "aiCount", { { key = "1", label = L("ai_1") }, { key = "2", label = L("ai_2") },
        { key = "3", label = L("ai_3") } }, tostring, tonumber)
    ai:SetPoint("RIGHT", pair, "RIGHT", 0, 0)
    mode, self._modeDD = Dropdown(bar.frame, cfg.w, "gameMode", { { key = "single", label = L("mode_single") },
        { key = "multi", label = L("mode_multi") } }, Same, Same)
    mode:SetPoint("CENTER", bar.frame, "CENTER", bar.segX[3], bar.y.dropdownOfs)
    self._ddPair, self._ddMode = pair, mode

    local start = UI.CreateArcadiaButton(bar.frame, L("btn_start"), CFG.toggle.w, CFG.toggle.h)
    start:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    start:SetScript("OnClick", function()
        local E = Engine()
        if R._menuOpen then R:EnterIdleState()
        elseif E.state ~= "IDLE" then E:StopGame()
        else R:EnterSlotMenu() end
    end)
    self._startBtn = start
end

function R:_CreateSlotMenu()
    local S = ArcadiaNexus.TC_Settings
    self._slotMenu = ArcadiaNexus.UI.CreateSaveSlotMenu({
        parent = self.canvas, maxSlots = 3, L = ArcadiaNexus.GetLocaleTable("TAVERNCARDS"), title = L("game_title"),
        prepare = function() S:CleanSlots() end,
        loadSlot = function(slot) return S:LoadSlot(slot) end,
        deleteSlot = function(slot) S:DeleteSlot(slot) end,
        canContinue = function(save) return Engine():CanContinueSave(save) end,
        isPaused = function(save) return Engine():CanContinueSave(save) end,
        formatInfo = function(save)
            if not ArcadiaNexus.TC_Logic:ValidateSave(save) then return L("slot_unavailable") end
            return L("diff_" .. save.difficulty) .. " · " .. L("mode_" .. save.gameMode) .. " · " .. L("lbl_round") .. " "
                .. tostring(save.roundNumber) .. (save.phase == "FINISHED" and " · " .. L("slot_completed") or "")
        end,
        onNewGame = function(slot) Engine():StartGame({ slot = slot, overwrite = true }) end,
        onContinue = function(slot) Engine():StartGame({ slot = slot, mode = "continue" }) end,
    })
end

-- ── Handkarten ────────────────────────────────────────────────
--- Lage der Karte `i` von `n`: x, y und wie viel von ihr frei bleibt. Bis 16 Karten eine Reihe, sonst zwei; die hintere liegt höher.
function R.HandSpot(i, n)
    local cfg = CFG.hand
    local y, rear = cfg.y + cfg.h - CFG.card_h, false
    if n > cfg.one then
        local back = math.ceil(n / 2)
        rear = i <= back
        if rear then y, n = y - cfg.row, back else i, n = i - back, n - back end
    end
    local x = PC().FanX(i, n, cfg.x, cfg.w, CFG.card_w, cfg.step)
    return x, y, i == n and CFG.card_w or PC().FanStep(n, CFG.card_w, cfg.step, cfg.w), rear and cfg.row or CFG.card_h
end

--- Reihenfolge der Anzeige: nach Farbe und Wert. Liefert die Plätze im Spielstand (handIndex).
function R.SortedHand(hand)
    local order = {}
    for i = 1, #hand do order[i] = i end
    table.sort(order, function(a, b)
        local p, q = hand[a], hand[b]
        if p.color ~= q.color then return (COLOR_RANK[p.color] or 9) < (COLOR_RANK[q.color] or 9) end
        local u, v = (TYPE_RANK[p.type] or 0) + (p.value or 0), (TYPE_RANK[q.type] or 0) + (q.value or 0)
        if u ~= v then return u < v end
        return a < b
    end)
    return order
end

--- Kennung einer Karte: im Solo ihre Nummer; im Mehrspieler gibt es keine, dort Farbe und Wert.
local function CardKey(gs, card)
    if gs.mp or not card.id or card.id == 0 then return ArcadiaNexus.TC_Logic.PackCard(card) end
    return card.id
end

local function SetFace(tex, card) tex:SetTexture(ArcadiaNexus.TC_Cards:GetCardTexture(card)) end

local function ShowMarks(f, on)
    local card, m, k = f._card, CFG.mark, f._w / CFG.card_w
    local text, art = MARK_TEXT[card.type], MARK_ART[card.type]
    local ground = on and card.type ~= "NUMBER" and card.type ~= "WILD"
    f._edge:SetShown(ground); f._ground:SetShown(ground)
    f._mark:SetShown(on and art ~= nil)
    f._text:SetShown(on and text ~= nil)
    f._sign:SetShown(on and SIGN[card.color] ~= nil)
    if not on then return end
    PlaceAt(f._edge, f, m.x * k, m.y * k, m.size * k, m.size * k)
    PlaceAt(f._ground, f, (m.x + 1) * k, (m.y + 1) * k, (m.size - 2) * k, (m.size - 2) * k)
    local rgb = MARK_RGB[card.color] or MARK_RGB.WILD
    f._ground:SetColorTexture(rgb[1], rgb[2], rgb[3])
    if art then
        SetArt(f._mark, art)
        PlaceAt(f._mark, f, (m.x + 1) * k, (m.y + 1) * k, (m.size - 2) * k, (m.size - 2) * k)
    end
    if text then
        f._text:SetFont(FONT, 10 * k, "OUTLINE")
        f._text:SetText(text)
        f._text:ClearAllPoints()
        f._text:SetPoint("CENTER", f, "TOPLEFT", (m.x + m.size / 2) * k, -(m.y + m.size / 2) * k)
    end
    if SIGN[card.color] then
        SetArt(f._sign, SIGN[card.color])
        PlaceAt(f._sign, f, m.x * k, m.sign_y * k, m.sign * k, m.sign * k)
    end
end

local function Shade(f, light)
    f._shaded = light
    for _, tex in ipairs({ f._tex, f._mark, f._sign, f._edge }) do tex:SetVertexColor(light, light, light) end
    f._ground:SetVertexColor(light, light, light)
    f._text:SetAlpha(light)
end

--- Unter der Maus wächst eine Karte und liegt über allen anderen. Getroffen wird sie weiter nur auf ihrem freien Streifen,
--- sonst verdeckte sie ihre Nachbarn.
function R:_Hover(f, on)
    local spot = f._spot
    if not spot then return end
    if on and (PC().IsMoving(f) or not self.board:IsShown()) then return end
    f._hover = on or nil
    local x, y, w, h = spot.x, spot.y, CFG.card_w, CFG.card_h
    if on then
        w, h = w * CFG.hover.scale, h * CFG.hover.scale
        x = math.max(CFG.hand.x, math.min(CFG.hand.x + CFG.hand.w - w, spot.x - (w - CFG.card_w) / 2))
        y = spot.y + CFG.card_h - h - CFG.hover.lift
    end
    if not PC().IsMoving(f) then
        PC().Put(f, self.field, x, y, w, h)
        ShowMarks(f, true)
        f:SetHitRectInsets(spot.x - x, x + w - spot.x - spot.free, spot.y - y, y + h - spot.y - spot.tall)
    end
    f:SetFrameLevel(self.field:GetFrameLevel() + (on and LEVEL.hover or spot.level))
    if on then self:ShowCardTooltip(f, f._card, f._playable) elseif GameTooltip then GameTooltip:Hide() end
end

--- Kommen Karten aus dem Stapel, treffen sie nacheinander ein: Dauer für die Karte `i` von `n`.
local function DrawTime(i, n)
    local M = CFG.motion
    return M.draw + (i - 1) * math.min(M.draw_gap, (M.draw_max - M.draw) / math.max(1, n - 1))
end

--- Legt die Hand aus. Liefert die Frames der Karten, die nicht mehr da sind (die gespielte Karte startet dort).
function R:_ShowHand(gs, seat)
    local field, live, M = self.field, self._live, CFG.motion
    local hand, order = gs.players[seat].hand, R.SortedHand(gs.players[seat].hand)
    local mine = gs.currentPlayer == seat and Engine().state == "PLAYING"
    local lying, new = {}, {}
    for _, f in ipairs(self.hand) do
        lying[f._key] = lying[f._key] or {}
        table.insert(lying[f._key], f)
    end
    self.hand = {}
    for i, index in ipairs(order) do
        local card = hand[index]
        local key = CardKey(gs, card)
        local f = lying[key] and table.remove(lying[key], 1)
        local fresh = not f
        if fresh then f = self.handPool:Acquire(); new[#new + 1] = f end
        local x, y, free, tall = R.HandSpot(i, #order)
        local playable = mine and ArcadiaNexus.TC_Logic:CanPlayIndex(gs, seat, index) and true or false
        if playable then y = y - CFG.hand.lift end
        local old = f._spot
        f._card, f._key, f._index, f._playable = card, key, index, playable
        f._spot = { x = x, y = y, free = free, tall = tall, level = LEVEL.hand + i }
        if f._hover then self:_Hover(f, false) end
        f:SetFrameLevel(field:GetFrameLevel() + f._spot.level)
        if fresh and live then
            PC().Put(f, field, CFG.stock.x, CFG.stock.y, CFG.card_w, CFG.card_h)
        elseif fresh or not live then
            PC().Put(f, field, x, y, CFG.card_w, CFG.card_h)
        elseif old.x ~= x or old.y ~= y then
            PC().Glide(f, x, y, CFG.card_w, CFG.card_h, M.shift)
        end
        f:SetHitRectInsets(0, CFG.card_w - free, 0, CFG.card_h - tall)
        if not (fresh and live) then
            if not f._flip then SetFace(f._tex, card); ShowMarks(f, true) end
        end
        Shade(f, playable and 1 or mine and 0.5 or 0.8)
        f:Show()
        self.hand[i] = f
    end
    for i, f in ipairs(new) do
        f._shine:SetAlpha(0)
        if live then
            local time = DrawTime(i, #new)
            f._tex:SetTexture(ArcadiaNexus.TC_Cards:GetCardBackTexture(gs.theme))
            ShowMarks(f, false)
            PC().Glide(f, f._spot.x, f._spot.y, CFG.card_w, CFG.card_h, time)
            PC().Flip(f, time, function() SetFace(f._tex, f._card) end, function() ShowMarks(f, true) end)
            f._glow = time + M.shine
        end
    end
    local gone = {}
    for _, list in pairs(lying) do for _, f in ipairs(list) do gone[#gone + 1] = f end end
    return gone
end

-- ── Tisch ─────────────────────────────────────────────────────
--- Pfeile: 1 im Uhrzeigersinn, -1 dagegen. Das Bild zeigt den rechten Bogen mit der Spitze unten.
function R:_SetDirection(direction)
    self._direction = direction
    if direction >= 0 then
        self.arrows[1]:SetTexCoord(1, 0, 1, 0); self.arrows[2]:SetTexCoord(0, 1, 0, 1)
    else
        self.arrows[1]:SetTexCoord(1, 0, 0, 1); self.arrows[2]:SetTexCoord(0, 1, 1, 0)
    end
end

function R:_ArrowHeight(k)
    local cfg = CFG.arrows
    local h = math.max(1, cfg.h * k)
    for i, tex in ipairs(self.arrows) do PlaceAt(tex, self.field, cfg[i].x, cfg[i].y + (cfg.h - h) / 2, cfg.w, h) end
end

function R:_PlaceSign(k)
    local cfg = CFG.sign
    local size = cfg.size * k
    PlaceAt(self.colorSign, self.field, cfg.x + (cfg.size - size) / 2, cfg.y + (cfg.size - size) / 2, size, size)
end

local function PileSpot(no)
    local cfg = CFG.pile
    local seed = no * 7919
    return cfg.x + (cfg.w - CFG.card_w) / 2 + seed % (2 * cfg.dx + 1) - cfg.dx,
        cfg.y + (cfg.h - CFG.card_h) / 2 + (seed * 3) % (2 * cfg.dy + 1) - cfg.dy,
        math.rad((seed * 5) % (2 * cfg.turn + 1) - cfg.turn)
end

--- Kennungen der sichtbaren Ablage, die oberste zuletzt.
local function PileKeys(gs)
    local keys, pile = {}, gs.discardPile or {}
    for i = math.max(1, #pile - CFG.pile.max + 1), #pile do keys[#keys + 1] = CardKey(gs, pile[i]) end
    return keys
end

--- Wurde eine Karte gelegt? Nicht, wenn die neue Ablage nur der Rest der alten ist (Ablage zurück in den Stapel gemischt).
local function WasPlayed(old, new)
    if #new == 0 or #new > #old then return #new > 0 end
    for i = 0, #new - 1 do
        if old[#old - i] ~= new[#new - i] then return true end
    end
    return false
end

--- Zeigt die letzten drei Karten. `from` ist der Start der gerade gelegten Karte: x, y, w, h und back (verdeckt).
function R:_ShowPile(gs, keys, from)
    local pile, old, field = gs.discardPile or {}, self.pile, self.field
    if from then for _, f in ipairs(old) do PC().Finish(f) end end
    self.pile = {}
    for i, key in ipairs(keys) do
        local card = pile[#pile - #keys + i]
        local top = from and i == #keys
        local f
        if not top then
            for j, o in ipairs(old) do if o._key == key then f = table.remove(old, j); break end end
        end
        if not f then
            f = self.cardPool:Acquire()
            self._pileNo = (self._pileNo or 0) + 1
            local x, y, turn = PileSpot(self._pileNo)
            f._key, f._card = key, card
            f._tex:SetRotation(turn)
            if top then
                PC().Put(f, field, from.x, from.y, from.w, from.h)
                PC().Glide(f, x, y, CFG.card_w, CFG.card_h, CFG.motion.play, function()
                    f:SetFrameLevel(field:GetFrameLevel() + LEVEL.pile + (f._place or 1))
                end)
                if from.back then
                    f._tex:SetTexture(ArcadiaNexus.TC_Cards:GetCardBackTexture(gs.theme))
                    PC().Flip(f, CFG.motion.play, function() SetFace(f._tex, card) end)
                end
            else
                PC().Put(f, field, x, y, CFG.card_w, CFG.card_h)
            end
            if not (top and from.back) then SetFace(f._tex, card) end
        end
        f._place = i
        f:SetFrameLevel(field:GetFrameLevel() + (PC().IsMoving(f) and LEVEL.fly or LEVEL.pile + i))
        f:Show()
        self.pile[i] = f
    end
    for _, f in ipairs(old) do self:_ReleaseCard(f) end
end

function R:_ReleaseCard(f)
    f._tex:SetRotation(0)
    f._key, f._place = nil, nil
    self.cardPool:Release(f)
end

--- Verdeckte Karten gleiten vom Stapel zu einem Gast; seine Kartenzahl stimmt da schon.
function R:_FlyToGuest(gs, place, count)
    local at, n = CFG.seats[place].cards, math.min(count, 8)
    for i = 1, n do
        local f = self.cardPool:Acquire()
        f._tex:SetTexture(ArcadiaNexus.TC_Cards:GetCardBackTexture(gs.theme))
        PC().Put(f, self.field, CFG.stock.x, CFG.stock.y, CFG.card_w, CFG.card_h)
        f:SetFrameLevel(self.field:GetFrameLevel() + LEVEL.fly)
        f:Show()
        self.flyers[f] = true
        PC().Glide(f, at.x + CFG.small.area / 2, at.y, CFG.small.w, CFG.small.h, DrawTime(i, n), function(card)
            self.flyers[card] = nil
            self:_ReleaseCard(card)
        end)
    end
end

--- Setzt alles, was noch unterwegs ist, sofort ans Ziel.
function R:_FinishMotion()
    local flying = {}
    for f in pairs(self.flyers) do flying[#flying + 1] = f end
    for _, f in ipairs(flying) do PC().Finish(f) end
    for _, f in ipairs(self.hand) do PC().Finish(f) end
    for _, f in ipairs(self.pile) do PC().Finish(f) end
end

-- ── Gäste ─────────────────────────────────────────────────────
function R:_PlaceGuest(s)
    local fx, size = CFG.guest_fx, CFG.guest
    local x, y, h = (CFG.plate - size) / 2, CFG.plate - CFG.rim, size
    if s.active then h = size * (1 + fx.bob * (1 - math.cos(s.time / fx.bob_t * 2 * math.pi)) / 2) end
    if s.hop then y = y - fx.hop * math.abs(math.sin(s.hop / fx.hop_t * 2 * math.pi)) end
    if s.shake then x = x + fx.shake * math.sin(s.shake * 50) * (1 - s.shake / fx.shake_t) end
    PlaceAt(s.guest, s, x, y - h, size, h)
end

--- Eine Schleife für alles, was sich auf dem Tisch von selbst bewegt; sie ruht, solange der Tisch nicht zu sehen ist.
function R:_Tick(dt)
    local M, fx = CFG.motion, CFG.guest_fx
    for _, place in ipairs(PLACES) do
        local s = self.seats[place]
        if s:IsShown() then
            s.time = (s.time + dt) % fx.bob_t
            for key, last in pairs(REACTIONS) do
                if s[key] then
                    s[key] = s[key] + dt
                    if s[key] >= last then
                        s[key] = nil
                        if key == "skipped" then s.guest:SetDesaturated(false) end
                    end
                end
            end
            self:_PlaceGuest(s)
        end
    end
    for _, f in ipairs(self.hand) do
        if f._glow then
            f._glow = f._glow - dt
            f._shine:SetAlpha(f._glow > 0 and math.min(1, f._glow / M.shine) * 0.8 or 0)
            if f._glow <= 0 then f._glow = nil end
        end
    end
    if self._turn then
        self._turn = self._turn + dt
        local u = math.min(1, self._turn / M.turn)
        if u >= 0.5 and self._direction ~= self._newDirection then self:_SetDirection(self._newDirection) end
        self:_ArrowHeight(math.abs(math.cos(u * math.pi)))
        if u >= 1 then self._turn = nil end
    end
    if self._pop then
        self._pop = self._pop + dt
        local u = math.min(1, self._pop / M.pop)
        self:_PlaceSign(1 + 0.5 * (1 - u) * (1 - u))
        if u >= 1 then self._pop = nil end
    end
    if self._spark then
        self._spark = self._spark + dt
        local u = self._spark / M.spark
        self.spark:SetShown(u < 1)
        if u < 1 then
            local size = CFG.spark * (0.4 + 0.6 * math.sin(u * math.pi / 2))
            local at = self._sparkAt
            PlaceAt(self.spark, self.field, at.x + (CFG.plate - size) / 2, at.y + (CFG.plate - size) / 2, size, size)
            self.spark:SetAlpha(u < 0.4 and 1 or (1 - u) / 0.6)
        else self._spark = nil end
    end
end

--- Platz am Tisch zu jedem Spieler: { [Sitz] = "own" | "left" | "top" | "right" }.
function R.Places(count, own)
    local out, order = { [own] = "own" }, SEATING[count] or SEATING[2]
    for i = 1, count - 1 do out[(own - 1 + i) % count + 1] = order[i] end
    return out
end

local function HandCount(p) return p.handCount or #p.hand end

function R:_ShowSeats(gs, places)
    local used = {}
    for seat, place in pairs(places) do
        local s, p = self.seats[place], gs.players[seat]
        local n = HandCount(p)
        used[place] = true
        s:Show(); s.sign:Show()
        if s.key ~= p.charKey then
            s.key = p.charKey
            SetArt(s.guest, "tc_guest_" .. p.charKey)
        end
        local turn = gs.unoWindow and gs.unoWindow.playerIndex or gs.currentPlayer
        s.active = turn == seat and not gs.roundOver
        s.glow:SetShown(s.active)
        local light = s.active and 1 or 0.86
        s.guest:SetVertexColor(light, light, light)
        s.sign.lines[1]:SetText(p.name)
        if place ~= "own" then
            s.sign.lines[2]:SetText(CountText(n) .. (gs.gameMode == "multi" and " · " .. p.score or ""))
        end
        for _, tex in ipairs(s.sign.parts) do
            if n == 1 then tex:SetVertexColor(1, 0.36, 0.28) else tex:SetVertexColor(1, 1, 1) end
        end
        local at, small, shown = CFG.seats[place].cards, CFG.small, math.min(n, CFG.small.max)
        for i, tex in ipairs(s.backs) do
            tex:SetShown(i <= shown)
            if i <= shown then
                tex:SetTexture(ArcadiaNexus.TC_Cards:GetCardBackTexture(gs.theme))
                PlaceAt(tex, self.field, at.x + (i - 1) * PC().FanStep(shown, small.w, small.step, small.area), at.y, small.w, small.h)
            end
        end
        self:_PlaceGuest(s)
    end
    for _, place in ipairs(PLACES) do
        if not used[place] then self.seats[place]:Hide(); self.seats[place].sign:Hide() end
    end
end

-- ── Knöpfe und Kopfzeile ──────────────────────────────────────
--- Knöpfe der Phase für den eigenen Sitz (01_GDD §5).
function R.PhaseButtons(gs, seat, playing)
    if not playing or gs.roundOver then return {} end
    local call, pick = gs.unoWindow, gs.pendingColorPick
    if call and not call.resolved then
        if call.playerIndex == seat then return { uno = true } end
        return { catch = gs.mp and true or nil }         -- die KI ruft immer sofort
    end
    if pick then
        if pick.playerIndex == seat then return { GREEN = true, BLUE = true, RED = true, YELLOW = true } end
        return {}
    end
    if gs.currentPlayer ~= seat then return {} end
    if gs.wild4Challengable then return { challenge = true, accept = true } end
    if gs.drawnThisTurn then return { pass = true } end
    if gs.hasDrawnThisTurn then return {} end
    return { draw = true }
end

function R:_ShowButtons(gs, seat)
    local show = R.PhaseButtons(gs, seat, Engine().state == "PLAYING")
    for _, key in ipairs(PHASE_BUTTONS) do self.buttons[key]:SetShown(show[key] or false) end
    self.buttons.draw:SetLabel(L((gs.pendingDraw or 0) > 0 and "btn_draw_penalty" or "btn_draw"))
    self.stock:EnableMouse(show.draw or false)
    self._picking = show.GREEN
    -- Die Frist beginnt, wenn das Fenster zum ersten Mal zu sehen ist; nach einer Pause zählt die gespeicherte Restzeit.
    local call = gs.unoWindow
    if call and not self._callEnd then self._callEnd = GetTime() + (call.remainingMs or CFG.bell.time * 1000) / 1000 end
    if not call then self._callEnd = nil end
    local ring = (show.uno or show.catch) and true or false
    if ring and not self.bell:IsShown() then self.bell.ring:SetCooldown(self._callEnd - CFG.bell.time, CFG.bell.time) end
    self.bell:SetShown(ring)
    self:RefreshDisplayOptions()
end

--- Die Frist für „Letzte Runde!“ wandert mit, solange eine Rückfrage offen ist; der Ring steht dann.
function R:MoveCallEnd(at)
    if not self._callEnd then return end
    self._callEnd = at
    if self.bell:IsShown() then self.bell.ring:SetCooldown(at - CFG.bell.time, CFG.bell.time) end
end

function R:_ShowHead()
    local gs, E = self._gs, Engine()
    local text = ""
    if self._event then text = self._event
    elseif E.state == "DEALING" then text = L("state_dealing")
    elseif E.state == "ROUND_END" then text = L("result_round")
    elseif gs and E.state == "PLAYING" and not gs.roundOver then
        local seat = gs.localSeat or 1
        local call, pick = gs.unoWindow, gs.pendingColorPick
        if call and call.playerIndex == seat then text = L("lbl_last_card")
        elseif pick and pick.playerIndex == seat then text = L("lbl_pick_color")
        elseif gs.currentPlayer == seat then text = L("lbl_your_turn")
        else text = string.format(L("lbl_wait_turn"), gs.players[gs.currentPlayer].name) end
    end
    self.head:SetText(text)
end

function R:_SetEvent(text)
    self._event = text
    self._eventNo = (self._eventNo or 0) + 1
    local no = self._eventNo
    guard:After(CFG.motion.event, function()
        if R._eventNo ~= no then return end
        R._event = nil
        R:_ShowHead()
    end)
end

-- ── Neuer Stand ───────────────────────────────────────────────
local function Remember(gs, keys)
    local counts = {}
    for i, p in ipairs(gs.players) do counts[i] = HandCount(p) end
    return { counts = counts, keys = keys, direction = gs.direction, color = ArcadiaNexus.TC_Rules:GetActiveColor(gs),
        current = gs.currentPlayer, call = gs.unoWindow and gs.unoWindow.playerIndex, round = gs.roundNumber, count = gs.playerCount,
        seat = gs.localSeat or 1, pick = gs.pendingColorPick and gs.pendingColorPick.playerIndex }
end

--- Was ist seit dem letzten Stand geschehen? who: wer gelegt hat, drew[Sitz]: gezogene Karten.
local function Compare(old, gs, keys)
    local seen = { drew = {}, played = WasPlayed(old.keys, keys) }
    if seen.played then
        if (old.counts[old.current] or 0) > HandCount(gs.players[old.current]) then seen.who = old.current end
        for seat, p in ipairs(gs.players) do
            if not seen.who and (old.counts[seat] or 0) > HandCount(p) then seen.who = seat end
        end
        seen.who = seen.who or old.current
    end
    for seat, p in ipairs(gs.players) do
        local n = HandCount(p) - (old.counts[seat] or 0)
        if n > 0 then seen.drew[seat] = n end
    end
    return seen
end

--- Ereigniszeile, ausgesetzte und bestrafte Gäste.
function R:_Report(gs, old, seen, places)
    local seat, text = gs.localSeat or 1, nil
    local function Name(who) return gs.players[who].name end
    if seen.played then
        local card = gs.discardPile[#gs.discardPile]
        if seen.who ~= seat and card.type ~= "NUMBER" and card.type ~= "WILD" then text = string.format(L("ev_" .. card.type), Name(seen.who)) end
        if card.type == "SKIP" or card.type == "REVERSE" and gs.playerCount == 2 then
            local skipped = ArcadiaNexus.TC_Rules:NextPlayerIndex({ playerCount = gs.playerCount, currentPlayer = seen.who, direction = gs.direction })
            self:_React(places[skipped], "skipped")
        end
    end
    local color = ArcadiaNexus.TC_Rules:GetActiveColor(gs)
    local top = gs.discardPile[#gs.discardPile]
    if color ~= old.color and SIGN[color] and top and ArcadiaNexus.TC_Rules:IsWildType(top) and not gs.pendingColorPick then
        local who = old.pick or seen.who
        if who and who ~= seat and top.type == "WILD" then text = string.format(L("ev_color"), Name(who), L("color_" .. color)) end
    end
    for who, n in pairs(seen.drew) do
        if n > 1 then
            self:_React(places[who], "shake")
            text = who == seat and string.format(L("ev_draw_self"), n) or text or string.format(L("ev_draw"), Name(who), n)
        end
    end
    if old.call and old.call ~= seat and not gs.unoWindow and HandCount(gs.players[old.call]) == 1 and self._eventAt ~= GetTime() then
        text = string.format(L("ev_call"), Name(old.call))
    end
    if text then self._eventAt = GetTime(); self:_SetEvent(text) end
end

function R:_React(place, kind)
    local s = self.seats[place]
    s[kind] = 0
    if kind == "skipped" then s.guest:SetDesaturated(true) end
end

function R:UpdateBoard(gs)
    if not gs or not self.board or not gs.players then return end
    local E, seat = Engine(), gs.localSeat or 1
    if not gs.players[seat] then return end
    local keys, old = PileKeys(gs), self._seen
    if old and (old.round ~= gs.roundNumber or old.count ~= gs.playerCount or old.seat ~= seat or #old.keys == 0) then
        old = nil                                        -- neue Runde: nichts vergleichen
    end
    local dealing = not old and self._live and E.state == "DEALING"
    if not old then self:_ClearCards() end
    local live, seen = self._live and old ~= nil, nil
    self._gs, self._seen = gs, Remember(gs, keys)
    local places = R.Places(gs.playerCount, seat)
    if live then
        seen = Compare(old, gs, keys)
        if seen.played or next(seen.drew) then self:_FinishMotion() end
    end

    self._live = live or dealing                         -- in einer neuen Runde kommt die Hand vom Stapel
    local gone = self:_ShowHand(gs, seat)
    local from
    if live and seen.played then
        if seen.who == seat then
            local f = gone[1]
            from = f and { x = f._x, y = f._y, w = f._w, h = f._h } or { x = CFG.hand.x, y = CFG.hand.y, w = CFG.card_w, h = CFG.card_h }
        else
            local at = CFG.seats[places[seen.who]].cards
            from = { x = at.x, y = at.y, w = CFG.small.w, h = CFG.small.h, back = true }
        end
    end
    for _, f in ipairs(gone) do self.handPool:Release(f) end
    self:_ShowPile(gs, keys, from)
    if live then
        for who, n in pairs(seen.drew) do if who ~= seat then self:_FlyToGuest(gs, places[who], n) end end
    end

    local left = #gs.drawPile
    for i, tex in ipairs(self.stock.layers) do
        tex:SetShown(left > (3 - i) * 12)
        tex:SetTexture(ArcadiaNexus.TC_Cards:GetCardBackTexture(gs.theme))
    end
    self.stockLabel:SetText(string.format(L("lbl_stock"), left))

    local color = ArcadiaNexus.TC_Rules:GetActiveColor(gs)
    self.colorSign:SetShown(SIGN[color] ~= nil)
    if SIGN[color] then SetArt(self.colorSign, SIGN[color]) end
    if live and color ~= old.color then self._pop = 0 elseif not self._pop then self:_PlaceSign(1) end
    self.penaltyPlate:SetShown((gs.pendingDraw or 0) > 0)
    self.penaltyPlate.lines[1]:SetText("+" .. (gs.pendingDraw or 0))
    local direction = (gs.direction or 1) >= 0 and 1 or -1
    if live and direction ~= old.direction then
        self._turn, self._newDirection = 0, direction
    elseif not live then
        self._turn = nil
        self:_SetDirection(direction); self:_ArrowHeight(1)
    end

    self:_ShowSeats(gs, places)
    if live then self:_Report(gs, old, seen, places) end
    self.roundPlate:SetShown(gs.gameMode == "multi")
    if gs.gameMode == "multi" then
        self.roundPlate.lines[1]:SetText(L("lbl_round") .. " " .. gs.roundNumber .. " · " .. L("lbl_target") .. " " .. gs.pointTarget)
        self.roundPlate.lines[2]:SetText(string.format(L("lbl_own_points"), gs.players[seat].score))
    end
    self:_ShowButtons(gs, seat)
    self:_ShowHead()
    -- Bewegt wird erst ab dem zweiten Stand: Beim Fortsetzen liegt alles sofort am Platz.
    self._live = E.state == "PLAYING" or E.state == "DEALING"
end

--- Räumt alle Karten und offenen Bewegungen ab.
function R:_ClearCards()
    for _, f in ipairs(self.hand) do self.handPool:Release(f) end
    for _, f in ipairs(self.pile) do self:_ReleaseCard(f) end
    local flying = {}
    for f in pairs(self.flyers) do flying[#flying + 1] = f end
    for _, f in ipairs(flying) do self:_ReleaseCard(f) end
    self.hand, self.pile, self.flyers = {}, {}, {}
    self._turn, self._pop, self._spark, self._callEnd = nil, nil, nil, nil
    self.spark:Hide()
    for _, place in ipairs(PLACES) do
        local s = self.seats[place]
        s.hop, s.shake, s.skipped = nil, nil, nil
        s.guest:SetDesaturated(false)
    end
end

--- Vergisst den gezeigten Stand: Der nächste erscheint ohne Bewegung.
function R:_ResetBoard()
    guard:Cancel()
    self._seen, self._gs, self._live, self._event, self._eventAt = nil, nil, false, nil, nil
    self:_ClearCards()
end

-- ── Ablauf ────────────────────────────────────────────────────
function R:_UpdateControlsBar()
    if not self._startBtn then return end
    local E = Engine()
    local mp, playing = E.mode ~= "hotseat", E.state ~= "IDLE"
    for _, dd in ipairs({ self._diffDD, self._aiDD, self._modeDD }) do dd:SetEnabled(not playing); dd:RefreshDisplay() end
    self._ddPair:SetShown(not mp)
    self._ddMode:SetShown(not mp)
    self._startBtn:SetLabel(L((playing or self._menuOpen) and "btn_exit" or "btn_start"))
    local gs = E.gameState
    self.buttons.forfeit:SetShown(not mp and gs ~= nil and gs.phase ~= "FINISHED" and gs.phase ~= "RESULT_PENDING")
    self:RefreshDisplayOptions()
end

function R:EnterSlotMenu()
    if Engine().gameState then return end
    self._menuOpen = true
    self.logo:Hide(); self.board:Hide()
    self._slotMenu:Show()
    self:_UpdateControlsBar()
end

function R:EnterIdleState()
    self._menuOpen, self.state = false, "IDLE"
    if not self._slotMenu then return end                -- Fenster noch nicht aufgebaut
    self._slotMenu:Hide()
    ArcadiaNexus.UI.HideChoicePopup(self.field)          -- „Aufgeben?“ gilt nur der laufenden Partie (N-080)
    ArcadiaNexus.UI.HideResultDialog(self.field)
    ArcadiaNexus.GameLoop.StopAnimation(self.board)
    self:_ResetBoard()
    self.head:SetText("")
    self.board:Hide()
    self.logo:Show()
    self:_UpdateControlsBar()
end

function R:OnGameStopped() self:EnterIdleState() end

function R:OnStateChanged(state)
    self.state = state
    self:_UpdateControlsBar()
    if not self.board then return end
    if state == "DEALING" then                           -- neue Runde: Die Hand kommt vom Stapel
        self._seen, self._live = nil, true
        self:UpdateBoard(Engine().gameState)
    end
    self:_ShowHead()
end

function R:_ShowBoard()
    self._menuOpen = false
    self._slotMenu:Hide()
    self.logo:Hide()
    if self.board:IsShown() then return end
    self.board:Show()
    ArcadiaNexus.GameLoop.Animate(self.board, function(dt) R:_Tick(dt) end)
end

function R:OnGameStarted(gs)
    if not self.board then return end
    self:_ResetBoard()
    ArcadiaNexus.UI.HideChoicePopup(self.field)
    ArcadiaNexus.UI.HideResultDialog(self.field)
    self:_ShowBoard()
    self:_UpdateControlsBar()
    self:UpdateBoard(gs)
end

function R:Render()
    local E = Engine()
    if not E or E.mode == "hotseat" then return end
    local v = E:GetView()
    if v.state == "IDLE" or v.state == "ABORTED" then self:EnterIdleState(); return end
    if not self.board then return end
    self:_UpdateControlsBar()
    if v.state == "LOBBY" then
        self.state = "LOBBY"
        self:_ResetBoard()
        self.head:SetText("")
        self.board:Hide()
        self.logo:Show()
    elseif v.state == "PLAYING" or v.state == "FINISHED" then
        local board = E:GetBoardState()
        if not board then return end
        self.state = v.state
        self:_ShowBoard()
        self:UpdateBoard(board)
    end
end

--- Der Sieger hüpft und Funken sprühen; danach öffnet sich der Dialog. Ohne Bewegung (Fortsetzen) sofort.
function R:_Finish(gs, winner, open)
    local live = self._live
    ArcadiaNexus.UI.HideResultDialog(self.field)         -- „Ergebnis ausstehend“ nach einer geglückten Wiederholung
    self:UpdateBoard(gs)
    self._event = nil
    self:_ShowHead()
    local E = Engine()
    if not live or gs.forfeited then open(); return end
    local place = R.Places(gs.playerCount, gs.localSeat or 1)[winner]
    self:_React(place, "hop")
    self._spark, self._sparkAt = 0, CFG.seats[place].plate
    local sid = E._sessionId
    guard:AfterHold(CFG.motion.result, function() return E:DialogOpen() end, function()
        if ArcadiaNexus.GameSession:IsSession(E, sid) and E.gameState == gs then open() end
    end)
end

function R:ShowRoundResult(gs, winner, points)
    if not self.board then return end
    local UI, parent = ArcadiaNexus.UI, self.field
    self:_Finish(gs, winner, function()
        UI.ShowResultDialog({
            parent = parent, title = L("result_round"),
            subtitle = gs.players[winner].name .. " +" .. points,
            gameId = "TAVERNCARDS", difficulty = gs.difficulty,
            result = winner == 1 and "WIN" or "LOSS",
            buttons = UI.ResultDialogButtons.Round(ArcadiaNexus.GetLocaleTable("TAVERNCARDS"),
                function() UI.HideResultDialog(parent); Engine():NewRound() end,
                function() UI.HideResultDialog(parent); Engine():StopGame() end),
        })
    end)
end

function R:ShowGameEnd(gs, winner, points)
    if not self.board then return end
    local E, win = Engine(), gs.result == "WIN"
    self:_Finish(gs, winner, function()
        ArcadiaNexus.UI.ShowArcadeResult(self.field, {
            gameId = "TAVERNCARDS", difficulty = "solo_" .. gs.difficulty,
            xp = E._lastResult and E._lastResult.awardedXP or 0,
            gold = E._lastResult and E._lastResult.awardedGold or 0,
            result = win and "WIN" or "LOSS", hideHighscore = true,
            subtitle = gs.forfeited and L("result_forfeit") or gs.players[winner].name .. " +" .. tostring(points or 0),
            L = ArcadiaNexus.GetLocaleTable("TAVERNCARDS"),
            onRetry = function() E:StopGame(); R:EnterSlotMenu() end,
            onExit = function() E:StopGame() end,
        })
    end)
end

function R:ShowMatchResult(result, state)
    if not self.board then return end
    self.state = "FINISHED"
    self:UpdateBoard(state or {})
    self._event = nil
    self:_ShowHead()
    local loc, ui = ArcadiaNexus.GetLocaleTable("TAVERNCARDS") or {}, ArcadiaNexus.GetLocaleTable("UI") or {}
    local win = result == "WIN"
    local function Rematch()
        local Shell = ArcadiaNexus.MatchShell
        if Shell and Shell.Rematch then Shell.Rematch("TAVERNCARDS") end
    end
    local function Exit() Engine():StopGame() end
    local function Open() ArcadiaNexus.UI.ShowArcadeResult(self.field, {
        title = win and loc.result_mp_win or loc.result_mp_loss,
        titleColor = win and { 1, 0.84, 0 } or { 1, 0.3, 0.3 },
        subtitle = loc.result_round, gameId = "TAVERNCARDS", difficulty = "normal",
        result = win and "WIN" or "LOSS", hideHighscore = true, L = loc,
        onRetry = Rematch, onExit = Exit,
        buttons = { { label = ui.btn_new_game or loc.btn_new_game, onClick = Rematch }, { label = ui.btn_exit or loc.btn_exit, onClick = Exit } },
    }) end
    local E = Engine()
    if not E:QuestionOpen() then Open(); return end
    -- Gebucht ist schon; nur der Dialog wartet, bis die Rückfrage zu ist
    local sid, match = E._sessionId, E.match
    guard:AfterHold(0, function() return E:QuestionOpen() end, function()
        if E._sessionId == sid and E.match == match and self.state == "FINISHED" then Open() end
    end)
end

function R:ShowResultPending()
    if not self.board then return end
    ArcadiaNexus.UI.ShowArcadeResult(self.field, { title = L("result_pending"), hideHighscore = true, buttons = {
        { label = L("btn_retry"), onClick = function() Engine():RetryResult() end },
        { label = L("btn_exit"), onClick = function() Engine():SaveAndPause() end },
    } })
end

function R:Show()
    if not self.frame then self:Init() end
    if self.frame then
        self.frame:Show()
        self:_UpdateControlsBar()
    end
end

function R:Hide()
    if self.frame then self.frame:Hide() end
end

-- ── Hinweise ──────────────────────────────────────────────────
function R:RefreshDisplayOptions()
    local S = ArcadiaNexus.TC_Settings
    if not self.buttons then return end
    self.buttons.rules:SetShown(S:Get("showHouseRulesButton") ~= false and not self._picking)   -- dort steht dann eine Farbe
    local owner = GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner()
    if owner and ((S:Get("showCardTooltips") == false and owner == self._cardTooltipOwner)
        or (S:Get("showHouseRulesButton") == false and owner == self.buttons.rules)) then GameTooltip:Hide() end
end

function R:ShowCardTooltip(frame, card, playable)
    if not card or not GameTooltip or ArcadiaNexus.TC_Settings:Get("showCardTooltips") == false then return end
    self._cardTooltipOwner = frame
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    GameTooltip:SetText(playable and L("tooltip_playable") or L("tooltip_unavailable"), 1, 0.82, 0)
    GameTooltip:Show()
end

function R:ShowRulesTooltip(frame)
    if not GameTooltip or ArcadiaNexus.TC_Settings:Get("showHouseRulesButton") == false then return end
    local gs = Engine():GetBoardState()
    if not gs then return end
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    GameTooltip:SetText(L("box_rules"))
    for _, rule in ipairs({ { "stackDraw2", "rule_stack2" }, { "stackDraw4", "rule_stack4" }, { "playDrawn", "rule_play_drawn" },
        { "unoCallRule", "rule_uno" }, { "challengeDraw4", "rule_challenge" } }) do
        GameTooltip:AddLine(L(rule[2]) .. ": " .. L(gs.rules[rule[1]] and "rule_on" or "rule_off"), 1, 1, 1, true)
    end
    GameTooltip:AddLine(L("guide_stack_challenge"), 1, 1, 1, true)
    GameTooltip:Show()
end

function R:ConfirmForfeit(sid, runId)
    local UI = ArcadiaNexus.UI
    UI.ShowChoicePopup({ parent = self.field, title = L("confirm_forfeit"), body = L("confirm_forfeit_body"), buttons = {
        { label = L("btn_forfeit"), onClick = function() UI.HideChoicePopup(R.field); Engine():ConfirmForfeit(sid, runId) end },
        { label = L("btn_cancel"), onClick = function() UI.HideChoicePopup(R.field) end },
    } })
end

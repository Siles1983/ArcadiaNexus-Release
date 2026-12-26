-- ============================================================
--  ShellGame – Renderer.lua
--  Goblin-Bude in Gadgetzan (docs/GDD/ShellGame/01_GDD.md, Abweichungen in 02_CODEX_Auftrag_Stilprobe.md §6).
--  KEINE Spiellogik hier.
--
--  Aufbau von hinten nach vorn: Markt mit Tisch, Hütchenspieler, Schatten, Kugel, Staub, Becher, Funkeln, Chips und
--  Schilder, Rahmen mit Kopfzeile. Speichermenü und Dialoge liegen darüber.
--
--  Becher-Modell:
--    _cups[becherIdx]      = { frame, tex, glow, ballFrame, shadowFrame, level }
--    _slotX[slotIdx]       = x-Position (feste Tischpositionen)
--    _cupAtSlot[slotIdx]   = becherIdx
--    _slotOfCup[becherIdx] = slotIdx
--
--  gs.ballCup is a slot index; only Engine/Logic advance the permutation.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.SHG_Renderer = {}
local R = ArcadiaNexus.SHG_Renderer

-- ── CFG ───────────────────────────────────────────────────────
local CFG = {
    -- Öffnung des Fensters auf der Leinwand; alle Lagen darunter gelten ab ihrer Ecke links oben, y nach unten
    canvas_w      = 600,
    canvas_h      = 498,
    field_x       = 20,
    field_y       = 36,
    field_w       = 560,
    field_h       = 436,
    frame_w       = 620,
    frame_h       = 514,
    head_y        = 235,   -- Mitte der Kopfzeile, ab Mitte der Leinwand

    logo          = 268,   -- unter dem Hütchenspieler
    logo_y        = 296,

    dealer        = 150,   -- Hütchenspieler: Mitte und Unterkante des Bilds, die Tischkante liegt bei y 150
    dealer_x      = 280,
    dealer_bottom = 159,
    breath        = 0.015,
    breath_time   = 3.4,

    -- Becher und Kugel je Becherzahl: Bildgröße, Abstand der Plätze, Kugel
    layout        = { [3] = { size = 160, step = 160, ball = 36 }, [4] = { size = 140, step = 130, ball = 32 } },
    cup_y         = 270,   -- Standlinie der Becher
    ball_y        = 6,     -- so weit liegt die Kugel über der Standlinie
    shadow_w      = 134,   -- beim Becher von 160 px
    shadow_h      = 34,
    shadow_y      = 10,
    cup_lift      = 52,    -- Zeigen und Aufdecken
    cup_tilt      = 14,    -- Grad, Drehpunkt ist der Fuß
    cup_open      = 0.3,   -- Sekunden: Anheben beim Zeigen
    cup_move      = 0.5,   -- Senken und Aufdecken
    front_scale   = 0.08,  -- Tausch: der vordere Becher wird größer und läuft tiefer
    front_y       = 8,
    back_scale    = 0.10,  -- der hintere kleiner, höher und dunkler
    back_y        = 14,
    back_dark     = 0.20,
    fake_lift     = 10,    -- Täuschung
    fake_tilt     = 4,
    hover_lift    = 4,
    dust_w        = 210,
    dust_time     = 0.35,
    sparkle       = 76,
    sparkle_time  = 0.8,
    second_in     = 0.5,   -- Fehlgriff: so viel später geht der richtige Becher auf
    dialog_in     = 0.8,   -- so viel später kommt der Ergebnisdialog; gebucht ist dann längst

    -- Chips und Schilder auf der Ablage
    chip_size     = 48,
    chip_y        = 372,
    chip_slots_x  = { 14, 66, 118, 170 },
    chip_bet_x    = 298,   -- Einsatzstapel
    chip_bet_y    = 362,
    bet_reset     = 26,
    bet_reset_x   = 239,   -- Mitte
    bet_reset_y   = 396,
    bet_lbl_x     = 322,
    bet_lbl_y     = 424,
    capital_x     = 470,
    capital_y     = 396,
    capital_w     = 140,
    capital_h     = 40,

    -- Controls-Widgets
    dd_w          = 120,
    btn_w         = 144,
    btn_h         = 32,
}

-- Ebenen über dem Spielfeld. Ein Becher im Tausch liegt hinter oder vor den stehenden.
local LEVEL = { dealer = 1, shadow = 2, ball = 3, dust = 4, back = 5, cup = 6, front = 8, sparkle = 10, button = 12, chip = 5 }

-- Unterkante der gemalten Becher in ihrem 256er Feld (docs/GDD/ShellGame/, alle 28 vermessen), in der Reihenfolge des Katalogs
local FOOT = {
    all = { 210, 212, 208, 205, 210, 212, 206, 206, 225, 211, 206, 207 },
    hor = { 212, 212, 206, 209, 214, 208, 205, 211, 208, 208, 209, 212 },
    neu = { 210, 204, 209, 217 },
}

-- ── Registrierung ─────────────────────────────────────────────
-- Abschluss-Verhalten für Core/GameRegistry.lua (Phase 2.7).
local LIFECYCLE = {
    -- Während Aufdecken/Mischen/Raten fragt der Renderer vor dem Verlassen nach.
    confirmExit = function(eng)
        local gs = eng.gameState
        local phase = gs and gs.phase
        return phase == "REVEAL" or phase == "SHUFFLE" or phase == "GUESSING"
    end,
    confirmIdentity = function(eng) return eng.gameState and eng.gameState.runId or eng.activeGame end,
}
ArcadiaNexus.RegisterGame({ save = { slots = 1 }, lifecycle = LIFECYCLE,
    id        = "SHELLGAME",
    label     = "Gadgetzan Cup Shuffle",
    category  = "GESCHICK",
    renderer  = "SHG_Renderer",
    engine    = "SHG_Engine",
    container = "_shgContainer",
    logo      = "Interface\\AddOns\\ArcadiaNexus\\Games\\ShellGame\\Assets\\gcs_logo",
    xp        = 10,
})

-- ── Asset-Pfade ───────────────────────────────────────────────
local ADDON_PATH   = "Interface\\AddOns\\ArcadiaNexus\\Games\\ShellGame\\Assets\\"
local SHARED_PATH  = "Interface\\AddOns\\ArcadiaNexus\\Shared\\"
local SHARED_CHIPS = SHARED_PATH .. "Chips\\"

local ASSET_LOGO   = ADDON_PATH .. "gcs_logo"
local PRELOAD      = { "gcs_dealer_gloat", "gcs_dealer_angry", "gcs_fx_dust", "gcs_fx_sparkle", "gcs_hover" }

-- Kugeln und Becher-Themen: Games/ShellGame/Catalog.lua (U-10, vorher doppelt hier und im Settings-Panel).
local CATALOG     = ArcadiaNexus.SHG_Catalog
local BALL_ASSETS = CATALOG.BALL_PATHS
local ALL_THEMES  = CATALOG.ALL_THEMES
local THEME_MAP   = CATALOG.THEME_MAP

-- ── Chip-Atlas ────────────────────────────────────────────────
local CHIP_ATLAS = {
    green = {
        file = SHARED_CHIPS .. "chip_atlas_green",
        coords = {
            {0.0430,0.2930,0.0391,0.2891},{0.3711,0.6250,0.0391,0.2891},{0.7031,0.9531,0.0391,0.2891},
            {0.0430,0.2930,0.3711,0.6172},{0.3711,0.6250,0.3711,0.6172},{0.7031,0.9531,0.3711,0.6172},
            {0.0430,0.2930,0.6992,0.9453},{0.3711,0.6250,0.6992,0.9453},{0.7031,0.9531,0.6992,0.9453},
        },
    },
    red = {
        file = SHARED_CHIPS .. "chip_atlas_red",
        coords = {
            {0.0430,0.2969,0.0352,0.2891},{0.3711,0.6250,0.0352,0.2891},{0.7031,0.9531,0.0352,0.2891},
            {0.0430,0.2969,0.3711,0.6211},{0.3711,0.6250,0.3711,0.6211},{0.7031,0.9531,0.3711,0.6211},
            {0.0430,0.2969,0.6953,0.9492},{0.3711,0.6250,0.6953,0.9492},{0.7031,0.9531,0.6953,0.9492},
        },
    },
    blue = {
        file = SHARED_CHIPS .. "chip_atlas_blue",
        coords = {
            {0.0508,0.2930,0.0430,0.2891},{0.3789,0.6211,0.0430,0.2891},{0.7070,0.9492,0.0430,0.2891},
            {0.0508,0.2930,0.3750,0.6172},{0.3789,0.6211,0.3750,0.6172},{0.7070,0.9492,0.3750,0.6172},
            {0.0508,0.2930,0.6992,0.9453},{0.3789,0.6211,0.6992,0.9453},{0.7070,0.9492,0.6992,0.9453},
        },
    },
    yellow = {
        file = SHARED_CHIPS .. "chip_atlas_yellow",
        coords = {
            {0.0508,0.2930,0.0469,0.2891},{0.3789,0.6250,0.0469,0.2891},{0.7070,0.9492,0.0469,0.2891},
            {0.0508,0.2930,0.3750,0.6172},{0.3789,0.6250,0.3750,0.6172},{0.7070,0.9492,0.3750,0.6172},
            {0.0508,0.2930,0.7031,0.9453},{0.3789,0.6250,0.7031,0.9453},{0.7070,0.9492,0.7031,0.9453},
        },
    },
}

local CHIP_SLOTS = {
    { color="green",  value=25  },
    { color="red",    value=50  },
    { color="blue",   value=100 },
    { color="yellow", value=500 },
}

local CHIP_SIZE = CFG.chip_size

local _animLoop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_SHG_AnimLoop")
local _viewGuard = ArcadiaNexus.TimerGuard.New()

local function StartAnimLoop(tickFn)
    _animLoop:Stop()
    local E=ArcadiaNexus.SHG_Engine
    local gs,sid=E.gameState,E._sessionId; local runId=gs and gs.runId
    _animLoop:Start(function(dt)
        if not E:_IsRound(sid,gs,runId) then _animLoop:Stop(); return end
        if E:DialogOpen() then return end                -- Die Becher stehen, solange die Rückfrage offen ist
        tickFn(dt)
    end, { maxDt = 0.1 })
end

local function StopAnimLoop()
    _animLoop:Stop()
end

-- ── Renderer-State ────────────────────────────────────────────
R.frame            = nil
R._canvas          = nil
R._fieldFrame      = nil
R._controlsFrame   = nil
R._dealer          = nil
R._dust            = nil
R._sparkle         = nil
R._logoTex         = nil
R._stateLbl        = nil
R._capitalBox      = nil
R._capitalLbl      = nil
R._betDisplay      = nil
R._toggleBtn       = nil
R._roundBtn        = nil
R._hoverSlot       = nil   -- Slot unter der Maus, nur beim Raten
-- Becher: stable by becherIdx
R._cups            = {}   -- [becherIdx] = { frame, tex, ballFrame }
R._slotX           = {}   -- [slotIdx] = x-Position
R._cupAtSlot       = {}   -- [slotIdx] = becherIdx
R._slotOfCup       = {}   -- [becherIdx] = slotIdx
R._slotBtns        = {}   -- [slotIdx] = unsichtbarer Button, fest an Slot-Position
R._cupPool         = nil
R._slotPool        = nil
-- Chip-System (Blackjack-Pattern)
R._chipStackBtns   = {}
R._chipStackTexs   = {}
R._chipBetFrames   = {}   -- Pool dynamischer Bet-Chip-Frames

-- ── Helpers ───────────────────────────────────────────────────
local function L(key)
    local tbl = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("SHELLGAME")
    return (tbl and tbl[key]) or key
end

local function FormatStr(template, ...)
    local args = {...}
    return (template:gsub("{(%d+)}", function(i)
        return tostring(args[tonumber(i)+1] or "")
    end))
end

local function GetCurrentTheme()
    local S      = ArcadiaNexus.SHG_Settings
    local key    = S and S:Get("theme")      or "ali_01"
    local group  = S and S:Get("themeGroup") or "alliance"
    if key == "random" then
        -- Nur innerhalb der aktiven Gruppe zufällig wählen
        local pool = {}
        for _, t in ipairs(ALL_THEMES) do
            if t.key:sub(1,3) == group:sub(1,3) then
                table.insert(pool, t)
            end
        end
        if #pool > 0 then return pool[math.random(1, #pool)] end
        return ALL_THEMES[1]
    end
    return THEME_MAP[key] or ALL_THEMES[1]
end

local BALL_KEYS = { "blue", "green", "red", "violett", "yellow" }

local function GetBallAsset()
    local S   = ArcadiaNexus.SHG_Settings
    local key = S and S:Get("ball") or "yellow"
    if key == "random" then
        key = BALL_KEYS[math.random(1, #BALL_KEYS)]
    end
    return BALL_ASSETS[key] or BALL_ASSETS.yellow
end

local function SetArt(tex, path) tex:SetTexture(path, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    SetArt(tex, ADDON_PATH .. name)
    return tex
end

local function SetCupTexture(tex, theme)
    if not tex or not theme then return end
    local group, index = theme.key:match("^(%a+)_(%d+)$")
    tex._foot = FOOT[group][tonumber(index)]
    tex:SetTexture(theme.file)
    local c = theme.coords
    tex:SetTexCoord(c[1], c[2], c[3], c[4])
end

local function SetRandomChipVariant(tex, color)
    local atlas = CHIP_ATLAS[color]
    if not atlas then return end
    local v = atlas.coords[math.random(1, #atlas.coords)]
    tex:SetTexture(atlas.file)
    tex:SetTexCoord(v[1], v[2], v[3], v[4])
end

local function CreateBetChipPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "ShellGame.BetChips",
        create = function(poolParent)
            poolParentRef = poolParent
            local bf = CreateFrame("Frame", nil, poolParent)
            bf:SetSize(CHIP_SIZE, CHIP_SIZE)
            bf._tex = bf:CreateTexture(nil, "ARTWORK")
            bf._tex:SetAllPoints(bf)
            return bf
        end,
        onRelease = function(frame)
            frame:ClearAllPoints()
            frame:Hide()
            frame:SetAlpha(1)
            frame:SetScale(1)
            frame._value = nil
            frame._color = nil
            frame._variant = nil
            if frame._tex then
                frame._tex:SetTexture(nil)
                frame._tex:SetTexCoord(0, 1, 0, 1)
                frame._tex:SetVertexColor(1, 1, 1, 1)
            end
            if poolParentRef then
                frame:SetParent(poolParentRef)
            end
        end,
    })
end

local function CreateCupPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "ShellGame.Cups",
        create = function(poolParent)
            poolParentRef = poolParent
            local cf = CreateFrame("Frame", nil, poolParent)
            cf._glow = Art(cf, "BACKGROUND", "gcs_hover")
            cf._glow:Hide()
            cf._tex = cf:CreateTexture(nil, "ARTWORK")
            cf._tex:SetAllPoints(cf)

            local shadowF = CreateFrame("Frame", nil, poolParent)
            shadowF._tex = Art(shadowF, "ARTWORK", "gcs_shadow")
            shadowF._tex:SetAllPoints(shadowF)
            cf._shadowFrame = shadowF

            local ballF = CreateFrame("Frame", nil, poolParent)
            ballF._tex = ballF:CreateTexture(nil, "ARTWORK")
            ballF._tex:SetAllPoints(ballF)
            cf._ballFrame = ballF
            return cf
        end,
        onRelease = function(cf)
            cf._glow:Hide()
            cf._tex:SetVertexColor(1, 1, 1, 1)
            for i = 1, 4 do cf._tex:SetVertexOffset(i, 0, 0) end
            for _, f in ipairs({ cf, cf._shadowFrame, cf._ballFrame }) do
                f:Hide()
                f:ClearAllPoints()
                f:SetAlpha(1)
            end
            if poolParentRef then
                cf:SetParent(poolParentRef)
                cf._shadowFrame:SetParent(poolParentRef)
                cf._ballFrame:SetParent(poolParentRef)
            end
        end,
    })
end

local function CreateSlotPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "ShellGame.SlotButtons",
        create = function(poolParent)
            poolParentRef = poolParent
            local btn = CreateFrame("Button", nil, poolParent)
            btn:SetAlpha(0)
            btn:RegisterForClicks("LeftButtonUp")
            btn:SetScript("OnEnter",function(self)
                if self._slotIdx and ArcadiaNexus.SHG_Engine.state=="GUESSING" then
                    R:_SetHover(self._slotIdx)
                    GameTooltip:SetOwner(self,"ANCHOR_TOP")
                    GameTooltip:SetText(string.format(L("cup_slot"),self._slotIdx),1,1,1,1,true)
                    GameTooltip:Show()
                end
            end)
            btn:SetScript("OnLeave",function() GameTooltip:Hide(); R:_SetHover(nil) end)
            btn:SetScript("OnClick", function(self)
                local E = ArcadiaNexus.SHG_Engine
                if E and self._slotIdx then
                    E:MakeGuess(self._slotIdx)
                end
            end)
            return btn
        end,
        onRelease = function(btn)
            btn:Hide()
            btn:ClearAllPoints()
            btn:EnableMouse(false)
            btn._slotIdx = nil
            btn:SetAlpha(0)
            if poolParentRef then btn:SetParent(poolParentRef) end
        end,
    })
end

local function Layout(count) return CFG.layout[count] or CFG.layout[3] end

--- Mitte der Plätze, ab der linken Kante des Felds.
local function CalcSlotX(count)
    local step, pos = Layout(count).step, {}
    for i = 1, count do pos[i] = CFG.field_w / 2 + (i - (count + 1) / 2) * step end
    return pos
end

local CORNERS = { { -0.5, 0.5 }, { -0.5, -0.5 }, { 0.5, 0.5 }, { 0.5, -0.5 } }

--- Setzt einen Becher samt Schatten und Kugel. pose (alles freiwillig): scale, tone, down (Standlinie tiefer), lift (px über
--- dem Tuch), tilt (Grad gegen den Uhrzeigersinn um den Fuß), level. Ohne pose steht er in Grundgröße.
--- Gekippt wird das Viereck, nicht die Texturkoordinaten: Sonst kämen Teile des Nachbarn aus dem Atlas ins Bild.
local REST = {}
function R:_PlaceCup(cup, x, pose)
    pose = pose or REST
    local ff, layout = self._fieldFrame, Layout(#self._cups)
    local scale, lift, tone = pose.scale or 1, pose.lift or 0, pose.tone or 1
    local size, ground = layout.size * scale, CFG.cup_y + (pose.down or 0)
    local foot = (cup.tex._foot / 256 - 0.5) * size            -- so weit liegt der Fuß unter der Bildmitte
    cup.frame:SetSize(size, size)
    cup.frame:ClearAllPoints()
    cup.frame:SetPoint("CENTER", ff, "TOPLEFT", x, foot + lift - ground)
    local level = ff:GetFrameLevel() + (pose.level or LEVEL.cup)
    if cup.level ~= level then cup.level = level; cup.frame:SetFrameLevel(level) end
    cup.tex:SetVertexColor(tone, tone, tone, 1)
    local a = math.rad(pose.tilt or 0)
    local c, s = math.cos(a), math.sin(a)
    for i, corner in ipairs(CORNERS) do
        local cx, cy = corner[1] * size, corner[2] * size + foot
        cup.tex:SetVertexOffset(i, cx * c - cy * s - cx, cx * s + cy * c - cy)
    end

    local up = math.min(lift / CFG.cup_lift, 1)                -- gehoben wird der Schatten kleiner und blasser
    local k = size / CFG.layout[3].size * (1 - 0.25 * up)
    cup.shadowFrame:SetSize(CFG.shadow_w * k, CFG.shadow_h * k)
    cup.shadowFrame:ClearAllPoints()
    cup.shadowFrame:SetPoint("CENTER", ff, "TOPLEFT", x, CFG.shadow_y - ground)
    cup.shadowFrame:SetAlpha(1 - 0.35 * up)
    cup.ballFrame:ClearAllPoints()
    cup.ballFrame:SetPoint("BOTTOM", ff, "TOPLEFT", x, CFG.ball_y - ground)
end

--- Becher auf seinem Platz, geöffnet von 0 (steht) bis 1 (gehoben und gekippt).
function R:_OpenCup(slot, open)
    self:_PlaceCup(self._cups[self._cupAtSlot[slot]], self._slotX[slot], { lift = CFG.cup_lift * open, tilt = CFG.cup_tilt * open })
end

--- Alle Becher in Grundgröße, Grundfarbe und Ruhelage.
function R:_RestCups()
    for slot, index in ipairs(self._cupAtSlot) do
        local cup = self._cups[index]
        if cup then self:_PlaceCup(cup, self._slotX[slot]) end
    end
end

function R:_SetHover(slot)
    if self._hoverSlot == slot then return end
    local old = self._hoverSlot and self._cups[self._cupAtSlot[self._hoverSlot]]
    if old then
        old.glow:Hide()
        self:_PlaceCup(old, self._slotX[self._hoverSlot])
    end
    self._hoverSlot = slot
    local cup = slot and self._cups[self._cupAtSlot[slot]]
    if cup then
        self:_PlaceCup(cup, self._slotX[slot], { lift = CFG.hover_lift })
        local size = Layout(#self._cups).size
        cup.glow:SetSize(size, size)
        cup.glow:ClearAllPoints()                               -- der Schein ist für einen Fuß bei 210 gemalt
        cup.glow:SetPoint("CENTER", cup.frame, "CENTER", 0, (210 - cup.tex._foot) / 256 * size)
        cup.glow:Show()
    end
end

-- ── Init ──────────────────────────────────────────────────────
function R:Init()
    self:_CreateMainFrame()
    self:_CreatePlayfield()
    self:_CreateDealer()
    self:_CreateBorder()
    self:_CreateLogo()
    self:_CreateStatusBar()
    self:_CreateChipSystem()
    self:_CreateControls()
    self:EnterIdleState()
end

-- ── Hauptframe ────────────────────────────────────────────────
function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_SHG_Container",
        designW   = CFG.canvas_w,
        designH   = CFG.canvas_h,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    if _G.ArcadiaNexus then _G.ArcadiaNexus._shgContainer = f end
    f:SetScript("OnHide", function()
        R:CancelAnimations()
        -- Leerlauf nur nach nachgewiesenem Abschluss (PLAN_AUDIT_2026-11-22, G-32; Muster Blackjack).
        local outcome = ArcadiaNexus.GameSession:HandleRendererHide("SHELLGAME", ArcadiaNexus.SHG_Engine, function(E)
            if E.state ~= "IDLE" then
                return E:SaveAndPause()
            end
        end)
        if outcome == "clear" then R:EnterIdleState() end
    end)
end

-- ── Rahmen und Kopfzeile ──────────────────────────────────────
--- Außerhalb der Öffnung deckend, die Kopfzeile steht im oberen Band.
function R:_CreateBorder()
    local f = self._canvas; if not f or not self._fieldFrame then return end
    local bf = CreateFrame("Frame", nil, f)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", f, "CENTER", 0, 0)
    bf:SetFrameLevel(self._fieldFrame:GetFrameLevel() + LEVEL.button)
    self._borderFrame = bf
    Art(bf, "ARTWORK", "gcs_frame"):SetAllPoints(bf)

    self._stateLbl = bf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self._stateLbl:SetPoint("CENTER", f, "CENTER", 0, CFG.head_y)
    self._stateLbl:SetWidth(CFG.field_w)
end

-- ── Spielfeld ─────────────────────────────────────────────────
function R:_CreatePlayfield()
    local f = self._canvas; if not f then return end
    local ff = CreateFrame("Frame", nil, f)
    ff:SetSize(CFG.field_w, CFG.field_h)
    ff:SetPoint("TOPLEFT", f, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = ff

    -- Vorab laden: Diese Bilder liegen einmal verdeckt hinter dem deckenden Markt, so wartet kein Wechsel auf eine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(ff, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", ff, "CENTER", 0, 0)
    end
    Art(ff, "BACKGROUND", "gcs_market", 0):SetAllPoints(ff)

    local function Effect(name, level, blend)
        local fx = CreateFrame("Frame", nil, ff)
        fx:SetFrameLevel(ff:GetFrameLevel() + level)
        local tex = Art(fx, "ARTWORK", name)
        tex:SetAllPoints(fx)
        if blend then tex:SetBlendMode(blend) end
        fx:Hide()
        return fx
    end
    self._dust    = Effect("gcs_fx_dust", LEVEL.dust)
    self._sparkle = Effect("gcs_fx_sparkle", LEVEL.sparkle, "ADD")
end

--- Kurzer Effekt auf dem Tuch: step(u) von 0 bis 1, danach verschwindet er.
local function PlayEffect(fx, duration, step)
    local t = 0
    step(0); fx:Show()
    ArcadiaNexus.GameLoop.Animate(fx, function(dt)
        t = t + dt
        if t >= duration then fx:Hide(); return false end
        step(t / duration)
    end)
end

function R:_PlayDust(slot)
    local fx, w = self._dust, CFG.dust_w * Layout(#self._cups).size / CFG.layout[3].size
    fx:ClearAllPoints()
    fx:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", self._slotX[slot], 12 - CFG.cup_y)
    PlayEffect(fx, CFG.dust_time, function(u)
        local size = w * (0.75 + 0.35 * u)
        fx:SetSize(size, size)
        fx:SetAlpha(0.9 * (1 - u * u))
    end)
end

function R:_PlaySparkle(slot)
    local fx, ball = self._sparkle, Layout(#self._cups).ball
    fx:ClearAllPoints()
    fx:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", self._slotX[slot], CFG.ball_y + ball / 2 - CFG.cup_y)
    PlayEffect(fx, CFG.sparkle_time, function(u)
        local size = CFG.sparkle * (0.6 + 0.5 * math.sqrt(u))
        fx:SetSize(size, size)
        fx:SetAlpha(math.min(1, 4 * (1 - u)))
    end)
end

-- ── Hütchenspieler ────────────────────────────────────────────
function R:_CreateDealer()
    local ff = self._fieldFrame; if not ff then return end
    local holder = CreateFrame("Frame", nil, ff)
    holder:SetFrameLevel(ff:GetFrameLevel() + LEVEL.dealer)
    holder:SetAllPoints(ff)
    self._dealerFrame = holder
    self._dealer = holder:CreateTexture(nil, "ARTWORK")
    self._dealer:SetSize(CFG.dealer, CFG.dealer)
    self._dealer:SetPoint("BOTTOM", ff, "TOPLEFT", CFG.dealer_x, -CFG.dealer_bottom)
    self:_SetMood("lurk")
    local t = 0
    ArcadiaNexus.GameLoop.Animate(holder, function(dt)
        t = (t + dt) % CFG.breath_time
        self._dealer:SetHeight(CFG.dealer * (1 + CFG.breath * (1 - math.cos(t / CFG.breath_time * 2 * math.pi)) / 2))
    end)
end

--- lurk (lauert), gloat (Spieler liegt falsch), angry (Spieler trifft)
function R:_SetMood(mood)
    if not self._dealer or self._mood == mood then return end
    self._mood = mood
    SetArt(self._dealer, ADDON_PATH .. "gcs_dealer_" .. mood)
end

-- ── Logo ──────────────────────────────────────────────────────
function R:_CreateLogo()
    local ff = self._fieldFrame; if not ff then return end
    local UI = ArcadiaNexus.UI
    if UI and UI.CreateGameLogo then
        self._logoTex = UI.CreateGameLogo(ff, ASSET_LOGO,
            { w=CFG.logo, h=CFG.logo, x=0, y=CFG.field_h / 2 - CFG.logo_y })
    end
end

-- ── Schilder ──────────────────────────────────────────────────
function R:_CreateStatusBar()
    local ff = self._fieldFrame; if not ff then return end
    self._capitalBox, self._capitalLbl = ArcadiaNexus.UI.CreateHudStatBox(ff, {
        w = CFG.capital_w, h = CFG.capital_h, point = "CENTER", relativePoint = "TOPLEFT",
        x = CFG.capital_x, y = -CFG.capital_y, alpha = 0.75, shown = false,
    })
    local betWrapper = CreateFrame("Frame", nil, ff)
    betWrapper:SetSize(140, 20)
    betWrapper:SetPoint("CENTER", ff, "TOPLEFT", CFG.bet_lbl_x, -CFG.bet_lbl_y)
    betWrapper:SetFrameLevel(ff:GetFrameLevel() + LEVEL.button)
    local betLbl = betWrapper:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    betLbl:SetPoint("CENTER", betWrapper, "CENTER", 0, 0)
    betLbl:SetTextColor(0.95, 0.85, 0.55)
    self._betDisplay = betLbl
end

-- ── Chip-System (1:1 Blackjack-Pattern) ──────────────────────
function R:_CreateChipSystem()
    local f = self._fieldFrame; if not f then return end

    if not self._betChipPool then
        self._betChipPool = CreateBetChipPool()
    end
    self._chipStackTexs = {}
    self._chipBetFrames = {}
    self._chipStackBtns = {}

    for i, slot in ipairs(CHIP_SLOTS) do
        local stackX = CFG.chip_slots_x[i]

        local stackFrame = CreateFrame("Button", nil, f)
        stackFrame:SetSize(CHIP_SIZE, CHIP_SIZE)
        stackFrame:SetPoint("TOPLEFT", f, "TOPLEFT", stackX, -CFG.chip_y)
        stackFrame:SetFrameLevel(f:GetFrameLevel() + LEVEL.chip)

        local stackTex = stackFrame:CreateTexture(nil, "ARTWORK")
        stackTex:SetAllPoints(stackFrame)
        SetRandomChipVariant(stackTex, slot.color)
        self._chipStackTexs[i] = stackTex

        -- Wert-Label über dem Stapel
        local valLbl = stackFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        valLbl:SetPoint("BOTTOM", stackFrame, "TOP", 0, 2)
        valLbl:SetText(slot.value .. "g")
        valLbl:SetTextColor(0.95, 0.85, 0.4)

        local slotRef = slot
        local texRef  = stackTex
        stackFrame:SetScript("OnClick", function(self, button)
            local E = ArcadiaNexus.SHG_Engine
            if not E or E.state ~= "BETTING" then return end
            local gs = E.gameState
            if not gs then return end

            if button == "RightButton" then
                -- Nur ein Chip, der auch liegt, lässt sich zurücknehmen (Audit 1.3.0, N-077).
                if R:_HasBetChipOfColor(slotRef.color) and E:RemoveBetOfColor(slotRef.color, slotRef.value) then
                    R:_RemoveLastBetChipOfColor(slotRef.color)
                    R:_RefillBetChips(gs)
                end
                return
            end

            -- Linksklick: Chip hinzufügen
            if (gs.bet or 0) + slotRef.value > gs.chips then return end
            local atlas   = CHIP_ATLAS[slotRef.color]
            local variant = atlas.coords[math.random(1, #atlas.coords)]
            if E:AddBet(slotRef.value) then
                R:_AddBetChip(slotRef.color, variant, slotRef.value)
                SetRandomChipVariant(texRef, slotRef.color)
            end
        end)
        stackFrame:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        self._chipStackBtns[i] = stackFrame
        stackFrame:Hide()
    end

    local ff = self._fieldFrame
    if ff then
        local resetBtn = CreateFrame("Button", nil, ff)
        resetBtn:SetSize(CFG.bet_reset, CFG.bet_reset)
        resetBtn:SetPoint("CENTER", ff, "TOPLEFT", CFG.bet_reset_x, -CFG.bet_reset_y)
        resetBtn:SetFrameLevel(ff:GetFrameLevel() + LEVEL.button)

        local resetTex = resetBtn:CreateTexture(nil, "ARTWORK")
        resetTex:SetAllPoints(resetBtn)
        local atlasInfo = C_Texture.GetAtlasInfo("Refresh")
            or C_Texture.GetAtlasInfo("refresh")
        if atlasInfo and atlasInfo.file then
            resetTex:SetTexture(atlasInfo.file)
            resetTex:SetTexCoord(atlasInfo.leftTexCoord, atlasInfo.rightTexCoord,
                atlasInfo.topTexCoord, atlasInfo.bottomTexCoord)
        else
            resetTex:SetTexture("Interface\\Buttons\\UI-RefreshButton")
        end

        resetBtn:SetScript("OnClick", function()
            local E = ArcadiaNexus.SHG_Engine
            if not E or E.state ~= "BETTING" then return end
            local gs = E.gameState; if not gs then return end
            if E:ResetBet() then R:_ClearBetChips() end
        end)
        resetBtn:RegisterForClicks("LeftButtonUp")
        resetBtn:Hide()
        self._betResetBtn = resetBtn
    end
end

-- Bet-Chip hinzufügen (gestapelt mit Versatz, wie Blackjack)
function R:_AddBetChip(color, variant, value)
    local f = self._fieldFrame; if not f or not self._betChipPool then return end

    local count   = #self._chipBetFrames
    local offsetX = math.random(-12, 12)
    local offsetY = math.random(-6, 6)
    local stackOffset = math.min(count * 3, 20)

    local bf = self._betChipPool:Acquire({ parent = f })
    bf:SetParent(f)
    bf:ClearAllPoints()
    bf:SetPoint("TOPLEFT", f, "TOPLEFT",
        CFG.chip_bet_x + offsetX,
        -(CFG.chip_bet_y - stackOffset + offsetY))
    bf:SetFrameLevel(f:GetFrameLevel() + LEVEL.chip + math.min(count, 20))
    bf:SetSize(CHIP_SIZE, CHIP_SIZE)
    bf:SetAlpha(1)
    bf:SetScale(1)
    local atlas = CHIP_ATLAS[color]
    if atlas and bf._tex then
        bf._tex:SetTexture(atlas.file)
        bf._tex:SetTexCoord(variant[1], variant[2], variant[3], variant[4])
        bf._tex:SetVertexColor(1, 1, 1, 1)
    end
    bf._value = value
    bf._color = color
    bf._variant = variant
    bf:Show()

    table.insert(self._chipBetFrames, bf)
end

function R:_HasBetChipOfColor(color)
    for _, bf in ipairs(self._chipBetFrames) do
        if bf._color == color then return true end
    end
    return false
end

--- Ein geladener Stapel zeigt höchstens 20 Chips: Fehlt im Bild etwas vom Einsatz, rücken Chips nach.
function R:_RefillBetChips(gs)
    local shown = 0
    for _, bf in ipairs(self._chipBetFrames) do shown = shown + bf._value end
    if shown * 2 ~= gs.bet2 then self:_RestoreBetChips(gs) end
end

-- Letzten Bet-Chip einer Farbe entfernen
function R:_RemoveLastBetChipOfColor(color)
    for i = #self._chipBetFrames, 1, -1 do
        local bf = self._chipBetFrames[i]
        if bf._color == color then
            self._betChipPool:Release(bf)
            table.remove(self._chipBetFrames, i)
            return true
        end
    end
    return false
end

-- Alle Bet-Chips entfernen
function R:_ClearBetChips()
    if self._betChipPool then
        self._betChipPool:ReleaseAll()
    end
    self._chipBetFrames = {}
end

-- Reconstruct only when loading a saved selection. Live additions retain their
-- existing frames and positions; huge saved stakes use a bounded visual stack.
function R:_RestoreBetChips(gs)
    self:_ClearBetChips()
    local remaining=gs.bet2/2
    for i=#CHIP_SLOTS,1,-1 do
        local chip=CHIP_SLOTS[i]
        local count=math.floor(remaining/chip.value)
        for _=1,math.min(count,20-#self._chipBetFrames) do
            self:_AddBetChip(chip.color,CHIP_ATLAS[chip.color].coords[1],chip.value)
        end
        remaining=remaining-count*chip.value
    end
end

-- ── Controls (narrow) ─────────────────────────────────────────
function R:_CreateControls()
    local UI = ArcadiaNexus.UI; if not UI then return end

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    -- Seg.1 – Difficulty-Dropdown via ddAnchor
    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)

    local diffOpts = {
        { key="easy",   label=L("diff_easy")   },
        { key="normal", label=L("diff_normal") },
        { key="hard",   label=L("diff_hard")   },
    }
    self._difficultyDD=UI.CreateSimpleDropdown(ddAnchor, 0, 0, CFG.dd_w, "",
        diffOpts,
        function()
            local s = ArcadiaNexus.SHG_Settings
            local E=ArcadiaNexus.SHG_Engine
            return E.gameState and E.gameState.difficulty or s and s:Get("difficulty") or "easy"
        end,
        function(key)
            local E = ArcadiaNexus.SHG_Engine
            if E then E:SetDifficulty(key) end
        end)

    -- Seg.2 – Toggle Spiel starten / Beenden (x=0)
    local toggleBtn = UI.CreateArcadiaButton(cf, L("btn_start"), CFG.btn_w, CFG.btn_h)
    toggleBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    toggleBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.SHG_Engine
        if not E then return end
        if E.state == "IDLE" then
            if R._slotMenu and R._slotMenu:IsShown() then R:EnterIdleState() else R:ShowSlots() end
        else
            R:RequestExit()
        end
    end)
    self._toggleBtn = toggleBtn

    -- Seg.3 – Neue Runde (nur BETTING)
    local roundBtn = UI.CreateArcadiaButton(cf, L("btn_new_round"), CFG.btn_w, CFG.btn_h)
    roundBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    roundBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.SHG_Engine
        if E and E.state == "BETTING" then E:StartRound() end
    end)
    roundBtn:Hide()
    self._roundBtn = roundBtn
end

function R:_UpdateControlButtons(state)
    if self._toggleBtn then
        self._toggleBtn:SetLabel(state == "IDLE" and L("btn_start") or L("btn_exit"))
    end
    if self._roundBtn then
        if state == "BETTING" then
            self._roundBtn:Show()
        else
            self._roundBtn:Hide()
        end
    end
end

function R:CancelAnimations()
    StopAnimLoop(); _viewGuard:Cancel()
    for _, fx in ipairs({ self._dust, self._sparkle }) do
        ArcadiaNexus.GameLoop.StopAnimation(fx)
        fx:Hide()
    end
    self:_SetHover(nil)
    self:_RestCups()
end
function R:RefreshConfiguration()
    if self._difficultyDD then
        self._difficultyDD:SetEnabled(not ArcadiaNexus.SHG_Engine.gameState)
        self._difficultyDD:RefreshDisplay()
    end
end
function R:RequestExit()
    local E,UI=ArcadiaNexus.SHG_Engine,ArcadiaNexus.UI
    local gs,sid=E.gameState,E._sessionId
    if not gs then self:EnterIdleState(); return end
    if gs.phase~="REVEAL" and gs.phase~="SHUFFLE" and gs.phase~="GUESSING" then E:SaveAndPause(); return end
    local runId=gs.runId
    local GR=ArcadiaNexus.GameRegistry
    if GR and GR.SetConfirmParent then GR.SetConfirmParent("SHELLGAME",sid,self._canvas) end
    local owner={gameId="SHELLGAME",sessionId=sid,identity=runId}
    UI.ShowChoicePopup({parent=self._canvas,owner=owner,title=L("confirm_exit"),body=L("confirm_exit_body"),buttons={
        {label=L("btn_exit"),onClick=function()
            local current=UI.ChoicePopupOwner and UI.ChoicePopupOwner(R._canvas)
            if current and (current.sessionId~=sid or current.identity~=runId) then return end
            UI.HideChoicePopup(R._canvas)
            if E:_IsRound(sid,gs,runId) and GR and GR.AcceptClose then GR.AcceptClose("SHELLGAME",sid,runId) end
        end},
        {label=L("btn_cancel"),onClick=function()
            local current=UI.ChoicePopupOwner and UI.ChoicePopupOwner(R._canvas)
            if current and (current.sessionId~=sid or current.identity~=runId) then return end
            UI.HideChoicePopup(R._canvas)
            if GR and GR.DeclineClose then GR.DeclineClose("SHELLGAME",sid) end
        end},
    }})
end
function R:ShowSlots()
    self:EnterIdleState(); if self._logoTex then self._logoTex:Hide() end
    local A,S=ArcadiaNexus,ArcadiaNexus.SHG_Settings
    -- Einmal bauen, danach nur zeigen (PLAN_AUDIT_2026-11-22, G-31).
    if self._slotMenu then self._slotMenu:Show(); self._toggleBtn:SetLabel(L("btn_exit")); return end
    self._slotMenu=A.UI.CreateSaveSlotMenu({parent=self._canvas,maxSlots=A.SHG_Settings.MAX_SLOTS,L=A.GetLocaleTable("SHELLGAME"),
        loadSlot=function(slot) return S:LoadSlot(slot) end,
        deleteSlot=function(slot) return S:DeleteSlot(slot) end,
        canContinue=function(save) return A.SHG_Engine:CanContinueSave(save) end,
        formatInfo=function(save)
            if not A.SHG_Logic:ValidateSave(save) then return L("slot_invalid") end
            return L("diff_"..save.difficulty).." · "..A.Format.HalfUnits(save.chips2).." · "..L("phase_"..save.phase)
        end,
        isPaused=function() return true end,
        onNewGame=function(slot) return A.SHG_Engine:StartGame({slot=slot,overwrite=true}) end,
        onContinue=function(slot) return A.SHG_Engine:StartGame({slot=slot,mode="continue"}) end,
    }); self._slotMenu:Show(); self._toggleBtn:SetLabel(L("btn_exit"))
end

-- ── Becher aufbauen ───────────────────────────────────────────
-- Becher-Frames sind beweglich. Slot-Buttons sind FEST an Slot-Positionen.
-- gs.ballCup und MakeGuess verwenden beide Slot-Indizes.
function R:_BuildCups(count)
    StopAnimLoop()
    if not self._cupPool then self._cupPool = CreateCupPool() end
    if not self._slotPool then self._slotPool = CreateSlotPool() end
    self._cupPool:ReleaseAll()
    self._slotPool:ReleaseAll()

    self._cups      = {}
    self._slotX     = {}
    self._cupAtSlot = {}
    self._slotOfCup = {}
    self._slotBtns  = {}

    local ff = self._fieldFrame; if not ff then return end
    local theme = GetCurrentTheme()
    local layout = Layout(count)
    local step = layout.step
    self._slotX = CalcSlotX(count)

    for i = 1, count do
        local cf = self._cupPool:Acquire({})
        cf:SetParent(ff)
        SetCupTexture(cf._tex, theme)
        cf:Show()

        local shadowF = cf._shadowFrame
        shadowF:SetParent(ff)
        shadowF:SetFrameLevel(ff:GetFrameLevel() + LEVEL.shadow)
        shadowF:Show()

        local ballF = cf._ballFrame
        ballF:SetParent(ff)
        ballF:SetSize(layout.ball, layout.ball)
        ballF:SetFrameLevel(ff:GetFrameLevel() + LEVEL.ball)
        SetArt(ballF._tex, GetBallAsset())
        ballF:Hide()

        self._cups[i]      = { frame = cf, tex = cf._tex, glow = cf._glow, ballFrame = ballF, shadowFrame = shadowF }
        self._cupAtSlot[i] = i
        self._slotOfCup[i] = i

        -- Klickfläche: der sichtbare Becher, nicht das Bild mit seinem leeren Rand
        local btn = self._slotPool:Acquire({})
        btn:SetParent(ff)
        btn:SetSize(math.min(step, layout.size * 0.85), layout.size * 0.75)
        btn:SetPoint("BOTTOM", ff, "TOPLEFT", self._slotX[i], -CFG.cup_y - 6)
        btn:SetFrameLevel(ff:GetFrameLevel() + LEVEL.button)
        btn:SetAlpha(0)
        btn:EnableMouse(false)
        btn._slotIdx = i
        btn:Show()
        self._slotBtns[i] = btn
    end
    self:_RestCups()
end

function R:_ResetCupPositions()
    for i = 1, #self._cups do
        self._cupAtSlot[i] = i
        self._slotOfCup[i] = i
    end
    self:_RestCups()
end

-- ── Engine-Callbacks ──────────────────────────────────────────
function R:OnGameStarted(gs)
    self:CancelAnimations()
    if self._slotMenu then self._slotMenu:Hide() end
    if self._logoTex then self._logoTex:Hide() end
    self:_ClearBetChips()
    if self._capitalBox then self._capitalBox:Show() end
    if self._chipStackBtns then
        for _, btn in ipairs(self._chipStackBtns) do btn:Show() end
    end
    if self._betResetBtn then self._betResetBtn:Show() end
    if self._fieldFrame then self._fieldFrame:Show() end
    self:_BuildCups(gs.cups or 3)
    for _, cup in ipairs(self._cups) do cup.frame:Show() end
    self:_SetMood("lurk")
    self:UpdateBetDisplay(gs)
    self:UpdateCapitalDisplay(gs)
    self:_UpdateControlButtons("BETTING")
    self:RefreshConfiguration()
end

function R:OnGameStopped()
    self:EnterIdleState()
end

function R:OnNewRound(gs)
    self:_ClearBetChips()
    if self._fieldFrame and ArcadiaNexus.UI then
        ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    end

    local count = gs.cups or 3
    if count ~= #self._cups then
        self:_BuildCups(count)
    else
        self:_ResetCupPositions()
        self:RefreshCupTheme()
    end
    for _, cup in ipairs(self._cups) do
        cup.frame:SetAlpha(1.0)
        cup.frame:Show()
        cup.ballFrame:Hide()
    end
    for _, btn in ipairs(self._slotBtns or {}) do
        btn:EnableMouse(false)
    end
    self:_SetMood("lurk")
    self:UpdateBetDisplay(gs)
    self:UpdateCapitalDisplay(gs)
    self:_UpdateControlButtons("BETTING")
end

function R:OnStateChanged(newState)
    -- Das Ergebnis steht erst in der Kopfzeile, wenn der Becher offen ist (_Announce).
    local stateKeys = {
        IDLE="state_idle", BETTING="state_betting", REVEAL="state_reveal", SHUFFLE="state_shuffle", GUESSING="state_guessing",
    }
    if self._stateLbl and stateKeys[newState] then self._stateLbl:SetText(L(stateKeys[newState])) end
    self:_UpdateControlButtons(newState)
    self:RefreshConfiguration()
    local gs=ArcadiaNexus.SHG_Engine.gameState
    if self._stateLbl and gs and newState=="BETTING" then
        self._stateLbl:SetText(L("state_betting").." · "..string.format(L("profit_factor"),ArcadiaNexus.SHG_Logic.DIFFICULTY[gs.difficulty].payout))
    end

    -- Chip-Stapel: nur im BETTING-State klickbar (wie Blackjack)
    local isBet = (newState == "BETTING")
    if self._chipStackBtns then
        for _, btn in ipairs(self._chipStackBtns) do
            btn:SetAlpha(isBet and 1.0 or 0.35)
            btn:EnableMouse(isBet)
        end
    end
    if self._betResetBtn then
        self._betResetBtn:SetAlpha(isBet and 1.0 or 0.35)
        self._betResetBtn:EnableMouse(isBet)
    end

    -- Bet-Chips beim Rundenstart verstecken
    if newState == "REVEAL" then
        self:_ClearBetChips()
    end

    -- Bet zurücksetzen wenn neuer Einsatz-Zustand
    if newState == "BETTING" then
        self:_RestoreBetChips(gs)
    end

    -- Slot-Buttons nur im GUESSING-State aktiv
    for _, btn in ipairs(self._slotBtns or {}) do
        btn:EnableMouse(newState == "GUESSING")
        btn:SetAlpha(newState=="GUESSING" and 1 or 0)
    end

    if newState ~= "RESULT" and newState ~= "GAMEOVER" then
        if self._fieldFrame and ArcadiaNexus.UI then
            ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
        end
    end
end

-- ── REVEAL ───────────────────────────────────────────────────
-- Schritt 1: Die Kugel liegt schon da, ihr Becher hebt sich und kippt zur Seite.
function R:ShowRevealOpen(gs)
    if not gs or not self._fieldFrame then return end
    local ballSlot = gs.ballCup
    for slot, index in ipairs(self._cupAtSlot) do
        self._cups[index].ballFrame:SetShown(slot == ballSlot)
    end
    self:_MoveCup(CFG.cup_open, function(u) self:_OpenCup(ballSlot, 1 - (1 - u) * (1 - u)) end)
end

-- Schritt 2: Der Becher fällt zurück, beim Aufsetzen staubt es. onDone startet das Mischen.
function R:AnimateCupClose(gs, onDone)
    if not gs or not self._fieldFrame then if onDone then onDone() end; return end
    local ballSlot = gs.ballCup
    self:_MoveCup(CFG.cup_move, function(u) self:_OpenCup(ballSlot, 1 - u * u) end, function()
        self:_PlayDust(ballSlot)
        if onDone then onDone() end
    end)
end

--- Eine Bewegung der Becher: step(u) läuft von 0 bis 1, danach onDone. Es läuft immer nur eine.
function R:_MoveCup(duration, step, onDone)
    local elapsed = 0
    StartAnimLoop(function(dt)
        elapsed = elapsed + dt
        local u = math.min(elapsed / duration, 1)
        step(u)
        if u >= 1 then
            StopAnimLoop()
            if onDone then onDone() end
        end
    end)
end

function R:HideReveal()
    for _, cup in ipairs(self._cups) do cup.ballFrame:Hide() end
end

-- ── Shuffle-Sequenz ───────────────────────────────────────────
function R:AnimateShuffleStep(step,onDone)
    if step.fake then
        self:_AnimateFakeLift(self._cupAtSlot[step.a],step.duration,onDone)
    else
        self:_AnimateSwap(self._cupAtSlot[step.a],self._cupAtSlot[step.b],step.a,step.b,step.duration,onDone)
    end
end

-- ── Tausch ────────────────────────────────────────────────────
-- Becher A läuft vorn herum (größer, tiefer), Becher B hinten herum (kleiner, höher, dunkler).
function R:_AnimateSwap(becherA, becherB, slotA, slotB, duration, onDone)
    local front, back = self._cups[becherA], self._cups[becherB]
    if not front or not back or not self._fieldFrame then
        if onDone then onDone() end; return
    end
    local xA, xB = self._slotX[slotA], self._slotX[slotB]
    self:_MoveCup(duration, function(u)
        local way, d = u * u * (3 - 2 * u), math.sin(u * math.pi)
        self:_PlaceCup(front, xA + (xB - xA) * way,
            { scale = 1 + CFG.front_scale * d, down = CFG.front_y * d, level = LEVEL.front })
        self:_PlaceCup(back, xB + (xA - xB) * way,
            { scale = 1 - CFG.back_scale * d, down = -CFG.back_y * d, tone = 1 - CFG.back_dark * d, level = LEVEL.back })
    end, function()
        self._cupAtSlot[slotA], self._cupAtSlot[slotB] = becherB, becherA
        self._slotOfCup[becherA], self._slotOfCup[becherB] = slotB, slotA
        self:_PlaceCup(front, xB)
        self:_PlaceCup(back, xA)
        if onDone then onDone() end
    end)
end

-- ── Täuschung ─────────────────────────────────────────────────
-- Kurzes Anheben mit Wackeln, als ob er gleich tauscht.
function R:_AnimateFakeLift(becherIdx, duration, onDone)
    local cup = self._cups[becherIdx]
    if not cup or not self._fieldFrame then if onDone then onDone() end; return end
    local x = self._slotX[self._slotOfCup[becherIdx]]
    self:_MoveCup(duration, function(u)
        self:_PlaceCup(cup, x, { lift = CFG.fake_lift * math.sin(u * math.pi), tilt = CFG.fake_tilt * math.sin(u * 2 * math.pi) })
    end, function()
        self:_PlaceCup(cup, x)
        if onDone then onDone() end
    end)
end

-- ── RESULT ───────────────────────────────────────────────────
-- Gebucht ist längst. Kopfzeile, Kapital, Stimmung und Klang (onReveal) verraten das Ergebnis erst, wenn der Becher offen ist.
function R:ShowResult(gs, _won, _payout, _bankrupt, onReveal)
    if not gs then return end
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)   -- „Ergebnis ausstehend“ nach einer geglückten Wiederholung
    for slot, index in ipairs(self._cupAtSlot) do
        self._cups[index].ballFrame:SetShown(slot == gs.ballCup)
    end
    self:_LiftRevealCups(gs.guess, gs.ballCup, function()
        self:_Announce(gs)
        if onReveal then onReveal() end
    end, function() self:_ShowRoundDialog(gs) end)
end

--- Zeigt das Ergebnis der Runde am Tisch.
function R:_Announce(gs)
    local won = (gs.net2 or 0) > 0
    local text = gs.phase == "GAMEOVER" and L("state_gameover") or gs.reason == "ABORT" and L("result_aborted")
        or FormatStr(L(won and "result_win" or "result_lose"), ArcadiaNexus.Format.HalfUnits(math.abs(gs.net2 or 0)))
    if self._stateLbl then self._stateLbl:SetText(text) end
    self:_SetMood(won and "angry" or "gloat")
    self:UpdateCapitalDisplay(gs)
end

function R:ShowGameOver(gs)
    self:_ShowRoundDialog(gs)
end

function R:_ShowRoundDialog(gs)
    local A=ArcadiaNexus; local E,UI=A.SHG_Engine,A.UI
    if not self._fieldFrame or E.gameState~=gs or E.state~="RESULT" and E.state~="GAMEOVER" then return end
    local parent,loc=self._fieldFrame,A.GetLocaleTable("SHELLGAME")
    local sid,runId=E._sessionId,gs.runId
    local function owned(fn) return function()
        if not E:_IsRound(sid,gs,runId) then return end
        UI.HideResultDialog(parent); fn()
    end end
    local paused=gs.reason=="ABORT"
    local bankrupt=gs.phase=="GAMEOVER"
    local function nextRound() E:ContinuePlaying() end
    local function newTable() E:SaveAndPause(); R:ShowSlots() end
    local exit=owned(function() E:SaveAndPause() end)
    local buttons=bankrupt and UI.ResultDialogButtons.Bankrupt(loc,owned(newTable),exit)
        or UI.ResultDialogButtons.Round(loc,owned(nextRound),exit)
    local data=gs.resultData or {}
    UI.ShowResultDialog({parent=parent,title=bankrupt and L("state_gameover") or paused and L("result_aborted")
            or FormatStr(L(gs.net2>0 and "result_win" or "result_lose"),A.Format.HalfUnits(math.abs(gs.net2 or 0))),
        titleColor=gs.net2 and gs.net2>0 and {0.3,0.9,0.3} or {0.9,0.3,0.3},
        subtitle=L("lbl_capital")..": "..A.Format.HalfUnits(gs.chips2),
        lines=gs.roundNo>0 and {
            L("lbl_bet")..": "..A.Format.HalfUnits(gs.bet2),
            L("lbl_return")..": "..A.Format.HalfUnits(gs.return2 or 0),
            L("lbl_net")..": "..A.Format.HalfUnits(gs.net2 or 0),
            gs.reason=="GUESS" and string.format(L("chosen_correct"),gs.guess,gs.ballCup) or L("result_aborted"),
        } or nil,
        gameId="SHELLGAME",difficulty=gs.difficulty,score=0,xp=data.awardedXP or 0,gold=data.awardedGold or 0,
        hideHighscore=true,result=data.result or "LOSS",buttons=buttons})
end
function R:ShowSavedResult(gs)
    self:_RestorePermutation(gs)
    if gs.reason=="GUESS" then
        for slot,index in ipairs(self._cupAtSlot) do
            local cup=self._cups[index]
            cup.ballFrame:SetShown(slot==gs.ballCup)
            if slot==gs.guess or slot==gs.ballCup then self:_OpenCup(slot,1) end
        end
    end
    self:_Announce(gs); self:_ShowRoundDialog(gs)
end
function R:_RestorePermutation(gs)
    if not gs.cupAtSlot or #gs.cupAtSlot~=gs.cups then return end
    for slot,index in ipairs(gs.cupAtSlot) do
        self._cupAtSlot[slot]=index; self._slotOfCup[index]=slot
    end
    self:_RestCups()
end
function R:ShowResultPending(gs)
    local E,UI=ArcadiaNexus.SHG_Engine,ArcadiaNexus.UI
    local sid,runId=E._sessionId,gs.runId
    if self._stateLbl then self._stateLbl:SetText(L("result_pending")) end
    UI.ShowResultDialog({parent=self._fieldFrame,title=L("result_pending"),hideHighscore=true,buttons={
        {label=L("btn_retry"),onClick=function() if E:_IsRound(sid,gs,runId) then E:RetryResult() end end},
        {label=L("btn_exit"),onClick=function() if E:_IsRound(sid,gs,runId) then E:SaveAndPause() end end},
    }})
end

--- Öffnet den gewählten Becher (danach onOpen), bei einem Fehlgriff kurz darauf auch den richtigen, zuletzt onDone.
function R:_LiftRevealCups(guessSlot, ballSlot, onOpen, onDone)
    local E = ArcadiaNexus.SHG_Engine
    local gs, sid = E.gameState, E._sessionId; local runId = gs and gs.runId
    local function Later(delay, fn)
        _viewGuard:AfterHold(delay, function() return E:DialogOpen() end, function() if E:_IsRound(sid, gs, runId) then fn() end end)
    end
    local function Open(slot, fn)
        self:_MoveCup(CFG.cup_move, function(u) self:_OpenCup(slot, 1 - (1 - u) * (1 - u)) end, fn)
    end
    Open(guessSlot, function()
        onOpen()
        if guessSlot == ballSlot then
            self:_PlaySparkle(ballSlot)
            Later(CFG.dialog_in, onDone)
        else
            Later(CFG.second_in, function()
                Open(ballSlot, function() Later(CFG.dialog_in, onDone) end)
            end)
        end
    end)
end

-- ── Display ───────────────────────────────────────────────────
function R:UpdateBetDisplay(gs)
    if not self._betDisplay or not gs then return end
    local bet = gs.bet or 0
    if bet > 0 then
        self._betDisplay:SetText(L("lbl_bet") .. ": " .. ArcadiaNexus.Format.HalfUnits(gs.bet2))
    else
        self._betDisplay:SetText(L("lbl_bet") .. ": --")
    end
end

function R:UpdateCapitalDisplay(gs)
    if not gs or not self._capitalLbl then return end
    self._capitalLbl:SetText(L("lbl_capital") .. ": " .. ArcadiaNexus.Format.HalfUnits(gs.chips2))
end

function R:RefreshCupTheme()
    local theme = GetCurrentTheme()
    for _, cup in ipairs(self._cups) do SetCupTexture(cup.tex, theme) end
    self:_RestCups()          -- der Fuß liegt je Motiv anders
end

function R:RefreshBallTex()
    local asset = GetBallAsset()
    for _, cup in ipairs(self._cups) do
        if cup.ballFrame and cup.ballFrame._tex then
            SetArt(cup.ballFrame._tex, asset)
        end
    end
end

-- ── IDLE ──────────────────────────────────────────────────────
function R:EnterIdleState()
    self:CancelAnimations()
    if self._slotMenu then self._slotMenu:Hide() end
    if ArcadiaNexus.UI.HideChoicePopup then ArcadiaNexus.UI.HideChoicePopup(self._canvas) end

    self:_ClearBetChips()
    if self._fieldFrame and ArcadiaNexus.UI then
        ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    end
    if self._capitalBox      then self._capitalBox:Hide()      end
    if self._betDisplay      then self._betDisplay:SetText("") end
    if self._stateLbl        then self._stateLbl:SetText(L("state_idle")) end
    self:_SetMood("lurk")

    if self._cupPool then self._cupPool:ReleaseAll() end
    if self._slotPool then self._slotPool:ReleaseAll() end
    self._cups = {}
    self._slotBtns = {}
    self._cupAtSlot = {}
    self._slotOfCup = {}

    if self._chipStackBtns then
        for _, btn in ipairs(self._chipStackBtns) do
            btn:EnableMouse(false)
            btn:SetAlpha(0.35)
            btn:Hide()
        end
    end
    if self._betResetBtn then
        self._betResetBtn:EnableMouse(false)
        self._betResetBtn:SetAlpha(0.35)
        self._betResetBtn:Hide()
    end

    self:_UpdateControlButtons("IDLE")
    if self._logoTex then self._logoTex:Show() end
    self:RefreshConfiguration()
end

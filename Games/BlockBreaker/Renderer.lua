-- ============================================================
--  BlockBreaker – Renderer.lua
--  Reine Darstellung. Schreibt NIEMALS in den Game-State.
--
--  Fenster nach docs/GDD/BlockBreaker/01_GDD.md §2 (Leinwand 600 × 498):
--    _fieldFrame    – Spielfeld 560 × 376 in der Öffnung
--    _borderFrame   – Rahmen 620 × 514 mit Kopfzeile und Leiste unter dem Feld, über Blöcken und Ball
--    _hud           – Anzeigen in Kopfzeile und Leiste, nie über dem Feld
--    _logoTex, _keyFrame, _flashFrame, _pauseOverlay, _diffContainer
--  Alle Bilder sind gemalt (assets/blb_*), Lagen darin: docs/GDD/BlockBreaker/03_CODEX_Auftrag_Paket_BC.md.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BB_Renderer = {}
local R = ArcadiaNexus.BB_Renderer

-- ── CFG – alle Layout-Konstanten zentral (Upvalue-Limit: max 60) ─
local CFG = {
    -- Asset-Pfad (Kurzreferenz)
    white8x8     = "Interface\\Buttons\\WHITE8X8",

    -- Logo
    logo_w       = 300,
    logo_h       = 300,
    logo_x       = -76,
    logo_y       = 0,

    -- Vorarbeiter: neben dem Logo und in der Leiste
    host_big     = 150,
    host_big_x   = 134,
    host_big_y   = -6,      -- durchsichtiger Rand unter dem Balken
    host_small   = 56,
    mood_t       = 1.5,
    breath       = 0.02,
    breath_t     = 3.2,

    -- Fenster (Spiel-px)
    canvas_w     = 600,
    canvas_h     = 498,
    frame_w      = 620,
    frame_h      = 514,
    field_x      = 20,      -- Öffnung ab linker oberer Ecke der Leinwand
    field_y      = 36,
    field_w      = 560,
    field_h      = 376,
    head_h       = 44,      -- Kopfzeile im Rahmen
    band_h       = 60,      -- Leiste unter dem Feld

    -- Leiste: Lagen ab ihrer linken oberen Ecke
    lives_x      = 74,
    heart        = 18,
    heart_step   = 20,
    hearts       = 5,
    combo_x      = 262,
    pu_x         = 344,
    pu_step      = 72,
    pu_w         = 66,
    pu_bar_h     = 6,
    pu_icon      = 32,
    pu_slots     = 3,

    -- Controls-Widgets
    dd_w         = 120,
    btn_w        = 144,
    btn_h        = 32,

    -- Fallende Power-Up-Drops
    pu_drop        = 26,

    -- Wand-Hit / Endgame-Glow (px relativ zum Feldrand)
    edge_thick        = 6,
    edge_cap_overlap  = 0.45,
    edge_left_x       = 3,
    edge_left_y       = 0,
    edge_left_pad     = 3,
    edge_right_x      = -3,
    edge_right_y      = 0,
    edge_right_pad    = 3,
    edge_top_x        = 0,
    edge_top_y        = -3,
    edge_top_pad      = 3,

    wave_delay   = 0.06,    -- Sprengung: Verzögerung je Welle, nur Anzeige

    -- Spielfeld-Objekte (Layout-Quelle: BB_Logic, Werte hier als Fallback)
    block_w      = 28,
    block_h      = 16,
    art_w        = 32,      -- Blockbild mit durchsichtigem Rand, mittig auf der Zelle
    art_h        = 16,
    field_cols   = 20,
    paddle_w     = 80,
    paddle_h     = 16,      -- Bildhöhe; das gemalte Paddle ist 12 px hoch, ringsum 2 px Rand
    paddle_pad   = 2,
    paddle_cap   = 14,      -- Breite der festen Endstücke im Bild, dazwischen wird gedehnt
    ball_size    = 12,
    block_top_pad = 12,
    block_ox     = 0,
}
local function SyncPlayfieldLayout()
    local L = ArcadiaNexus.BB_Logic
    if not L then return end
    if L.RefreshBlockMetrics then L:RefreshBlockMetrics() end
    CFG.field_w       = L.FIELD_W
    CFG.field_h       = L.FIELD_H
    CFG.block_w       = L.BLOCK_W
    CFG.block_h       = L.BLOCK_H
    CFG.field_cols    = L.FIELD_COLS
    CFG.block_top_pad = L.BLOCK_TOP_PAD
    CFG.block_ox      = L.BLOCK_OX
end
SyncPlayfieldLayout()

-- ── Tabellen (je 1 Upvalue) ───────────────────────────────────
local BB_ASSETS = {
    logo   = "Interface\\AddOns\\ArcadiaNexus\\Games\\BlockBreaker\\assets\\logo\\logo_blockbreaker",
}

local PU_TIMER_DEF = {
    big      = { r=0.3,  g=0.8,  b=1.0,  max=10 },
    fast     = { r=1.0,  g=0.5,  b=0.1,  max=8  },
    slow     = { r=0.4,  g=0.9,  b=0.4,  max=8  },
    small    = { r=1.0,  g=0.2,  b=0.2,  max=8  },
    strength = { r=1.0,  g=0.85, b=0.0,  max=8  },
}

-- ── Pfad-Konstanten (Strings, je 1 Upvalue) ──────────────────
local ART_PATH      = "Interface\\AddOns\\ArcadiaNexus\\Games\\BlockBreaker\\assets\\"
local function SetArt(tex, name) tex:SetTexture(ART_PATH .. "blb_" .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function CreateBlockPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "BlockBreaker.Blocks",
        create = function(poolParent)
            poolParentRef = poolParent
            local f = CreateFrame("Frame", nil, poolParent)
            local tex = f:CreateTexture(nil, "ARTWORK")
            tex:SetPoint("CENTER", f, "CENTER", 0, 0)
            tex:SetSize(CFG.art_w, CFG.art_h)
            f._tex = tex
            local iron = f:CreateTexture(nil, "ARTWORK", nil, 1)
            iron:SetPoint("CENTER", f, "CENTER", 0, 0)
            iron:SetSize(CFG.art_w, CFG.art_h)
            f._iron = iron
            return f
        end,
        onRelease = function(f)
            f:Hide()
            f:ClearAllPoints()
            f._row = nil
            f._col = nil
            f._rowIdx = nil
            f._blockType = nil
            if f._tex then
                f._tex:SetTexture(nil)
                f._tex:SetTexCoord(0, 1, 0, 1)
                f._tex:SetVertexColor(1, 1, 1)
                f._tex:SetAlpha(1)
                f._tex:SetDesaturated(false)
            end
            if poolParentRef then f:SetParent(poolParentRef) end
        end,
    })
end

local function CreateExtraBallPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "BlockBreaker.ExtraBalls",
        create = function(poolParent)
            poolParentRef = poolParent
            local bf = CreateFrame("Frame", nil, poolParent)
            bf:SetSize(CFG.ball_size, CFG.ball_size)
            local bft = bf:CreateTexture(nil, "ARTWORK")
            bft:SetAllPoints(bf)
            SetArt(bft, "ball")
            return bf
        end,
        onRelease = function(bf)
            bf:Hide()
            bf:ClearAllPoints()
            if poolParentRef then bf:SetParent(poolParentRef) end
        end,
    })
end

-- ── State ─────────────────────────────────────────────────────
R.frame          = nil
R._canvas        = nil
R._contentFrame  = nil
R._logoTex       = nil
R._fieldFrame    = nil
R._keyFrame      = nil
R._flashFrame    = nil
R._flashTex      = nil
R._pauseOverlay  = nil
R._diffContainer = nil
R._exitBtn       = nil
R._pauseBtn      = nil
R._resumeBtn     = nil
R._diffDropdown  = nil

R._ballFrame    = nil
R._paddleFrame  = nil
R._extraBalls   = {}
R._blockFrames  = {}
R._blockPool    = nil
R._extraBallPool = nil
R._fxLayer      = nil
R._trailDots    = {}
R._mainTrail    = {}
R._extraTrails  = {}
R._shards       = {}
R._waves        = {}    -- noch nicht gezeigte Blöcke einer Sprengung
R._pops         = {}
R._popFS        = {}
R._paddleSquashT = 0
R._comboFlashT  = 0
R._comboFlashFS = nil
R._puDropFrame  = nil
R._flashFrame   = nil
R._puSlots      = nil

R._scoreFS      = nil
R._levelFS      = nil
R._hearts       = nil
R._timeFS       = nil
R._endlessFS    = nil

R._lastDiff = "easy"
R.state     = "IDLE"

R._flashR, R._flashG, R._flashB = 1, 0.2, 0.2

local _moodGuard = ArcadiaNexus.TimerGuard.New()

-- ── Registrierung (Datei-Ebene) ───────────────────────────────
ArcadiaNexus.RegisterGame({ save = { slots = 3 },
    id        = "BLOCKBREAKER",
    label     = "BlockBreaker",
    category  = "ARCADE",
    renderer  = "BB_Renderer",
    engine    = "BB_Engine",
    container = "_bbContainer",
    logo      = "Interface\\AddOns\\ArcadiaNexus\\Games\\BlockBreaker\\assets\\logo\\logo_blockbreaker",
    xp        = 10,
    -- Gamepad (Roadmap 1.5, Schritt 6): derselbe Weg wie die Tastatur (E:HandleKeyDown/Up).
    input = {
        actions = {
            { id = "LEFT",   key = "LEFT",  pad = "PADDLEFT",   hold = true, labelKey = "pad_action_left" },
            { id = "RIGHT",  key = "RIGHT", pad = "PADDRIGHT",  hold = true, labelKey = "pad_action_right" },
            { id = "LAUNCH", key = "SPACE", pad = "PAD1",       labelKey = "pad_action_launch" },
            { id = "PAUSE",  key = "P",     pad = "PADFORWARD", labelKey = "pad_action_pause" },
        },
        send = function(key, down)
            local E = ArcadiaNexus.BB_Engine
            if not down then E:HandleKeyUp(key); return end
            if E.state ~= "IDLE" and E.state ~= "GAMEOVER" then E:HandleKeyDown(key) end
        end,
    },
})

-- ══════════════════════════════════════════════════════════════
--  INIT
-- ══════════════════════════════════════════════════════════════

function R:Init()
    local S = ArcadiaNexus.BB_Settings
    self._lastDiff = (S and S:Get("difficulty")) or "easy"

    self:_CreateMainFrame()
    if not self.frame then return end
    self:_CreateContentFrame()
    self:_CreateFieldFrame()
    self:_CreateHUD()
    self:_CreateLogo()
    self:_CreateBallAndPaddle()
    self:_CreateFlash()
    self:_CreateFx()
    self:_CreatePUBar()
    self:_CreateKeyFrame()
    self:_CreateControls()
    self:_CreateSlotMenu()
    self:_CreatePauseOverlay()
    self:EnterIdleState()
end

-- ── _CreateMainFrame ──────────────────────────────────────────
function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_BB_Container",
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    local inner = CreateFrame("Frame", nil, self._canvas)
    inner:SetSize(CFG.canvas_w, CFG.canvas_h)
    inner:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    self._contentFrame = inner
    ArcadiaNexus._bbContainer = f
    f:SetScript("OnHide", function()
        R:HideRunMap()
        local E=ArcadiaNexus.BB_Engine
        if E.state=="MAP" and not E._sessionId then E:SaveAndPause() end
        ArcadiaNexus.GameSession:HandleRendererHide("BLOCKBREAKER", ArcadiaNexus.BB_Engine, function(E)
            if E.state ~= "IDLE" and E.state ~= "GAMEOVER" then
                E:SaveAndPause()
            end
        end)
        if ArcadiaNexus.BB_Engine.state=="IDLE" then R:EnterIdleState() end
    end)
end

-- ── _CreateContentFrame ───────────────────────────────────────
function R:_CreateContentFrame()
    -- Inner wrapper sits on the games canvas; controls live on the panel footer.
end

-- ── HUD ───────────────────────────────────────────────────────
function R:_CreateHUD()
    local border = self._borderFrame
    if not border then return end
    local hud = CreateFrame("Frame", nil, border)
    hud:SetAllPoints(border)
    hud:SetFrameLevel(border:GetFrameLevel() + 2)
    hud:Hide()
    self._hud = hud

    local field = self._fieldFrame
    local function label(font, point, x, y, justify)
        local fs = hud:CreateFontString(nil, "OVERLAY", font)
        fs:SetPoint(point, field, y > 0 and "TOPLEFT" or "BOTTOMLEFT", x, y)
        fs:SetJustifyH(justify or "LEFT")
        fs:SetTextColor(0.95, 0.85, 0.4)
        fs:SetText("")
        return fs
    end
    local head = CFG.head_h / 2
    self._levelFS   = label("GameFontNormal", "LEFT", 14, head)
    self._scoreFS   = label("GameFontNormal", "RIGHT", 410, head, "RIGHT")
    self._timeFS    = label("GameFontNormal", "RIGHT", 546, head, "RIGHT")
    self._hearts = {}
    for i = 1, CFG.hearts do
        local heart = hud:CreateTexture(nil, "ARTWORK")
        heart:SetSize(CFG.heart, CFG.heart)
        heart:SetPoint("LEFT", field, "BOTTOMLEFT", CFG.lives_x + (i - 1) * CFG.heart_step, -20)
        SetArt(heart, "heart")
        self._hearts[i] = heart
    end
    self._endlessFS = label("GameFontNormalSmall", "LEFT", CFG.lives_x, -43)
    self._comboFS   = label("GameFontNormalLarge", "CENTER", CFG.combo_x, -20, "CENTER")
    self._ballsFS   = label("GameFontNormalSmall", "CENTER", CFG.combo_x, -43, "CENTER")

    -- Mausfläche über Combo und Bällen für die Erklärung
    local help = CreateFrame("Frame", nil, hud)
    help:SetSize(140, CFG.band_h - 8)
    help:SetPoint("CENTER", field, "BOTTOMLEFT", CFG.combo_x, -CFG.band_h / 2)
    self._comboHelp = help
end

function R:_SetHearts(lives)
    for i, heart in ipairs(self._hearts or {}) do
        local v = i <= lives and 1 or 0.25
        heart:SetVertexColor(v, v, v)
    end
end

-- ── Öffentliche Schnittstelle für Werkzeuge (PLAN_DEVMODE Schritt 7) ─────────────────
-- Die Dev-Leiste (Power-ups, Levelsprung, F8) liegt im Dev-Addon (ArcadiaNexusEditors/Dev/BlockBreakerPanel.lua).
-- Das Spiel bietet dafür nur diese beiden neutralen Methoden und die Einstiegspunkte im Engine (DevGoToLevel,
-- DevDropPowerUp mit IsDevMode-Schranke und devPlaytest-Schutz). Ohne Aufrufer haben sie keine Wirkung.
--   R:SetLayoutPreview(on)  – im Leerlauf zeigt das HUD Beispielwerte (Zeit, Punkte, Herzen, Power-up-Balken)
--   R:SuspendKeyboard(on)   – Spieltastatur ruhen lassen, solange ein Eingabefeld eines Werkzeugs Fokus hat
function R:SetLayoutPreview(on)
    self._layoutPreview = on and true or nil
    if self.state ~= "IDLE" then return end
    if self._layoutPreview then
        self:_ApplyLayoutPreview()
    else
        self:_SetHudShown(false)
        self:_HidePuSlots()
    end
end

function R:SuspendKeyboard(on)
    if not self._keyFrame then return end
    local play = self.state == "PLAYING" or self.state == "PAUSED"
    self._keyFrame:EnableKeyboard(play and not on)
end

function R:_HidePuSlots()
    for _, s in ipairs(self._puSlots or {}) do s.box:Hide() end
end

--- Ein Platz der Leiste: Symbol der Kapsel und Balken für die Restzeit.
function R:_ShowPuSlot(s, key, secs)
    local def = PU_TIMER_DEF[key]
    if s.key ~= key then
        s.key = key
        SetArt(s.icon, "pu_" .. key)
        s.fill:SetColorTexture(def.r, def.g, def.b, 1)
    end
    s.fill:SetWidth(math.max(1, CFG.pu_w * math.max(0, math.min(1, secs / def.max))))
    s.box:Show()
end

-- Beispielwerte, damit das Layout ohne laufende Kapsel sichtbar ist.
function R:_FillLayoutPuPreview()
    local demo = { { "big", 8 }, { "fast", 5 }, { "strength", 3 } }
    for i, s in ipairs(self._puSlots or {}) do self:_ShowPuSlot(s, demo[i][1], demo[i][2]) end
end

function R:_ApplyLayoutPreview()
    if not self._layoutPreview or self.state ~= "IDLE" then return false end
    local L = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
    if self._hud then self._hud:Show() end
    if self._levelFS then self._levelFS:SetText((L["lbl_level"] or "Level") .. " 4") end
    if self._scoreFS then self._scoreFS:SetText((L["lbl_score"] or "Punkte") .. ": 12500") end
    if self._timeFS then self._timeFS:SetText((L["lbl_time"] or "Zeit") .. ": 01:23") end
    self:_SetHearts(3)
    self:_FillLayoutPuPreview()
    return true
end

function R:_SetHudShown(shown)
    local vis = shown or (self.state == "IDLE" and self._layoutPreview)
    if self._hud then self._hud:SetShown(vis and true or false) end
    if not vis then self:_HidePuSlots() end
end

-- ── _CreateFieldFrame ─────────────────────────────────────────
function R:_CreateFieldFrame()
    local cf = self._contentFrame
    local field = CreateFrame("Frame", nil, cf)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", cf, "TOPLEFT", CFG.field_x, -CFG.field_y)
    local back = field:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(field)
    SetArt(back, "quarry")      -- ein Bild für Feld und Leiste, die Leiste liegt auf dem Rahmen
    local share = CFG.field_h / (CFG.field_h + CFG.band_h)
    back:SetTexCoord(0, 1, 0, share)
    self._fieldFrame = field

    -- Rahmen über Blöcken, Ball und fallenden Kapseln: Was unten aus dem Feld fällt, verschwindet hinter der Leiste.
    local border = CreateFrame("Frame", nil, cf)
    border:SetSize(CFG.frame_w, CFG.frame_h)
    border:SetPoint("CENTER", cf, "CENTER", 0, 0)
    border:SetFrameLevel(field:GetFrameLevel() + 10)
    self._borderFrame = border
    local bar = border:CreateTexture(nil, "BACKGROUND")
    bar:SetSize(CFG.field_w, CFG.band_h)
    bar:SetPoint("TOP", border, "TOP", 0, -(CFG.head_h + CFG.field_h))
    SetArt(bar, "quarry")
    bar:SetTexCoord(0, 1, share, 1)
    local frame = border:CreateTexture(nil, "BORDER")
    frame:SetAllPoints(border)
    SetArt(frame, "frame")
end

-- ── _CreateLogo ───────────────────────────────────────────────
function R:_CreateLogo()
    local UI = ArcadiaNexus.UI
    self._logoTex = UI.CreateGameLogo(
        self._fieldFrame,
        BB_ASSETS.logo,
        { w=CFG.logo_w, h=CFG.logo_h, x=CFG.logo_x, y=CFG.logo_y }
    )
    -- Vorarbeiter: groß auf der Leistenkante neben dem Logo, klein in der Leiste während des Spiels
    local hostFrame = CreateFrame("Frame", nil, self._fieldFrame)
    hostFrame:SetSize(CFG.host_big, CFG.host_big)
    hostFrame:SetPoint("BOTTOM", self._fieldFrame, "BOTTOM", CFG.host_big_x, CFG.host_big_y)
    self._hostBig = hostFrame
    local big = hostFrame:CreateTexture(nil, "ARTWORK")
    big:SetSize(CFG.host_big, CFG.host_big)
    big:SetPoint("BOTTOM")
    SetArt(big, "foreman_work")
    self._hostBigTex = big
    local small = self._hud:CreateTexture(nil, "ARTWORK")
    small:SetSize(CFG.host_small, CFG.host_small)
    small:SetPoint("TOPLEFT", self._fieldFrame, "BOTTOMLEFT", 4, -3)
    self._hostSmall = small
    self:_ResetMood()
end

--- Atmen in der Startansicht: Das Bild hängt an der Unterkante, darum bleibt der Balken stehen.
function R:_SetBreath(on)
    ArcadiaNexus.GameLoop.StopAnimation(self._hostBig)
    self._hostBigTex:SetHeight(CFG.host_big)
    if not on or self:_ReducedMotion() then return end
    local t = 0
    ArcadiaNexus.GameLoop.Animate(self._hostBig, function(dt)
        t = (t + dt) % CFG.breath_t
        self._hostBigTex:SetHeight(CFG.host_big * (1 + CFG.breath * (1 - math.cos(t / CFG.breath_t * 2 * math.pi)) / 2))
    end)
end

-- ── Stimmung des Vorarbeiters in der Leiste: work, cheer, shock ──
function R:_SetMood(mood)
    _moodGuard:Cancel()
    if mood == self._mood then return end
    self._mood = mood
    SetArt(self._hostSmall, "foreman_" .. mood)
end

function R:_ResetMood() self:_SetMood("work") end

--- Kurze Regung, danach arbeitet er weiter.
function R:_React(mood)
    self:_SetMood(mood)
    _moodGuard:After(CFG.mood_t, function() R:_ResetMood() end)
end

function R:_SetStartArt(shown)
    if self._logoTex then self._logoTex:SetShown(shown) end
    if self._hostBig then
        self._hostBig:SetShown(shown)
        self:_SetBreath(shown)
    end
end

-- ── Ball + Paddle + PU-Drop ───────────────────────────────────
function R:_CreateBallAndPaddle()
    local field = self._fieldFrame
    if not field then return end

    -- Ball: Textur-Frame
    local ball = CreateFrame("Frame", nil, field)
    ball:SetSize(CFG.ball_size, CFG.ball_size)
    local ballTex = ball:CreateTexture(nil, "ARTWORK")
    ballTex:SetAllPoints(ball)
    SetArt(ballTex, "ball")
    ball:Hide()
    self._ballFrame = ball

    -- Paddle: Endstücke fest, Mittelstück gedehnt
    local paddle = CreateFrame("Frame", nil, field)
    paddle:SetSize(CFG.paddle_w, CFG.paddle_h)
    local cap = CFG.paddle_cap / 64     -- das Bild ist 64 × 16 px groß
    local function part(from, to)
        local tex = paddle:CreateTexture(nil, "ARTWORK")
        SetArt(tex, "paddle")
        tex:SetTexCoord(from, to, 0, 1)
        return tex
    end
    local left, mid, right = part(0, cap), part(cap, 1 - cap), part(1 - cap, 1)
    left:SetWidth(CFG.paddle_cap)
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    right:SetWidth(CFG.paddle_cap)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    mid:SetPoint("TOPLEFT", left, "TOPRIGHT")
    mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    paddle._parts = { left, mid, right }
    paddle:Hide()
    self._paddleFrame = paddle

    -- Power-Up-Drop: wird als Pool verwaltet (siehe _puDropPool)
    -- Einzel-Frame nicht mehr verwendet — Pool wird in UpdatePhysics aufgebaut
    self._puDropPool  = {}   -- { frame, _tex } Pool für mehrere gleichzeitige Drops
    self._puDropFrame = nil  -- Legacy-Referenz, nicht mehr genutzt
end

-- ── _CreateFlash ──────────────────────────────────────────────
function R:_CreateFlash()
    local field = self._fieldFrame
    local flash = CreateFrame("Frame", nil, field)
    flash:SetAllPoints(field)
    flash:SetFrameStrata("HIGH")
    local ft = flash:CreateTexture(nil, "OVERLAY")
    ft:SetAllPoints(flash)
    ft:SetTexture(CFG.white8x8)
    ft:SetVertexColor(1, 1, 1, 0)
    self._fxOnUpdate = function(dt)
        local a = select(4, ft:GetVertexColor())
        if a and a > 0.001 then
            ft:SetVertexColor(R._flashR, R._flashG, R._flashB, math.max(0, a - dt * 4))
        end
    end
    -- Ausblenden über GameLoop (PLAN_AUDIT_2026-11-22, G-06); der Loop-Frame hängt am Blitz und ruht mit ihm.
    self._fxLoop = ArcadiaNexus.GameLoop.Create(nil, flash)
    self._fxLoopOpts = { stateCheck = function() return flash:IsVisible() end }
    self._fxLoop:Start(self._fxOnUpdate, self._fxLoopOpts)
    self._flashFrame = flash
    self._flashTex   = ft
end

function R:_SetFxDriver(active)
    local flash = self._flashFrame
    if not flash or not self._fxLoop then return end
    if active then
        self._fxLoop:Start(self._fxOnUpdate, self._fxLoopOpts)
        flash:Show()
        return
    end
    self:_ClearFx()
    if self._flashTex then
        self._flashTex:SetVertexColor(self._flashR or 1, self._flashG or 1, self._flashB or 1, 0)
    end
    self._fxLoop:Stop()
    flash:Hide()
end

function R:_CreateFx()
    local field = self._fieldFrame
    if not field then return end
    local layer = CreateFrame("Frame", nil, field)
    layer:SetAllPoints(field)
    layer:SetFrameLevel(field:GetFrameLevel() + 6)
    self._fxLayer = layer

    local comboFS = field:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    comboFS:SetPoint("CENTER", field, "TOP", 0, -36)
    comboFS:SetTextColor(1, 0.82, 0.2)
    comboFS:SetText("")
    comboFS:Hide()
    self._comboFlashFS = comboFS

    self._trailDots = {}
    self._mainTrail = {}
    self._extraTrails = {}
    self._shards = {}
    self._sprites = {}
    self._pops = {}
    self._popFS = {}
    self._paddleSquashT = 0
    self._comboFlashT = 0
    self._serveHintArmed = false
    self._edgeFlashT = { left = 0, right = 0, top = 0 }

    local edgeParent = self._borderFrame or field
    local edgeFrame = CreateFrame("Frame", nil, edgeParent)
    edgeFrame:SetAllPoints(field)
    local edgeLvl = (self._borderFrame and self._borderFrame:GetFrameLevel() or field:GetFrameLevel()) + 3
    edgeFrame:SetFrameLevel(edgeLvl)
    self._edgeFrame = edgeFrame

    local thick = CFG.edge_thick or 12
    local capOver = CFG.edge_cap_overlap or 0.45
    local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
    local function makePart(w, h, rounded)
        local tex = edgeFrame:CreateTexture(nil, "OVERLAY")
        tex:SetTexture(CFG.white8x8)
        tex:SetBlendMode("ADD")
        tex:SetSize(w, h)
        tex:SetVertexColor(1, 1, 1)
        tex:SetAlpha(0)
        tex:Hide()
        if rounded and edgeFrame.CreateMaskTexture and tex.AddMaskTexture then
            local mask = edgeFrame:CreateMaskTexture()
            mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(tex)
            tex:AddMaskTexture(mask)
        end
        return tex
    end
    local function packBar(thickW, thickH, barPoint, barRel, ox, oy, pad, vertical)
        local cap = thick
        local bar
        if vertical then
            bar = makePart(thick, math.max(8, CFG.field_h - pad * 2 - cap), false)
        else
            bar = makePart(math.max(8, CFG.field_w - pad * 2 - cap), thick, false)
        end
        bar:SetPoint(barPoint, field, barRel or barPoint, ox, oy)
        local capA = makePart(cap, cap, true)
        local capB = makePart(cap, cap, true)
        if vertical then
            capA:SetPoint("BOTTOM", bar, "TOP", 0, -cap * capOver)
            capB:SetPoint("TOP", bar, "BOTTOM", 0, cap * capOver)
        else
            capA:SetPoint("RIGHT", bar, "LEFT", cap * capOver, 0)
            capB:SetPoint("LEFT", bar, "RIGHT", -cap * capOver, 0)
        end
        return { bar = bar, capA = capA, capB = capB }
    end
    self._edgeTex = {
        left  = packBar(thick, nil, "LEFT",  "LEFT",
            CFG.edge_left_x or 14, CFG.edge_left_y or 0, CFG.edge_left_pad or 14, true),
        right = packBar(thick, nil, "RIGHT", "RIGHT",
            CFG.edge_right_x or -14, CFG.edge_right_y or 0, CFG.edge_right_pad or 14, true),
        top   = packBar(nil, thick, "TOP",   "TOP",
            CFG.edge_top_x or 0, CFG.edge_top_y or -14, CFG.edge_top_pad or 14, false),
    }

    local hint = layer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetTextColor(1, 0.85, 0.35)
    hint:Hide()
    self._serveHintFS = hint
end

function R:_ReducedMotion()
    local S = ArcadiaNexus.BB_Settings
    return S and S:Get("reducedMotion") == true
end

function R:_ClearFx()
    self._mainTrail = {}
    self._extraTrails = {}
    self._shards = {}
    self._sprites = {}
    self._pops = {}
    self._paddleSquashT = 0
    self._comboFlashT = 0
    self._edgeFlashT = { left = 0, right = 0, top = 0 }
    if self._comboFlashFS then
        self._comboFlashFS:SetText("")
        self._comboFlashFS:Hide()
    end
    if self._serveHintFS then self._serveHintFS:Hide() end
    if self._edgeTex then
        for _, pack in pairs(self._edgeTex) do
            for _, tex in pairs(pack) do
                if tex and tex.SetAlpha then
                    tex:SetAlpha(0)
                    tex:Hide()
                end
            end
        end
    end
    for i = 1, #(self._trailDots or {}) do
        self._trailDots[i]:Hide()
    end
    for i = 1, #(self._shardDots or {}) do
        self._shardDots[i]:Hide()
    end
    for i = 1, #(self._spriteDots or {}) do
        self._spriteDots[i]:Hide()
    end
    for i = 1, #(self._popFS or {}) do
        self._popFS[i]:Hide()
    end
end

function R:_AcquireTrailDot(i)
    local f = self._trailDots[i]
    if f then return f end
    local parent = self._fxLayer or self._fieldFrame
    f = CreateFrame("Frame", nil, parent)
    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(f)
    SetArt(tex, "fx_glow")
    tex:SetBlendMode("ADD")
    f._tex = tex
    self._trailDots[i] = f
    return f
end

function R:_SpawnPop(x, y, text, r, g, b)
    local Fx = ArcadiaNexus.BB_Fx
    if not Fx then return end
    self._pops[#self._pops + 1] = Fx.Popup(x, y, text, r, g, b)
end

function R:_SpawnShards(x, y, r, g, b, n)
    if self:_ReducedMotion() then return end
    local Fx = ArcadiaNexus.BB_Fx
    if not Fx then return end
    n = n or 5
    for i = 1, n do
        self._shards[#self._shards + 1] = Fx.Shard(x, y, r, g, b)
    end
end

--- Gemalter Effekt, der wächst und verblasst. art: fx_blast, fx_glow (Licht) oder fx_dust; wait: Verzögerung in s.
function R:_SpawnSprite(art, x, y, size, r, g, b, wait)
    if self:_ReducedMotion() then return end
    self._sprites[#self._sprites + 1] = ArcadiaNexus.BB_Fx.Sprite(art, x, y, size, r, g, b, wait)
end

function R:_DrawSprites()
    local Fx = ArcadiaNexus.BB_Fx
    self._spriteDots = self._spriteDots or {}
    for i, s in ipairs(self._sprites) do
        local tex = self._spriteDots[i]
        if not tex then
            tex = self._fxLayer:CreateTexture(nil, "ARTWORK")
            self._spriteDots[i] = tex
        end
        if tex._art ~= s.art then
            tex._art = s.art
            SetArt(tex, s.art)
            tex:SetBlendMode(s.art == "fx_dust" and "BLEND" or "ADD")
        end
        local u = 1 - math.min(1, s.t / Fx.SPRITE_TTL)      -- 0 bis 1
        local size = s.size * (0.45 + 0.55 * u)
        tex:SetSize(size, size)
        tex:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", s.x, -s.y)
        tex:SetVertexColor(s.r, s.g, s.b, 1 - u * u)
        tex:SetShown(s.t <= Fx.SPRITE_TTL)                  -- darüber: Welle ist noch nicht dran
    end
    for i = #self._sprites + 1, #self._spriteDots do self._spriteDots[i]:Hide() end
end

function R:_BlockCenter(row, col)
    local cx = CFG.block_ox + (col - 0.5) * CFG.block_w
    local cy = CFG.block_top_pad + (row - 0.5) * CFG.block_h
    return cx, cy
end

function R:_TickFx(gs, dt)
    local Fx = ArcadiaNexus.BB_Fx
    local field = self._fieldFrame
    if not Fx or not field then return end
    dt = dt or 0
    local reduced = self:_ReducedMotion()

    if gs.ballDocked or not gs.ballActive then
        self._mainTrail = {}
    elseif not reduced then
        self._mainTrail = Fx.PushTrail(self._mainTrail, gs.ballX, gs.ballY, Fx.TrailMax(gs, false))
    else
        self._mainTrail = {}
    end

    self._extraTrails = self._extraTrails or {}
    if reduced then
        self._extraTrails = {}
    else
        local extraMax = Fx.TrailMax(gs, true)
        for i = 1, #(gs.balls or {}) do
            local b = gs.balls[i]
            self._extraTrails[i] = Fx.PushTrail(self._extraTrails[i] or {}, b.x, b.y, extraMax)
        end
        for i = #(gs.balls or {}) + 1, #self._extraTrails do
            self._extraTrails[i] = nil
        end
    end

    self:_TickWaves(dt)
    Fx.TickList(self._shards, dt)
    Fx.TickList(self._pops, dt)
    Fx.TickList(self._sprites, dt)
    self:_DrawSprites()

    if self._comboFlashT and self._comboFlashT > 0 then
        self._comboFlashT = self._comboFlashT - dt
        if self._comboFlashT <= 0 and self._comboFlashFS then
            self._comboFlashFS:Hide()
        end
    end

    local tr, tg, tb = Fx.LAMP[1], Fx.LAMP[2], Fx.LAMP[3]
    self._edgeFlashT = self._edgeFlashT or { left = 0, right = 0, top = 0 }
    local flashTtl = Fx.EDGE_FLASH_TTL or 0.14
    for side, t in pairs(self._edgeFlashT) do
        if t > 0 then
            self._edgeFlashT[side] = math.max(0, t - dt)
        end
    end
    local endgame = (gs.blocksLeft or 99) <= (Fx.ENDGAME_BLOCKS or 5) and (gs.blocksLeft or 0) > 0
    local pulse = 0
    if endgame and not reduced then
        pulse = 0.35 + 0.30 * (0.5 + 0.5 * math.sin((gs.elapsedSecs or 0) * 6))
    elseif endgame then
        pulse = 0.28
    end
    if self._edgeTex then
        for side, pack in pairs(self._edgeTex) do
            local hit = 0
            local remain = self._edgeFlashT[side] or 0
            if remain > 0 then hit = remain / flashTtl end
            local a = math.max(hit, pulse)
            for _, tex in pairs(pack) do
                if tex and tex.SetVertexColor then
                    if a > 0.02 then
                        tex:SetVertexColor(tr, tg, tb)
                        tex:SetAlpha(a)
                        tex:Show()
                    else
                        tex:SetAlpha(0)
                        tex:Hide()
                    end
                end
            end
        end
    end
    local used = 0
    local function drawTrail(trail, alphaMul, sizeMul)
        if not trail then return end
        local n = #trail
        for i = 1, n do
            used = used + 1
            local p = trail[i]
            local u = i / n
            local f = self:_AcquireTrailDot(used)
            local sz = CFG.ball_size * (0.7 + u * 0.7) * (sizeMul or 1)     -- der Schein füllt nur die Bildmitte
            f:SetParent(self._fxLayer or field)
            f:SetFrameLevel((self._fxLayer and self._fxLayer:GetFrameLevel() or field:GetFrameLevel()) + 1)
            f:SetSize(sz, sz)
            f:ClearAllPoints()
            f:SetPoint("CENTER", field, "TOPLEFT", p.x, -p.y)
            if f._tex then
                f._tex:SetVertexColor(tr, tg, tb)
                f._tex:SetAlpha(u * 0.45 * (alphaMul or 1))
            end
            f:Show()
        end
    end
    drawTrail(self._mainTrail, 1.0, 1.0)
    for i = 1, #(self._extraTrails or {}) do
        drawTrail(self._extraTrails[i], 0.55, 0.85)
    end
    for i = used + 1, #(self._trailDots or {}) do
        self._trailDots[i]:Hide()
    end

    self:_EnsureBlockPools()
    self._shardDots = self._shardDots or {}
    local su = 0
    if not reduced then
        for i = 1, #self._shards do
            local s = self._shards[i]
            su = su + 1
            local f = self._shardDots[su]
            if not f then
                f = CreateFrame("Frame", nil, self._fxLayer or field)
                local tex = f:CreateTexture(nil, "ARTWORK")
                tex:SetAllPoints(f)
                SetArt(tex, "fx_shard")
                f._tex = tex
                self._shardDots[su] = f
            end
            f:SetParent(self._fxLayer or field)
            f:SetFrameLevel((self._fxLayer and self._fxLayer:GetFrameLevel() or field:GetFrameLevel()) + 2)
            f:SetSize(s.size, s.size)
            f:ClearAllPoints()
            f:SetPoint("CENTER", field, "TOPLEFT", s.x, -s.y)
            local a = math.max(0, (s.t or 0) / Fx.SHARD_TTL)
            f._tex:SetRotation(s.rot + s.spin * (Fx.SHARD_TTL - s.t))
            f._tex:SetVertexColor(s.r, s.g, s.b, a)
            f:Show()
        end
    end
    for i = su + 1, #self._shardDots do
        self._shardDots[i]:Hide()
    end

    for i = 1, #self._pops do
        local p = self._pops[i]
        local fs = self._popFS[i]
        if not fs then
            fs = (self._fxLayer or field):CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            self._popFS[i] = fs
        end
        local u = (p.t or 0) / Fx.POP_TTL
        fs:ClearAllPoints()
        fs:SetPoint("CENTER", field, "TOPLEFT", p.x, -p.y)
        fs:SetText(p.text or "")
        fs:SetTextColor(p.r, p.g, p.b, u)
        fs:Show()
    end
    for i = #self._pops + 1, #(self._popFS or {}) do
        self._popFS[i]:Hide()
    end
end

-- ── Power-Up-Status-Bar ───────────────────────────────────────
function R:_CreatePUBar()
    local hud = self._hud
    if not hud then return end
    self._puSlots = {}
    for i = 1, CFG.pu_slots do
        local box = CreateFrame("Frame", nil, hud)
        box:SetSize(CFG.pu_w, CFG.band_h - 12)
        box:SetPoint("TOPLEFT", self._fieldFrame, "BOTTOMLEFT", CFG.pu_x + (i - 1) * CFG.pu_step, -8)
        local icon = box:CreateTexture(nil, "ARTWORK")
        icon:SetSize(CFG.pu_icon, CFG.pu_icon)
        icon:SetPoint("TOP", box, "TOP", 0, -1)
        local bg = box:CreateTexture(nil, "ARTWORK")
        bg:SetSize(CFG.pu_w, CFG.pu_bar_h)
        bg:SetPoint("BOTTOM", box, "BOTTOM", 0, 2)
        bg:SetColorTexture(0.05, 0.04, 0.03, 1)
        local fill = box:CreateTexture(nil, "ARTWORK", nil, 1)
        fill:SetHeight(CFG.pu_bar_h)
        fill:SetPoint("LEFT", bg, "LEFT", 0, 0)
        box:Hide()
        local slot = { box = box, icon = icon, fill = fill }
        box:EnableMouse(true)
        box:SetScript("OnEnter", function(f)
            local loc = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
            GameTooltip:SetOwner(f, "ANCHOR_TOP")
            GameTooltip:SetText(loc["pu_" .. slot.key])
            GameTooltip:AddLine(loc.powerup_help, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        box:SetScript("OnLeave", function() GameTooltip:Hide() end)
        self._puSlots[i] = slot
    end
end

function R:_UpdatePUBar(gs)
    if not gs then return end
    if self.state == "IDLE" and self._layoutPreview then
        self:_FillLayoutPuPreview()
        return
    end
    local active = {}
    local timerFields = {
        { field="bigTimer",      key="big"      },
        { field="fastTimer",     key="fast"     },
        { field="slowTimer",     key="slow"     },
        { field="smallTimer",    key="small"    },
        { field="strengthTimer", key="strength" },
    }
    for i = 1, #timerFields do
        local entry = timerFields[i]
        local t = gs[entry.field]
        if t and t > 0 then
            active[#active + 1] = { key = entry.key, t = t }
        end
    end
    table.sort(active, function(a, b) return a.t < b.t end)
    for i, s in ipairs(self._puSlots or {}) do
        local pu = active[i]
        if pu then self:_ShowPuSlot(s, pu.key, pu.t) else s.box:Hide() end
    end
end

-- ── _CreateKeyFrame ───────────────────────────────────────────
function R:_CreateKeyFrame()
    local field = self._fieldFrame
    -- Unbenannt: benannte Frames + SetPropagateKeyboardInput im Handler tainten.
    local kf = CreateFrame("Frame", nil, field)
    kf:SetAllPoints(field)
    kf:EnableKeyboard(false)
    ArcadiaNexus.UI.SetKeyPropagation(kf, true)
    kf:SetScript("OnKeyDown",function(self,key)
        local E=ArcadiaNexus.BB_Engine
        local mapped=key=="A" or key=="LEFT" or key=="D" or key=="RIGHT" or key=="SPACE" or key=="P" or key=="ESCAPE"
        local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or E and E:DialogOpen()
        -- Dev-Tasten (F8) übernimmt nur ein angemeldetes Dev-Addon (PLAN_DEVMODE Schritt 7).
        if not focus and ArcadiaNexus.DevKey and ArcadiaNexus.DevKey("BLOCKBREAKER", key) then
            ArcadiaNexus.UI.SetKeyPropagation(self, false)
            return
        end
        local active=E and E.state~="IDLE" and E.state~="GAMEOVER"
        ArcadiaNexus.UI.SetKeyPropagation(self, not (mapped and active and not focus))
        if E and mapped and active then E:HandleKeyDown(key) end
    end)
    kf:SetScript("OnKeyUp",function(_,key)
        local E=ArcadiaNexus.BB_Engine; if E then E:HandleKeyUp(key) end
    end)
    self._keyFrame = kf
end

-- ── _CreateControls ───────────────────────────────────────────
function R:_CreateControls()
    local UI = ArcadiaNexus.UI
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf
    self._controlsY = bar.y
    local L  = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")

    -- Dummy-Container (für _diffContainer-Checks)
    local ctrl = CreateFrame("Frame", nil, cf)
    ctrl:SetSize(1, 1)
    ctrl:SetPoint("BOTTOM", cf, "BOTTOM", 0, bar.y.button)
    self._diffContainer = ctrl

    -- Difficulty-Dropdown (Segment 1)
    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    local diffOptions = {
        { key = "easy",   label = L["diff_easy"]   or "Einfach" },
        { key = "normal", label = L["diff_normal"] or "Normal"  },
        { key = "hard",   label = L["diff_hard"]   or "Schwer"  },
    }
    local dd = UI.CreateSimpleDropdown(
        ddAnchor, 0, 0, CFG.dd_w, "",
        diffOptions,
        function()
            local S = ArcadiaNexus.BB_Settings
            return (S and S:Get("difficulty")) or "easy"
        end,
        function(key)
            local S = ArcadiaNexus.BB_Settings
            if S then S:Set("difficulty", key) end
            self._lastDiff = key
        end
    )
    self._diffDropdown = dd

    -- Start (IDLE) / Beenden (Menü + Spiel)
    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"] or "Spiel starten", CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        R:EnterSlotMenu()
    end)
    self._startBtn = startBtn

    local exitBtn = UI.CreateArcadiaButton(cf, L["btn_exit"] or "Beenden", CFG.btn_w, CFG.btn_h)
    exitBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    exitBtn:SetScript("OnClick", function()
        if R.state == "MENU" then
            R:EnterIdleState()
            return
        end
        local E = ArcadiaNexus.BB_Engine
        if not E then return end
        if E.state ~= "IDLE" then
            if E.state == "GAMEOVER" then
                E:StopGame()
            else
                E:SaveAndPause()
                R:EnterIdleState()
            end
        end
    end)
    exitBtn:Hide()
    self._exitBtn = exitBtn

    -- Pause-Button
    local pauseBtn = UI.CreateArcadiaButton(cf, L["btn_pause"] or "Pause", CFG.btn_w, CFG.btn_h)
    pauseBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    pauseBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.BB_Engine
        if not E then return end
        if E.state == "PLAYING" or E.state == "RESPAWNING" or E.state == "LEVEL_CLEAR" then
            E:Pause()
        elseif E.state == "PAUSED" then
            E:Resume()
        end
    end)
    pauseBtn:Hide()
    self._pauseBtn = pauseBtn
end

function R:_CreateSlotMenu()
    local UI = ArcadiaNexus.UI
    local L  = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
    local S  = ArcadiaNexus.BB_Settings
    if not UI or not UI.CreateSaveSlotMenu or not self._fieldFrame then return end

    self._slotMenu = UI.CreateSaveSlotMenu({
        parent        = self._fieldFrame,
        confirmParent = self._fieldFrame,
        maxSlots      = (S and S.MAX_SLOTS) or 3,
        L             = L,
        title         = L and L.menu_title,
        loadSlot      = function(slot) return S and S:LoadSlot(slot) end,
        deleteSlot    = function(slot) if S then S:DeleteSlot(slot) end end,
        formatInfo    = function(save, loc)
            if not ArcadiaNexus.BB_Logic:Restore(save) then return loc.slot_old end
            local score = (ArcadiaNexus.Format and ArcadiaNexus.Format.Score(save.score or 0))
                or tostring(save.score or 0)
            local diff=loc["diff_"..(save.difficulty or save.diff or "easy")] or save.diff or "?"
            return string.format(loc.slot_info or "Level %d · %s", save.level or 1, score).." · "..diff.." · "..(loc.lbl_lives or "Lives")..": "..tostring(save.lives or 0)
        end,
        isPaused      = function(save) return ArcadiaNexus.BB_Logic:Restore(save) ~= nil end,
        canContinue   = function(save) return ArcadiaNexus.BB_Logic:Restore(save) ~= nil end,
        onNewGame     = function(slot)
            local E = ArcadiaNexus.BB_Engine
            if E then E:StartGame({ slot = slot, mode = "new" }) end
        end,
        onContinue    = function(slot)
            local E = ArcadiaNexus.BB_Engine
            if E then E:OpenRunMap(slot) end
        end,
    })
end

function R:HideRunMap()
    if self._runMap then self._runMap:Hide() end
end
function R:ShowRunMap(overview)
    self:EnterIdleState()
    self.state="MAP"
    self:_SetStartArt(false)
    if self._startBtn then self._startBtn:Hide() end
    if self._exitBtn then self._exitBtn:Show() end
    if not self._runMap then
        local A=ArcadiaNexus
        self._runMap=A.UI.CreateCampaignMap({parent=self._canvas,getPage=A.BB_CampaignMap.GetPage,
            getView=function()
                local m=A.BB_Engine._runMap
                if not m then return {levelCount=100} end
                local loc=A.GetLocaleTable("BLOCKBREAKER")
                local score=A.Format.Score(m.score)
                local summary=string.format(loc.map_summary,loc["diff_"..m.difficulty],m.level,score,m.lives)
                if m.endless then summary=summary.." · "..loc.lbl_endless end

                return {levelCount=100,currentLevel=m.currentLevel,titleFormat=loc.map_title,
                    subtitle=summary,actionLabel=m.timeOnly and nil or loc.map_resume,
                    getLevel=function(level)
                        local slot=A.BB_Engine._mapSlot
                        local ms=A.BB_Settings:GetLevelTime(slot,level)
                        local best=ms and A.Format.SecondsMMSS(ms/1000,false) or nil
                        local current=not m.endless and not m.timeOnly and level==m.level
                        local completed=not m.timeOnly and level>=m.completedFrom and level<=m.clearedLevel and level<=100
                        local replay=(completed or (m.timeOnly and best~=nil)) and not m.endless
                        local label=best or (current and not completed and loc.map_current) or "—"
                        return {unlocked=(current and not completed) or replay,
                            completed=completed or (m.timeOnly and best~=nil),text=label,lockedText=best or "—",
                            tooltipTitle=loc.lbl_level.." "..level,
                            tooltipText=loc.map_help..(best and "\n"..loc.lbl_time..": "..best or "")}
                    end}
            end,
            onSelect=function(level) A.BB_Engine:SelectRunMap(level) end,
            onAction=function() A.BB_Engine:ResumeRunMap() end})
    end
    self._runMap:Show(overview.currentLevel)
end

function R:EnterSlotMenu()
    self:HideRunMap()
    self.state = "MENU"
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self:_SetStartArt(false)
    if self._startBtn then self._startBtn:Hide() end
    if self._exitBtn  then self._exitBtn:Show()  end
    if self._pauseBtn then self._pauseBtn:Hide() end
    if self._resumeBtn then self._resumeBtn:Hide() end
    if self._slotMenu then self._slotMenu:Show() end
end

-- ── _CreatePauseOverlay ───────────────────────────────────────
function R:_CreatePauseOverlay()
    local field = self._fieldFrame
    local L     = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
    local ovl = CreateFrame("Frame", nil, field, "BackdropTemplate")
    ovl:SetAllPoints(field)
    ovl:SetFrameStrata("DIALOG")
    ovl:SetBackdrop({
        bgFile="Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
        tile=true, tileEdge=true, tileSize=16, edgeSize=12,
        insets={left=3,right=3,top=3,bottom=3},
    })
    ovl:SetBackdropColor(0, 0, 0, 0.70)
    ovl:SetBackdropBorderColor(0.9, 0.75, 0.3, 1)
    local fs = ovl:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("CENTER", ovl, "CENTER", 0, 0)
    fs:SetText("|cffffd700" .. (L["state_paused"] or "Pause") .. "|r")
    ovl:Hide()
    self._pauseOverlay = ovl
end

-- ══════════════════════════════════════════════════════════════
--  ZUSTANDSÜBERGÄNGE
-- ══════════════════════════════════════════════════════════════

function R:EnterIdleState()
    local E = ArcadiaNexus.BB_Engine
    if E and E._sessionId and E.state ~= "IDLE" then return end
    self:HideRunMap()
    self.state = "IDLE"

    self:_ClearBlocks()
    self:_ClearExtraBalls()
    if self._ballFrame   then self._ballFrame:Hide()   end
    if self._paddleFrame then self._paddleFrame:Hide() end
    for _, pf in ipairs(self._puDropPool or {}) do pf:Hide() end
    self:_ClearFx()

    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    if self._pauseOverlay then self._pauseOverlay:Hide() end
    self:_SetStartArt(true)
    self:_ResetMood()
    if self._diffContainer then self._diffContainer:Show() end
    self:_HidePuSlots()
    if self._slotMenu     then self._slotMenu:Hide()     end

    if self._startBtn then
        local L = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
        self._startBtn:SetLabel(L["btn_start"] or "Spiel starten")
        self._startBtn:Show()
    end
    if self._exitBtn then self._exitBtn:Hide() end
    if self._pauseBtn then self._pauseBtn:Hide() end
    if self._resumeBtn then self._resumeBtn:Hide() end

    if self._keyFrame then self._keyFrame:EnableKeyboard(false) end
    self:RefreshConfig()

    self:_SetHudShown(false)
    self:_SetFxDriver(false)
end

function R:OnGameStarted(gs)
    self:HideRunMap()
    self.state = "PLAYING"
    self:_SetFxDriver(true)
    self._lastDiff = gs.difficulty

    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    if self._pauseOverlay then self._pauseOverlay:Hide() end
    self:_SetStartArt(false)
    if self._slotMenu     then self._slotMenu:Hide()     end
    if self._diffContainer then self._diffContainer:Show() end
    if self._resumeBtn    then self._resumeBtn:Hide()    end

    if self._startBtn then self._startBtn:Hide() end
    if self._exitBtn  then self._exitBtn:Show()  end
    if self._pauseBtn  then
        self._pauseBtn:SetLabel(ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")["btn_pause"] or "Pause")
        self._pauseBtn:Show()
    end
    if self._keyFrame  then self._keyFrame:EnableKeyboard(true) end
    self:RefreshConfig()

    if self._ballFrame   then self._ballFrame:Show()   end
    if self._paddleFrame then self._paddleFrame:Show() end
    self:_SetHudShown(true)

    self:_ResetMood()
    self:_BuildBlocks(gs)
    if self._comboHelp then
        self._comboHelp:EnableMouse(true)
        self._comboHelp:SetScript("OnEnter",function(f)
            if not GameTooltip then return end
            local loc=ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
            GameTooltip:SetOwner(f,"ANCHOR_TOP"); GameTooltip:SetText(loc.combo_help)
            GameTooltip:AddLine(loc.powerup_help,1,1,1,true); GameTooltip:Show()
        end)
        self._comboHelp:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
    end
    self._serveHintArmed = true
    self:UpdateHUD(gs)
    self:UpdatePhysics(gs)
end

function R:OnLevelAdvanced(gs)
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    if self._pauseOverlay then self._pauseOverlay:Hide() end
    self:_ClearExtraBalls()
    if self._mood == "cheer" then self:_ResetMood() end      -- nach einem verlorenen Ball bleibt der Schreck kurz stehen
    -- KeyFrame reaktivieren — wurde in ShowLevelWin deaktiviert
    if self._keyFrame then self._keyFrame:EnableKeyboard(true) end
    if self._pauseBtn then self._pauseBtn:Show() end
    self:_BuildBlocks(gs)
    self:UpdateHUD(gs)
    self:UpdatePhysics(gs)
end

-- ══════════════════════════════════════════════════════════════
--  BLÖCKE
-- ══════════════════════════════════════════════════════════════

function R:_EnsureBlockPools()
    if not self._blockPool then self._blockPool = CreateBlockPool() end
    if not self._extraBallPool then self._extraBallPool = CreateExtraBallPool() end
end

function R:_BuildBlocks(gs)
    SyncPlayfieldLayout()
    self:_ClearBlocks()
    self:_EnsureBlockPools()
    local field = self._fieldFrame
    if not field then return end
    self._blockFrames = {}
    for row = 1, (gs.levelRows or 16) do
        self._blockFrames[row] = {}
        if gs.grid[row] then
            for col = 1, CFG.field_cols do
                local typ = gs.grid[row][col]
                if typ and typ > 0 then
                    local bf = self:_MakeBlockFrame(field, row, col, typ)
                    self._blockFrames[row][col] = bf
                end
            end
        end
    end
end

function R:_MakeBlockFrame(parent, row, col, typ)
    self:_EnsureBlockPools()
    local bx = CFG.block_ox + (col-1) * CFG.block_w
    local by = -(CFG.block_top_pad + (row-1) * CFG.block_h)
    local f = self._blockPool:Acquire({})
    f:SetParent(parent)
    -- Gleicher impliziter Child-Offset wie der ursprüngliche CreateFrame-am-Field-Pfad
    f:SetFrameLevel(parent:GetFrameLevel() + 1)
    f:SetSize(CFG.block_w, CFG.block_h)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", bx, by)
    f._row = row
    f._col = col
    f._blockType = typ
    f._rowIdx = row
    self:_ApplyBlockStyle(f, typ)
    return f
end

-- Bild und Splitterfarbe je Baustein. Kristalle (1, 2, 5) stehen nicht hier, sie tragen die Farbe ihrer Reihe.
local BLOCK_LOOK = {
    [3] = { art = "rock",   rgb = { 0.55, 0.50, 0.58 } },
    [4] = { art = "geode",  rgb = { 1.00, 0.80, 0.25 }, glow = true },
    [6] = { art = "blast",  rgb = { 1.00, 0.45, 0.15 } },
    [7] = { art = "glider", rgb = { 0.35, 0.90, 0.82 } },
    [8] = { art = "seal",   rgb = { 0.79, 0.65, 1.00 }, glow = true },
    [9] = { art = "gate",   rgb = { 0.79, 0.65, 1.00 } },
}

local function BlockRGB(bf)
    local look = BLOCK_LOOK[bf._blockType]
    if look then return look.rgb[1], look.rgb[2], look.rgb[3] end
    return ArcadiaNexus.BB_Fx.RowRGB(bf._rowIdx or 1)
end

function R:_ApplyBlockStyle(f, typ)
    if typ == 0 then f:Hide(); return end
    f:Show()
    local tex = f._tex
    if not tex then return end
    f._blockType = typ
    local look = BLOCK_LOOK[typ]
    local art = look and look.art or "crystal"
    if typ == 3 and (f._row * 3 + f._col * 5 + f._row * f._col) % 2 == 1 then art = "rock_b" end    -- zwei Felsen gemischt
    SetArt(tex, art)
    if look then tex:SetVertexColor(1, 1, 1) else tex:SetVertexColor(BlockRGB(f)) end
    tex:SetAlpha(1)
    local ironed = typ == 2 or typ == 5
    if ironed then SetArt(f._iron, typ == 2 and "iron_frame" or "iron_broken") end
    f._iron:SetShown(ironed)
end

function R:_ClearBlocks()
    self._waves = {}
    if self._blockPool then self._blockPool:ReleaseAll() end
    self._blockFrames = {}
end

function R:_ClearExtraBalls()
    if self._extraBallPool then self._extraBallPool:ReleaseAll() end
    self._extraBalls = {}
end

-- ══════════════════════════════════════════════════════════════
--  PHYSICS UPDATE
-- ══════════════════════════════════════════════════════════════

--- Wanderblöcke an ihre jetzige Stelle rücken.
function R:_MoveGliders(gs)
    local L = ArcadiaNexus.BB_Logic
    for row, lanes in pairs(gs.lanes or {}) do
        for _, lane in ipairs(lanes) do
            for col = lane.first, lane.last do
                local bf = gs.grid[row][col] == 7 and self._blockFrames[row] and self._blockFrames[row][col]
                if bf then
                    local x, y = L:BlockPos(gs, row, col)
                    bf:ClearAllPoints()
                    bf:SetPoint("TOPLEFT", self._fieldFrame, "TOPLEFT", x, -y)
                end
            end
        end
    end
end

function R:UpdatePhysics(gs, dt)
    if not gs or not self._fieldFrame then return end
    local field = self._fieldFrame
    local L     = ArcadiaNexus.BB_Logic
    self:_MoveGliders(gs)

    -- Hauptball
    if self._ballFrame then
        if gs.ballActive then
            self._ballFrame:ClearAllPoints()
            self._ballFrame:SetPoint("CENTER", field, "TOPLEFT", gs.ballX, -gs.ballY)
            self._ballFrame:Show()
        else
            self._ballFrame:Hide()
        end
    end

    -- Paddle
    if self._paddleFrame then
        local squash = 0
        if self._paddleSquashT and self._paddleSquashT > 0 then
            local Fx = ArcadiaNexus.BB_Fx
            local maxT = (Fx and Fx.PADDLE_SQUASH) or 0.12
            squash = 0.22 * (self._paddleSquashT / maxT)
            self._paddleSquashT = math.max(0, self._paddleSquashT - (dt or 0))
        end
        local ph = CFG.paddle_h * (1 - squash)
        local pad = CFG.paddle_pad
        self._paddleFrame:SetSize((gs.paddleW or CFG.paddle_w) + 2 * pad, ph)
        local py = L and L.PADDLE_Y or 336
        self._paddleFrame:ClearAllPoints()
        self._paddleFrame:SetPoint("TOPLEFT", field, "TOPLEFT", gs.paddleX - pad, pad - py)
        local pr, pg, pb = 1, 1, 1
        if gs.strengthTimer and gs.strengthTimer > 0 then
            pr, pg, pb = 1.00, 0.85, 0.20
        elseif gs.fastTimer and gs.fastTimer > 0 then
            pr, pg, pb = 1.00, 0.55, 0.18
        elseif gs.bigTimer and gs.bigTimer > 0 then
            pr, pg, pb = 0.45, 0.85, 1.00
        end
        for _, part in ipairs(self._paddleFrame._parts) do part:SetVertexColor(pr, pg, pb) end
        if self._serveHintFS then
            if gs.ballDocked and self._serveHintArmed then
                local L = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
                self._serveHintFS:SetText(L["hint_serve"] or "Leertaste")
                self._serveHintFS:ClearAllPoints()
                self._serveHintFS:SetPoint("BOTTOM", self._paddleFrame, "TOP", 0, 15)
                self._serveHintFS:Show()
            else
                self._serveHintFS:Hide()
            end
        end
    elseif self._serveHintFS then
        self._serveHintFS:Hide()
    end

    -- Extra-Bälle (Multiball)
    self:_EnsureBlockPools()
    while #self._extraBalls > #gs.balls do
        local bf = table.remove(self._extraBalls)
        if bf then self._extraBallPool:Release(bf) end
    end
    while #self._extraBalls < #gs.balls do
        local bf = self._extraBallPool:Acquire({})
        bf:SetParent(field)
        -- Gleicher Offset wie Hauptball/Paddle (CreateFrame-Kinder von _fieldFrame)
        bf:SetFrameLevel(field:GetFrameLevel() + 1)
        bf:SetSize(CFG.ball_size, CFG.ball_size)
        bf:Show()
        self._extraBalls[#self._extraBalls+1] = bf
    end
    for i, ball in ipairs(gs.balls) do
        local bf = self._extraBalls[i]
        if bf then
            bf:ClearAllPoints()
            bf:SetPoint("CENTER", field, "TOPLEFT", ball.x, -ball.y)
            bf:Show()
        end
    end

    -- Fallende Power-Up-Drops (mehrere gleichzeitig möglich)
    -- Pool bei Bedarf erweitern
    local drops = gs.droppedPUs or {}
    while #self._puDropPool < #drops do
            local pf = CreateFrame("Frame", nil, field)
        pf:SetSize(CFG.pu_drop, CFG.pu_drop)
        pf:SetFrameLevel(field:GetFrameLevel() + 8)
        local pt = pf:CreateTexture(nil, "ARTWORK")
        pt:SetAllPoints(pf)
        pf._tex = pt
        pf:Hide()
        self._puDropPool[#self._puDropPool+1] = pf
    end
    for i, pf in ipairs(self._puDropPool) do
        if i <= #drops then
            local pu = drops[i]
            if pf._type ~= pu.type then
                pf._type = pu.type
                SetArt(pf._tex, "pu_" .. pu.type)
            end
            pf:SetFrameLevel(field:GetFrameLevel() + 8)
            pf:ClearAllPoints()
            pf:SetPoint("CENTER", field, "TOPLEFT",
                pu.x, -pu.y)
            pf:Show()
        else
            pf:Hide()
        end
    end

    self:_UpdatePUBar(gs)
    self:_TickFx(gs, dt)
end

-- ══════════════════════════════════════════════════════════════
--  HUD UPDATE
-- ══════════════════════════════════════════════════════════════

function R:UpdateHUD(gs)
    if not gs or not self._hud then return end
    local L = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
    local def = ArcadiaNexus.BB_Logic:LevelEntry(gs)
    local name = def and (def[L.level_name_field] or def.name_de)
    self._levelFS:SetText(L.lbl_level .. " " .. gs.level .. (name and " · " .. name or ""))
    self._scoreFS:SetText(L.lbl_score .. ": " .. ArcadiaNexus.Format.Score(gs.score))
    self._timeFS:SetText(L.lbl_time .. ": " .. ArcadiaNexus.Format.SecondsMMSS(gs.elapsedSecs or 0))
    self:_SetHearts(gs.lives)
    self._comboFS:SetText((gs.comboCount or 0) >= 2 and L.lbl_combo .. ": " .. gs.comboCount or "")
    self._ballsFS:SetText(L.lbl_balls .. ": " .. (gs.ballActive and 1 or 0) + #gs.balls)
    self._endlessFS:SetText(gs.devPlaytest and "|cffffaa00DEV|r" or gs.endlessMode and L.lbl_endless or "")
end

-- ══════════════════════════════════════════════════════════════
--  BLOCK-EVENTS
-- ══════════════════════════════════════════════════════════════

--- Zerstörte Blöcke sind im Zustand sofort weg. Die Wellen einer Sprengung zeigt das Spiel nacheinander.
function R:OnBlockBroken(act, gs)
    if act.wave > 0 and not self:_ReducedMotion() then
        self._waves[#self._waves + 1] = { t = act.wave * CFG.wave_delay, act = act, combo = gs.comboCount }
    else
        self:_ShowBroken(act, gs.comboCount)
    end
end

function R:_TickWaves(dt)
    local waves = self._waves or {}
    for i = #waves, 1, -1 do
        waves[i].t = waves[i].t - dt
        if waves[i].t <= 0 then self:_ShowBroken(table.remove(waves, i)) end
    end
end

function R:_ShowBroken(act, combo)
    if act.act then act, combo = act.act, act.combo end
    local row, col, points = act.row, act.col, act.points
    local bf = self._blockFrames[row] and self._blockFrames[row][col]
    local r, g, b = 1, 0.85, 0.3
    if bf then
        r, g, b = BlockRGB(bf)
        if self._blockPool then self._blockPool:Release(bf) end
        self._blockFrames[row][col] = nil
    end
    local cx, cy = act.x, act.y
    local Fx = ArcadiaNexus.BB_Fx
    self:_SpawnShards(cx, cy, r, g, b, 6)
    local look = BLOCK_LOOK[act.blockType]
    if look and look.glow then
        self:_SpawnSprite("fx_glow", cx, cy, 56, r, g, b)
    elseif act.blockType == 2 or act.blockType == 5 then
        self:_SpawnSprite("fx_dust", cx, cy, 34, 1, 1, 1)
    end
    if points and points > 0 then
        self:_SpawnPop(cx, cy, "+" .. tostring(points), 1, 0.92, 0.45)
    end
    combo = act.wave == 0 and combo or 0
    if combo >= 3 then
        self:_SpawnPop(cx, cy - 14, (ArcadiaNexus.GetLocaleTable("BLOCKBREAKER").lbl_combo or "Combo") .. ": " .. tostring(combo), 1, 0.75, 0.2)
    end
    if combo == 5 or combo == 10 or combo == 15 or combo == 20 then
        local L = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
        if self._comboFlashFS then
            self._comboFlashFS:SetText((L["lbl_combo"] or "Combo") .. ": " .. tostring(combo))
            self._comboFlashFS:Show()
            self._comboFlashT = (Fx and Fx.COMBO_FLASH_TTL) or 0.85
        end
        if combo % 10 == 0 then self:_React("cheer") end
    end
end

--- Sprengung: gemalte Explosion in ihrer Welle, dazu Funken.
function R:OnBlast(act)
    self:_SpawnSprite("fx_blast", act.x, act.y, 110, 1, 1, 1, act.wave * CFG.wave_delay)
    self:_SpawnShards(act.x, act.y, 1, 0.75, 0.2, 10)
end

--- Alle Siegel gebrochen: Tore verschwinden mit Funken.
function R:OnGateOpen(gs)
    for row = 1, gs.levelRows do
        for col, bf in pairs(self._blockFrames[row] or {}) do
            if bf._blockType == 9 then
                local x, y = self:_BlockCenter(row, col)
                self:_SpawnShards(x, y, 0.75, 0.6, 1, 3)
                self:_SpawnSprite("fx_dust", x, y, 34, 0.8, 0.7, 1)
                self._blockPool:Release(bf)
                self._blockFrames[row][col] = nil
            end
        end
    end
end

function R:OnBlockDamaged(row, col, newTyp, gs)
    local bf = self._blockFrames[row] and self._blockFrames[row][col]
    if not bf then return end
    self:_ApplyBlockStyle(bf, newTyp)
    local cx, cy = self:_BlockCenter(row, col)
    local r, g, b = BlockRGB(bf)
    self:_SpawnShards(cx, cy, r, g, b, 2)
end

function R:OnPaddleHit(gs)
    local Fx = ArcadiaNexus.BB_Fx
    self._paddleSquashT = (Fx and Fx.PADDLE_SQUASH) or 0.12
end

function R:OnBallLaunched(gs)
    if not gs then return end
    self._serveHintArmed = false
    if self._serveHintFS then self._serveHintFS:Hide() end
    local Fx = ArcadiaNexus.BB_Fx
    self:_SpawnSprite("fx_glow", gs.ballX, gs.ballY, 48, Fx.LAMP[1], Fx.LAMP[2], Fx.LAMP[3])
    self._mainTrail = {}
end

function R:OnWallHit(side, gs)
    if not side then return end
    self._edgeFlashT = self._edgeFlashT or { left = 0, right = 0, top = 0 }
    local Fx = ArcadiaNexus.BB_Fx
    self._edgeFlashT[side] = (Fx and Fx.EDGE_FLASH_TTL) or 0.14
end

--- Ball verloren: kurzer Schreck, beim letzten Leben bleibt er bis zum Ende der Partie.
function R:OnLifeLost(gs)
    if gs.phase == "GAMEOVER" then self:_SetMood("shock") else self:_React("shock") end
end

function R:OnLevelClear(gs)
    local Fx = ArcadiaNexus.BB_Fx
    local r, g, b = Fx.LAMP[1], Fx.LAMP[2], Fx.LAMP[3]
    self:_SetMood("cheer")
    local cx = CFG.field_w / 2
    local cy = CFG.field_h / 2
    local n = (Fx and Fx.CLEAR_BURST) or 16
    self:_SpawnShards(cx, cy, r, g, b, n)
    self._edgeFlashT = { left = 0.35, right = 0.35, top = 0.35 }
    local S = ArcadiaNexus.BB_Settings
    if S and S:Get("screenFlash") then
        self:FlashScreen(r, g, b, 0.35)
    end
end

-- ══════════════════════════════════════════════════════════════
--  POWER-UP-EVENTS
-- ══════════════════════════════════════════════════════════════

function R:OnPowerUpDropped(puType, x, y, gs)   end
function R:OnPowerUpCollected(puType, gs)
    if not gs or not puType then return end
    local Fx = ArcadiaNexus.BB_Fx
    local r, g, b = 1, 0.85, 0.3
    if Fx and Fx.PURGB then r, g, b = Fx.PURGB(puType) end
    local L = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
    local label = (L and L["pu_" .. puType]) or puType
    local px = (gs.paddleX or 0) + (gs.paddleW or 80) / 2
    local Logic = ArcadiaNexus.BB_Logic
    local py = (Logic and Logic.PADDLE_Y or 336) - 18
    self:_SpawnSprite("fx_glow", px, py + 18, 64, r, g, b)
    self:_SpawnPop(px, py, label, r, g, b)
end
function R:OnPowerUpExpired(puType, gs)           end

-- ══════════════════════════════════════════════════════════════
--  OVERLAY-EVENTS
-- ══════════════════════════════════════════════════════════════

function R:ShowPause()
    if self._pauseOverlay then self._pauseOverlay:Show() end
    if self._keyFrame     then self._keyFrame:EnableKeyboard(true) end
    local L = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
    if self._pauseBtn then self._pauseBtn:SetLabel(L["btn_continue"] or "Weiter") end
end

function R:HidePause()
    if self._pauseOverlay then self._pauseOverlay:Hide() end
    local L = ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
    if self._pauseBtn then self._pauseBtn:SetLabel(L["btn_pause"] or "Pause") end
end

function R:RefreshConfig()
    local E=ArcadiaNexus.BB_Engine
    local locked=E and E.gameState and E.state~="IDLE" and E.state~="GAMEOVER"
    if self._diffDropdown then
        self._diffDropdown:SetEnabled(not locked)
        if self._diffDropdown.RefreshDisplay then self._diffDropdown:RefreshDisplay() end
    end
end
local function CampaignResult(L, gs, onNext, nextLabel)
    local E=ArcadiaNexus.BB_Engine
    return ArcadiaNexus.UI.ResultDialogButtons.Campaign(L, onNext,
        function() E:ResultToMap(gs) end,
        function() if gs.devPlaytest then E:DevGoToLevel(gs.level,gs.levelDef) else E:ReplayFromResult(gs) end end,
        function() if gs.practice then E:PracticeStop() else E:StopGame() end end,
        nextLabel)
end
function R:ShowGameOver(gs)
    local field=self._fieldFrame; if not field then return end
    local E=ArcadiaNexus.BB_Engine; local L=ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
    if self._keyFrame then self._keyFrame:EnableKeyboard(false) end
    self:RefreshConfig()
    if self._pauseBtn then self._pauseBtn:Hide() end
    local data=gs.resultData or {}
    ArcadiaNexus.UI.ShowArcadeResult(field,{
        title=gs.runResult=="WIN" and L.state_run_ended or L.state_gameover,
        score=gs.score,result=gs.runResult or "LOSS",difficulty=gs.difficulty,L=L,
        gameId=not gs.devPlaytest and "BLOCKBREAKER" or nil,hideHighscore=gs.devPlaytest==true,
        xp=data.awardedXP or 0,gold=data.awardedGold or 0,
        subtitle=gs.devPlaytest and L.dev_test_hint or nil,
        lines={(L.lbl_level or "Level")..": "..gs.level},
        isCurrent=function() return E.gameState==gs and E.state=="GAMEOVER" end,
        buttons=not gs.devPlaytest and CampaignResult(L, gs, nil) or nil,
        onRetry=gs.devPlaytest and function() E:DevGoToLevel(gs.level,gs.levelDef) end or nil,
        onExit=gs.devPlaytest and function() E:StopGame() end or nil,
    })
end
function R:ShowPracticeResult(gs)
    local field=self._fieldFrame; if not field then return end
    local E=ArcadiaNexus.BB_Engine; local L=ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
    if self._keyFrame then self._keyFrame:EnableKeyboard(false) end
    if self._pauseBtn then self._pauseBtn:Hide() end
    local won=gs.phase=="LEVEL_CLEAR"
    ArcadiaNexus.UI.ShowArcadeResult(field,{
        title=won and (L.state_win or "Sieg") or (L.state_gameover or "Game Over"),
        score=0,result=won and "WIN" or "LOSS",difficulty=gs.difficulty,L=L,hideHighscore=true,
        subtitle=L.result_practice,lines={(L.lbl_level or "Level")..": "..gs.level},
        isCurrent=function() return E.gameState==gs and gs.practice and (E.state=="LEVEL_CLEAR" or E.state=="GAMEOVER") end,
        buttons=CampaignResult(L, gs, nil),
    })
end
function R:ShowLevelWin(gs)
    local field=self._fieldFrame; if not field then return end
    local E=ArcadiaNexus.BB_Engine; local L=ArcadiaNexus.GetLocaleTable("BLOCKBREAKER")
    if self._keyFrame then self._keyFrame:EnableKeyboard(false) end
    if self._pauseBtn then self._pauseBtn:Hide() end
    local regularWin=gs.level==100 and gs.runResult=="WIN"
    local data=gs.resultData or {}
    local perf=gs.levelPerformance or {}
    ArcadiaNexus.UI.ShowArcadeResult(field,{
        title=regularWin and L.state_campaign_win or L.state_win,
        score=gs.score,result="WIN",difficulty=gs.difficulty,L=L,
        gameId=regularWin and not gs.devPlaytest and "BLOCKBREAKER" or nil,
        hideHighscore=not regularWin or gs.devPlaytest==true,
        xp=regularWin and (data.awardedXP or 0) or 0,gold=regularWin and (data.awardedGold or 0) or 0,
        subtitle=gs.devPlaytest and L.dev_test_hint or L.level_no_reward,
        lines={(L.lbl_level or "Level")..": "..gs.level,(L.lbl_level_score or "Level score")..": "..(perf.score or 0)},
        isCurrent=function() return E.gameState==gs and E.state=="LEVEL_CLEAR" and gs.clearReady end,
        buttons=CampaignResult(L, gs, function() E:ContinueToNextLevel(gs) end, gs.level==100 and L.btn_endless or nil),
    })
end

function R:FlashScreen(r, g, b, alpha)
    if not self._flashTex then return end
    self._flashR = r or 1
    self._flashG = g or 1
    self._flashB = b or 1
    self._flashTex:SetVertexColor(r or 1, g or 1, b or 1, alpha or 0.6)
end

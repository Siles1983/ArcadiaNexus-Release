-- ============================================================
--  AlienDefense – Renderer.lua
--  Reine Darstellung. Schreibt nie in den Spielzustand, außer den Tasten (keyLeft, keyRight, keyFire).
--
--  Aufbau: _panel (Rahmen 620 × 514) > _window (Öffnung, schneidet ab) > _fieldFrame (560 × 436, 1 Einheit = 1 Pixel).
--  _stage liegt über der Öffnung und trägt Logo, Meldungen, Slotmenü, Werkstatt und Dialoge. Anzeigen und Werkstatt: Hud.lua.
--  Alle Bilder heißen ad_ (ART); Schein, Lampen, Sturzbahn und Laserstrahl zeichnet das Spiel selbst.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AD_Renderer = {}
local R = ArcadiaNexus.AD_Renderer

-- ── Konstanten ────────────────────────────────────────────────
local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local AD_PATH  = "Interface\\AddOns\\ArcadiaNexus\\Games\\AlienDefense\\assets\\"
local TEX_GLOW = "Interface\\GLUES\\Models\\UI_Draenei\\GenericGlow64"
local TEX_RING = "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"
local TEX_STAR = "Interface\\Cooldown\\star4"
-- Leuchtbilder des Clients haben schwarzen Grund statt Transparenz: nur additiv zeichnen, sonst sieht man einen Kasten
local ADDITIVE = { [TEX_GLOW] = true, [TEX_RING] = true, [TEX_STAR] = true }
-- Eigene Effekte, weiß bis grau und einfärbbar; ihr Rand liegt bei FX_EDGE der halben Bildbreite.
local FX_BURST, FX_SMOKE, FX_DOME, FX_EDGE = AD_PATH .. "ad_fx_burst", AD_PATH .. "ad_fx_smoke", AD_PATH .. "ad_fx_dome", 120 / 128

local function Art(name, r, g, b) return { AD_PATH .. name, r or 1, g or 1, b or 1 } end

-- { Bild, r, g, b }
local ART = {
    cannon = Art("ad_cannon"),
    shot   = Art("ad_shot", 1, 0.95, 0.69),
    rocket = Art("ad_rocket"),
    turret = Art("ad_turret"), roof = Art("ad_roofshield"), arm = Art("ad_hook_arm"), wool = Art("ad_wool"),
    foe    = { S = Art("ad_scout"), D = Art("ad_diver"), B = Art("ad_bomber"), P = Art("ad_tank"), H = Art("ad_healer") },
    boss   = { HOOK = Art("ad_hook"), SHEEP = Art("ad_sheep"), CLAIM = Art("ad_claim") },
    crate  = { DOUBLE = Art("ad_crate_double"), LASER = Art("ad_crate_laser") },
    -- Heil und zerstört, gleiche Lage; das Dach liegt ROOF_Y unter der Oberkante des Bildes
    building = {
        RADAR = { Art("ad_radar"), Art("ad_radar_ruin") }, POWER = { Art("ad_power"), Art("ad_power_ruin") },
        RAMP  = { Art("ad_ramp"), Art("ad_ramp_ruin") },   TRADE = { Art("ad_trade"), Art("ad_trade_ruin") },
    },
}
-- Geschosse der Aliens samt Bildgröße; getroffen wird nach Logic.FOE_SHOTS
local FOE_SHOT = {
    shot  = { Art("ad_shot", 1, 0.42, 0.18), 12, 24 },
    bomb  = { Art("ad_bomb"), 24, 28 },
    paper = { Art("ad_paper"), 20, 20 },
}
local ROOF_Y = 28
R.FOE_ART, R.BUILDING_ART = ART.foe, ART.building

local FRAME_W, FRAME_H, FRAME_X, FRAME_Y = 620, 514, -10, 8   -- Rahmen auf der Leinwand
local HOLE_X, HOLE_Y = 30, -44
local FX_POOL_SIZE, FX_SPARKS = 64, 7

R.state = "IDLE"
R._flashR, R._flashG, R._flashB = 1, 1, 1
R._fxPool, R._vfxTime = {}, 0
R._pauseBtnMode = "pause"

-- ── Registrierung (Datei-Ebene) ───────────────────────────────
ArcadiaNexus.RegisterGame({ save = { slots = 3 },
    id        = "ALIENDEFENSE",
    label     = "Alien Defense",
    category  = "ARCADE",
    renderer  = "AD_Renderer",
    engine    = "AD_Engine",
    container = "_adContainer",
    logo      = "Interface\\AddOns\\ArcadiaNexus\\Games\\AlienDefense\\assets\\ad_logo",
    xp        = 14,
    -- Gamepad (Roadmap 1.5, Schritt 6): derselbe Weg wie die Tastatur (R:_KeyDown/_KeyUp).
    input = {
        actions = {
            { id = "LEFT",   key = "LEFT",   pad = "PADDLEFT",     hold = true, labelKey = "pad_action_left" },
            { id = "RIGHT",  key = "RIGHT",  pad = "PADDRIGHT",    hold = true, labelKey = "pad_action_right" },
            { id = "FIRE",   key = "SPACE",  pad = "PAD1",         hold = true, labelKey = "pad_action_fire" },
            { id = "ROCKET", key = "W", pad = "PADRSHOULDER", labelKey = "pad_action_rocket" },
            { id = "DOME", key = "S", pad = "PADLSHOULDER", labelKey = "pad_action_dome" },
            { id = "PAUSE",  key = "P",      pad = "PADFORWARD",   labelKey = "pad_action_pause" },
        },
        send = function(key, down)
            local R = ArcadiaNexus.AD_Renderer
            if down then R:_KeyDown(key) else R:_KeyUp(key) end
        end,
    },
})

-- ══════════════════════════════════════════════════════════════
--  AUFBAU
-- ══════════════════════════════════════════════════════════════

function R:Init()
    self:_CreateMainFrame()
    if not self.frame then return end
    self:_CreateField()
    self:_CreateHUD()
    self:_CreateFxPool()
    self:_CreateFlash()
    self:_CreateKeyFrame()
    self:_CreateControls()
    self:_CreateSlotMenu()
    self:_CreatePauseOverlay()
    self:EnterIdleState()
end

function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, { outerName = "ArcadiaNexus_AD_Container" })
    local f = viewport.outer
    f:Hide()
    self.frame, self._canvas, ArcadiaNexus._adContainer = f, viewport.canvas, f
    f:SetScript("OnHide", function()
        -- Jeder Zustand außer IDLE beendet die Sitzung (PLAN_AUDIT_2026-11-22, G-01): PLAYING/PAUSED/TRANSITION
        -- speichern und pausieren, GAMEOVER ist gebucht und schließt ab.
        ArcadiaNexus.GameSession:HandleRendererHide("ALIENDEFENSE", ArcadiaNexus.AD_Engine, function(E)
            if E.state == "GAMEOVER" then return E:StopGame() end
            if E.state ~= "IDLE" then return E:SaveAndPause() end
        end)
        R:HideShop()
    end)
end

function R:_CreateField()
    local Logic, UI = ArcadiaNexus.AD_Logic, ArcadiaNexus.UI
    local panel = CreateFrame("Frame", nil, self._canvas)
    panel:SetSize(FRAME_W, FRAME_H)
    panel:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", FRAME_X, FRAME_Y)
    local art = panel:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints(panel)
    art:SetTexture(AD_PATH .. "ad_frame")
    self._panel = panel

    local window = CreateFrame("Frame", nil, panel)
    window:SetSize(Logic.FIELD_W, Logic.FIELD_H)
    window:SetPoint("TOPLEFT", panel, "TOPLEFT", HOLE_X, HOLE_Y)
    window:SetClipsChildren(true)
    local field = CreateFrame("Frame", nil, window)
    field:SetSize(Logic.FIELD_W, Logic.FIELD_H)
    field:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)
    self._window, self._fieldFrame = window, field

    local bg = field:CreateTexture(nil, "BACKGROUND", nil, -2)
    bg:SetAllPoints(field)
    bg:SetTexture(AD_PATH .. "ad_bg_1")       -- je Kapitel ein Bild (UpdatePhysics), samt Boden und Hochbahn, Oberkante der Schiene bei y 366
    self._bgTex = bg

    local stage = CreateFrame("Frame", nil, panel)
    stage:SetAllPoints(window)
    stage:SetFrameLevel(field:GetFrameLevel() + 30)
    stage:EnableMouse(false)
    self._stage = stage
    self._logoTex = UI.CreateGameLogo(stage, AD_PATH .. "ad_logo", { w = 350, h = 350, x = 0, y = 0 })
    local note = stage:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    note:SetPoint("BOTTOM", stage, "BOTTOM", 0, 14)
    note:SetWidth(Logic.FIELD_W - 60)
    note:SetTextColor(1, 0.84, 0.35, 1)
    self._noteFS = note
end

function R:ShowNote(text) if self._noteFS then self._noteFS:SetText(text or "") end end

--- Laufende Durchgänge aus 1.3.0 werten; die Meldung bleibt bis zum nächsten Start stehen.
function R:CloseOldRuns()
    local L, lines = ArcadiaNexus.GetLocaleTable("ALIENDEFENSE"), {}
    for _, run in ipairs(ArcadiaNexus.AD_Engine:CloseOldRuns()) do
        lines[#lines + 1] = string.format(run.result == "WIN" and L.note_old_win or L.note_old_loss, run.slot, run.wave, ArcadiaNexus.Format.Score(run.score))
    end
    if #lines > 0 then self:ShowNote(L.note_old_title .. "\n" .. table.concat(lines, "\n")) end
end

-- ── Effekte ──────────────────────────────────────────────────
function R:_CreateFxPool()
    self._fxPool = {}
    for i = 1, FX_POOL_SIZE do
        local tex = self._fieldFrame:CreateTexture(nil, "OVERLAY", nil, 5)
        tex:SetBlendMode("ADD")
        tex:Hide()
        self._fxPool[i] = { tex = tex, active = false }
    end
end

local function _AcquireFx(pool)
    for i = 1, #pool do
        local p = pool[i]
        if not p.active then return p end
    end
    return nil
end

local function _EmitFx(pool, spec)
    local p = _AcquireFx(pool)
    if not p then return end
    p.active = true
    p.x, p.y = spec.x, spec.y
    p.vx, p.vy = spec.vx or 0, spec.vy or 0
    p.w0, p.h0 = spec.w0, spec.h0 or spec.w0
    p.w1, p.h1 = spec.w1, spec.h1 or spec.w1
    p.life, p.max = spec.life, spec.life
    p.r, p.g, p.b, p.a = spec.r, spec.g, spec.b, spec.a or 1
    p.rot = spec.rot or 0
    p.rotSpd = spec.rotSpd or 0
    p.midPeak = spec.midPeak and true or false
    p.grav = spec.grav or 0
    p.tex:SetTexture(spec.tex)
    p.tex:SetTexCoord(0, 1, 0, 1)
    if p.tex.SetRotation then p.tex:SetRotation(p.rot) end
end

function R:_SpawnExplosion(cx, cy, scale, style)
    local pool = self._fxPool
    if not pool then return end
    local s = scale or 1
    local player = (style == "player")

    -- Weißer Kernblitz
    _EmitFx(pool, {
        tex = TEX_GLOW, x = cx, y = cy,
        w0 = 14 * s, w1 = 32 * s, life = 0.10,
        r = 1.00, g = 0.98, b = 0.85, a = 1.00,
    })
    -- Gemalter Feuerball
    _EmitFx(pool, {
        tex = FX_BURST, x = cx, y = cy,
        w0 = 26 * s, w1 = 58 * s, life = 0.34,
        r = player and 0.45 or 1.00, g = player and 0.85 or 0.62, b = player and 1.00 or 0.22,
        rot = math.random() * 6.28318,
    })
    -- Druckwelle
    _EmitFx(pool, {
        tex = FX_DOME, x = cx, y = cy,
        w0 = 18 * s, w1 = 72 * s, life = 0.34,
        r = 1.00, g = player and 0.95 or 0.85, b = player and 0.80 or 0.45, a = 0.55,
        midPeak = true, rot = math.random() * 6.28318,
    })
    for i = 1, FX_SPARKS do
        local ang = (i / FX_SPARKS) * 6.28318 + (math.random() - 0.5) * 0.45
        local spd = 90 + math.random() * 70
        _EmitFx(pool, {
            tex = TEX_GLOW, x = cx, y = cy,
            vx = math.cos(ang) * spd, vy = math.sin(ang) * spd,
            w0 = 11 * s, w1 = 4 * s, life = 0.26 + math.random() * 0.08,
            r = player and 0.55 or 1.00,
            g = player and (0.80 + math.random() * 0.20) or (0.55 + math.random() * 0.35),
            b = player and 1.00 or 0.12,
            a = 0.95, grav = 70,
        })
    end
end

function R:_ClearFx()
    for _, p in ipairs(self._fxPool) do
        p.active = false
        p.tex:Hide()
    end
end

function R:_TickFx(dt)
    local field = self._fieldFrame
    local pool = self._fxPool
    if not field or not pool then return end
    for i = 1, #pool do
        local p = pool[i]
        if p.active then
            p.life = p.life - dt
            if p.life <= 0 then
                p.active = false
                p.tex:Hide()
            else
                p.x = p.x + p.vx * dt
                p.y = p.y + p.vy * dt
                p.vy = p.vy + (p.grav or 0) * dt
                local k = p.life / p.max
                local u = 1 - k
                local w = p.w0 + (p.w1 - p.w0) * u
                local h = p.h0 + (p.h1 - p.h0) * u
                local a = p.a * k
                if p.midPeak then
                    a = p.a * (4 * k * u)
                end
                local tex = p.tex
                tex:SetSize(w, h)
                tex:SetVertexColor(p.r, p.g, p.b, a)
                tex:ClearAllPoints()
                tex:SetPoint("CENTER", field, "TOPLEFT", p.x, -p.y)
                if p.rotSpd ~= 0 and tex.SetRotation then
                    p.rot = p.rot + p.rotSpd * dt
                    tex:SetRotation(p.rot)
                end
                tex:Show()
            end
        end
    end
end

-- ── _CreateFlash ──────────────────────────────────────────────
function R:_CreateFlash()
    local field = self._fieldFrame
    local flash = CreateFrame("Frame", nil, field)
    flash:SetAllPoints(field)
    flash:SetFrameStrata("HIGH")
    local ft = flash:CreateTexture(nil, "OVERLAY")
    ft:SetAllPoints(flash)
    ft:SetTexture(WHITE8X8)
    ft:SetVertexColor(1, 1, 1, 0)
    self._fxOnUpdate = function(dt)
        local a = select(4, ft:GetVertexColor())
        if a and a > 0.001 then
            ft:SetVertexColor(R._flashR, R._flashG, R._flashB, math.max(0, a - dt * 4))
        end
        R:_TickFx(dt)
    end
    -- Effekt-Takt über GameLoop (PLAN_AUDIT_2026-11-22, G-06); der Loop-Frame hängt am Blitz und ruht mit ihm.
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

-- ── _CreateKeyFrame ───────────────────────────────────────────
function R:NeutralizeInput()
    self._blockedKeys = self._blockedKeys or {}
    for key in pairs(self._heldKeys or {}) do self._blockedKeys[key] = true end
end

--- Tastatur nach Werkstatt oder Menü wieder an. Solange sie aus war, kam kein Loslassen an: Die alten Sperren würden
--- sonst den ersten Druck verschlucken.
function R:_KeysOn()
    self._heldKeys, self._blockedKeys = {}, {}
    self._keyFrame:EnableKeyboard(true)
end

function R:_CreateKeyFrame()
    local field = self._fieldFrame
    local kf = CreateFrame("Frame", nil, field)
    kf:SetAllPoints(field)
    ArcadiaNexus.UI.SetKeyPropagation(kf, true)
    kf:EnableKeyboard(false)
    kf:SetScript("OnKeyDown", function(frame, key)
        local handled = self:_KeyDown(key)
        if not InCombatLockdown or not InCombatLockdown() then ArcadiaNexus.UI.SetKeyPropagation(frame, not handled) end
    end)
    kf:SetScript("OnKeyUp", function(frame, key)
        local handled = self:_KeyUp(key)
        if not InCombatLockdown or not InCombatLockdown() then
            ArcadiaNexus.UI.SetKeyPropagation(frame, not handled or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) ~= nil
                or ArcadiaNexus.AD_Engine:DialogOpen())
        end
    end)
    self._keyFrame = kf
end

--- Tastendruck (Tastatur und Gamepad, Roadmap 1.5 Schritt 6). Rückgabe: true = vom Spiel verwendet.
function R:_KeyDown(key)
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    local E = ArcadiaNexus.AD_Engine
    local allowed = not focus and E and not E:DialogOpen() and (E.state == "PLAYING" or E.state == "PAUSED")
    local handled = allowed and (key=="P" or E.state=="PLAYING" and
        (key=="A" or key=="LEFT" or key=="D" or key=="RIGHT" or key=="SPACE" or key=="W" or key=="S")) or false
    if not allowed then return handled end
    self._heldKeys = self._heldKeys or {}
    local repeated = self._heldKeys[key]
    self._heldKeys[key] = handled or nil
    if self._blockedKeys and self._blockedKeys[key] then return handled end
    if repeated and (key=="P" or key=="W" or key=="S") then return handled end
    local gs = E.gameState
    if key == "P" then
        E:TogglePause()
        return handled
    end
    if not gs or E.state ~= "PLAYING" then return handled end
    if key == "A" or key == "LEFT"  then gs.keyLeft  = true  end
    if key == "D" or key == "RIGHT" then gs.keyRight = true  end
    if key == "SPACE"               then gs.keyFire  = true  end
    if key == "W"                   then E:Rocket() end
    if key == "S"                   then E:Dome() end
    return handled
end

--- Taste losgelassen (Tastatur und Gamepad). Rückgabe: true = Spieltaste.
function R:_KeyUp(key)
    if self._heldKeys then self._heldKeys[key] = nil end
    if self._blockedKeys then self._blockedKeys[key] = nil end
    local handled = key=="A" or key=="LEFT" or key=="D" or key=="RIGHT" or key=="SPACE" or key=="W" or key=="S" or key=="P"
    local gs = ArcadiaNexus.AD_Engine and ArcadiaNexus.AD_Engine.gameState
    if gs then
        if key == "A" or key == "LEFT"  then gs.keyLeft  = false end
        if key == "D" or key == "RIGHT" then gs.keyRight = false end
        if key == "SPACE"               then gs.keyFire  = false end
    end
    return handled
end

-- ── _CreateControls ───────────────────────────────────────────
function R:_CreateControls()
    local UI = ArcadiaNexus.UI
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf
    self._controlsY = bar.y
    local L  = ArcadiaNexus.GetLocaleTable("ALIENDEFENSE")

    local DD_W       = 120
    local BTN_W      = 144
    local BTN_H      = 32

    -- Dummy-Container (für _diffContainer-Checks)
    local ctrl = CreateFrame("Frame", nil, cf)
    ctrl:SetSize(1, 1)
    ctrl:SetPoint("BOTTOM", cf, "BOTTOM", 0, bar.y.button)
    self._diffContainer = ctrl

    -- Difficulty-Dropdown (Segment 1, x=-210)
    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(DD_W, BTN_H)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    local diffOptions = {
        { key = "easy",   label = L["diff_easy"]   or "Einfach" },
        { key = "normal", label = L["diff_normal"] or "Normal"  },
        { key = "hard",   label = L["diff_hard"]   or "Schwer"  },
    }
    local dd = UI.CreateSimpleDropdown(
        ddAnchor, 0, 0, DD_W, "",
        diffOptions,
        function()
            local S = ArcadiaNexus.AD_Settings
            return (S and S:Get("difficulty")) or "easy"
        end,
        function(key)
            local E = ArcadiaNexus.AD_Engine
            if E and E.state ~= "IDLE" then return end
            local S = ArcadiaNexus.AD_Settings
            if S then S:Set("difficulty", key) end
            self._lastDiff = key
        end
    )
    self._diffDropdown = dd

    -- Start (IDLE) / Beenden (Menü + Spiel)
    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"] or "Spiel starten", BTN_W, BTN_H)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        R:EnterSlotMenu()
    end)
    self._startBtn = startBtn

    local exitBtn = UI.CreateArcadiaButton(cf, L["btn_exit"] or "Beenden", BTN_W, BTN_H)
    exitBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    exitBtn:SetScript("OnClick", function()
        if R.state == "MENU" then
            R:EnterIdleState()
            return
        end
        local E = ArcadiaNexus.AD_Engine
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

    -- Pause-Button (Segment 3, x=+170)
    local pauseBtn = UI.CreateArcadiaButton(cf, L["btn_pause"] or "Pause", BTN_W, BTN_H)
    pauseBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    pauseBtn:SetScript("OnClick", function()
        local E = ArcadiaNexus.AD_Engine
        if not E then return end
        local mode = R._pauseBtnMode
        if mode == "pause" then
            E:Pause()
        elseif mode == "resume" then
            E:Resume()
        end
    end)
    pauseBtn:Hide()
    self._pauseBtn     = pauseBtn
    self._pauseBtnMode = "pause"

end

function R:_CreateSlotMenu()
    local UI = ArcadiaNexus.UI
    local L  = ArcadiaNexus.GetLocaleTable("ALIENDEFENSE")
    local S  = ArcadiaNexus.AD_Settings
    if not UI or not UI.CreateSaveSlotMenu or not self._stage then return end

    self._slotMenu = UI.CreateSaveSlotMenu({
        parent        = self._stage,
        confirmParent = self._stage,
        maxSlots      = (S and S.MAX_SLOTS) or 3,
        L             = L,
        title         = L and L.menu_title,
        loadSlot      = function(slot) return S and S:LoadSlot(slot) end,
        deleteSlot    = function(slot) if S then S:DeleteSlot(slot) end end,
        formatInfo    = function(save, loc)
            if not S:CanContinue(save) then return loc.slot_broken end
            local score = (ArcadiaNexus.Format and ArcadiaNexus.Format.Score((save.state and save.state.score or save.score) or 0))
                or tostring((save.state and save.state.score or save.score) or 0)
            local info = string.format(loc.slot_info or "Welle %d · %s", (save.state and save.state.wave or save.wave) or 1, score)
            local diff = save.state and save.state.difficulty or save.diff
            return ArcadiaNexus.AD_Logic.DIFFICULTY_DEFS[diff or ""] and info .. " · " .. loc["diff_" .. diff] or info
        end,
        isPaused      = function(save) return S:CanContinue(save) end,
        prepare       = function() R:CloseOldRuns() end,
        onNewGame     = function(slot)
            local E = ArcadiaNexus.AD_Engine
            if E then E:StartGame({ slot = slot, mode = "new" }) end
        end,
        onContinue    = function(slot)
            local E = ArcadiaNexus.AD_Engine
            if E and not E:StartGame({ slot = slot, mode = "continue" }) then R:ShowNote(L.slot_broken_note) end
        end,
    })
end

function R:EnterSlotMenu()
    self.state = "MENU"
    ArcadiaNexus.UI.HideResultDialog(self._stage)
    if self._logoTex  then self._logoTex:Hide()  end
    if self._startBtn then self._startBtn:Hide() end
    if self._exitBtn  then self._exitBtn:Show()  end
    if self._pauseBtn then self._pauseBtn:Hide() end
    self._keyFrame:EnableKeyboard(false)
    if self._slotMenu then self._slotMenu:Show() end
end

-- Setzt den Pause-Button Label (SetLabel = ArcadiaButton API)
function R:_SetPauseMode(mode)
    self._pauseBtnMode = mode
    if not self._pauseBtn then return end
    local L = ArcadiaNexus.GetLocaleTable("ALIENDEFENSE")
    if mode == "pause" then
        self._pauseBtn:SetLabel(L["btn_pause"]       or "Pause")
    elseif mode == "resume" then
        self._pauseBtn:SetLabel(L["btn_resume_game"] or "Fortsetzen")
    end
end

-- ── Pause ────────────────────────────────────────────────────
function R:_CreatePauseOverlay()
    local field = self._stage
    local L     = ArcadiaNexus.GetLocaleTable("ALIENDEFENSE")
    local ovl = CreateFrame("Frame", nil, field, "BackdropTemplate")
    ovl:SetSize(200, 56)
    ovl:SetPoint("CENTER", field, "CENTER", 0, 0)
    ovl:SetFrameLevel(field:GetFrameLevel() + 35)
    ovl:EnableMouse(false)
    ovl:SetBackdrop({
        bgFile = WHITE8X8, edgeFile = WHITE8X8, edgeSize = 2,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    ovl:SetBackdropColor(0, 0, 0, 0.82)
    ovl:SetBackdropBorderColor(0.35, 0.75, 0.95, 1)
    local fs = ovl:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("CENTER", ovl, "CENTER", 0, 0)
    fs:SetText(L["state_paused"] or "Pause")
    fs:SetTextColor(0.55, 0.90, 1.00, 1)
    ovl:Hide()
    self._pauseOverlay = ovl
end


-- ══════════════════════════════════════════════════════════════
--  ZUSTANDSÜBERGÄNGE
-- ══════════════════════════════════════════════════════════════

function R:EnterIdleState()
    local E = ArcadiaNexus.AD_Engine
    if E and E._sessionId and E.state ~= "IDLE" then return end
    if not self.frame then return end
    self.state = "IDLE"
    self:_HideSprites()
    self:HideShop()
    ArcadiaNexus.UI.HideResultDialog(self._stage)
    self._pauseOverlay:Hide()
    self._logoTex:Show()
    self._slotMenu:Hide()
    self._startBtn:Show()
    self._exitBtn:Hide()
    self._pauseBtn:Hide()
    self:_ShowHUD(false)
    self._diffDropdown:RefreshDisplay()
    self._diffDropdown:SetEnabled(true)
    self:_SetPauseMode("pause")
    self._keyFrame:EnableKeyboard(false)
    self:_SetFxDriver(false)
    self:CloseOldRuns()
end

function R:OnGameStarted(gs)
    self.state = "PLAYING"
    self:ShowNote(nil)
    self:HideShop()
    self:_SetFxDriver(true)
    self:_ClearFx()
    self._vfxTime = 0
    ArcadiaNexus.UI.HideResultDialog(self._stage)
    self._pauseOverlay:Hide()
    self._logoTex:Hide()
    self._slotMenu:Hide()
    self:_ShowHUD(true)
    self:_KeysOn()
    self._startBtn:Hide()
    self._exitBtn:Show()
    self._pauseBtn:Show()
    self._diffDropdown:RefreshDisplay()
    self._diffDropdown:SetEnabled(false)
    self:_SetPauseMode("pause")
    self:UpdateHUD(gs)
    self:UpdatePhysics(gs, 0)
end

function R:OnWaveAdvanced(gs)
    self:HideShop()
    self:_ClearFx()
    ArcadiaNexus.UI.HideResultDialog(self._stage)
    self:_SetPauseMode("pause")
    self._pauseBtn:Show()
    self:_KeysOn()
    self:UpdateHUD(gs)
    self:UpdatePhysics(gs, 0)
end

-- ── Einzelne Ereignisse der Logik ────────────────────────────
function R:_Flare(x, y, size, r, g, b)
    _EmitFx(self._fxPool, { tex = TEX_GLOW, x = x, y = y, w0 = size * 0.5, w1 = size, life = 0.22, r = r, g = g, b = b, a = 0.9 })
end

function R:OnAction(act, gs)
    local Logic, kind = ArcadiaNexus.AD_Logic, act.type
    if kind == "alien_killed" or kind == "alien_crashed" then self:_SpawnExplosion(act.x, act.y, (act.kind == "P" or act.kind == "B") and 1.2 or 0.9)
    elseif kind == "boss_killed" then
        for i = -1, 1 do self:_SpawnExplosion(act.x + i * 35, act.y, 1.8) end
    elseif kind == "rocket_blast" then
        self:_SpawnExplosion(act.x, act.y, 1.3)
        _EmitFx(self._fxPool, { tex = FX_DOME, x = act.x, y = act.y, w0 = 30, w1 = Logic.ROCKET_R * 2 / FX_EDGE, life = 0.3, r = 1, g = 0.7, b = 0.2, a = 0.9 })
    elseif kind == "alien_hurt" or kind == "boss_hurt" or kind == "shot_broken" then self:_Flare(act.x, act.y, 22, 1, 0.9, 0.5)
    elseif kind == "boss_open" then self:_Flare(act.x, act.y, 90, 0.4, 0.9, 1)
    elseif kind == "alien_healed" then self:_Flare(act.x, act.y, 34, 0.3, 1, 0.4)
    elseif kind == "building_hit" then self:_SpawnExplosion(Logic:BuildingX(act.index), Logic.BUILDING_TOP + 14, act.lost and 2 or 1)
    elseif kind == "roof_hit" then self:_Flare(Logic:BuildingX(act.index), Logic.BUILDING_TOP, 90, 0.4, 0.7, 1)
    elseif kind == "player_hit" then self:_SpawnExplosion(gs.playerX, Logic.PLAYER_Y, 1.2, "player")
    elseif kind == "weapon_collected" then self:_Flare(gs.playerX, Logic.PLAYER_Y, 60, 1, 0.86, 0.25) end
end

-- ══════════════════════════════════════════════════════════════
--  ZEICHNEN
--  Jede Ebene hat einen Vorrat an Texturen. _Sprite nimmt die nächste freie, _EndSprites blendet den Rest aus.
-- ══════════════════════════════════════════════════════════════

local LAYERS = { base = { "ARTWORK", -4 }, smoke = { "ARTWORK", -2 }, body = { "ARTWORK", 0 }, top = { "ARTWORK", 4 } }

function R:_BeginSprites()
    self._sprites = self._sprites or { base = { n = 0 }, smoke = { n = 0 }, body = { n = 0 }, top = { n = 0 } }
    for _, pool in pairs(self._sprites) do pool.n = 0 end
end

function R:_Sprite(layer, path, x, y, w, h, r, g, b, a)
    local pool = self._sprites[layer]
    pool.n = pool.n + 1
    local tex = pool[pool.n]
    if not tex then
        tex = self._fieldFrame:CreateTexture(nil, LAYERS[layer][1], nil, LAYERS[layer][2])
        pool[pool.n] = tex
    end
    if tex._path ~= path then
        tex:SetTexture(path)
        tex:SetBlendMode(ADDITIVE[path] and "ADD" or "BLEND")
        tex._path = path
    end
    tex:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
    tex:SetSize(w, h)
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", x, -y)
    tex:Show()
end

function R:_Art(layer, art, x, y, w, h, a) self:_Sprite(layer, art[1], x, y, w, h, art[2], art[3], art[4], a) end

function R:_EndSprites()
    for _, pool in pairs(self._sprites) do
        for i = pool.n + 1, #pool do pool[i]:Hide() end
    end
end

function R:_HideSprites()
    if not self._sprites then return end
    self:_BeginSprites()
    self:_EndSprites()
end

--- Gepunktete Linie, z. B. die Sturzbahn oder der Flickstrahl
function R:_Dots(x1, y1, x2, y2, r, g, b, a)
    local n = math.max(2, math.min(14, math.floor(math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) / 18)))
    for i = 1, n do self:_Sprite("top", WHITE8X8, x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n, 4, 4, r, g, b, a) end
end

--- Reihe kleiner Lampen, on davon leuchten
function R:_Lamps(x, y, max, on, r, g, b)
    for i = 1, max do
        local lit = i <= on
        self:_Sprite("top", WHITE8X8, x + (i - (max + 1) / 2) * 12, y, 8, 6, lit and r or 0.15, lit and g or 0.12, lit and b or 0.12)
    end
end

--- Rauch über einem beschädigten Gebäude: n Wolken steigen versetzt auf, hinter Kanone und Schüssen
function R:_Smoke(x, y, n, shade)
    for i = 1, n do
        local p = (self._vfxTime * 0.35 + i / n) % 1
        local size = 14 + 20 * p
        self:_Sprite("smoke", FX_SMOKE, x + (i * 37 % 50 - 25) + 5 * math.sin(self._vfxTime + i * 2), y - 38 * p, size, size,
            shade, shade, shade * 1.1, 0.75 * math.min(1, p * 6) * (1 - p))
    end
end

function R:_DrawBase(gs)
    local Logic = ArcadiaNexus.AD_Logic
    for i, b in ipairs(gs.buildings) do
        local x, top, stands = Logic:BuildingX(i), Logic.BUILDING_TOP, b.hp > 0
        self:_Art("base", ART.building[Logic.BUILDINGS[i]][stands and 1 or 2], x, top + 30, Logic.BUILDING_W, 60)
        if stands then
            local max = Logic:MaxHp(gs)
            local warn = b.hp == 1 and self._vfxTime * 3 % 1 < 0.5
            if b.hp <= max / 2 then self:_Smoke(x, top + ROOF_Y, b.hp == 1 and 3 or 1, 0.75) end
            self:_Lamps(x, top + 48, max, b.hp, 1, warn and 0.15 or 0.8, warn and 0.1 or 0.25)
            if b.mount == "GUN" then self:_Art("body", ART.turret, x, top + ROOF_Y - 10, 28, 22)
            elseif b.mount == "ROOF" then self:_Art("body", ART.roof, x, top + 6, Logic.BUILDING_W, 20, 0.25 + 0.75 * b.roof / Logic.ROOF_GUARD) end
        else
            self:_Smoke(x, top + 34, 4, 0.45)
        end
    end
end

function R:_DrawFoes(gs)
    local Logic = ArcadiaNexus.AD_Logic
    local byId = {}
    for _, a in ipairs(gs.aliens) do byId[a.id] = a end
    for _, a in ipairs(gs.aliens) do
        local def, art = Logic.FOES[a.kind], ART.foe[a.kind]
        local shake = a.mode == "warn" and math.sin(self._vfxTime * 45) * 2 or 0
        if a.mode == "warn" then
            self:_Dots(a.x, a.y, a.tx, Logic.BUILDING_TOP, 1, 0.25, 0.2, 0.8)
            self:_Sprite("top", TEX_RING, a.tx, Logic.BUILDING_TOP, 40, 40, 1, 0.3, 0.2)
        end
        self:_Art("body", art, a.x + shake, a.y, def.w, def.h)
        if def.hp > 1 and a.hp < def.hp then self:_Lamps(a.x, a.y - def.h / 2 - 5, def.hp, a.hp, 1, 0.8, 0.2) end
        if a.crate then self:_Sprite("top", TEX_STAR, a.x, a.y, 26, 26, 1, 0.85, 0.2, 0.5 + 0.4 * math.sin(self._vfxTime * 6)) end
        local patient = a.beamId and byId[a.beamId]
        if patient then self:_Dots(a.x, a.y, patient.x, patient.y, 0.3, 1, 0.4, 0.9) end
    end
end

function R:_DrawBoss(gs)
    local Logic, b = ArcadiaNexus.AD_Logic, gs.boss
    if not b then return end
    local def, art = Logic.BOSSES[b.id], ART.boss[b.id]
    if b.mode == "warn" or b.mode == "grab" then
        local len = Logic.BUILDING_TOP - b.y
        self:_Sprite("base", WHITE8X8, b.x, b.y + len / 2, 44, len, 0.4, 0.9, 1, b.mode == "grab" and 0.45 or 0.12 + 0.1 * math.sin(self._vfxTime * 14))
        self:_Art("body", ART.arm, b.x, b.y + Logic.ARM_OFS, 26, 34)
        self:_Lamps(b.x, b.y + Logic.ARM_OFS + 22, 3, math.ceil(b.arm / 3), 1, 0.4, 0.2)
    end
    self:_Art("body", art, b.x, b.y, def.w, def.h)
    -- Letzte Phase des Oberreklamators: Der Kern glüht im Messingring
    if b.id == "CLAIM" and b.phase == 3 then
        self:_Sprite("top", TEX_GLOW, b.x, b.y, 46, 46, 1, 0.4, 0.15, 0.8 + 0.2 * math.sin(self._vfxTime * 9))
        self:_Sprite("top", TEX_GLOW, b.x, b.y, 24, 24, 1, 0.9, 0.55)
    end
    if b.puffs then
        for i, p in ipairs(Logic.PUFFS) do
            local k = 0.7 + 0.3 * b.puffs[i] / Logic.PUFF_HP       -- angeschossene Wolle schrumpft
            if b.puffs[i] > 0 then self:_Art("top", ART.wool, b.x + p[1], b.y + p[2], 44 * k, 36 * k) end
        end
    end
end

--- Laserstrahl: Schein, Strahl und heller Kern, dazu ein Funkeln an der Mündung
function R:_DrawLaser(shot)
    local w, bottom = ArcadiaNexus.AD_Logic.LASER_W, shot.y + shot.h / 2
    self:_Sprite("smoke", WHITE8X8, shot.x, shot.y, w, shot.h, 0.2, 0.75, 0.9, 0.4)
    self:_Sprite("body", WHITE8X8, shot.x, shot.y, w / 2, shot.h, 0.37, 0.88, 0.88, 0.9)
    self:_Sprite("top", WHITE8X8, shot.x, shot.y, 2, shot.h, 1, 1, 1)
    self:_Sprite("top", TEX_GLOW, shot.x, bottom, w * 3, w * 3, 0.6, 1, 1)
end

function R:_DrawCannon(gs)
    local Logic = ArcadiaNexus.AD_Logic
    local x, y = gs.playerX, Logic.PLAYER_Y + 1      -- gleicht den leeren Bildrand aus, die Rollen stehen auf der Schiene
    if gs.stunT > 0 then
        self:_Sprite("body", ART.cannon[1], x, y, Logic.PLAYER_W, Logic.PLAYER_H, 0.35, 0.3, 0.3)
        self:_Sprite("top", WHITE8X8, x, y + 24, math.max(1, 44 * (1 - gs.stunT / Logic.STUN_T)), 4, 1, 0.6, 0.2)
        return
    end
    local blink = gs.invulnT > 0 and self._vfxTime * 8 % 1 < 0.5
    self:_Sprite("body", ART.cannon[1], x, y, Logic.PLAYER_W, Logic.PLAYER_H, 1, 1, 1, blink and 0.4 or 1)
    if gs.domeT > 0 then
        -- so groß wie der Schutz in Logic:HitsDome; kurz vor dem Ende flackert sie
        local size = (Logic.DOME_R + 6) * 2 / FX_EDGE + 1.5 * math.sin(self._vfxTime * 7)
        local fading = gs.domeT < 0.6 and self._vfxTime * 10 % 1 < 0.5
        self:_Sprite("top", TEX_GLOW, x, y, size * 1.2, size * 1.2, 0.3, 0.7, 1, 0.35)
        self:_Sprite("top", FX_DOME, x, y, size, size, 0.55, 0.9, 1, fading and 0.35 or 0.95)
    end
end

function R:UpdatePhysics(gs, dt)
    if not gs or not self._fieldFrame then return end
    local Logic = ArcadiaNexus.AD_Logic
    self._vfxTime = self._vfxTime + (dt or 0)
    local chapter = Logic:Chapter(gs.wave)
    if self._chapter ~= chapter then self._bgTex:SetTexture(AD_PATH .. "ad_bg_" .. chapter); self._chapter = chapter end
    self:_BeginSprites()
    self:_DrawBase(gs)
    self:_DrawFoes(gs)
    self:_DrawBoss(gs)
    for _, shot in ipairs(gs.playerShots) do
        if shot.kind == "laser" then self:_DrawLaser(shot)
        elseif shot.kind == "rocket" then self:_Art("top", ART.rocket, shot.x, shot.y, 14, 28)
        else self:_Art("top", ART.shot, shot.x, shot.y, 12, 24) end
    end
    for _, shot in ipairs(gs.alienShots) do
        local look = FOE_SHOT[shot.kind]
        self:_Art("top", look[1], shot.x, shot.y, look[2], look[3])
    end
    for _, drop in ipairs(gs.weaponDrops) do
        self:_Art("top", ART.crate[drop.wtype], drop.x, drop.y, 24, 24)
    end
    self:_DrawCannon(gs)
    self:_EndSprites()
end

-- ══════════════════════════════════════════════════════════════
--  DEV-LESESCHNITTSTELLE (PLAN_DEVMODE Schritt 6)
--  Das Hitbox-Overlay liegt im Dev-Addon (ArcadiaNexusEditors/Dev/AlienDefenseOverlay.lua) und liest nur hierüber.
--  Vertrag (Test _tools/tests/aliendefense_renderer.lua): R:DevView(gs) → nil ohne Spielfeld/Spielstand, sonst
--    { field, player, aliens (samt Boss), shots, alienShots (samt Bomben), buildings (nur stehende) }, je Liste box = { x, y, w, h }
--    in Spielfeld-Koordinaten (TOPLEFT, y nach unten). Jeder Aufruf liefert neue Tabellen.
-- ══════════════════════════════════════════════════════════════
function R:DevView(gs)
    local field, L = self._fieldFrame, ArcadiaNexus.AD_Logic
    if not field or type(gs) ~= "table" then return nil end
    local view = { field = field, player = {}, aliens = {}, shots = {}, alienShots = {}, buildings = {} }
    local function Add(list, x, y, w, h) list[#list + 1] = { x = x - w / 2, y = y - h / 2, w = w, h = h } end
    for _, b in ipairs(L.PLAYER_BOXES) do Add(view.player, gs.playerX + b.x, L.PLAYER_Y + b.y, b.w, b.h) end
    for _, a in ipairs(gs.aliens) do Add(view.aliens, a.x, a.y, L.FOES[a.kind].w, L.FOES[a.kind].h) end
    if gs.boss then Add(view.aliens, gs.boss.x, gs.boss.y, L.BOSSES[gs.boss.id].w, L.BOSSES[gs.boss.id].h) end
    for _, s in ipairs(gs.playerShots) do Add(view.shots, s.x, s.y, s.h and L.LASER_W or L.SHOT_W, s.h or L.SHOT_H) end
    for _, s in ipairs(gs.alienShots) do Add(view.alienShots, s.x, s.y, L.FOE_SHOTS[s.kind].w, L.FOE_SHOTS[s.kind].h) end
    for i, b in ipairs(gs.buildings) do
        if b.hp > 0 then Add(view.buildings, L:BuildingX(i), (L.BUILDING_TOP + L.FIELD_H) / 2, L.BUILDING_W, L.FIELD_H - L.BUILDING_TOP) end
    end
    return view
end

-- ══════════════════════════════════════════════════════════════
--  DIALOGE
-- ══════════════════════════════════════════════════════════════

function R:ShowPause()
    if self._pauseOverlay then self._pauseOverlay:Show() end
    if self._keyFrame     then self._keyFrame:EnableKeyboard(true) end
    self:_SetPauseMode("resume")
end

function R:HidePause()
    if self._pauseOverlay then self._pauseOverlay:Hide() end
    self:_SetPauseMode("pause")
end

--- Welle geschafft: Werkstatt, nach Welle 30 zuerst der Sieg.
function R:ShowWaveWin(gs)
    self._keyFrame:EnableKeyboard(false)
    self._pauseBtn:Hide()
    self._pauseOverlay:Hide()
    if gs.wave == ArcadiaNexus.AD_Logic.WAVE_COUNT and not gs.endlessChosen then self:_ShowVictory(gs) else self:ShowShop(gs) end
end

function R:_ShowVictory(gs)
    local L, E = ArcadiaNexus.GetLocaleTable("ALIENDEFENSE"), ArcadiaNexus.AD_Engine
    local sid, waveId = E._sessionId, gs.waveId
    ArcadiaNexus.UI.ShowArcadeResult(self._stage, {
        title      = L.state_victory,
        titleColor = { 0, 1, 0 },
        xp         = gs.resultData and gs.resultData.awardedXP or 0,
        gold       = gs.resultData and gs.resultData.awardedGold or 0,
        isCurrent  = function() return E.gameState == gs and E._sessionId == sid and E.state == "TRANSITION" and gs.waveId == waveId end,
        score      = gs.score,
        gameId     = "ALIENDEFENSE",
        difficulty = gs.difficulty,
        result     = "WIN",
        lines      = { string.format(L.popup_kills, gs.totalKillsAllWaves) },
        L          = L,
        buttons    = {
            { label = L.btn_endless, onClick = function() E:ChooseEndless(waveId) end },
            { label = L.btn_exit, onClick = function() E:StopGame() end },
        },
    })
end

function R:ShowGameOver(gs)
    local L, E = ArcadiaNexus.GetLocaleTable("ALIENDEFENSE"), ArcadiaNexus.AD_Engine
    local sid = E._sessionId
    self:_SetPauseMode("pause")
    self._keyFrame:EnableKeyboard(false)
    self._pauseBtn:Hide()
    ArcadiaNexus.UI.ShowArcadeResult(self._stage, {
        title      = gs.runResult == "WIN" and L.state_endless_end or L.state_gameover,
        titleColor = { 1, 0.27, 0.27 },
        xp         = gs.resultData and gs.resultData.awardedXP or 0,
        gold       = gs.resultData and gs.resultData.awardedGold or 0,
        isCurrent  = function() return E.gameState == gs and E._sessionId == sid and E.state == "GAMEOVER" end,
        score      = gs.score,
        gameId     = "ALIENDEFENSE",
        difficulty = gs.difficulty,
        result     = gs.runResult or "LOSS",
        lines      = { string.format(L.popup_wave, gs.wave), string.format(L.popup_kills, gs.totalKillsAllWaves) },
        L          = L,
        onRetry    = function() self:_RetryFromResult() end,
        onExit     = function() E:StopGame() end,
    })
end

function R:_RetryFromResult()
    local E = ArcadiaNexus.AD_Engine
    E:StartGame({ slot = E.activeSlot, mode = "new", difficulty = E.gameState and E.gameState.difficulty })
end

function R:FlashScreen(r, g, b, alpha)
    if not self._flashTex then return end
    self._flashR = r or 1
    self._flashG = g or 1
    self._flashB = b or 1
    self._flashTex:SetVertexColor(r or 1, g or 1, b or 1, alpha or 0.6)
end

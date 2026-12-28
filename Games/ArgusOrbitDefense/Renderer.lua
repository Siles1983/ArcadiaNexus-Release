-- ============================================================
--  ArgusOrbitDefense – Renderer.lua
--  Fenster, Schiff, Felsen, Geschosse, Bedienleiste und Dialoge. Schreibt NIE in den Game-State zurück.
--  Kopfzeile, unteres Band und Verbesserungen: Hud.lua. Kristall, Konvoi, Minen, Bosse: Scene.lua.
--
--  Aufbau: _panel (Rahmen) > _window (Öffnung, schneidet ab) > _fieldFrame (655 x 510 Einheiten, verkleinert).
--  _stage liegt unverkleinert über der Öffnung und trägt Logo, Meldungen, Slotmenü und Dialoge.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AOD_Renderer = {}
local R = ArcadiaNexus.AOD_Renderer

local function Loc()
    return ArcadiaNexus.GetLocaleTable("ARGUSORBDEFENSE") or {}
end

-- ── Registrierung (Datei-Ebene) ───────────────────────────────
ArcadiaNexus.RegisterGame({ save = { slots = 3 },
    id        = "ARGUSORBDEFENSE",
    label     = "Argus Orbit Defense",
    category  = "ARCADE",
    renderer  = "AOD_Renderer",
    engine    = "AOD_Engine",
    container = "_aodContainer",
    logo      = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusOrbitDefense\\Assets\\aod_logo",
    xp        = 10,
    -- Gamepad (Roadmap 1.5, Schritt 6): dieselben Befehle wie die Tastatur (E:HandleKey).
    input = {
        actions = {
            { id = "ROTATE_LEFT",  key = "LEFT",   pad = "PADDLEFT",   hold = true, labelKey = "pad_action_rotate_left" },
            { id = "ROTATE_RIGHT", key = "RIGHT",  pad = "PADDRIGHT",  hold = true, labelKey = "pad_action_rotate_right" },
            { id = "THRUST",       key = "UP",     pad = "PADDUP",     hold = true, labelKey = "pad_action_thrust" },
            { id = "FIRE",         key = "SPACE",  pad = "PAD1",       hold = true, labelKey = "pad_action_fire" },
            { id = "PAUSE",        key = "ESCAPE", pad = "PADFORWARD", labelKey = "pad_action_pause" },
        },
        send = function(key, down)
            local action = ({ LEFT = "ROTATE_LEFT", RIGHT = "ROTATE_RIGHT", UP = "THRUST", SPACE = "FIRE", ESCAPE = "PAUSE" })[key]
            local E = ArcadiaNexus.AOD_Engine
            if not (action and E) then return end
            if down and not (E.state == "PLAYING" or action == "PAUSE" and E.state == "PAUSED") then return end
            E:HandleKey(action, down)
        end,
    },
})

-- ── Asset-Pfade ───────────────────────────────────────────────
local ASSETS        = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusOrbitDefense\\Assets\\"
local ASSET_STARS   = ASSETS .. "aod_stars_1"
local ASSET_STARS2  = ASSETS .. "aod_stars_2"   -- nahe Sterne, blenden ein und aus
local ASSET_SHIP    = ASSETS .. "aod_ship"
local ASSET_THRUST  = ASSETS .. "aod_thrust"    -- weiß, wird eingefärbt wie der Schuss
local ASSET_SHOT    = ASSETS .. "aod_shot"
local ASSET_RING    = ASSETS .. "aod_fx_ring"
local ASSET_FRAME   = ASSETS .. "aod_frame"
local ASSET_SKY     = ASSETS .. "aod_bg_"       -- und die Nummer des Kapitels
local WHITE         = "Interface\\Buttons\\WHITE8X8"

-- Logo
local ASSET_LOGO   = ASSETS .. "aod_logo"

-- ── Logo-Konstanten ───────────────────────────────────────────
local LOGO_W = 360
local LOGO_H = 360
local LOGO_X = 0
local LOGO_Y = 0

-- ── Layout-Konstanten (docs/GDD/ArgusOrbitDefense/01_GDD.md §4) ─
local FRAME_W, FRAME_H, FRAME_X, FRAME_Y = 620, 514, -10, 8   -- Rahmen auf der Leinwand
local HOLE_W, HOLE_H, HOLE_X, HOLE_Y     = 560, 436, 30, -44  -- Öffnung im Rahmen
local FIELD_W, FIELD_H = 655, 510                              -- Spieleinheiten (Logic.FIELD_W/H)

-- Je Gestein zwei Formen, je Gegner Bild, Größe und Abstand der Schubflamme
local ROCK_ASSETS = {
    rock = { ASSETS .. "aod_rock_1", ASSETS .. "aod_rock_2" },
    ice  = { ASSETS .. "aod_ice_1",  ASSETS .. "aod_ice_2" },
    fel  = { ASSETS .. "aod_fel_1",  ASSETS .. "aod_fel_2" },
}
local FOES = {
    hunter = { tex = ASSETS .. "aod_hunter",       size = 34, thrust = 14 },
    mine   = { tex = ASSETS .. "aod_minelayer",    size = 40, thrust = 22 },
    shield = { tex = ASSETS .. "aod_shieldbearer", size = 50, thrust = 20 },
}
R.POWER_ICONS = {}
for _, key in ipairs({ "SHIELD", "RAPID", "SPREAD", "BOMB", "LIFE" }) do R.POWER_ICONS[key] = ASSETS .. "aod_pu_" .. key:lower() end
local HOLY_FIRE, FEL_FIRE = { 1, 0.8, 0.5 }, { 0.65, 1, 0.3 }     -- Flamme und Schuss: Draenei, Legion
local HOLY_SHOT = { 0.65, 0.92, 1 }
-- Größer gezeichnet als die Trefferkreise, weil das Feld verkleinert erscheint. Das Motiv füllt 112 von 128 px des Bildes.
local METEOR_SIZE = { BIG=50, MEDIUM=31, SMALL=20 }
-- Farbe der Bruchstücke
local ROCK_COLORS = { rock = { 0.88, 0.80, 0.70 }, ice = { 0.55, 0.88, 1 }, fel = { 0.50, 0.95, 0.35 } }
local PLAIN, FUSE_COLOR = { 1, 1, 1 }, { 1, 0.55, 0.45 }   -- Teufelsgestein kurz vor der Explosion

-- ── Pool-Groessen ─────────────────────────────────────────────
local POOL_METEORS   = 40
local POOL_BULLETS   = 40
local POOL_H_BULLETS = 20
local POOL_HUNTERS   = 8
local POOL_POWERUPS  = 10
local POOL_PARTICLES = 60

-- ── Renderer-State ────────────────────────────────────────────
R.frame          = nil
R._canvas        = nil
R._controlsFrame = nil
R._fieldFrame    = nil
R._keyFrame      = nil
R._shipFrame     = nil
R._shipTex       = nil
R._thrustFrame   = nil
R._thrustTex     = nil
R._stars2Tex     = nil        -- Nah-Schicht (Fade)
R._starFarTex    = nil
R._starNearTex   = nil
R._shipParallaxX = 0
R._shipParallaxY = 0
R._meteorPool    = {}
R._bulletPool    = {}
R._hBulletPool   = {}
R._hunterPool    = {}
R._hunterThrustPool = {}      -- Schubflammen, je Gegner eine
R._puPool        = {}
R._particlePool  = {}
R._flashFrame    = nil
R._flashTex      = nil
R._pauseOverlay  = nil
R._shieldRing    = nil
R._waveBanner    = nil
R._waveBannerFS  = nil
R._hunterBannerFS = nil
R._pauseFS       = nil
R._livesTex      = {}
R._btnStartStop  = nil   -- Alias, bleibt für Kompatibilität
R._exitBtn       = nil
R._btnPause      = nil
R._pauseBtn      = nil
R._cbEndless     = nil
R._endlessChk    = nil
R._cbEndlessLbl  = nil
R._diffDropdown  = nil
R._logoTex       = nil
R._endlessMode   = true
R._lastDiff      = "normal"
R._particleUpdateRunning = false

-- ── Init ──────────────────────────────────────────────────────
function R:Init()
    self:_CreateMainFrame()
    self:_CreateFieldFrame()
    self:_CreateLogo()
    self:_CreateHUD()
    self:_CreateShip()
    self:_CreatePools()
    self:_CreateFlash()
    self:_CreateScene()
    self:_CreatePauseOverlay()
    self:_CreateControls()
    self:_CreateSlotMenu()
    self:_CreateKeyFrame()
    self:EnterIdleState()
end

-- ── Container ─────────────────────────────────────────────────
function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end

    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_AOD_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    ArcadiaNexus._aodContainer = f

    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide("ARGUSORBDEFENSE", ArcadiaNexus.AOD_Engine, function(E)
            if E.state == "PLAYING" or E.state == "PAUSED" or E.state == "WAVE_CLEAR" then
                E:SaveAndPause()
            elseif E.state == "GAMEOVER" then
                E:StopGame()
            end
        end)
        if R.state == "MENU" then
            R:EnterIdleState()
        end
        R:_KeysOff()
    end)
end

-- ── Spielfeld ─────────────────────────────────────────────────
function R:_CreateFieldFrame()
    local canvas = self._canvas
    if not canvas then return end

    local panel = CreateFrame("Frame", nil, canvas)
    panel:SetSize(FRAME_W, FRAME_H)
    panel:SetPoint("TOPLEFT", canvas, "TOPLEFT", FRAME_X, FRAME_Y)
    local art = panel:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints(panel)
    art:SetTexture(ASSET_FRAME)
    self._panel = panel

    local window = CreateFrame("Frame", nil, panel)
    window:SetSize(HOLE_W, HOLE_H)
    window:SetPoint("TOPLEFT", panel, "TOPLEFT", HOLE_X, HOLE_Y)
    window:SetClipsChildren(true)
    self._window = window

    -- Das ganze Feld wird verkleinert: Die Spieleinheiten bleiben die aus 1.3.0, damit bleibt das Fluggefühl gleich.
    local field = CreateFrame("Frame", nil, window)
    field:SetSize(FIELD_W, FIELD_H)
    field:SetScale(HOLE_W / FIELD_W)
    field:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)

    local stage = CreateFrame("Frame", nil, panel)
    stage:SetAllPoints(window)
    stage:SetFrameLevel(field:GetFrameLevel() + 30)
    stage:EnableMouse(false)
    self._stage = stage

    -- Himmel über Argus als unterste Textur, die Sterne ziehen darüber
    local sky = field:CreateTexture(nil, "BACKGROUND", nil, -2)
    sky:SetAllPoints(field)
    sky:SetTexture(ASSET_SKY .. "1")
    self._spaceTex = sky

    -- Eine Textur pro Schicht: UV-Repeat statt zweier Kopien (keine Naht, kein Y-Wrap-Loch)
    local function MakeStarLayer(path, sublevel)
        local t = field:CreateTexture(nil, "BACKGROUND", nil, sublevel)
        t:SetAllPoints(field)
        t:SetTexture(path, "REPEAT", "REPEAT")
        if not t:GetTexture() then t:SetTexture(path) end
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(true) end
        if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
        return t
    end

    local farTex  = MakeStarLayer(ASSET_STARS,  -1)
    local nearTex = MakeStarLayer(ASSET_STARS2,  0)
    nearTex:SetAlpha(0)
    self._starFarTex  = farTex
    self._starNearTex = nearTex
    self._stars2Tex   = nearTex

    local function Wrap01(x)
        return x - math.floor(x)
    end

    local function ScrollStar(tex, ox, oy, w, h)
        if not tex or not tex.SetTexCoord then return end
        ox = math.floor(ox + 0.5)
        oy = math.floor(oy + 0.5)
        local u = Wrap01(ox / w)
        local v = Wrap01(oy / h)
        tex:SetTexCoord(u, u + 1, v, v + 1)
    end

    -- Eigener Frame für Parallax+Fade — wird nie von particleUpdate überschrieben
    local fadeFrame = CreateFrame("Frame", nil, field)
    fadeFrame:SetAllPoints(field)
    fadeFrame:EnableMouse(false)
    local _fadeDir = 1
    local _fadeVal = 0
    local _fadeSpeed = 0.12
    local _farX, _nearX = 0, 0
    local FAR_PX  = 12
    local NEAR_PX = 28
    -- Parallax/Fade über GameLoop (PLAN_AUDIT_2026-11-22, G-06), läuft solange das Feld sichtbar ist.
    local fadeLoop = ArcadiaNexus.GameLoop.Create(nil, fadeFrame)
    fadeLoop:Start(function(dt)
        _fadeVal = _fadeVal + _fadeDir * _fadeSpeed * dt
        if _fadeVal >= 1 then _fadeVal = 1; _fadeDir = -1
        elseif _fadeVal <= 0 then _fadeVal = 0; _fadeDir = 1 end
        nearTex:SetAlpha(_fadeVal)

        _farX  = _farX  + FAR_PX  * dt
        _nearX = _nearX - NEAR_PX * dt
        -- Flug-Parallax über Geschwindigkeit, nicht Position — Screen-Wrap darf nicht springen
        local E = ArcadiaNexus.AOD_Engine
        local Settings = ArcadiaNexus.AOD_Settings
        local ship = E and E.gameState and E.gameState.ship
        if Settings and Settings:Get("shipParallax") ~= false
            and E and E.state == "PLAYING" and ship and ship.alive then
            R._shipParallaxX = (R._shipParallaxX or 0) + (ship.vx or 0) * 0.18 * dt
            R._shipParallaxY = (R._shipParallaxY or 0) + (ship.vy or 0) * 0.18 * dt
        end
        local w = field:GetWidth() or FIELD_W
        local h = field:GetHeight() or FIELD_H
        if w < 10 then w = FIELD_W end
        if h < 10 then h = FIELD_H end
        local px = R._shipParallaxX or 0
        local py = R._shipParallaxY or 0
        ScrollStar(farTex,  _farX + px * 0.45, py * 0.4, w, h)
        ScrollStar(nearTex, _nearX + px,       py,       w, h)
    end, { maxDt = 0.25 })

    -- Wellen-Einblendung (kurz, Mitte)
    local banner = CreateFrame("Frame", nil, stage)
    banner:SetSize(500, 90)
    banner:SetPoint("CENTER", stage, "CENTER", 0, 90)
    banner:SetFrameLevel(stage:GetFrameLevel() + 2)
    banner:EnableMouse(false)
    local bannerFS = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    bannerFS:SetPoint("CENTER", banner, "CENTER", 0, 10)
    bannerFS:SetTextColor(0.55, 0.82, 1, 1)
    local hunterFS = banner:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    hunterFS:SetPoint("TOP", bannerFS, "BOTTOM", 0, -8)
    hunterFS:SetWidth(480)
    hunterFS:SetTextColor(1, 0.93, 0.75, 1)
    hunterFS:Hide()
    banner:Hide()
    self._waveBanner     = banner
    self._waveBannerFS   = bannerFS
    self._hunterBannerFS = hunterFS

    self._fieldFrame = field
end

-- ── _CreateLogo ───────────────────────────────────────────────
function R:_CreateLogo()
    if not self._stage then return end
    local UI = ArcadiaNexus.UI
    self._logoTex = UI.CreateGameLogo(
        self._stage,
        ASSET_LOGO,
        { w=LOGO_W, h=LOGO_H, x=LOGO_X, y=LOGO_Y }
    )
end

-- ── Schiff ────────────────────────────────────────────────────
function R:_CreateShip()
    local field = self._fieldFrame
    if not field then return end
    local fl = field:GetFrameLevel()

    local sf = CreateFrame("Frame", nil, field)
    sf:SetSize(40, 40)
    sf:SetPoint("CENTER", field, "BOTTOMLEFT", 0, 0)
    sf:SetFrameLevel(fl + 5)
    sf:EnableMouse(false)
    local tex = sf:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(sf)
    tex:SetTexture(ASSET_SHIP)

    local shieldRing = sf:CreateTexture(nil, "BACKGROUND")
    shieldRing:SetSize(58, 58)
    shieldRing:SetPoint("CENTER", sf, "CENTER", 0, 0)
    shieldRing:SetTexture(ASSET_RING)
    shieldRing:SetVertexColor(0.45, 0.8, 1)
    shieldRing:SetBlendMode("ADD")
    shieldRing:Hide()
    self._shieldRing = shieldRing

    local thrust = CreateFrame("Frame", nil, field)
    thrust:SetSize(24, 24)
    thrust:SetPoint("CENTER", field, "BOTTOMLEFT", 0, 0)
    thrust:SetFrameLevel(fl + 4)
    thrust:EnableMouse(false)
    local thrustTex = thrust:CreateTexture(nil, "ARTWORK")
    thrustTex:SetAllPoints(thrust)
    thrustTex:SetTexture(ASSET_THRUST)
    thrustTex:SetVertexColor(HOLY_FIRE[1], HOLY_FIRE[2], HOLY_FIRE[3])
    thrust:Hide()

    self._shipFrame   = sf
    self._shipTex     = tex
    self._thrustFrame = thrust
    self._thrustTex   = thrustTex
    sf:Hide()
end

-- ── Objekt-Pools ─────────────────────────────────────────────
function R:_AttachPowerDropTooltip(frame)
    frame:EnableMouse(true)
    frame:SetScript("OnEnter",function()
        if not GameTooltip or not frame._puType then return end
        local key=frame._puType:lower(); local L=Loc()
        GameTooltip:SetOwner(frame,"ANCHOR_RIGHT"); GameTooltip:SetText(L["pu_"..key] or frame._puType)
        GameTooltip:AddLine(L["tip_"..key] or "",1,1,1,true); GameTooltip:Show()
    end)
    frame:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
end

--- Ein leerer Platz: Rahmen mit einem Bild, das ihn ausfüllt.
function R:_NewSlot(size, level, path, c)
    local field = self._fieldFrame
    local fr = CreateFrame("Frame", nil, field)
    fr:SetSize(size, size)
    fr:SetPoint("CENTER", field, "BOTTOMLEFT", 0, 0)
    fr:SetFrameLevel(field:GetFrameLevel() + level)
    fr:EnableMouse(false)
    local tex = fr:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(fr)
    if path then tex:SetTexture(path) end
    if c then tex:SetVertexColor(c[1], c[2], c[3]) end
    fr._tex = tex
    fr:Hide()
    return { frame = fr, tex = tex, active = false }
end

--- Füllt einen Pool bis zur Größe n auf. Felsen, Gegner und Power-ups bekommen ihr Bild erst beim Zeichnen.
function R:_FillPool(kind, pool, n)
    while #pool < n do
        local slot
        if kind == "bullet" then slot = self:_NewSlot(20, 4, ASSET_SHOT, HOLY_SHOT)
        elseif kind == "foeBullet" then slot = self:_NewSlot(20, 4, ASSET_SHOT, FEL_FIRE)
        elseif kind == "flame" then slot = self:_NewSlot(17, 2, ASSET_THRUST, FEL_FIRE)
        elseif kind == "power" then
            slot = self:_NewSlot(30, 4)
            self:_AttachPowerDropTooltip(slot.frame)
        else slot = self:_NewSlot(34, 3) end
        pool[#pool + 1] = slot
    end
end

function R:_CreatePools()
    local field = self._fieldFrame
    if not field then return end
    local fl = field:GetFrameLevel()
    self._meteorPool, self._bulletPool, self._hBulletPool = {}, {}, {}
    self._hunterPool, self._hunterThrustPool, self._puPool = {}, {}, {}
    self:_FillPool("meteor", self._meteorPool, POOL_METEORS)
    self:_FillPool("bullet", self._bulletPool, POOL_BULLETS)
    self:_FillPool("foeBullet", self._hBulletPool, POOL_H_BULLETS)
    self:_FillPool("foe", self._hunterPool, POOL_HUNTERS)
    self:_FillPool("flame", self._hunterThrustPool, POOL_HUNTERS)
    self:_FillPool("power", self._puPool, POOL_POWERUPS)

    -- Partikel
    self._particlePool = {}
    for i = 1, POOL_PARTICLES do
        local fr = CreateFrame("Frame", nil, field)
        fr:SetSize(4, 4)
        fr:SetPoint("CENTER", field, "BOTTOMLEFT", 0, 0)
        fr:SetFrameLevel(fl + 6)
        fr:EnableMouse(false)
        local tex = fr:CreateTexture(nil, "ARTWORK")
        tex:SetAllPoints(fr)
        tex:SetColorTexture(1, 1, 1, 1)
        fr._tex = tex
        fr:Hide()
        self._particlePool[i] = { frame=fr, tex=tex, active=false,
            x=0, y=0, vx=0, vy=0, lifetime=0, maxLifetime=1, r=1, g=1, b=1 }
    end
end

-- ── Flash ─────────────────────────────────────────────────────
function R:_CreateFlash()
    local field = self._fieldFrame
    if not field then return end
    local flash = CreateFrame("Frame", nil, field)
    flash:SetAllPoints(field)
    flash:SetFrameLevel(field:GetFrameLevel() + 50)
    flash:EnableMouse(false)
    local tex = flash:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints(flash)
    tex:SetColorTexture(1, 0, 0, 0)
    flash._tex = tex
    flash:Hide()
    self._flashFrame = flash
    self._flashTex   = tex
end

-- ── Pause-Overlay ─────────────────────────────────────────────
function R:_CreatePauseOverlay()
    local field = self._stage
    if not field then return end

    local ov = CreateFrame("Frame", nil, field, "BackdropTemplate")
    ov:SetSize(200, 60)
    ov:SetPoint("CENTER", field, "CENTER", 0, 0)
    ov:SetFrameLevel(field:GetFrameLevel() + 5)
    ov:SetBackdrop({ bgFile=WHITE, edgeFile=WHITE, edgeSize=2, insets={left=2,right=2,top=2,bottom=2} })
    ov:SetBackdropColor(0, 0, 0, 0.85)
    ov:SetBackdropBorderColor(0.4, 0.6, 1, 1)
    ov:EnableMouse(false)

    local fs = ov:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetPoint("CENTER", ov, "CENTER", 0, 0)
    fs:SetText(Loc().state_paused or "Pause")
    fs:SetTextColor(0.6, 0.8, 1, 1)

    ov:Hide()
    self._pauseOverlay = ov
    self._pauseFS      = fs
end

-- ── _CreateControls (AlienDefense-Blueprint) ──────────────────
function R:_CreateControls()
    if not self.frame then return end
    local UI       = ArcadiaNexus.UI
    local L        = ArcadiaNexus.GetLocaleTable("ARGUSORBDEFENSE") or {}
    local Settings = ArcadiaNexus.AOD_Settings

    local bar = UI.CreateGameControlsBar(self.frame, "equal4")
    local cf = bar.frame
    self._controlsFrame = cf

    local DD_W     = 120
    local BTN_W    = 132
    local BTN_H    = 32
    local CHK_SIZE = 20

    -- Difficulty-Dropdown (Segment 1)
    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(DD_W, BTN_H)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    local diffOptions = {
        { key = "easy",   label = L["diff_easy"]   or "Einfach" },
        { key = "normal", label = L["diff_normal"]  or "Normal"  },
        { key = "hard",   label = L["diff_hard"]    or "Schwer"  },
    }
    local dd = UI.CreateSimpleDropdown(
        ddAnchor, 0, 0, DD_W, "",
        diffOptions,
        function()
            return (Settings and Settings:Get("difficulty")) or "normal"
        end,
        function(key)
            self._lastDiff = key
            if Settings then Settings:Set("difficulty", key) end
        end
    )
    self._diffDropdown = dd

    -- Start (IDLE) / Beenden (Menü + Spiel)
    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"] or "Spiel Starten", BTN_W, BTN_H)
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
        local eng = ArcadiaNexus.AOD_Engine
        if not eng then return end
        if eng.state == "GAMEOVER" then
            eng:StopGame()
        elseif eng.state ~= "IDLE" then
            eng:SaveAndPause()
            R:EnterIdleState()
        end
    end)
    exitBtn:Hide()
    self._exitBtn      = exitBtn
    self._btnStartStop = exitBtn   -- Alias für bestehende Referenzen

    -- Pause-Button (Segment 3)
    local pauseBtn = UI.CreateArcadiaButton(cf, L["btn_pause"] or "Pause", BTN_W, BTN_H)
    pauseBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    pauseBtn:SetScript("OnClick", function()
        local eng = ArcadiaNexus.AOD_Engine
        if not eng then return end
        if     eng.state == "PLAYING" then eng:Pause()
        elseif eng.state == "PAUSED"  then eng:Resume()
        end
    end)
    pauseBtn:Hide()
    self._pauseBtn = pauseBtn
    self._btnPause = pauseBtn   -- Alias

    local holder,chk=UI.CreateBarCheckbox(cf,L.lbl_endless or "Endless",{w=112})
    holder:SetPoint("BOTTOM",cf,"BOTTOM",bar.segX[4]-56,bar.y.checkbox)
    chk:SetScript("OnClick",function()
        if Settings then Settings:Set("gameMode",chk:GetChecked() and "endless" or "levels") end
        R:RefreshConfig()
    end)
    self._endlessChk=chk; self._cbEndless=chk; self._cbEndlessLbl=chk._label
    self:RefreshConfig()
end

function R:RefreshConfig()
    local S=ArcadiaNexus.AOD_Settings; local E=ArcadiaNexus.AOD_Engine
    local locked=E and E.gameState and E.state~="IDLE"
    if self._diffDropdown then self._diffDropdown:SetEnabled(not locked); self._diffDropdown:RefreshDisplay() end
    if self._endlessChk then
        self._endlessChk:SetChecked(S:Get("gameMode")=="endless")
        self._endlessChk:SetEnabled(not locked); self._endlessChk:SetAlpha(locked and 0.45 or 1)
    end
    if self._cbEndlessLbl then self._cbEndlessLbl:SetAlpha(locked and 0.45 or 1) end
end

function R:_CreateSlotMenu()
    local UI = ArcadiaNexus.UI
    local L  = ArcadiaNexus.GetLocaleTable("ARGUSORBDEFENSE")
    local S  = ArcadiaNexus.AOD_Settings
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
            local score = (ArcadiaNexus.Format and ArcadiaNexus.Format.Score(save.score or 0))
                or tostring(save.score or 0)
            local mode=save.gameMode or save.mode or "levels"
            local stage=mode=="endless" and (save.version and tostring(save.wave) or "?") or tostring(save.level or 1)
            return string.format("%s %s · %s · %s",loc["mode_"..mode] or mode,stage,
                loc["diff_"..(save.difficulty or save.diff or "normal")] or "Normal",score)
        end,
        isPaused      = function() return true end,
        onNewGame     = function(slot)
            local eng = ArcadiaNexus.AOD_Engine
            if not eng then return end
            eng:StartGame({
                slot = slot, mode = "new",
                difficulty = S:Get("difficulty"),
                gameMode   = S:Get("gameMode"),
            })
        end,
        onContinue    = function(slot)
            local eng = ArcadiaNexus.AOD_Engine
            if eng then eng:StartGame({ slot = slot, mode = "continue" }) end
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
    if self._slotMenu then self._slotMenu:Show() end
end

-- ── KeyFrame ──────────────────────────────────────────────────
function R:_CreateKeyFrame()
    local field = self._fieldFrame
    if not field then return end

    local kf = CreateFrame("Frame", nil, field)
    kf:SetAllPoints(field)
    ArcadiaNexus.UI.SetKeyPropagation(kf, false)
    kf:EnableKeyboard(false)

    local keys={A="ROTATE_LEFT",LEFT="ROTATE_LEFT",D="ROTATE_RIGHT",RIGHT="ROTATE_RIGHT",W="THRUST",UP="THRUST",SPACE="FIRE",ESCAPE="PAUSE"}
    local function input(frame,key,pressed)
        local E=ArcadiaNexus.AOD_Engine
        R._keyHeld=R._keyHeld or {}; R._keyBlocked=R._keyBlocked or {}
        R._keyHeld[key]=pressed or nil
        if not pressed then R._keyBlocked[key]=nil end
        local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or E and E:DialogOpen()
        local handled=not focus and keys[key] and E and (E.state=="PLAYING" or keys[key]=="PAUSE" and E.state=="PAUSED")
        ArcadiaNexus.UI.SetKeyPropagation(frame, not handled)
        if focus and E then E:_NeutralizeInput() end
        if handled and not R._keyBlocked[key] then E:HandleKey(keys[key],pressed) end
    end
    kf:SetScript("OnKeyDown",function(frame,key) input(frame,key,true) end)
    kf:SetScript("OnKeyUp",function(frame,key) input(frame,key,false) end)
    self._keyFrame = kf
end

--- Ohne Tastatur kommt kein Loslassen an: gehaltene und gesperrte Tasten vergessen, sonst wirkt der nächste erste Druck nicht.
function R:_KeysOff()
    self._keyHeld, self._keyBlocked = {}, {}
    if self._keyFrame then self._keyFrame:EnableKeyboard(false) end
end

function R:NeutralizeInput()
    self._keyBlocked=self._keyBlocked or {}
    for key,down in pairs(self._keyHeld or {}) do if down then self._keyBlocked[key]=true end end
end

-- ── Pool-Hilfsfunktionen ─────────────────────────────────────
local function GetFreeSlot(pool)
    for _, slot in ipairs(pool) do
        if not slot.active then return slot end
    end
    return nil
end

local function HideAllPool(pool)
    for _, slot in ipairs(pool) do
        slot.active = false
        slot.frame:Hide()
    end
end

-- ── Partikel ─────────────────────────────────────────────────
function R:_SpawnParticles(x, y, count, r, g, b, speed, lifetime)
    for _ = 1, count do
        local slot = GetFreeSlot(self._particlePool)
        if not slot then break end
        local ang        = math.random() * math.pi * 2
        local spd        = speed * (0.5 + math.random() * 0.8)
        slot.active      = true
        slot.x           = x;   slot.y  = y
        slot.vx          = math.cos(ang) * spd
        slot.vy          = math.sin(ang) * spd
        slot.lifetime    = lifetime * (0.7 + math.random() * 0.6)
        slot.maxLifetime = slot.lifetime
        slot.tex:SetColorTexture(r, g, b, 1)
        slot.frame:SetPoint("CENTER", self._fieldFrame, "BOTTOMLEFT", x, y)
        slot.frame:SetAlpha(1)
        slot.frame:Show()
    end
end

function R:_StartParticleUpdate()
    if self._particleUpdateRunning then return end
    self._particleUpdateRunning = true
    local field = self._fieldFrame
    local pool  = self._particlePool
    if not field then return end
    self._particleLoop = self._particleLoop or ArcadiaNexus.GameLoop.Create(nil, field)
    self._particleLoop:Start(function(dt)
        for _, slot in ipairs(pool) do
            if slot.active then
                slot.x        = slot.x  + slot.vx * dt
                slot.y        = slot.y  + slot.vy * dt
                slot.lifetime = slot.lifetime - dt
                if slot.lifetime <= 0 then
                    slot.active = false
                    slot.frame:Hide()
                else
                    slot.frame:SetPoint("CENTER", field, "BOTTOMLEFT", slot.x, slot.y)
                    slot.frame:SetAlpha(math.max(0, slot.lifetime / slot.maxLifetime))
                end
            end
        end
    end, { maxDt = 0.25 })
end

-- ── UpdatePhysics ─────────────────────────────────────────────

function R:_GrowObjectPools(gs)
    self:_FillPool("meteor", self._meteorPool, #gs.meteors)
    self:_FillPool("bullet", self._bulletPool, #gs.bullets)
    self:_FillPool("foeBullet", self._hBulletPool, #gs.hunterBullets)
    self:_FillPool("foe", self._hunterPool, #gs.hunters)
    self:_FillPool("flame", self._hunterThrustPool, #gs.hunters)
    self:_FillPool("power", self._puPool, #gs.powerDrops)
end

function R:UpdatePhysics(gs)
    local field = self._fieldFrame
    if not field or not gs then return end

    self:_GrowObjectPools(gs)
    self:_DrawScene(gs)
    local chapter = gs.gameMode == "levels" and ArcadiaNexus.AOD_Logic:Chapter(gs.level) or 1
    if self._chapter ~= chapter then
        self._chapter = chapter
        self._spaceTex:SetTexture(ASSET_SKY .. chapter)
    end
    local ship = gs.ship
    if ship.alive then
        self._shipFrame:SetPoint("CENTER", field, "BOTTOMLEFT", ship.x, ship.y)
        self._shipTex:SetRotation(ship.angle)
        if ship.invTimer > 0 then
            self._shipFrame:SetAlpha(math.floor(ship.invTimer / 0.15) % 2 == 0 and 0.15 or 1.0)
        else
            self._shipFrame:SetAlpha(1.0)
        end
        self._shipFrame:Show()

        -- Schubflamme hinter der Düse, flackert
        if ship.thrusting then
            local tx = ship.x - math.cos(ship.angle - math.pi/2) * 24
            local ty = ship.y - math.sin(ship.angle - math.pi/2) * 24
            self._thrustFrame:SetPoint("CENTER", field, "BOTTOMLEFT", tx, ty)
            self._thrustTex:SetRotation(ship.angle)
            self._thrustTex:SetAlpha(0.75 + 0.25 * math.random())
            self._thrustFrame:Show()
        else
            self._thrustFrame:Hide()
        end

        local ring = self._shieldRing
        if ring then
            if gs.shieldTimer and gs.shieldTimer > 0 then
                local pulse = 0.4 + 0.25 * (0.5 + 0.5 * math.sin((gs.shieldTimer or 0) * 8))
                ring:SetAlpha(pulse)
                ring:Show()
            else
                ring:Hide()
            end
        end
    else
        self._shipFrame:Hide()
        self._thrustFrame:Hide()
        if self._shieldRing then self._shieldRing:Hide() end
    end

    -- Meteore (Größe nach Klasse, Bild nach Gestein)
    HideAllPool(self._meteorPool)
    for i, m in ipairs(gs.meteors) do
        local slot = self._meteorPool[i]
        if slot then
            local sz    = METEOR_SIZE[m.size] or 22
            slot.frame:SetSize(sz, sz)
            slot.frame:SetPoint("CENTER", field, "BOTTOMLEFT", m.x, m.y)
            slot.tex:SetTexture(ROCK_ASSETS[m.kind or "rock"][(m.texType or 1) % 2 + 1])
            slot.tex:SetRotation(m.rotAngle)
            local c = m.fuse and math.floor(m.fuse * 14) % 2 == 0 and FUSE_COLOR or PLAIN
            slot.tex:SetVertexColor(c[1], c[2], c[3])
            slot.active = true
            slot.frame:Show()
        end
    end

    -- Spieler-Projektile: Rotation = Abschusswinkel (nicht aktueller Schiffswinkel)
    HideAllPool(self._bulletPool)
    for i, b in ipairs(gs.bullets) do
        local slot = self._bulletPool[i]
        if slot then
            slot.frame:SetPoint("CENTER", field, "BOTTOMLEFT", b.x, b.y)
            if slot.tex.SetRotation then
                slot.tex:SetRotation(b.angle or 0)
            end
            slot.active = true
            slot.frame:Show()
        end
    end

    -- Hunter-Projektile: 0 = oben, Flugvektor ist Standard-atan2 (0 = rechts)
    HideAllPool(self._hBulletPool)
    for i, b in ipairs(gs.hunterBullets) do
        local slot = self._hBulletPool[i]
        if slot then
            slot.frame:SetPoint("CENTER", field, "BOTTOMLEFT", b.x, b.y)
            if slot.tex.SetRotation then
                local ang = b.angle or (math.atan2(b.vy, b.vx) + math.pi / 2)
                slot.tex:SetRotation(ang)
            end
            slot.active = true
            slot.frame:Show()
        end
    end

    -- Schiffe der Legion und ihre Schubflammen
    HideAllPool(self._hunterPool)
    HideAllPool(self._hunterThrustPool)
    for i, h in ipairs(gs.hunters) do
        local angle = (h.face or math.atan2(h.vy, h.vx)) + math.pi / 2
        local foe, slot = FOES[h.kind or "hunter"], self._hunterPool[i]
        slot.frame:SetSize(foe.size, foe.size)
        slot.frame:SetPoint("CENTER", field, "BOTTOMLEFT", h.x, h.y)
        slot.tex:SetTexture(foe.tex)
        slot.tex:SetRotation(angle)
        slot.active = true
        slot.frame:Show()
        if h.thrusting then
            local flame = self._hunterThrustPool[i]
            flame.frame:SetPoint("CENTER", field, "BOTTOMLEFT",
                h.x - math.cos(angle - math.pi/2) * foe.thrust, h.y - math.sin(angle - math.pi/2) * foe.thrust)
            flame.tex:SetRotation(angle)
            flame.active = true
            flame.frame:Show()
        end
    end

    HideAllPool(self._puPool)
    for i, p in ipairs(gs.powerDrops) do
        local slot = self._puPool[i]
        slot.frame._puType = p.puType
        slot.frame:SetPoint("CENTER", field, "BOTTOMLEFT", p.x, p.y)
        slot.tex:SetTexture(self.POWER_ICONS[p.puType])
        local size = 30 + math.sin(p.lifetime * 4) * 2
        slot.frame:SetSize(size, size)
        slot.active = true
        slot.frame:Show()
    end
end

function R:UpdatePowerUpBar(gs) self:UpdateHUD(gs) end

--- Einblendung zu Beginn: Auftrag und wie er geht. failed: Auftrag, der eben gescheitert ist.
function R:ShowWaveBanner(gs, failed)
    local banner = self._waveBanner
    local fs = self._waveBannerFS
    if not banner or not fs or not gs then return end
    local L = Loc()
    if gs.gameMode == "levels" then
        fs:SetText(string.format(L.overlay_level or "Level %d", gs.level or 1))
    else
        fs:SetText(string.format(L.overlay_wave or "Wave %d", gs.wave or 1))
    end
    local hunterFS = self._hunterBannerFS
    local kind = gs.gameMode == "levels" and (gs.mission and gs.mission.kind or "clear")
    local hint
    if failed then
        fs:SetText(L.fail_title)
        hint = L["fail_" .. failed]
    elseif kind == "boss" then hint = gs.boss and L["boss_" .. gs.boss.id .. "_hint"]
    elseif kind then hint = L["hint_" .. kind]
    elseif #gs.hunters > 0 then hint = L.overlay_hunters end
    if hunterFS then
        hunterFS:SetText(hint or "")
        if hint then hunterFS:Show() else hunterFS:Hide() end
    end
    banner:SetAlpha(1)
    banner:Show()
    local remain = (kind or failed) and 3.5 or hint and 1.7 or 1.35
    local sid = ArcadiaNexus.AOD_Engine and ArcadiaNexus.AOD_Engine._sessionId
    ArcadiaNexus.GameLoop.Animate(banner, function(dt, self_f)
        local E = ArcadiaNexus.AOD_Engine
        if ArcadiaNexus.GameSession and not ArcadiaNexus.GameSession:IsSession(E, sid) then
            self_f:Hide()
            return false
        end
        remain = remain - dt
        if remain <= 0 then
            self_f:Hide()
            return false
        elseif remain < 0.4 then
            self_f:SetAlpha(remain / 0.4)
        end
    end, { maxDt = 0.25 })
end

-- ── Event-Handler ─────────────────────────────────────────────
function R:OnGameStarted(gs)
    self.state = "PLAYING"

    ArcadiaNexus.UI.HideResultDialog(self._stage)
    self:HidePause()
    self:HideUpgradeChoice()
    if self._logoTex      then self._logoTex:Hide()      end
    if self._slotMenu     then self._slotMenu:Hide()     end

    if self._startBtn     then self._startBtn:Hide() end
    if self._exitBtn      then self._exitBtn:Show()  end
    if self._pauseBtn     then self._pauseBtn:Show() end
    self:RefreshConfig()

    if self._keyFrame  then self._keyFrame:EnableKeyboard(true) end
    if self._shipFrame then self._shipFrame:Show() end

    self._shipParallaxX = 0
    self._shipParallaxY = 0

    self:_ShowHUD(true)

    self:_StartParticleUpdate()
    self:UpdatePhysics(gs)
    self:UpdateHUD(gs)
    self:ShowWaveBanner(gs)

    self._lastDiff    = gs.difficulty
    self._endlessMode = gs.gameMode == "endless"
end

function R:OnLevelAdvanced(gs)
    ArcadiaNexus.UI.HideResultDialog(self._stage)
    self:HideUpgradeChoice()
    self:UpdateHUD(gs)
    self:ShowWaveBanner(gs)
end

function R:OnMeteorDestroyed(meteor, isBomb)
    if not meteor then return end
    local c = ROCK_COLORS[meteor.kind or "rock"]
    self:_SpawnParticles(meteor.x, meteor.y, isBomb and 4 or 7, c[1], c[2], c[3], 80, 0.6)
    self:_Burst(meteor.x, meteor.y, (METEOR_SIZE[meteor.size] or 22) * 1.3, c)
end

function R:OnHunterDestroyed(hunter, isBomb)
    if not hunter then return end
    self:_SpawnParticles(hunter.x, hunter.y, isBomb and 5 or 8, 0.65, 1, 0.3, 90, 0.7)
    self:_Burst(hunter.x, hunter.y, 56, { 0.75, 1, 0.35 })
end

function R:OnBombExplode(x, y, radius)
    self:_SpawnParticles(x, y, 20, 1, 0.9, 0.3, 150, 1.0)
    self:_Ring(x, y, radius or ArcadiaNexus.AOD_Logic.BOMB_RADIUS, 1, 0.85, 0.25)
end

--- Teufelsgestein, Mine oder abgeschossenes Bauteil
function R:OnBlast(x, y, radius)
    self:_SpawnParticles(x, y, 10, 0.5, 1, 0.3, 130, 0.5)
    self:_Burst(x, y, radius * 1.4, { 0.6, 1, 0.35 })
    self:_Ring(x, y, radius, 0.5, 1, 0.3)
end

--- Kleine Funken: Treffer, abgeblockter Schuss, eingesammelter Kristall, verlorenes Konvoischiff
local SPARKS = { foe_hit = { 5, 0.8, 1, 0.4 }, boss_hit = { 3, 1, 0.8, 0.4 }, blocked = { 3, 0.7, 0.9, 1 }, mine_destroyed = { 7, 0.5, 1, 0.3 },
    shard = { 10, 0.8, 0.65, 1 }, target_hurt = { 10, 1, 0.4, 0.4 }, convoy_lost = { 18, 1, 0.8, 0.4 }, boss_destroyed = { 40, 1, 0.8, 0.4 } }
local BURSTS = { mine_destroyed = 40, convoy_lost = 70, boss_destroyed = 200 }     -- Größe der Explosion dazu
function R:OnSpark(kind, x, y)
    local s = SPARKS[kind]
    if not (s and x and y) then return end
    self:_SpawnParticles(x, y, s[1], s[2], s[3], s[4], 100, 0.5)
    if BURSTS[kind] then self:_Burst(x, y, BURSTS[kind], { s[2], s[3], s[4] }) end
end

function R:OnMissionFailed(kind, gs)
    self:UpdateHUD(gs)
    if not gs.gameOver then self:ShowWaveBanner(gs, kind) end
end

function R:OnShoot(gs)
    local ship = gs and gs.ship
    if not ship or not ship.alive then return end
    local dirX = math.cos(ship.angle - math.pi / 2)
    local dirY = math.sin(ship.angle - math.pi / 2)
    local x = ship.x + dirX * 16
    local y = ship.y + dirY * 16
    local slot = GetFreeSlot(self._particlePool)
    if not slot then return end
    slot.active      = true
    slot.x           = x
    slot.y           = y
    slot.vx          = dirX * 90
    slot.vy          = dirY * 90
    slot.lifetime    = 0.12
    slot.maxLifetime = 0.12
    slot.tex:SetColorTexture(0.65, 0.92, 1, 1)
    slot.frame:SetPoint("CENTER", self._fieldFrame, "BOTTOMLEFT", x, y)
    slot.frame:SetAlpha(1)
    slot.frame:Show()
end

function R:OnShipDied(gs)
    local ship = gs and gs.ship
    if ship then self:_SpawnParticles(ship.x, ship.y, 12, 0.4, 0.7, 1, 100, 1.2) end
    if self._shipFrame   then self._shipFrame:Hide()   end
    if self._thrustFrame then self._thrustFrame:Hide() end
    if self._shieldRing  then self._shieldRing:Hide()  end
end

function R:OnShipRespawned(gs)
    if self._shipFrame then self._shipFrame:Show() end
end

function R:OnPowerUpCollected(puType, gs) self:UpdateHUD(gs) end
function R:OnPowerUpExpired(puType, gs)   self:UpdateHUD(gs) end

function R:FlashScreen(r, g, b, duration)
    local flash = self._flashFrame
    if not flash then return end
    flash._tex:SetColorTexture(r, g, b, 0.5)
    flash:SetAlpha(1)
    flash:Show()
    local t0 = GetTime()
    ArcadiaNexus.GameLoop.Animate(flash, function(_, self_f)
        local a = 1 - (GetTime() - t0) / (duration or 0.3)
        if a <= 0 then
            self_f:Hide()
            return false
        else
            self_f:SetAlpha(a)
        end
    end)
end

function R:ShowPause()
    if self._pauseOverlay then self._pauseOverlay:Show() end
    local L = Loc()
    if self._pauseFS then self._pauseFS:SetText(L.state_paused or "Pause") end
    if self._btnPause then self._btnPause:SetLabel(L.btn_resume or "Resume") end
end

function R:HidePause()
    if self._pauseOverlay then self._pauseOverlay:Hide() end
    local L = Loc()
    if self._btnPause then self._btnPause:SetLabel(L.btn_pause or "Pause") end
end

function R:_RetryFromResult()
    ArcadiaNexus.AOD_Engine:StartGame({
        slot       = ArcadiaNexus.AOD_Engine.activeSlot,
        mode       = "new",
        difficulty = self._lastDiff,
        gameMode   = self._endlessMode and "endless" or "levels",
    })
end

function R:ShowWaveClear(gs)
    local stageId=gs.stageId
    local field = self._stage
    if not field then return end
    local L  = ArcadiaNexus.GetLocaleTable("ARGUSORBDEFENSE") or {}
    local UI = ArcadiaNexus.UI
    local isLevel = gs.gameMode == "levels"
    local title = isLevel
        and ((L["popup_level"] or "Level:") .. " " .. gs.level .. " – " .. (L["state_wave_clear"] or "Level geschafft!"))
        or  ((L["popup_wave"] or "Welle:") .. " " .. (gs.wave or 0) .. " – " .. (L["state_wave_clear"] or "Welle geschafft!"))
    local buttons = {}
    if isLevel and (gs.level or 0) < 30 then
        buttons[#buttons + 1] = {
            label   = L["btn_continue"] or "Weiter",
            onClick = function()
                ArcadiaNexus.AOD_Engine:ContinueToNextLevel(stageId)
            end,
        }
    end
    buttons[#buttons + 1] = {
        label   = L["popup_play_again"] or "Nochmal",
        onClick = function() R:_RetryFromResult() end,
    }
    buttons[#buttons + 1] = {
        label   = L["btn_exit"] or L["popup_exit"] or "Beenden",
        onClick = function() ArcadiaNexus.AOD_Engine:SaveAndPause(); R:EnterIdleState() end,
    }
    UI.ShowArcadeResult(field, {
        title      = title,
        titleColor = { 0.4, 1, 0.5 },
        score      = gs.score,
        gameId     = "ARGUSORBDEFENSE",
        difficulty = gs.gameMode.."_"..gs.difficulty,
        result     = "STATS",
        xp = 0,
        isCurrent = function() return ArcadiaNexus.AOD_Engine.gameState==gs and gs.stageId==stageId and ArcadiaNexus.AOD_Engine.state=="WAVE_CLEAR" end,
        L          = L,
        buttons    = buttons,
    })
end

function R:ShowVictory(gs)
    local field = self._stage
    if not field then return end
    local L  = ArcadiaNexus.GetLocaleTable("ARGUSORBDEFENSE") or {}
    local UI = ArcadiaNexus.UI
    UI.ShowArcadeResult(field, {
        title      = L["state_victory"] or "Argus verteidigt!",
        titleColor = { 1, 0.84, 0 },
        score      = gs.score,
        gameId     = "ARGUSORBDEFENSE",
        difficulty = gs.gameMode.."_"..gs.difficulty,
        result     = "WIN",
        xp = ArcadiaNexus.AOD_Engine.resultData and ArcadiaNexus.AOD_Engine.resultData.awardedXP or 0,
        gold = ArcadiaNexus.AOD_Engine.resultData and ArcadiaNexus.AOD_Engine.resultData.awardedGold or 0,
        isCurrent = function() return ArcadiaNexus.AOD_Engine.gameState==gs end,
        L          = L,
        onRetry    = function() R:_RetryFromResult() end,
        onExit     = function() ArcadiaNexus.AOD_Engine:StopGame() end,
    })
end

function R:ShowGameOver(gs)
    local field = self._stage
    if not field then return end
    local L  = ArcadiaNexus.GetLocaleTable("ARGUSORBDEFENSE") or {}
    local UI = ArcadiaNexus.UI
    UI.ShowArcadeResult(field, {
        title      = gs.mission and gs.mission.failed and L.fail_title or L["state_gameover"] or "Schiff zerstört!",
        titleColor = { 1, 0.27, 0.27 },
        score      = gs.score,
        gameId     = "ARGUSORBDEFENSE",
        difficulty = gs.gameMode.."_"..gs.difficulty,
        result     = "LOSS",
        xp = ArcadiaNexus.AOD_Engine.resultData and ArcadiaNexus.AOD_Engine.resultData.awardedXP or 0,
        gold = ArcadiaNexus.AOD_Engine.resultData and ArcadiaNexus.AOD_Engine.resultData.awardedGold or 0,
        isCurrent = function() return ArcadiaNexus.AOD_Engine.gameState==gs end,
        L          = L,
        onRetry    = function() R:_RetryFromResult() end,
        onExit     = function() ArcadiaNexus.AOD_Engine:StopGame() end,
    })
end

function R:EnterIdleState()
    if not self.frame then return end
    self.state = "IDLE"
    self:RefreshConfig()

    HideAllPool(self._meteorPool)
    HideAllPool(self._bulletPool)
    HideAllPool(self._hBulletPool)
    HideAllPool(self._hunterPool)
    HideAllPool(self._hunterThrustPool)
    HideAllPool(self._puPool)
    HideAllPool(self._particlePool)
    self:_ClearScene()
    self:HideUpgradeChoice()
    self:_ShowHUD(false)

    if self._shipFrame    then self._shipFrame:Hide()    end
    if self._thrustFrame  then self._thrustFrame:Hide()  end
    self:HidePause()
    ArcadiaNexus.UI.HideResultDialog(self._stage)
    if self._shieldRing   then self._shieldRing:Hide()   end
    if self._waveBanner   then
        ArcadiaNexus.GameLoop.StopAnimation(self._waveBanner)
        self._waveBanner:Hide()
    end
    if self._flashFrame   then self._flashFrame:Hide()   end
    if self._logoTex      then self._logoTex:Show()      end
    if self._slotMenu     then self._slotMenu:Hide()     end

    self:_KeysOff()

    if self._particleLoop then self._particleLoop:Stop() end
    self._particleUpdateRunning = false

    if self._startBtn     then self._startBtn:Show() end
    if self._exitBtn      then self._exitBtn:Hide()  end
    if self._pauseBtn     then self._pauseBtn:Hide() end
    if self._diffDropdown then self._diffDropdown:SetEnabled(true); self._diffDropdown:Show() end
    if self._endlessChk   then self._endlessChk:Show() end
    if self._cbEndlessLbl then self._cbEndlessLbl:Show() end

    -- KEIN f:Show() hier — Framework steuert Container-Sichtbarkeit
end

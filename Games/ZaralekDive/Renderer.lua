local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ZaralekDive/Renderer.lua
-- Höhle aus Zonenbildern, Gefahren, Drache aus Einzelteilen. Liest nur; Regeln stehen in Logic.lua.
-- Die Höhlenwände hängen an einem Rahmen, der als Ganzes verschoben wird: je Bild wird nur neu gesetzt, was rechts
-- dazukommt. Die Wandstücke sind Trapeze (SetVertexOffset) und zeigen genau die Kanten, an denen der Drache anstößt.
-- Fels und Kantenstreifen haben weltfeste Texturkoordinaten, darum laufen sie über alle Stücke nahtlos durch.

local A = ArcadiaNexus
local UI = A.UI
local GAME_ID = "ZARALEKDIVE"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ZaralekDive\\assets\\"

local R = {}
A.ZD_Renderer = R

local CFG = {
    view_x = 10, view_y = 40, view_w = 580, view_h = 400,
    dragon_x = 130,                        -- Drache im Ausschnitt
    cam_near = 0.45, cam_ahead = 330,      -- Kamerahöhe: Mischung aus Linie am Drachen und weiter vorn
    rebase = 4000,                         -- alle 4000 px neuer Nullpunkt, damit die Koordinaten klein bleiben
    rock = 500,                            -- Tiefe der Wandstücke
    tile = 256,                            -- Fels und Streifen wiederholen sich alle 256 px
    strip = 64, lip = 16,                  -- Höhe der Kantenstreifen, Anteil auf der Luftseite der Trefferlinie
    bg_w = 800, bg_speed = 0.35, bg_fade = 1.2,      -- Hintergrund: Breite, Parallaxe, Überblendung in s
    blend = 40,                            -- so viele Meter geht eine Zone in die nächste über
    crystal = 34, bit = 8,                 -- Kristall, Steinchen und Funken
    border_w = 620, border_h = 514,        -- Rahmen um das ganze Fenster, Öffnung 584 × 478
    bar_y = 451, bar_w = 360, bar_h = 18, bar_frame_w = 384, bar_frame_h = 40,
    logo = 264, logo_y = 46, hint_y = -118,          -- Startbild
}
R.CFG = CFG

-- Je Zone vier Bilder: zd_z<Zone>_bg|rock|floor|ceil
-- Gefahren: Bilder (mehrere = Phasen), Farbe von Schein, Funken und Staub. Die Bilder füllen genau die Trefferfläche.
local HAZARD = {
    stalactite = { files = { "stalagmite" }, hang = { "stalactite_hang" }, tint = { 0.80, 0.78, 1 } },
    lava = { files = { "lava_1", "lava_2", "lava_3" }, tint = { 1, 0.70, 0.25 } },
    beam = {},
    flame = { files = { "flame_1", "flame_2", "flame_3" }, tint = { 0.90, 0.50, 1 } },
}
local FRAMES_PER_S = 9
-- Drache: fünf deckungsgleiche Bilder (256 px), Maße in Bildpixeln ab Bildmitte, y nach oben
local DRAGON = {
    size = 96, scale = 96 / 256,
    torso = -4,                            -- Rumpfmitte (128, 132): hier sitzt der Trefferkreis
    shoulder = { 8, 4 },                   -- Schulterpunkt (136, 124)
    rear = { 14, 7 }, rearTint = 0.61, rearLag = 0.25,      -- hinterer Flügel: Versatz, Abdunklung, Nachlauf
    glide = 3.11, swing = 0.79, beat = 15,                  -- Flügelwinkel: Mitte, Ausschlag, Tempo des Schlags
}
-- Flügelbilder mit dem Winkel, in dem die Spitze gemalt ist
local WINGS = { up = 2.32, mid = 2.91, down = 3.91, fold = 3.11 }
local GOLD = { 1, 0.82, 0 }
local UR, LR = 3, 4                        -- rechte Ecken für SetVertexOffset

local function Loc() return A.GetLocaleTable(GAME_ID) end
local function E() return A.ZD_Engine end
local function Lg() return A.ZD_Logic end

local function Tex(parent, layer, sub, c, a)
    local t = parent:CreateTexture(nil, layer, nil, sub or 0)
    t:SetTexture(WHITE)
    if c then t:SetVertexColor(c[1], c[2], c[3], a or 1) end
    return t
end

--- Scrollende Bilder nicht auf ganze Pixel runden, sonst zittern sie und zwischen den Wandstücken entstehen Spalte.
local function Smooth(t)
    t:SetSnapToPixelGrid(false)
    t:SetTexelSnappingBias(0)
    return t
end

--- Festes Bild aus dem Asset-Ordner.
local function Art(parent, layer, sub, file, wrap)
    local t = parent:CreateTexture(nil, layer, nil, sub or 0)
    t:SetTexture(ASSET .. "zd_" .. file, wrap or "CLAMP", wrap or "CLAMP", "TRILINEAR")
    return t
end

local function Text(parent, size, gold)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetFont("Fonts\\FRIZQT__.TTF", size, "OUTLINE")
    if gold then fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
    return fs
end

local PARTS = { top = "rock", bot = "rock", topE = "ceil", botE = "floor" }

--- Zonenbild laden. Nur Fels wiederholt sich auch senkrecht.
local function ZoneArt(t, zone, part)
    t:SetTexture(ASSET .. "zd_z" .. zone .. "_" .. part, "REPEAT", part == "rock" and "REPEAT" or "CLAMP", "TRILINEAR")
end

-- ── Aufbau ───────────────────────────────────────────────────
function R:Init()
    if self.frame then return end
    local panel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not panel then return end
    local viewport = UI.CreateGameViewport(panel, { outerName = "ArcadiaNexus_ZD_Container", designW = 600, designH = 498 })
    self.frame, self.canvas = viewport.outer, viewport.canvas
    self.frame:Hide()
    A._zdContainer = self.frame
    self.frame:SetScript("OnHide", function()
        A.GameSession:HandleRendererHide(GAME_ID, E(), function(Eng)
            if Eng.state ~= "IDLE" then Eng:StopGame() end
        end)
        R:EnterIdle()
    end)
    self.stone = Art(self.canvas, "BACKGROUND", 0, "panel", "REPEAT")
    self.stone:SetAllPoints()
    self.stone:SetTexCoord(0, 600 / CFG.tile, 0, 498 / CFG.tile)

    self:_BuildView()
    -- Rahmen über allem im Fenster; der Ergebnisdialog liegt in einer höheren Ebene
    local border = CreateFrame("Frame", nil, self.canvas)
    border:SetSize(CFG.border_w, CFG.border_h)
    border:SetPoint("CENTER", self.canvas, "CENTER", 0, 0)
    border:SetFrameLevel(self.view:GetFrameLevel() + 12)
    Art(border, "ARTWORK", 0, "border"):SetAllPoints()
    self.border = border
    self:_BuildHud()

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    self.mainBtn = UI.CreateArcadiaButton(bar.frame, Loc().btn_start, 160, 32)
    self.mainBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    self.mainBtn:SetScript("OnClick", function()
        if E().state == "IDLE" then E():StartGame() else E():StopGame(); R:EnterIdle() end
    end)
    self:_BuildKeys()
    self:EnterIdle()
end

function R:_BuildView()
    local v = CreateFrame("Button", nil, self.canvas)
    v:SetPoint("TOPLEFT", self.canvas, "TOPLEFT", CFG.view_x, -CFG.view_y)
    v:SetSize(CFG.view_w, CFG.view_h)
    v:SetClipsChildren(true)
    v:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then R:Hold("mouse") end end)
    v:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then R:Hold(nil) end end)
    self.view = v
    self.bgs = {}                                          -- unten die alte Zone, oben die neue (überblendet)
    for i = 1, 2 do
        self.bgs[i] = Smooth(Tex(v, "BACKGROUND", i - 1))
        self.bgs[i]:SetAllPoints()
    end
    self:_Preload(v)

    -- Höhlenwände: je Stück die Zone (Ebenen 0/2) und für den Übergang die nächste darüber (1/3)
    local w = CreateFrame("Frame", nil, v)
    w:SetSize(1, 1)
    w:SetFrameLevel(v:GetFrameLevel() + 2)
    self.world = w
    self.cols = {}
    for i = 1, math.ceil(CFG.view_w / Lg().COL) + 3 do
        local function Set(up)
            local set = {}
            for part, file in pairs(PARTS) do
                local rock = file == "rock"
                set[part] = Smooth(Tex(w, "ARTWORK", (rock and 0 or 2) + up))
                set[part]:SetSize(Lg().COL, rock and CFG.rock or CFG.strip)
            end
            return set
        end
        self.cols[i] = Set(0)
        self.cols[i].new = Set(1)
    end
    self.crystals = {}
    for i = 1, 6 do
        local t = Smooth(Tex(w, "OVERLAY", 0))
        t:SetTexture(ASSET .. "zd_crystal", "CLAMP", "CLAMP", "TRILINEAR")
        t:SetSize(CFG.crystal, CFG.crystal)
        self.crystals[i] = t
    end

    self.hazards = {}
    for i = 1, 4 do
        local function Pic(layer, sub, file, light)
            local t = Smooth(Tex(w, layer, sub))
            if file then t:SetTexture(ASSET .. "zd_" .. file, "CLAMP", "CLAMP", "TRILINEAR") end
            if light then t:SetBlendMode("ADD") end
            return t
        end
        local s = { body = Pic("ARTWORK", -1), glow = Pic("ARTWORK", 4, "fx_glow", true), beam = Pic("ARTWORK", 5, "beam"),
            dust = {}, ember = {} }
        for n = 1, 4 do
            s.dust[n], s.ember[n] = Pic("OVERLAY", 0, "fx_dust"), Pic("OVERLAY", 0, "fx_ember", true)
            s.dust[n]:SetSize(CFG.bit, CFG.bit)
            s.ember[n]:SetSize(CFG.bit, CFG.bit)
        end
        self.hazards[i] = s
    end

    -- Drache: hinterer Flügel, Körper, vorderer Flügel
    local d = CreateFrame("Frame", nil, v)
    d:SetAllPoints()
    d:SetFrameLevel(v:GetFrameLevel() + 4)
    self.sky = d
    local function Part(file, sub, tint)
        local t = d:CreateTexture(nil, "ARTWORK", nil, sub)
        t:SetTexture(ASSET .. "zd_dragon_" .. file, "CLAMP", "CLAMP", "TRILINEAR")
        t:SetSize(DRAGON.size, DRAGON.size)
        t:SetVertexColor(tint, tint, tint, 1)
        return t
    end
    self.body = Part("body", 1, 1)
    self.wings = { {}, {} }                                -- vorn, hinten
    for name in pairs(WINGS) do
        self.wings[1][name] = Part("wing_" .. name, 2, 1)
        self.wings[2][name] = Part("wing_" .. name, 0, DRAGON.rearTint)
    end
    self.streaks = {}
    for i = 1, 10 do
        local s = Tex(d, "BACKGROUND", 0, { 1, 1, 1 })
        s:SetSize(40 + i * 23 % 50, 1)
        self.streaks[i] = s
    end
    self.pop = Text(d, 16, true)
    self.toast = Text(d, 22, true)
    self.toast:SetPoint("TOP", v, "TOP", 0, -50)

    -- Einblendungen: Startbild, Hinweis, Ergebnis
    local o = CreateFrame("Frame", nil, v)
    o:SetAllPoints()
    o:SetFrameLevel(v:GetFrameLevel() + 8)
    Tex(o, "BACKGROUND", 0, { 0, 0, 0 }, 0.55):SetAllPoints()
    o.title = Text(o, 30, true)
    o.title:SetPoint("CENTER", o, "CENTER", 0, 125)
    o.logo = Art(o, "ARTWORK", 0, "logo")
    o.logo:SetSize(CFG.logo, CFG.logo)
    o.logo:SetPoint("CENTER", o, "CENTER", 0, CFG.logo_y)
    o.text = Text(o, 14)
    o.text:SetWidth(520)
    o.sub = Text(o, 13)
    o.sub:SetPoint("CENTER", o, "CENTER", 0, -70)
    o.sub:SetWidth(520)
    self.overlay = o
end

--- Alle Zonen- und Gefahrenbilder einmal laden und festhalten, damit im Flug nichts nachgeladen wird.
function R:_Preload(parent)
    self.preload = {}
    local function Hold()
        local t = parent:CreateTexture(nil, "BACKGROUND")
        t:Hide()
        self.preload[#self.preload + 1] = t
        return t
    end
    for zone = 1, Lg().ZONES do
        for _, part in ipairs({ "bg", "rock", "floor", "ceil" }) do ZoneArt(Hold(), zone, part) end
    end
    for _, def in pairs(HAZARD) do
        for _, files in pairs({ def.files or {}, def.hang or {} }) do
            for _, file in ipairs(files) do Hold():SetTexture(ASSET .. "zd_" .. file, "CLAMP", "CLAMP", "TRILINEAR") end
        end
    end
end

function R:_BuildHud()
    local f, loc = self.canvas, Loc()
    self.hudScore = Text(f, 18, true)
    self.hudScore:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
    self.hudMeters = Text(f, 16)
    self.hudMeters:SetPoint("TOP", f, "TOP", 0, -13)
    self.hudBest = Text(f, 13)
    self.hudBest:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -15)

    local b = CreateFrame("Frame", nil, f)
    b:SetSize(CFG.bar_w, CFG.bar_h)
    b:SetPoint("TOP", f, "TOP", 0, -CFG.bar_y)
    Tex(b, "BACKGROUND", 0, { 0.14, 0.14, 0.17 }):SetAllPoints()
    b.fill = Art(b, "ARTWORK", 0, "bar_fill")
    b.fill:SetPoint("LEFT")
    b.fill:SetHeight(CFG.bar_h)
    for i = 2, #Lg().MULT_AT do
        local tick = Tex(b, "ARTWORK", 1, { 1, 1, 1 }, 0.8)
        tick:SetSize(2, CFG.bar_h)
        tick:SetPoint("CENTER", b, "LEFT", Lg().MULT_AT[i] * CFG.bar_w, 0)
    end
    b.case = Art(b, "ARTWORK", 2, "bar_frame")
    b.case:SetSize(CFG.bar_frame_w, CFG.bar_frame_h)
    b.case:SetPoint("CENTER", b, "CENTER", 0, 0)
    local label = Text(b, 13)
    label:SetPoint("RIGHT", b, "LEFT", -18, 0)
    label:SetText(loc.boost)
    b.mult = Text(b, 20, true)
    b.mult:SetPoint("LEFT", b, "RIGHT", 18, 0)
    self.bar = b
end

-- ── Eingabe: Leertaste, Pfeil hoch, linke Maustaste oder Gamepad halten ──
local KEYS = { SPACE = true, UP = true }

--- by = "key" | "mouse" | "pad", nil = loslassen
function R:Hold(by)
    self.holdBy = by
    if by then E():Press() else E():Release() end
end

--- Gamepad (RegisterGame{ input }): dieselbe Wirkung wie die Leertaste.
function R:PadInput(_, down)
    if down then self:Hold("pad") elseif self.holdBy == "pad" then self:Hold(nil) end
end

--- Leertaste im Ergebnisdialog: nur, wenn kein anderer Dialog darüber liegt.
local function OverlayBlocks()
    if not UI.IsInputOverlayOpen() then return false end
    return E().state ~= "RESULT" or UI.TopInputOverlay() ~= UI.ShownResultOverlay()
end

function R:_BuildKeys()
    local f = self.frame
    f:EnableKeyboard(true)
    UI.SetKeyPropagation(f, true)   -- gleich beim Kampfwächter anmelden (N-041)
    f:SetScript("OnKeyDown", function(frame, key)
        local Eng = E()
        local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        local mine = KEYS[key] and Eng.state ~= "IDLE" and Eng._sessionId and A.GameSession:IsSession(Eng, Eng._sessionId)
            and not focus and not OverlayBlocks()
        UI.SetKeyPropagation(frame, not mine)
        if mine then R:Hold("key") end
    end)
    f:SetScript("OnKeyUp", function(_, key)
        if KEYS[key] and R.holdBy == "key" then R:Hold(nil) end
    end)
end

-- ── Ansichten ────────────────────────────────────────────────
--- title = nil: Startbild mit Logo statt Überschrift; der Drache ist dann nur im Logo zu sehen.
function R:_Overlay(title, text, sub)
    local o = self.overlay
    o.title:SetText(title or "")
    o.logo:SetShown(title == nil)
    self.sky:SetShown(title ~= nil)
    o.text:SetPoint("CENTER", o, "CENTER", 0, title and 75 or CFG.hint_y)
    o.text:SetText(text)
    o.sub:SetText(sub or "")
    o:Show()
end

local function BestText() return string.format(Loc().hud_best, E():GetBest()) end

--- Startbild: eine stehende Höhle als Hintergrund.
function R:EnterIdle()
    if not self.frame then return end
    self.holdBy = nil
    UI.HideArcadeResult(self.view)
    self:_Reset()
    self:Tick(Lg().NewRun(7, (E().startZone - 1) * Lg().ZONE_M), 1, 0)
    self:_Overlay(nil, Loc().idle_hint)
    self.mainBtn:SetLabel(Loc().btn_start)
end

function R:_Reset()
    self.origin, self.anim, self.popLeft, self.toastLeft = nil, 0, 0, 0
    self.bgZone, self.bgFade = nil, 1
    self.beatPhase, self.beatAmp = math.pi / 2, 1          -- Startbild: Flügel erhoben
    self.pop:SetText("")
    self.toast:SetText("")
    self.hudBest:SetText(BestText())
    self.still = not A.ZD_Settings:Get("backgroundMotion")
end

function R:OnRunStarted()
    UI.HideArcadeResult(self.view)
    self:_Reset()
    self:_Overlay(Loc().title, Loc().ready_hint, Loc().ready_boost)
    self.mainBtn:SetLabel(Loc().btn_exit)
end

function R:OnFlying() self.overlay:Hide() end

--- Rückfrage im Flug: Der Drache steht, bis nach „Abbrechen“ wieder gedrückt wird.
function R:OnWaiting()
    self.holdBy = nil
    self:_Overlay(Loc().title, Loc().ready_hint)
end

function R:OnEvent(e)
    local loc = Loc()
    if e.kind == "crystal" then self:_Pop(string.format(loc.crystal, e.value))
    elseif e.kind == "mult" then self:_Pop(string.format(loc.mult, e.value))
    elseif e.kind == "zone" then
        self.toast:SetText(loc["zone_" .. e.value])
        self.toastLeft = 1.8
    end
end

function R:_Pop(text)
    self.pop:SetText(text)
    self.popLeft = 0.8
end

--- data = gebuchtes Ergebnis (Engine:_Book), nil bei einem Testflug des Dev-Addons.
function R:OnFinished(run, data)
    local loc = Loc()
    local lines = {
        string.format(loc.result_meters, math.floor(Lg().Meters(run))),
        string.format(loc.result_crystals, run.crystals),
        string.format(loc.result_dive, math.floor(run.bestDive)),
    }
    if not data then lines[#lines + 1] = loc.result_dev
    elseif not data.processed then lines[#lines + 1] = loc.result_pending
    elseif data.stats.meters < Lg().MIN_REWARD_M then lines[#lines + 1] = loc.result_short end
    lines[#lines + 1] = loc.result_again
    self.hudBest:SetText(BestText())
    self.toast:SetText("")                                 -- Zonenname läge sonst hinter dem Dialog
    local session = E()._sessionId
    UI.ShowArcadeResult(self.view, {
        gameId = GAME_ID, difficulty = "normal", result = "LOSS", L = loc,
        title = loc["crash_" .. run.cause], score = math.floor(run.score), hideHighscore = not data,
        xp = data and data.awardedXP or 0, gold = data and data.awardedGold or 0,
        newHighscore = data and data.newHighscore, lines = lines,
        isCurrent = function() return E().state == "RESULT" and E()._sessionId == session end,
        onRetry = function()
            R:Hold(nil)
            E():StartGame()
        end,
        onExit = function()
            E():StopGame()
            R:EnterIdle()
        end,
    })
end

-- ── Zeichnen ─────────────────────────────────────────────────
--- Zone an der Stelle x; kurz hinter einer Grenze dazu die vorige Zone und wie weit die neue schon da ist (0…1).
local function ZoneMix(run, x)
    local L = Lg()
    local m = (x - run.x0 + run.cave.off) / L.PX_PER_M
    local zone = L.ZoneAt(m)
    local from = math.floor(math.max(0, m) / L.ZONE_M) * L.ZONE_M
    local k = (m - from) / CFG.blend
    if from <= run.cave.off / L.PX_PER_M or k >= 1 then return zone, nil, 1 end          -- der Flug beginnt ohne Übergang
    return zone, (zone - 2) % L.ZONES + 1, k
end

--- Bilder einer Zone auf einen Satz Wandteile legen.
local function Skin(set, zone)
    if set.zone == zone then return end
    set.zone = zone
    for part, file in pairs(PARTS) do ZoneArt(set[part], zone, file) end
end

--- Fels: Ausschnitt nach Weltkoordinaten. y0 = Oberkante links, upper/lower = Versatz der rechten Ecken.
local function RockCoords(t, u0, u1, y0, upper, lower)
    local v = y0 % CFG.tile / CFG.tile
    local h = CFG.rock / CFG.tile
    t:SetTexCoord(u0, v, u0, v + h, u1, v + upper / CFG.tile, u1, v + h + lower / CFG.tile)
end

--- Vier Wandteile auf die Stützstellen a (links) und b (rechts) legen.
local function Place(set, world, x, y, a, b, i)
    local dt, db = a.top - b.top, a.bot - b.bot                            -- Anstieg nach rechts (y nach oben)
    local u0 = i * Lg().COL % CFG.tile / CFG.tile
    local u1 = u0 + Lg().COL / CFG.tile
    set.top:SetPoint("BOTTOMLEFT", world, "TOPLEFT", x, y - a.top)
    set.top:SetVertexOffset(LR, 0, dt)
    set.bot:SetPoint("TOPLEFT", world, "TOPLEFT", x, y - a.bot)
    set.bot:SetVertexOffset(UR, 0, db)
    RockCoords(set.top, u0, u1, a.top - CFG.rock, 0, -dt)
    RockCoords(set.bot, u0, u1, a.bot, -db, 0)
    set.topE:SetPoint("BOTTOMLEFT", world, "TOPLEFT", x, y - a.top - CFG.lip)
    set.topE:SetVertexOffset(UR, 0, dt)
    set.topE:SetVertexOffset(LR, 0, dt)
    set.botE:SetPoint("TOPLEFT", world, "TOPLEFT", x, y - a.bot + CFG.lip)
    set.botE:SetVertexOffset(UR, 0, db)
    set.botE:SetVertexOffset(LR, 0, db)
    set.topE:SetTexCoord(u0, 0, u0, 1, u1, 0, u1, 1)
    set.botE:SetTexCoord(u0, 0, u0, 1, u1, 0, u1, 1)
end

--- Ein Wandstück zwischen Stützstelle i und i + 1. Hinter einer Zonengrenze liegt die neue Zone erst durchscheinend
--- über der alten; beide zeigen dieselbe Kante.
function R:_SetColumn(run, c, i)
    local L, o = Lg(), self.origin
    local a, b, x = L.Column(run, i), L.Column(run, i + 1), i * L.COL - o.x
    local zone, old, k = ZoneMix(run, i * L.COL)
    Skin(c, old or zone)
    Place(c, self.world, x, o.y, a, b, i)
    c.topE:SetAlpha(old and 1 - k or 1)
    c.botE:SetAlpha(old and 1 - k or 1)
    if old then
        Skin(c.new, zone)
        Place(c.new, self.world, x, o.y, a, b, i)
    end
    for part in pairs(PARTS) do
        c.new[part]:SetShown(old ~= nil)
        c.new[part]:SetAlpha(k)
    end
    c.index = i
end

--- Hintergrund der Zone; beim Zonenwechsel wird weich überblendet.
function R:_DrawBackground(z, camX, dt)
    if self.bgZone ~= z then
        local old = self.bgZone
        self.bgZone, self.bgFade = z, old and 0 or 1
        self.bgs[1].zone = old or z
        self.bgs[2].zone = z
        for _, t in ipairs(self.bgs) do ZoneArt(t, t.zone, "bg") end
    end
    self.bgFade = math.min(1, self.bgFade + dt / CFG.bg_fade)
    self.bgs[2]:SetAlpha(self.bgFade)
    local shift = self.still and 0 or camX * CFG.bg_speed
    local u = shift % CFG.bg_w / CFG.bg_w
    for _, t in ipairs(self.bgs) do t:SetTexCoord(u, u + CFG.view_w / CFG.bg_w, 0, 1) end
end

function R:_DrawCave(run, camX, camY)
    local L = Lg()
    local base = math.floor(math.max(0, camX) / CFG.rebase) * CFG.rebase
    if not self.origin or self.origin.x ~= base then
        self.origin = { x = base, y = camY }
        for _, c in ipairs(self.cols) do c.index = nil end
        self.crystalKey = nil
    end
    local o = self.origin
    self.world:SetPoint("TOPLEFT", self.view, "TOPLEFT", o.x - camX, camY - o.y)
    local first = math.floor(camX / L.COL)
    for n = 0, #self.cols - 1 do
        local i = first + n
        local c = self.cols[i % #self.cols + 1]
        if c.index ~= i then self:_SetColumn(run, c, i) end
    end
    -- Kristalle: die nächsten im Bild, der letzte eingesammelte verschwindet sofort
    local list = run.cave.crystals
    local from = math.max(1, run.nextCrystal - 1)
    for n, slot in ipairs(self.crystals) do
        local c = list[from + n - 1]
        local show = c and not c.taken
        slot:SetShown(show and true or false)
        if show then slot:SetPoint("CENTER", self.world, "TOPLEFT", c.x - o.x, o.y - c.y) end
    end
end

--- Dreieckige Gefahr: Fuß bei y `base`, Spitze bei y `tip` (Spielfeld, nach unten wachsend), w = halbe Breite am Fuß.
--- Die Bilder stehen mit der Spitze nach oben; nur der hängende Stalaktit (hangs) ist schon umgekehrt gemalt.
local function Triangle(t, world, x, w, base, tip, hangs)
    local down = tip > base
    t:ClearAllPoints()
    t:SetPoint(down and "TOPLEFT" or "BOTTOMLEFT", world, "TOPLEFT", x - w, -base)
    t:SetSize(w * 2, math.max(0.01, math.abs(base - tip)))
    local flip = down and not hangs
    t:SetTexCoord(0, 1, flip and 1 or 0, flip and 0 or 1)
end

function R:_DrawHazards(run)
    local L, o, list, w = Lg(), self.origin, run.cave.hazards, self.world
    for n, s in ipairs(self.hazards) do
        local h = list[run.firstHazard + n - 1]
        local phase, k = "idle", 0
        if h then phase, k = L.HazardPhase(run, h) end
        local tri = h ~= nil and h.tip ~= nil
        local moving = phase == "warn" or phase == "move"
        local stone = tri and h.kind == "stalactite"
        s.body:SetShown(tri and (stone or phase ~= "idle"))
        s.glow:SetShown(tri and moving and not stone)
        s.beam:SetShown(h ~= nil and h.y0 ~= nil)
        for q = 1, #s.dust do
            s.dust[q]:SetShown(stone and moving)
            s.ember[q]:SetShown(tri and moving and not stone)
        end
        if tri then
            local def, x = HAZARD[h.kind], h.x - o.x
            local files = stone and phase ~= "set" and def.hang or def.files
            local file = files[math.floor(self.anim * FRAMES_PER_S + h.at) % #files + 1]
            if s.file ~= file then
                s.file = file
                s.body:SetTexture(ASSET .. "zd_" .. file, "CLAMP", "CLAMP", "TRILINEAR")
            end
            local c, col = def.tint, L.Column(run, h.at)
            if stone then
                if phase == "set" then
                    Triangle(s.body, w, x, h.w, h.base - o.y, h.tip - o.y)          -- steckt als Zapfen im Boden
                else
                    local shake = phase == "warn" and math.sin(self.anim * 60) * 2 or 0
                    local y = col.top - 8 + (phase == "move" and k * k * (h.base - 60 - col.top) or 0)
                    Triangle(s.body, w, x + shake, 20, y - o.y, y + 62 - o.y, true)
                end
                for q, d in ipairs(s.dust) do
                    local fall = (self.anim * 1.6 + q * 0.27) % 1
                    d:SetPoint("CENTER", w, "TOPLEFT", x + q * 9 - 22, o.y - col.top - fall * 90)
                    d:SetVertexColor(c[1], c[2], c[3], 0.9 - fall * 0.9)
                end
            else
                local part = phase == "set" and 1 or phase == "move" and 0.18 + 0.82 * k
                    or 0.18 + math.sin(self.anim * 22) * 0.05
                Triangle(s.body, w, x, h.w, h.base - o.y, h.base + (h.tip - h.base) * part - o.y)
                local foot = h.up and col.top or col.bot
                s.glow:SetPoint("CENTER", w, "TOPLEFT", x, o.y - foot)
                s.glow:SetSize(h.w * 2 + 14, 18)
                s.glow:SetVertexColor(c[1], c[2], c[3], 0.6 + math.sin(self.anim * 18) * 0.35)
                for q, d in ipairs(s.ember) do
                    local rise = (self.anim * 1.4 + q * 0.27) % 1
                    d:SetPoint("CENTER", w, "TOPLEFT", x + q * 12 - 30, o.y - foot - (h.up and 1 or -1) * (10 + rise * 60))
                    d:SetVertexColor(c[1], c[2], c[3], 1 - rise)
                end
            end
        elseif h then
            local high = (h.y1 - h.y0) * 64 / 40                                   -- der Balken füllt 40 von 64 Bildzeilen
            s.beam:SetPoint("CENTER", w, "TOPLEFT", h.x - o.x, o.y - (h.y0 + h.y1) / 2)
            s.beam:SetSize(h.w * 2, high)
        end
    end
end

--- Flügelschlag: `flapping` schlägt, sonst gleiten die Flügel in die angelegte Haltung.
function R:_Flap(flapping, dt)
    if flapping and self.beatAmp < 0.1 then self.beatPhase = 0 end                -- neuer Schlag beginnt mit dem Ausholen
    self.beatPhase = self.beatPhase + dt * DRAGON.beat
    local step = dt * 8
    self.beatAmp = flapping and math.min(1, self.beatAmp + step) or math.max(0, self.beatAmp - step)
end

--- Bild und Winkel eines Flügels. Das passende Bild wird um die Schulter nachgedreht, so wirken vier Bilder flüssig.
function R:_WingPose(flapping, lag)
    local a = DRAGON.glide - math.sin(self.beatPhase - lag) * DRAGON.swing * self.beatAmp
    local name = a < 2.6 and "up" or a > 3.4 and "down" or "mid"
    if not flapping and self.beatAmp < 0.4 then name = "fold" end
    return name, a - WINGS[name]
end

function R:_DrawDragon(run, y, flapping)
    local pitch = math.atan2(-run.vy, run.speed) * 0.9
    local cos, sin, s = math.cos(pitch), math.sin(pitch), DRAGON.scale
    local function Put(t, x, py, rot)                      -- x, py: Bildmitte in Bildpixeln ab Rumpfmitte
        t:SetPoint("CENTER", self.view, "TOPLEFT", CFG.dragon_x + (x * cos - py * sin) * s, -y + (x * sin + py * cos) * s)
        t:SetRotation(pitch + rot)
    end
    Put(self.body, 0, -DRAGON.torso, 0)
    local sx, sy = DRAGON.shoulder[1], DRAGON.shoulder[2]
    for n, set in ipairs(self.wings) do
        local back = n == 2
        local name, rot = self:_WingPose(flapping, back and DRAGON.rearLag or 0)
        local c, q = math.cos(rot), math.sin(rot)
        for key, t in pairs(set) do t:SetShown(key == name) end
        Put(set[name], sx - sx * c + sy * q + (back and DRAGON.rear[1] or 0),
            -DRAGON.torso + sy - sx * q - sy * c + (back and DRAGON.rear[2] or 0), rot)
    end
end

function R:Tick(run, alpha, dt)
    if not self.view or not run then return end
    local L, loc = Lg(), Loc()
    local x, y = run.px + (run.x - run.px) * alpha, run.py + (run.y - run.py) * alpha
    local camX = x - CFG.dragon_x
    local line = CFG.cam_near * L.At(run, "line", x) + (1 - CFG.cam_near) * L.At(run, "line", x + CFG.cam_ahead)
    local camY = line - CFG.view_h / 2
    local share = run.boost / L.F.boost
    self.anim = (self.anim or 0) + dt

    self:_DrawBackground((ZoneMix(run, x)), camX, dt)
    self:_DrawCave(run, camX, camY)
    self:_DrawHazards(run)
    -- Steigen: kräftige Schläge; Sinken: Flügel angelegt
    local flapping = E().held or E().state ~= "FLYING"
    self:_Flap(flapping, dt)
    self:_DrawDragon(run, y - camY, flapping)
    for i, s in ipairs(self.streaks) do
        s:SetPoint("LEFT", self.view, "TOPLEFT", (i * 151 - x * 1.5) % 700 - 100, -(i * 83 % 380 + 10))
        s:SetAlpha(self.still and 0 or math.max(0, share - 0.2) * 0.45)
    end

    self.popLeft, self.toastLeft = math.max(0, self.popLeft - dt), math.max(0, self.toastLeft - dt)
    self.pop:SetPoint("CENTER", self.view, "TOPLEFT", CFG.dragon_x + 10, -(y - camY) + 52 - self.popLeft * 20)
    self.pop:SetAlpha(math.min(1, self.popLeft * 2.5))
    self.toast:SetAlpha(math.min(1, self.toastLeft * 1.5))

    self.hudScore:SetText(string.format(loc.hud_score, math.floor(run.score)))
    self.hudMeters:SetText(string.format(loc.hud_meters, math.floor(L.Meters(run))))
    self.bar.fill:SetWidth(math.max(0.01, share * CFG.bar_w))
    self.bar.fill:SetTexCoord(0, math.max(0.001, share), 0, 1)
    self.bar.fill:SetVertexColor(run.mult == 1 and 0.35 or 1, run.mult == 1 and 0.65 or run.mult == 2 and 0.75 or 0.45,
        run.mult == 1 and 0.9 or 0.15, 1)
    self.bar.mult:SetText(string.format(loc.mult, run.mult))
end

A.RegisterGame({
    save = { slots = 0 },
    lifecycle = { leave = "StopGame" },
    id = GAME_ID,
    label = "Zaralek Dive",
    renderer = "ZD_Renderer",
    engine = "ZD_Engine",
    container = "_zdContainer",
    category = "ARCADE",
    logo = ASSET .. "zd_logo",
    addedIn = "1.3.0",
    xp = 10,
    input = {
        actions = { { id = "CLIMB", key = "SPACE", pad = "PAD1", hold = true, labelKey = "pad_action_climb" } },
        send = function(key, down) ArcadiaNexus.ZD_Renderer:PadInput(key, down) end,
    },
})

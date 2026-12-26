--[[
    ArcadiaNexus – Arcane Barrage
    Games/BubbleShooter/Renderer.lua

    Übungshalle in Suramar (docs/GDD/BubbleShooter/01_GDD.md). Anzeige, Eingabe, Effekte, Karte und Dialoge, keine Regeln.

    Aufbau von hinten nach vorn: Halle mit Glasplatte und Schildern (ab_hall), Gefahrenkante, Kanone, Kugeln, Wirkungen,
    Texte, Karte, Rahmen mit Kopfzeile. Dialoge liegen darüber.

    Maße: Alles im Feld (_gridHolder) rechnet in den Maßen von Logic.lua und wird allein über dessen Skalierung verkleinert.
    Mausziel und Klickflächen gehen durch dieselbe Skalierung. Lagen in der Halle gelten ab der Ecke oben links der Öffnung.

    Zeit: Die Engine gibt nach jedem Schuss die Schritte vor und wartet auf niemanden. Wirkungen laufen über _Fx daneben,
    besitzen ihre Kugeln selbst und überstehen darum SyncBoard. _StopFx räumt alles ab.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BS_Renderer = {}
local R = ArcadiaNexus.BS_Renderer

local GAME_ID = "BUBBLESHOOTER"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\BubbleShooter\\assets\\"
local LOGO = ASSETS .. "ab_logo"
local UP = -math.pi / 2

local CFG = {
    canvas_w = 600, canvas_h = 498,
    field_x = 20, field_y = 36, field_w = 560, field_h = 436,
    frame_w = 620, frame_h = 514,
    head_y = 243, hint_y = 226,             -- Kopfzeile, ab Mitte der Leinwand

    arena_x = 10, arena_y = 2, scale = 0.94,
    danger_w = 331, danger_h = 41.5,        -- samt Schein

    -- Schilder und Figur, ab der Ecke der Öffnung
    score_x = 446, score_lbl_y = 17, score_y = 36,
    stock_x = 391, combo_x = 500, small_lbl_y = 69, small_y = 87,
    power_x = 370, power_y = 137, power_icon = 44, power_txt_x = 472, power_txt_y = 123,
    tube_x = 402.5, tube_y = 136.5, tube_w = 139, tube_h = 14,      -- reicht unter die gemalte Einfassung
    rim_x = 300, rim_y = 128, rim_w = 256, rim_h = 32,
    figure_x = 351, figure_y = 238, figure = 190,

    -- Kanone in Feldmaßen, ab dem Schusspunkt. Abstände gelten entlang der Ziellinie.
    base_w = 95.4, base_h = 87.1, base_y = 18,    -- Schale am Drehpunkt, Füße auf der Rahmenkante
    barrel = 96.9, pivot = 29.5, muzzle = 56, kick = 4,
    next_x = 96, next_y = 8, next_w = 57, next_h = 55, next_orb = 25.5,
    hole_x = -0.2, hole_y = -1.6,           -- Mitte des Lochs in der Fassung
    halo = 96,

    aim_dot = 5, aim_step = 2,
    map = 436,
    logo = 312, logo_x = 167.5, logo_y = 214,   -- über dem Glas, damit Schilder und Arkanistin frei bleiben

    -- Dauer der Wirkungen, sperrt nichts
    pop_t = 0.20, fall_t = 0.46, land_t = 0.10, kick_t = 0.15, spark_t = 0.22, slide_t = 0.15,
    float_t = 0.72, cheer_t = 1.5, result_t = 0.8,

    dd_w = 118, btn_w = 144, btn_h = 32,
}

-- Schein der Kräfte
local POWER_GLOW = {
    joker      = { 0.95, 0.45, 1.00 },
    bomb       = { 1.00, 0.55, 0.20 },
    lightning  = { 0.45, 0.85, 1.00 },
    dragonfire = { 1.00, 0.50, 0.08 },
}
local ENERGY = { 0.66, 0.40, 1.00 }
local OVERCHARGE = { 1.00, 0.72, 0.95 }
local GOLD = { 1.00, 0.86, 0.45 }
local SIGN = { 0.925, 0.886, 1.000 }

-- Wirkungen: Bild, Überblendung, höchstens so viele zugleich
local FX = {
    pop   = { "ab_fx_pop",   "ADD",   30 },
    shard = { "ab_fx_shard", "BLEND", 36 },
    glow  = { "ab_fx_glow",  "ADD",   60 },
    bolt  = { "ab_fx_bolt",  "ADD",   8 },
    blast = { "ab_fx_blast", "BLEND", 4 },
}
local PRELOAD = { "ab_arcanist_cheer", "ab_arcanist_shocked", "ab_power_joker", "ab_power_bomb", "ab_power_lightning",
    "ab_power_dragonfire", "ab_orb_charge", "ab_snap", "ab_fx_over", "ab_miss_on", "ab_miss_off" }

local _fxLoop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_BS_FxFrame")
local _resultGuard = ArcadiaNexus.TimerGuard.New()
local _moodGuard = ArcadiaNexus.TimerGuard.New()
local _fanfareGuard = ArcadiaNexus.TimerGuard.New()

R.frame = nil
R._canvas = nil
R._aimAngle = UP
R._board = {}       -- Reihe * 100 + Spalte → Kugel
R._live = {}        -- laufende Wirkungen
R._fxPool = {}

function R:_Loc() return ArcadiaNexus.GetLocaleTable(GAME_ID) end

local function Logic() return ArcadiaNexus.BS_Logic end
local function Themes() return ArcadiaNexus.BS_Themes end

local function SetArt(tex, name) tex:SetTexture(ASSETS .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

local function Label(parent, size, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetFont(FONT, size, flags or "")
    return fs
end

local function Score(n)
    return ArcadiaNexus.Format and ArcadiaNexus.Format.Score(n or 0) or tostring(n or 0)
end

local function ColorblindOn()
    local S = ArcadiaNexus.BS_Settings
    return S and S:Get("colorblind") == true
end

local function Now() return GetTime and GetTime() or 0 end
local function Pulse(speed) return math.abs(math.sin(Now() * speed)) end

local function CursorInCircle(frame)
    if not frame or not frame:IsShown() then return false end
    local left, bottom = frame:GetLeft(), frame:GetBottom()
    local right, top = frame:GetRight(), frame:GetTop()
    if not left or not bottom or not right or not top then return false end
    local scale = frame:GetEffectiveScale() or 1
    local cx, cy = GetCursorPosition()
    local dx, dy = cx / scale - (left + right) * 0.5, cy / scale - (bottom + top) * 0.5
    local r = (right - left) * 0.5
    return dx * dx + dy * dy <= r * r
end

-- ============================================================
-- KUGELN
-- ============================================================
--- Zeigt eine Kugel. power: Bombe, Drachenfeuer und Joker ersetzen das Bild, der Kettenblitz legt nur eine Hülle darum,
--- weil die Farbe entscheidet, was er trifft.
local function PaintOrb(f, color, power)
    local swap = power and power ~= "lightning"
    SetArt(f._tex, swap and "ab_power_" .. power or Themes():OrbArt(color, ColorblindOn()))
    f._shell:SetShown(power == "lightning")
    f._color, f._power = color, power
end

local function CreateOrbPool()
    local root
    return ArcadiaNexus.UI.FramePool.New({
        name = "BubbleShooter.Orbs",
        create = function(parent)
            root = parent
            local f = CreateFrame("Button", nil, parent)
            f:RegisterForClicks("LeftButtonUp")
            f._tex = Art(f, "ARTWORK")
            f._tex:SetAllPoints(f)
            f._shell = Art(f, "OVERLAY", "ab_orb_charge")
            f._shell:SetPoint("TOPLEFT", f, "TOPLEFT", -4, 4)
            f._shell:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 4, -4)
            f._shell:SetBlendMode("ADD")
            f._shell:Hide()
            f._rim = Art(f, "OVERLAY", "ab_snap", 1)
            f._rim:SetPoint("TOPLEFT", f, "TOPLEFT", -2, 2)
            f._rim:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 2, -2)
            f._rim:SetBlendMode("ADD")
            f._rim:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
            f._rim:Hide()
            return f
        end,
        onRelease = function(f)
            f:Hide()
            f:ClearAllPoints()
            f:SetScript("OnClick", nil)
            f:EnableMouse(false)
            f:SetAlpha(1)
            f._tex:SetRotation(0)
            f._shell:Hide()
            f._rim:Hide()
            f._row, f._col, f._color, f._power = nil, nil, nil, nil
            if root then f:SetParent(root) end
        end,
    })
end

--- Mitte in Feldmaßen. Die Größe ändert sich über SetSize, nie über SetScale: Das würde die Lage mitverschieben.
function R:_PlaceOrb(f, x, y, w, h, lift)
    local cell = Logic().CELL
    f:SetSize(w or cell, h or w or cell)
    f:ClearAllPoints()
    f:SetPoint("CENTER", f:GetParent(), "TOPLEFT", x, -y)
    f:SetFrameLevel(self._gridHolder:GetFrameLevel() + (lift or 4))
end

function R:_NewOrb(parent, x, y, color, power, size, lift)
    local f = self._orbPool:Acquire({ parent = parent })
    f:SetParent(parent)
    PaintOrb(f, color, power)
    self:_PlaceOrb(f, x, y, size, size, lift)
    f:EnableMouse(false)
    f:Show()
    return f
end

local function PickColor(btn)
    local GF = ArcadiaNexus.UI.GamepadFocus
    if not (GF and GF.IsPadClick() or CursorInCircle(btn)) then return end
    ArcadiaNexus.BS_Engine:UseJoker(btn._color)
end

--- Beim Joker sind farbige Kugeln anklickbar und glimmen am Rand, Stein und Kern treten zurück.
local function SetPickable(f, joker)
    local can = joker and f._color <= Logic().COLOR_COUNT
    f:EnableMouse(can)
    f:SetScript("OnClick", can and PickColor or nil)
    f._rim:SetShown(can)
    f:SetAlpha(joker and not can and 0.45 or 1)
end

--- Zeichnet das Feld nach dem Spielstand. Kugeln, die gerade platzen oder fallen, gehören ihrer Wirkung und bleiben davon unberührt.
function R:SyncBoard(gs)
    if not gs or not self._gridHolder then return end
    self._parity = gs.parity    -- Reihenversatz des gezeigten Felds; wechselt erst mit dem Neuzeichnen
    local joker, cb = gs.pendingPower == "joker", ColorblindOn()
    local repaint = cb ~= self._cbOn
    self._cbOn, self._deepest = cb, 0
    for r = 1, gs.rows do
        for c = 1, gs.cols do
            local key, color = r * 100 + c, gs.grid[r][c] or 0
            local f = self._board[key]
            if f and (repaint or f._color ~= color) then
                self._orbPool:Release(f)
                f, self._board[key] = nil, nil
            end
            if color > 0 then
                self._deepest = r
                local x, y = Logic():HexToPixel(r, c, self._parity)
                if f then self:_PlaceOrb(f, x, y) else f = self:_NewOrb(self._orbLayer, x, y, color) end
                f._row, f._col = r, c
                SetPickable(f, joker)
                self._board[key] = f
            end
        end
    end
    self:_SyncQueue(gs)
    self:_SyncFlying(gs)
    self:_UpdateDanger()
    self:_UpdateMood(gs)
end

function R:_DropOrb(name)
    if self[name] then self._orbPool:Release(self[name]) end
    self[name] = nil
end

function R:_SyncQueue(gs)
    self:_DropOrb("_loadedOrb")
    self:_DropOrb("_nextOrb")
    local L = Logic()
    local flying = gs.shot and gs.shot.active
    local current = not flying and gs.queue[1] or 0
    local upcoming = gs.queue[flying and 1 or 2] or 0
    if current > 0 then
        local x, y = self:_Muzzle(self._aimAngle)
        self._loadedOrb = self:_NewOrb(self._gridHolder, x, y, current, gs.pendingPower, nil, 9)
    end
    if upcoming > 0 then
        self._nextOrb = self:_NewOrb(self._gridHolder, L.SHOOTER_X + CFG.next_x + CFG.hole_x,
            L.SHOOTER_Y + CFG.next_y + CFG.hole_y, upcoming, nil, CFG.next_orb, 5)
    end
    self._nextSocket:SetShown(upcoming > 0)
    self:_PlaceCannon()
end

--- Lage der Mündung zum Winkel. Der Schuss beginnt in der Logik am Drehpunkt, sichtbar wird er erst ab hier.
function R:_Muzzle(angle)
    local L = Logic()
    local ux, uy = L:Direction(angle or UP)
    return L.SHOOTER_X + ux * CFG.muzzle, L.SHOOTER_Y + uy * CFG.muzzle
end

function R:_ShotPlace(shot)
    local L = Logic()
    local dx, dy = shot.x - L.SHOOTER_X, shot.y - L.SHOOTER_Y
    if dx * dx + dy * dy < CFG.muzzle * CFG.muzzle then return self:_Muzzle(self._aimAngle) end
    return shot.x, shot.y
end

function R:_SyncFlying(gs)
    self:_DropOrb("_shotOrb")
    local shot = gs.shot
    if not shot or not shot.active then return end
    local x, y = self:_ShotPlace(shot)
    self._shotOrb = self:_NewOrb(self._gridHolder, x, y, shot.color or 1, shot.power, nil, 10)
end

function R:_ReleaseBoard()
    self:_StopFx()
    if self._orbPool then self._orbPool:ReleaseAll() end
    self._board, self._loadedOrb, self._nextOrb, self._shotOrb = {}, nil, nil, nil
    self:_HideAim()
end

-- ============================================================
-- WIRKUNGEN
-- ============================================================
--- Ruft draw(u, dt) von u = 0 bis 1 und danach einmal done(). done räumt auch bei Abbruch auf.
function R:_Fx(delay, dur, draw, done)
    self._live[#self._live + 1] = { t = -(delay or 0), dur = dur, draw = draw, done = done }
    if not self._fxRunning then
        self._fxRunning = true
        _fxLoop:Start(function(dt) R:_TickFx(dt) end, { maxDt = 0.05 })
    end
end

function R:_TickFx(dt)
    local list, i = self._live, 1
    while i <= #list do
        local a = list[i]
        a.t = a.t + dt
        if a.t >= a.dur then
            table.remove(list, i)
            if a.done then a.done() end
        else
            if a.t >= 0 then a.draw(a.t / a.dur, dt) end
            i = i + 1
        end
    end
    if #list == 0 then self:_HaltFx() end
end

function R:_HaltFx()
    _fxLoop:Stop()
    self._fxRunning = false
end

function R:_StopFx()
    local list = self._live
    self._live = {}
    for _, a in ipairs(list) do if a.done then a.done() end end
    self._live = {}
    self:_HaltFx()
    _fanfareGuard:Cancel()
    if self._fanfareFS then self._fanfareFS:SetText("") end
end

--- Bild aus dem Vorrat, in Feldmaßen gezeichnet über draw(tex, u). Ist der Vorrat leer, entfällt es.
function R:_Sprite(kind, delay, dur, draw)
    local def, pool = FX[kind], self._fxPool[kind] or {}
    self._fxPool[kind] = pool
    local tex
    for _, t in ipairs(pool) do
        if not t._busy then tex = t; break end
    end
    if not tex then
        if #pool >= def[3] then return end
        if kind == "bolt" then
            tex = self._fxLayer:CreateLine(nil, "ARTWORK")
            SetArt(tex, def[1])
        else
            tex = Art(self._fxLayer, "ARTWORK", def[1])
        end
        tex:SetBlendMode(def[2])
        pool[#pool + 1] = tex
    end
    tex._busy = true
    tex:Hide()
    self:_Fx(delay, dur, function(u) draw(tex, u); tex:Show() end, function()
        tex:Hide()
        tex._busy = nil
    end)
end

function R:_PlaceTex(tex, x, y, size)
    tex:SetSize(size, size)
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", self._fxLayer, "TOPLEFT", x, -y)
end

--- Aufblühender Schein oder Knall
function R:_Bloom(kind, x, y, from, to, dur, c, delay)
    self:_Sprite(kind, delay or 0, dur, function(tex, u)
        self:_PlaceTex(tex, x, y, from + (to - from) * math.sqrt(u))
        tex:SetVertexColor(c[1], c[2], c[3], 1)
        tex:SetAlpha(1 - u * u)
    end)
end

--- Funken nach allen Seiten
function R:_Sparks(x, y, count, speed, size, c)
    for i = 1, count do
        local a = (i - 1) * math.pi * 2 / count + math.random() * 0.5
        local vx, vy = math.cos(a) * speed, math.sin(a) * speed
        self:_Sprite("glow", 0, CFG.spark_t, function(tex, u)
            self:_PlaceTex(tex, x + vx * u, y + vy * u, size * (1 - 0.6 * u))
            tex:SetVertexColor(c[1], c[2], c[3], 1)
            tex:SetAlpha(1 - u)
        end)
    end
end

function R:_Shards(x, y, color, delay)
    local c = Themes():Color(color)
    for i = 1, 3 do
        local a = i * math.pi * 2 / 3 + math.random()
        local vx, vy, turn = math.cos(a) * 34, math.sin(a) * 34 - 14, math.random() * 6
        self:_Sprite("shard", delay, 0.34, function(tex, u)
            self:_PlaceTex(tex, x + vx * u, y + vy * u + 40 * u * u, 13 * (1 - 0.4 * u))
            tex:SetRotation(turn + u * 5)
            tex:SetVertexColor(c[1], c[2], c[3], 1)
            tex:SetAlpha(1 - u * u)
        end)
    end
end

--- Nimmt eine Kugel aus dem Feld. Ab jetzt gehört sie der Wirkung, die sie auch zurückgibt.
function R:_Detach(row, col, lift)
    local key = row * 100 + col
    local f = self._board[key]
    if not f then return end
    self._board[key] = nil
    f:EnableMouse(false)
    f:SetFrameLevel(self._gridHolder:GetFrameLevel() + lift)
    return f
end

--- Kern blitzt auf, die Kugel zerspringt. Ein Energiekern reißt sichtbar ein größeres Loch.
function R:_PopOrb(cell, delay)
    local f = self:_Detach(cell[1], cell[2], 7)
    if not f then return end
    local x, y = Logic():HexToPixel(cell[1], cell[2], self._parity)
    local core, size = cell[3] == Logic().CORE, Logic().CELL
    self:_Fx(delay, CFG.pop_t, function(u)
        self:_PlaceOrb(f, x, y, size * (1 + 0.35 * math.sin(u * math.pi)), nil, 7)
        f:SetAlpha(1 - u * u)
    end, function() self._orbPool:Release(f) end)
    self:_Bloom("pop", x, y, core and 40 or 20, core and 104 or 52, core and 0.34 or 0.24, Themes():Color(cell[3]), delay)
    self:_Shards(x, y, cell[3], delay)
end

function R:_FallOrb(cell, index)
    local f = self:_Detach(cell[1], cell[2], 7)
    if not f then return end
    local L = Logic()
    local x, y = L:HexToPixel(cell[1], cell[2], self._parity)
    local dir, reach, c = index % 2 == 0 and -1 or 1, L.FIELD_H - 12 - y, Themes():Color(cell[3])
    self:_Fx(0, CFG.fall_t, function(u)
        self:_PlaceOrb(f, x + math.sin(u * math.pi * 1.5) * 5 * dir, y + reach * u * u, nil, nil, 7)
        f._tex:SetRotation(u * 2.4 * dir)
        f:SetAlpha(math.min(1, (1 - u) / 0.25))
    end, function() self._orbPool:Release(f) end)
    if index <= 12 then self:_Bloom("glow", x, L.FIELD_H - 16, 14, 46, 0.24, c, CFG.fall_t - 0.06) end
end

--- Schwebender Text. Er bleibt über dem Glas, auch wenn der Treffer an der Wand lag.
function R:_FloatText(x, y, text, r, g, b, size)
    self._floatPool = self._floatPool or {}
    local fs
    for _, t in ipairs(self._floatPool) do
        if not t._busy then fs = t; break end
    end
    if not fs then
        fs = Label(self._textLayer, 16, "OUTLINE")
        self._floatPool[#self._floatPool + 1] = fs
    end
    fs._busy = true
    fs:SetFont(FONT, size or 16, "OUTLINE")
    fs:SetTextColor(r, g, b)
    fs:SetText(text)
    local LEFT, RIGHT = 6, Logic().FIELD_W - 6
    local half = math.min(150, (fs:GetStringWidth() or 0) / 2 + 6)
    x = math.max(LEFT + half, math.min(RIGHT - half, x))
    self:_Fx(0, CFG.float_t + (size and 0.2 or 0), function(u)
        fs:ClearAllPoints()
        fs:SetPoint("CENTER", self._textLayer, "TOPLEFT", x, -math.max(16, y - 26 * u))
        fs:SetAlpha(1 - u * u)
        fs:Show()
    end, function()
        fs:Hide()
        fs._busy = nil
    end)
end

function R:_ShakeField(amplitude, dur)
    self:_Fx(0, dur, function(u)
        local amp = amplitude * (1 - u)
        self:_PlaceArena(math.sin(u * math.pi * 8) * amp, math.cos(u * math.pi * 6) * amp * 0.35)
    end, function() self:_PlaceArena() end)
end

function R:FlashScreen(r, g, b, alpha)
    local S = ArcadiaNexus.BS_Settings
    if S and S:Get("screenFlash") == false then return end
    local tex, serial = self._flashTex, (self._flashSerial or 0) + 1
    self._flashSerial = serial
    self:_Fx(0, 0.18, function(u)
        if serial ~= self._flashSerial then return end
        tex:SetVertexColor(r, g, b, alpha * (1 - u))
        tex:Show()
    end, function() if serial == self._flashSerial then tex:Hide() end end)
end

--- Großer Text mitten im Glas; ein neuer ersetzt den alten.
function R:_ShowFanfare(text, r, g, b, hold)
    self._fanfareFS:SetTextColor(r, g, b)
    self._fanfareFS:SetText(text or "")
    _fanfareGuard:Cancel()
    _fanfareGuard:After(hold, function() R._fanfareFS:SetText("") end)
end

function R:_ShowComboBurst(x, y, combo)
    if (combo or 1) < 2 then return end
    local L = self:_Loc()
    local key, r, g, b = "combo_basic", 1, 0.86, 0.25
    if combo >= 5 then key, r, g, b = "combo_barrage", 0.82, 0.52, 1
    elseif combo == 4 then key, r, g, b = "combo_surge", 0.36, 0.78, 1
    elseif combo == 3 then key, r, g, b = "combo_arcane", 0.72, 0.42, 1 end
    self:_FloatText(x, y, string.format(L[key], combo), r, g, b, 20)
    if combo >= 4 then self:FlashScreen(r, g, b, 0.18) end
end

-- ============================================================
-- AUFBAU
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    if not self.frame then return end
    self._orbPool = self._orbPool or CreateOrbPool()
    self:_CreateFieldFrame()
    self:_CreateArena()
    self:_CreateCannon()
    self:_CreateFigure()
    self:_CreateHUD()
    self:_CreateBorder()
    self:_CreateControls()
    self:_CreateSlotMenu()
    self:_CreateCampaignMap()
    self:EnterIdleState()
end

local function TryFire()
    local E = ArcadiaNexus.BS_Engine
    if E and E.state == "AIMING" then E:Fire() end
end

function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_BS_Container",
        designW = CFG.canvas_w, designH = CFG.canvas_h,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    ArcadiaNexus._bsContainer = f
    -- Zielen und Schießen über die ganze Fläche, nicht nur über dem Glas
    for _, area in ipairs({ viewport.canvas, f }) do
        area:EnableMouse(true)
        area:SetScript("OnMouseUp", TryFire)
    end
    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide(GAME_ID, ArcadiaNexus.BS_Engine, function(eng)
            if eng.state ~= "IDLE" then
                eng:SaveAndPause()
            end
        end)
        if R.state == "MENU" or R.state == "MAP" or R.state == "PLAYING" then
            R:EnterIdleState()
        end
        _resultGuard:Cancel()
        R:_ResetMood()
    end)
end

function R:_CreateFieldFrame()
    if self._fieldFrame then return end
    local field = CreateFrame("Frame", nil, self._canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    field:EnableMouse(true)
    field:SetScript("OnMouseUp", TryFire)
    self._fieldFrame = field

    -- Vorab laden: Die Bilder liegen einmal verdeckt hinter der deckenden Halle, so wartet kein Wechsel auf eine Datei.
    local names = {}
    for _, name in ipairs(PRELOAD) do names[#names + 1] = name end
    for color = 1, Logic().CORE do
        names[#names + 1] = Themes():OrbArt(color, false)
        names[#names + 1] = Themes():OrbArt(color, true)
    end
    for _, def in pairs(FX) do names[#names + 1] = def[1] end
    for _, name in ipairs(names) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "ab_hall", 0):SetAllPoints(field)

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = CFG.logo_x - CFG.field_w / 2, y = CFG.field_h / 2 - CFG.logo_y,
    })
end

function R:_PlaceArena(ox, oy)
    local s = CFG.scale
    self._gridHolder:ClearAllPoints()
    self._gridHolder:SetPoint("TOPLEFT", self._fieldFrame, "TOPLEFT", CFG.arena_x / s + (ox or 0), -CFG.arena_y / s + (oy or 0))
end

function R:_CreateArena()
    if self._gridHolder then return end
    local L, field = Logic(), self._fieldFrame
    local holder = CreateFrame("Frame", nil, field)
    holder:SetSize(L.FIELD_W, L.FIELD_H)
    holder:SetScale(CFG.scale)
    holder:SetFrameLevel(field:GetFrameLevel() + 2)
    holder:Hide()
    self._gridHolder = holder
    self:_PlaceArena()

    local function Layer(lift)
        local f = CreateFrame("Frame", nil, holder)
        f:SetAllPoints(holder)
        f:SetFrameLevel(holder:GetFrameLevel() + lift)
        return f
    end

    -- Gefahrenkante: genau zwischen den Reihen 10 und 11, hinter den Kugeln
    local _, above = L:HexToPixel(L.DANGER_ROW - 1, 1, 0)
    local danger = Art(holder, "BACKGROUND", "ab_danger")
    danger:SetSize(CFG.danger_w, CFG.danger_h)
    danger:SetPoint("CENTER", holder, "TOPLEFT", L.FIELD_W / 2, -(above + L.HEX_H / 2))
    danger:SetBlendMode("ADD")
    self._danger = danger

    -- Glühende Goldleiste bei Overcharge
    self._rails = {}
    for i, x in ipairs({ 0, L.FIELD_W }) do
        local rail = Art(holder, "BORDER", "ab_fx_glow")
        rail:SetSize(34, L.FIELD_H * 1.3)
        rail:SetPoint("CENTER", holder, "TOPLEFT", x, -L.FIELD_H / 2)
        rail:SetBlendMode("ADD")
        rail:Hide()
        self._rails[i] = rail
    end

    self._orbLayer = Layer(3)

    -- Ziellinie, Zielring und blasse Kugel an der Haftstelle
    self._aimLayer = Layer(5)
    self._aimDots = {}
    self._snapOrb = Art(self._aimLayer, "ARTWORK")
    self._snapRing = Art(self._aimLayer, "OVERLAY", "ab_snap")

    self._fxLayer = Layer(12)
    local flash = self._fxLayer:CreateTexture(nil, "BACKGROUND")
    flash:SetAllPoints(self._fxLayer)
    flash:SetTexture(WHITE)
    flash:SetBlendMode("ADD")
    flash:Hide()
    self._flashTex = flash

    self._textLayer = Layer(14)
    self._fanfareFS = Label(self._textLayer, 25, "THICKOUTLINE")
    self._fanfareFS:SetPoint("CENTER", holder, "TOPLEFT", L.FIELD_W / 2, -210)
    self._fanfareFS:SetWidth(L.FIELD_W - 24)
end

function R:_CreateCannon()
    if self._cannonBase then return end
    local L, holder = Logic(), self._gridHolder
    local function Part(name, w, h, x, y, lift)
        local f = CreateFrame("Frame", nil, holder)
        f:SetSize(w, h)
        f:SetPoint("CENTER", holder, "TOPLEFT", L.SHOOTER_X + x, -(L.SHOOTER_Y + y))
        f:SetFrameLevel(holder:GetFrameLevel() + lift)
        local tex = Art(f, "ARTWORK", name)
        tex:SetAllPoints(f)
        return f, tex
    end
    self._halo, self._haloTex = Part("ab_fx_over", CFG.halo, CFG.halo, 0, -CFG.pivot, 1)
    self._haloTex:SetBlendMode("ADD")
    self._halo:Hide()
    self._cannonBase = Part("ab_cannon_base", CFG.base_w, CFG.base_h, 0, CFG.base_y, 6)
    self._cannonBarrel, self._barrelTex = Part("ab_cannon_barrel", CFG.barrel, CFG.barrel, 0, -CFG.pivot, 8)
    self._nextSocket = Part("ab_cannon_next", CFG.next_w, CFG.next_h, CFG.next_x, CFG.next_y, 4)
    local label = Label(self._nextSocket, 10, "OUTLINE")
    label:SetPoint("BOTTOM", self._nextSocket, "TOP", 0, -2)
    label:SetTextColor(SIGN[1], SIGN[2], SIGN[3])
    label:SetText(self:_Loc()["lbl_next"])
end

--- Rohr und geladene Kugel liegen auf der Ziellinie vor dem Schusspunkt; das Bild zeigt senkrecht nach oben.
function R:_PlaceCannon()
    local L, angle = Logic(), self._aimAngle or UP
    local ux, uy = L:Direction(angle)
    local d = CFG.pivot - (self._kick or 0)
    self._cannonBarrel:ClearAllPoints()
    self._cannonBarrel:SetPoint("CENTER", self._gridHolder, "TOPLEFT", L.SHOOTER_X + ux * d, -(L.SHOOTER_Y + uy * d))
    self._barrelTex:SetRotation(-(angle - UP))
    if self._loadedOrb then
        local x, y = self:_Muzzle(angle)
        self:_PlaceOrb(self._loadedOrb, x, y, nil, nil, 9)
    end
end

--- Gemalter Rahmen über dem Rand der Halle, Kopfzeile im oberen Band.
function R:_CreateBorder()
    if self._borderFrame then return end
    local canvas = self._canvas
    local bf = CreateFrame("Frame", nil, canvas)
    bf:SetSize(CFG.frame_w, CFG.frame_h)
    bf:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    bf:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 30)
    self._borderFrame = bf

    Art(bf, "ARTWORK", "ab_frame"):SetAllPoints(bf)

    self._headFS = Label(bf, 13)
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetTextColor(SIGN[1], SIGN[2], SIGN[3])
    self._hintFS = Label(bf, 11)
    self._hintFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.hint_y)
    self._hintFS:SetTextColor(0.76, 0.72, 0.86)
    for _, fs in ipairs({ self._headFS, self._hintFS }) do fs:SetWidth(CFG.field_w) end
end

function R:_SetHead(head, hint)
    self._headFS:SetText(head or "")
    self._hintFS:SetText(hint or "")
end

-- ============================================================
-- ARKANISTIN
-- ============================================================
function R:_CreateFigure()
    if self._figureFrame then return end
    local f = CreateFrame("Frame", nil, self._fieldFrame)
    f:SetSize(CFG.figure, CFG.figure)
    f:SetPoint("TOPLEFT", self._fieldFrame, "TOPLEFT", CFG.figure_x, -CFG.figure_y)
    f:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 1)
    self._figureFrame = f
    self._figure = Art(f, "ARTWORK")
    self._figure:SetAllPoints(f)
    self:_UpdateMood()
end

--- Ausgang des Laufs vor Jubel vor Schreck, sonst zielt sie.
function R:_UpdateMood(gs)
    if gs then
        local tight = gs.mode == "shot" and (gs.shotLimit or 0) - (gs.shotsUsed or 0) <= 2
            or gs.mode == "time" and (gs.timeLeft or 0) <= 10
        self._scared = tight or (self._deepest or 0) >= Logic().DANGER_ROW - 1
    end
    local mood = self._endMood or self._cheer and "cheer" or self._scared and "shocked" or "aim"
    if not self._figure or mood == self._mood then return end
    self._mood = mood
    SetArt(self._figure, "ab_arcanist_" .. mood)
end

function R:_ResetMood()
    _moodGuard:Cancel()
    self._endMood, self._cheer, self._scared = nil, nil, nil
    self:_UpdateMood()
end

function R:_Cheer()
    _moodGuard:Cancel()
    self._cheer = true
    self:_UpdateMood()
    _moodGuard:After(CFG.cheer_t, function()
        R._cheer = nil
        R:_UpdateMood()
    end)
end

-- ============================================================
-- SCHILDER
-- ============================================================
function R:_CreateHUD()
    if self._hud then return end
    local hud = CreateFrame("Frame", nil, self._fieldFrame)
    hud:SetAllPoints(self._fieldFrame)
    hud:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 1)
    self._hud = hud
    local L = self:_Loc()
    local function Text(x, y, size, text)
        local fs = Label(hud, size)
        fs:SetPoint("CENTER", hud, "TOPLEFT", x, -y)
        fs:SetTextColor(SIGN[1], SIGN[2], SIGN[3])
        fs:SetText(text or "")
        return fs
    end
    Text(CFG.score_x, CFG.score_lbl_y, 10, L["lbl_score"])
    self._scoreFS = Text(CFG.score_x, CFG.score_y, 19)
    self._stockLbl = Text(CFG.stock_x, CFG.small_lbl_y, 10)
    self._stockFS = Text(CFG.stock_x, CFG.small_y, 17)
    Text(CFG.combo_x, CFG.small_lbl_y, 10, L["lbl_combo"])
    self._comboFS = Text(CFG.combo_x, CFG.small_y, 17)
    self._powerFS = Text(CFG.power_txt_x, CFG.power_txt_y, 12)

    self._misses = {}
    for i = 1, 6 do
        local tex = Art(hud, "ARTWORK", "ab_miss_on")
        tex:SetSize(19, 19)
        self._misses[i] = tex
    end
    self._powerGlow = Art(hud, "ARTWORK", "ab_fx_glow", 0)
    self._powerGlow:SetSize(74, 74)
    self._powerGlow:SetPoint("CENTER", hud, "TOPLEFT", CFG.power_x, -CFG.power_y)
    self._powerGlow:SetBlendMode("ADD")
    self._powerIcon = Art(hud, "ARTWORK", nil, 1)
    self._powerIcon:SetSize(CFG.power_icon, CFG.power_icon)
    self._powerIcon:SetPoint("CENTER", hud, "TOPLEFT", CFG.power_x, -CFG.power_y)
    self._tube = Art(hud, "ARTWORK", "ab_power_fill")
    self._tube:SetPoint("TOPLEFT", hud, "TOPLEFT", CFG.tube_x, -CFG.tube_y)
    self._tube:SetHeight(CFG.tube_h)
    -- Einfassung der Röhre noch einmal darüber, damit die Füllung in den Rundungen verschwindet
    self._tubeRim = Art(hud, "ARTWORK", "ab_tube", 1)
    self._tubeRim:SetSize(CFG.rim_w, CFG.rim_h)
    self._tubeRim:SetPoint("TOPLEFT", hud, "TOPLEFT", CFG.rim_x, -CFG.rim_y)
end

function R:_UpdateStock(gs)
    local L = self:_Loc()
    local arcade = gs.mode ~= "shot" and gs.mode ~= "time"
    if gs.mode == "shot" then
        self._stockLbl:SetText(L["lbl_shots"])
        self._stockFS:SetText(tostring(math.max(0, (gs.shotLimit or 0) - (gs.shotsUsed or 0))))
    elseif gs.mode == "time" then
        self._stockLbl:SetText(L["lbl_time"])
        self._stockFS:SetText(ArcadiaNexus.Format.SecondsMMSS(math.max(0, math.floor(gs.timeLeft or 0)), false))
    else
        self._stockLbl:SetText(L["lbl_miss"])
        self._stockFS:SetText("")
    end
    local limit = arcade and Logic():MissLimit(gs) or 0
    for i, tex in ipairs(self._misses) do
        if i <= limit then
            SetArt(tex, i <= limit - (gs.misses or 0) and "ab_miss_on" or "ab_miss_off")
            tex:ClearAllPoints()
            tex:SetPoint("CENTER", self._hud, "TOPLEFT", CFG.stock_x + (i - (limit + 1) / 2) * 16, -CFG.small_y)
        end
        tex:SetShown(i <= limit)
    end
end

--- Fassung und Röhre: Ladung, bereite Kraft oder die restlichen Sekunden Overcharge
function R:_UpdatePower(gs)
    local L, power, over = self:_Loc(), gs.pendingPower, gs.overchargeLeft or 0
    local frac, c, text
    if over > 0 then
        frac, c = over / Logic().OVERCHARGE_SECS, OVERCHARGE
        text = string.format("%s %.0f s", L["lbl_overcharge"], math.ceil(over))
    elseif power then
        frac, c, text = 1, POWER_GLOW[power], L["power_" .. power]
    else
        frac, c = (gs.energy or 0) / Logic().POWER_MAX, ENERGY
        text = string.format("%s %d %%", L["lbl_power"], math.floor(math.min(1, frac) * 100 + 0.5))
    end
    frac = math.max(0, math.min(1, frac))
    self._powerFS:SetText(text)
    self._tube:SetShown(frac > 0)
    self._tube:SetWidth(math.max(0.1, CFG.tube_w * frac))
    self._tube:SetTexCoord(0, frac, 0, 1)
    self._tube:SetVertexColor(c[1], c[2], c[3], 1)
    if power and self._powerShown ~= power then SetArt(self._powerIcon, "ab_power_" .. power) end
    self._powerShown = power
    self._powerIcon:SetShown(power ~= nil)
    self._powerGlow:SetShown(power ~= nil)
    if power then
        local g = POWER_GLOW[power]
        self._powerGlow:SetVertexColor(g[1], g[2], g[3], 0.35 + 0.45 * Pulse(4))
    end
end

function R:_UpdateOvercharge(gs)
    local on = (gs.overchargeLeft or 0) > 0
    self._halo:SetShown(on)
    for _, rail in ipairs(self._rails) do
        rail:SetShown(on)
        rail:SetVertexColor(OVERCHARGE[1], OVERCHARGE[2], OVERCHARGE[3], 0.35 + 0.3 * Pulse(3))
    end
    if on then
        self._haloTex:SetRotation(Now() * 0.9)
        self._haloTex:SetAlpha(0.7 + 0.3 * Pulse(3))
    end
end

--- Je tiefer die unterste Kugel, desto heller die Kante; ab Reihe 10 pulsiert sie.
function R:_UpdateDanger()
    local left = Logic().DANGER_ROW - (self._deepest or 0)
    self._danger:SetAlpha(left <= 0 and 1 or left == 1 and 0.7 + 0.3 * Pulse(2.5) or left == 2 and 0.7 or 0.4)
end

function R:UpdateHUD(gs)
    if not gs or not self._hud then return end
    local L = self:_Loc()
    self._scoreFS:SetText(Score(gs.score))
    self._comboFS:SetText("x" .. (gs.combo or 1))
    self:_UpdateStock(gs)
    self:_UpdatePower(gs)
    self:_UpdateOvercharge(gs)
    self:_UpdateMood(gs)

    local head = L["mode_" .. gs.mode] .. " · " .. L["diff_" .. gs.difficulty]
    if gs.mode == "shot" then
        local Levels = ArcadiaNexus.BS_Levels
        local def = Levels:Get(gs.levelIndex)
        head = head .. " · " .. string.format("%s %d/%d", L["lbl_level"], gs.levelIndex or 1, Levels.COUNT)
        if def and L[def.nameKey] then head = head .. " · " .. L[def.nameKey] end
    end
    local power = gs.pendingPower
    self:_SetHead(head, power == "joker" and L["hint_joker"]
        or power and string.format(L["hint_power"], L["power_" .. power]) or "")
end

-- ============================================================
-- ZIELEN
-- ============================================================
function R:GetAimAngle() return self._aimAngle or UP end

function R:_CursorGrid()
    local holder = self._gridHolder
    if not holder then return nil, nil end
    local left, bottom = holder:GetLeft(), holder:GetBottom()
    if not left or not bottom then return nil, nil end
    local scale = holder:GetEffectiveScale() or 1
    local cx, cy = GetCursorPosition()
    return cx / scale - left, Logic().FIELD_H - (cy / scale - bottom)
end

function R:_HideAim()
    for _, dot in ipairs(self._aimDots or {}) do dot:Hide() end
    if self._snapOrb then self._snapOrb:Hide(); self._snapRing:Hide() end
end

function R:UpdateAim(gs)
    if not gs then return end
    local L = Logic()
    local gx, gy = self:_CursorGrid()
    -- Gamepad-Zielen (Roadmap 1.5, 6.6.6): Hat das Pad den Winkel gesetzt, folgt er der Maus erst wieder, wenn sie
    -- sich bewegt.
    if gx and self._padAim then
        if self._padCursorX == gx and self._padCursorY == gy then gx = nil else self._padAim = nil end
    end
    if gx then
        local dx, dy = gx - L.SHOOTER_X, gy - L.SHOOTER_Y
        if dy > -8 then
            self._aimAngle = dx >= 0 and L.AIM_MAX or L.AIM_MIN
        else
            self._aimAngle = L:ClampAim(math.atan2(dy, dx))
        end
    end
    self:_PlaceCannon()
    self:_DrawAim(gs)
end

--- Punkte in der Kugelfarbe ab der Mündung; auf „Einfach“ dazu die Haftstelle.
function R:_DrawAim(gs)
    local L, layer = Logic(), self._aimLayer
    local points, _, snap = L:AimPreview(gs, self._aimAngle, gs.difficulty)
    local power = gs.pendingPower
    local c = power and power ~= "lightning" and POWER_GLOW[power] or Themes():Color(gs.queue[1])
    local clear = CFG.muzzle + L.RADIUS + 4
    local used = 0
    for i = 1, #points, CFG.aim_step do
        local p = points[i]
        local dx, dy = p[1] - L.SHOOTER_X, p[2] - L.SHOOTER_Y
        if dx * dx + dy * dy >= clear * clear then
            used = used + 1
            local dot = self._aimDots[used]
            if not dot then
                dot = Art(layer, "ARTWORK", "ab_aim")
                dot:SetSize(CFG.aim_dot, CFG.aim_dot)
                self._aimDots[used] = dot
            end
            dot:ClearAllPoints()
            dot:SetPoint("CENTER", layer, "TOPLEFT", p[1], -p[2])
            dot:SetVertexColor(c[1], c[2], c[3], 1)
            dot:Show()
        end
    end
    for i = used + 1, #self._aimDots do self._aimDots[i]:Hide() end

    self._snapOrb:SetShown(snap ~= nil)
    self._snapRing:SetShown(snap ~= nil)
    if snap then
        SetArt(self._snapOrb, Themes():OrbArt(gs.queue[1], ColorblindOn()))
        self._snapOrb:SetAlpha(0.45)
        self._snapRing:SetVertexColor(c[1], c[2], c[3], 1)
        for tex, size in pairs({ [self._snapOrb] = L.CELL - 4, [self._snapRing] = L.CELL + 4 }) do
            tex:SetSize(size, size)
            tex:ClearAllPoints()
            tex:SetPoint("CENTER", layer, "TOPLEFT", snap[1], -snap[2])
        end
    end
end

R.PAD_AIM_SPEED = 1.2           -- Bogenmaß je Sekunde bei gehaltener Taste
R.PAD_AIM_MIN = ArcadiaNexus.BS_Logic.AIM_MIN  -- gleiche Grenzen wie beim Zielen mit der Maus
R.PAD_AIM_MAX = ArcadiaNexus.BS_Logic.AIM_MAX

--- Gamepad: Zielrichtung halten (-1 links, 1 rechts) oder loslassen (down = false).
function R:PadAim(dir, down)
    self._padAimHeld = self._padAimHeld or {}
    self._padAimHeld[dir] = down or nil
end

--- Gehaltene Zieltasten drehen die Kanone (je Frame aus OnFrame).
function R:_PadAimStep(dt)
    local held = self._padAimHeld
    local dir = held and ((held[1] and 1 or 0) - (held[-1] and 1 or 0)) or 0
    if dir == 0 then return end
    local ang = (self._aimAngle or UP) + dir * R.PAD_AIM_SPEED * (dt or 0)
    self._aimAngle = math.max(R.PAD_AIM_MIN, math.min(R.PAD_AIM_MAX, ang))
    self._padAim = true
    self._padCursorX, self._padCursorY = self:_CursorGrid()
end

-- ============================================================
-- EREIGNISSE DER ENGINE
-- ============================================================
function R:OnFrame(gs, dt)
    if not gs then return end
    local E = ArcadiaNexus.BS_Engine
    if E and E.state == "AIMING" then
        self:_PadAimStep(dt)
        if ColorblindOn() ~= self._cbOn then self:SyncBoard(gs) end
        self:UpdateAim(gs)
    end
    self:_UpdateDanger()
    if gs.mode == "time" or gs.pendingPower or (gs.overchargeLeft or 0) > 0 or self._halo:IsShown() then
        self:UpdateHUD(gs)
    end
end

function R:OnShotFired(gs)
    self:_HideAim()
    self:SyncBoard(gs)
    self:UpdateHUD(gs)
    self._dragonSeen = 0
    local x, y = self:_Muzzle(self._aimAngle)
    self:_Bloom("glow", x, y, 24, 56, 0.16, self:_ShotColor(gs.shot))
    self:_Fx(0, CFG.kick_t, function(u)
        self._kick = CFG.kick * (1 - u) * math.cos(u * math.pi)
        self:_PlaceCannon()
    end, function()
        self._kick = 0
        self:_PlaceCannon()
    end)
end

function R:_ShotColor(shot)
    return shot and shot.power and POWER_GLOW[shot.power] or Themes():Color(shot and shot.color or 1)
end

function R:OnShotMoved(gs)
    local shot = gs.shot
    if not shot then return end
    if not self._shotOrb then
        if shot.active then self:_SyncFlying(gs) end
        return
    end
    local x, y = self:_ShotPlace(shot)
    self:_PlaceOrb(self._shotOrb, x, y, nil, nil, 10)
    self:_Bloom("glow", x, y, shot.power == "dragonfire" and 34 or 22, 6, 0.16, self:_ShotColor(shot))
    -- Drachenfeuer räumt im Flug: jede durchschlagene Kugel platzt sofort
    local burnt = shot.dragonRemoved or {}
    for i = (self._dragonSeen or 0) + 1, #burnt do
        local bx, by = Logic():HexToPixel(burnt[i][1], burnt[i][2], self._parity)
        self:_PopOrb(burnt[i], 0)
        self:_Sparks(bx, by, 5, 40, 13, POWER_GLOW.dragonfire)
    end
    self._dragonSeen = #burnt
end

function R:OnWallBounce(gs)
    local shot = gs and gs.shot
    if shot then self:_Sparks(shot.x, shot.y, 5, 30, 11, GOLD) end
end

--- Die Kugel wird Teil des Felds und drückt sich kurz flach, ihre Nachbarn wippen.
function R:_Land(row, col, f)
    local key, x, y = row * 100 + col, Logic():HexToPixel(row, col, self._parity)
    local near = {}
    for _, n in ipairs(Logic():Neighbors({ parity = self._parity, rows = Logic().ROWS, cols = Logic().COLS }, row, col)) do
        local other = self._board[n[1] * 100 + n[2]]
        if other then
            local nx, ny = Logic():HexToPixel(n[1], n[2], self._parity)
            near[#near + 1] = { n[1] * 100 + n[2], other, nx, ny, (nx - x) / 30, (ny - y) / 30 }
        end
    end
    local cell = Logic().CELL
    local function Draw(u)
        local s = math.sin(u * math.pi)
        if self._board[key] == f then self:_PlaceOrb(f, x, y, cell * (1 + 0.14 * s), cell * (1 - 0.14 * s)) end
        for _, n in ipairs(near) do
            if self._board[n[1]] == n[2] then self:_PlaceOrb(n[2], n[3] + n[5] * s, n[4] + n[6] * s) end
        end
    end
    self:_Fx(0, CFG.land_t, Draw, function() Draw(0) end)
end

function R:OnShotLanded(gs, result)
    self:_ShowPowerImpact(gs, result)
    local p, f = result.placed, self._shotOrb
    self._shotOrb = nil
    if p and f then
        f:SetParent(self._orbLayer)
        f._row, f._col = p[1], p[2]
        self._board[p[1] * 100 + p[2]] = f
        local x, y = Logic():HexToPixel(p[1], p[2], self._parity)
        self:_PlaceOrb(f, x, y)
        self:_Land(p[1], p[2], f)
    elseif f then
        self._orbPool:Release(f)
    end
    if result.loss then
        self._danger:SetAlpha(1)
        self:FlashScreen(1, 0.25, 0.15, 0.3)
    end
end

function R:_ShowPowerImpact(gs, result)
    local power, shot = result.power, gs.shot
    if not power or not shot then return end
    local x, y, c = shot.x, shot.y, POWER_GLOW[power]
    if power == "lightning" then
        for i = 1, math.min(6, #result.destroyed) do
            local cell = result.destroyed[i]
            local tx, ty = Logic():HexToPixel(cell[1], cell[2], self._parity)
            self:_Sprite("bolt", 0, 0.24, function(line, u)
                line:SetThickness(20)
                line:SetStartPoint("TOPLEFT", self._fxLayer, x, -y)
                line:SetEndPoint("TOPLEFT", self._fxLayer, tx, -ty)
                line:SetAlpha(1 - u * u)
            end)
        end
        self:_Sparks(x, y, 5, 34, 13, c)
    elseif power == "bomb" then
        if result.snapRow then x, y = Logic():HexToPixel(result.snapRow, result.snapCol, self._parity) end
        self:_Bloom("blast", x, y, 50, 118, 0.42, { 1, 1, 1 })
        self:_Sparks(x, y, 9, 62, 14, c)
        self:_ShakeField(4, 0.24)
        self:FlashScreen(1, 0.45, 0.12, 0.22)
    end
end

function R:OnPlaced(gs) self:UpdateHUD(gs) end

function R:OnPopped(gs, result)
    local cells = {}
    for _, list in ipairs({ result.popped or {}, result.destroyed or {} }) do
        for _, cell in ipairs(list) do cells[#cells + 1] = cell end
    end
    local origin = result.snapRow and { result.snapRow, result.snapCol } or cells[1]
    if not origin then return end
    local ox, oy = Logic():HexToPixel(origin[1], origin[2], self._parity)
    local far = {}
    for _, cell in ipairs(cells) do
        local x, y = Logic():HexToPixel(cell[1], cell[2], self._parity)
        far[cell] = (x - ox) ^ 2 + (y - oy) ^ 2
    end
    table.sort(cells, function(a, b) return far[a] < far[b] end)
    for i, cell in ipairs(cells) do self:_PopOrb(cell, (i - 1) * 0.045) end
    if (result.popScore or 0) > 0 then self:_FloatText(ox, oy, "+" .. Score(result.popScore), 1, 0.9, 0.25) end
    self:_ShowComboBurst(ox, oy - 20, result.combo)
    self:UpdateHUD(gs)
end

function R:OnDropped(gs, result)
    local dropped = result.dropped or {}
    local x, y = 0, 0
    for i, cell in ipairs(dropped) do
        local cx, cy = Logic():HexToPixel(cell[1], cell[2], self._parity)
        x, y = x + cx / #dropped, y + cy / #dropped
        self:_FallOrb(cell, i)
    end
    if #dropped >= 8 then self:_ShakeField(5, 0.26) elseif #dropped >= 4 then self:_ShakeField(3, 0.20) end
    if (result.dropScore or 0) > 0 then self:_FloatText(x, y + 12, "+" .. Score(result.dropScore), 1, 0.55, 0.2) end
    self:UpdateHUD(gs)
end

function R:OnFanfare(_, result)
    local L, key = self:_Loc(), result.fanfare
    if key == "arcane" then self:_ShowFanfare(L["drop_arcane"], 0.75, 0.45, 1, 1.1)
    elseif key == "massive" then self:_ShowFanfare(L["drop_massive"], 1, 0.55, 0.15, 1.1)
    elseif key == "chain" then self:_ShowFanfare(L["drop_chain"], 1, 0.85, 0.2, 1.1)
    else self:_ShowFanfare(L["drop_small"], 0.9, 0.9, 0.9, 1.1) end
    if key ~= "small" then self:FlashScreen(1, 0.7, 0.2, 0.3) end
    if key == "massive" or key == "arcane" then self:_Cheer() end
end

function R:OnPowerGranted(gs, power)
    self:SyncBoard(gs)
    self:UpdateHUD(gs)
    self:FlashScreen(1, 0.82, 0.25, 0.3)
    self:_ShowFanfare(self:_Loc()["power_" .. power], 1, 0.84, 0.25, 0.9)
end

function R:OnOvercharge(gs)
    self:FlashScreen(0.7, 0.4, 1, 0.4)
    self:UpdateHUD(gs)
    self:_ShowFanfare(self:_Loc()["lbl_overcharge"], 0.85, 0.55, 1, 1.0)
    self:_Cheer()
end

--- Das Feld rutscht sichtbar eine Reihe tiefer, die neue Reihe blendet oben ein.
function R:OnRowSpawned(gs)
    self:SyncBoard(gs)
    self:UpdateHUD(gs)
    local layer, holder = self._orbLayer, self._gridHolder
    local fresh = {}
    for c = 1, gs.cols do fresh[#fresh + 1] = self._board[100 + c] end
    local function Draw(u)
        layer:ClearAllPoints()
        layer:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, Logic().HEX_H * (1 - u))
        layer:SetSize(Logic().FIELD_W, Logic().FIELD_H)
        for _, f in ipairs(fresh) do
            if f._row == 1 then f:SetAlpha(u) end
        end
    end
    Draw(0)
    self:_Fx(0, CFG.slide_t, Draw, function() Draw(1) end)
end

function R:OnJokerHint(gs)
    self:SyncBoard(gs)
    self:UpdateHUD(gs)
end

function R:OnJokerUsed(gs, color)
    self:SyncBoard(gs)
    self:UpdateHUD(gs)
    local x, y = self:_Muzzle(self._aimAngle)
    self:_Sparks(x, y, 8, 40, 14, Themes():Color(color))
end

function R:OnAiming(gs)
    self:SyncBoard(gs)
    self:UpdateHUD(gs)
    self:UpdateAim(gs)
end

-- ============================================================
-- LEISTE UND SPIELSTÄNDE
-- ============================================================
function R:_CreateControls()
    local L = self:_Loc()
    local UI = ArcadiaNexus.UI
    local S = ArcadiaNexus.BS_Settings
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf
    self._bar = bar

    local modeAnchor = CreateFrame("Frame", nil, cf)
    modeAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    modeAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[3], bar.y.dropdownOfs)
    self._modeDropdown = UI.CreateSimpleDropdown(modeAnchor, 0, 0, CFG.dd_w, "", {
        { key = "endless", label = L["mode_endless"] },
        { key = "time",    label = L["mode_time"] },
        { key = "shot",    label = L["mode_shot"] },
    }, function() return (S and S:Get("mode")) or "endless" end, function(key)
        if S then S:Set("mode", key) end
        R._lastMode = key
    end)
    self._modeAnchor = modeAnchor

    local diffAnchor = CreateFrame("Frame", nil, cf)
    diffAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    diffAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._diffDropdown = UI.CreateSimpleDropdown(diffAnchor, 0, 0, CFG.dd_w, "", {
        { key = "easy",   label = L["diff_easy"] },
        { key = "normal", label = L["diff_normal"] },
        { key = "hard",   label = L["diff_hard"] },
    }, function() return (S and S:Get("difficulty")) or "easy" end, function(key)
        if S then S:Set("difficulty", key) end
        R._lastDiff = key
    end)
    self._diffAnchor = diffAnchor

    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"], CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function() R:_OnStartClicked() end)
    self._startBtn = startBtn
end

function R:_CreateSlotMenu()
    local UI = ArcadiaNexus.UI
    local L = self:_Loc()
    local S = ArcadiaNexus.BS_Settings
    if not UI or not UI.CreateSaveSlotMenu or not self._fieldFrame then return end
    self._slotMenu = UI.CreateSaveSlotMenu({
        parent = self._fieldFrame,
        maxSlots = (S and S.MAX_SLOTS) or 3,
        L = L,
        title = L.menu_title,
        loadSlot = function(slot) return S and S:LoadSlot(slot) end,
        deleteSlot = function(slot) if S then S:DeleteSlot(slot) end end,
        formatInfo = function(save, loc)
            local score = (ArcadiaNexus.Format and ArcadiaNexus.Format.Score(save.score or 0))
                or tostring(save.score or 0)
            local diff = (save.diff == "normal" or save.diff == "hard") and save.diff or "easy"
            return string.format(loc.slot_info or "Level %d · %s", save.currentLevel or 1, score) .. " · " .. loc["diff_" .. diff]
        end,
        isPaused = function(save)
            local Logic = ArcadiaNexus.BS_Logic
            return save and save.paused == true
                and Logic and Logic:GridHasBubbles(save.midGame and save.midGame.grid)
        end,
        onNewGame = function(slot)
            local E = ArcadiaNexus.BS_Engine
            if E then E:NewCampaign(slot) end
        end,
        onContinue = function(slot)
            local E = ArcadiaNexus.BS_Engine
            local save = S and S:LoadSlot(slot)
            if E and save and save.paused then
                E:StartGame({ slot = slot, mode = "continue", playMode = "shot" })
            elseif E then
                E:OpenCampaignMap(slot, save and save.currentLevel or 1)
            end
        end,
    })
end

-- ============================================================
-- KAMPAGNENKARTE
-- ============================================================
local function RoundMask(parent, tex)
    local mask = parent:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    tex:AddMaskTexture(mask)
end

--- Die Seiten sind quadratisch gemalt und füllen die Höhe der Öffnung; Titel und Sterne stehen in der Kopfzeile.
function R:_CreateCampaignMap()
    if self._campaignMapFrame then return end
    local UI, field = ArcadiaNexus.UI, self._fieldFrame
    local cover = CreateFrame("Frame", nil, field)
    cover:SetAllPoints(field)
    cover:SetFrameLevel(field:GetFrameLevel() + 20)
    cover:EnableMouse(true)
    cover:Hide()
    self._campaignMapFrame = cover
    local dark = cover:CreateTexture(nil, "BACKGROUND")
    dark:SetTexture(WHITE)
    dark:SetVertexColor(0.05, 0.045, 0.12, 0.94)
    dark:SetAllPoints(cover)

    local f = CreateFrame("Frame", nil, cover)
    f:SetSize(CFG.map, CFG.map)
    f:SetPoint("CENTER", cover, "CENTER", 0, 0)
    f:SetFrameLevel(cover:GetFrameLevel() + 1)
    self._campaignMapArea = f
    self._campaignMapArt = f:CreateTexture(nil, "BACKGROUND")
    self._campaignMapArt:SetAllPoints(f)
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local edge = f:CreateTexture(nil, "ARTWORK")
        edge:SetTexture(WHITE)
        edge:SetVertexColor(0.72, 0.54, 0.25, 1)
        edge:SetSize(2, CFG.map)
        edge:SetPoint("CENTER", f, side, 0, 0)
    end

    self._campaignPaths = {}
    for i = 1, 9 do
        local line = f:CreateTexture(nil, "ARTWORK", nil, 1)
        line:SetTexture(WHITE)
        line:SetBlendMode("ADD")
        line:SetVertexColor(0.23, 0.57, 1.00, 0.52)
        self._campaignPaths[i] = line
    end

    self._campaignNodes = {}
    for i = 1, 10 do
        local btn = CreateFrame("Button", nil, f)
        btn:SetSize(38, 38)
        btn:SetFrameLevel((f:GetFrameLevel() or 1) + 3)
        local ring = btn:CreateTexture(nil, "BACKGROUND")
        ring:SetTexture(WHITE)
        ring:SetPoint("TOPLEFT", btn, "TOPLEFT", -1, 1)
        ring:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 1, -1)
        btn._ring = ring
        RoundMask(btn, ring)
        local bg = btn:CreateTexture(nil, "ARTWORK")
        bg:SetTexture(WHITE)
        bg:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
        bg:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
        btn._bg = bg
        RoundMask(btn, bg)
        local num = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        num:SetPoint("CENTER", btn, "CENTER", 0, 0)
        local starHolder = CreateFrame("Frame", nil, f)
        starHolder:SetSize(42, 14)
        starHolder:SetPoint("TOP", btn, "BOTTOM", 0, -1)
        starHolder:SetFrameLevel((f:GetFrameLevel() or 1) + 4)
        btn._starTexs = {}
        for starIndex = 1, 3 do
            local star = starHolder:CreateTexture(nil, "OVERLAY")
            star:SetAtlas("auctionhouse-icon-favorite", false)
            star:SetSize(12, 12)
            star:SetPoint("CENTER", starHolder, "LEFT", 7 + (starIndex - 1) * 14, 0)
            btn._starTexs[starIndex] = star
        end
        btn._numFS, btn._starHolder = num, starHolder
        btn:SetScript("OnClick", function(node)
            if node._locked then return end
            local E = ArcadiaNexus.BS_Engine
            if E then E:SelectCampaignLevel(node._level) end
        end)
        btn:SetScript("OnEnter",function(node)
            local progress=R._campaignProgress
            local versions=progress and progress.levelBests
            local current=versions and versions[ArcadiaNexus.BS_Settings.RULE_VERSION]
            local bests=current and current[progress.diff or "easy"]
            local best=bests and bests[node._level]
            local def=ArcadiaNexus.BS_Levels:Get(node._level)
            if GameTooltip then
                local loc=R:_Loc()
                GameTooltip:SetOwner(node,"ANCHOR_RIGHT")
                GameTooltip:SetText(loc[def.nameKey])
                if best then
                    GameTooltip:AddLine(string.format(loc.map_best,best.score,best.shots,best.maxCombo,best.maxDrop),1,1,1)
                end
                GameTooltip:Show()
            end
        end)
        btn:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
        self._campaignNodes[i] = btn
    end

    -- Blättern links und rechts neben der Karte
    local function Turn(label, point, x, step)
        local btn = UI.CreateArcadiaButton(cover, label, 40, 32)
        btn:SetPoint("CENTER", cover, point, x, 0)
        btn:SetScript("OnClick", function()
            R._campaignPage = R._campaignPage + step
            R:_RefreshCampaignMap()
        end)
        return btn
    end
    self._campaignPrev = Turn("<", "LEFT", 31, -1)
    self._campaignNext = Turn(">", "RIGHT", -31, 1)
end

function R:_HideCampaignMap()
    if self._campaignMapFrame then self._campaignMapFrame:Hide() end
end

function R:ShowCampaignMap(progress, focusLevel)
    local Map = ArcadiaNexus.BS_CampaignMap
    local CP = ArcadiaNexus.CampaignProgress
    if not Map or not CP or not self._campaignMapFrame then return end
    self.state = "MAP"
    self:_ReleaseBoard()
    self:_ShowScene(nil)
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    if self._slotMenu then self._slotMenu:Hide() end
    if self._modeAnchor then self._modeAnchor:Hide() end
    if self._diffAnchor then self._diffAnchor:Hide() end
    self._campaignProgress = progress
    local _, page = Map:GetPage(focusLevel or progress.currentLevel)
    self._campaignPage = page
    self._campaignMapFrame:Show()
    self:_SetStartBtnStatus()
    self:_RefreshCampaignMap()
end

function R:_RefreshCampaignMap()
    local Map = ArcadiaNexus.BS_CampaignMap
    local CP = ArcadiaNexus.CampaignProgress
    local Levels = ArcadiaNexus.BS_Levels
    if not Map or not CP or not Levels then return end
    local pages = #Map.PAGES
    local pageIndex = math.max(1, math.min(self._campaignPage or 1, pages))
    self._campaignPage = pageIndex
    local def = Map.PAGES[pageIndex]
    local progress = self._campaignProgress or {}
    local L = self:_Loc()
    self._campaignMapArt:SetTexture(def.asset)
    local first = (pageIndex - 1) * Map.PAGE_SIZE + 1
    self:_SetHead(string.format(L["map_title"], L[def.nameKey], first, math.min(Levels.COUNT, first + 9)),
        string.format(L["map_stars_total"], CP.TotalStars(progress), Levels.COUNT * 3)
        .. " · " .. string.format(L["map_page"], pageIndex, pages))

    local w, h = CFG.map, CFG.map
    for i = 1, 9 do
        local a, b = def.nodes[i], def.nodes[i + 1]
        local x1, y1, x2, y2 = a[1] * w, a[2] * h, b[1] * w, b[2] * h
        local dx, dy = x2 - x1, y2 - y1
        local line = self._campaignPaths[i]
        line:ClearAllPoints()
        line:SetSize(math.sqrt(dx * dx + dy * dy), 2)
        line:SetPoint("CENTER", self._campaignMapArea, "TOPLEFT", (x1 + x2) * 0.5, -(y1 + y2) * 0.5)
        line:SetRotation(math.atan2(-dy, dx))
        line:Show()
    end
    for i = 1, 10 do
        local node, pos = self._campaignNodes[i], def.nodes[i]
        local level = first + i - 1
        node:ClearAllPoints()
        node:SetPoint("CENTER", self._campaignMapArea, "TOPLEFT", pos[1] * w, -pos[2] * h)
        node._level = level
        local unlocked = level <= Levels.COUNT and CP.IsLevelUnlocked(progress, level, { levelCount = Levels.COUNT })
        local stars = CP.GetStars(progress, level)
        node._locked = not unlocked
        node._numFS:SetText(tostring(level))
        if not unlocked then
            node._bg:SetVertexColor(0.08, 0.08, 0.11, 0.95)
            node._ring:SetVertexColor(0.28, 0.28, 0.33, 1)
            node._numFS:SetTextColor(0.45, 0.45, 0.50)
        elseif level == math.min(progress.currentLevel or 1, Levels.COUNT) then
            node._bg:SetVertexColor(0.18, 0.12, 0.03, 0.98)
            node._ring:SetVertexColor(1, 0.82, 0.22, 1)
            node._numFS:SetTextColor(1, 0.92, 0.44)
        else
            node._bg:SetVertexColor(0.08, 0.17, 0.32, 0.94)
            node._ring:SetVertexColor(0.35, 0.65, 1, 0.9)
            node._numFS:SetTextColor(0.83, 0.91, 1)
        end
        for starIndex = 1, 3 do
            local star = node._starTexs[starIndex]
            if unlocked and starIndex <= stars then
                star:SetVertexColor(1.00, 0.82, 0.00, 1)
            elseif unlocked then
                star:SetVertexColor(0.45, 0.45, 0.48, 0.72)
            else
                star:SetVertexColor(0.28, 0.28, 0.33, 0.72)
            end
        end
        node:Show()
    end
    if self._campaignPrev then
        if pageIndex <= 1 then self._campaignPrev:Disable() else self._campaignPrev:Enable() end
    end
    if self._campaignNext then
        if pageIndex >= pages then self._campaignNext:Disable() else self._campaignNext:Enable() end
    end
end

-- ============================================================
-- ZUSTÄNDE
-- ============================================================
--- Zeigt, was in der Halle zu sehen ist: "idle" (Logo), "play" (Feld und Schilder), beides mit Arkanistin, sonst nichts.
function R:_ShowScene(scene)
    if self._logoTex then self._logoTex:SetShown(scene == "idle") end
    self._gridHolder:SetShown(scene == "play")
    self._hud:SetShown(scene == "play")
    self._figureFrame:SetShown(scene ~= nil)
    _resultGuard:Cancel()
end

function R:_SetStartBtnStatus()
    if not self._startBtn then return end
    local L = self:_Loc()
    if self.state == "PLAYING" or self.state == "MENU" or self.state == "MAP" then
        local gs=ArcadiaNexus.BS_Engine and ArcadiaNexus.BS_Engine.gameState
        self._startBtn:SetLabel(gs and gs.mode=="shot" and L.btn_save_exit or L["btn_exit"])
    else
        self._startBtn:SetLabel(L["btn_start"])
    end
    self._startBtn:Show()
end

function R:_OnStartClicked()
    if self.state == "PLAYING" then
        local E = ArcadiaNexus.BS_Engine
        if E then E:StopGame() end
        return
    end
    if self.state == "MENU" then
        self:EnterIdleState()
        return
    end
    if self.state == "MAP" then
        local E = ArcadiaNexus.BS_Engine
        if E then E:StopGame() end
        return
    end
    local S = ArcadiaNexus.BS_Settings
    local mode = (S and S:Get("mode")) or "endless"
    self._lastMode = mode
    self._lastDiff = (S and S:Get("difficulty")) or "easy"
    if mode == "shot" then
        self:EnterSlotMenu()
        return
    end
    local E = ArcadiaNexus.BS_Engine
    if E then
        E:StartGame({ playMode = mode, difficulty = self._lastDiff, mode = "new" })
    end
end

function R:EnterSlotMenu()
    self.state = "MENU"
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self:_ShowScene(nil)
    self:_HideCampaignMap()
    self:_SetStartBtnStatus()
    self:_SetHead(nil, self:_Loc()["hint_select_slot"])
    if self._slotMenu then self._slotMenu:Show() end
end

function R:_RefreshRuleControls(locked)
    for _,dd in ipairs({self._modeDropdown,self._diffDropdown}) do
        dd:RefreshDisplay(); dd:SetEnabled(not locked)
    end
    if self._modeAnchor then self._modeAnchor:Show() end
    if self._diffAnchor then self._diffAnchor:Show() end
end

function R:OnGameStarted(gs)
    self._resultState = nil
    self.state = "PLAYING"
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    if self._slotMenu then self._slotMenu:Hide() end
    self:_HideCampaignMap()
    self:_ReleaseBoard()
    self:_ShowScene("play")
    self:_SetStartBtnStatus()
    self:_RefreshRuleControls(true)
    self:_ResetMood()
    self._aimAngle = gs.aimAngle or self._aimAngle
    self._dragonSeen = gs.shot and #(gs.shot.dragonRemoved or {}) or 0
    self:SyncBoard(gs)
    self:UpdateHUD(gs)
end

local function ResultLines(gs, L)
    local lines = {
        string.format(L["result_shots"] or "Shots: %d", gs.shotsUsed or 0),
        string.format(L["result_combo"] or "Combo x%d", gs.stats.maxCombo or 1),
        string.format(L["result_drop"] or "Drop %d", gs.stats.maxDrop or 0),
    }
    if gs.mode == "shot" then
        table.insert(lines, 1, string.format(L["result_level"] or "Level %d", gs.levelIndex or 1))
    end
    return lines
end

--- Ergebnisdialog etwas später, damit man den letzten Treffer und die Arkanistin sieht. Gebucht hat die Engine schon.
--- Beendet der Spieler den Lauf selbst, kommt er sofort.
function R:_ShowResult(gs, opts)
    self._endMood = opts.result == "WIN" and "cheer" or "shocked"
    self:_UpdateMood()
    local function Show()
        if R._resultState == gs then ArcadiaNexus.UI.ShowArcadeResult(R._fieldFrame, opts) end
    end
    _resultGuard:Cancel()
    if gs.reason == "exit" or gs.reason == "hide" or gs.reason == "restart" then
        Show()
    else
        _resultGuard:AfterHold(CFG.result_t, function() return ArcadiaNexus.BS_Engine:DialogOpen() end, Show)
    end
end

function R:ShowLevelWin(gs, isNew)
    local L = self:_Loc()
    local UI = ArcadiaNexus.UI
    local E = ArcadiaNexus.BS_Engine
    self._resultState=gs
    self:_ShowResult(gs, {
        isCurrent=function() return self._resultState==gs end,
        title = L["result_level_win_title"],
        titleColor = { 0.3, 1, 0.3 },
        score = gs.score,
        gameId = GAME_ID,
        difficulty = ArcadiaNexus.BS_Logic.ScoreKey(gs.mode, gs.difficulty),
        result = "WIN",
        hideHighscore = gs.mode=="shot",
        newHighscore = isNew,
        xp = gs.resultPayload and gs.resultPayload.awardedXP or 0,
        gold = gs.resultPayload and gs.resultPayload.awardedGold or 0,
        lines = ResultLines(gs, L),
        L = L,
        buttons = UI.ResultDialogButtons.Campaign(L,
            function() if self._resultState==gs and E then E:ContinueToNextLevel() end end,
            function() if self._resultState==gs and E then E:OpenCampaignMap(E.activeSlot, (gs.levelIndex or 1) + 1) end end,
            function() if self._resultState==gs and E then E:RetryLevel() end end,
            function() if self._resultState==gs and E then E:StopGame() end end
        ),
    })
end

function R:ShowFinalWin(gs, isNew)
    local L = self:_Loc()
    local UI = ArcadiaNexus.UI
    local E = ArcadiaNexus.BS_Engine
    self._resultState=gs
    self:_ShowResult(gs, {
        isCurrent=function() return self._resultState==gs end,
        title = L["result_final_win_title"],
        titleColor = { 1, 0.84, 0 },
        score = gs.score,
        gameId = GAME_ID,
        difficulty = ArcadiaNexus.BS_Logic.ScoreKey(gs.mode, gs.difficulty),
        result = "WIN",
        hideHighscore = gs.mode=="shot",
        newHighscore = isNew,
        xp = gs.resultPayload and gs.resultPayload.awardedXP or 0,
        gold = gs.resultPayload and gs.resultPayload.awardedGold or 0,
        lines = ResultLines(gs, L),
        L = L,
        buttons = UI.ResultDialogButtons.Campaign(L, nil,
            function() if self._resultState==gs and E then E:OpenCampaignMap(E.activeSlot, gs.levelIndex or 1) end end,
            function() if self._resultState==gs and E then E:RetryLevel() end end,
            function() if self._resultState==gs and E then E:StopGame() end end
        ),
    })
end

function R:ShowArcadeWin(gs, isNew)
    local L = self:_Loc()
    local E = ArcadiaNexus.BS_Engine
    self._resultState=gs
    self:_ShowResult(gs, {
        isCurrent=function() return self._resultState==gs end,
        title = L["result_level_win_title"],
        titleColor = { 0.3, 1, 0.3 },
        score = gs.score,
        gameId = GAME_ID,
        difficulty = ArcadiaNexus.BS_Logic.ScoreKey(gs.mode, gs.difficulty),
        result = "WIN",
        hideHighscore = gs.mode=="shot",
        newHighscore = isNew,
        xp = gs.resultPayload and gs.resultPayload.awardedXP or 0,
        gold = gs.resultPayload and gs.resultPayload.awardedGold or 0,
        lines = ResultLines(gs, L),
        L = L,
        onRetry = function()
            if self._resultState~=gs then return end
            if E then
                E:StartGame({ playMode = gs.mode, difficulty = gs.difficulty, mode = "new" })
            end
        end,
        onExit = function() if self._resultState==gs and E then E:StopGame() end end,
    })
end

function R:ShowLoss(gs, isNew)
    local L = self:_Loc()
    local UI = ArcadiaNexus.UI
    local E = ArcadiaNexus.BS_Engine
    local title = L["result_loss_title"]
    if gs.mode == "time" and (gs.timeLeft or 1) <= 0 then
        title = L["result_time_title"]
    end
    local neutral=gs.reason=="exit" or gs.reason=="hide" or gs.reason=="restart"
    if neutral then title=L.result_ended end
    self._resultState=gs
    self:_ShowResult(gs, {
        isCurrent=function() return self._resultState==gs end,
        title = title,
        titleColor = neutral and {0.9,0.8,0.6} or { 1, 0.3, 0.3 },
        score = gs.score,
        gameId = GAME_ID,
        difficulty = ArcadiaNexus.BS_Logic.ScoreKey(gs.mode, gs.difficulty),
        result = "LOSS",
        hideHighscore = gs.mode=="shot",
        newHighscore = isNew,
        xp = gs.resultPayload and gs.resultPayload.awardedXP or 0,
        gold = gs.resultPayload and gs.resultPayload.awardedGold or 0,
        lines = ResultLines(gs, L),
        L = L,
        buttons = (gs.mode == "shot") and UI.ResultDialogButtons.Campaign(L, nil,
            function() if self._resultState==gs and E then E:OpenCampaignMap(E.activeSlot, gs.levelIndex or 1) end end,
            function()
                if self._resultState~=gs or not E then return end
                E:StartGame({
                    playMode = gs.mode, difficulty = gs.difficulty, mode = "new",
                    levelIndex = gs.levelIndex or 1, slot = E.activeSlot,
                    preserveProgress = true,
                })
            end,
            function() if self._resultState==gs and E then E:StopGame() end end
        ) or nil,
        onRetry = (gs.mode ~= "shot") and function()
            if self._resultState~=gs then return end
            if E then
                E:StartGame({
                    playMode = gs.mode, difficulty = gs.difficulty, mode = "new",
                    levelIndex = gs.levelIndex or 1, slot = E.activeSlot,
                })
            end
        end or nil,
        onExit = (gs.mode ~= "shot") and function()
            if self._resultState==gs and E then E:StopGame() end
        end or nil,
    })
end

function R:EnterIdleState()
    self._resultState = nil
    self.state = "IDLE"
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self:_ReleaseBoard()
    self:_ShowScene("idle")
    self:_ResetMood()
    if self._slotMenu then self._slotMenu:Hide() end
    self:_HideCampaignMap()
    self:_SetStartBtnStatus()
    self:_RefreshRuleControls(false)
    self:_SetHead(nil, self:_Loc()["hint_idle"])
end

ArcadiaNexus.RegisterGame({ save = { slots = 3 }, slash = { "/bubbleshooter", "/bshooter", "/arcanebarrage", "/abarrage" },
    id        = GAME_ID,
    label     = "Arcane Barrage",
    renderer  = "BS_Renderer",
    engine    = "BS_Engine",
    container = "_bsContainer",
    category  = "ARCADE",
    matchSeats = 0,
    logo      = "Interface\\AddOns\\ArcadiaNexus\\Games\\BubbleShooter\\assets\\ab_logo",
    xp        = 12,
    -- Gamepad (Roadmap 1.5, 6.6.6): Links/Rechts halten dreht die Kanone, Kreuz schießt. Joker-Farbwahl (Kugel auf
    -- dem Brett anklicken) läuft über den Fokusrahmen.
    input = {
        actions = {
            { id = "AIM_LEFT",  key = "AIM_LEFT",  pad = "PADDLEFT",  hold = true, labelKey = "pad_action_aim_left" },
            { id = "AIM_RIGHT", key = "AIM_RIGHT", pad = "PADDRIGHT", hold = true, labelKey = "pad_action_aim_right" },
            { id = "FIRE",      key = "FIRE",      pad = "PAD1",      labelKey = "pad_action_fire" },
        },
        send = function(key, down)
            local R = ArcadiaNexus.BS_Renderer
            if key == "AIM_LEFT" then R:PadAim(-1, down)
            elseif key == "AIM_RIGHT" then R:PadAim(1, down)
            elseif key == "FIRE" and down then
                ArcadiaNexus.BS_Engine:Fire() -- prüft selbst state == "AIMING"
            end
        end,
        focus = {
            -- Spielfeld = Schuss-Klickfläche (OnMouseUp), kein Ziel; sonst lag der Rahmen um die Kampagnenkarte.
            exclude = function(f) return f == ArcadiaNexus.BS_Renderer._fieldFrame end,
            when = function()
                local E = ArcadiaNexus.BS_Engine
                return E.state == "AIMING" and E.gameState ~= nil and E.gameState.pendingPower == "joker"
            end,
        },
    },
})

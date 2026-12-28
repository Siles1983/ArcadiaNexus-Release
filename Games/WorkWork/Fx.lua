local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/Fx.lua
-- Effekte von „Arbeit, Arbeit!“ (02 §7): Funken, schwebende Zahlen, fliegende Werkstücke, Münzen und Tweens.
-- Alle Objekte kommen aus Pools mit festen Obergrenzen (keine neuen Objekte über dem Höchststand); ein einziger
-- GameLoop.Animate-Treiber läuft nur, solange ein Effekt aktiv ist. Fx liest nur, was der Renderer übergibt, und ändert
-- nie den Spielzustand (Logik und Effekt getrennt). Koordinaten: oben links der Effektfläche, y nach unten.

local Fx = {}
ArcadiaNexus.WW_Fx = Fx

Fx.reduced, Fx.particles = false, true

local active = {}
local pools, busy, order = {}, {}, {}
local LIMIT = {}

local function Ease(p) return 1 - (1 - p) * (1 - p) end

--- Effektflächen: frame (Funken, Münzen, Werkstücke) und textFrame (Zahlen); beide auf der Partikelebene unter dem HUD.
function Fx:Init(parent, cfg, fxLevel, textLevel)
    self.cfg = cfg
    local fx = CreateFrame("Frame", nil, parent)
    fx:SetAllPoints(parent)
    fx:SetFrameLevel(fxLevel)
    fx:EnableMouse(false)
    local text = CreateFrame("Frame", nil, parent)
    text:SetAllPoints(parent)
    text:SetFrameLevel(textLevel)
    text:EnableMouse(false)
    self.frame, self.textFrame = fx, text
    for _, kind in ipairs({ "spark", "float", "piece", "coin" }) do
        pools[kind], busy[kind], order[kind] = {}, {}, {}
    end
    self:SetOptions(false, true)
end

function Fx:SetOptions(reduced, particles)
    self.reduced = reduced == true
    self.particles = particles ~= false
    local c = self.cfg
    LIMIT.spark = self.reduced and c.max_sparks_reduced or c.max_sparks
    LIMIT.coin = self.reduced and c.max_coins_reduced or c.max_coins
    LIMIT.float = c.max_floats
    LIMIT.piece = c.max_pieces
end

-- ── Pools ────────────────────────────────────────────────────
local function Make(kind)
    local obj
    if kind == "float" then
        obj = Fx.textFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        obj:SetShadowOffset(1, -1)
        obj:SetShadowColor(0, 0, 0, 1)
    else
        obj = Fx.frame:CreateTexture(nil, "OVERLAY", nil, kind == "spark" and 4 or 2)
        if kind == "spark" then
            obj:SetTexture(Fx.cfg.media.spark)
            obj:SetBlendMode("ADD")
        end
    end
    obj.kind = kind
    return obj
end

local function Release(obj)
    if not obj or not busy[obj.kind][obj] then return end
    busy[obj.kind][obj] = nil
    obj:Hide()
    local list = order[obj.kind]
    for i, o in ipairs(list) do if o == obj then table.remove(list, i); break end end
    table.insert(pools[obj.kind], obj)
end

--- Objekt holen; am Limit wird das älteste laufende übernommen. Die Grenze gilt für die laufenden Objekte, auch wenn
--- die Freiliste noch Objekte aus einem größeren Limit hat (Moduswechsel, Audit A-12).
local function Acquire(kind)
    while #order[kind] >= LIMIT[kind] do
        local old = order[kind][1]
        for _, e in ipairs(active) do if e.obj == old then e.dead = true end end
        Release(old)
    end
    local obj = table.remove(pools[kind]) or Make(kind)
    busy[kind][obj] = true
    order[kind][#order[kind] + 1] = obj
    obj:ClearAllPoints()
    obj:SetAlpha(1)
    return obj
end

-- ── Treiber ──────────────────────────────────────────────────
local function Finish(e)
    if e.finish then e.finish(e) end
    if e.obj then Release(e.obj) end
end

local function Tick(dt)
    local i = 1
    while i <= #active do
        local e = active[i]
        if e.dead then
            table.remove(active, i)
        else
            e.t = e.t + dt
            local t = e.t - (e.delay or 0)
            if t >= e.dur then
                table.remove(active, i)
                if e.step then e.step(1, e) end
                Finish(e)
            else
                if t >= 0 then
                    if e.obj and not e.shown then e.obj:Show(); e.shown = true end
                    if e.step then e.step(e.dur > 0 and t / e.dur or 1, e) end
                end
                i = i + 1
            end
        end
    end
    return #active > 0
end

local function Start(e)
    e.t = 0
    active[#active + 1] = e
    if e.obj then e.obj:Hide() end
    ArcadiaNexus.GameLoop.Animate(Fx.frame, Tick)
    return e
end

function Fx:Dur(d) return self.reduced and d * 0.5 or d end

local function Place(obj, frame, x, y)
    obj:ClearAllPoints()
    obj:SetPoint("CENTER", frame, "TOPLEFT", x, -y)
end

--- Allgemeiner Tween: step(p) mit p 0…1 (geglättet); finish am Ende oder beim Abbruch (setzt den Endzustand).
function Fx:Tween(dur, step, finish, delay)
    return Start({ dur = self:Dur(dur), delay = delay or 0, step = function(p) step(Ease(p)) end, finish = finish })
end

--- Ablauf fester Dauer: step(t) mit der vergangenen Zeit in Sekunden, am Ende und beim Abbruch step(dur), dann finish.
--- Zum vorzeitigen Ersetzen `dead` am zurückgegebenen Eintrag setzen, dann folgt weder step noch finish.
function Fx:Timeline(dur, step, finish)
    return Start({ dur = dur, step = function(p) step(p * dur) end, finish = finish })
end

--- Funken am Punkt (x, y) (nur mit Partikeln). n wird bei reduzierter Bewegung auf 1 gekürzt.
function Fx:Sparks(x, y, n, color)
    if not self.particles then return end
    local cfg = self.cfg
    color = color or cfg.c_spark
    if self.reduced then n = math.min(n, 1) end
    for _ = 1, n do
        local s = Acquire("spark")
        local ang = math.pi * (1.05 + 0.9 * math.random())   -- nach oben gefächert
        local dist = cfg.spark_travel * (0.5 + 0.5 * math.random()) * (self.reduced and 0.4 or 1)
        local dx, dy = math.cos(ang) * dist, math.sin(ang) * dist
        local size = cfg.spark_size * (0.6 + 0.6 * math.random())
        s:SetSize(size, size)
        s:SetVertexColor(color[1], color[2], color[3])
        Start({ obj = s, dur = cfg.t_spark, step = function(p)
            local q = Ease(p)
            Place(s, Fx.frame, x + dx * q, y + dy * q + 18 * p * p)
            s:SetAlpha(1 - p)
        end })
    end
end

--- Schwebende Zahl über (x, y).
function Fx:Float(text, x, y, color, font)
    local cfg = self.cfg
    local f = Acquire("float")
    f:SetFontObject(font or "GameFontNormalLarge")
    f:SetText(text)
    color = color or cfg.c_gold
    f:SetTextColor(color[1], color[2], color[3])
    local rise = self.reduced and 0 or cfg.float_rise
    return Start({ obj = f, dur = self:Dur(cfg.t_float), step = function(p)
        Place(f, Fx.textFrame, x, y - rise * Ease(p))
        f:SetAlpha(p < 0.6 and 1 or (1 - (p - 0.6) / 0.4))
    end })
end

--- Werkstück: Gegenstandssymbol fliegt im Bogen von (x0, y0) zur Kiste (x1, y1); ohne Bogen bei reduzierter Bewegung.
function Fx:Piece(icon, x0, y0, x1, y1)
    local cfg = self.cfg
    local t = Acquire("piece")
    t:SetTexture("Interface\\Icons\\" .. icon)
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t:SetSize(26, 26)
    local arc = self.reduced and 0 or 70
    return Start({ obj = t, dur = cfg.t_piece, step = function(p)
        local q = Ease(p)
        if self.reduced then
            Place(t, Fx.frame, x1, y1)
            t:SetAlpha(p < 0.7 and 1 or (1 - (p - 0.7) / 0.3))
        else
            Place(t, Fx.frame, x0 + (x1 - x0) * q, y0 + (y1 - y0) * q - arc * 4 * q * (1 - q))
            local s = 26 * (1 - 0.35 * p)
            t:SetSize(s, s)
            t:SetAlpha(p < 0.85 and 1 or (1 - (p - 0.85) / 0.15))
        end
    end })
end

--- Münzen springen von (x, y) auf und fallen (Kauf).
function Fx:Coins(x, y, n)
    if not self.particles then return end
    local cfg = self.cfg
    n = math.min(n, LIMIT.coin)
    for k = 1, n do
        local c = Acquire("coin")
        c:SetTexture(cfg.coin_icon)
        c:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        c:SetSize(cfg.coin_size, cfg.coin_size)
        local dx = (math.random() - 0.5) * 70
        local up = self.reduced and 0 or (30 + 30 * math.random())
        Start({ obj = c, dur = cfg.t_coin, delay = (k - 1) * 0.03, step = function(p)
            Place(c, Fx.frame, x + dx * p, y - up * 4 * p * (1 - p) + 20 * p)
            c:SetAlpha(p < 0.7 and 1 or (1 - (p - 0.7) / 0.3))
        end })
    end
end

--- Alle Effekte sofort beenden; Tweens setzen ihren Endzustand, alle Pool-Objekte sind danach versteckt.
function Fx:CancelAll()
    local list = active
    active = {}
    for _, e in ipairs(list) do
        if not e.dead then
            if not e.obj and e.step then e.step(1, e) end
            Finish(e)
        end
    end
    for _, set in pairs(busy) do
        for obj in pairs(set) do Release(obj) end
    end
    if self.frame then ArcadiaNexus.GameLoop.StopAnimation(self.frame) end
end

function Fx:ActiveCount() return #active end

--- Anzahl erzeugter Objekte je Art (Tests: Pools wachsen nie über ihre Grenze).
function Fx:PoolSizes()
    local out = {}
    for kind, free in pairs(pools) do
        local n = #free
        for _ in pairs(busy[kind]) do n = n + 1 end
        out[kind] = n
    end
    return out
end

function Fx:Limit(kind) return LIMIT[kind] end

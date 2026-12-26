local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/Fx.lua
-- Effekte von Rune Puzzle (02 §6.5): Glüh-Quads, Funken, Geisterkacheln, Schwebetexte und Tweens. Alles liegt über der
-- Tafel; die Tafel selbst zeigt immer den echten Zustand. Ein einziger GameLoop.Animate-Treiber läuft nur, solange ein
-- Effekt aktiv ist. Objekte kommen aus High-Water-Pools und werden nie verworfen. Fx ändert keinen Spielzustand.

local Fx = {}
ArcadiaNexus.RP_Fx = Fx

Fx.reduced, Fx.particles = false, true

local active = {}      -- laufende Effekte { t, dur, delay, step(p, e), finish(e), obj, pool }
local pools = { glow = {}, spark = {}, ghost = {}, float = {} }
local busy = { glow = {}, spark = {}, ghost = {}, float = {} }
local sparkOrder = {}  -- Reihenfolge belegter Funken (älteste zuerst, für das Recycling)

local function Ease(p) return 1 - (1 - p) * (1 - p) end

--- Effektebenen anlegen: fxFrame (über den Kacheln) und textFrame (Schwebetexte, über dem HUD).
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
end

function Fx:SetOptions(reduced, particles)
    self.reduced = reduced == true
    self.particles = particles ~= false
end

--- Dauer unter reduzierter Bewegung (halbe Zeit, 02 §6.5).
function Fx:Dur(d)
    return self.reduced and d * (self.cfg.reduced_factor or 0.5) or d
end

-- ── Pools ────────────────────────────────────────────────────
local function Make(kind)
    local cfg, obj = Fx.cfg, nil
    if kind == "glow" then
        obj = Fx.frame:CreateTexture(nil, "OVERLAY", nil, 2)
        obj:SetTexture(cfg.media.glow)
        obj:SetBlendMode("ADD")
    elseif kind == "spark" then
        obj = Fx.frame:CreateTexture(nil, "OVERLAY", nil, 4)
        obj:SetTexture(cfg.media.spark)
        obj:SetBlendMode("ADD")
    elseif kind == "ghost" then
        obj = Fx.frame:CreateTexture(nil, "ARTWORK", nil, 1)
        obj:SetTexture(cfg.media.tile)
        obj.rim = Fx.frame:CreateTexture(nil, "ARTWORK", nil, 2)
        obj.rim:SetTexture(cfg.media.rim)
        obj.rim:SetAllPoints(obj)
    else
        obj = Fx.textFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        obj:SetShadowOffset(1, -1)
        obj:SetShadowColor(0, 0, 0, 1)
    end
    obj.kind = kind
    return obj
end

local function Hide(obj)
    obj:Hide()
    if obj.rim then obj.rim:Hide() end
end

local function Show(obj)
    obj:Show()
    if obj.rim then obj.rim:Show() end
end

local function Acquire(kind)
    local free = pools[kind]
    local obj = table.remove(free)
    if not obj then
        if kind == "spark" and #sparkOrder >= (Fx.cfg.spark_max or 64) then
            -- Höchstens spark_max Funken: den ältesten laufenden Funken übernehmen.
            obj = table.remove(sparkOrder, 1)
            for _, e in ipairs(active) do if e.obj == obj then e.dead = true end end
            busy.spark[obj] = nil
        else
            obj = Make(kind)
        end
    end
    busy[kind][obj] = true
    if kind == "spark" then sparkOrder[#sparkOrder + 1] = obj end
    obj:ClearAllPoints()
    return obj
end

local function Release(obj)
    if not obj or not busy[obj.kind][obj] then return end
    busy[obj.kind][obj] = nil
    Hide(obj)
    if obj.kind == "spark" then
        for i, s in ipairs(sparkOrder) do if s == obj then table.remove(sparkOrder, i); break end end
    end
    table.insert(pools[obj.kind], obj)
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
                    if e.obj and not e.shown then Show(e.obj); e.shown = true end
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
    if e.obj then Hide(e.obj) end
    ArcadiaNexus.GameLoop.Animate(Fx.frame, Tick)
    return e
end

--- Allgemeiner Tween: step(p) mit p 0…1 (geglättet), finish am Ende oder beim Abbruch (setzt den Endzustand).
function Fx:Tween(dur, step, finish, delay)
    return Start({ dur = self:Dur(dur), delay = delay and self:Dur(delay) or 0,
        step = function(p) step(Ease(p)) end, finish = finish })
end

--- Glühen bei (x, y): Größe von s0 nach s1, Alpha 1 → 0, eingefärbt, additiv.
function Fx:Glow(x, y, s0, s1, color, dur, delay, alpha)
    local g = Acquire("glow")
    g:SetPoint("CENTER", self.frame, "CENTER", x, y)
    g:SetVertexColor(color[1], color[2], color[3])
    local a0 = alpha or self.cfg.glow_alpha or 0.55
    local grow = not self.reduced
    return Start({ obj = g, dur = self:Dur(dur), delay = delay and self:Dur(delay) or 0, step = function(p)
        local s = grow and (s0 + (s1 - s0) * Ease(p)) or s0
        g:SetSize(s, s)
        g:SetAlpha(a0 * (1 - p))
    end })
end

--- Geisterkachel: Kopie einer aufgelösten Kachel, wächst leicht und verblasst.
function Fx:Ghost(x, y, size, color, dur, delay)
    local g = Acquire("ghost")
    g:SetPoint("CENTER", self.frame, "CENTER", x, y)
    g:SetVertexColor(color[1], color[2], color[3])
    local grow = not self.reduced
    return Start({ obj = g, dur = self:Dur(dur), delay = delay and self:Dur(delay) or 0, step = function(p)
        local s = grow and size * (1 + 0.25 * Ease(p)) or size
        g:SetSize(s, s)
        g:SetAlpha(1 - p)
        g.rim:SetAlpha(1 - p)
    end })
end

--- n Funken von (x, y) in zufällige Richtungen (nur mit Partikeln und ohne reduzierte Bewegung).
function Fx:Burst(x, y, color, n, dur, delay)
    if not self.particles or self.reduced then return end
    local cfg = self.cfg
    for _ = 1, n do
        local s = Acquire("spark")
        local ang = math.random() * 2 * math.pi
        local dist = cfg.spark_travel * (0.6 + 0.4 * math.random())
        local dx, dy = math.cos(ang) * dist, math.sin(ang) * dist
        local size = cfg.spark_size * (0.7 + 0.5 * math.random())
        s:SetSize(size, size)
        s:SetVertexColor(color[1], color[2], color[3])
        Start({ obj = s, dur = dur, delay = delay or 0, step = function(p)
            local e = Ease(p)
            s:ClearAllPoints()
            s:SetPoint("CENTER", self.frame, "CENTER", x + dx * e, y + dy * e)
            s:SetAlpha(1 - p)
        end })
    end
end

--- Schwebetext, steigt auf und verblasst.
function Fx:Float(text, x, y, color, dur, delay, font)
    local f = Acquire("float")
    f:SetFontObject(font or "GameFontNormalLarge")
    f:SetText(text)
    f:SetTextColor(color[1], color[2], color[3])
    local rise = self.reduced and 0 or self.cfg.float_rise
    return Start({ obj = f, dur = self:Dur(dur), delay = delay and self:Dur(delay) or 0, step = function(p)
        f:ClearAllPoints()
        f:SetPoint("CENTER", self.textFrame, "CENTER", x, y + rise * Ease(p))
        f:SetAlpha(p < 0.6 and 1 or (1 - (p - 0.6) / 0.4))
    end })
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

--- Anzahl erzeugter Objekte je Art (Tests: kein Wachstum über den Höchststand).
function Fx:PoolSizes()
    local out = {}
    for kind, free in pairs(pools) do
        local n = #free
        for _ in pairs(busy[kind]) do n = n + 1 end
        out[kind] = n
    end
    return out
end

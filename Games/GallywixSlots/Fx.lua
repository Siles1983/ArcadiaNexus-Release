local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Fx.lua
-- Effekte von „Gallywix - Fistful of Fortune“ (02 §8.1, GDD §11): Funken, Rauch, Explosionen, Münzregen,
-- Linienstrahlen, Strahlenkranz, Blende, Wackeln. Reine Darstellung: kein Spielzustand, kein Engine-Aufruf.
-- Kein eigener Loop: der Renderer ruft Update(dt) aus seinem einzigen Animations-Loop. Alle Texturen entstehen
-- einmal beim Aufbau (Pools mit Obergrenzen: Münzen 60, Funken 40, Rauch 8, Explosionen 9, Strahlen 5).
-- Reduzierte Bewegung (`reduced`): kein Wackeln, keine Partikel; Blenden, Strahlen und Kranz bleiben kurz sichtbar.
-- Koordinaten: Design-Punkte der Szene, links oben (wie Config.lua).

local Fx = {}
ArcadiaNexus.GWS_Fx = Fx
Fx.__index = Fx

local POOL = { coin = 60, spark = 40, smoke = 8, boom = 9, beam = 5 }
-- Flipbooks: Spalten, Zeilen, Bilder
local BOOK = { spark = { 4, 4, 16 }, smoke = { 4, 4, 16 }, boom = { 4, 4, 16 }, coin = { 8, 1, 8 } }

local function Frame(tex, kind, i)
    local b = BOOK[kind]
    local c, r = (i - 1) % b[1], math.floor((i - 1) / b[1])
    tex:SetTexCoord(c / b[1], (c + 1) / b[1], r / b[2], (r + 1) / b[2])
end

--- host = Frame der Effektebene (Ebene 8), shakeTarget = Frame, der beim Wackeln versetzt wird (mit seinem Anker).
function Fx.New(host, cfg, shakeTarget)
    local self = setmetatable({ cfg = cfg, host = host, live = {}, pools = {}, reduced = false }, Fx)
    local M = cfg.media
    local files = { coin = M.fx_coin, spark = M.fx_spark, smoke = M.fx_smoke, boom = M.fx_explosion, beam = M.fx_beam }
    for kind, n in pairs(POOL) do
        local list = {}
        for i = 1, n do
            local t = host:CreateTexture(nil, kind == "smoke" and "ARTWORK" or "OVERLAY")
            t:SetTexture(files[kind])
            if kind == "spark" or kind == "beam" then t:SetBlendMode("ADD") end
            t:Hide()
            list[i] = t
        end
        self.pools[kind] = list
    end
    self.rays = host:CreateTexture(nil, "BACKGROUND")
    self.rays:SetTexture(M.fx_rays)
    self.rays:SetBlendMode("ADD")
    self.rays:Hide()
    self.flash = host:CreateTexture(nil, "OVERLAY", nil, 7)
    self.flash:SetAllPoints(host)
    self.flash:SetColorTexture(1, 1, 1, 1)
    self.flash:Hide()
    self.shakeTarget = shakeTarget
    return self
end

function Fx:SetReduced(on) self.reduced = on == true end

local function Take(self, kind)
    for _, t in ipairs(self.pools[kind]) do
        if not t._busy then
            t._busy = true
            return t
        end
    end
end

local function Place(self, t, x, y, size)
    t:ClearAllPoints()
    t:SetSize(size, size)
    t:SetPoint("CENTER", self.host, "TOPLEFT", x, -y)
end

local function Add(self, e)
    self.live[#self.live + 1] = e
    return e
end

--- Funkenstoß an (x, y): n Funken mit Farbe col.
function Fx:Sparks(x, y, n, col)
    if self.reduced then return end
    local c = self.cfg
    col = col or c.spark_color
    for _ = 1, n do
        local t = Take(self, "spark")
        if not t then break end
        local a, v = math.random() * 2 * math.pi, c.spark_speed[1] + math.random() * c.spark_speed[2]
        t:SetVertexColor(col[1], col[2], col[3])
        Add(self, { kind = "spark", tex = t, x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v - 60,
            g = 260, life = 0.45 + math.random() * 0.3, t = 0, size = c.spark_size[1] + math.random() * c.spark_size[2] })
    end
end

--- Rauchwolke an (x, y).
function Fx:Smoke(x, y, size)
    if self.reduced then return end
    local t = Take(self, "smoke")
    if not t then return end
    Add(self, { kind = "smoke", tex = t, x = x, y = y, vx = (math.random() - 0.5) * 20, vy = -30, g = 0,
        life = 1.4, t = 0, size = size or 110, grow = 0.6 })
end

--- Explosion an (x, y) (Flipbook, auch bei reduzierter Bewegung, aber ohne Wackeln).
function Fx:Explosion(x, y, size)
    local t = Take(self, "boom")
    if not t then return end
    Add(self, { kind = "boom", tex = t, x = x, y = y, vx = 0, vy = 0, g = 0, life = 0.7, t = 0, size = size or 140 })
end

--- Münzregen: n Münzen fallen über der Breite [x0, x1] vom oberen Rand.
function Fx:Coins(n, x0, x1)
    if self.reduced then return end
    local size = self.cfg.coin_size
    for i = 1, n do
        local t = Take(self, "coin")
        if not t then break end
        Add(self, { kind = "coin", tex = t, x = x0 + math.random() * (x1 - x0), y = -10 - math.random() * 60,
            vx = (math.random() - 0.5) * 40, vy = 40 + math.random() * 80, g = 420, life = 2.2, t = -i * 0.012,
            size = size[1] + math.random() * size[2], spin = math.random() * 8 })
    end
end

--- Strahl über einer Linie von (x1, y1) nach (x2, y2), Farbe col, Dauer dur, Verzögerung delay.
function Fx:Beam(x1, y1, x2, y2, col, dur, delay)
    local t = Take(self, "beam")
    if not t then return end
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy) + 40
    t:ClearAllPoints()
    t:SetSize(len, self.cfg.beam_h)
    t:SetPoint("CENTER", self.host, "TOPLEFT", (x1 + x2) / 2, -(y1 + y2) / 2)
    t:SetRotation(-math.atan2(dy, dx))
    t:SetVertexColor(col[1], col[2], col[3])
    t:SetAlpha(0)
    t:Show()
    Add(self, { kind = "beam", tex = t, life = dur, t = -(delay or 0), fixed = true })
end

--- Strahlenkranz (Jackpot) um (x, y).
function Fx:Rays(x, y, size, dur)
    local t = self.rays
    Place(self, t, x, y, size)
    local c = self.cfg.jackpot_color
    t:SetVertexColor(c[1], c[2], c[3])
    t:SetAlpha(0)
    t:Show()
    self._raysE = Add(self, { kind = "rays", tex = t, life = dur, t = 0, fixed = true, rot = 0 })
end

--- Blende über die ganze Szene (r, g, b, Spitze a, Dauer).
function Fx:Flash(r, g, b, a, dur)
    self.flash:SetColorTexture(r, g, b, 1)
    self.flash:SetAlpha(a)
    self.flash:Show()
    Add(self, { kind = "flash", tex = self.flash, peak = a, life = dur, t = 0, fixed = true })
end

--- Wackeln des Gehäuses (Stärke in Punkten, Dauer).
function Fx:Shake(amp, dur)
    if self.reduced or not self.shakeTarget then return end
    self._shake = { amp = amp, life = dur, t = 0 }
end

local function Release(e)
    e.tex:Hide()
    e.tex._busy = nil
end

--- Ein Schritt; Rückgabe true, solange noch ein Effekt läuft.
function Fx:Update(dt)
    local live, keep = self.live, {}
    for _, e in ipairs(live) do
        e.t = e.t + dt
        local p = e.t / e.life
        if p >= 1 then
            if e.kind ~= "rays" and e.kind ~= "flash" then Release(e) else e.tex:Hide() end
        elseif e.t < 0 then
            keep[#keep + 1] = e
            if e.kind == "coin" then e.tex:Hide() end
        else
            keep[#keep + 1] = e
            local t = e.tex
            if e.kind == "beam" then
                t:SetAlpha(math.sin(p * math.pi) * 0.95)
            elseif e.kind == "rays" then
                e.rot = e.rot + dt * 0.6
                t:SetRotation(e.rot)
                t:SetAlpha(math.min(1, p * 5, (1 - p) * 3) * 0.9)
            elseif e.kind == "flash" then
                t:SetAlpha(e.peak * (1 - p))
            else
                e.vy = e.vy + (e.g or 0) * dt
                e.x, e.y = e.x + e.vx * dt, e.y + e.vy * dt
                local size = e.size * (1 + (e.grow or 0) * p)
                Place(self, t, e.x, e.y, size)
                if e.kind == "coin" then
                    Frame(t, "coin", 1 + math.floor(e.t * 12 + e.spin) % 8)
                    t:SetAlpha(math.min(1, (1 - p) * 4))
                else
                    Frame(t, e.kind, math.min(BOOK[e.kind][3], 1 + math.floor(p * BOOK[e.kind][3])))
                    t:SetAlpha(e.kind == "smoke" and (1 - p) * 0.8 or 1)
                end
                t:Show()
            end
        end
    end
    self.live = keep
    local sh = self._shake
    if sh then
        sh.t = sh.t + dt
        local p = sh.t / sh.life
        local x, y = 0, 0
        if p < 1 then
            local a = sh.amp * (1 - p)
            x, y = (math.random() - 0.5) * 2 * a, (math.random() - 0.5) * 2 * a
        else
            self._shake = nil
        end
        local f = self.shakeTarget
        f:ClearAllPoints()
        f:SetPoint("CENTER", f:GetParent(), "CENTER", x, y)
    end
    return #keep > 0 or self._shake ~= nil
end

--- Alles sofort beenden (Überspringen, Neuaufbau, Verlassen).
function Fx:Clear()
    for _, e in ipairs(self.live) do
        if e.kind ~= "rays" and e.kind ~= "flash" then Release(e) else e.tex:Hide() end
    end
    self.live = {}
    if self._shake then
        self._shake = nil
        local f = self.shakeTarget
        f:ClearAllPoints()
        f:SetPoint("CENTER", f:GetParent(), "CENTER", 0, 0)
    end
end

function Fx:Count(kind)
    local n = 0
    for _, e in ipairs(self.live) do if not kind or e.kind == kind then n = n + 1 end end
    return n
end

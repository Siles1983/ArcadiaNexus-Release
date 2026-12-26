local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Reels.lua
-- Walzen von „Gallywix - Fistful of Fortune“ (02 §8.1): je Walze ein beschnittener Rahmen mit 5 Symboltexturen
-- (3 sichtbar + 2 Puffer). Bonussymbole haben ein dunkles Feld dahinter, das mitläuft. Kein eigener Loop: der Renderer ruft Update(dt) aus seinem einzigen Animations-Loop.
-- Endbild = das Raster der Ansicht, exakt. Die Zwischensymbole kommen aus einem eigenen, kosmetischen Zufall
-- (kein Spiel-RNG, kein math.random). Ein Abbruch/Überspringen setzt sofort das Endbild.
--
-- Modell je Walze: unendliche Symbolliste list[n], Bildlage y (in Zellen). Symbol n liegt mit seiner Oberkante bei
-- (y − n) · Zelle unter der Fensteroberkante; in Ruhe ist y ganzzahlig Y und Zeile 1…3 = list[Y], list[Y−1], list[Y−2].
-- Die Symbole laufen nach unten (y wächst), neue kommen von oben.

local Reels = {}
ArcadiaNexus.GWS_Reels = Reels
Reels.__index = Reels

local floor = math.floor

--- Kosmetischer Zufall (Lehmer, eigener Zustand).
local function NextCosmetic(self, n)
    self._cs = (self._cs * 48271) % 2147483647
    return 1 + self._cs % n
end

--- host = Frame der Walzenebene; cfg = R.CFG; symFile(sym) = Texturpfad.
function Reels.New(host, cfg, symFile)
    local self = setmetatable({ cfg = cfg, symFile = symFile, reels = {}, active = false, _cs = 1234567 }, Reels)
    local rx, ry, cell, sym = cfg.reels[1], cfg.reels[2], cfg.cell, cfg.sym
    local step = cfg.reel_w + cfg.reel_gap
    for col = 1, 3 do
        local clip = CreateFrame("Frame", nil, host)
        clip:SetSize(cfg.reel_w, cfg.reels[4])
        clip:SetPoint("TOPLEFT", host, "TOPLEFT", rx + (col - 1) * step, -ry)
        clip:SetClipsChildren(true)
        local reel = { clip = clip, tex = {}, dark = {}, list = {}, y = 3, v = 0, state = "rest", col = col }
        for j = 1, 5 do
            local t = clip:CreateTexture(nil, "ARTWORK")
            t:SetSize(sym, sym)
            reel.tex[j] = t
            local dark = clip:CreateTexture(nil, "BACKGROUND")
            dark:SetTexture(cfg.media.cell_bonus)
            dark:SetSize(cell, cell)
            dark:Hide()
            reel.dark[j] = dark
        end
        self.reels[col] = reel
    end
    self._inset = (cell - sym) / 2
    return self
end

--- Maße aus dem CFG erneut anwenden (Dev-Layout-Editor); Symbole bleiben, gezeichnet wird an der jetzigen Lage.
function Reels:ApplyLayout()
    local cfg = self.cfg
    local rx, ry, step = cfg.reels[1], cfg.reels[2], cfg.reel_w + cfg.reel_gap
    for col, reel in ipairs(self.reels) do
        reel.clip:SetSize(cfg.reel_w, cfg.reels[4])
        reel.clip:SetPoint("TOPLEFT", reel.clip:GetParent(), "TOPLEFT", rx + (col - 1) * step, -ry)
        for j, t in ipairs(reel.tex) do
            t:SetSize(cfg.sym, cfg.sym)
            reel.dark[j]:SetSize(cfg.cell, cfg.cell)
        end
        self:_Draw(reel)
    end
    self._inset = (cfg.cell - cfg.sym) / 2
end

local function SymAt(self, reel, n)
    local s = reel.list[n]
    if not s then
        s = NextCosmetic(self, self.cfg.reel_symbols or 11)
        reel.list[n] = s
    end
    return s
end

--- Zeichnet eine Walze an ihrer Lage y.
function Reels:_Draw(reel)
    local cell, base = self.cfg.cell, floor(reel.y)
    for j = 1, 5 do
        local n = base + 2 - j          -- n = base+1 … base−3
        local t, dark = reel.tex[j], reel.dark[j]
        local top = (reel.y - n) * cell
        if top <= -cell or top >= self.cfg.reels[4] then
            t:Hide()
            dark:Hide()
        else
            local s = SymAt(self, reel, n)
            t:SetTexture(self.symFile(s))
            dark:SetShown(s >= self.cfg.bonus_from)
            dark:ClearAllPoints()
            dark:SetPoint("TOPLEFT", reel.clip, "TOPLEFT", 0, -top)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", reel.clip, "TOPLEFT", self._inset, -(top + self._inset))
            t:Show()
        end
    end
end

--- Ruhebild: Raster (pos = (Zeile − 1) · 3 + Walze) ohne Animation; nil = Walzen ohne Symbole.
function Reels:SetGrid(grid)
    self.active = false
    for col, reel in ipairs(self.reels) do
        reel.state, reel.v, reel.y, reel.list = "rest", 0, 3, {}
        if grid then
            reel.list[3], reel.list[2], reel.list[1] = grid[col], grid[3 + col], grid[6 + col]
            self:_Draw(reel)
        else
            for j, t in ipairs(reel.tex) do t:Hide(); reel.dark[j]:Hide() end
        end
    end
    self.grid = grid
end

--- Ein Feld im Ruhebild tauschen (Dynamit): pos = (Zeile − 1) · 3 + Walze.
function Reels:SetCell(pos, sym)
    local row, col = floor((pos - 1) / 3) + 1, (pos - 1) % 3 + 1
    local reel = self.reels[col]
    if reel.state ~= "rest" then return end
    reel.list[floor(reel.y) - row + 1] = sym
    self:_Draw(reel)
end

function Reels:IsActive() return self.active end

--- Walzenlauf auf `grid`. opts: { spin = Laufzeit bis Walze 1 stoppt, gap = Abstand der Stopps, land_min/land_max = Einrasten,
--- speed = Zellen/s, onStop(col), onDone() }.
function Reels:Spin(grid, opts)
    self.grid, self.opts, self.t, self.active = grid, opts, 0, true
    for col, reel in ipairs(self.reels) do
        reel.state, reel.v = "spin", 0
        reel.stopAt = opts.spin + (col - 1) * opts.gap
    end
end

--- Einrasten mit leichtem Überschwingen; Anfangssteigung = c1 + 3 (damit schließt die Landung ohne Ruck an).
local OVERSHOOT = 1.0
local function EaseOutBack(t)
    return 1 + (OVERSHOOT + 1) * (t - 1) ^ 3 + OVERSHOOT * (t - 1) ^ 2
end

function Reels:_Land(reel)
    local col, g = reel.col, self.grid
    local Y = floor(reel.y) + 4
    reel.list[Y], reel.list[Y - 1], reel.list[Y - 2] = g[col], g[3 + col], g[6 + col]
    -- Dauer so, dass die Anfangsgeschwindigkeit der Landung der Laufgeschwindigkeit entspricht
    local dur = (OVERSHOOT + 3) * (Y - reel.y) / math.max(reel.v, 1)
    reel.state, reel.from, reel.to, reel.lt = "land", reel.y, Y, 0
    reel.dur = math.max(self.opts.land_min, math.min(self.opts.land_max, dur))
end

--- Ein Schritt; Rückgabe true, solange noch eine Walze läuft.
function Reels:Update(dt)
    if not self.active then return false end
    local o = self.opts
    self.t = self.t + dt
    local running = false
    for _, reel in ipairs(self.reels) do
        if reel.state == "spin" then
            reel.v = math.min(o.speed, reel.v + o.speed * dt / 0.15)
            reel.y = reel.y + reel.v * dt
            if self.t >= reel.stopAt then self:_Land(reel) end
            running = true
        elseif reel.state == "land" then
            reel.lt = reel.lt + dt
            local p = math.min(1, reel.lt / reel.dur)
            reel.y = reel.from + (reel.to - reel.from) * EaseOutBack(p)
            if p >= 1 then
                reel.y, reel.state = reel.to, "rest"
                if o.onStop then o.onStop(reel.col) end
            else
                running = true
            end
        end
        self:_Draw(reel)
    end
    if not running then
        self.active = false
        local done = o.onDone
        o.onDone = nil
        if done then done() end
    end
    return running
end

--- Überspringen: sofort Endbild, onStop für noch laufende Walzen entfällt, onDone wird gerufen.
function Reels:Finish(callDone)
    if not self.active then return end
    local done = self.opts and self.opts.onDone
    if self.opts then self.opts.onDone = nil end
    self:SetGrid(self.grid)
    if callDone and done then done() end
end

--- Für Tests: angezeigtes Symbol in Zeile/Walze (nur in Ruhe sinnvoll).
function Reels:Shown(pos)
    local row, col = floor((pos - 1) / 3) + 1, (pos - 1) % 3 + 1
    local reel = self.reels[col]
    return reel.list[floor(reel.y) - row + 1]
end

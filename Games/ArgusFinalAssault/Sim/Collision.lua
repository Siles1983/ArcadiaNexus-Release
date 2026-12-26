local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Kollision (Phase 1a)
    Games/ArgusFinalAssault/Sim/Collision.lua

    Umsetzungsvertrag §7.9 (korrigiert nach Auftrag 02 §4.6): Zwei bewegte Kreise werden ZEITSYNCHRON geprüft.
    Beide bewegen sich innerhalb eines Schritts linear (Start → Ende). Die Relativbewegung
        d(t) = (b0 − a0) + ((b1 − b0) − (a1 − a0)) · t,  t ∈ [0, 1]
    hat ihren kleinsten Betrag bei t* = −(d0·v)/(v·v), geklemmt auf [0, 1]. Treffer genau dann, wenn
    |d(t*)| ≤ ra + rb. Zwei Bahnen, die sich nur geometrisch, aber zu verschiedenen Zeitpunkten kreuzen, treffen
    damit nicht (Test afa_core „kreuzende Bahnen“). Kein Tunneln, weil der ganze Schritt betrachtet wird.
]]

local C = {}
ArcadiaNexus.AFA_Collision = C

--- Kleinster quadrierter Abstand zweier linear bewegter Punkte in [0, 1] und der Zeitpunkt.
function C.ClosestApproachSq(ax0, ay0, ax1, ay1, bx0, by0, bx1, by1)
    local dx, dy = bx0 - ax0, by0 - ay0
    local vx = (bx1 - bx0) - (ax1 - ax0)
    local vy = (by1 - by0) - (ay1 - ay0)
    local vv = vx * vx + vy * vy
    local t = 0
    if vv > 1e-12 then
        t = -(dx * vx + dy * vy) / vv
        if t < 0 then t = 0 elseif t > 1 then t = 1 end
    end
    local cx, cy = dx + vx * t, dy + vy * t
    return cx * cx + cy * cy, t
end

--- Quadrierter Abstand Punkt → Segment (Strahlen, Laser).
function C.PointSegmentSq(px, py, x0, y0, x1, y1)
    local sx, sy = x1 - x0, y1 - y0
    local ss = sx * sx + sy * sy
    local t = 0
    if ss > 1e-12 then
        t = ((px - x0) * sx + (py - y0) * sy) / ss
        if t < 0 then t = 0 elseif t > 1 then t = 1 end
    end
    local dx, dy = px - (x0 + sx * t), py - (y0 + sy * t)
    return dx * dx + dy * dy
end

-- ── Raster für Spielerprojektile gegen Gegner (feste Arrays, je Schritt neu befüllt) ──

local Grid = {}
Grid.__index = Grid

function C.NewGrid(w, h, cell, perCell)
    local cols, rows = math.ceil(w / cell), math.ceil(h / cell)
    local g = setmetatable({ w = w, h = h, cell = cell, cols = cols, rows = rows, k = perCell or 24,
                             count = {}, items = {}, overflow = 0 }, Grid)
    for i = 1, cols * rows do g.count[i] = 0 end
    return g
end

function Grid:Clear()
    local count = self.count
    for i = 1, self.cols * self.rows do count[i] = 0 end
end

local function CellRange(g, x, y, r)
    local c0 = math.floor((x - r) / g.cell)
    local c1 = math.floor((x + r) / g.cell)
    local r0 = math.floor((y - r) / g.cell)
    local r1 = math.floor((y + r) / g.cell)
    if c0 < 0 then c0 = 0 end
    if r0 < 0 then r0 = 0 end
    if c1 > g.cols - 1 then c1 = g.cols - 1 end
    if r1 > g.rows - 1 then r1 = g.rows - 1 end
    return c0, c1, r0, r1
end

--- Objekt mit Mittelpunkt und Radius in alle überdeckten Zellen eintragen.
function Grid:Insert(obj, x, y, r)
    local c0, c1, r0, r1 = CellRange(self, x, y, r)
    local k, count, items = self.k, self.count, self.items
    for row = r0, r1 do
        for col = c0, c1 do
            local idx = row * self.cols + col + 1
            local n = count[idx]
            if n < k then
                n = n + 1
                count[idx] = n
                items[(idx - 1) * k + n] = obj
            else
                self.overflow = self.overflow + 1
            end
        end
    end
end

--- Zellindex eines Punkts (oder nil außerhalb).
function Grid:CellAt(x, y)
    if x < 0 or y < 0 or x >= self.w or y >= self.h then return nil end
    return math.floor(y / self.cell) * self.cols + math.floor(x / self.cell) + 1
end

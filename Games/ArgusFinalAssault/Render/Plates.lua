local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Flächen für Werft, Besprechung und Funk (Remaster, Schritt 3)
    Games/ArgusFinalAssault/Render/Plates.lua

    Gemalte Teile der Werft (Paket B), auch für die Besprechung, und einfarbige Kästen mit Rand für den Funk.
        Plates.Text(parent, template, point, x, y, w)    Schrift am gleichnamigen Punkt von parent
        Plates.Plate(frame, look, line)                  einfarbige Fläche auf frame
        Plates.Board(parent, { x, y, b, h }, look, line) einfarbige Unterfläche ohne Maus
        Plates.Area(parent, { x, y, b, h })              Unterfläche ohne Bild (Tafel ist in der Rückwand gemalt)
        Plates.Card / Tile / Pip / Button(frame, look)   gemalte Karte, Symbolkachel, Stufenkristall, Knopf
        Plates.TextButton(parent, text, w, h, onClick)   fertiger Knopf mit Schrift, gesperrt dunkler
    Alle Flächen kennen frame:SetLook(name); frame.look ist das aktuelle Aussehen.
]]

local R = ArcadiaNexus.AFA_Renderer
local Plates = {}
R.Plates = Plates

local function Text(parent, template, point, x, y, w)
    local fs = parent:CreateFontString(nil, "OVERLAY", template)
    fs:SetPoint(point, parent, point, x or 0, y or 0)
    if w then fs:SetWidth(w) end
    return fs
end

-- Aussehen der Flächen: Füllung, Rand, Schrift
local LOOK = {
    board  = { { 0.09, 0.06, 0.17, 0.94 }, { 0.78, 0.58, 0.24 }, { 0.94, 0.91, 0.84 } },
    card   = { { 0.14, 0.10, 0.25, 0.94 }, { 0.78, 0.58, 0.24 }, { 0.94, 0.91, 0.84 } },
    normal = { { 0.36, 0.23, 0.08, 1 },    { 0.78, 0.58, 0.24 }, { 1, 0.94, 0.80 } },
    chosen = { { 0.42, 0.26, 0.66, 1 },    { 1, 0.86, 0.38 },    { 1, 1, 1 } },
    idle   = { { 0.16, 0.12, 0.26, 1 },    { 0.45, 0.37, 0.52 }, { 0.78, 0.74, 0.84 } },
    off    = { { 0.10, 0.08, 0.16, 1 },    { 0.30, 0.26, 0.36 }, { 0.55, 0.52, 0.60 } },
    -- Stimmungen des Exarchen (Render/Exarch.lua) und das Warnband
    calm    = { { 0.14, 0.10, 0.25, 1 },   { 0.78, 0.58, 0.24 }, { 1, 1, 1 } },
    stern   = { { 0.30, 0.07, 0.09, 1 },   { 1, 0.40, 0.25 },    { 1, 1, 1 } },
    worried = { { 0.28, 0.17, 0.05, 1 },   { 1, 0.65, 0.20 },    { 1, 1, 1 } },
    proud   = { { 0.12, 0.22, 0.18, 1 },   { 0.55, 1, 0.65 },    { 1, 1, 1 } },
    warning = { { 0.36, 0.06, 0.08, 0.88 }, { 1, 0.72, 0.32 },   { 1, 0.94, 0.80 } },
}

--- Fläche mit Rand auf f; f:SetLook(name) wechselt das Aussehen (Schrift f.label, wenn vorhanden).
local function Plate(f, look, line)
    line = line or 1
    local edge = f:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints(f)
    local fill = f:CreateTexture(nil, "BORDER")
    fill:SetPoint("TOPLEFT", f, "TOPLEFT", line, -line)
    fill:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -line, line)
    f.label = false
    f.SetLook = function(self, name)
        local l = LOOK[name]
        self.look = name
        fill:SetColorTexture(unpack(l[1]))
        edge:SetColorTexture(l[2][1], l[2][2], l[2][3], 1)
        if self.label then self.label:SetTextColor(l[3][1], l[3][2], l[3][3]) end
    end
    f:SetLook(look)
    return f
end

local function Area(parent, box)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(box[3], box[4])
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", box[1], -box[2])
    return f
end

--- Unterfläche ohne Maus; box = { x, y, b, h } ab der linken oberen Ecke von parent.
local function Board(parent, box, look, line)
    return Plate(Area(parent, box), look, line)
end

-- ── Gemalte Teile der Werft ─────────────────────────────────────
-- Knopf und Kachel: Helligkeit des Bildes und Farbe der Schrift
local SHADE = {
    normal = { 1, { 1, 0.94, 0.80 } },
    chosen = { 1, { 1, 0.86, 0.38 } },
    idle   = { 0.62, { 0.82, 0.78, 0.72 } },
    off    = { 0.38, { 0.58, 0.54, 0.60 } },
}

--- Teil einer Medientabelle als Textur; cell = Name der Zelle oder nil für das ganze Bild.
local function Art(f, name, cell, layer)
    local M = ArcadiaNexus.AFA_Media
    local t = f:CreateTexture(nil, layer or "BACKGROUND")
    t:SetTexture(M.Get(name).path)
    if cell then
        local c = M.Cell(name, cell)
        t:SetTexCoord(c[1], c[2], c[3], c[4])
    end
    return t
end

function Plates.Card(f, look)
    Art(f, "afa_yard_card"):SetAllPoints(f)
    f.look, f.label = look, false
    f.SetLook = function(self, name) self.look = name end
    return f
end

--- Zwei Bilder derselben Lage, eines sichtbar: gewählt oder ruhend (gesperrt dunkler). Umgeschaltet wird mit SetShown:
--- Im Client teilen sich SetAlpha und das Alpha von SetVertexColor denselben Wert, die Farbe blendete sonst wieder ein.
local function Pair(f, look, name, on, off)
    local a, b = Art(f, name, on), Art(f, name, off)
    a:SetAllPoints(f)
    b:SetAllPoints(f)
    f.on, f.off = a, b
    f.SetLook = function(self, want)
        self.look = want
        local chosen = want == "chosen"
        a:SetShown(chosen)
        b:SetShown(not chosen)
        local v = want == "off" and name == "afa_yard_tile" and 0.6 or 1
        b:SetVertexColor(v, v, v, 1)
    end
    f:SetLook(look)
    return f
end
function Plates.Tile(f, look) return Pair(f, look, "afa_yard_tile", "chosen", "idle") end
function Plates.Pip(f, look) return Pair(f, look, "afa_yard_pip", "full", "empty") end

--- Knopf der Größe w × h: zwei Kappen in fester Breite, die Mitte wird gestreckt.
function Plates.Button(f, look, w, h)
    local cap = R.CFG.yard.cap * h
    local left, mid, right = Art(f, "afa_yard_btn", "left"), Art(f, "afa_yard_btn", "mid"), Art(f, "afa_yard_btn", "right")
    left:SetSize(cap, h)
    left:SetPoint("LEFT", f, "LEFT", 0, 0)
    mid:SetSize(w - 2 * cap, h)
    mid:SetPoint("CENTER", f, "CENTER", 0, 0)
    right:SetSize(cap, h)
    right:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    f.label = false
    f.SetLook = function(self, name)
        local s = SHADE[name]
        self.look = name
        for _, t in ipairs({ left, mid, right }) do t:SetVertexColor(s[1], s[1], s[1], 1) end
        if self.label then self.label:SetTextColor(s[2][1], s[2][2], s[2][3]) end
    end
    f:SetLook(look)
    return f
end

Plates.Text, Plates.Plate, Plates.Board, Plates.Area, Plates.Art = Text, Plate, Board, Area, Art

function Plates.TextButton(parent, text, w, h, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    Plates.Button(b, "normal", w, h)
    b.label = Text(b, "GameFontHighlight", "CENTER")
    b.label:SetText(text)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints(b)
    hover:SetColorTexture(1, 0.9, 0.6, 0.10)
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnable", function(self) self:SetLook("normal") end)
    b:SetScript("OnDisable", function(self) self:SetLook("off") end)
    b:SetLook("normal")
    return b
end

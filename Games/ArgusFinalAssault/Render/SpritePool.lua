local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Textur-Pool je Ebene (Phase 1b)
    Games/ArgusFinalAssault/Render/SpritePool.lua

    Umsetzungsvertrag §8.2: Texturen werden einmal angelegt (Hochwasser) und je Frame der Reihe nach neu vergeben
    (Begin → Put … → End). Gesetzt wird nur, was sich geändert hat (Cache je Textur); nur die Position kommt jeden Frame.
    End versteckt die Texturen, die in diesem Frame nicht mehr gebraucht wurden. Keine Frames je Objekt.
]]

local SP = {}
ArcadiaNexus.AFA_SpritePool = SP

local P = {}
P.__index = P

local CACHE_KEYS = { "_path", "_cell", "_w", "_h", "_r", "_g", "_b", "_a", "_rot", "_blend" }

--- frame = Ebenen-Frame, layer = Zeichenebene ("ARTWORK" …), sub = Unterebene.
function SP.New(frame, layer, sub)
    return setmetatable({ frame = frame, layer = layer or "ARTWORK", sub = sub or 0, tex = {}, n = 0, shown = 0,
        created = 0, peak = 0 }, P)
end

function P:Begin() self.n = 0 end

--- Nächste Textur vergeben. cell = { l, r, t, b } oder nil, rot in Radiant (gegen den Uhrzeigersinn) oder nil.
function P:Put(path, x, y, w, h, r, g, b, a, cell, rot, blend)
    local i = self.n + 1
    self.n = i
    local t = self.tex[i]
    if not t then
        t = self.frame:CreateTexture(nil, self.layer, nil, self.sub)
        self.tex[i] = t
        self.created = self.created + 1
    end
    if t._path ~= path then t:SetTexture(path); t._path = path end
    if t._cell ~= cell then
        if cell then t:SetTexCoord(cell[1], cell[2], cell[3], cell[4]) else t:SetTexCoord(0, 1, 0, 1) end
        t._cell = cell
    end
    if t._w ~= w or t._h ~= h then t:SetSize(w, h); t._w, t._h = w, h end
    if t._r ~= r or t._g ~= g or t._b ~= b or t._a ~= a then
        t:SetVertexColor(r, g, b, a); t._r, t._g, t._b, t._a = r, g, b, a
    end
    rot = rot or 0
    if t._rot ~= rot then t:SetRotation(rot); t._rot = rot end
    blend = blend or "BLEND"
    if SP.devNoAdd and blend == "ADD" then blend = "BLEND" end      -- PR-12-Messung (E:DevRenderProbe)
    if t._blend ~= blend then t:SetBlendMode(blend); t._blend = blend end
    t:SetPoint("CENTER", self.frame, "BOTTOMLEFT", x, y)
    if not t._on then t:Show(); t._on = true end
    return t
end

function P:End()
    local n = self.n
    for i = n + 1, self.shown do
        local t = self.tex[i]
        if t._on then t:Hide(); t._on = false end
    end
    self.shown = n
    if n > self.peak then self.peak = n end
end

function P:ReleaseAll()
    self.n = 0
    self:End()
end

--- Alle Texturen verstecken und ihre Datei lösen (SetTexture(nil), Assetvertrag §7: Szene verlassen). Der Cache
--- wird geleert, damit der nächste Put jede Eigenschaft neu setzt (Reset-Vertrag §8.2). Der Ausschnitt bleibt an der
--- Textur hängen: ohne die Marke false würde ein Put ohne Zelle (nil = nil) den alten Atlas-Ausschnitt behalten
--- (Befund 3.3: Gegner nur zur Hälfte sichtbar).
function P:Flush()
    self:ReleaseAll()
    for i = 1, #self.tex do
        local t = self.tex[i]
        if t._path then t:SetTexture(nil) end
        for _, k in ipairs(CACHE_KEYS) do t[k] = nil end
        t._cell = false              -- Ausschnitt unbekannt: der nächste Put setzt ihn immer (auch „ganzes Bild“)
    end
end

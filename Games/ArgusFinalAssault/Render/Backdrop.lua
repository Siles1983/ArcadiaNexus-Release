local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Spielfeld-Hintergrund (Phase 3.2)
    Games/ArgusFinalAssault/Render/Backdrop.lua

    Umsetzungsvertrag §8.1/§8.3: ferne Ebene (L0), Einzelstück (Planet Argus, L1), mittlere Ebene (L1), Deko (L2).
    Ferne und mittlere Ebene sind je EINE Textur mit SetTexture(pfad, "REPEAT", "REPEAT") und TexCoord-Versatz (PR-05);
    Hintergründe haben ≈ 1 Texturpixel je WE (Assetvertrag §3), also zeigt das Feld 480 × 540 von 512 × 512 oder 512 × 1024 Pixeln.
    Alles läuft in Simulationszeit (Pause friert ein, Verlangsamung verlangsamt mit) und rein optisch: nichts hier
    wirkt auf die Simulation. Deko-Objekte entstehen zustandslos aus der Zeit (Fenster k, eigener Hash), damit sie
    nach Pause/Fortsetzen an derselben Stelle stehen; die Effektstufe [E O-20] wählt, wie viele gezeigt werden.
    Szene verlassen: Leave() löst alle Dateien (Assetvertrag §7, PR-11).
    Platzierte Deko (Phase 5, 11.5, E-11-3): level.deco aus Data/Deco.lua, auf jeder Effektstufe (Leveldesign), nach
    der Zufallsdeko in denselben Pool; level.decoAuto = false schaltet die Zufallsdeko ab. Enter bereitet die Liste
    einmal vor (Pfad, Zelle – gespiegelt als eigene Zelle –, Größe, Tempo, Drehung, Abdunklung).
]]

local A = ArcadiaNexus
local B = {}
A.AFA_Backdrop = B

local floor = math.floor
local STEP = 1 / 60

local function CFG() return A.AFA_Renderer.CFG end
local function Media() return A.AFA_Media end

--- Ebenen im Spielfeld anlegen. layers = { far, mid, props } (Frames aus R:_CreateField), pool = SpritePool der Deko.
function B:Create(layers, propsPool)
    local function full(layer, sub)
        local t = layer:CreateTexture(nil, "BACKGROUND", nil, sub or 0)
        t:SetAllPoints(layer)
        t:Hide()
        return t
    end
    self.far = full(layers.far)
    self.mid = full(layers.mid, 1)
    self.setpiece = layers.far:CreateTexture(nil, "ARTWORK")
    self.setpiece:Hide()
    self.props = propsPool
    self.cfg = nil
end

--- Level betreten: Texturen des Kapitels setzen (nur jetzt, nicht je Frame).
function B:Enter(level)
    local C = CFG()
    local cfg = C.backdrops[level.chapter or 1] or C.backdrops[1]
    local var = level.backdrop and C.backdropVariants[level.backdrop]
    if var then                                                 -- Hintergrund je Level (9.0, E-9-2)
        local c = {}
        for k, v in pairs(cfg) do c[k] = v end
        for k, v in pairs(var) do c[k] = v end
        cfg = c
    end
    self.cfg, self.level = cfg, level
    local M = Media()
    self:SetDeco(level)
    for _, key in ipairs({ "far", "mid" }) do
        local t, a = self[key], M.Get(cfg[key])
        t:SetTexture(a.path, "REPEAT", "REPEAT")
        if not t:GetTexture() then t:SetTexture(a.path) end      -- Ersatz, falls REPEAT abgelehnt wird (PR-05)
        t:SetVertexColor(1, 1, 1, 1)
        t:Show()
        self[key .. "Px"] = { a.w * 2, a.h * 2 }                -- Texturpixel (Media: WE = Pixel / 2)
    end
    local sp = C.setpieces[level.setpieceOf or level.id]        -- setpieceOf: Bench-Szene parallax (3.7)
    self.sp = sp
    if sp then
        self.setpiece:SetTexture(M.Get(sp.asset).path)
        self.setpiece:SetVertexColor(sp.shade, sp.shade, sp.shade, 1)
    else
        self.setpiece:SetTexture(nil)
        self.setpiece:Hide()
    end
end

--- Ebenen und Einzelstück lösen (Szene verlassen).
function B:Leave()
    for _, t in ipairs({ self.far, self.mid, self.setpiece }) do
        if t then t:SetTexture(nil); t:Hide() end
    end
    if self.props then self.props:Flush() end
    self.cfg, self.level, self.sp, self.deco = nil, nil, nil, nil
end

--- Platzierte Deko vorbereiten (beim Betreten; der Argus-Editor ruft es nach Deko-Änderungen in der Vorschau, ohne
--- die Simulation neu zu rechnen). Unbekannte Assets/Zellen werden übersprungen (der Validator meldet sie); die
--- Zelltabellen sind fest, damit der Pool-Cache je Textur greift.
function B:SetDeco(level)
    local list, Dc, M = {}, A.AFA_Data.Deco, Media()
    self.autoDeco = level.decoAuto ~= false
    for _, d in ipairs(type(level.deco) == "table" and level.deco or {}) do
        local def = type(d) == "table" and Dc.assets[d.asset]
        local a = def and M.Get(d.asset)
        local cell = a and (d.cell and a.cells and a.cells[d.cell] or nil)
        if a and (cell or not def.cells) then
            if d.flip then
                local c = cell or { 0, 1, 0, 1 }
                cell = { c[2], c[1], c[3], c[4] }
            end
            list[#list + 1] = { path = a.path, cell = cell, d = d, size = Dc.Size(d), e = Dc.Extent(d),
                                rot = (d.rot or 0) * math.pi / 180, shade = Dc.Shade(d) }
        end
    end
    self.deco = list
end

local function Frac(x) return x - floor(x) end

--- Zustandsloser Hash 0…1 je ganzzahligem Schlüssel (nur Optik, nicht der Simulationszufall).
local function Hash(k, salt)
    local x = (k * 7919 + salt * 104729) % 2147483647
    x = (x * 16807) % 2147483647
    return x / 2147483647
end

--- Wie viele Deko-Objekte je Fenster bei der Effektstufe (hoch alle, mittel jedes zweite, niedrig keine).
local PROP_EVERY = { high = 1, medium = 2, low = nil }

function B:Draw(st, alpha, k, w, h)
    local cfg = self.cfg
    if not cfg then return end
    -- Bodenzeit (8.2, E-8-3): zurückgelegter Boden / Grundtempo – läuft mit dem Bodentempo, steht beim Scroll-Stopp
    local base = st.scrollBase or 30
    local t = ((st.scrollDist or st.time * base) - (1 - alpha) * STEP * (st.scroll or base)) / base
    -- Ferne und mittlere Ebene: sichtbarer Ausschnitt fieldW × fieldH Texturpixel, Bild wandert nach unten
    local fw, fh = w / k, h / k
    for _, key in ipairs({ "far", "mid" }) do
        local px, tex = self[key .. "Px"], self[key]
        local spd = cfg[key .. "Speed"]
        local v = Frac(-t * spd / px[2])
        local du, dv = fw / px[1], fh / px[2]
        local u = (1 - du) / 2
        tex:SetTexCoord(u, u + du, v, v + dv)
    end
    -- Einzelstück (Planet Argus in L1): langsam von oben nach unten
    local sp = self.sp
    if sp then
        local y = sp.y0 - t * sp.speed
        local s = sp.size * k
        if y + sp.size / 2 > 0 then
            self.setpiece:SetSize(s, s)
            self.setpiece:ClearAllPoints()
            self.setpiece:SetPoint("CENTER", self.setpiece:GetParent(), "BOTTOMLEFT", sp.x * k, y * k)
            self.setpiece:Show()
        else
            self.setpiece:Hide()
        end
    end
    -- Deko (L2): Fenster k erzeugt ein Objekt zur Zeit k × period; Tiefe 0,3–0,8 bestimmt Tempo, Größe, Abdunklung
    local pool = self.props
    pool:Begin()
    local every = PROP_EVERY[select(2, A.AFA_Fx.Level())] or nil
    if every and cfg.props and self.autoDeco then
        local P = cfg.propLayer
        local a = Media().Get(cfg.props)
        local first = floor((t - P.life) / P.period)
        for n = first, floor(t / P.period) do
            if n >= 0 and n % every == 0 then
                local depth = P.depth[1] + (P.depth[2] - P.depth[1]) * Hash(n, 1)
                local age = t - n * P.period
                local size = P.size * depth
                local y = fh + size / 2 - age * cfg.midSpeed * depth
                if y > -size / 2 then
                    local x = P.margin + (fw - 2 * P.margin) * Hash(n, 2)
                    local cell = a.cells["prop_" .. (1 + floor(Hash(n, 3) * 4) % 4)]
                    local near = (depth - P.depth[1]) / (P.depth[2] - P.depth[1])     -- 0 fern … 1 nah
                    local shade = 1 - (P.dark[2] - (P.dark[2] - P.dark[1]) * near)
                    pool:Put(a.path, x * k, y * k, size * k, size * k, shade, shade, shade, 1, cell)
                end
            end
        end
    end
    -- Platzierte Deko: jede Effektstufe; sichtbar, solange die (gedrehte) Ausdehnung das Feld berührt
    local Dc = A.AFA_Data.Deco
    for _, o in ipairs(self.deco or {}) do
        local y = Dc.Y(o.d, t, fh)
        if y - o.e < fh and y + o.e > 0 then
            local s = o.size * k
            pool:Put(o.path, o.d.x * k, y * k, s, s, o.shade, o.shade, o.shade, 1, o.cell, o.rot)
        end
    end
    pool:End()
end

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Scene.lua
-- Szene von Titan's Seal: Ebenenaufbau nach docs/GDD/TitansSeal/04_Renderer_Vertrag.md §4, alle Teile einmal
-- erzeugt (6 Fassungen, 6 Bolzen), je Partie nur neu positioniert (§5). Zeigt nur Zustände, die der Renderer
-- übergibt; keine Regeln, keine Buchung. Animationen setzt TS_Sequence über SetBoltRadius/SetSocketAlpha/SetRuneScale (Schritt 4).

local Scene = { MAX = 6, SPARKS = 12 }
ArcadiaNexus.TS_Scene = Scene

local function CFG() return ArcadiaNexus.TS_Renderer.CFG end
local function K() return CFG().gate_size / 1024 end

local function Tex(parent, layer, sub, file, size)
    local t = parent:CreateTexture(nil, layer, nil, sub or 0)
    if file then t:SetTexture(file) end
    if size then t:SetSize(size, size) end
    t:SetPoint("CENTER", parent, "CENTER", 0, 0)
    return t
end

local function Layer(parent, level)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f:SetFrameLevel(level)
    return f
end

local function CircleMask(layer, radius, textures)
    if not layer.CreateMaskTexture then return nil end
    local mask = layer:CreateMaskTexture()
    mask:SetTexture(CFG().media.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(radius * 2, radius * 2)
    mask:SetPoint("CENTER", layer, "CENTER", 0, 0)
    for _, t in ipairs(textures) do if t.AddMaskTexture then t:AddMaskTexture(mask) end end
    return mask
end

local function NewSocket(parent)
    local C = CFG()
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.socket = Tex(b, "BORDER", 0, C.media.socket)
    b.rim = Tex(b, "ARTWORK", 0, nil)
    b.rune = Tex(b, "ARTWORK", 1, nil)
    b.mark = b:CreateTexture(nil, "OVERLAY", nil, 0)
    -- Flipbook an gesperrten Runen (Schritt 7), Raster/Ausschnitt setzt Scene:SetLockFxFrame.
    b.lockFx = Tex(b, "OVERLAY", -1, nil)
    b.lockFx:SetBlendMode(C.lock_fx_blend)
    b.lockFx:Hide()
    -- Fassungsglanz GenericGlow64 (04 §4: OVERLAY ADD, getönt), nur von Abläufen gesetzt.
    b.glow = Tex(b, "OVERLAY", 2, C.media.glow)
    b.glow:SetBlendMode("ADD")
    b.glow:SetAlpha(0)
    b.select = Tex(b, "OVERLAY", 1, nil)
    ArcadiaNexus.TS_Renderer.SetCell(b.select, C.media.socket_states, ArcadiaNexus.TS_Renderer.CELL_SELECT)
    b.select:Hide()
    b.rim:Hide(); b.rune:Hide(); b.mark:Hide()
    b:Hide()
    return b
end

--- Baut alle Ebenen einmal auf (04 §4/§5). Maße und Lagen setzt Scene:ApplyLayout aus der CFG.
function Scene:Build(canvas)
    if self.root then return end
    local C = CFG()
    local base = canvas:GetFrameLevel()
    self.canvas = canvas

    local clip = CreateFrame("Frame", nil, canvas)
    clip:SetFrameLevel(base + 1)
    if clip.SetClipsChildren then clip:SetClipsChildren(true) end
    self.clip = clip

    local root = CreateFrame("Frame", nil, clip)
    root:SetFrameLevel(base + 2)
    self.root = root

    self.bg = root:CreateTexture(nil, "BACKGROUND", nil, -8)
    self.bg:SetTexture(C.media.bg)
    self.veins = root:CreateTexture(nil, "BACKGROUND", nil, -6)
    self.veins:SetTexture(C.media.veins)
    self.veins:SetBlendMode("ADD")
    self.eyes = {}
    for i = 1, 2 do
        local e = root:CreateTexture(nil, "BACKGROUND", nil, -4)
        e:SetTexture(C.media.eye_glow)
        e:SetBlendMode("ADD")
        self.eyes[i] = e
    end

    local gate = CreateFrame("Frame", nil, root)
    gate:SetFrameLevel(base + 3)
    self.gate = gate

    local inner = Layer(gate, base + 4)
    self.inner = Tex(inner, "BACKGROUND", 0, C.media.inner)
    -- Kammer-Glanz (04 §4 L2): der Kern-Glanz über die ganze Kammer, blendet beim Öffnen ein (S5).
    self.innerGlow = Tex(inner, "ARTWORK", 0, C.media.core_glow)
    self.innerGlow:SetBlendMode("ADD")
    local plates = Layer(gate, base + 5)
    self.plateL = Tex(plates, "ARTWORK", 0, C.media.plate_half)
    self.plateR = Tex(plates, "ARTWORK", 0, C.media.plate_half)
    self.plateR:SetTexCoord(1, 0, 0, 1)
    self.core = Tex(plates, "ARTWORK", 2, C.media.core)
    self.coreGlow = Tex(plates, "ARTWORK", 3, C.media.core_glow)
    self.coreGlow:SetBlendMode("ADD")
    -- Innerer Ring (Schritt 7): erscheint, wenn das Siegel offen ist und der Ring dreht; bleibt im offenen Tor.
    self.innerRing = plates:CreateTexture(nil, "ARTWORK", nil, 4)
    self.innerRing:SetPoint("CENTER", plates, "CENTER", 0, 0)
    self.innerRing:SetBlendMode("ADD")
    self.masks = {
        CircleMask(inner, 1, { self.inner, self.innerGlow }),
        CircleMask(plates, 1, { self.plateL, self.plateR }),
    }

    local bolts = Layer(gate, base + 6)
    self.bolts = {}
    for i = 1, self.MAX do
        local t = bolts:CreateTexture(nil, "ARTWORK")
        t:SetTexture(C.media.bolt)
        t:Hide()
        self.bolts[i] = t
    end
    local ring = Layer(gate, base + 7)
    self.ring = Tex(ring, "ARTWORK", 0, C.media.ring)
    local frame = Layer(gate, base + 8)
    self.frame = Tex(frame, "ARTWORK", 0, C.media.gate_frame)
    local sockets = Layer(gate, base + 9)
    self.socketLayer = sockets
    self.sockets = {}
    for i = 1, self.MAX do
        local s = NewSocket(sockets)
        s._idx = i
        self.sockets[i] = s
    end
    -- L8 Effekte: Blitz beim Kern (S4), auf die Platte begrenzt; Funken-Pool ×12 (star4, ADD, 04 §5).
    local fx = Layer(gate, base + 10)
    fx:EnableMouse(false)
    self.fxLayer = fx
    self.flash = Tex(fx, "ARTWORK", 0, C.media.flash)
    self.flash:SetBlendMode("ADD")
    self.masks[3] = CircleMask(fx, 1, { self.flash })
    self.sparks, self.sparkOwner = {}, {}
    for j = 1, self.SPARKS do
        local t = Tex(fx, "OVERLAY", 0, C.media.spark, C.spark_size)
        t:SetBlendMode("ADD")
        t:Hide()
        self.sparks[j] = t
    end

    local borderFrame = CreateFrame("Frame", nil, canvas)
    borderFrame:SetFrameLevel(base + 12)
    borderFrame:EnableMouse(false)
    self.border = borderFrame:CreateTexture(nil, "OVERLAY")
    self.border:SetTexture(C.media.border)
    self.border:SetAllPoints(borderFrame)
    self.borderFrame = borderFrame

    self.n = 0
    self:ApplyLayout()
    self:_InitLockFx()
    self:Reset()
end

local function Place(t, parent, w, h, x, y)
    t:SetSize(w, h)
    t:ClearAllPoints()
    t:SetPoint("CENTER", parent, "CENTER", x or 0, y or 0)
end

--- Setzt alle Maße und Lagen aus der CFG (Aufbau und Dev-Layout-Editor, Schritt 8); der Zustand (θ, Zoom, Platten,
--- Kern, Bolzen) bleibt erhalten.
function Scene:ApplyLayout()
    local C, k = CFG(), K()
    Place(self.clip, self.canvas, C.scene_w, C.scene_h, C.scene_ofs_x, C.scene_ofs_y)
    self.root:SetSize(C.scene_w, C.scene_h)
    self:SetZoom(self.zoom or 1)
    Place(self.bg, self.root, C.bg_w, C.bg_h, C.bg_ofs_x, C.bg_ofs_y)
    self.bg:SetAlpha(C.bg_alpha)
    Place(self.veins, self.root, C.bg_w, C.bg_h, C.bg_ofs_x, C.bg_ofs_y)
    for i, pos in ipairs({ { C.eye_l_x, C.eye_l_y }, { C.eye_r_x, C.eye_r_y } }) do
        Place(self.eyes[i], self.root, C.eye_size, C.eye_size, pos[1], pos[2])
    end
    Place(self.gate, self.root, C.gate_size, C.gate_size, C.gate_ofs_x, C.gate_ofs_y)
    self.gate:SetAlpha(C.gate_alpha)
    for _, t in ipairs({ self.inner, self.ring, self.frame, self.plateL, self.plateR }) do
        t:SetSize(C.gate_size, C.gate_size)
    end
    self.innerGlow:SetSize(C.inner_glow_size * k, C.inner_glow_size * k)
    self.innerRingW, self.innerRingH = self:_SetupAtlas(self.innerRing, C.media.inner_ring_atlas, C.inner_ring_size * k)
    self.innerRingOk = self.innerRingW ~= nil
    local rc = C.inner_ring_color
    self.innerRing:SetVertexColor(rc[1], rc[2], rc[3], 1)
    if not self.innerRingOk then self.innerRing:Hide() end
    for i, r in ipairs({ C.r_plate, C.r_plate, C.r_plate }) do
        local m = self.masks[i]
        if m then m:SetSize(r * 2 * k, r * 2 * k) end
    end
    self.flash:SetSize(C.r_plate * 2 * k, C.r_plate * 2 * k)
    for _, t in ipairs(self.bolts) do t:SetSize(C.bolt_size * k, C.bolt_size * k) end
    for _, b in ipairs(self.sockets) do
        b:SetSize(C.socket_tex * k, C.socket_tex * k)
        for _, t in ipairs({ b.socket, b.rim, b.select }) do t:SetSize(C.socket_tex * k, C.socket_tex * k) end
        b.rune:SetSize(C.rune_size * k, C.rune_size * k)
        b.mark:SetSize(C.mark_size * k, C.mark_size * k)
        b.mark:ClearAllPoints()
        b.mark:SetPoint("CENTER", b, "CENTER", C.socket_size * k * 0.36, -C.socket_size * k * 0.36)
        b.lockFx:SetSize(C.lock_fx_size * k, C.lock_fx_size * k)
        b.glow:SetSize(C.glow_size * k, C.glow_size * k)
    end
    Place(self.borderFrame, self.clip, C.border_w, C.border_h, C.border_ofs_x, C.border_ofs_y)
    self.border:SetAlpha(C.border_alpha)
    -- Zustandsabhängige Lagen neu rechnen.
    self:SetCore(self.coreScale or 1, self.core:GetAlpha() or 1)
    self:SetPlateSlide(self.plateSlide or 0)
    if self.innerRingOk then self:SetInnerRing(self.innerRing:GetAlpha() or 0, 0) end
    if (self.n or 0) > 0 then
        self:SetTheta(self.theta or 0)
        for i = 1, self.n do self:SetBoltRadius(i, self.bolts[i]._r or C.bolt_r_locked) end
    end
end

--- Setzt einen Atlas, wenn der Client ihn kennt; Höhe nach dem Seitenverhältnis des Atlas. Liefert Breite und
--- Höhe oder nil.
function Scene:_SetupAtlas(tex, atlas, width)
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
    if not info then return nil end
    tex:SetAtlas(atlas)
    local w, h = info.width or 1, info.height or 1
    tex:SetSize(width, width * h / w)
    return width, width * h / w
end

--- Flipbook der gesperrten Runen: Datei und Ausschnitt aus GetAtlasInfo, Raster aus CFG oder der Atlasgröße.
--- Ohne Atlas im Client bleibt der Effekt aus (lockFxInfo = nil).
function Scene:_InitLockFx()
    local C = CFG()
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(C.media.lock_fx_atlas)
    local file = info and (info.file or info.filename)
    if not file then self.lockFxInfo = nil; return end
    local rows, cols = C.lock_fx_rows, C.lock_fx_cols
    if not (rows and cols) then
        rows, cols = ArcadiaNexus.TS_Sequence.FlipbookGrid(info.width or 1, info.height or 1, C.lock_fx_frames)
    end
    self.lockFxInfo, self.lockFxRows, self.lockFxCols = info, rows, cols
    local c = C.lock_fx_color
    for _, s in ipairs(self.sockets) do
        s.lockFx:SetTexture(file)
        s.lockFx:SetVertexColor(c[1], c[2], c[3], 1)
    end
    self:SetLockFxFrame(0)
end

--- Flipbook-Frame (fortlaufend) auf alle Fassungen; je Position um lock_fx_offset versetzt.
function Scene:SetLockFxFrame(frame)
    local info = self.lockFxInfo
    if not info then return end
    local C, SQ = CFG(), ArcadiaNexus.TS_Sequence
    for i, s in ipairs(self.sockets) do
        s.lockFx:SetTexCoord(SQ.FlipbookCoords(info, self.lockFxRows, self.lockFxCols,
            frame + (i - 1) * C.lock_fx_offset))
    end
end

--- Fassungsglanz von Fassung i: Alpha und Farbe ({ r, g, b }, nil = unverändert).
function Scene:SetGlow(i, alpha, color)
    local g = self.sockets[i].glow
    if color then g:SetVertexColor(color[1], color[2], color[3], 1) end
    g:SetAlpha(alpha)
end

--- Funke j an (x, y) (D, relativ zur Tormitte) mit Alpha und Größenfaktor; owner = Spur, die ihn gerade führt.
function Scene:SetSpark(j, owner, x, y, alpha, scale)
    local t, size = self.sparks[j], CFG().spark_size * scale
    self.sparkOwner[j] = owner
    t:ClearAllPoints()
    t:SetPoint("CENTER", self.fxLayer, "CENTER", x, y)
    t:SetSize(size, size)
    t:SetAlpha(alpha)
    t:Show()
end

--- Blendet Funke j aus, sofern owner ihn führt (eine beendete Spur löscht keinen fremden Funken).
function Scene:ReleaseSpark(j, owner)
    if self.sparkOwner[j] ~= owner then return end
    self.sparkOwner[j] = nil
    self.sparks[j]:Hide()
end

function Scene:HideSparks()
    for j, t in ipairs(self.sparks) do t:Hide(); self.sparkOwner[j] = nil end
end

--- Innerer Ring: Alpha, Drehung (Bogenmaß) und Größenfaktor (1 = inner_ring_size).
function Scene:SetInnerRing(alpha, rotation, scale)
    if not self.innerRingOk then return end
    scale = scale or 1
    self.innerRing:SetAlpha(alpha)
    self.innerRing:SetRotation(rotation or 0)
    self.innerRing:SetSize(self.innerRingW * scale, self.innerRingH * scale)
end

--- Winkel der Position i (04 §2): φ_i = π/2 − (i − 1)·2π/n + θ; Position 1 oben, weiter im Uhrzeigersinn.
function Scene.Angle(i, n, theta)
    return math.pi / 2 - (i - 1) * 2 * math.pi / n + (theta or 0)
end

--- Fassungsmitte (D, relativ zur Tormitte).
function Scene.SocketPos(i, n, theta)
    local r = CFG().r_rune * K()
    local phi = Scene.Angle(i, n, theta)
    return math.cos(phi) * r, math.sin(phi) * r
end

--- Stellt n Fassungen und Bolzen auf (θ = 0); überzählige werden ausgeblendet.
function Scene:Layout(n)
    self.n = n
    for i = 1, self.MAX do
        local s, b = self.sockets[i], self.bolts[i]
        if i <= n then
            self:_PlaceSocket(i, 0)
            s:Show()
            b:SetRotation(Scene.Angle(i, n, 0) + math.pi / 2)
            self:SetBolt(i, false)
            b:Show()
        else
            s:Hide()
            b:Hide()
        end
    end
end

function Scene:_PlaceSocket(i, theta)
    local x, y = Scene.SocketPos(i, self.n, theta)
    local s = self.sockets[i]
    s:ClearAllPoints()
    s:SetPoint("CENTER", self.socketLayer, "CENTER", x, y)
end

--- Ringdrehung θ (04 §2): der Ring dreht per SetRotation, die Fassungen folgen φ_i(θ), Runen bleiben aufrecht.
function Scene:SetTheta(theta)
    self.theta = theta
    self.ring:SetRotation(theta)
    for i = 1, math.min(self.n or 0, self.MAX) do self:_PlaceSocket(i, theta) end
end

--- Plattenhälften um x (G) nach außen geschoben (S5); 0 = geschlossen, plate_slide = ganz unter der Maske.
function Scene:SetPlateSlide(x)
    local d = x * K()
    self.plateL:ClearAllPoints()
    self.plateL:SetPoint("CENTER", self.plateL:GetParent(), "CENTER", -d, 0)
    self.plateR:ClearAllPoints()
    self.plateR:SetPoint("CENTER", self.plateR:GetParent(), "CENTER", d, 0)
    self.plateSlide = x
end

--- Kern beim Öffnen (S4): Größenfaktor und Alpha; der Glanz folgt mit.
function Scene:SetCore(scale, alpha)
    local C, k = CFG(), K()
    self.coreScale = scale
    self.core:SetSize(C.core_size * k * scale, C.core_size * k * scale)
    self.core:SetAlpha(alpha)
    self.coreGlow:SetSize(C.core_glow_size * k * scale, C.core_glow_size * k * scale)
end

--- Zoom der Szene (S6). Pivot = Tormitte: der Anker bleibt fest, solange gate_ofs (0, 0) ist (04 §7,
--- ofs = g·(1/s − 1)).
function Scene:SetZoom(s)
    local C = CFG()
    self.root:SetScale(s)
    self.root:ClearAllPoints()
    self.root:SetPoint("CENTER", self.clip, "CENTER", C.gate_ofs_x * (1 / s - 1), C.gate_ofs_y * (1 / s - 1))
    self.zoom = s
end

--- Bolzen i gesperrt (r 350) oder gelöst (r 414, unter dem Ring).
function Scene:SetBolt(i, open)
    local C = CFG()
    self:SetBoltRadius(i, open and C.bolt_r_open or C.bolt_r_locked)
    self.bolts[i]._open = open and true or false
end

--- Bolzen i auf Radius rG (in G, 04 §2); für die Lösebewegung (Sequence.BoltRadius).
function Scene:SetBoltRadius(i, rG)
    local b = self.bolts[i]
    local r = rG * K()
    local phi = Scene.Angle(i, self.n, 0)
    b:ClearAllPoints()
    b:SetPoint("CENTER", self.gate, "CENTER", math.cos(phi) * r, math.sin(phi) * r)
    b._r = rG
end

--- Alpha der Rune und des Zustands (Rand, Marke) einer Fassung, ohne die Ansicht neu zu setzen (Animation).
function Scene:SetSocketAlpha(i, runeAlpha, stateAlpha)
    local s = self.sockets[i]
    if runeAlpha then s.rune:SetAlpha(runeAlpha) end
    if stateAlpha then
        s.rim:SetAlpha(stateAlpha); s.mark:SetAlpha(stateAlpha)
        s.lockFx:SetAlpha(stateAlpha * CFG().lock_fx_alpha)
    end
end

--- Runengröße einer Fassung als Faktor von rune_size (Setzen-Animation 04 §6.2; 1 = Ruhe).
function Scene:SetRuneScale(i, scale)
    local size = CFG().rune_size * K() * scale
    self.sockets[i].rune:SetSize(size, size)
end

--- Zeigt eine Fassung. view = { rune, alpha, rimCell, rimColor, markCell, markColor, stateAlpha, selected, lockFx }.
function Scene:ShowSocket(i, view)
    local C, R = CFG(), ArcadiaNexus.TS_Renderer
    local s = self.sockets[i]
    s._view = view
    if view.rune and view.rune > 0 then
        ArcadiaNexus.TS_Runes.Apply(s.rune, view.rune, "light")
        if s.rune.SetDesaturated then s.rune:SetDesaturated(C.rune_desaturate and true or false) end
        s.rune:SetVertexColor(C.rune_tint[1], C.rune_tint[2], C.rune_tint[3], 1)
        s.rune:SetAlpha(view.alpha or 1)
        s.rune:Show()
    else
        s.rune:Hide()
    end
    if view.rimCell then
        R.SetCell(s.rim, C.media.socket_states, view.rimCell)
        local c = view.rimColor
        s.rim:SetVertexColor(c[1], c[2], c[3], 1)
        s.rim:SetAlpha(view.stateAlpha or 1)
        s.rim:Show()
    else
        s.rim:Hide()
    end
    if view.markCell then
        R.SetCell(s.mark, C.media.marks, view.markCell)
        local c = view.markColor
        s.mark:SetVertexColor(c[1], c[2], c[3], 1)
        s.mark:SetAlpha(view.stateAlpha or 1)
        s.mark:Show()
    else
        s.mark:Hide()
    end
    if view.lockFx and self.lockFxInfo then
        s.lockFx:SetAlpha((view.stateAlpha or 1) * C.lock_fx_alpha)
        s.lockFx:Show()
    else
        s.lockFx:Hide()
    end
    local sc = C.color_select
    s.select:SetVertexColor(sc[1], sc[2], sc[3], 1)
    if view.selected then s.select:Show() else s.select:Hide() end
end

--- Geschlossenes Tor (Platten, Kern, Glanz) oder Endpose „offen“ (Kammer, Adern hell, Augen an).
function Scene:SetGateOpen(open)
    local C = CFG()
    for _, t in ipairs({ self.plateL, self.plateR, self.core, self.coreGlow }) do
        if open then t:Hide() else t:Show() end
    end
    self.coreGlow:SetAlpha((C.core_pulse_min + C.core_pulse_max) / 2)
    self.veins:SetAlpha(open and C.veins_alpha_open or (C.veins_alpha_min + C.veins_alpha_max) / 2)
    self.innerGlow:SetAlpha(open and 1 or 0)
    self:SetInnerRing(open and C.inner_ring_alpha or 0, 0)
    for _, e in ipairs(self.eyes) do
        e:SetAlpha(C.eye_alpha_open)
        if open then e:Show() else e:Hide() end
    end
    self.open = open and true or false
end

--- Grundzustand: Tor zu, θ = 0, Zoom 1, Platten zu, Kern an, alle Bolzen gesperrt (04 §7).
function Scene:Reset()
    self:SetZoom(1)
    self:SetTheta(0)
    self:SetPlateSlide(0)
    -- Reduzierte Bewegung blendet die Platten aus, auch ein Abbruch mittendrin darf sie nicht so stehen lassen (N-039).
    self.plateL:SetAlpha(1)
    self.plateR:SetAlpha(1)
    self:SetCore(1, 1)
    self.innerGlow:SetAlpha(0)
    self.flash:SetAlpha(0)
    self:HideSparks()
    self:SetGateOpen(false)
    for i = 1, math.min(self.n or 0, self.MAX) do self:SetBolt(i, false); self:SetRuneScale(i, 1) end
    for i = 1, self.MAX do self:SetGlow(i, 0) end
end

--- Idle zeigt nur Wand und Rahmen (02 §5), im Spiel das Tor.
function Scene:SetGateShown(shown)
    if shown then self.gate:Show() else self.gate:Hide() end
end

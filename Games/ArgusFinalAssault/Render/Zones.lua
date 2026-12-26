local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Warnzonen (Phase 6.5, E-6-4, AFA-FX-05)
    Games/ArgusFinalAssault/Render/Zones.lua

    Zeichnet jede Warnzone der Simulation (st.zones) mit den kachelbaren Warnstreifen FX-05: Textur im Wrap-Modus
    REPEAT, Kachelgröße CFG.zone.tile WE, Streifen laufen (UV-Lauf) und pulsieren (Alpha). Kreise über eine
    Kreismaske, Rechtecke ohne Maske. Farbe: Vorwarnung Bernstein, im letzten Viertel Rot und schneller; Einschlag
    kurzer roter Blitz, der in Zones.LINGER ausblendet. Eigene Texturen (Hochwasser), weil SpritePool keine Masken
    kennt. Ebene back, Unterebene −6 (unter Bodenzielen, Hindernissen und Boss; über dem Hintergrund).
    Rein lesend; Zeitbasis = Simulationszeit (Pause friert ein).
]]

local A = ArcadiaNexus
local ZV = {}
A.AFA_ZoneView = ZV

local MASK_TEX = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local STEP = 1 / 60
local min, sin = math.min, math.sin
local TWO_PI = 2 * math.pi

ZV.items, ZV.shown = {}, 0

local function CFG() return A.AFA_Renderer.CFG end

--- Anzeige einer Zone zum Zeitpunkt age (s seit Anlage). Rückgabe: r, g, b, alpha, uvShift.
function ZV.Look(z, age, C)
    local warn = z.warn
    if age >= warn then                                   -- Einschlag: roter Blitz, blendet aus
        local f = 1 - min(1, (age - warn) / A.AFA_Zones.LINGER)
        return 1, 0.15, 0.1, C.strikeAlpha * f, age * C.scroll
    end
    local late = age >= warn * 0.75
    local hz = late and C.pulseHz * 2 or C.pulseHz
    local base = C.alpha[1] + (C.alpha[2] - C.alpha[1]) * min(1, age / warn)
    local a = base * (1 - C.pulse + C.pulse * (0.5 + 0.5 * sin(age * hz * TWO_PI)))
    if late then return 1, 0.25, 0.1, a, age * C.scroll end
    return 1, 0.75, 0.2, a, age * C.scroll
end

local function Item(frame, i)
    local it = ZV.items[i]
    if it then return it end
    local t = frame:CreateTexture(nil, "ARTWORK", nil, -6)
    local m = frame:CreateMaskTexture()
    m:SetTexture(MASK_TEX, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(t)
    it = { tex = t, mask = m, masked = false, path = nil }
    ZV.items[i] = it
    return it
end

--- Zonen zeichnen. frame = Ebenen-Frame (layers.back).
function ZV:Draw(frame, st, alpha, k)
    local C, path = CFG().zone, A.AFA_Media.Get(CFG().zone.asset).path
    local t = st.time - (1 - alpha) * STEP
    local zs = st.zones
    local n = 0
    for i = 1, zs.n do
        local z = zs.active[i]
        local age = z.t - (1 - alpha) * STEP
        if age < 0 then age = 0 end
        n = n + 1
        local it = Item(frame, n)
        local tx = it.tex
        if it.path ~= path then
            tx:SetTexture(path, "REPEAT", "REPEAT")
            if not tx:GetTexture() then tx:SetTexture(path) end
            it.path = path
        end
        local w, h = z.rect and z.w or z.r * 2, z.rect and z.h or z.r * 2
        local r, g, b, a, shift = ZV.Look(z, age, C)
        tx:SetSize(w * k, h * k)
        tx:SetPoint("CENTER", frame, "BOTTOMLEFT", z.x * k, z.y * k)
        tx:SetTexCoord(shift, shift + w / C.tile, 0, h / C.tile)
        tx:SetVertexColor(r, g, b, a)
        if z.rect and it.masked then tx:RemoveMaskTexture(it.mask); it.masked = false
        elseif not z.rect and not it.masked then tx:AddMaskTexture(it.mask); it.masked = true end
        tx:Show()
        it.zone = z
    end
    for i = n + 1, ZV.shown do ZV.items[i].tex:Hide(); ZV.items[i].zone = nil end
    ZV.shown = n
    ZV.t = t
end

--- Szene verlassen: Texturen verstecken und Datei lösen.
function ZV:Flush()
    for i = 1, #ZV.items do
        local it = ZV.items[i]
        it.tex:Hide()
        if it.path then it.tex:SetTexture(nil); it.path = nil end
        it.zone = nil
    end
    ZV.shown = 0
end

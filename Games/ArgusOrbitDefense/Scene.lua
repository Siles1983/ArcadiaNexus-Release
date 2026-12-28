-- ============================================================
--  ArgusOrbitDefense – Scene.lua
--  Teil des Renderers: alles im Feld, was es in 1.3.0 nicht gab (Naaru-Kristall, Kristalle, Konvoi, Minen, Bosse).
--  Dinge sind gemalte Bilder; Warnungen (Linien, Kreise, Strahl) und Lebensbalken bleiben gezeichnete Formen.
--  Schreibt nie in den Spielzustand.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
local R = ArcadiaNexus.AOD_Renderer

local DISC  = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ART   = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusOrbitDefense\\Assets\\"
local NAARU, SHARD, TRANSPORT, MINE = ART .. "aod_naaru", ART .. "aod_shard", ART .. "aod_transport", ART .. "aod_mine"
local BOSS1, BOSS1_GUN, BOSS1_CORE = ART .. "aod_boss_1", ART .. "aod_boss_1_gun", ART .. "aod_boss_1_core"
local BOSS2, PLATE = ART .. "aod_boss_2", ART .. "aod_boss_plate"
local BOSS3, BOSS3_CORE = ART .. "aod_boss_3", ART .. "aod_boss_3_core"
local pi = math.pi

-- Drei Ebenen: "low" unter den Felsen (Warnungen), "mid" für die Dinge selbst, "high" für Abdeckungen und Balken darüber. Jede hält wiederverwendete Texturen und Linien.
local function Layer(level)
    local field = R._fieldFrame
    local f = CreateFrame("Frame", nil, field)
    f:SetAllPoints(field)
    f:SetFrameLevel(field:GetFrameLevel() + level)
    f:EnableMouse(false)
    return { frame = f, tex = {}, line = {}, nt = 0, nl = 0 }
end

function R:_CreateScene()
    if not self._fieldFrame then return end
    self._low, self._mid, self._high = Layer(2), Layer(4), Layer(6)
end

local function Tex(layer, path, x, y, w, h, c, alpha, rot)
    layer.nt = layer.nt + 1
    local t = layer.tex[layer.nt]
    if not t then
        t = layer.frame:CreateTexture(nil, "ARTWORK", nil, math.min(7, math.floor(layer.nt / 12)))
        layer.tex[layer.nt] = t
    end
    if t._path ~= path then t:SetTexture(path); t._path = path end
    t:SetSize(w, h)
    t:SetPoint("CENTER", R._fieldFrame, "BOTTOMLEFT", x, y)
    t:SetVertexColor(c[1], c[2], c[3], alpha or 1)
    t:SetRotation(rot or 0)
    t:Show()
end
local function Disc(layer, x, y, radius, c, alpha) Tex(layer, DISC, x, y, radius * 2, radius * 2, c, alpha) end
local function Box(layer, x, y, w, h, c, alpha, rot) Tex(layer, WHITE, x, y, w, h, c, alpha, rot) end

local function Line(layer, x1, y1, x2, y2, thick, c, alpha)
    layer.nl = layer.nl + 1
    local l = layer.line[layer.nl]
    if not l then l = layer.frame:CreateLine(nil, "OVERLAY"); layer.line[layer.nl] = l end
    l:SetThickness(thick)
    l:SetColorTexture(c[1], c[2], c[3], alpha or 1)
    l:SetStartPoint("BOTTOMLEFT", R._fieldFrame, x1, y1)
    l:SetEndPoint("BOTTOMLEFT", R._fieldFrame, x2, y2)
    l:Show()
end

local function Arc(layer, x, y, radius, from, to, thick, c, alpha)
    local steps = math.max(3, math.ceil(math.abs(to - from) * radius / 14))
    local px, py = x + math.cos(from) * radius, y + math.sin(from) * radius
    for i = 1, steps do
        local a = from + (to - from) * i / steps
        local nx, ny = x + math.cos(a) * radius, y + math.sin(a) * radius
        Line(layer, px, py, nx, ny, thick, c, alpha)
        px, py = nx, ny
    end
end

local function Pips(layer, x, y, hp, max, c)
    for i = 1, max do Box(layer, x + (i - (max + 1) / 2) * 11, y, 8, 4, c, i <= hp and 1 or 0.2) end
end

local HOLY, GOLD, FEL, HOT = { 0.79, 0.65, 1 }, { 1, 0.86, 0.5 }, { 0.49, 0.94, 0.24 }, { 1, 0.45, 0.2 }
local WHITEC, HURT = { 1, 1, 1 }, { 1, 0.45, 0.45 }

local function DrawBoss1(low, mid, high, b, L)
    if b.mode == "aim" then
        -- Zwei Linien zeigen die Bahn des Rammstoßes.
        local dx, dy = math.cos(b.face), math.sin(b.face)
        for _, side in ipairs({ -54, 54 }) do
            local x, y = b.x - dy * side, b.y + dx * side
            Line(low, x, y, x + dx * 900, y + dy * 900, 3, HOT, 0.8)
        end
    end
    local rot = b.face + pi / 2
    Tex(mid, BOSS1, b.x, b.y, 128, 128, WHITEC, 1, rot)
    if L:TurretsLeft(b) > 0 then Tex(high, BOSS1_CORE, b.x, b.y, 38, 38, WHITEC, 1, rot) end      -- Kern noch verschlossen
    for i, part in ipairs(b.parts) do
        local x, y = L:TurretPos(b, i)
        if part.hp > 0 then Pips(high, x, y - 20, part.hp, math.max(3, part.hp), FEL)
        else Tex(high, BOSS1_GUN, x, y, 31, 31, WHITEC, 1, rot) end
    end
    if b.mode == "stun" then Arc(high, b.x, b.y, 66, 0, 2 * pi, 3, GOLD, 0.7) end
end

local function DrawBoss2(mid, b, L)
    Tex(mid, BOSS2, b.x, b.y, 64, 64, WHITEC)
    for i, part in ipairs(b.parts) do
        -- Beschädigte Platten werden blasser, eine nachwachsende kündigt sich an.
        local alpha = part.hp > 0 and 0.4 + 0.2 * part.hp or part.back < 1.5 and 0.25
        if alpha then
            local a = L:PlateAngle(b, i)
            Tex(mid, PLATE, b.x + math.cos(a) * L.PLATE_RADIUS, b.y + math.sin(a) * L.PLATE_RADIUS, 64, 64, WHITEC, math.min(1, alpha), a + pi / 2)
        end
    end
end

local function DrawBoss3(low, mid, high, b, L)
    if b.mode == "warn" or b.mode == "beam" then
        local x, y = b.x + math.cos(b.beam) * 900, b.y + math.sin(b.beam) * 900
        if b.mode == "warn" then
            Line(low, b.x, b.y, x, y, 2, HOT, 0.9)
            -- Kurzer Bogen: in diese Richtung dreht der Strahl.
            Arc(low, b.x, b.y, 90, b.beam, b.beam + b.dir * 0.7, 3, HOT, 0.8)
        else
            Line(low, b.x, b.y, x, y, L.BEAM_WIDTH * 2 + 6, HOT, 0.45); Line(low, b.x, b.y, x, y, L.BEAM_WIDTH, WHITEC, 0.95)
        end
    end
    local rot = b.face + pi / 2
    Tex(mid, BOSS3, b.x, b.y, 110, 110, WHITEC, 1, rot)
    -- Der Kern liegt erst in der dritten Phase offen; mit dem Strahl glüht er durch.
    if L:BossPhase(b) < 3 then Tex(high, BOSS3_CORE, b.x, b.y, 39.5, 39.5, WHITEC, b.mode == "rest" and 1 or 0.35, rot) end
end

function R:_DrawScene(gs)
    local low, mid, high, L = self._low, self._mid, self._high, ArcadiaNexus.AOD_Logic
    if not low then return end
    for _, layer in ipairs({ low, mid, high }) do layer.nt, layer.nl = 0, 0 end
    local m = gs and gs.mission
    if gs then
        for _, rock in ipairs(gs.meteors) do
            if rock.fuse then
                -- Reichweite der Explosion, solange der Fels glüht
                Disc(low, rock.x, rock.y, L.FEL_RADIUS, FEL, 0.14 + 0.1 * math.sin(rock.fuse * 30))
                Arc(low, rock.x, rock.y, L.FEL_RADIUS, 0, 2 * pi, 2, FEL, 0.9)
            end
            if rock.core then Tex(high, SHARD, rock.x, rock.y, 19, 19, WHITEC) end
        end
        for _, o in ipairs(gs.shards or {}) do
            local alpha = o.lifetime < 3 and math.floor(o.lifetime * 6) % 2 == 0 and 0.35 or 1
            Disc(low, o.x, o.y, 17, HOLY, 0.25 * alpha); Tex(mid, SHARD, o.x, o.y, 26, 26, WHITEC, alpha)
        end
        for _, o in ipairs(gs.mines or {}) do
            local ready = o.arm <= 0
            if o.fuse and math.floor(o.fuse * 14) % 2 == 0 then Disc(low, o.x, o.y, 17, HOT, 0.9) end
            Tex(mid, MINE, o.x, o.y, 24, 24, WHITEC, ready and 1 or 0.45)
            if ready then Arc(low, o.x, o.y, L.MINE_BLAST, 0, 2 * pi, o.fuse and 2 or 1, FEL, o.fuse and 0.9 or 0.25) end
        end
        if m and m.crystal then
            local c = m.crystal
            Arc(low, c.x, c.y, 42, 0, 2 * pi, 2, HOLY, 0.5)
            Disc(low, c.x, c.y, 40, HOLY, c.hurt > 0 and 0.6 or 0.14)
            Tex(mid, NAARU, c.x, c.y, 56, 84, WHITEC)
            Pips(high, c.x, c.y - 50, c.hp, L.CRYSTAL_HP, HOLY)
        end
        if m and m.ships then
            for i = 1, 9 do Box(low, gs.fieldW - 4, gs.fieldH / 2 + (i - 5) * 12, 4, 7, HOLY, 0.8) end
            for _, ship in ipairs(m.ships) do
                Tex(mid, TRANSPORT, ship.x, ship.y, 48, 30, ship.hurt > 0 and HURT or WHITEC)
                Pips(high, ship.x, ship.y - 21, ship.hp, L.CONVOY_HP, GOLD)
            end
        end
        local b = gs.boss
        if b then
            if b.id == 1 then DrawBoss1(low, mid, high, b, L) elseif b.id == 2 then DrawBoss2(mid, b, L) else DrawBoss3(low, mid, high, b, L) end
        end
    end
    for _, layer in ipairs({ low, mid, high }) do
        for i = layer.nt + 1, #layer.tex do layer.tex[i]:Hide() end
        for i = layer.nl + 1, #layer.line do layer.line[i]:Hide() end
    end
end

-- ── Explosion und Druckwelle ──────────────────────────────────
-- Beide Bilder sind weiß und werden eingefärbt; ihr Rand liegt bei FX_EDGE der halben Bildbreite.
local FX = { burst = ART .. "aod_fx_burst", ring = ART .. "aod_fx_ring" }
local FX_EDGE, FX_MAX = 120 / 128, 40

--- step(p) liefert zu p = 0 … 1 Größe und Deckung.
function R:_Effect(name, x, y, dur, c, step)
    local field = self._fieldFrame
    if not field then return end
    self._effects = self._effects or {}
    local fx
    for _, f in ipairs(self._effects) do if not f:IsShown() then fx = f; break end end
    if not fx then
        if #self._effects >= FX_MAX then return end
        fx = CreateFrame("Frame", nil, field)
        fx:SetFrameLevel(field:GetFrameLevel() + 8)
        fx:EnableMouse(false)
        fx._tex = fx:CreateTexture(nil, "OVERLAY")
        fx._tex:SetAllPoints(fx)
        fx._tex:SetBlendMode("ADD")
        self._effects[#self._effects + 1] = fx
    end
    fx._tex:SetTexture(FX[name])
    fx._tex:SetVertexColor(c[1], c[2], c[3])
    fx._tex:SetRotation(math.random() * 2 * pi)
    fx:ClearAllPoints()
    fx:SetPoint("CENTER", field, "BOTTOMLEFT", x, y)
    local function show(p)
        local size, alpha = step(p)
        fx:SetSize(size / FX_EDGE, size / FX_EDGE)
        fx:SetAlpha(alpha)
    end
    show(0)
    fx:Show()
    local elapsed = 0
    ArcadiaNexus.GameLoop.Animate(fx, function(dt, f)
        elapsed = elapsed + dt
        if elapsed >= dur then f:Hide(); return false end
        show(elapsed / dur)
    end, { maxDt = 0.25 })
end

--- Druckwelle: Der Ring läuft genau bis zum Wirkungsradius und verblasst dort.
function R:_Ring(x, y, radius, r, g, b)
    self:_Effect("ring", x, y, 0.4, { r, g, b }, function(p)
        return radius * 2 * math.min(1, 0.2 + p * 1.6), 0.8 * (1 - p)
    end)
end

function R:_Burst(x, y, size, c)
    self:_Effect("burst", x, y, 0.28, c, function(p)
        return size * (0.45 + 0.55 * math.sqrt(p)), 0.9 * (1 - p * p)
    end)
end

function R:_ClearScene()
    self:_DrawScene(nil)
    for _, fx in ipairs(self._effects or {}) do
        ArcadiaNexus.GameLoop.StopAnimation(fx)
        fx:Hide()
    end
end

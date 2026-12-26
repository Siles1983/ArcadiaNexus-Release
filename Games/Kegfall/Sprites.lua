local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Kegfall
    Games/Kegfall/Sprites.lua
    Zeichnet das Feld: Rebuild(board) einmal je Level, Sync(board, events, dt) je Bild. Auch das Testspiel des Editors nutzt sie.

    Alles ist gemalt (assets/kf_*, docs/GDD/Kegfall/01_GDD.md §16); aus Flächen und Linien sind nur Marken, Schienen, Seile, der Uhrzeiger, der
    Haltebalken und der Funke. Alles kommt aus Pools; im laufenden Level entsteht nichts Neues, sobald sie warm sind.
]]

ArcadiaNexus.KF_Sprites = {}
local View = {}
View.__index = View

local F = ArcadiaNexus.KF_LevelFormat
local T = F.TILE
local ART = "Interface\\AddOns\\ArcadiaNexus\\Games\\Kegfall\\assets\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- Hebel und Teil tragen dieselbe Farbe und denselben Buchstaben.
local LETTER = { A = { 1, 0.45, 0.3 }, B = { 0.35, 0.7, 1 }, C = { 0.5, 0.95, 0.45 }, D = { 0.85, 0.55, 1 } }
local STEEL, FOAM, LIGHT = { 0.42, 0.45, 0.5 }, { 0.82, 0.93, 1 }, { 1, 0.86, 0.55 }
local LINE, COPPER, SHUT, GOLD = { 0.12, 0.08, 0.06 }, { 0.78, 0.45, 0.24 }, { 0.38, 0.4, 0.44 }, { 1, 0.82, 0.3 }

--- parent: Fenster mit 448 × 416 px; backdrop: Rückwand der Halle mitzeichnen (Testspiel im Editor, im Spiel malt sie der Renderer)
function ArcadiaNexus.KF_Sprites.New(parent, backdrop)
    return setmetatable({ parent = parent, backdrop = backdrop, pools = { art = {}, tex = {}, disc = {}, line = {}, text = {} }, fixed = {}, moving = {}, fx = {} }, View)
end

-- ============================================================
-- Pools
-- ============================================================
local function Create(self, kind)
    if kind == "art" then return self.parent:CreateTexture(nil, "ARTWORK")
    elseif kind == "tex" then
        local tex = self.parent:CreateTexture(nil, "ARTWORK")
        tex:SetTexture(WHITE)
        return tex
    elseif kind == "disc" then
        local tex = self.parent:CreateTexture(nil, "ARTWORK")
        tex:SetTexture(WHITE)
        local mask = self.parent:CreateMaskTexture()
        mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(tex)
        tex:AddMaskTexture(mask)
        return tex
    elseif kind == "line" then
        return self.parent:CreateLine(nil, "ARTWORK")
    end
    return self.parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
end

local function Take(self, kind, owner)
    local obj = table.remove(self.pools[kind]) or Create(self, kind)
    obj:SetAlpha(1)
    obj:Show()
    owner[#owner + 1] = { kind, obj }
    return obj
end

local function Release(self, owner)
    for i = #owner, 1, -1 do
        local kind, obj = owner[i][1], owner[i][2]
        obj:Hide()
        table.insert(self.pools[kind], obj)
        owner[i] = nil
    end
end

local function Move(self, obj, x, y)
    obj:ClearAllPoints()
    obj:SetPoint("TOPLEFT", self.parent, "TOPLEFT", x, -y)
end

local function Box(self, owner, x, y, w, h, color, layer, sub, kind)
    local tex = Take(self, kind or "tex", owner)
    tex:SetDrawLayer(layer or "ARTWORK", sub or 0)
    tex:SetVertexColor(color[1], color[2], color[3])
    tex:SetSize(w, h)
    Move(self, tex, x, y)
    return tex
end

--- Gemaltes Bild; Ausschnitt, Drehung und Entsättigung stehen danach auf Anfang.
local function Art(self, owner, name, x, y, w, h, layer, sub)
    local tex = Box(self, owner, x, y, w, h, { 1, 1, 1 }, layer, sub, "art")
    tex:SetTexture(ART .. name, "CLAMP", "CLAMP", "TRILINEAR")
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetRotation(0)
    tex:SetDesaturated(false)
    return tex
end

--- Das Bild zeigt nach rechts; d < 0 spiegelt es.
local function Face(tex, d)
    if d < 0 then tex:SetTexCoord(1, 0, 0, 1) else tex:SetTexCoord(0, 1, 0, 1) end
end

local function Stretch(self, line, x1, y1, x2, y2)
    line:SetStartPoint("TOPLEFT", self.parent, x1, -y1)
    line:SetEndPoint("TOPLEFT", self.parent, x2, -y2)
end

local function Stroke(self, owner, x1, y1, x2, y2, thick, color, layer, sub)
    local line = Take(self, "line", owner)
    line:SetDrawLayer(layer or "ARTWORK", sub or 0)
    line:SetColorTexture(color[1], color[2], color[3])
    line:SetThickness(thick)
    Stretch(self, line, x1, y1, x2, y2)
    return line
end

local function Text(self, owner, x, y, text, color)
    local fs = Take(self, "text", owner)
    fs:SetText(text)
    fs:SetTextColor(color[1], color[2], color[3])
    fs:ClearAllPoints()
    fs:SetPoint("CENTER", self.parent, "TOPLEFT", x, -y)
    return fs
end

--- Kleine Marke mit dem Buchstaben von Hebel, Weiche oder Klappe; MoveMark setzt ihre Mitte.
local function Mark(self, owner, letter)
    return { disc = Box(self, owner, 0, 0, 14, 14, LINE, "ARTWORK", 3, "disc"), text = Text(self, owner, 0, 0, letter, LETTER[letter]) }
end

local function MoveMark(self, mark, x, y)
    Move(self, mark.disc, x - 7, y - 7)
    mark.text:ClearAllPoints()
    mark.text:SetPoint("CENTER", self.parent, "TOPLEFT", x, -y)
end

-- ============================================================
-- Fester Aufbau
-- ============================================================
function View:Clear()
    Release(self, self.fixed); Release(self, self.moving)
    for i = #self.fx, 1, -1 do Release(self, self.fx[i].owner); self.fx[i] = nil end
    self.board = nil
end

function View:Rebuild(board)
    self:Clear()
    self.board = board
    local map, own = board.map, self.fixed
    self.valves, self.levers, self.switches, self.flaps, self.planks, self.pipes = {}, {}, {}, {}, {}, {}
    self.belts, self.vents, self.hops, self.kettle, self.lifts, self.cart, self.needle = {}, {}, {}, {}, {}, nil, nil
    if self.backdrop then      -- Ausschnitt des Felds aus dem 560 × 436 großen Bild
        Art(self, own, "kf_hall_" .. board.def.hall, 0, 0, F.W * T, F.H * T, "BACKGROUND", 0):SetTexCoord(4 / 560, 452 / 560, 10 / 436, 426 / 436)
    end
    for y = 0, F.H - 1 do
        for x = 0, F.W - 1 do
            local key, px, py = F.Key(x, y), x * T, y * T
            if map.ladder[key] then Art(self, own, "kf_ladder", px, py, T, T, "BORDER") end
            if map.floor[key] == true then      -- das Bild ist zwei Kacheln breit
                Art(self, own, "kf_girder", px, py, T, 16):SetTexCoord(x % 2 / 2, x % 2 / 2 + 0.5, 0, 1)
            end
            self:_BuildExtras(board, x, y, key, px, py)
            local valve, lever, switch, flap = map.valves[key], map.levers[key], map.switches[key], map.flaps[key]
            if valve then
                local part = { open = Art(self, own, "kf_valve_open", px, py, T, T, "ARTWORK", 1), shut = Art(self, own, "kf_valve_shut", px, py, T, T, "ARTWORK", 1) }
                Text(self, own, px + 14, py + 17, valve, { 1, 1, 1 })
                self.valves[valve] = part
            elseif lever then
                self.levers[key] = { letter = lever, x = px + 16, y = py + 20, py = py, art = Art(self, own, "kf_lever", px, py, T, T, "ARTWORK", 2), mark = Mark(self, own, lever) }
            elseif switch then
                self.switches[key] = { letter = switch, x = px + 16, y = py + 20, py = py, arrow = Art(self, own, "kf_switch", px, py, T, T, "ARTWORK", 2), mark = Mark(self, own, switch) }
            elseif flap then
                local part = { letter = flap, x = px + 16, y = py + 5, px = px, py = py, shut = Art(self, own, "kf_flap", px, py, T, 16, "ARTWORK", 1),
                    open = Art(self, own, "kf_flap_open", px, py, 16, T, "ARTWORK", 1), mark = Mark(self, own, flap) }
                self.flaps[key] = part
            end
            if map.planks[key] then      -- zwei Kacheln hoch; unter einem Träger nur die untere Hälfte
                local low = F.Floor(map, board.gear, x, y)
                local tex = Art(self, own, "kf_planks", px, low and py or py - T, T, low and T or T * 2, "ARTWORK", 3)
                if low then tex:SetTexCoord(0, 1, 0.5, 1) end
                self.planks[key] = { tex = tex, x = px + T / 2, y = py + T }
            end
        end
    end
    for i, pipe in ipairs(map.pipes) do
        local px, py = pipe.x * T, pipe.y * T
        self.pipes[i] = { px = px, py = py, art = Art(self, own, "kf_pipe", px, py, T, T, "ARTWORK", 5) }
        Face(self.pipes[i].art, pipe.dir)
        if pipe.valve ~= "0" then Text(self, own, px + (pipe.dir < 0 and 18 or 14), py + 12, pipe.valve, { 1, 1, 1 }) end      -- 0: lässt sich nicht abstellen
    end
    for i, lift in ipairs(map.lifts) do
        local px, top, bottom = lift.x * T, lift.top * T, lift.bottom * T
        for _, dx in ipairs({ 1, 29 }) do Box(self, own, px + dx, top - T, 2, bottom - top + T, SHUT, "BORDER") end
        self.lifts[i] = { x = px, plate = Art(self, own, "kf_lift", px, bottom, T, 16, "ARTWORK", 3), rope = Box(self, own, px + 15, top - T, 2, 10, SHUT, "BORDER", 1) }
    end
    local ex, ey = map.exit.x * T, map.exit.y * T
    self.exitShut = Art(self, own, "kf_exit_shut", ex - 2, ey - 16, 36, 48, "ARTWORK", -2)
    self.exitOpen = Art(self, own, "kf_exit_open", ex - 2, ey - 16, 36, 48, "ARTWORK", -2)
    if board.def.goal == "pressure" then self:_BuildKettle(map) end

    self:_BuildActors()
    self:Sync(board)
end

--- Der Kessel füllt ein volles Rechteck aus Mauerkacheln. Andere Formen gibt es nur in Entwürfen des Editors, dort bleiben es Flächen.
function View:_BuildKettle(map)
    local own, x1, y1, x2, y2, count = self.fixed, F.W, F.H, -1, -1, 0
    for y = 0, F.H - 1 do
        for x = 0, F.W - 1 do
            if map.solid[F.Key(x, y)] then
                x1, y1, x2, y2, count = math.min(x1, x), math.min(y1, y), math.max(x2, x), math.max(y2, y), count + 1
            end
        end
    end
    if count == 0 then return end
    local w, h = x2 - x1 + 1, y2 - y1 + 1
    if count ~= w * h then
        for y = y1, y2 do
            for x = x1, x2 do
                if map.solid[F.Key(x, y)] then self.kettle[#self.kettle + 1] = Box(self, own, x * T, y * T, T, T, COPPER, "ARTWORK", 1) end
            end
        end
        return
    end
    local name = h > w and "kf_kettle_tall" or w > h and "kf_kettle_wide" or "kf_kettle_small"
    self.kettle[1] = Art(self, own, name, x1 * T, y1 * T, w * T, h * T, "ARTWORK", 1)
    -- Mitte der leeren Scheibe im Bild
    local cx, cy = (x1 + w / 2) * T, y1 * T + h * T * (h > w and 0.3255 or 0.5273)
    Art(self, own, "kf_gauge", cx - 14, cy - 14, 28, 28, "ARTWORK", 2)
    self.needle = { x = cx, y = cy, line = Stroke(self, own, cx, cy, cx, cy - 1, 2, LINE, "ARTWORK", 3) }
end

--- Teile aus Halle 2 und 3: Schaum, Band, Mauer, Prellbock, Düse, Hopfen, Karren
function View:_BuildExtras(board, x, y, key, px, py)
    local map, own = board.map, self.fixed
    if map.foam[key] then
        Art(self, own, "kf_foam", px, py - 8, T, 16, "ARTWORK", 2):SetTexCoord(x % 4 / 4, x % 4 / 4 + 0.25, 0, 1)      -- vier Kacheln je Bild
    elseif map.belts[key] then
        Art(self, own, "kf_belt", px, py, T, 16, "ARTWORK", 1)
        for i = 0, 1 do
            local arrow = Art(self, own, "kf_belt_arrow", px, py - 1, 8, 8, "ARTWORK", 2)
            Face(arrow, map.belts[key])
            table.insert(self.belts, { px = px, py = py, i = i, dir = map.belts[key], arrow = arrow })
        end
    end
    if map.solid[key] then
        if board.def.goal ~= "pressure" then      -- sonst ist es der Kessel
            local low = map.solid[F.Key(x, y - 1)] or F.Floor(map, board.gear, x, y)      -- die Mauer reicht zwei Kacheln hoch
            local tex = Art(self, own, "kf_wall", px, low and py or py - T, T, low and T or T * 2, "ARTWORK", 1)
            if low then tex:SetTexCoord(0, 1, 0.5, 1) end
        end
    elseif map.bumpers[key] then
        Art(self, own, "kf_bumper", px, py, T, T, "ARTWORK", 1)
    elseif map.vents[key] then
        Art(self, own, "kf_vent", px, py + 16, T, 16, "ARTWORK", 2)
        self.vents[key] = { x = x, px = px, bottom = py + 22, steam = Art(self, own, "kf_steam", px + 4, py, 23, 41, "OVERLAY", -1) }
    elseif map.hops[key] then
        self.hops[key] = Art(self, own, "kf_hop", px, py, T, T, "ARTWORK", 1)
    elseif map.carts[key] then
        Art(self, own, "kf_cart", px - 4, py - 8, 40, 40, "ARTWORK", 1)
        self.cart = Text(self, own, px + 16, py + 14, "", { 1, 1, 1 })
    end
end

function View:_SyncExtras(board)
    local Logic, t = ArcadiaNexus.KF_Logic, board.levelTime
    for _, b in ipairs(self.belts) do
        Move(self, b.arrow, b.px + math.min(T - 8, (b.i * 16 + b.dir * t * 40) % T), b.py - 1)
    end
    for _, vent in pairs(self.vents) do
        local state = Logic:Steam(board, vent.x)
        vent.steam:SetShown(state ~= nil)
        if state then
            -- Vorwarnung: ein kleines, flackerndes Wölkchen
            local on, beat = state == "on", math.floor(t * 12) % 2
            local w, h = on and 23 + beat * 2 or 8, on and 41 or 11 + beat * 3
            vent.steam:SetSize(w, h)
            vent.steam:SetAlpha(on and 0.95 or 0.6)
            Move(self, vent.steam, vent.px + T / 2 - w / 2, vent.bottom - h)
        end
    end
    for key, tex in pairs(self.hops) do tex:SetShown(not board.hops[key]) end
    for i, lift in ipairs(self.lifts) do
        local y, top = Logic:LiftY(board, i), (board.map.lifts[i].top - 1) * T
        Move(self, lift.plate, lift.x, y)
        lift.rope:SetHeight(math.max(1, y - top))
    end
    local p = board.pressure
    for _, tex in ipairs(self.kettle) do tex:SetVertexColor(1, 1 - p * 0.55, 1 - p * 0.6) end
    if self.needle then      -- von links unten im Uhrzeigersinn nach rechts unten
        local n, a = self.needle, math.rad(135 + 270 * math.min(1, p))
        Stretch(self, n.line, n.x, n.y, n.x + math.cos(a) * 8, n.y + math.sin(a) * 8)
    end
    if self.cart then self.cart:SetText(board.stats.loaded .. "/" .. board.def.need) end
end

-- ============================================================
-- Bewegtes
-- ============================================================
local POSES = { "front", "side", "run1", "run2", "jump", "climb1", "climb2", "turn" }

function View:_BuildActors()
    local own = self.moving
    self.kegs = {}
    local function Part(w, h, color, sub, kind) return Box(self, own, 0, 0, w, h, color, "OVERLAY", sub, kind) end
    self.gnome, self.turnT = {}, 0
    for _, pose in ipairs(POSES) do self.gnome[pose] = Art(self, own, "kf_gnome_" .. pose, 0, 0, 36, 36, "OVERLAY", 4) end
    self.ringBack = Part(30, 6, { 0, 0, 0 }, 6)
    self.ring = Part(28, 4, { 0.4, 1, 0.45 }, 7)
    self.flash = Box(self, own, 0, 0, F.W * T, F.H * T, { 1, 0.1, 0.05 }, "OVERLAY", 7)
    self.flashT = 0
end

function View:_Keg(i)
    local keg = self.kegs[i]
    if not keg then
        keg = Art(self, self.moving, "kf_keg", 0, 0, 28, 28, "OVERLAY", 0)
        self.kegs[i] = keg
    end
    return keg
end

local function Tint(tex, c) tex:SetVertexColor(c[1], c[2], c[3]) end

function View:_SyncParts(board)
    local gear = board.gear
    for valve, part in pairs(self.valves) do
        local closed = board.closed[valve] == true
        part.open:SetShown(not closed); part.shut:SetShown(closed)
    end
    for _, lever in pairs(self.levers) do
        local state = gear[lever.letter]
        local side = (state == "left" or state == "open") and -1 or 1
        Face(lever.art, side)
        MoveMark(self, lever.mark, lever.x - side * 9, lever.py + 8)
    end
    for _, sw in pairs(self.switches) do
        local d = gear[sw.letter] == "left" and -1 or 1
        Face(sw.arrow, d)
        MoveMark(self, sw.mark, sw.x - d * 8, sw.py + 7)      -- über dem Schaft
    end
    for _, flap in pairs(self.flaps) do
        local shut = gear[flap.letter] == "closed"
        flap.shut:SetShown(shut); flap.open:SetShown(not shut)
        MoveMark(self, flap.mark, flap.px + (shut and 16 or 24), flap.py + 23)
    end
    for key, wall in pairs(self.planks) do wall.tex:SetShown(board.walls[key] == true) end
    for i, pipe in ipairs(self.pipes) do
        local def = board.map.pipes[i]
        local closed = board.closed[def.valve] == true
        local shake = not closed and board.timers[i] < ArcadiaNexus.KF_Logic.WARN and math.sin(board.timers[i] * 60) * 2 or 0
        Move(self, pipe.art, pipe.px + shake, pipe.py)
        pipe.art:SetDesaturated(closed)
        Tint(pipe.art, closed and { 0.6, 0.6, 0.6 } or shake ~= 0 and { 1, 0.85, 0.5 } or { 1, 1, 1 })
    end
    local open = ArcadiaNexus.KF_Logic:ExitOpen(board)
    self.exitShut:SetShown(not open); self.exitOpen:SetShown(open)
end

--- Vor dem Start und nach dem Sieg schaut er zum Spieler. animT läuft nur, während er sich bewegt; auf der Leiter hält er also still.
local function Pose(board, turning)
    local p = board.player
    if board.levelTime == 0 or board.state == "LEVEL_WON" then return "front" end
    if p.state == "CLIMB" then return math.floor(p.animT * 6) % 2 == 0 and "climb1" or "climb2" end
    if p.state == "AIR" then return "jump" end
    if turning then return "turn" end
    if p.moving then return math.floor(p.animT * 9) % 2 == 0 and "run1" or "run2" end
    return "side"
end

function View:_SyncGnome(board, dt)
    local p, hold = board.player, board.hold > 0
    local x, y = p.x, p.y
    self.turnT = p.moving and 0 or math.max(0, self.turnT - dt)
    local pose = Pose(board, hold or self.turnT > 0)
    for name, tex in pairs(self.gnome) do tex:SetShown(name == pose) end
    local g = self.gnome[pose]
    g:SetAlpha((p.invuln <= 0 or math.floor(p.invuln * 10) % 2 == 0) and 1 or 0.3)
    -- von hinten und von vorn wird nicht gespiegelt
    if pose == "side" or pose == "run1" or pose == "run2" or pose == "jump" then Face(g, p.dir) end
    Move(self, g, x - 18, y - 35)
    self.ringBack:SetShown(hold); self.ring:SetShown(hold)
    if hold then
        Move(self, self.ringBack, x - 15, y - 47); Move(self, self.ring, x - 14, y - 46)
        self.ring:SetWidth(math.max(1, 28 * math.min(1, board.hold / ArcadiaNexus.KF_Logic.HOLD)))
    end
end

--- events und dt nur im laufenden Spiel; ohne sie wird nur der Stand gezeigt.
function View:Sync(board, events, dt)
    self:_SyncParts(board)
    self:_SyncExtras(board)
    for i, k in ipairs(board.kegs) do
        local keg = self:_Keg(i)
        Move(self, keg, k.x - 14, k.y - 14)
        keg:SetRotation(-k.roll / 12)
        keg:Show()
    end
    for i = #board.kegs + 1, #self.kegs do self.kegs[i]:Hide() end
    for _, ev in ipairs(events or {}) do self:_Effect(ev) end
    self:_SyncGnome(board, dt or 0)
    self:_SyncEffects(dt or 0)
end

-- ============================================================
-- Kurze Effekte: Funke vom Hebel zum Teil, Dauben, Punkte, roter Blitz
-- ============================================================
function View:_Add(life, update)
    local fx = { t = 0, life = life, update = update, owner = {} }
    self.fx[#self.fx + 1] = fx
    return fx.owner
end

--- Bild, das in life Sekunden von der Größe w1 auf w2 wächst und verblasst; ratio ist Höhe durch Breite, foot stellt es auf y.
function View:_Puff(name, x, y, w1, w2, ratio, life, foot)
    local tex
    local own = self:_Add(life, function(f)
        local w = w1 + (w2 - w1) * f
        tex:SetSize(w, w * ratio)
        tex:SetAlpha(1 - f * f)
        Move(self, tex, x - w / 2, y - w * ratio * (foot and 1 or 0.5))
    end)
    tex = Art(self, own, name, x - w1 / 2, y - w1 * ratio * (foot and 1 or 0.5), w1, w1 * ratio, "OVERLAY", 1)
end

function View:_Effect(ev)
    if ev.type == "lever" then
        self.turnT = 0.25
        local from = self.levers[ev.key]
        for _, parts in ipairs({ self.switches, self.flaps }) do
            for _, part in pairs(parts) do
                if part.letter == ev.letter then
                    local spark
                    local own = self:_Add(0.45, function(f)
                        Move(self, spark, from.x + (part.x - from.x) * f - 6, from.y + (part.y - from.y) * f - 6)
                    end)
                    spark = Box(self, own, from.x - 6, from.y - 6, 12, 12, LETTER[ev.letter], "OVERLAY", 7, "disc")
                end
            end
        end
    elseif ev.type == "break" then
        self:_Puff("kf_fx_foam", ev.x, ev.y, 18, 46, 1, 0.4)
        self:_Puff("kf_keg_broken", ev.x, ev.y, 28, 32, 1, 0.25)
        local staves = {}
        local own = self:_Add(0.45, function(f)
            for i, tex in ipairs(staves) do
                local side = i % 2 == 0 and 1 or -1
                Move(self, tex, ev.x - 4 + side * f * (8 + i * 6), ev.y - 8 - math.sin(f * math.pi) * (6 + i * 5) + f * 10)
                tex:SetRotation(side * (i + f * 5))
                tex:SetAlpha(1 - f)
            end
        end)
        for i = 1, 4 do staves[i] = Art(self, own, "kf_fx_stave", ev.x - 4, ev.y - 8, 8, 16, "OVERLAY", 2) end
    elseif ev.type == "wall" then
        local wall = self.planks[ev.key]
        self:_Puff("kf_fx_dust", wall.x, wall.y, 26, 52, 0.5, 0.5, true)
    elseif ev.type == "jump" then
        local p = self.board.player
        self:_Puff("kf_fx_dust", p.x, p.y, 12, 24, 0.5, 0.3, true)
    elseif ev.points then
        local fs
        local own = self:_Add(0.9, function(f)
            fs:ClearAllPoints()
            fs:SetPoint("CENTER", self.parent, "TOPLEFT", ev.x, -(ev.y - 22 - f * 24))
            fs:SetAlpha(1 - f * f)
        end)
        fs = Text(self, own, ev.x, ev.y - 22, "+" .. ev.points, GOLD)
    elseif ev.type == "hit" or ev.type == "boil" then self.flashT = 0.35 end
end

--- Zeile in der Feldmitte, bis das nächste Level gezeichnet wird
function View:Banner(text)
    Box(self, self.moving, 0, 176, F.W * T, 64, { 0, 0, 0 }, "OVERLAY", 7):SetAlpha(0.8)
    Text(self, self.moving, F.W * T / 2, 208, text, GOLD):SetDrawLayer("OVERLAY", 7)
end

function View:_SyncEffects(dt)
    for i = #self.fx, 1, -1 do
        local fx = self.fx[i]
        fx.t = fx.t + dt
        if fx.t >= fx.life then
            Release(self, fx.owner)
            table.remove(self.fx, i)
        else fx.update(fx.t / fx.life) end
    end
    self.flashT = math.max(0, self.flashT - dt)
    self.flash:SetShown(self.flashT > 0)
    self.flash:SetAlpha(self.flashT)
end

local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Goblin Blast
    Games/GoblinBlast/Sprites.lua
    Zeichnet ein Board: Feld als feste Kacheln, alles Bewegliche über einen Vorrat wiederverwendeter Texturen.
    Benutzt vom Spiel (Renderer.lua) und vom Testspiel des Editors (/angbedit).

    local view = ArcadiaNexus.GB_Sprites.New(holder, tile)
    view:Rebuild(board)   Boden, Mauern, Blöcke, Schienen, Zündschnur, Ausgang (nach jeder Änderung am Feld)
    view:Sync(board)      Bänder, Loren, Bomben, Explosionen, Verbesserungen, Gegner, Goblin (jedes Bild)
    view:Clear()

    Alle Bilder sind gemalt (assets/gb_*).
]]

local ART = "Interface\\AddOns\\ArcadiaNexus\\Games\\GoblinBlast\\assets\\"
-- Gemalte Figuren: 48 px auf der 36er-Kachel, Füße knapp über ihrer Unterkante; beim Laufen heben sie sich mit jedem Schritt.
-- LIFT gilt für 48 px; größere Bilder rücken so weit höher, dass ihre Unterkante gleich bleibt.
local FIGURE, LIFT, HOP = 48 / 36, 7 / 36, 2 / 36
-- Vier Laufbilder je Figur; das erste gilt auch im Stehen. Von vorn: Stand, linker Schritt, Stand, rechter Schritt.
local function Steps(name) return { name, name .. "_step", name, name .. "_step2" } end
local function SideSteps(name) return { name .. "_step", name, name .. "_step", name } end
-- Laufbilder je Blickrichtung; nach rechts gelten die gespiegelten Bilder nach links.
local function Views(front, name)
    local side = SideSteps(name .. "_side")
    return { down = Steps(front), up = Steps(name .. "_up"), left = side, right = side }
end
local GOBLIN = Views("gb_goblin_down", "gb_goblin")
local KOBOLD = Views("gb_kobold", "gb_kobold")
local GHOST_SIDE = { "gb_ghost_side" }   -- schwebt, darum ohne Schritte
local GHOST = { down = { "gb_ghost" }, up = { "gb_ghost_up" }, left = GHOST_SIDE, right = GHOST_SIDE }
local RAT_SIDE = SideSteps("gb_rat")
local RAT = { down = { "gb_rat_down" }, up = { "gb_rat_up" }, left = RAT_SIDE, right = RAT_SIDE }
local GOBLIN_STEPS = 10
local BARON_SIDE = { "gb_boss_cartbaron_side" }   -- sitzt in seiner Lore, darum ohne Schritte
local BARON = { down = { "gb_boss_cartbaron" }, up = { "gb_boss_cartbaron_up" }, left = BARON_SIDE, right = BARON_SIDE }
--- steps 0 rollt, statt zu stapfen.
local function Boss(views, steps) return { views = views, wide = 72 / 36, steps = steps } end

-- views: Laufbilder je Blickrichtung; swap: von vorn und hinten ist jeder zweite Schritt das gespiegelte Bild;
-- wide: Breite in Kacheln; steps: Schritte je Sekunde.
-- default: Gegner des Endlos-Modus.
local ENEMY_LOOK = {
    default = { views = KOBOLD, steps = 6 },
    kobold  = { views = KOBOLD, steps = 5 },
    rat     = { views = RAT, wide = 60 / 36, swap = true, steps = 8 },
    ogre    = { views = Views("gb_ogre", "gb_ogre"), wide = 60 / 36, steps = 3 },
    ghost   = { views = GHOST, steps = 2, alpha = 0.75 },
    bomber  = { views = Views("gb_bomber", "gb_bomber"), steps = 6 },
    ratking = Boss(Views("gb_boss_ratking", "gb_boss_ratking"), 7),
    powderogre = Boss(Views("gb_boss_powderogre", "gb_boss_powderogre"), 4),
    cartbaron  = Boss(BARON, 0),
    overseer   = Boss(Views("gb_boss_overseer", "gb_boss_overseer"), 5),
}
-- Blöcke nach Zelltyp
local BLOCK_LOOK = {
    [1] = "gb_wall", [2] = "gb_crate", [3] = "gb_crate_iron", [4] = "gb_crate_cracked", [5] = "gb_keg", [6] = "gb_boiler",
}
local BLAST_TIME, BLAST_FADE = 0.45, 0.16   -- Dauer einer Explosion (GB_Logic), davon Ausblenden am Ende
-- Vierteldrehungen im Uhrzeigersinn: Band (gemalt nach rechts), Schienenkurve (gemalt von rechts nach unten)
local TURN  = { right = 0, down = 1, left = 2, up = 3 }
local CORNERS = { [0] = { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }   -- Bildecken, ab links oben im Uhrzeigersinn
local BELT_SPEED = 1.5   -- Kacheln je Sekunde, wie das Band schiebt

ArcadiaNexus.GB_Sprites = {}
local G = ArcadiaNexus.GB_Sprites
G.__index = G

function G.New(holder, tile)
    return setmetatable({ holder = holder, tile = tile, cells = {}, sprites = {}, pool = {},
        lines = {}, labels = {}, belts = {}, rails = {}, signals = {} }, G)
end

function G:_Place(region, tx, ty)
    local t = self.tile
    region:ClearAllPoints()
    region:SetPoint("CENTER", self.holder, "TOPLEFT", tx * t + t / 2, -(ty * t + t / 2))
end

--- Laufbild und Höhe (0 bis 1) zur Laufzeit animT; am höchsten in der Mitte jedes Schrittbilds.
local function Walk(art, moving, animT, steps)
    if not moving or steps == 0 then return art[1], 0 end
    local phase = animT * steps
    return art[math.floor(phase) % 4 + 1] or art[1], math.abs(math.sin((phase - 0.5) * math.pi / 2))
end

--- Figur auf ihren Platz setzen. Weiter unten Stehende verdecken die darüber, der Goblin die Gegner seiner Reihe.
function G:_PlaceFigure(tex, x, y, hop, front, wide, mirrored)
    tex:SetDrawLayer("OVERLAY", math.max(-7, math.min(6, math.floor(y + 0.5) - 6 + front)))
    wide = wide or FIGURE
    tex:SetSize(self.tile * wide, self.tile * wide)
    if mirrored then tex:SetTexCoord(1, 0, 0, 1) else tex:SetTexCoord(0, 1, 0, 1) end
    self:_Place(tex, x, y - LIFT - (wide - FIGURE) / 2 - HOP * hop)
end

function G:_Acquire(ref)
    local tex = self.sprites[ref]
    if not tex then
        tex = table.remove(self.pool) or self.holder:CreateTexture(nil, "ARTWORK")
        tex:Show()
        self.sprites[ref] = tex
    end
    return tex
end

function G:_Release(ref, tex)
    tex:Hide()
    tex:SetVertexColor(1, 1, 1, 1)
    tex:SetAlpha(1)
    tex:SetTexCoord(0, 1, 0, 1)
    self.pool[#self.pool + 1] = tex
    self.sprites[ref] = nil
end

function G:Clear()
    for ref, tex in pairs(self.sprites) do self:_Release(ref, tex) end
    if self.player then self.player:Hide() end
    if self.shield then self.shield:Hide() end
    if self.floor then self.floor:Hide() end
    if self.spark then self.spark:Hide() end
    for _, list in ipairs({ self.belts, self.rails, self.signals, self.lines, self.labels }) do
        for _, region in ipairs(list) do region:Hide() end
    end
end

--- Bild um turn Vierteldrehungen im Uhrzeigersinn drehen; shift schiebt es in seiner eigenen Laufrichtung weiter.
local function Turn(tex, turn, shift)
    local ul, ur, lr, ll = CORNERS[-turn % 4], CORNERS[(1 - turn) % 4], CORNERS[(2 - turn) % 4], CORNERS[(3 - turn) % 4]
    tex:SetTexCoord(ul[1] - shift, ul[2], ll[1] - shift, ll[2], ur[1] - shift, ur[2], lr[1] - shift, lr[2])
end

--- Kachel flach auf dem Boden (Band, Schiene) aus einer der Listen.
function G:_FloorTile(list, i, x, y)
    local tex = list[i]
    if not tex then
        tex = self.holder:CreateTexture(nil, "BORDER", nil, -1)
        tex:SetSize(self.tile, self.tile)
        list[i] = tex
    end
    self:_Place(tex, x, y)
    tex:Show()
    return tex
end

--- Stück Zündschnur von der Mitte der Kachel a zur Mitte der Nachbarkachel b; der Anteil burned davon ist schon abgebrannt.
function G:_Rope(i, a, b, burned)
    local tex = self.lines[i]
    if not tex then
        tex = self.holder:CreateTexture(nil, "BORDER")
        tex:SetTexture(ART .. "gb_fuse")
        self.lines[i] = tex
    end
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local width = self.tile / 4
    local length = self.tile * (1 - burned) + width   -- halbe Breite über jede Mitte hinaus schließt die Ecken
    tex:SetSize(dx ~= 0 and length or width, dy ~= 0 and length or width)
    Turn(tex, dy ~= 0 and 1 or 0, 0)
    self:_Place(tex, a[1] + dx * (1 + burned) / 2, a[2] + dy * (1 + burned) / 2)
    tex:Show()
end

--- Schienen, Zündschnur und die Beschriftung der Blöcke. Nur in der Kampagne belegt.
function G:_RebuildDecor(board)
    local Logic, lines, labels, rails, signals = ArcadiaNexus.GB_Logic, 0, 0, 0, 0
    local function Label(x, y, text)
        labels = labels + 1
        local fs = self.labels[labels]
        if not fs then
            fs = self.holder:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")   -- weiß mit Kontur, auf jedem Block lesbar
            self.labels[labels] = fs
        end
        fs:SetText(text)
        self:_Place(fs, x, y)
        fs:Show()
    end
    self.fuse = nil
    if board.mode == "campaign" then
        for y = 0, Logic.GRID_H - 1 do
            for x = 0, Logic.GRID_W - 1 do
                local key, cell = Logic.CellKey(x, y), board.grid[y][x]
                if board.rails[key] then
                    -- Kurve, wenn sich genau eine waagerechte und eine senkrechte Nachbarschiene treffen; Enden bleiben gerade.
                    local right, left = board.rails[Logic.CellKey(x + 1, y)], board.rails[Logic.CellKey(x - 1, y)]
                    local down, up = board.rails[Logic.CellKey(x, y + 1)], board.rails[Logic.CellKey(x, y - 1)]
                    rails = rails + 1
                    local tex = self:_FloorTile(self.rails, rails, x, y)
                    if (right or left) and (down or up) then
                        tex:SetTexture(ART .. "gb_rail_curve")
                        Turn(tex, right and (down and 0 or 3) or (down and 1 or 2), 0)
                    else
                        tex:SetTexture(ART .. "gb_rail_straight")
                        Turn(tex, (down or up) and 1 or 0, 0)
                    end
                    if board.stations[key] then   -- Haltestelle: Signallampe oben rechts, neben dem Gleis
                        signals = signals + 1
                        local lamp = self.signals[signals]
                        if not lamp then
                            lamp = self.holder:CreateTexture(nil, "BORDER", nil, 1)
                            lamp:SetTexture(ART .. "gb_signal")
                            lamp:SetSize(self.tile * 0.5, self.tile * 0.5)
                            self.signals[signals] = lamp
                        end
                        self:_Place(lamp, x + 0.36, y - 0.36)
                        lamp:Show()
                    end
                end
                if cell == Logic.TARGET then
                    Label(x + 0.32, y + 0.30, board.targets[key].hp)   -- übrige Treffer unten rechts, neben Drehrad und Klappe
                end
            end
        end
        if board.goal == "escape" then
            local path = ArcadiaNexus.GB_LevelFormat.FusePath(board.def)
            self.fuse = { first = lines + 1, count = #path - 1, path = path }
            for i = 1, #path - 1 do
                local a, b = path[i], path[i + 1]
                lines = lines + 1
                self:_Rope(lines, a, b, 0)
            end
        end
    end
    for i = lines + 1, #self.lines do self.lines[i]:Hide() end
    for i = labels + 1, #self.labels do self.labels[i]:Hide() end
    for i = rails + 1, #self.rails do self.rails[i]:Hide() end
    for i = signals + 1, #self.signals do self.signals[i]:Hide() end
    if self.spark and not self.fuse then self.spark:Hide() end
end

function G:Rebuild(board)
    local Logic, t = ArcadiaNexus.GB_Logic, self.tile
    local campaign = board.mode == "campaign"
    -- Ein Boden je Halle unter dem ganzen Feld; der Endlos-Modus spielt in Halle 1.
    if not self.floor then
        self.floor = self.holder:CreateTexture(nil, "BACKGROUND", nil, -1)
        self.floor:SetSize(Logic.GRID_W * t, Logic.GRID_H * t)
        self.floor:SetPoint("TOPLEFT", self.holder, "TOPLEFT", 0, 0)
    end
    self.floor:SetTexture(ART .. "gb_floor_" .. (campaign and board.def.hall or 1))
    self.floor:Show()
    for y = 0, Logic.GRID_H - 1 do
        for x = 0, Logic.GRID_W - 1 do
            local key = Logic.CellKey(x, y)
            local tex = self.cells[key]
            if not tex then
                tex = self.holder:CreateTexture(nil, "BACKGROUND")
                tex:SetSize(t, t)
                tex:SetPoint("TOPLEFT", self.holder, "TOPLEFT", x * t, -y * t)
                self.cells[key] = tex
            end
            -- Kisten mit Ausgang sehen aus wie alle anderen.
            local cell = board.grid[y][x]
            local look = BLOCK_LOOK[cell]
            if cell == Logic.TARGET and board.targets[key].kind == "safe" then look = "gb_safe" end
            if look then
                tex:SetTexture(ART .. look)
                tex:Show()
            else tex:Hide() end
        end
    end
    local open = campaign and Logic:ExitOpen(board)
    if open and not self.exit then
        self.exit = self.holder:CreateTexture(nil, "BORDER")
        self.exit:SetTexture(ART .. "gb_exit")
        self.exit:SetSize(t, t)
    end
    if open then
        self:_Place(self.exit, board.exit.x, board.exit.y)
        self.exit:Show()
    elseif self.exit then self.exit:Hide() end
    self:_RebuildDecor(board)
end

--- Förderbänder laufen in ihre Richtung; die Zündschnur wird vom Start her kürzer.
function G:_SyncDecor(board, now)
    local used, t = 0, self.tile
    for key, dir in pairs(board.belts or {}) do
        used = used + 1
        local tex = self:_FloorTile(self.belts, used, key % 100, math.floor(key / 100))
        if not tex._painted then
            tex._painted = true
            tex:SetTexture(ART .. "gb_belt", "REPEAT", "CLAMP")   -- eigenes Bild, in Laufrichtung nahtlos
        end
        Turn(tex, TURN[dir], now * BELT_SPEED % 1)
    end
    for i = used + 1, #self.belts do self.belts[i]:Hide() end
    local fuse = self.fuse
    if fuse and fuse.count > 0 then
        local burned = math.min(fuse.count, math.max(0, board.levelTime / board.fuse * fuse.count))
        local at = math.min(fuse.count, math.floor(burned) + 1)   -- dieses Stück brennt gerade
        for i = 1, fuse.count do
            if i < at then self.lines[fuse.first + i - 1]:Hide()
            else self:_Rope(fuse.first + i - 1, fuse.path[i], fuse.path[i + 1], i == at and burned - at + 1 or 0) end
        end
        if not self.spark then
            self.spark = self.holder:CreateTexture(nil, "BORDER", nil, 2)
            self.spark:SetTexture(ART .. "gb_fx_spark")
        end
        local a, b, part = fuse.path[at], fuse.path[at + 1], burned - at + 1
        local size = t * (0.8 + 0.12 * math.sin(now * 22))
        self.spark:SetSize(size, size)
        self:_Place(self.spark, a[1] + (b[1] - a[1]) * part, a[2] + (b[2] - a[2]) * part)
        self.spark:Show()
    end
end

function G:Sync(board)
    local t, now, seen = self.tile, GetTime(), {}
    self:_SyncDecor(board, now)

    for _, cart in ipairs(board.carts or {}) do
        seen[cart] = true
        local tex = self:_Acquire(cart)
        tex:SetDrawLayer("ARTWORK", 2)
        tex:SetTexture(ART .. "gb_cart")
        tex:SetVertexColor(1, 1, 1)
        tex:SetSize(t * 40 / 36, t * 40 / 36)
        self:_Place(tex, cart.px, cart.py)
    end

    for _, pu in pairs(board.powerups) do
        seen[pu] = true
        local tex = self:_Acquire(pu)
        tex:SetDrawLayer("BORDER", 3)
        tex:SetTexture(ART .. "gb_pu_" .. pu.kind)
        tex:SetVertexColor(1, 1, 1)
        local size = t * 32 / 36 * (1 + 0.05 * math.sin(now * 4))
        tex:SetSize(size, size)
        self:_Place(tex, pu.x, pu.y)
    end

    -- Bomben (Puls, schneller kurz vor der Explosion)
    for _, b in ipairs(board.bombs) do
        seen[b] = true
        local tex = self:_Acquire(b)
        tex:SetDrawLayer("ARTWORK", 0)
        tex:SetTexture(ART .. "gb_bomb")
        tex:SetVertexColor(1, 1, 1)
        local size = (t - 4) * (1 + 0.08 * math.sin(now * (b.t < 0.8 and 25 or 8)))
        tex:SetSize(size, size)
        if b.cart then tex:SetDrawLayer("ARTWORK", 3) end
        self:_Place(tex, b.px or b.gx, (b.py or b.gy) - (b.cart and 9 / 36 or 0))   -- in der Lore: in ihrer Öffnung
    end

    -- Explosionen: Feuerball in der Mitte und an gesprengten Blöcken, dazwischen Strahlen mit Spitze am freien Ende.
    for _, e in ipairs(board.explosions) do
        local hit, mid = {}, e.cells[1]
        for _, c in ipairs(e.cells) do hit[ArcadiaNexus.GB_Logic.CellKey(c.x, c.y)] = true end
        local alpha = math.min(1, math.max(0, e.t / BLAST_FADE))
        local grow = 0.75 + 0.25 * math.min(1, math.max(0, (BLAST_TIME - e.t) / 0.1))
        for _, c in ipairs(e.cells) do
            seen[c] = true
            local tex = self:_Acquire(c)
            tex:SetVertexColor(1, 1, 1)
            tex:SetAlpha(alpha)
            if c.tex == "explosion" then
                tex:SetDrawLayer("ARTWORK", 5)
                tex:SetTexture(ART .. "gb_fx_blast")
                tex:SetTexCoord(0, 1, 0, 1)
                tex:SetSize(t * 1.6 * grow, t * 1.6 * grow)
            else
                local dx = c.tex == "explosion_h" and (c.x > mid.x and 1 or -1) or 0
                local dy = dx == 0 and (c.y > mid.y and 1 or -1) or 0
                tex:SetDrawLayer("ARTWORK", 4)
                tex:SetTexture(ART .. (hit[ArcadiaNexus.GB_Logic.CellKey(c.x + dx, c.y + dy)] and "gb_fx_beam" or "gb_fx_tip"))
                Turn(tex, dx ~= 0 and 1 - dx or (dy > 0 and 1 or 3), 0)
                tex:SetSize(t, t)
            end
            self:_Place(tex, c.x, c.y)
        end
    end

    for _, e in ipairs(board.enemies) do
        seen[e] = true
        local tex, look = self:_Acquire(e), ENEMY_LOOK[e.kind] or ENEMY_LOOK.default
        local image, hop = Walk(look.views[e.dir] or look.views.down, e.moving, e.animT, look.steps)
        tex:SetTexture(ART .. image)
        tex:SetVertexColor(1, 1, 1)
        local mirrored = e.dir == "right" and look.views.right ~= nil
        if look.swap and e.moving and (e.dir == "up" or e.dir == "down") then
            mirrored = math.floor(e.animT * look.steps) % 2 == 1
        end
        self:_PlaceFigure(tex, e.px, e.py, hop, 0, look.wide, mirrored)
        -- Unverwundbar nach einem Treffer: blinkt wie der Goblin.
        tex:SetAlpha((e.invuln or 0) > 0 and math.floor(now * 8) % 2 == 0 and 0.35 or look.alpha or 1)
        -- Oger nach dem ersten Treffer rot; der Lorenbaron ist dunkel, solange ihn nichts verletzt.
        if e.kind == "ogre" and e.hp == 1 then tex:SetVertexColor(1, 0.35, 0.25) end
        if e.armored then tex:SetVertexColor(0.55, 0.50, 0.45) end
    end

    for ref, tex in pairs(self.sprites) do
        if not seen[ref] then self:_Release(ref, tex) end
    end

    local p, pt = board.player, self.player
    if not pt then
        pt = self.holder:CreateTexture(nil, "OVERLAY", nil, 1)
        self.player = pt
    end
    pt:SetAlpha(p.invuln > 0 and math.floor(now * 8) % 2 == 0 and 0.35 or 1)
    local image, hop = Walk(GOBLIN[p.dir] or GOBLIN.down, p.moving, p.animT, GOBLIN_STEPS)
    pt:SetTexture(ART .. image)
    self:_PlaceFigure(pt, p.px, p.py, hop, 1, nil, p.dir == "right")
    pt:Show()
    if p.shield and not self.shield then
        self.shield = self.holder:CreateTexture(nil, "OVERLAY", nil, 7)
        self.shield:SetTexture(ART .. "gb_fx_shield")
        self.shield:SetSize(t * 1.75, t * 1.75)
    end
    if self.shield then
        self:_Place(self.shield, p.px, p.py - LIFT)
        self.shield:SetAlpha(0.75 + 0.15 * math.sin(now * 3))
        if p.shield then self.shield:Show() else self.shield:Hide() end
    end
end

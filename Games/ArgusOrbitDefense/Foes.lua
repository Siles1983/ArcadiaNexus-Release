-- ============================================================
--  ArgusOrbitDefense – Foes.lua
--  Die Legion (GDD §7): Jäger, Minenleger, Schildträger, Minen und drei Bosse. Keine UI.
--
--  Gegner stehen in state.hunters. kind = nil (Jäger wie in 1.3.0) | "mine" | "shield".
--  Winkel der Gegner (face) sind Flugrichtungen: 0 = rechts, gegen den Uhrzeiger.
--  state.boss = { id, x, y, radius, hp, max, total, mode, t, … }; total = Kern samt Geschützen (Anzeige, Punkte, Phasen).
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
local Logic = ArcadiaNexus.AOD_Logic

Logic.FOE_KINDS = { hunter = { hp = 1, radius = 10 }, mine = { hp = 2, radius = 12 }, shield = { hp = 2, radius = 13 } }
Logic.SHIELD_ARC     = math.rad(65)   -- halbe Breite des Schilds
Logic.SHIELD_TURN    = 1.1            -- Rad/s
Logic.MINE_EVERY     = 4.0
Logic.MINE_MAX       = 4              -- je Minenleger
Logic.MINE_LIFETIME  = 20
Logic.MINE_SENSE     = 30             -- Schiff näher als das: Zünder läuft
Logic.MINE_FUSE      = 0.5
Logic.MINE_BLAST     = 45
Logic.BOSS_HP_MUL    = { easy = 0.8, normal = 1, hard = 1.25 }

local rand, pi = Logic.Rand, math.pi

local function AngleDiff(a, b) return (a - b + pi) % (2 * pi) - pi end
local function Turn(from, to, step)
    local d = AngleDiff(to, from)
    if math.abs(d) <= step then return to end
    return from + (d > 0 and step or -step)
end
local function Aim(from, to) return math.atan2(to.y - from.y, to.x - from.x) end

function Logic:_SpawnHunter(x, y, def, state, kind)
    local spd = rand(self.HUNTER_SPEED_MIN, self.HUNTER_SPEED_MAX)
    local ang = math.random() * pi * 2
    local h = {
        x = x, y = y,
        vx = math.cos(ang) * spd * 0.5, vy = math.sin(ang) * spd * 0.5,
        radius     = self.FOE_KINDS[kind or "hunter"].radius,
        shootTimer = rand(2.0, math.max(2.0, def.hunterShootRate or 4.0)),
        points     = self.HUNTER_POINTS,
        maxSpeed   = spd,
        thrusting  = false,
    }
    if kind then
        h.kind, h.hp = kind, self.FOE_KINDS[kind].hp
        h.maxSpeed = kind == "mine" and 95 or 55
        if kind == "shield" then h.face = Aim(h, state.ship) end
    end
    table.insert(state.hunters, h)
    return h
end

function Logic:_FoeShot(state, x, y, ang, speed, actions)
    table.insert(state.hunterBullets, { x = x, y = y, vx = math.cos(ang) * speed, vy = math.sin(ang) * speed, angle = ang + pi / 2,
        radius = self.HUNTER_BULLET_RADIUS, lifetime = self.HUNTER_BULLET_LIFETIME * self.HUNTER_BULLET_SPEED / speed })
    table.insert(actions, { type = "hunter_shoot" })
end

function Logic:_LayMine(state, x, y)
    table.insert(state.mines, { x = x, y = y, radius = 8, arm = 0.8, lifetime = self.MINE_LIFETIME })
end

-- ── Gegner bewegen ───────────────────────────────────────────
local function Push(h, ax, ay, dt)
    h.vx, h.vy = h.vx + ax * dt, h.vy + ay * dt
    local spd = math.sqrt(h.vx^2 + h.vy^2)
    if spd > h.maxSpeed then h.vx, h.vy = h.vx / spd * h.maxSpeed, h.vy / spd * h.maxSpeed end
end

function Logic:_UpdateFoes(state, dt, actions, W, H)
    local ship, layers = state.ship, 0
    for _, h in ipairs(state.hunters) do
        local dx, dy = ship.x - h.x, ship.y - h.y
        local dist = math.sqrt(dx * dx + dy * dy)
        local ax, ay = 0, 0
        h.thrusting = ship.alive and dist > 1
        if h.thrusting then
            ax, ay = dx / dist * self.HUNTER_ACCEL, dy / dist * self.HUNTER_ACCEL
            if h.kind == "mine" then
                -- Abstand halten: weg vom Schiff, heran oder quer daran vorbei
                if dist < 170 then ax, ay = -ax, -ay elseif dist < 260 then ax, ay = -ay, ax end
            end
        end
        if h.kind == "shield" then
            if ship.alive then h.face = Turn(h.face, Aim(h, ship), self.SHIELD_TURN * dt) end
            ax, ay = math.cos(h.face) * 60, math.sin(h.face) * 60
        end
        Push(h, ax, ay, dt)
        self.Move(h, dt, W, H)

        if h.kind == "mine" then layers = layers + 1 end
        h.shootTimer = h.shootTimer - dt
        if h.shootTimer <= 0 and ship.alive then
            if h.kind == "mine" then
                h.shootTimer = h.shootTimer + self.MINE_EVERY
                if #state.mines < self.MINE_MAX * layers then self:_LayMine(state, h.x, h.y) end
            else
                local rate = state.diffDef.hunterShootRate or 4.0
                h.shootTimer = h.shootTimer + rand(rate * 0.7, rate * 1.3)
                self:_FoeShot(state, h.x, h.y, Aim(h, ship), self.HUNTER_BULLET_SPEED, actions)
            end
        end
    end

    for _, mine in ipairs(state.mines) do
        mine.lifetime = mine.lifetime - dt
        mine.arm = math.max(0, mine.arm - dt)
        if mine.lifetime <= 0 then mine.dead = true end
        if mine.fuse then
            mine.fuse = mine.fuse - dt
            if mine.fuse <= 0 then
                mine.dead = true
                table.insert(actions, { type = "blast", x = mine.x, y = mine.y, radius = self.MINE_BLAST })
                if self.Dist2(mine, ship) <= (self.MINE_BLAST + ship.radius)^2 then self:_HurtShip(state, actions) end
            end
        elseif mine.arm <= 0 and ship.alive and self.Dist2(mine, ship) <= (self.MINE_SENSE + ship.radius)^2 then
            mine.fuse = self.MINE_FUSE
        end
    end
    self.Sweep(state.mines)
    if state.boss then self["_Boss" .. state.boss.id](self, state, state.boss, dt, actions, W, H) end
end

-- ── Treffer ──────────────────────────────────────────────────
function Logic:_HitFoe(state, h, damage, how, actions)
    if h.dead then return end
    h.hp = (h.hp or 1) - damage
    if h.hp > 0 then table.insert(actions, { type = "foe_hit", x = h.x, y = h.y }); return end
    h.dead = true
    self:AddScore(state, math.floor(h.points * state.scoreFac))
    table.insert(actions, { type = "hunter_destroyed", hunter = h, bomb = how == "bomb" or nil })
    table.insert(actions, { type = "stat_hunter" })
    if how ~= "bomb" then self:_MaybeDropPowerUp(h.x, h.y, 0.50, state) end
end

function Logic:_ShootFoes(state, actions)
    for _, b in ipairs(state.bullets) do
        for _, h in ipairs(state.hunters) do
            if not h.dead and self.Hit(b, h) then
                b.dead = true
                -- Der Schild hält ab, was gegen die Blickrichtung fliegt; Seite und Rücken sind offen.
                if h.kind == "shield" and math.abs(AngleDiff(math.atan2(-b.vy, -b.vx), h.face)) < self.SHIELD_ARC then
                    table.insert(actions, { type = "blocked", x = b.x, y = b.y })
                else self:_HitFoe(state, h, 1, "shot", actions) end
                break
            end
        end
        for _, mine in ipairs(state.mines) do
            if not b.dead and not mine.dead and self.Hit(b, mine) then
                b.dead, mine.dead = true, true
                table.insert(actions, { type = "mine_destroyed", x = mine.x, y = mine.y })
            end
        end
        if state.boss and not b.dead then self:_ShootBoss(state, state.boss, b, actions) end
    end
end

-- ── Bosse ────────────────────────────────────────────────────
Logic.BOSSES = {
    { radius = 40, hp = 14, parts = 3, partHp = 4 },    -- 1 Der Schildbrecher: Geschütze, dann Kern
    { radius = 24, hp = 34, parts = 4, plateHp = 3 },   -- 2 Die Frostmatriarchin: vier kreisende Eisplatten
    { radius = 36, hp = 54 },                           -- 3 Der Weltenspalter: drei Phasen
}
Logic.PLATE_RADIUS, Logic.PLATE_ARC, Logic.PLATE_REGROW = 50, math.rad(32), 7
Logic.BEAM_WIDTH, Logic.BEAM_TURN = 5, 0.6

function Logic:_SpawnBoss(state, id)
    local def, mul = self.BOSSES[id], self.BOSS_HP_MUL[state.difficulty] or 1
    local W, H = state.fieldW, state.fieldH
    local b = { id = id, x = W / 2, y = id == 3 and H / 2 or H - 100, vx = 0, vy = 0, radius = def.radius, face = -pi / 2,
        hp = math.floor(def.hp * mul + 0.5), mode = "drift", t = 4, shotT = 2, addT = 9, n = 0, drops = 0 }
    b.total = b.hp
    if def.parts then
        b.parts = {}
        for i = 1, def.parts do
            local hp = math.floor((def.partHp or def.plateHp) * (def.partHp and mul or 1) + 0.5)
            b.parts[i] = { hp = hp, back = 0 }
            if def.partHp then b.total = b.total + hp end
        end
    end
    b.max = b.total
    if id == 2 then b.spin, b.goal = 0, { x = W / 2, y = H - 120 } end
    if id == 3 then b.mode, b.t, b.beam, b.dir = "rest", 2, 0, 1 end
    state.boss = b
end

function Logic:_ValidBoss(b, id)
    if type(b) ~= "table" or b.id ~= id then return false end
    for _, key in ipairs({ "x", "y", "vx", "vy", "radius", "face", "hp", "t", "shotT", "addT", "n", "drops", "total", "max" }) do
        if type(b[key]) ~= "number" then return false end
    end
    if type(b.mode) ~= "string" or id == 2 and not (b.spin and type(b.goal) == "table") or id == 3 and not b.beam then return false end
    return not self.BOSSES[id].parts or type(b.parts) == "table" and #b.parts == self.BOSSES[id].parts
end

--- Lage eines Geschützes (Boss 1) bzw. Richtung einer Eisplatte (Boss 2)
function Logic:TurretPos(b, i)
    local ang = b.face + ({ pi / 2, -pi / 2, pi })[i]
    return b.x + math.cos(ang) * 46, b.y + math.sin(ang) * 46
end
function Logic:PlateAngle(b, i) return b.spin + (i - 1) * pi / 2 end

function Logic:TurretsLeft(b)
    local n = 0
    if b.id == 1 then for _, part in ipairs(b.parts) do if part.hp > 0 then n = n + 1 end end end
    return n
end

--- Schaden am Boss; part = Geschütz. Punkte anteilig, zusammen KILL_SHARE des Levelwerts.
function Logic:_HitBoss(state, damage, actions, part)
    local b = state.boss
    if not b then return end
    if not part and self:TurretsLeft(b) > 0 then
        for _, p in ipairs(b.parts) do if p.hp > 0 then part = p; break end end
    end
    local target = part or b
    damage = math.min(damage, target.hp)
    target.hp, b.total = target.hp - damage, b.total - damage
    if state.mission and state.mission.value then
        self:AddScore(state, math.floor(state.mission.value * self.KILL_SHARE * damage / b.max))
    end
    table.insert(actions, { type = "boss_hit", x = b.x, y = b.y })
    if part and part.hp <= 0 then table.insert(actions, { type = "blast", x = b.x, y = b.y, radius = 46, soft = true }) end
    while b.drops < 2 and b.total <= b.max * (2 - b.drops) / 3 do
        b.drops = b.drops + 1
        self:_MaybeDropPowerUp(state.fieldW / 2 + (b.drops == 1 and -110 or 110), state.fieldH * 0.35, 1, state)
    end
    if b.hp <= 0 then
        state.boss = nil
        table.insert(actions, { type = "boss_destroyed", x = b.x, y = b.y, boss = b.id })
        table.insert(actions, { type = "stat_hunter" })
    end
end

function Logic:_ShootBoss(state, b, bullet, actions)
    if b.id == 1 then
        for i, part in ipairs(b.parts) do
            if part.hp > 0 then
                local x, y = self:TurretPos(b, i)
                if self.Hit(bullet, { x = x, y = y, radius = 13 }) then
                    bullet.dead = true
                    return self:_HitBoss(state, 1, actions, part)
                end
            end
        end
    elseif b.id == 2 then
        local d = math.sqrt(self.Dist2(b, bullet))
        if d < self.PLATE_RADIUS + 6 and d > self.PLATE_RADIUS - 8 then
            local ang = Aim(b, bullet)
            for i, part in ipairs(b.parts) do
                if part.hp > 0 and math.abs(AngleDiff(ang, self:PlateAngle(b, i))) < self.PLATE_ARC then
                    bullet.dead, part.hp = true, part.hp - 1
                    if part.hp <= 0 then part.back = self.PLATE_REGROW end
                    table.insert(actions, { type = "blocked", x = bullet.x, y = bullet.y })
                    return
                end
            end
        end
    end
    if self.Hit(bullet, b) then
        bullet.dead = true
        if self:TurretsLeft(b) > 0 then table.insert(actions, { type = "blocked", x = bullet.x, y = bullet.y })
        else self:_HitBoss(state, 1, actions) end
    end
end

function Logic:_BossTouches(state, ship)
    local b = state.boss
    if not b then return false end
    if self.Dist2(b, ship) <= (b.radius + ship.radius)^2 then return true end
    if b.id == 2 then
        local d = math.sqrt(self.Dist2(b, ship))
        if d < self.PLATE_RADIUS + ship.radius then
            for i, part in ipairs(b.parts) do
                if part.hp > 0 and math.abs(AngleDiff(Aim(b, ship), self:PlateAngle(b, i))) < self.PLATE_ARC then return true end
            end
        end
    elseif b.id == 3 and b.mode == "beam" then
        local dx, dy = ship.x - b.x, ship.y - b.y
        local along = dx * math.cos(b.beam) + dy * math.sin(b.beam)
        local across = math.abs(dy * math.cos(b.beam) - dx * math.sin(b.beam))
        return along > 0 and across < self.BEAM_WIDTH + ship.radius
    end
    return false
end

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

--- Felsen und Jäger als Beigabe der Bosse
function Logic:_BossAdds(state, b, dt, every, spawn)
    b.addT = b.addT - dt
    if b.addT <= 0 then b.addT = b.addT + every; spawn(self.LEVELS[state.level]) end
end

-- 1 Der Schildbrecher: treibt, kündigt den Rammstoß an, rast los, ist danach benommen.
function Logic:_Boss1(state, b, dt, actions, W, H)
    local ship = state.ship
    b.t = b.t - dt
    if b.mode == "drift" then
        b.face = Turn(b.face, Aim(b, ship), 1.2 * dt)
        b.vx, b.vy = math.cos(b.face) * 35, math.sin(b.face) * 35
        b.shotT = b.shotT - dt
        if b.shotT <= 0 and ship.alive then
            b.shotT = b.shotT + 1.8
            local x, y = b.x, b.y
            for _ = 1, #b.parts do
                b.n = b.n % #b.parts + 1
                if b.parts[b.n].hp > 0 then x, y = self:TurretPos(b, b.n); break end
            end
            self:_FoeShot(state, x, y, Aim({ x = x, y = y }, ship), 220, actions)
        end
        if b.t <= 0 and ship.alive then b.mode, b.t = "aim", 1.2; table.insert(actions, { type = "boss_warn" }) end
    elseif b.mode == "aim" then
        b.vx, b.vy = 0, 0
        if b.t > 0.6 then b.face = Turn(b.face, Aim(b, ship), 4 * dt) end
        if b.t <= 0 then b.mode, b.t = "ram", 1.4 end
    elseif b.mode == "ram" then
        b.vx, b.vy = math.cos(b.face) * 430, math.sin(b.face) * 430
    elseif b.t <= 0 then b.mode, b.t = "drift", 4.5 end
    local x, y = b.x + b.vx * dt, b.y + b.vy * dt
    b.x, b.y = Clamp(x, 55, W - 55), Clamp(y, 55, H - 55)
    if b.mode == "ram" and (b.t <= 0 or b.x ~= x or b.y ~= y) then b.mode, b.t, b.vx, b.vy = "stun", 1.8, 0, 0 end
    self:_BossAdds(state, b, dt, 11, function(def)
        if #state.meteors < 4 then self:_EdgeRock(state, "MEDIUM", def) end
    end)
end

-- 2 Die Frostmatriarchin: Eisplatten kreisen, dazu Schusskränze und Jäger.
function Logic:_Boss2(state, b, dt, actions, W, H)
    b.spin = (b.spin + 0.8 * dt) % (2 * pi)
    for _, part in ipairs(b.parts) do
        if part.hp <= 0 then
            part.back = part.back - dt
            if part.back <= 0 then part.hp = self.BOSSES[2].plateHp end
        end
    end
    local dx, dy = b.goal.x - b.x, b.goal.y - b.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist < 8 then b.goal = { x = rand(110, W - 110), y = rand(H * 0.4, H - 90) }
    else b.x, b.y = b.x + dx / dist * 38 * dt, b.y + dy / dist * 38 * dt end
    b.shotT = b.shotT - dt
    if b.shotT <= 0 and state.ship.alive then
        b.shotT = b.shotT + 3.6
        local start = rand(0, 2 * pi)
        for i = 1, 9 do self:_FoeShot(state, b.x, b.y, start + i * 2 * pi / 9, 130, actions) end
    end
    self:_BossAdds(state, b, dt, 11, function(def)
        if #state.hunters < 2 then self:_EdgeFoe(state, "hunter") end
        if #state.meteors < 3 then self:_EdgeRock(state, "BIG", def) end
    end)
end

-- 3 Der Weltenspalter: Minenteppich, drehender Strahl, offener Kern mit Teufelsgestein.
function Logic:BossPhase(b) return b.total > b.max * 2 / 3 and 1 or b.total > b.max / 3 and 2 or 3 end

function Logic:_Boss3(state, b, dt, actions, W, H)
    local ship, phase = state.ship, self:BossPhase(b)
    b.face = Turn(b.face, Aim(b, ship), 0.8 * dt)
    b.t = b.t - dt
    if phase == 2 then
        if b.mode == "rest" and b.t <= 0 and ship.alive then
            -- Der Strahl beginnt eine Vierteldrehung neben dem Schiff und dreht auf es zu.
            b.dir = math.random(2) == 1 and 1 or -1
            b.beam, b.mode, b.t = Aim(b, ship) - b.dir * pi / 2, "warn", 1.4
            table.insert(actions, { type = "boss_warn" })
        elseif b.mode == "warn" and b.t <= 0 then b.mode, b.t = "beam", 5
        elseif b.mode == "beam" then
            b.beam = b.beam + b.dir * self.BEAM_TURN * dt
            if b.t <= 0 then b.mode, b.t = "rest", 2 end
        end
    elseif b.mode ~= "rest" then b.mode, b.t = "rest", 1 end

    b.shotT = b.shotT - dt
    if b.shotT <= 0 and ship.alive then
        b.shotT = b.shotT + (phase == 1 and 2.4 or phase == 2 and 3.2 or 1.9)
        for i = -1, 1 do self:_FoeShot(state, b.x, b.y, Aim(b, ship) + i * 0.3, 190, actions) end
    end
    self:_BossAdds(state, b, dt, phase == 1 and 2.2 or 5, function(def)
        if phase == 1 and #state.mines < 9 then
            for _ = 1, 8 do
                local ang, r = rand(0, 2 * pi), rand(90, 250)
                local p = { x = b.x + math.cos(ang) * r, y = b.y + math.sin(ang) * r }
                if self.Dist2(p, ship) > 85^2 and p.x > 15 and p.x < W - 15 and p.y > 15 and p.y < H - 15 then
                    self:_LayMine(state, p.x, p.y); break
                end
            end
        elseif phase == 3 and #state.meteors < 6 then self:_EdgeRock(state, "BIG", def, b) end
    end)
end

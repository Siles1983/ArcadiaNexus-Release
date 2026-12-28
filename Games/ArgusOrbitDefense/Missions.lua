-- ============================================================
--  ArgusOrbitDefense – Missions.lua
--  Aufträge der Level (GDD §5): aufbauen, Nachschub, geschafft oder gescheitert. Keine UI.
--
--  state.mission = { kind, value, earned, best, deaths, … }
--    value   Punktwert des Levels samt Schwierigkeit; earned Punkte dieses Versuchs; best bereits gutgeschrieben
--    deaths  verlorene Leben in diesem Level, auch durch gescheiterte Versuche
--    legacy  angefangenes Level aus 1.3.0: ohne Punktgrenze, „Feld räumen“ mit den vorhandenen Felsen
--  Scheitern kostet ein Leben, das Level beginnt neu.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
local Logic = ArcadiaNexus.AOD_Logic

Logic.CRYSTAL_HP, Logic.CRYSTAL_RADIUS = 5, 20
Logic.CONVOY_HP, Logic.CONVOY_RADIUS, Logic.CONVOY_SPEED, Logic.CONVOY_SHIPS, Logic.CONVOY_NEED = 3, 13, 13.5, 3, 2
Logic.SHARD_LIFETIME, Logic.SHARD_RADIUS = 12, 12
Logic.HURT_PAUSE = 1.0        -- nach einem Treffer sind Kristall und Konvoischiff so lange geschützt
Logic.CORE_CROWD = 8
Logic.WAVE_GAP   = 1.5
Logic.MAX_MORE   = 2          -- Nachschub an Gegnern nur, solange weniger da sind

local rand = Logic.Rand

local function RockKind(def)
    local roll = math.random()
    if roll < (def.ice or 0) then return "ice" end
    if roll < (def.ice or 0) + (def.fel or 0) then return "fel" end
end

local function Speed(state) return state.diffDef.speedMul * state.waveSpeedMul end

--- Fels vom Rand. aim: Punkt, auf den er ungefähr zufliegt.
function Logic:_EdgeRock(state, size, def, aim)
    local W, H = state.fieldW, state.fieldH
    local x, y = self.EdgePos(W, H, state.ship.x, state.ship.y, size == "BIG" and 120 or 100)
    local m = self:_SpawnMeteorAt(size, x, y, Speed(state), state, RockKind(def))
    if aim then
        local v = math.sqrt(m.vx^2 + m.vy^2)
        local ang = math.atan2(aim.y - y, aim.x - x) + rand(-0.6, 0.6)
        m.vx, m.vy = math.cos(ang) * v, math.sin(ang) * v
    end
    return m
end

function Logic:_EdgeFoe(state, kind)
    local x, y = self.EdgePos(state.fieldW, state.fieldH, state.ship.x, state.ship.y, 150)
    return self:_SpawnHunter(x, y, state.diffDef, state, kind ~= "hunter" and kind or nil)
end

function Logic:_SpawnRocks(state, def, rocks, aim)
    for i, size in ipairs({ "BIG", "MEDIUM", "SMALL" }) do
        for _ = 1, rocks[i] or 0 do self:_EdgeRock(state, size, def, aim) end
    end
end

--- Ort, an dem das Schiff erscheint: Mitte, bei Kristall und Boss darunter.
function Logic:RespawnPos(state)
    local W, H = state.fieldW or self.FIELD_W, state.fieldH or self.FIELD_H
    local kind = state.mission and state.mission.kind
    if kind == "protect" or kind == "boss" then return W / 2, H * 0.22 end
    if kind == "convoy" then return W / 2, H * 0.3 end
    return W / 2, H / 2
end

function Logic:StartMission(state, retry)
    local level = math.min(state.level, self.LEVEL_COUNT)
    local def, old = self.LEVELS[level], state.mission
    local W, H = state.fieldW, state.fieldH
    local again = retry and old or nil
    local m = { kind = def.kind, value = math.floor(def.value * state.scoreFac), earned = 0,
        best = again and again.best or 0, deaths = again and again.deaths or 0 }
    state.mission, state.boss = m, nil
    state.meteors, state.hunters, state.hunterBullets, state.mines, state.shards = {}, {}, {}, {}, {}

    local ship = state.ship
    if retry or def.kind == "boss" or def.kind == "protect" then
        ship.x, ship.y = self:RespawnPos(state)
        ship.vx, ship.vy, ship.alive, ship.respawnTimer = 0, 0, true, 0
        ship.invTimer = math.max(ship.invTimer, retry and self.RESPAWN_INV or 1.5)
        if retry then state.bullets, state.powerDrops, ship.angle = {}, {}, 0 end
    end
    if self:Upgrade(state, "START") > 0 then state.shieldTimer = math.max(state.shieldTimer or 0, self.START_SHIELD) end

    if def.kind == "protect" then
        m.crystal = { x = W / 2, y = H / 2, radius = self.CRYSTAL_RADIUS, hp = self.CRYSTAL_HP, hurt = 0 }
        m.wave, m.gap = 0, self.WAVE_GAP
    elseif def.kind == "convoy" then
        m.ships, m.arrived, m.lost = {}, 0, 0
        for i = 1, self.CONVOY_SHIPS do
            m.ships[i] = { x = 150 - (i - 1) * 70, y = H / 2, radius = self.CONVOY_RADIUS, hp = self.CONVOY_HP, hurt = 0 }
        end
    elseif def.kind == "collect" then
        m.got, m.need = 0, def.need
    elseif def.kind == "survive" then
        m.time, m.total = def.time, def.time
    elseif def.kind == "boss" then
        self:_SpawnBoss(state, def.boss)
    end
    if def.cap then m.rockT = def.every end
    if def.more then m.foeT, m.foeN = def.moreEvery / 2, 0 end
    if def.rocks then self:_SpawnRocks(state, def, def.rocks) end
    for _, kind in ipairs(def.foes or {}) do self:_EdgeFoe(state, kind) end
    if def.kind == "collect" then self:_SupplyCores(state, def) end
end

-- ── Kristalle ────────────────────────────────────────────────
function Logic:_DropShard(state, meteor)
    table.insert(state.shards, { x = meteor.x, y = meteor.y, vx = meteor.vx * 0.35, vy = meteor.vy * 0.35,
        radius = self.SHARD_RADIUS, lifetime = self.SHARD_LIFETIME })
end

--- Hält genug Felsen mit Kern im Feld; ein verpasster Kristall kommt so von selbst wieder.
function Logic:_SupplyCores(state, def)
    local m, cores = state.mission, 0
    for _, rock in ipairs(state.meteors) do if rock.core then cores = cores + 1 end end
    -- Ein Fels mit Kern ist immer unterwegs, weitere nur bei freiem Feld: Sonst häufen sich die Trümmer.
    while cores < (#state.meteors < self.CORE_CROWD and def.cores or 1) and m.got + #state.shards + cores < m.need do
        self:_EdgeRock(state, "BIG", def).core = true
        cores = cores + 1
    end
end

-- ── Schaden an Kristall und Konvoi ───────────────────────────
--- Felsen, Gegnerschüsse und Minen prallen auf; eigene Schüsse und Explosionen schaden nie.
function Logic:_WearDown(state, target, dt, actions)
    target.hurt = math.max(0, target.hurt - dt)
    local hits = 0
    for _, rock in ipairs(state.meteors) do
        if not rock.dead and self.Hit(target, rock) then self:_BreakMeteor(state, rock, "ram", actions); hits = hits + 1 end
    end
    for _, list in ipairs({ state.hunterBullets, state.mines }) do
        for _, o in ipairs(list) do
            if not o.dead and self.Hit(target, o) then o.dead = true; hits = hits + 1 end
        end
    end
    if hits > 0 then
        self.Sweep(state.meteors); self.Sweep(state.hunterBullets); self.Sweep(state.mines)
        if target.hurt <= 0 then
            target.hp, target.hurt = target.hp - 1, self.HURT_PAUSE
            table.insert(actions, { type = "target_hurt", x = target.x, y = target.y, hp = target.hp })
        end
    end
end

-- ── Nachschub ────────────────────────────────────────────────
function Logic:_Supply(state, def, dt)
    local m = state.mission
    if def.cap then
        m.rockT = m.rockT - dt
        if m.rockT <= 0 then
            m.rockT = m.rockT + def.every
            if #state.meteors < def.cap then self:_EdgeRock(state, math.random() < 0.6 and "BIG" or "MEDIUM", def) end
        end
    end
    if def.more then
        m.foeT = m.foeT - dt
        if m.foeT <= 0 then
            m.foeT = m.foeT + def.moreEvery
            if #state.hunters < self.MAX_MORE then
                m.foeN = m.foeN + 1
                self:_EdgeFoe(state, def.more[(m.foeN - 1) % #def.more + 1])
            end
        end
    end
end

-- ── Takt des Auftrags ────────────────────────────────────────
--- true = Auftrag erfüllt. Ohne Auftrag (nur Tests) gilt die alte Regel „alles zerstört“.
function Logic:_UpdateMission(state, dt, actions)
    local m = state.mission
    local empty = #state.meteors == 0 and #state.hunters == 0
    if not m or m.kind == "clear" then return self:_Finish(state, empty, actions) end
    local def = self.LEVELS[state.level]

    if m.kind == "protect" then
        self:_WearDown(state, m.crystal, dt, actions)
        if m.crystal.hp <= 0 then return self:_FailMission(state, actions) end
        if #state.meteors > 0 or #state.hunters > 0 then return false end
        if m.wave >= #def.waves then return self:_Finish(state, true, actions) end
        m.gap = m.gap - dt
        if m.gap <= 0 then
            m.wave, m.gap = m.wave + 1, self.WAVE_GAP
            local wave = def.waves[m.wave]
            self:_SpawnRocks(state, def, wave, m.crystal)
            for i = 4, #wave do self:_EdgeFoe(state, wave[i]) end
            table.insert(actions, { type = "mission_wave", wave = m.wave })
        end
        return false
    elseif m.kind == "collect" then
        for _, o in ipairs(state.shards) do
            self.Move(o, dt, state.fieldW, state.fieldH)
            o.lifetime = o.lifetime - dt
            if state.ship.alive and self.Hit(state.ship, o) then
                o.dead = true; m.got = m.got + 1
                table.insert(actions, { type = "shard", got = m.got, x = o.x, y = o.y })
            elseif o.lifetime <= 0 then o.dead = true end
        end
        self.Sweep(state.shards)
        if m.got >= m.need then return self:_Finish(state, true, actions) end
        self:_SupplyCores(state, def)
        return false
    elseif m.kind == "survive" then
        m.time = math.max(0, m.time - dt)
        if m.time <= 0 then return self:_Finish(state, true, actions) end
    elseif m.kind == "convoy" then
        for _, ship in ipairs(m.ships) do
            ship.x = ship.x + self.CONVOY_SPEED * dt
            self:_WearDown(state, ship, dt, actions)
            if ship.hp <= 0 then
                ship.dead = true; m.lost = m.lost + 1
                table.insert(actions, { type = "convoy_lost", x = ship.x, y = ship.y })
            elseif ship.x > state.fieldW then
                ship.dead = true; m.arrived = m.arrived + 1
                table.insert(actions, { type = "convoy_arrived" })
            end
        end
        self.Sweep(m.ships)
        if self.CONVOY_SHIPS - m.lost < self.CONVOY_NEED then return self:_FailMission(state, actions) end
        if #m.ships == 0 then return self:_Finish(state, true, actions) end
    elseif m.kind == "boss" then
        return self:_Finish(state, not state.boss, actions)
    end
    self:_Supply(state, def, dt)
    return false
end

--- Güte 0 bis 1: verlorene Leben, dazu Zustand von Kristall bzw. Konvoi.
function Logic:MissionQuality(state)
    local m = state.mission
    local alive = math.max(0, 1 - m.deaths / 3)
    if m.crystal then return (alive + m.crystal.hp / self.CRYSTAL_HP) / 2 end
    if m.ships then return (alive + m.arrived / self.CONVOY_SHIPS) / 2 end
    return alive
end

function Logic:_Finish(state, done, actions)
    if not done then return false end
    local m = state.mission
    if m and not m.legacy and not m.done then
        m.done = true
        local total = math.floor(m.value * (self.CLEAR_MIN + self.CLEAR_BONUS * self:MissionQuality(state)))
        m.bonus = total - m.best
        state.score, m.best = state.score + m.bonus, total
    end
    state.meteors, state.hunters, state.hunterBullets, state.mines, state.shards, state.boss = {}, {}, {}, {}, {}, nil
    return true
end

function Logic:_FailMission(state, actions)
    local m = state.mission
    local kind = m.kind
    m.deaths = m.deaths + 1
    state.lives = state.lives - 1
    if state.lives <= 0 then
        state.gameOver, state.ship.alive = true, false
        m.failed = true
        table.insert(actions, { type = "mission_failed", kind = kind })
        table.insert(actions, { type = "game_over" })
        return false
    end
    self:SpawnWave(state, true)
    table.insert(actions, { type = "mission_failed", kind = kind })
    return false
end

-- ── Prüfung beim Laden ───────────────────────────────────────
--- Zahlen müssen endlich sein. Passt der Auftrag nicht mehr zum Level (geänderter Levelplan), bleibt der Stand erhalten:
--- Das angefangene Level wird dann mit dem, was da ist, als „Feld räumen“ beendet.
function Logic:ValidMission(state, finite)
    local function clean(v, depth)
        if type(v) == "number" then return finite(v) end
        if type(v) ~= "table" then return true end
        if depth > 6 then return false end
        for _, x in pairs(v) do if not clean(x, depth + 1) then return false end end
        return true
    end
    for _, key in ipairs({ "mines", "shards" }) do
        if type(state[key]) ~= "table" or not clean(state[key], 0) then return false end
        for _, o in ipairs(state[key]) do
            if type(o) ~= "table" or not (o.x and o.y and o.radius and o.lifetime) then return false end
        end
    end
    if state.gameMode ~= "levels" then state.mission, state.boss = nil, nil; return true end
    local m, def = state.mission, self.LEVELS[state.level]
    if type(m) ~= "table" or not clean(m, 0) or not clean(state.boss, 0) then return false end
    if m.legacy then return m.kind == "clear" end
    for _, key in ipairs({ "value", "earned", "best", "deaths" }) do if type(m[key]) ~= "number" then return false end end
    local fits = m.kind == def.kind
        and (m.kind ~= "protect" or type(m.crystal) == "table" and m.wave and m.gap and m.wave <= #def.waves)
        and (m.kind ~= "convoy" or type(m.ships) == "table" and m.arrived and m.lost)
        and (m.kind ~= "collect" or m.got and m.need)
        and (m.kind ~= "survive" or m.time and m.total)
        and (m.kind ~= "boss" or state.allClear or self:_ValidBoss(state.boss, def.boss))
        and (not def.cap or m.rockT) and (not def.more or m.foeT and m.foeN)
    if not fits and not state.allClear then
        state.mission = { kind = "clear", value = m.value, earned = m.earned, best = m.best, deaths = m.deaths }
        state.boss = nil
    end
    return true
end

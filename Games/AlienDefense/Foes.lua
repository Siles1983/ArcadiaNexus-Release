-- ============================================================
--  AlienDefense – Foes.lua
--  Gegner und Bosse (GDD §6). Jeder Angriff ist angekündigt oder lässt sich abschießen.
--
--  a = { id, kind, hp, x, y, sx, sy (Platz in der Formation), mode, t, … }
--  mode: enter (Anflug) → hold (Formation) → warn → dive (Sturz) | raid (Vorstoß, danach back) | bomb (Bombenflug, danach back) | sink (Panzer)
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
local Logic = ArcadiaNexus.AD_Logic

Logic.FOES = {
    S = { w = 30, h = 20, hp = 1, weight = 1 },
    D = { w = 24, h = 26, hp = 1, weight = 1 },
    B = { w = 40, h = 24, hp = 2, weight = 2 },
    P = { w = 38, h = 28, hp = 3, weight = 3 },
    H = { w = 28, h = 28, hp = 2, weight = 2 },
}
Logic.BOSSES = {
    HOOK  = { hp = 90,  w = 110, h = 50, y = 90 },
    SHEEP = { hp = 120, w = 70,  h = 50, y = 105 },
    CLAIM = { hp = 130, w = 120, h = 60, y = 90 },
}
Logic.PATIENCE   = 45               -- Sekunden nach dem letzten Trupp, dann greifen alle an
Logic.DIVE_SPD, Logic.BOMB_SPD, Logic.RAID_SPD, Logic.SINK_SPD = 230, 120, 150, 9
Logic.WARN_RADAR, Logic.WARN_BLIND = 0.9, 0.5
Logic.ENTER_T, Logic.HEAL_T, Logic.GROUND_DMG = 1.6, 3, 2
Logic.ARM_HP, Logic.ARM_OFS = 9, 42
Logic.PUFF_HP, Logic.PUFF_R, Logic.PUFF_T = 3, 17, 4
Logic.PUFFS = { { -66, 6 }, { -45, 26 }, { -23, 36 }, { 0, 40 }, { 23, 36 }, { 45, 26 }, { 66, 6 } }

local function Swing(s) return 40 * math.sin(s.waveT * 0.7) end

--- Bewegt a geradlinig auf ein Ziel zu. Rückgabe true, wenn es erreicht ist.
local function Toward(a, x, y, step)
    local dx, dy = x - a.x, y - a.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist <= step then a.x, a.y = x, y; return true end
    a.x, a.y = a.x + dx / dist * step, a.y + dy / dist * step
    return false
end

-- ── Auftritt ─────────────────────────────────────────────────
function Logic:AddFoe(s, foe, side, delay, extra)
    local a = { id = self:NextId(s), kind = foe.kind, hp = self.FOES[foe.kind].hp, sx = foe.sx, sy = foe.sy, crate = foe.crate, extra = extra,
        mode = "enter", t = -(delay or 0), side = side, x = self.FIELD_W / 2 + side * (self.FIELD_W / 2 + 30), y = 190, holdT = 0, healT = self.HEAL_T }
    s.aliens[#s.aliens + 1] = a
    return a
end

--- Platz in der Formation: der vorgesehene, wenn er frei ist, sonst der nächste freie in seiner Reihe oder einer anderen.
--- Der zweite Angriff nutzt dieselbe Aufstellung und kommt, solange noch Gegner des ersten leben. later = Rest des Trupps.
function Logic:FreeSlot(s, foe, later, from)
    local taken = {}
    local function Take(x, y) taken[#taken + 1] = { x, y } end
    for _, a in ipairs(s.aliens) do
        if a.mode == "sink" then Take(a.sx, a.y + 15)                       -- sinkt weiter, bis der Neue ankommt
        elseif a.mode ~= "warn" and a.mode ~= "dive" then Take(a.sx, a.sy) end      -- Sturzflieger kehren nicht zurück
    end
    for i = from, #later do Take(later[i].sx, later[i].sy) end
    for _, squad in ipairs(s.squads) do
        if squad.assault then break end
        for _, f in ipairs(squad.foes or {}) do Take(f.sx, f.sy) end
    end
    local function Free(x, y)
        for _, t in ipairs(taken) do
            if math.abs(t[1] - x) < self.SLOT_W and math.abs(t[2] - y) < self.SLOT_H - 6 then return false end
        end
        return true
    end
    for row = 0, 7 do
        local y = row == 0 and foe.sy or self.SLOT_TOP + (row - 1) * self.SLOT_H
        for step = 0, 16 do
            for side = -1, step > 0 and 1 or -1, 2 do
                local x = foe.sx + side * step * self.SLOT_W / 2
                if x >= 75 and x <= self.FIELD_W - 75 and Free(x, y) then return x, y end
            end
        end
    end
    return foe.sx, foe.sy
end

function Logic:_StepSquads(s, dt)
    s.squadT, s.restT = s.squadT + dt, s.restT + dt
    local first = s.squads[1]
    if not first then return end
    -- Der zweite Angriff wartet, bis der erste fast abgewehrt ist. Ein leeres Feld ruft den nächsten Trupp früher.
    if first.assault and #s.aliens > self.ASSAULT_REST then return end
    if s.squadT < (#s.aliens == 0 and math.min(1, first.gap) or first.gap) then return end
    table.remove(s.squads, 1)
    s.squadT, s.restT = 0, 0
    if first.boss then self:AddBoss(s, first.boss, first.loop); return end
    for c, foe in ipairs(first.foes) do
        local x, y = self:FreeSlot(s, foe, first.foes, c + 1)
        self:AddFoe(s, { kind = foe.kind, sx = x, sy = y, crate = foe.crate }, first.side, (c - 1) * 0.12)
    end
end

-- ── Schaden an Gegnern ───────────────────────────────────────
--- Punkte steigen mit dem Anteil der besiegten Gegner, höchstens PART_KILLS des Wellenwerts. Nachschub der Bosse zählt nicht.
function Logic:_CountKill(s, weight)
    s.totalKillsAllWaves = s.totalKillsAllWaves + 1
    s.weightDone = s.weightDone + weight
    local due = math.floor(s.waveValue * self.PART_KILLS * math.min(1, s.weightDone / math.max(1, s.weightTotal)))
    s.score, s.waveKillScore = s.score + due - s.waveKillScore, due
end

function Logic:HurtFoe(s, i, damage, actions)
    local a = s.aliens[i]
    a.hp = a.hp - damage
    if a.hp > 0 then
        actions[#actions + 1] = { type = "alien_hurt", x = a.x, y = a.y }
        return
    end
    table.remove(s.aliens, i)
    if not a.extra then self:_CountKill(s, self.FOES[a.kind].weight) end
    if a.crate then self:DropCrate(s, a.x, a.y) end
    actions[#actions + 1] = { type = "alien_killed", kind = a.kind, x = a.x, y = a.y }
end

--- Nächster Gegner für Geschütze
function Logic:NearestTarget(s, x, y)
    local bx, by, dist
    for _, a in ipairs(s.aliens) do
        local d = (a.x - x) ^ 2 + (a.y - y) ^ 2
        if a.y > 0 and a.x > 0 and a.x < self.FIELD_W and (not dist or d < dist) then bx, by, dist = a.x, a.y, d end
    end
    if not bx and s.boss and s.boss.mode ~= "enter" then return s.boss.x, s.boss.y end
    return bx, by
end

-- ── Angriffe auslösen ────────────────────────────────────────
function Logic:Rage(s) return s.restT > self.PATIENCE end
function Logic:AttackPause(s)
    local def = self.DIFFICULTY_DEFS[s.difficulty]
    if self:Rage(s) then return 0.6 end
    return (3.3 - 1.1 * self:Heat(s.wave)) / def.attack
end
function Logic:ShotPause(s)
    local def = self.DIFFICULTY_DEFS[s.difficulty]
    return (2.5 - 0.8 * self:Heat(s.wave)) / def.attack
end

function Logic:StartDive(s, a)
    a.mode, a.t = "warn", self:Stands(s, "RADAR") and self.WARN_RADAR or self.WARN_BLIND
    a.tx = math.random() < 0.4 and s.playerX or self:BuildingX(self:RandomBuilding(s))
end

function Logic:_StartAttack(s)
    local ready = {}
    local rage = self:Rage(s)
    for _, a in ipairs(s.aliens) do
        if a.mode == "hold" and (rage or a.kind == "S" or a.kind == "D" or a.kind == "B") then ready[#ready + 1] = a end
    end
    -- Sturzflieger und Bomber sind doppelt so oft dran wie Späher
    for i = 1, #ready do if ready[i].kind == "D" or ready[i].kind == "B" then ready[#ready + 1] = ready[i] end end
    local a = ready[math.random(math.max(1, #ready))]
    if not a then return end
    if rage or a.kind == "D" then self:StartDive(s, a)
    elseif a.kind == "B" then a.mode, a.t, a.tx = "bomb", 0.5, self:BuildingX(self:RandomBuilding(s))
    else a.mode, a.t, a.tx = "raid", 0.4, math.random(60, self.FIELD_W - 60) end
end

function Logic:_FormationShot(s, actions)
    local ready = {}
    for _, a in ipairs(s.aliens) do
        if a.mode == "hold" and (a.kind == "S" or a.kind == "P") then ready[#ready + 1] = a end
    end
    if #ready == 0 then return end
    local a = ready[math.random(#ready)]
    if math.random() < 0.35 then                    -- gezielt: wer der Kanone am nächsten steht
        for _, b in ipairs(ready) do if math.abs(b.x - s.playerX) < math.abs(a.x - s.playerX) then a = b end end
    end
    self:AddFoeShot(s, "shot", a.x, a.y + self.FOES[a.kind].h / 2 + 6, 0, actions)
end

-- ── Takt der Gegner ──────────────────────────────────────────
--- Berührt ein Gegner die Kuppel, die Kanone oder den Boden? Rückgabe true, wenn er weg ist.
function Logic:_FoeCrash(s, i, a, actions)
    local def = self.FOES[a.kind]
    if self:HitsDome(s, a.x, a.y + def.h / 2) then
        self:HurtFoe(s, i, 99, actions)
        return true
    elseif s.stunT <= 0 and self:HitsCannon(s, a.x, a.y, def.w - 8, def.h - 4) then
        table.remove(s.aliens, i)
        actions[#actions + 1] = { type = "alien_crashed", kind = a.kind, x = a.x, y = a.y }
        self:HurtCannon(s, actions)
        return true
    elseif a.y + def.h / 2 >= self.BUILDING_TOP then
        table.remove(s.aliens, i)
        actions[#actions + 1] = { type = "alien_crashed", kind = a.kind, x = a.x, y = a.y }
        self:HurtBuilding(s, self:NearestBuilding(s, a.x), self.GROUND_DMG, actions)
        return true
    end
    return false
end

local STEP = {}

function STEP.enter(self, s, a, dt)
    a.t = a.t + dt
    local k = math.max(0, math.min(1, a.t / self.ENTER_T))
    k = k * k * (3 - 2 * k)
    local x0, tx = self.FIELD_W / 2 + a.side * (self.FIELD_W / 2 + 30), a.sx + Swing(s)
    a.x, a.y = x0 + (tx - x0) * k, 190 + (a.sy - 190) * k + 30 * math.sin(k * math.pi)
    if k >= 1 then a.mode = "hold" end
end

function STEP.hold(self, s, a, dt)
    a.x, a.y = a.sx + Swing(s), a.sy
    a.holdT = a.holdT + dt
    if a.kind == "P" and a.holdT > 7 then a.mode = "sink" end
end

function STEP.sink(self, s, a, dt)
    a.y = a.y + self.SINK_SPD * (self:Rage(s) and 4 or 1) * dt
end

function STEP.warn(self, s, a, dt)
    a.t = a.t - dt
    if a.t <= 0 then a.mode = "dive" end
end

function STEP.dive(self, s, a, dt) Toward(a, a.tx, self.BUILDING_TOP + 20, self.DIVE_SPD * dt) end

function STEP.back(self, s, a, dt)
    if Toward(a, a.sx + Swing(s), a.sy, self.RAID_SPD * dt) then a.mode = "hold" end
end

function STEP.raid(self, s, a, dt, actions)
    if not Toward(a, a.tx, 210, self.RAID_SPD * dt) then return end
    a.t = a.t - dt
    if a.t <= 0 then
        self:AddFoeShot(s, "shot", a.x, a.y + 16, 0, actions)
        a.mode = "back"
    end
end

function STEP.bomb(self, s, a, dt, actions)
    if not Toward(a, a.tx, 200, self.BOMB_SPD * dt) then return end
    a.t = a.t - dt
    if a.t <= 0 then
        self:AddFoeShot(s, "bomb", a.x, a.y + 20, 0, actions)
        a.mode = "back"
    end
end

--- Heiler: alle drei Sekunden ein Trefferpunkt für den nächsten verletzten Nachbarn, der Strahl bleibt kurz sichtbar.
function Logic:_StepHealer(s, a, dt, actions)
    if a.mode ~= "hold" then a.beamId = nil; return end
    a.healT = a.healT - dt
    if a.healT < self.HEAL_T - 0.6 then a.beamId = nil end
    if a.healT > 0 then return end
    a.healT = self.HEAL_T
    local best, dist
    for _, b in ipairs(s.aliens) do
        local d = (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2
        if b ~= a and b.hp < self.FOES[b.kind].hp and d < 200 ^ 2 and (not dist or d < dist) then best, dist = b, d end
    end
    if best then
        best.hp, a.beamId = best.hp + 1, best.id
        actions[#actions + 1] = { type = "alien_healed", x = best.x, y = best.y }
    end
end

function Logic:_StepFoes(s, dt, actions)
    self:_StepSquads(s, dt)
    s.attackT, s.fireT = s.attackT - dt, s.fireT - dt
    if s.attackT <= 0 then self:_StartAttack(s); s.attackT = self:AttackPause(s) end
    if s.fireT <= 0 then self:_FormationShot(s, actions); s.fireT = self:ShotPause(s) end
    for i = #s.aliens, 1, -1 do
        local a = s.aliens[i]
        STEP[a.mode](self, s, a, dt, actions)
        if a.kind == "H" then self:_StepHealer(s, a, dt, actions) end
        if (a.mode == "dive" or a.mode == "sink") and self:_FoeCrash(s, i, a, actions) and s.gameOver then return end
    end
end

-- ── Bosse ────────────────────────────────────────────────────
function Logic:AddBoss(s, id, loop)
    local def = self.BOSSES[id]
    local hp = math.floor(def.hp * self.DIFFICULTY_DEFS[s.difficulty].bossHp * (1 + 0.15 * math.min(4, loop or 0)) + 0.5)
    local b = { id = id, hp = hp, max = hp, x = self.FIELD_W / 2, y = -50, mode = "enter", t = 0, moveT = 0, extraT = 6, shotT = 3, crates = 0 }
    if id == "SHEEP" then
        b.puffs = {}
        for i = 1, #self.PUFFS do b.puffs[i] = self.PUFF_HP end
        b.puffT = self.PUFF_T
    end
    s.boss = b
end

--- Verstärkung: zählt nicht für Punkte und Abschüsse, höchstens sechs Gegner gleichzeitig im Feld
function Logic:_Reinforce(s, kind, n)
    for c = 1, n do
        if #s.aliens >= 6 then return end
        local x, y = self:FreeSlot(s, { sx = self.FIELD_W / 2 + (c * 2 - n - 1) * 90, sy = 40 }, {}, 1)
        self:AddFoe(s, { kind = kind, sx = x, sy = y }, c % 2 == 0 and 1 or -1, 0, true)
    end
end

function Logic:_ArmOpen(b) return b.id == "HOOK" and (b.mode == "warn" or b.mode == "grab") end

--- Trifft das Rechteck etwas am Boss? Rückgabe: "arm" | Nummer eines Wollbüschels | "body" | nil
function Logic:TouchesBoss(s, x, y, w, h)
    local b = s.boss
    local def = self.BOSSES[b.id]
    if self:_ArmOpen(b) and self:Hit(x, y, w, h, b.x, b.y + self.ARM_OFS, 26, 34) then return "arm" end
    if b.puffs then
        for i, p in ipairs(self.PUFFS) do
            if b.puffs[i] > 0 and self:Hit(x, y, w, h, b.x + p[1], b.y + p[2], self.PUFF_R * 2, self.PUFF_R * 2) then return i end
        end
    end
    if self:Hit(x, y, w, h, b.x, b.y, def.w, def.h) then return "body" end
end

function Logic:HitBoss(s, x, y, w, h, damage, actions)
    local b = s.boss
    local part = b and self:TouchesBoss(s, x, y, w, h)
    if not part then return end
    if part == "arm" then
        b.arm = b.arm - damage
        actions[#actions + 1] = { type = "alien_hurt", x = b.x, y = b.y + self.ARM_OFS }
        if b.arm <= 0 then b.mode, b.t = "open", 3.5; actions[#actions + 1] = { type = "boss_open", x = b.x, y = b.y } end
        return
    elseif part ~= "body" then
        b.puffs[part] = math.max(0, b.puffs[part] - damage)
        actions[#actions + 1] = { type = "alien_hurt", x = b.x + self.PUFFS[part][1], y = b.y + self.PUFFS[part][2] }
        return
    end
    b.hp = b.hp - damage * (b.mode == "open" and 2 or 1)
    actions[#actions + 1] = { type = "boss_hurt", x = x, y = y }
    -- Kiste bei zwei Dritteln und einem Drittel
    local due = b.hp <= b.max / 3 and 2 or b.hp <= b.max * 2 / 3 and 1 or 0
    if b.hp > 0 and b.crates < due then b.crates = due; self:DropCrate(s, b.x, b.y + 30) end
    if b.hp <= 0 then self:_KillBoss(s, actions) end
end

function Logic:_KillBoss(s, actions)
    local b = s.boss
    s.boss = nil
    self:_CountKill(s, s.weightTotal / 2)
    actions[#actions + 1] = { type = "boss_killed", id = b.id, x = b.x, y = b.y }
    -- Mit dem Boss flieht seine Verstärkung.
    for i = #s.aliens, 1, -1 do if s.aliens[i].extra then table.remove(s.aliens, i) end end
end

local BOSS = {}

--- Der Abschlepper: hängt sich nach Vorwarnung an ein Gebäude; der Greifarm ist die Schwachstelle.
function BOSS.HOOK(self, s, b, dt, actions)
    b.t = b.t - dt
    if b.mode == "move" then
        b.moveT = b.moveT + dt
        Toward(b, self.FIELD_W / 2 + 170 * math.sin(b.moveT * 0.6), b.y, 160 * dt)
        if b.t <= 0 then b.mode, b.target, b.arm, b.t = "seek", self:RandomBuilding(s), self.ARM_HP, 0 end
    elseif b.mode == "seek" then
        if Toward(b, self:BuildingX(b.target), b.y, 140 * dt) then b.mode, b.t = "warn", 1.2 end
    elseif b.mode == "warn" then
        if b.t <= 0 then b.mode, b.t, b.tugT = "grab", 8, 1 end
    elseif b.mode == "grab" then
        b.tugT = b.tugT - dt
        if b.tugT <= 0 then b.tugT = 2; self:HurtBuilding(s, b.target, 1, actions) end
        if s.gameOver then return end
        if b.t <= 0 or s.buildings[b.target].hp <= 0 then b.mode, b.t = "move", 6 end
    elseif b.t <= 0 then b.mode, b.t = "move", 5 end      -- open
end

--- Das Mutterschaf: Wolle schluckt Schüsse und wächst nach, dazu Sturzflieger.
function BOSS.SHEEP(self, s, b, dt)
    b.moveT = b.moveT + dt
    b.x = self.FIELD_W / 2 + 130 * math.sin(b.moveT * 0.35)
    b.puffT = b.puffT - dt
    if b.puffT <= 0 then
        b.puffT = self.PUFF_T
        for i, hp in ipairs(b.puffs) do if hp <= 0 then b.puffs[i] = self.PUFF_HP; break end end
    end
    b.extraT = b.extraT - dt
    if b.extraT <= 0 then b.extraT = 8 / self.DIFFICULTY_DEFS[s.difficulty].attack; self:_Reinforce(s, "D", 3) end
end

--- Der Oberreklamator: Mängelbögen im Fächer, dann Bomber, am Ende offener Kern und Sinkflug.
function BOSS.CLAIM(self, s, b, dt, actions)
    local rate = self.DIFFICULTY_DEFS[s.difficulty].attack
    b.phase = b.hp > b.max * 2 / 3 and 1 or b.hp > b.max / 3 and 2 or 3
    b.moveT = b.moveT + dt
    b.x = self.FIELD_W / 2 + (b.phase == 3 and 60 or 150) * math.sin(b.moveT * 0.45)
    b.shotT = b.shotT - dt
    if b.shotT <= 0 then
        b.shotT = (b.phase == 2 and 5.5 or 4.6) / rate
        for _, vx in ipairs({ -45, 0, 45 }) do self:AddFoeShot(s, "paper", b.x + vx, b.y + 40, vx, actions) end
    end
    if b.phase == 2 then
        b.extraT = b.extraT - dt
        if b.extraT <= 0 then b.extraT = 12 / rate; self:_Reinforce(s, "B", 2) end
    elseif b.phase == 3 then
        b.y = b.y + 2.5 * dt
        if b.y + self.BOSSES.CLAIM.h / 2 >= self.PLAYER_Y - self.PLAYER_H / 2 then    -- gelandet: Die Basis ist verloren
            for i = 1, #s.buildings do self:HurtBuilding(s, i, 99, actions); self:HurtBuilding(s, i, 99, actions) end
        end
    end
end

function Logic:_StepBoss(s, dt, actions)
    local b = s.boss
    if not b then return end
    if b.mode == "enter" then
        b.y = b.y + 60 * dt
        if b.y >= self.BOSSES[b.id].y then b.y, b.mode, b.t = self.BOSSES[b.id].y, "move", 3 end
        return
    end
    BOSS[b.id](self, s, b, dt, actions)
    -- Nur der Abschlepper schießt nebenbei; die anderen haben eigene Angriffe.
    if b.id == "HOOK" and not s.gameOver then
        b.shotT = b.shotT - dt
        if b.shotT <= 0 then
            b.shotT = 2.4 / self.DIFFICULTY_DEFS[s.difficulty].attack
            self:AddFoeShot(s, "shot", b.x + math.random(-40, 40), b.y + 34, 0, actions)
        end
    end
end

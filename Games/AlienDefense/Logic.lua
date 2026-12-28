-- ============================================================
--  AlienDefense – Logic.lua
--  Kern der Spielregeln (GDD docs/GDD/AlienDefense/01_GDD.md): Zustand, Kanone, Geschosse, Punkte, Wellenende.
--  Kein UI, keine WoW-Frames. Ergänzt von Waves.lua (30 Wellen), Base.lua (Gebäude, Werkstatt), Foes.lua (Gegner, Bosse).
--
--  Koordinaten: Feld 560 × 436, oben links = 0, 0. x und y eines Objekts sind immer seine Mitte.
--  Tick liefert eine Liste von Aktionen für Engine und Renderer.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AD_Logic = {}
local Logic = ArcadiaNexus.AD_Logic

Logic.SAVE_VERSION = 3      -- 2 = Regeln bis 1.3.0, siehe Settings:LegacyResult
Logic.SIM_STEP     = 1 / 120
Logic.FIELD_W, Logic.FIELD_H = 560, 436

-- Kanone auf der Hochbahn (Mitte y 347, Oberkante 328)
Logic.PLAYER_W, Logic.PLAYER_H, Logic.PLAYER_Y = 44, 38, 347
Logic.PLAYER_SPD   = 240
Logic.PLAYER_BOXES = { { x = 0, y = -10, w = 8, h = 18 }, { x = 0, y = 9, w = 40, h = 20 } }
Logic.STUN_T, Logic.INVULN_T = 2.5, 1.5
Logic.DOME_T, Logic.DOME_LOAD, Logic.DOME_R = 2.5, 20, 34

Logic.SHOT_W, Logic.SHOT_H, Logic.SHOT_SPD = 6, 14, 420
Logic.LASER_W, Logic.LASER_T, Logic.LASER_DMG = 12, 0.05, 2
Logic.ROCKET_SPD, Logic.ROCKET_R, Logic.ROCKET_DMG, Logic.ROCKET_PAUSE = 300, 45, 3, 0.5
Logic.WEAPON_FIRE_RATES = { SINGLE = 0.25, DOUBLE = 0.40, LASER = 0.80 }
Logic.DROP_SPD, Logic.DROP_SIZE, Logic.DROP_DURATION = 80, 22, 15

-- Feindliche Geschosse: alle lassen sich abschießen. damage gilt für Gebäude.
Logic.FOE_SHOTS = {
    shot  = { w = 14, h = 16, spd = 130, damage = 1 },
    bomb  = { w = 18, h = 20, spd = 90,  damage = 2 },
    paper = { w = 18, h = 18, spd = 105, damage = 1 },
}

Logic.DIFFICULTY_DEFS = {
    easy   = { buildingHp = 5, attack = 0.70, bossHp = 0.80 },
    normal = { buildingHp = 4, attack = 1.00, bossHp = 1.00 },
    hard   = { buildingHp = 3, attack = 1.35, bossHp = 1.25 },
}

-- Anteile am Punktwert einer Welle
Logic.PART_KILLS, Logic.PART_CLEAR, Logic.PART_BASE, Logic.PART_CANNON = 0.60, 0.20, 0.12, 0.08

-- ── Hilfen ───────────────────────────────────────────────────
function Logic:Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = self:Copy(v) end
    return out
end

--- Überlappen sich zwei Rechtecke (Mitte, Breite, Höhe)?
function Logic:Hit(ax, ay, aw, ah, bx, by, bw, bh)
    return math.abs(ax - bx) * 2 < aw + bw and math.abs(ay - by) * 2 < ah + bh
end

function Logic:HitsCannon(s, x, y, w, h)
    for _, b in ipairs(self.PLAYER_BOXES) do
        if self:Hit(x, y, w, h, s.playerX + b.x, self.PLAYER_Y + b.y, b.w, b.h) then return true end
    end
    return false
end

function Logic:HitsDome(s, x, y)
    local dx, dy = x - s.playerX, y - self.PLAYER_Y
    return s.domeT > 0 and dx * dx + dy * dy <= (self.DOME_R + 6) ^ 2
end

function Logic:Neutralize(s) s.keyLeft, s.keyRight, s.keyFire = false, false, false end

function Logic:NextId(s)
    s.entitySerial = s.entitySerial + 1
    return s.entitySerial
end

-- ── Zustand ──────────────────────────────────────────────────
function Logic:NewState(diff)
    diff = self.DIFFICULTY_DEFS[diff] and diff or "easy"
    local s = {
        difficulty = diff, score = 0, highScore = 0, elapsedSecs = 0, simRemainder = 0, entitySerial = 0,
        wave = 1, waveId = 1, clearedWave = 0, totalWavesCleared = 0, totalKillsAllWaves = 0, endlessMode = false,
        playerX = self.FIELD_W / 2, fireCooldown = 0, stunT = 0, invulnT = 0, domeT = 0, domeLoad = 0,
        rockets = 0, rocketPause = 0, activeWeapon = "SINGLE", weaponTimer = 0,
        aliens = {}, playerShots = {}, alienShots = {}, weaponDrops = {}, squads = {},
        buildings = {}, scrap = 0, up = { RATE = 0, ROCKET = 0, DOME = 0 },
        gameOver = false, waveWon = false,
    }
    self:Neutralize(s)
    self:NewBase(s)
    return s
end

function Logic:Snapshot(s)
    if not s or s.gameOver or s.runClosed then return nil end
    local state = self:Copy(s)
    self:Neutralize(state)
    state.resultData = nil
    return { version = self.SAVE_VERSION, runId = s.runId, wave = s.wave, score = s.score, diff = s.difficulty, state = state }
end

local NUMBERS = { "score", "elapsedSecs", "simRemainder", "entitySerial", "wave", "waveId", "clearedWave", "totalWavesCleared",
    "totalKillsAllWaves", "playerX", "fireCooldown", "stunT", "invulnT", "domeT", "domeLoad", "rockets", "rocketPause", "weaponTimer", "scrap",
    "waveT", "squadT", "restT", "fireT", "attackT", "waveValue", "weightTotal", "weightDone", "waveKillScore", "baseDamage", "cannonHits" }
local LISTS = { "aliens", "playerShots", "alienShots", "weaponDrops" }

local function Number(n) return type(n) == "number" and n == n and n > -math.huge and n < math.huge end

function Logic:Restore(save)
    if type(save) ~= "table" or save.version ~= self.SAVE_VERSION or type(save.state) ~= "table" then return nil end
    local s = self:Copy(save.state)
    if not self.DIFFICULTY_DEFS[s.difficulty] or s.gameOver or s.runClosed or type(s.runId) ~= "string" or s.runId ~= save.runId then return nil end
    for _, key in ipairs(NUMBERS) do if not Number(s[key]) then return nil end end
    if s.wave < 1 or s.wave % 1 ~= 0 or s.clearedWave < 0 or s.clearedWave > s.wave or s.score < 0
        or not self.WEAPON_FIRE_RATES[s.activeWeapon] or type(s.squads) ~= "table" then return nil end
    for _, key in ipairs(LISTS) do
        if type(s[key]) ~= "table" then return nil end
        for _, e in ipairs(s[key]) do
            if type(e) ~= "table" or not Number(e.x) or not Number(e.y) then return nil end
        end
    end
    for _, a in ipairs(s.aliens) do if not self.FOES[a.kind] or not Number(a.hp) then return nil end end
    for _, shot in ipairs(s.alienShots) do if not self.FOE_SHOTS[shot.kind] then return nil end end
    if s.boss ~= nil and (type(s.boss) ~= "table" or not self.BOSSES[s.boss.id] or not Number(s.boss.hp)) then return nil end
    if not self:ValidBase(s) then return nil end
    self:Neutralize(s)
    return s
end

-- ── Welle beginnen und beenden ───────────────────────────────
function Logic:StartWave(s)
    s.playerShots, s.alienShots, s.weaponDrops, s.aliens = {}, {}, {}, {}
    s.activeWeapon, s.weaponTimer = "SINGLE", 0
    s.stunT, s.invulnT, s.fireCooldown, s.rocketPause = 0, 0, 0, 0
    s.domeT, s.domeLoad = 0, 0
    s.waveT, s.waveWon, s.shopOpen = 0, false, nil
    s.waveKillScore, s.baseDamage, s.cannonHits = 0, 0, 0
    s.waveValue = self:WaveValue(s.difficulty, s.wave)
    self:Neutralize(s)
    self:ReadyBase(s)
    self:BuildWave(s)
    s.fireT, s.attackT = 2.5, 4
end

function Logic:AdvanceWave(s, allowEndless)
    if not s.waveWon or s.gameOver or s.runClosed then return false end
    if s.wave == self.WAVE_COUNT and not s.endlessMode and not allowEndless then return false end
    s.wave, s.waveId = s.wave + 1, s.waveId + 1
    if s.wave > self.WAVE_COUNT then s.endlessMode = true end
    self:StartWave(s)
    return true
end

--- Punkte für das Überstehen: fester Anteil, dazu Anteile für die heile Basis und die nie getroffene Kanone.
function Logic:ClearScore(s)
    local part = self.PART_CLEAR + self.PART_BASE * math.max(0, 1 - s.baseDamage / 4)
    if s.cannonHits == 0 then part = part + self.PART_CANNON end
    return math.floor(s.waveValue * part + 0.5)
end

function Logic:_CheckWave(s, actions)
    if s.gameOver or s.waveWon or #s.aliens > 0 or #s.squads > 0 or s.boss then return end
    s.waveWon = true
    s.clearedWave, s.totalWavesCleared = s.wave, s.totalWavesCleared + 1
    s.lastBonus = self:ClearScore(s)
    s.score = s.score + s.lastBonus
    s.alienShots, s.playerShots, s.weaponDrops = {}, {}, {}
    s.lastScrap, s.lastRepair = self:EarnScrap(s)
    self:Neutralize(s)
    actions[#actions + 1] = { type = "wave_cleared" }
end

-- ── Takt ─────────────────────────────────────────────────────
function Logic:Tick(s, dt)
    local actions = {}
    if s.gameOver or s.waveWon then return actions end
    dt = math.max(0, math.min(0.1, tonumber(dt) or 0))
    s.simRemainder = s.simRemainder + dt
    for _ = 1, 12 do
        if s.simRemainder + 1e-9 < self.SIM_STEP then break end
        s.simRemainder = math.max(0, s.simRemainder - self.SIM_STEP)
        self:_Step(s, self.SIM_STEP, actions)
        if s.gameOver or s.waveWon then break end
    end
    return actions
end

local function Down(value, dt) return value > dt and value - dt or 0 end

function Logic:_Step(s, dt, actions)
    s.elapsedSecs, s.waveT = s.elapsedSecs + dt, s.waveT + dt
    local wasStunned = s.stunT > 0
    s.stunT = Down(s.stunT, dt)
    if wasStunned and s.stunT == 0 then s.invulnT = self.INVULN_T else s.invulnT = Down(s.invulnT, dt) end
    s.domeT, s.domeLoad, s.rocketPause = Down(s.domeT, dt), Down(s.domeLoad, dt), Down(s.rocketPause, dt)
    if s.weaponTimer > 0 then
        s.weaponTimer = Down(s.weaponTimer, dt)
        if s.weaponTimer == 0 then s.activeWeapon = "SINGLE" end
    end
    self:_MoveCannon(s, dt)
    self:_Fire(s, dt, actions)
    self:_StepTurrets(s, dt, actions)
    self:_StepFoes(s, dt, actions)
    if s.gameOver then return end
    self:_StepBoss(s, dt, actions)
    if s.gameOver then return end
    self:_MovePlayerShots(s, dt, actions)
    self:_MoveFoeShots(s, dt, actions)
    if s.gameOver then return end
    self:_MoveDrops(s, dt, actions)
    self:_CheckWave(s, actions)
end

-- ── Kanone ───────────────────────────────────────────────────
function Logic:_MoveCannon(s, dt)
    if s.stunT > 0 then return end
    local dir = (s.keyRight and 1 or 0) - (s.keyLeft and 1 or 0)
    local half = self.PLAYER_W / 2
    s.playerX = math.max(half, math.min(self.FIELD_W - half, s.playerX + dir * self.PLAYER_SPD * dt))
end

function Logic:FirePause(s) return self.WEAPON_FIRE_RATES[s.activeWeapon] * 0.92 ^ s.up.RATE end

function Logic:_Fire(s, dt, actions)
    s.fireCooldown = math.max(-dt, s.fireCooldown - dt)
    if s.stunT > 0 or not s.keyFire or s.fireCooldown > 1e-9 then return end
    s.fireCooldown = s.fireCooldown + self:FirePause(s)
    local x, y = s.playerX, self.PLAYER_Y - self.PLAYER_H / 2 - self.SHOT_H / 2
    if s.activeWeapon == "LASER" then
        self:_Laser(s, x, actions)
    elseif s.activeWeapon == "DOUBLE" then
        self:AddShot(s, x - 10, y); self:AddShot(s, x + 10, y)
    else
        self:AddShot(s, x, y)
    end
    actions[#actions + 1] = { type = "player_shoot", weapon = s.activeWeapon }
end

function Logic:AddShot(s, x, y, vx, vy, kind)
    s.playerShots[#s.playerShots + 1] = { id = self:NextId(s), x = x, y = y, vx = vx or 0, vy = vy or -self.SHOT_SPD, kind = kind or "shot" }
end

function Logic:_Laser(s, x, actions)
    local top = self.PLAYER_Y - self.PLAYER_H / 2
    for i = #s.aliens, 1, -1 do
        local a = s.aliens[i]
        local def = self.FOES[a.kind]
        if self:Hit(x, top / 2, self.LASER_W, top, a.x, a.y, def.w, def.h) then self:HurtFoe(s, i, self.LASER_DMG, actions) end
    end
    if s.boss then self:HitBoss(s, x, top / 2, self.LASER_W, top, self.LASER_DMG, actions) end
    for i = #s.alienShots, 1, -1 do
        local shot = s.alienShots[i]
        local def = self.FOE_SHOTS[shot.kind]
        if self:Hit(x, top / 2, self.LASER_W, top, shot.x, shot.y, def.w, def.h) then self:_BreakShot(s, i, actions) end
    end
    s.playerShots[#s.playerShots + 1] = { id = self:NextId(s), x = x, y = top / 2, h = top, kind = "laser", laserT = self.LASER_T }
end

function Logic:CanRocket(s) return not s.gameOver and not s.waveWon and s.stunT <= 0 and s.rockets > 0 and s.rocketPause <= 0 end

function Logic:FireRocket(s)
    if not self:CanRocket(s) then return false end
    s.rockets, s.rocketPause = s.rockets - 1, self.ROCKET_PAUSE
    self:AddShot(s, s.playerX, self.PLAYER_Y - 26, 0, -self.ROCKET_SPD, "rocket")
    return true
end

--- Die Kuppel braucht den Ausbau und ein stehendes Kraftwerk.
function Logic:CanDome(s)
    return not s.gameOver and not s.waveWon and s.stunT <= 0 and s.up.DOME > 0 and s.domeLoad <= 0 and self:Stands(s, "POWER")
end

function Logic:StartDome(s)
    if not self:CanDome(s) then return false end
    s.domeT, s.domeLoad = self.DOME_T, self.DOME_LOAD
    return true
end

--- Treffer auf die Kanone: Sie fällt aus, danach ist sie kurz geschützt.
function Logic:HurtCannon(s, actions)
    if s.stunT > 0 or s.invulnT > 0 then return end
    s.stunT, s.cannonHits = self.STUN_T, s.cannonHits + 1
    actions[#actions + 1] = { type = "player_hit" }
end

-- ── Eigene Geschosse ─────────────────────────────────────────
function Logic:_BreakShot(s, i, actions)
    local shot = table.remove(s.alienShots, i)
    actions[#actions + 1] = { type = "shot_broken", kind = shot.kind, x = shot.x, y = shot.y }
end

function Logic:_Explode(s, x, y, actions)
    actions[#actions + 1] = { type = "rocket_blast", x = x, y = y }
    local r = self.ROCKET_R * 2
    for i = #s.aliens, 1, -1 do
        local a = s.aliens[i]
        local def = self.FOES[a.kind]
        if self:Hit(x, y, r, r, a.x, a.y, def.w, def.h) then self:HurtFoe(s, i, self.ROCKET_DMG, actions) end
    end
    if s.boss then self:HitBoss(s, x, y, r, r, self.ROCKET_DMG, actions) end
    for i = #s.alienShots, 1, -1 do
        if self:Hit(x, y, r, r, s.alienShots[i].x, s.alienShots[i].y, 4, 4) then self:_BreakShot(s, i, actions) end
    end
end

--- Trifft ein Schuss etwas? Rakete: explodiert, sonst 1 Schaden.
function Logic:_ShotHits(s, shot, actions)
    local rocket = shot.kind == "rocket"
    for i = #s.alienShots, 1, -1 do
        local e = s.alienShots[i]
        local def = self.FOE_SHOTS[e.kind]
        if self:Hit(shot.x, shot.y, self.SHOT_W, self.SHOT_H, e.x, e.y, def.w, def.h) then
            if rocket then self:_Explode(s, shot.x, shot.y, actions) else self:_BreakShot(s, i, actions) end
            return true
        end
    end
    for i = #s.aliens, 1, -1 do
        local a = s.aliens[i]
        local def = self.FOES[a.kind]
        if self:Hit(shot.x, shot.y, self.SHOT_W, self.SHOT_H, a.x, a.y, def.w, def.h) then
            if rocket then self:_Explode(s, shot.x, shot.y, actions) else self:HurtFoe(s, i, 1, actions) end
            return true
        end
    end
    if s.boss and self:TouchesBoss(s, shot.x, shot.y, self.SHOT_W, self.SHOT_H) then
        if rocket then self:_Explode(s, shot.x, shot.y, actions)
        else self:HitBoss(s, shot.x, shot.y, self.SHOT_W, self.SHOT_H, 1, actions) end
        return true
    end
    return false
end

function Logic:_MovePlayerShots(s, dt, actions)
    for i = #s.playerShots, 1, -1 do
        local shot = s.playerShots[i]
        local gone
        if shot.kind == "laser" then
            shot.laserT = shot.laserT - dt
            gone = shot.laserT <= 1e-9
        else
            shot.x, shot.y = shot.x + shot.vx * dt, shot.y + shot.vy * dt
            gone = shot.y < -10 or shot.x < -10 or shot.x > self.FIELD_W + 10 or self:_ShotHits(s, shot, actions)
        end
        if gone then table.remove(s.playerShots, i) end
    end
end

-- ── Feindliche Geschosse und Kisten ──────────────────────────
function Logic:AddFoeShot(s, kind, x, y, vx, actions)
    s.alienShots[#s.alienShots + 1] = { id = self:NextId(s), kind = kind, x = x, y = y, vx = vx or 0 }
    actions[#actions + 1] = { type = "alien_shoot", kind = kind }
end

function Logic:_MoveFoeShots(s, dt, actions)
    for i = #s.alienShots, 1, -1 do
        local shot = s.alienShots[i]
        local def = self.FOE_SHOTS[shot.kind]
        shot.x, shot.y = shot.x + shot.vx * dt, shot.y + def.spd * dt
        if self:HitsDome(s, shot.x, shot.y) then
            self:_BreakShot(s, i, actions)
        elseif s.stunT <= 0 and self:HitsCannon(s, shot.x, shot.y, def.w - 4, def.h) then
            table.remove(s.alienShots, i)
            self:HurtCannon(s, actions)
        else
            local b = shot.y + def.h / 2 >= self.BUILDING_TOP and self:BuildingAt(s, shot.x)
            if b then
                table.remove(s.alienShots, i)
                self:HurtBuilding(s, b, def.damage, actions)
                if s.gameOver then return end
            elseif shot.y > self.FIELD_H or shot.x < -20 or shot.x > self.FIELD_W + 20 then
                table.remove(s.alienShots, i)
            end
        end
    end
end

function Logic:DropCrate(s, x, y)
    s.crates = (s.crates or 0) + 1
    s.weaponDrops[#s.weaponDrops + 1] = { id = self:NextId(s), x = math.max(24, math.min(self.FIELD_W - 24, x)), y = y,
        wtype = s.crates % 2 == 1 and "DOUBLE" or "LASER" }
end

function Logic:_MoveDrops(s, dt, actions)
    for i = #s.weaponDrops, 1, -1 do
        local drop = s.weaponDrops[i]
        drop.y = drop.y + self.DROP_SPD * dt
        if s.stunT <= 0 and self:Hit(drop.x, drop.y, self.DROP_SIZE, self.DROP_SIZE, s.playerX, self.PLAYER_Y, self.PLAYER_W, self.PLAYER_H) then
            s.activeWeapon, s.weaponTimer = drop.wtype, self.DROP_DURATION
            s.fireCooldown = math.min(s.fireCooldown, 0.1)
            table.remove(s.weaponDrops, i)
            actions[#actions + 1] = { type = "weapon_collected", wtype = drop.wtype }
        elseif drop.y > self.BUILDING_TOP + 10 then
            table.remove(s.weaponDrops, i)
        end
    end
end

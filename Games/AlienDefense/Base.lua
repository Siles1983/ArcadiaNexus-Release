-- ============================================================
--  AlienDefense – Base.lua
--  Die vier Gebäude, Schrott und Werkstatt (GDD §5 und §8).
--  s.buildings[i] = { hp, mount = nil | "GUN" | "ROOF", roof = Restschutz dieser Welle, gunT = Sekunden bis zum Schuss }
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
local Logic = ArcadiaNexus.AD_Logic

Logic.BUILDINGS    = { "RADAR", "POWER", "RAMP", "TRADE" }
Logic.BUILDING_W, Logic.BUILDING_GAP, Logic.BUILDING_EDGE, Logic.BUILDING_TOP = 104, 28, 30, 376
Logic.REPAIR_COST, Logic.REBUILD_COST = 15, 60
Logic.GUN_PAUSE, Logic.ROOF_GUARD, Logic.ROCKETS = 1.2, 2, { 3, 5 }

--- Werkstatt. mount = Anbau auf ein Gebäude (Platz für genau einen), sonst Ausbau der Kanone mit Preis je Stufe.
Logic.SHOP = {
    GUN    = { mount = true, cost = { 100 } },
    ROOF   = { mount = true, cost = { 60 } },
    RATE   = { cost = { 40, 80, 120 } },
    ROCKET = { cost = { 70, 60 } },
    DOME   = { cost = { 70 } },
}

local INDEX = {}
for i, id in ipairs(Logic.BUILDINGS) do INDEX[id] = i end

function Logic:MaxHp(s) return self.DIFFICULTY_DEFS[s.difficulty].buildingHp end
function Logic:BuildingX(i) return self.BUILDING_EDGE + self.BUILDING_W / 2 + (i - 1) * (self.BUILDING_W + self.BUILDING_GAP) end
function Logic:Stands(s, id) return s.buildings[INDEX[id]].hp > 0 end

function Logic:NewBase(s)
    for i = 1, #self.BUILDINGS do s.buildings[i] = { hp = self:MaxHp(s), roof = 0, gunT = 0 } end
end

function Logic:ValidBase(s)
    if type(s.buildings) ~= "table" or type(s.up) ~= "table" then return false end
    local standing = false
    for i = 1, #self.BUILDINGS do
        local b = s.buildings[i]
        if type(b) ~= "table" or type(b.hp) ~= "number" or type(b.roof) ~= "number" or type(b.gunT) ~= "number"
            or b.mount ~= nil and not (self.SHOP[b.mount] and self.SHOP[b.mount].mount) then return false end
        standing = standing or b.hp > 0
    end
    for _, id in ipairs({ "RATE", "ROCKET", "DOME" }) do
        local n = s.up[id]
        if type(n) ~= "number" or n < 0 or n > #self.SHOP[id].cost or n % 1 ~= 0 then return false end
    end
    return standing
end

--- Vor jeder Welle: Schilddächer frisch, Raketen nachgefüllt (nur mit Rampe).
function Logic:ReadyBase(s)
    for _, b in ipairs(s.buildings) do
        b.roof = b.mount == "ROOF" and self.ROOF_GUARD or 0
        b.gunT = self.GUN_PAUSE
    end
    if self:Stands(s, "RAMP") and s.up.ROCKET > 0 then s.rockets = self.ROCKETS[s.up.ROCKET] end
end

--- Stehendes Gebäude unter x, sonst nil. Ruinen und Lücken fangen nichts auf.
function Logic:BuildingAt(s, x)
    for i, b in ipairs(s.buildings) do
        if b.hp > 0 and math.abs(x - self:BuildingX(i)) <= self.BUILDING_W / 2 then return i end
    end
end

function Logic:NearestBuilding(s, x)
    local best, dist
    for i, b in ipairs(s.buildings) do
        local d = math.abs(x - self:BuildingX(i))
        if b.hp > 0 and (not dist or d < dist) then best, dist = i, d end
    end
    return best
end

function Logic:RandomBuilding(s)
    local up = {}
    for i, b in ipairs(s.buildings) do if b.hp > 0 then up[#up + 1] = i end end
    return up[math.random(#up)]
end

function Logic:HurtBuilding(s, i, damage, actions)
    local b = s.buildings[i]
    if not b or b.hp <= 0 then return end
    local guard = math.min(b.roof, damage)
    b.roof, damage = b.roof - guard, damage - guard
    if damage <= 0 then
        actions[#actions + 1] = { type = "roof_hit", index = i }
        return
    end
    damage = math.min(damage, b.hp)
    b.hp, s.baseDamage = b.hp - damage, s.baseDamage + damage
    actions[#actions + 1] = { type = "building_hit", index = i, lost = b.hp == 0 }
    if b.hp > 0 then return end
    b.mount, b.roof = nil, 0
    for _, other in ipairs(s.buildings) do if other.hp > 0 then return end end
    s.gameOver, s.invaded, s.endReason = true, true, "base"
    self:Neutralize(s)
    actions[#actions + 1] = { type = "game_over", reason = "base" }
end

function Logic:_StepTurrets(s, dt, actions)
    for i, b in ipairs(s.buildings) do
        if b.mount == "GUN" then
            b.gunT = b.gunT - dt
            if b.gunT <= 0 then
                local x, y = self:BuildingX(i), self.BUILDING_TOP - 12
                local tx, ty = self:NearestTarget(s, x, y)
                if tx then
                    local dx, dy = tx - x, ty - y
                    local len = math.max(1, math.sqrt(dx * dx + dy * dy))
                    self:AddShot(s, x, y, dx / len * self.SHOT_SPD, dy / len * self.SHOT_SPD)
                    b.gunT = self.GUN_PAUSE
                    actions[#actions + 1] = { type = "turret_shoot" }
                else b.gunT = 0 end
            end
        end
    end
end

-- ── Schrott und Werkstatt ────────────────────────────────────
function Logic:WaveScrap(s, wave)
    local base = 18 + math.floor(3 * math.min(wave, self.WAVE_COUNT) / 2)
    return self:Stands(s, "TRADE") and math.floor(base * 1.2 + 0.5) or base
end

--- Lohn einer Welle, dazu ein Trefferpunkt am schwächsten beschädigten Gebäude. Rückgabe: Schrott, repariertes Gebäude.
function Logic:EarnScrap(s)
    local gain, max, weak = self:WaveScrap(s, s.wave), self:MaxHp(s), nil
    s.scrap = s.scrap + gain
    for i, b in ipairs(s.buildings) do
        if b.hp > 0 and b.hp < max and (not weak or b.hp < s.buildings[weak].hp) then weak = i end
    end
    if weak then s.buildings[weak].hp = s.buildings[weak].hp + 1 end
    return gain, weak
end

--- Preis oder nil, wenn es das Angebot gerade nicht gibt. item: REPAIR | REBUILD | Schlüssel aus SHOP; i nur für Gebäude.
function Logic:Price(s, item, i)
    local b, def = s.buildings[i or 0], self.SHOP[item]
    if item == "REPAIR" then return b and b.hp > 0 and b.hp < self:MaxHp(s) and self.REPAIR_COST or nil end
    if item == "REBUILD" then return b and b.hp <= 0 and self.REBUILD_COST or nil end
    if not def then return nil end
    if def.mount then return b and b.hp > 0 and not b.mount and def.cost[1] or nil end
    return def.cost[s.up[item] + 1]
end

function Logic:Buy(s, item, i)
    local price = s.waveWon and not s.gameOver and not s.runClosed and self:Price(s, item, i)
    if not price or price > s.scrap then return false end
    s.scrap = s.scrap - price
    local b = s.buildings[i or 0]
    if item == "REPAIR" then b.hp = b.hp + 1
    elseif item == "REBUILD" then b.hp = math.ceil(self:MaxHp(s) / 2)
    elseif self.SHOP[item].mount then b.mount = item
    else s.up[item] = s.up[item] + 1 end
    return true
end

-- ============================================================
--  ArgusOrbitDefense – Upgrades.lua
--  Verbesserungen des laufenden Durchgangs (GDD §8): nach jedem dritten Level eine von dreien, nur im Level-Modus.
--  Keine ändert Schub, Drehung oder Trägheit. state.upgrades = { [id] = Stufe }, state.picks, state.offer = { id, id, id }.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
local Logic = ArcadiaNexus.AOD_Logic

--- Reihenfolge = Reihenfolge der Anzeige. HULL wirkt sofort und hat keine Stufen.
Logic.UPGRADES = {
    { id = "RATE",   max = 3 },
    { id = "RANGE",  max = 2 },
    { id = "PIERCE", max = 1 },
    { id = "TWIN",   max = 1 },
    { id = "SHIELD", max = 2 },
    { id = "START",  max = 1 },
    { id = "MAGNET", max = 2 },
    { id = "BOMB",   max = 2 },
    { id = "LUCK",   max = 2 },
    { id = "HULL" },
}
Logic.PICK_EVERY   = 3
Logic.START_SHIELD = 4
Logic.MAGNET_RANGE = { 80, 130 }
Logic.MAGNET_SPEED = 150

local MAX = {}
for _, def in ipairs(Logic.UPGRADES) do MAX[def.id] = def.max or 9 end

function Logic:Upgrade(state, id) return state.upgrades and state.upgrades[id] or 0 end

function Logic:ShotPause(state) return self.SHOOT_COOLDOWN * (1 - 0.1 * self:Upgrade(state, "RATE")) end
--- Lebensdauer eines Schusses und Höchstzahl gleichzeitiger Schüsse
function Logic:ShotLife(state)
    local range = self:Upgrade(state, "RANGE")
    local more = range > 0 or self:Upgrade(state, "TWIN") > 0
    return self.BULLET_LIFETIME * (1 + 0.25 * range), more and self.MAX_BULLETS_UPGRADED or self.MAX_BULLETS
end
function Logic:ShieldTime(state) return self.SHIELD_DURATION + 2 * self:Upgrade(state, "SHIELD") end
function Logic:BombRadius(state) return self.BOMB_RADIUS + 30 * self:Upgrade(state, "BOMB") end
function Logic:DropRate(state) return (state.diffDef.puDropRate or 0.20) + 0.05 * self:Upgrade(state, "LUCK") end

--- Bergungsmagnet: zieht Power-ups und Kristalle in Reichweite zum Schiff.
function Logic:_PullDrops(state, dt)
    local range = self.MAGNET_RANGE[self:Upgrade(state, "MAGNET")]
    local ship = state.ship
    if not range or not ship.alive then return end
    for _, list in ipairs({ state.powerDrops, state.shards }) do
        for _, o in ipairs(list) do
            local dx, dy = ship.x - o.x, ship.y - o.y
            local dist = math.sqrt(dx * dx + dy * dy)
            if dist <= range and dist > 1 then
                local step = math.min(dist, self.MAGNET_SPEED * dt)
                o.x, o.y = o.x + dx / dist * step, o.y + dy / dist * step
            end
        end
    end
end

--- So oft darf noch gewählt werden. Stände aus 1.3.0 holen dabei nach, was ihnen fehlt.
function Logic:PicksDue(state)
    if state.gameMode ~= "levels" or not state.allClear or state.win then return 0 end
    return math.max(0, math.floor(state.clearedLevel / self.PICK_EVERY) - (state.picks or 0))
end

--- Angebot auslosen, falls eine Wahl offen ist. Ein vorhandenes Angebot bleibt (auch über Speichern hinweg).
function Logic:MakeOffer(state)
    if self:PicksDue(state) == 0 then state.offer = nil; return nil end
    if state.offer then return state.offer end
    local pool = {}
    for _, def in ipairs(self.UPGRADES) do
        if def.id == "HULL" and state.lives < self.MAX_LIVES or def.max and self:Upgrade(state, def.id) < def.max then
            pool[#pool + 1] = def.id
        end
    end
    local offer = {}
    while #offer < 3 and #pool > 0 do offer[#offer + 1] = table.remove(pool, math.random(#pool)) end
    state.offer = offer
    return offer
end

function Logic:PickUpgrade(state, id)
    local found
    for _, o in ipairs(state.offer or {}) do found = found or o == id end
    if not found or self:PicksDue(state) == 0 then return false end
    state.upgrades[id] = self:Upgrade(state, id) + 1
    if id == "HULL" then state.lives = math.min(self.MAX_LIVES, state.lives + 1) end
    state.picks = (state.picks or 0) + 1
    state.offer = nil
    self:MakeOffer(state)
    return true
end

--- Prüfung beim Laden
function Logic:ValidUpgrades(state)
    if type(state.upgrades) ~= "table" or type(state.picks) ~= "number" or state.picks < 0 or state.picks % 1 ~= 0 then return false end
    for id, n in pairs(state.upgrades) do
        if not MAX[id] or type(n) ~= "number" or n % 1 ~= 0 or n < 0 or n > MAX[id] then return false end
    end
    if state.offer ~= nil then
        if type(state.offer) ~= "table" then return false end
        for _, id in ipairs(state.offer) do if not MAX[id] then return false end end
    end
    return true
end

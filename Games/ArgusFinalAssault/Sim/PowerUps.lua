local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Temporäre Power-ups: Drops, Pickups, Wirkung (Phase 4.1)
    Games/ArgusFinalAssault/Sim/PowerUps.lua

    GDD §6; Daten in Data/PowerUps.lua (Regeln dort im Kopf). Reine Simulation, nichts wird gespeichert.
    Zufall nur aus dem Strom "drop" (Rng.Derive(seed, "drop")); je belohnungsfähigem Abschuss wird genau einmal
    gewürfelt (auch wenn die Mitleidsregel greift), damit der Verbrauch nicht vom Verlauf abhängt.
    Pickups liegen in einem eigenen Pool (feste Kapazität, keine Allokation im Takt).
]]

local Pu = {}
ArcadiaNexus.AFA_PowerUps = Pu

local Col = ArcadiaNexus.AFA_Collision
local Pl = ArcadiaNexus.AFA_Player
local Rng = ArcadiaNexus.AFA_Rng
local Pool = ArcadiaNexus.AFA_Pool

local EPS = 1e-9

local function Make() return {} end
local function Reset(o)
    o.x, o.y, o.px, o.py = 0, 0, 0, 0
    o.kind, o.ki, o.age = nil, 0, 0
end

--- Laufzeitzustand eines Levelversuchs. level.powerups = { table = "<id>" } schaltet Zufallsdrops ein.
function Pu.New(data, level, seed)
    local PU = data.PowerUps
    local idx = {}
    for i, k in ipairs(PU.order) do idx[k] = i end
    local cfg = level.powerups
    local tbl = nil
    if cfg then
        tbl = PU.tables[cfg.table]
        if not tbl then error("AFA powerups: unbekannte Droptabelle " .. tostring(cfg.table)) end
    end
    return {
        PU = PU, idx = idx, tbl = tbl,
        rng = Rng.New(Rng.Derive(seed or 1, "drop")),
        pool = Pool.New(PU.pool, Make, Reset),
        sinceDrop = 0, repairs = 0, inBoss = false, invulnBoss = 0,
        spawned = 0, collected = 0, lost = 0, refused = 0, pity = 0,
    }
end

--- Darf diese Art noch fallen? (erschöpfte Reparatur bzw. Unverwundbarkeit im Bosskampf nicht)
function Pu.Allowed(ps, kind)
    local k = ps.PU.kinds[kind]
    if kind == "repair" then return ps.repairs < k.perLevel end
    if kind == "invuln" then return not ps.inBoss or ps.invulnBoss < k.perBoss end
    return true
end

--- Bosskampf beginnt/endet (Boss-Engine, Phase 4K): Unverwundbarkeit zählt je Bosskampf.
function Pu.SetBoss(ps, on)
    ps.inBoss = on and true or false
    if on then ps.invulnBoss = 0 end
end

local function Pick(ps, r)
    local PU, w = ps.PU, ps.tbl.weights
    local total = 0
    for _, k in ipairs(PU.order) do
        if (w[k] or 0) > 0 and Pu.Allowed(ps, k) then total = total + w[k] end
    end
    if total <= 0 then return nil end
    local x = r * total
    local last
    for _, k in ipairs(PU.order) do
        if (w[k] or 0) > 0 and Pu.Allowed(ps, k) then
            last = k
            if x < w[k] then return k end
            x = x - w[k]
        end
    end
    return last
end

--- Pickup erzeugen. Rückgabe: Pickup oder nil (Pool voll).
function Pu.Drop(ps, kind, x, y)
    local o = ps.pool:Acquire()
    if not o then ps.refused = ps.refused + 1; return nil end
    o.kind, o.ki = kind, ps.idx[kind]
    o.x, o.y, o.px, o.py = x, y, x, y
    ps.sinceDrop = 0
    ps.spawned = ps.spawned + 1
    return o
end

--- Belohnungsfähiger Abschuss: feste Zuordnung (e.powerup) oder Würfeln aus der Tabelle. Rückgabe: Pickup oder nil.
function Pu.OnRewardKill(ps, e)
    if e.powerup then return Pu.Drop(ps, e.powerup, e.x, e.y) end
    if not ps.tbl then return nil end
    local roll, pick = ps.rng:Float(), ps.rng:Float()
    local pity = ps.sinceDrop >= ps.PU.pity - EPS
    if pity or roll < ps.tbl.chance then
        local kind = Pick(ps, pick)
        if kind then
            if pity and roll >= ps.tbl.chance then ps.pity = ps.pity + 1 end
            return Pu.Drop(ps, kind, e.x, e.y)
        end
    end
    return nil
end

--- Wirkung beim Aufsammeln. st = Simulationszustand (Spieler, Pools, onKill). Rückgabe: ersetzte Art oder nil.
function Pu.Apply(st, kind)
    local ps, p = st.pu, st.player
    local PU = ps.PU
    local k = PU.kinds[kind]
    if k.timed then
        if kind == "invuln" and ps.inBoss then ps.invulnBoss = ps.invulnBoss + 1 end
        return Pl.ActivateTimed(p, kind, k.duration, PU.maxTimed, PU.order)
    elseif kind == "shield" then
        p.shield = p.shieldMax
    elseif kind == "repair" then
        if ps.repairs < k.perLevel and p.hull < p.hullMax then      -- zählt nur, wenn sie wirkt
            ps.repairs = ps.repairs + 1
            p.hull = p.hull + k.amount
            if p.hull > p.hullMax then p.hull = p.hullMax end
        end
    elseif kind == "charge" then
        Pl.AddCharge(p, k.amount, true)
    elseif kind == "pulse" then
        local n = Pl.Lightwave(p, st.bullets, st.enemies, st.R, st.onKill, k.radius, k.damage)
        st.stats.pulseCleared = st.stats.pulseCleared + n
    end
    return nil
end

--- Pickups einen Schritt bewegen, aufsammeln (zeitsynchron, Radius), unten entfernen.
--- onCollect(kind, ki), onLost(ki). Muss nach der Spielerbewegung laufen.
function Pu.Update(ps, p, dt, onCollect, onLost)
    ps.sinceDrop = ps.sinceDrop + dt
    local PU = ps.PU
    local pool, r2, sink, bottom = ps.pool, PU.radius * PU.radius, PU.sink * dt, -PU.margin
    local i = pool.n
    while i >= 1 do
        local o = pool.active[i]
        o.px, o.py = o.x, o.y
        o.y = o.y - sink
        o.age = o.age + dt
        if not p.dead and Col.ClosestApproachSq(p.px, p.py, p.x, p.y, o.px, o.py, o.x, o.y) <= r2 then
            local kind, ki = o.kind, o.ki
            pool:ReleaseAt(i)
            ps.collected = ps.collected + 1
            onCollect(kind, ki)
        elseif o.y < bottom then
            local ki = o.ki
            pool:ReleaseAt(i)
            ps.lost = ps.lost + 1
            onLost(ki)
        end
        i = i - 1
    end
end

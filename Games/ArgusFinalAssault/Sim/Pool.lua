local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Objekt-Pool (Phase 1a)
    Games/ArgusFinalAssault/Sim/Pool.lua

    Feste Kapazität, alle Objekte beim Anlegen erzeugt (keine Allokation im Takt). Aktive Objekte liegen dicht in
    pool.active[1 … pool.n]; Entfernen per Swap-Remove (O(1)). Jedes Objekt kennt seinen Index (_i).
    Acquire ruft reset(obj) auf – der Reset-Vertrag verlangt, dass ALLE Laufzeitfelder neu gesetzt werden
    (wiederverwendete Projektile dürfen z. B. keinen Graze-Zustand mitnehmen, Test afa_player).
    Ist der Pool voll, liefert Acquire nil und zählt pool.refused hoch (deterministisch, Performancekonzept §6.3).
]]

local Pool = {}
ArcadiaNexus.AFA_Pool = Pool

local P = {}
P.__index = P

--- capacity: feste Größe; make(i): legt ein Objekt an; reset(obj): setzt alle Felder vor jeder Nutzung.
function Pool.New(capacity, make, reset)
    local self = setmetatable({ cap = capacity, n = 0, active = {}, free = {}, nfree = capacity,
                                refused = 0, peak = 0, reset = reset }, P)
    for i = 1, capacity do
        local o = make(i)
        o._i = 0
        self.free[i] = o
    end
    return self
end

function P:Acquire()
    if self.nfree == 0 then
        self.refused = self.refused + 1
        return nil
    end
    local o = self.free[self.nfree]
    self.free[self.nfree] = nil
    self.nfree = self.nfree - 1
    local n = self.n + 1
    self.n = n
    self.active[n] = o
    o._i = n
    if n > self.peak then self.peak = n end
    self.reset(o)
    return o
end

--- Objekt am Index i freigeben (Swap-Remove). Schleifen über active laufen deshalb rückwärts oder prüfen i neu.
function P:ReleaseAt(i)
    local n = self.n
    local o = self.active[i]
    local last = self.active[n]
    self.active[i] = last
    last._i = i
    self.active[n] = nil
    self.n = n - 1
    o._i = 0
    self.nfree = self.nfree + 1
    self.free[self.nfree] = o
    return o
end

function P:Release(o)
    if o._i > 0 then self:ReleaseAt(o._i) end
end

function P:ReleaseAll()
    for i = self.n, 1, -1 do self:ReleaseAt(i) end
end

function P:Count() return self.n end

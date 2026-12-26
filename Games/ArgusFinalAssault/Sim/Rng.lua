local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – deterministischer Zufallsgenerator (Phase 1a)
    Games/ArgusFinalAssault/Sim/Rng.lua

    Lehmer-/MINSTD-Generator x(n+1) = 48271 · x(n) mod (2^31 − 1). Rein arithmetisch, weil Lua 5.1 keine
    Bitoperationen kennt; alle Zwischenwerte < 2^53, daher in Gleitkomma exakt und auf jeder Plattform gleich.
    Getrennte Ströme je Zweck (pattern, drop, fx) – der FX-Strom beeinflusst die Simulation nie
    (Umsetzungsvertrag §7.1). In Sim/ ist math.random verboten (Test afa_purity).
]]

local Rng = {}
ArcadiaNexus.AFA_Rng = Rng

local M = 2147483647
local A = 48271

local Stream = {}
Stream.__index = Stream

--- Startwert auf 1 … M−1 abbilden (0 und Vielfache von M wären Fixpunkte).
local function Normalize(seed)
    seed = math.floor(tonumber(seed) or 1) % M
    if seed <= 0 then seed = seed + M - 1 end
    return seed
end

function Rng.New(seed)
    return setmetatable({ x = Normalize(seed) }, Stream)
end

--- Abgeleiteter Startwert für einen benannten Strom (stabil, ohne Hash-Bibliothek).
function Rng.Derive(seed, salt)
    local h = Normalize(seed)
    for i = 1, #salt do
        h = (h * 31 + salt:byte(i)) % M
    end
    h = (h * A) % M
    return Normalize(h)
end

function Stream:Next()
    self.x = (self.x * A) % M
    return self.x
end

--- Gleichverteilt in [0, 1).
function Stream:Float()
    return (self:Next() - 1) / (M - 1)
end

--- Gleichverteilt in [a, b).
function Stream:Range(a, b)
    return a + (b - a) * self:Float()
end

--- Ganzzahl in [a, b].
function Stream:Int(a, b)
    return a + math.floor(self:Float() * (b - a + 1))
end

--- Zustand sichern/setzen (Tests, Wiederholungen).
function Stream:Get() return self.x end
function Stream:Set(x) self.x = Normalize(x) end

--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Needs.lua
    Zeitrechnung der Bedürfnisse (docs/GDD/ATG/01_GDD.md §4). Rein: kein UI, kein Speicherzugriff, keine Uhr.

    Gespeichert werden nur Wert und Uhrzeit der letzten Änderung: pet.vitals[bedürfnis] = { v = 0..100, t = Serverzeit }.
    Wert jetzt = Wert damals − Rate × vergangene Zeit, nie unter FLOOR. Jede Sekunde zählt genau einmal.

    Energie hat drei Zustände:
      pet.asleep = true    im Körbchen: steigt bis 100
      wach                 sinkt bis FLOOR
      eingenickt           ergibt sich aus der Zeit nach FLOOR: steigt von selbst bis NAP_MAX
    pet.resting = true (Stall): Die Zeit steht still, alle Werte bleiben.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local N = {}
ArcadiaNexus.ATG_Needs = N

N.ORDER = { "hunger", "hygiene", "happiness", "energy" }
N.RATE  = { hunger = 3.0, hygiene = 1.8, happiness = 2.5, energy = 2.0 }   -- Punkte je Stunde
N.FLOOR, N.MAX   = 10, 100
N.CONTENT        = 75      -- ab hier ist ein Bedürfnis gestillt
N.LOW            = 25      -- darunter ist das Tier mürrisch
N.SLEEP_RATE     = 12.5    -- Energie je Stunde im Schlaf
N.NAP_MAX        = 60
N.START          = 60      -- frisch adoptiert: jede Pflege ist gleich möglich

local HOUR = 3600

local function Clamp(v)
    return math.max(N.FLOOR, math.min(N.MAX, v))
end

--- Vergangene Stunden seit dem Zeitstempel; eine zurückgestellte Uhr zählt als keine vergangene Zeit.
local function Hours(vital, now)
    return math.max(0, now - vital.t) / HOUR
end

function N.NewVitals(now, value)
    local vitals = {}
    for _, key in ipairs(N.ORDER) do vitals[key] = { v = value or N.START, t = now } end
    return vitals
end

--- Energie jetzt und ob das Tier von selbst eingenickt ist.
local function Energy(pet, now)
    local e = pet.vitals.energy
    local h = Hours(e, now)
    if pet.asleep then return math.min(N.MAX, e.v + N.SLEEP_RATE * h), false end
    local awake = math.max(0, e.v - N.FLOOR) / N.RATE.energy
    if h < awake then return e.v - N.RATE.energy * h, false end
    return math.min(N.NAP_MAX, N.FLOOR + N.SLEEP_RATE * (h - awake)), true
end

function N.Get(pet, key, now)
    local vital = pet.vitals[key]
    if pet.resting then return vital.v end
    if key == "energy" then return (Energy(pet, now)) end
    return Clamp(vital.v - N.RATE[key] * Hours(vital, now))
end

--- "bed" | "nap" | nil
function N.SleepState(pet, now)
    if pet.asleep then return "bed" end
    if pet.resting then return nil end
    local _, nap = Energy(pet, now)
    return nap and "nap" or nil
end

function N.Set(pet, key, value, now)
    local vital = pet.vitals[key]
    vital.v, vital.t = Clamp(value), now
end

function N.Add(pet, key, amount, now)
    N.Set(pet, key, N.Get(pet, key, now) + amount, now)
end

--- Zeitstempel aus der Zukunft auf jetzt setzen, der Wert bleibt.
function N.FixClock(pet, now)
    for _, key in ipairs(N.ORDER) do
        local vital = pet.vitals[key]
        if vital.t > now then vital.t = now end
    end
end

--- Alle Werte auf jetzt festschreiben. Schlaf bleibt Schlaf; wer eingenickt ist, liegt danach im Körbchen.
function N.Settle(pet, now)
    if N.SleepState(pet, now) == "nap" then
        local value = N.Get(pet, "energy", now)
        pet.asleep = true
        pet.vitals.energy.v, pet.vitals.energy.t = value, now
    end
    for _, key in ipairs(N.ORDER) do N.Set(pet, key, N.Get(pet, key, now), now) end
end

--- In den Stall: Werte einfrieren.
function N.Rest(pet, now)
    if pet.resting then return end
    N.Settle(pet, now)
    pet.resting, pet.asleep = true, nil
end

--- Nach Hause: Ab jetzt läuft die Zeit wieder.
function N.Return(pet, now)
    if not pet.resting then return end
    pet.resting = nil
    for _, key in ipairs(N.ORDER) do pet.vitals[key].t = now end
end

function N.PutToBed(pet, now)
    local value = N.Get(pet, "energy", now)
    pet.asleep = true
    N.Set(pet, "energy", value, now)
end

function N.Wake(pet, now)
    local value = N.Get(pet, "energy", now)
    pet.asleep = nil
    -- Knapp über der Untergrenze, sonst nickt es im selben Augenblick wieder ein.
    N.Set(pet, "energy", math.max(value, N.FLOOR + 1), now)
end

--- Das dringendste Bedürfnis unter LOW oder nil.
function N.Worst(pet, now)
    local worst, low = nil, N.LOW
    for _, key in ipairs(N.ORDER) do
        local value = N.Get(pet, key, now)
        if value < low then worst, low = key, value end
    end
    return worst
end

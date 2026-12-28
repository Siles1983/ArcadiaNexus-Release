--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Growth.lua
    Pflegetage, Stufen, Wesen und Bindung (docs/GDD/ATG/01_GDD.md §6). Rein: kein UI, kein Speicherzugriff, keine Uhr.

    pet.careDays   Pflegetage bis zum Erwachsenwerden (0 bis ADULT_DAYS)
    pet.bond       Bindungspunkte, einer je Pflegetag, läuft auch bei Erwachsenen weiter und sinkt nie
    pet.today      { d = Realm-Tag (JDN), kinds = { [zähler] = Anzahl gezählter Pflegen }, done = true }
    pet.counted    { [zähler] = Uhrzeit der letzten fürs Wesen gezählten Pflege }
    pet.traitCounters  wie in 1.3.0 (fed, washed, trained, petted, slept, healed), neu: played
]]

local ArcadiaNexus = _G.ArcadiaNexus
local G = {}
ArcadiaNexus.ATG_Growth = G

G.YOUTH_DAYS, G.ADULT_DAYS = 5, 14
G.KINDS_PER_DAY = 3                    -- so viele verschiedene Arten Pflege machen einen Pflegetag
G.COUNT_GAP, G.COUNT_PER_DAY = 4 * 3600, 2
G.LEAD = 1.25                          -- Vorsprung, ab dem eine Pflegeart das Wesen prägt
G.BOND_STEPS = { 3, 7, 14, 30, 60 }

-- Zähler → Wesen, in fester Reihenfolge. „Hypochonder“ (healed) entsteht nicht mehr neu.
G.STYLES = {
    { counter = "fed",     trait = "GREEDY" },
    { counter = "washed",  trait = "PICKY" },
    { counter = "trained", trait = "WARRIOR" },
    { counter = "petted",  trait = "CLINGY" },
    { counter = "slept",   trait = "LAZY" },
    { counter = "played",  trait = "PLAYFUL" },
}

function G.HasTrait(pet, trait)
    for _, t in ipairs(pet and pet.traits or {}) do
        if t == trait then return true end
    end
    return false
end

--- Wesen, zu dem die bisherige Pflege führt.
function G.Style(pet)
    local counters = pet.traitCounters or {}
    local first, second, trait = 0, 0, nil
    for _, style in ipairs(G.STYLES) do
        local n = counters[style.counter] or 0
        if n > first then first, second, trait = n, first, style.trait
        elseif n > second then second = n end
    end
    if first == 0 or first < G.LEAD * second then return "BALANCED" end
    return trait
end

function G.StageOf(careDays)
    if careDays >= G.ADULT_DAYS then return "ADULT" end
    if careDays >= G.YOUTH_DAYS then return "YOUTH" end
    return "BABY"
end

function G.BondLevel(pet)
    local level = 0
    for i, points in ipairs(G.BOND_STEPS) do
        if (pet.bond or 0) >= points then level = i end
    end
    return level
end

--- Tagesbuch für heute. Ein früherer Tag als der gespeicherte (Uhr zurück) beginnt keinen neuen.
function G.Today(pet, day)
    local rec = pet.today
    if type(rec) ~= "table" or type(rec.d) ~= "number" or day > rec.d then
        rec = { d = day, kinds = {} }
        pet.today = rec
    end
    return rec
end

--- Zahl der verschiedenen Pflegearten von heute, ohne etwas zu ändern.
function G.KindsToday(pet, day)
    local rec, n = pet.today, 0
    if type(rec) ~= "table" or type(rec.d) ~= "number" or day > rec.d then return 0 end
    for _ in pairs(rec.kinds) do n = n + 1 end
    return n
end

--- Erwachsen: Das Wesen steht fest. Frühere Züge bleiben, das neue kommt dazu und gibt den Titel.
function G.Settle(pet)
    local trait = G.Style(pet)
    pet.traits = pet.traits or {}
    if not G.HasTrait(pet, trait) then pet.traits[#pet.traits + 1] = trait end
    pet.dominantTrait = trait
    pet.title = ArcadiaNexus.ATG_PetData:GetTitle(pet.petType, trait)
end

function G.SetStage(pet, stage)
    if pet.stage == stage then return nil end
    pet.stage = stage
    if stage == "ADULT" then G.Settle(pet) end
    return stage
end

--- Eine Pflege verbuchen. Rückgabe: { careDay = true, evolved = "YOUTH" | "ADULT" }
function G.Record(pet, counter, now, day)
    local rec, out = G.Today(pet, day), {}
    pet.counted = pet.counted or {}
    pet.traitCounters = pet.traitCounters or {}
    local last, n = pet.counted[counter], rec.kinds[counter] or 0
    if last and last > now then last = nil end
    if n < G.COUNT_PER_DAY and (not last or now - last >= G.COUNT_GAP) then
        pet.counted[counter] = now
        pet.traitCounters[counter] = (pet.traitCounters[counter] or 0) + 1
        rec.kinds[counter] = n + 1
    elseif n == 0 then
        rec.kinds[counter] = 0         -- zählt für den Pflegetag, aber noch nicht wieder fürs Wesen
    end
    if not rec.done and G.KindsToday(pet, day) >= G.KINDS_PER_DAY then
        rec.done, out.careDay = true, true
        pet.bond = (pet.bond or 0) + 1
        if pet.careDays < G.ADULT_DAYS then
            pet.careDays = pet.careDays + 1
            out.evolved = G.SetStage(pet, G.StageOf(pet.careDays))
        end
    end
    return out
end

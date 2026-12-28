--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Logic.lua
    Regeln der Pflege (docs/GDD/ATG/01_GDD.md §5). Rein: kein UI, kein Speicherzugriff, keine Uhr.

    Ein Tier (gameSettings.AZEROTHTINYGUARDIANS.pets[n], Format v = 2):
      id, petType, name, stage, status ("living" | "retired"), traits, dominantTrait, title, traitCounters, devTouched
      vitals, asleep, resting            → Needs.lua
      careDays, bond, today, counted     → Growth.lua
      trip, tricks                       → Trips.lua
      lastCuddle                         Uhrzeit des letzten gezählten Streichelns
]]

local ArcadiaNexus = _G.ArcadiaNexus
local L = {}
ArcadiaNexus.ATG_Logic = L

L.MAX_PETS = 24

-- Pflege → Bedürfnis, Zähler fürs Wesen, Spiel
L.CARE = {
    feed   = { need = "hunger",    counter = "fed",    game = "ATG_CatchGame" },
    wash   = { need = "hygiene",   counter = "washed", game = "ATG_WashGame" },
    ball   = { need = "happiness", counter = "played", game = "ATG_BallGame" },
    trick  = { counter = "trained", game = "ATG_TrickGame" },
    cuddle = { need = "happiness", counter = "petted" },
    sleep  = { need = "energy",    counter = "slept" },
}
L.STAR_GAIN  = { 50, 65, 80 }
L.CUDDLE_GAIN, L.CUDDLE_GAP = 10, 20
L.TRICK_ENERGY = 10                    -- so viel Energie kostet eine Übung

local function TrimName(name)
    if type(name) ~= "string" then return "" end
    return (name:gsub("^%s+", ""):gsub("%s+$", ""))
end

function L:NewPetId(now)
    return string.format("atg-%d-%04d", now, math.random(0, 9999))
end

function L:NewPetState(petType, name, now)
    local PetData = ArcadiaNexus.ATG_PetData
    if not PetData:IsValidType(petType) then return nil end
    local petName = TrimName(name)
    if petName == "" then petName = PetData:GetDefaultName(petType) end
    return {
        v = ArcadiaNexus.ATG_Migrate.VERSION,
        id = self:NewPetId(now), status = "living", petType = petType, name = petName,
        stage = "BABY", careDays = 0, bond = 0, traits = {},
        traitCounters = { fed = 0, washed = 0, trained = 0, petted = 0, healed = 0, slept = 0, played = 0 },
        vitals = ArcadiaNexus.ATG_Needs.NewVitals(now),
    }
end

--- Geht diese Pflege jetzt? Rückgabe: true oder false und der Grund ("away" | "asleep" | "young" | "tired" | "content" | "soon").
function L:CanCare(pet, kind, now)
    local care, Needs = self.CARE[kind], ArcadiaNexus.ATG_Needs
    if not care or not pet or pet.resting then return false, "invalid" end
    if pet.trip then return false, "away" end
    if Needs.SleepState(pet, now) then return false, "asleep" end
    if kind == "trick" then
        if pet.stage == "BABY" then return false, "young" end
        if Needs.Get(pet, "energy", now) < ArcadiaNexus.ATG_Trips.MIN_ENERGY then return false, "tired" end
        return true
    end
    if kind == "cuddle" then
        local last = pet.lastCuddle
        if last and last <= now and now - last < self.CUDDLE_GAP then return false, "soon" end
        return true
    end
    if Needs.Get(pet, care.need, now) >= Needs.CONTENT then return false, "content" end
    return true
end

--- Pflege anwenden; stars nur bei Pflege mit Spiel. Rückgabe wie Growth.Record, dazu learned = Kunststück.
function L:ApplyCare(pet, kind, stars, now, day)
    local care, Needs = self.CARE[kind], ArcadiaNexus.ATG_Needs
    local learned
    if kind == "trick" then
        Needs.Add(pet, "energy", -self.TRICK_ENERGY, now)
        if stars >= 2 then learned = ArcadiaNexus.ATG_Trips.Practice(pet) end
    elseif kind == "sleep" then
        Needs.PutToBed(pet, now)
    elseif kind == "cuddle" then
        Needs.Add(pet, care.need, self.CUDDLE_GAIN, now)
        pet.lastCuddle = now
    else
        Needs.Add(pet, care.need, self.STAR_GAIN[stars], now)
    end
    local out = ArcadiaNexus.ATG_Growth.Record(pet, care.counter, now, day)
    out.learned = learned
    return out
end

function L:CanRetire(pet)
    return pet ~= nil and pet.stage == "ADULT" and pet.status ~= "retired" and pet.trip == nil
end

--- Ruhestand: Das Tier behält alles, seine Zeit steht still.
function L:Retire(pet, now)
    ArcadiaNexus.ATG_Needs.Rest(pet, now)
    pet.status, pet.retiredAt = "retired", now
    pet.retiredAtText = date and date("%d.%m.%Y", now) or tostring(now)
end

--- Dev-Stufensprung (Bedienung im Dev-Addon, PLAN_DEVMODE Schritt 7). Markiert das Tier dauerhaft: devTouched-Tiere
--- zählen nicht für Erfolge und Statistik, ihr Ruhestand meldet kein Ergebnis.
function L:DevAdvanceStage(pet)
    local G = ArcadiaNexus.ATG_Growth
    local stage = pet.stage == "BABY" and "YOUTH" or pet.stage == "YOUTH" and "ADULT" or "BABY"
    pet.devTouched = true
    pet.careDays = stage == "ADULT" and G.ADULT_DAYS or stage == "YOUTH" and G.YOUTH_DAYS or 0
    if stage == "BABY" then pet.title = nil end
    return G.SetStage(pet, stage)
end

--- Stimmung für Sprüche: Schlüssel aus PetComments oder nil, wenn alles gut ist.
local MOODS = { hunger = "hungry", hygiene = "dirty", happiness = "bored", energy = "tired" }
function L:GetMood(pet, now)
    local worst = ArcadiaNexus.ATG_Needs.Worst(pet, now)
    return worst and MOODS[worst] or nil
end

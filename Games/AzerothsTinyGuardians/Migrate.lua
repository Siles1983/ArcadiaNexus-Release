--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Migrate.lua
    Tiere aus 1.3.0 auf Pflegetage und Zeitstempel umstellen (docs/GDD/ATG/01_GDD.md §8).

    Je Tier einmal, erkennbar an pet.v = 2; ein zweiter Lauf ändert nichts. Alte Felder (xp, needs, lastPausedAt,
    cooldowns) bleiben stehen und werden nicht mehr gelesen. Ein unlesbarer Eintrag bleibt unangetastet.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local M = {}
ArcadiaNexus.ATG_Migrate = M

M.VERSION = 2
M.MIN_NEED = 50                      -- niemand kommt nach dem Update zu einem hungrigen Tier
local XP_YOUTH, XP_ADULT = 200, 600  -- Schwellen aus 1.3.0
local RANK = { BABY = 1, YOUTH = 2, ADULT = 3 }

local function Number(value, fallback)
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then return fallback end
    return value
end

function M.IsRetired(pet)
    return pet.status == "retired" or (pet.status == nil and pet.retiredAt ~= nil)
end

--- Lässt sich der Eintrag als Tier lesen?
function M.IsReadable(pet)
    if type(pet) ~= "table" or not ArcadiaNexus.ATG_PetData:IsValidType(pet.petType) then return false end
    if pet.v == M.VERSION and not M.IsRetired(pet) then
        if type(pet.vitals) ~= "table" or type(pet.careDays) ~= "number" then return false end
        for _, key in ipairs(ArcadiaNexus.ATG_Needs.ORDER) do
            local vital = pet.vitals[key]
            if type(vital) ~= "table" or not Number(vital.v) or not Number(vital.t) then return false end
        end
    end
    return pet.v == nil or pet.v == M.VERSION
end

local function StageByXP(xp)
    return xp >= XP_ADULT and "ADULT" or xp >= XP_YOUTH and "YOUTH" or "BABY"
end

--- Pflegetage aus Stufe und XP; die Stufe bleibt immer erhalten.
function M.CareDays(stage, xp)
    local G = ArcadiaNexus.ATG_Growth
    if stage == "ADULT" then return G.ADULT_DAYS end
    if stage == "YOUTH" then
        local days = math.floor(math.max(0, xp - XP_YOUTH) * (G.ADULT_DAYS - G.YOUTH_DAYS) / (XP_ADULT - XP_YOUTH))
        return math.min(G.ADULT_DAYS - 1, G.YOUTH_DAYS + days)
    end
    return math.min(G.YOUTH_DAYS - 1, math.floor(math.max(0, xp) * G.YOUTH_DAYS / XP_YOUTH))
end

--- Ein Tier umstellen. Rückgabe: true, wenn es danach im heutigen Format vorliegt.
function M.Pet(pet, now, isHome)
    if not M.IsReadable(pet) then return false end
    if pet.v == M.VERSION then return true end
    local PetData, Needs = ArcadiaNexus.ATG_PetData, ArcadiaNexus.ATG_Needs
    if type(pet.name) ~= "string" or pet.name == "" then pet.name = PetData:GetDefaultName(pet.petType) end
    if type(pet.traits) ~= "table" then pet.traits = {} end
    if type(pet.traitCounters) ~= "table" then pet.traitCounters = {} end
    for key, value in pairs(pet.traitCounters) do pet.traitCounters[key] = math.max(0, Number(value, 0)) end

    if M.IsRetired(pet) then
        pet.status, pet.v = "retired", M.VERSION
        return true
    end

    local xp = Number(pet.xp, 0)
    local byXP = StageByXP(xp)
    if not RANK[pet.stage] or RANK[byXP] > RANK[pet.stage] then pet.stage = byXP end
    pet.status, pet.careDays, pet.bond = "living", M.CareDays(pet.stage, xp), 0
    if pet.stage ~= "ADULT" then
        -- „Ausgeglichen“ hing in 1.3.0 an jedem Neuling; es entscheidet sich erst mit dem Erwachsenwerden.
        for i = #pet.traits, 1, -1 do
            if pet.traits[i] == "BALANCED" then table.remove(pet.traits, i) end
        end
        pet.title, pet.dominantTrait = nil, nil
    elseif not pet.title then
        ArcadiaNexus.ATG_Growth.Settle(pet)
    end

    local old = type(pet.needs) == "table" and pet.needs or {}
    pet.vitals = Needs.NewVitals(now)
    for _, key in ipairs(Needs.ORDER) do
        pet.vitals[key].v = math.min(Needs.MAX, math.max(M.MIN_NEED, Number(old[key], M.MIN_NEED)))
    end
    if not isHome then pet.resting = true end
    pet.v = M.VERSION
    return true
end

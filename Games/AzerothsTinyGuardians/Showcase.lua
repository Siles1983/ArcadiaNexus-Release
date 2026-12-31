--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Showcase.lua
    „Mein Guardian“ für die Präsentationsbox im Profil (Core/ProfileShowcase.lua). Liest nur die eigenen Tiere, startet kein Spiel.
    Ein Tier aus 1.3.0 wird erst beim nächsten Spielstart umgestellt: Bis dahin fehlen ihm Bindung und Wesen, dann bleiben die Zeilen weg.
    Mit Dev-Werkzeugen veränderte Tiere stehen nicht zur Wahl.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local STAGE = { BABY = "stage_baby", YOUTH = "stage_youth", ADULT = "stage_adult" }

local function L(key) return ArcadiaNexus.LocaleText("AZEROTHTINYGUARDIANS", key) or key end

local function Usable(pet) return pet ~= nil and type(pet.id) == "string" and not pet.devTouched end

local function StageOf(pet)
    return STAGE[pet.stage] and pet.stage or pet.status == "retired" and "ADULT" or "BABY"
end

local function NameOf(pet)
    local PetData = ArcadiaNexus.ATG_PetData
    return type(pet.name) == "string" and pet.name ~= "" and pet.name or PetData:GetDefaultName(pet.petType)
end

--- „Murloc, Jugend“; im Ruhestand mit Zusatz
local function KindLine(pet)
    local text = L(ArcadiaNexus.ATG_PetData.types[pet.petType].localeKey) .. ", " .. L(STAGE[StageOf(pet)])
    if ArcadiaNexus.ATG_Migrate.IsRetired(pet) then text = text .. " (" .. L("showcase_retired") .. ")" end
    return text
end

local function BondLine(pet)
    if type(pet.bond) ~= "number" then return nil end
    local G = ArcadiaNexus.ATG_Growth
    local level = G.BondLevel(pet)
    local nextAt = G.BOND_STEPS[level + 1]
    if not nextAt or ArcadiaNexus.ATG_Migrate.IsRetired(pet) then return L("showcase_bond"):format(level) end
    return L("lbl_bond"):format(level, pet.bond, nextAt)
end

local function Get(id)
    local pet
    for _, p in ipairs(ArcadiaNexus.ATG_Settings:GetPets()) do if Usable(p) and p.id == id then pet = p end end
    if not pet then return nil end
    local lines = {}
    if type(pet.title) == "string" and pet.title ~= "" then lines[1] = "|cffffd700" .. pet.title .. "|r" end
    lines[#lines + 1] = KindLine(pet)
    if type(pet.dominantTrait) == "string" then
        lines[#lines + 1] = L("showcase_nature"):format(L("trait_" .. pet.dominantTrait:lower()))
    end
    lines[#lines + 1] = BondLine(pet)
    local art = ArcadiaNexus.ATG_PetData:GetPainted(pet.petType, StageOf(pet))
    return { title = NameOf(pet), lines = lines, art = art .. "_happy" }
end

local function List()
    local out = {}
    for _, pet in ipairs(ArcadiaNexus.ATG_Settings:GetPets()) do
        if Usable(pet) then out[#out + 1] = { id = pet.id, label = NameOf(pet) .. "  |cff999999" .. KindLine(pet) .. "|r" } end
    end
    return out
end

ArcadiaNexus.RegisterProfileShowcase({
    id = "guardian", order = 30, max = 1, locale = "AZEROTHTINYGUARDIANS",
    labelKey = "showcase_label", emptyKey = "showcase_empty", noneKey = "showcase_none",
    list = List, get = Get,
})

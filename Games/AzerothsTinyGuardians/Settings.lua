--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Settings.lua
    Einstellungen und Spielstand (gameSettings.AZEROTHTINYGUARDIANS): pets, activePetId (das Tier zu Hause), stats, pending, album (Trips.lua).
    Tiere gehen nur als Kopie hinaus; geschrieben wird über SavePet, BringHome und RemovePet.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.ATG_Settings = {}
local S = ArcadiaNexus.ATG_Settings

S.Defaults = {
    soundEnabled     = true,
    soundOnInteract  = true,
    soundOnEvolve    = true,
    soundOnComment   = true,
    showSpeechBubble = true,
    showEmotes       = true,
}

local DB_KEY = "AZEROTHTINYGUARDIANS"

local function DeepCopy(orig)
    if type(orig) ~= "table" then return orig end
    local copy = {}
    for k, v in pairs(orig) do copy[k] = DeepCopy(v) end
    return copy
end

local function DB()
    local db = ArcadiaNexus.GameSettingsStore.Get(DB_KEY)
    if type(db.pets) ~= "table" then db.pets = {} end
    return db
end

function S:Get(key)
    local value = DB()[key]
    if value ~= nil then return value end
    return self.Defaults[key]
end

function S:Set(key, value) DB()[key] = value end

function S:Reset()
    local db = DB()
    for k in pairs(self.Defaults) do db[k] = nil end
end

-- ── Tiere ─────────────────────────────────────────────────────
local function Find(id)
    if id == nil then return nil end
    for i, pet in ipairs(DB().pets) do
        if type(pet) == "table" and pet.id == id then return i, pet end
    end
end

--- Umstellung aus 1.3.0 und Uhrenprüfung, bei jedem Spielstart. Rückgabe: Anzahl unlesbarer Einträge.
function S:Prepare(now)
    local db, M, Needs, Trips = DB(), ArcadiaNexus.ATG_Migrate, ArcadiaNexus.ATG_Needs, ArcadiaNexus.ATG_Trips
    local bad, homeFound, album = 0, false, self:Album()
    for _, pet in ipairs(db.pets) do
        local isHome = type(pet) == "table" and pet.id ~= nil and pet.id == db.activePetId
        if M.Pet(pet, now, isHome) then
            if pet.id == nil then pet.id = ArcadiaNexus.ATG_Logic:NewPetId(now) end
            if pet.status ~= "retired" then
                Needs.FixClock(pet, now)
                Trips.Fix(pet, now)
                if isHome then homeFound = true; Needs.Return(pet, now) else pet.trip = nil; Needs.Rest(pet, now) end
            end
            Trips.Record(album, pet)
            Trips.GrantBond(album, pet)
        else
            bad = bad + 1
        end
    end
    if not homeFound then db.activePetId = nil end
    return bad
end

--- Alle lesbaren Tiere als Kopien, neueste zuerst.
function S:GetPets()
    local out, pets = {}, DB().pets
    for i = #pets, 1, -1 do
        if ArcadiaNexus.ATG_Migrate.IsReadable(pets[i]) then out[#out + 1] = DeepCopy(pets[i]) end
    end
    return out
end

function S:HasAnyPets() return #DB().pets > 0 end
function S:CountPets() return #DB().pets end
function S:IsPetLimitReached() return self:CountPets() >= ArcadiaNexus.ATG_Logic.MAX_PETS end

function S:GetPet(id)
    local _, pet = Find(id)
    return DeepCopy(pet)
end

function S:SavePet(pet)
    local db, i = DB(), Find(pet.id)
    db.pets[i or #db.pets + 1] = DeepCopy(pet)
end

function S:GetHomeId() return DB().activePetId end

--- Dieses Tier wohnt ab jetzt zu Hause, das bisherige ruht im Stall. nil: niemand zu Hause. Rückgabe: Kopie des Tiers.
function S:BringHome(id, now)
    local db, Needs = DB(), ArcadiaNexus.ATG_Needs
    local _, old = Find(db.activePetId)
    local _, new = Find(id)
    if new and (new.status == "retired" or not ArcadiaNexus.ATG_Migrate.IsReadable(new)) then return nil end
    if old and old ~= new and old.status ~= "retired" then old.trip = nil; Needs.Rest(old, now) end
    db.activePetId = new and id or nil
    if new then Needs.Return(new, now) end
    return DeepCopy(new)
end

function S:RemovePet(id)
    local i = Find(id)
    if not i then return false end
    local db = DB()
    table.remove(db.pets, i)
    if db.activePetId == id then db.activePetId = nil end
    return true
end

-- ── Album und Zuhause ─────────────────────────────────────────
--- Der Bereich selbst, nicht als Kopie; geändert wird er nur hier und in Trips.lua.
function S:Album()
    local db = DB()
    if type(db.album) ~= "table" then db.album = {} end
    for _, key in ipairs({ "finds", "items", "placed", "stages", "adults" }) do
        if type(db.album[key]) ~= "table" then db.album[key] = {} end
    end
    return db.album
end

--- Tier zurück: Fund ins Album, Ausflug beendet, beides in einem Zug. Dev-Tiere sammeln nichts.
--- Rückgabe: { find | item = id, new = true, wenn er noch fehlte }
function S:CollectTrip(pet)
    local trip, album = pet.trip, self:Album()
    local id = trip.item or trip.find
    local out = { find = trip.find, item = trip.item, new = not (trip.item and album.items or album.finds)[id] }
    if not pet.devTouched then
        if trip.item then album.items[id] = true else album.finds[id] = (album.finds[id] or 0) + 1 end
    end
    pet.trip = nil
    self:SavePet(pet)
    return out
end

--- Möbelstück auf seinen Platz stellen; steht es schon da, wegräumen.
function S:ToggleItem(id)
    local album, def = self:Album(), ArcadiaNexus.ATG_Trips.Item(id)
    if not def or not album.items[id] then return false end
    if album.placed[def.slot] == id then album.placed[def.slot] = nil else album.placed[def.slot] = id end
    return true
end

-- ── Statistik (Erfolge lesen stats) ───────────────────────────
function S:EnsureStats()
    local db = DB()
    if type(db.stats) ~= "table" then db.stats = {} end
    return db.stats
end

function S:RecordAdoption()
    local st = self:EnsureStats()
    st.adoptions = (st.adoptions or 0) + 1
end

function S:RecordAdultReached(pet)
    local st = self:EnsureStats()
    st.adults = (st.adults or 0) + 1
    if ArcadiaNexus.ATG_Growth.HasTrait(pet, "BALANCED") then st.balancedAdult = true end
end

-- ── Offene Ergebnisse (überstehen /reload) ────────────────────
function S:GetPending()
    local db = DB()
    if type(db.pending) ~= "table" then db.pending = {} end
    return db.pending
end

function S:SavePending(data) self:GetPending()[data.runId] = DeepCopy(data) end
function S:ClearPending(runId) self:GetPending()[runId] = nil end

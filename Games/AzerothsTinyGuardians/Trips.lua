--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Trips.lua
    Ausflüge, Fundstücke, Möbel und Kunststücke (docs/GDD/ATG/01_GDD.md §7). Rein: kein UI, kein Speicherzugriff, keine Uhr.

    pet.trip    { len = "short" | "mid" | "long", from, to = Serverzeit, find = id | nil, item = id | nil }
                Der Fund steht beim Aufbruch fest, /reload ändert daran nichts.
    pet.tricks  gelungene Übungen (0 bis 6 × PRACTICE); je PRACTICE ist ein Kunststück gelernt, in der Reihenfolge TRICKS
    album       { finds = { [id] = Anzahl }, items = { [id] = true }, placed = { [Platz] = id },
                  stages = { [Art] = { [Stufe] = true } }, adults = { [Art] = { name, trait } } }  → Settings.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local T = {}
ArcadiaNexus.ATG_Trips = T

T.ORDER = { "short", "mid", "long" }
T.LEN = {
    short = { time = 30 * 60,  stage = "BABY",  tier = 1, item = 0 },
    mid   = { time = 2 * 3600, stage = "YOUTH", tier = 2, item = 0.25 },   -- item: Chance auf ein fehlendes Möbelstück
    long  = { time = 8 * 3600, stage = "ADULT", tier = 3, item = 0.5 },
}
T.MIN_ENERGY = 25
T.PRACTICE = 5
T.TRICKS = { "wave", "hop", "spin", "dance", "play_dead", "somersault" }

local RANK = { BABY = 1, YOUTH = 2, ADULT = 3 }
local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\AzerothsTinyGuardians\\assets\\"

-- Vier Fundstücke je Heimat. tier: ab welcher Ausflugslänge; trait: Tiere mit diesem Wesen finden es öfter.
T.FINDS = {
    { id = "shell",     home = "MURLOC",     tier = 1, trait = "CLINGY" },
    { id = "bottle",    home = "MURLOC",     tier = 1, trait = "PLAYFUL" },
    { id = "pearl",     home = "MURLOC",     tier = 2, trait = "PICKY" },
    { id = "trident",   home = "MURLOC",     tier = 3, trait = "WARRIOR" },
    { id = "scale",     home = "DRAGON",     tier = 1, trait = "PICKY" },
    { id = "ember",     home = "DRAGON",     tier = 1, trait = "LAZY" },
    { id = "feather",   home = "DRAGON",     tier = 2, trait = "PLAYFUL" },
    { id = "hourglass", home = "DRAGON",     tier = 3, trait = "BALANCED" },
    { id = "candle",    home = "UNDEAD",     tier = 1, trait = "LAZY" },
    { id = "button",    home = "UNDEAD",     tier = 1, trait = "PICKY" },
    { id = "key",       home = "UNDEAD",     tier = 2, trait = "CLINGY" },
    { id = "crown",     home = "UNDEAD",     tier = 3, trait = "GREEDY" },
    { id = "screw",     home = "MECHAGNOME", tier = 1, trait = "BALANCED" },
    { id = "spring",    home = "MECHAGNOME", tier = 1, trait = "PLAYFUL" },
    { id = "lens",      home = "MECHAGNOME", tier = 2, trait = "PICKY" },
    { id = "musicbox",  home = "MECHAGNOME", tier = 3, trait = "CLINGY" },
    { id = "snowball",  home = "FROSTWOLF",  tier = 1, trait = "PLAYFUL" },
    { id = "bone",      home = "FROSTWOLF",  tier = 1, trait = "GREEDY" },
    { id = "bell",      home = "FROSTWOLF",  tier = 2, trait = "LAZY" },
    { id = "horn",      home = "FROSTWOLF",  tier = 3, trait = "WARRIOR" },
    { id = "thorn",     home = "QUILBOAR",   tier = 1, trait = "WARRIOR" },
    { id = "mushroom",  home = "QUILBOAR",   tier = 1, trait = "GREEDY" },
    { id = "necklace",  home = "QUILBOAR",   tier = 2, trait = "BALANCED" },
    { id = "drum",      home = "QUILBOAR",   tier = 3, trait = "WARRIOR" },
}

-- Neun Möbel, drei je Platz. bond: gibt es ab dieser Bindungsstufe; sonst aus mittleren und langen Ausflügen.
T.SLOTS = { "wall", "corner", "floor" }
T.ITEMS = {
    { id = "garland",  slot = "wall",   bond = 1 },
    { id = "picture",  slot = "wall" },
    { id = "lantern",  slot = "wall" },
    { id = "toybox",   slot = "corner", bond = 2 },
    { id = "plant",    slot = "corner" },
    { id = "globe",    slot = "corner" },
    { id = "rug",      slot = "floor",  bond = 3 },
    { id = "cushion",  slot = "floor" },
    { id = "train",    slot = "floor",  bond = 4 },
}

local findById, itemById = {}, {}
for _, def in ipairs(T.FINDS) do findById[def.id], def.icon = def, ASSETS .. "atg_find_" .. def.id end
for _, def in ipairs(T.ITEMS) do itemById[def.id], def.icon = def, ASSETS .. "atg_item_" .. def.id end
function T.Find(id) return findById[id] end
function T.Item(id) return itemById[id] end

-- ── Kunststücke ───────────────────────────────────────────────
--- Rückgabe: Anzahl gelernter Kunststücke, das nächste (oder nil) und seine gelungenen Übungen.
function T.Tricks(pet)
    local n = pet.tricks or 0
    local learned = math.min(#T.TRICKS, math.floor(n / T.PRACTICE))
    return learned, T.TRICKS[learned + 1], T.TRICKS[learned + 1] and n % T.PRACTICE or T.PRACTICE
end

--- Gelungene Übung verbuchen. Rückgabe: das eben gelernte Kunststück oder nil.
function T.Practice(pet)
    local before, trick = T.Tricks(pet)
    if not trick then return nil end
    pet.tricks = (pet.tricks or 0) + 1
    return T.Tricks(pet) > before and trick or nil
end

-- ── Ausflüge ──────────────────────────────────────────────────
function T.Unlocked(pet, len)
    return (RANK[pet.stage] or 1) >= RANK[T.LEN[len].stage]
end

--- Darf das Tier los? Rückgabe: true oder false und der Grund ("away" | "young" | "asleep" | "tired").
function T.CanStart(pet, len, now)
    local Needs = ArcadiaNexus.ATG_Needs
    if not pet or not T.LEN[len] or pet.resting then return false, "invalid" end
    if pet.trip then return false, "away" end
    if not T.Unlocked(pet, len) then return false, "young" end
    if Needs.SleepState(pet, now) then return false, "asleep" end
    if Needs.Get(pet, "energy", now) < T.MIN_ENERGY then return false, "tired" end
    return true
end

local function Pick(list, weight, random)
    local sum = 0
    for _, def in ipairs(list) do sum = sum + weight(def) end
    local at = random() * sum
    for _, def in ipairs(list) do
        at = at - weight(def)
        if at < 0 then return def end
    end
    return list[#list]
end

--- Fund auslosen: kein Doppelter, solange in dieser Länge etwas fehlt. Rückgabe: Fundstück oder nil, Möbel oder nil.
function T.Draw(pet, len, album, random)
    random = random or math.random
    local def = T.LEN[len]
    if random() < def.item then
        local items = {}
        for _, item in ipairs(T.ITEMS) do
            if not item.bond and not album.items[item.id] then items[#items + 1] = item end
        end
        if #items > 0 then return nil, items[math.min(#items, 1 + math.floor(random() * #items))].id end
    end
    local missing, all = {}, {}
    for _, find in ipairs(T.FINDS) do
        if find.tier <= def.tier then
            all[#all + 1] = find
            if not album.finds[find.id] then missing[#missing + 1] = find end
        end
    end
    local trait = pet.stage ~= "BABY" and ArcadiaNexus.ATG_Growth.Style(pet) or nil
    return Pick(#missing > 0 and missing or all, function(find)
        return find.tier * (find.home == pet.petType and 3 or 1) * (find.trait == trait and 2 or 1)
    end, random).id, nil
end

function T.Start(pet, len, album, now, random)
    local find, item = T.Draw(pet, len, album, random)
    pet.trip = { len = len, from = now, to = now + T.LEN[len].time, find = find, item = item }
end

function T.TimeLeft(pet, now) return math.max(0, pet.trip.to - now) end
function T.IsBack(pet, now) return pet.trip ~= nil and now >= pet.trip.to end

--- Beim Spielstart: Unbrauchbare Ausflüge entfallen, eine zurückgestellte Uhr verlängert keinen.
function T.Fix(pet, now)
    local trip = pet.trip
    if trip == nil then return end
    if type(trip) ~= "table" or not T.LEN[trip.len] or type(trip.from) ~= "number" or type(trip.to) ~= "number"
        or not (findById[trip.find] or itemById[trip.item]) then
        pet.trip = nil
    elseif trip.from > now then
        trip.from, trip.to = now, now + T.LEN[trip.len].time
    end
end

-- ── Album ─────────────────────────────────────────────────────
--- Eintrag eines Tiers ins Album: erreichte Stufen, der erste Erwachsene je Art. Dev-Tiere zählen nicht.
function T.Record(album, pet)
    if pet.devTouched then return end
    local seen = album.stages[pet.petType] or {}
    album.stages[pet.petType] = seen
    for stage, rank in pairs(RANK) do
        if rank <= (RANK[pet.stage] or 1) then seen[stage] = true end
    end
    if pet.stage == "ADULT" and not album.adults[pet.petType] then
        album.adults[pet.petType] = { name = pet.name, trait = pet.dominantTrait or (pet.traits or {})[1] }
    end
end

--- Möbel aus der Bindung. Rückgabe: das neue Möbelstück oder nil (höchstens eines je Pflegetag).
function T.GrantBond(album, pet)
    if pet.devTouched then return nil end
    local level, new = ArcadiaNexus.ATG_Growth.BondLevel(pet), nil
    for _, item in ipairs(T.ITEMS) do
        if item.bond and level >= item.bond and not album.items[item.id] then
            album.items[item.id], new = true, item.id
        end
    end
    return new
end

--[[
    ArcadiaNexus
    Games/AzerothsTinyGuardians/AzerothsTinyGuardians_Achievements.lua
    Achievements fuer Azeroth's Tiny Guardians (Kategorie: IDLE)
    Registriert via ArcadiaNexus.RegisterAchievements({...}).
]]

local ArcadiaNexus = _G.ArcadiaNexus

local GAME_ID = "AZEROTHTINYGUARDIANS"

local function getGS(db)
    return db and db.gameSettings and db.gameSettings[GAME_ID]
end

local function iterPets(db)
    local gs = getGS(db)
    -- Altfelder activePet/stall (1.2.x) werden nicht mehr gelesen (Altformate Stufe B).
    local pets = gs and type(gs.pets) == "table" and gs.pets or {}
    -- Per Dev-Sprung hochgestufte Tiere (devTouched) zählen für keinen Erfolg (PLAN_DEVMODE Schritt 7).
    local out = {}
    for _, p in ipairs(pets) do
        if not p.devTouched then out[#out + 1] = p end
    end
    return out
end

local function collectionCount(db)
    return #iterPets(db)
end

local function retiredCount(db)
    local n = 0
    for _, p in ipairs(iterPets(db)) do
        if p.status == "retired" or (not p.status and p.retiredAt) then
            n = n + 1
        end
    end
    return n
end

local function stallCount(db)
    return collectionCount(db)
end

local function adoptionCount(db)
    local gs = getGS(db)
    local st = gs and gs.stats
    if st and (st.adoptions or 0) >= 1 then return st.adoptions end
    return collectionCount(db) >= 1 and 1 or 0
end

local function adultCount(db)
    local gs = getGS(db)
    local st = gs and gs.stats
    if st and (st.adults or 0) >= 1 then return st.adults end
    for _, p in ipairs(iterPets(db)) do
        if p.stage == "ADULT" or p.status == "retired" or p.retiredAt then
            return 1
        end
    end
    return 0
end

local function uniqueStallTypes(db)
    local seen = {}
    local n = 0
    for _, e in ipairs(iterPets(db)) do
        if e.petType and not seen[e.petType] then
            seen[e.petType] = true
            n = n + 1
        end
    end
    return n
end

--- Höchste Bindung unter allen Tieren, auch im Stall und im Ruhestand.
local function bestBond(db)
    local best = 0
    for _, p in ipairs(iterPets(db)) do best = math.max(best, tonumber(p.bond) or 0) end
    return best
end

local function hasBalancedAdult(db)
    local gs = getGS(db)
    if not gs then return 0 end
    if gs.stats and gs.stats.balancedAdult then return 1 end
    -- Ersatzweg nur für erwachsene bzw. in Ruhestand gegangene Tiere: ein Baby hat mit Zählern 0 auch BALANCED
    -- (1.3.0), der Erfolg kam sonst schon bei der ersten Adoption (PLAN_AUDIT_2026-11-22, G-20).
    for _, p in ipairs(iterPets(db)) do
        local adult = p.stage == "ADULT" or p.status == "retired" or (not p.status and p.retiredAt)
        if adult and p.traits then
            for _, t in ipairs(p.traits) do
                if t == "BALANCED" then return 1 end
            end
        end
    end
    return 0
end

ArcadiaNexus.RegisterAchievements({

    {
        id       = "ATG_FIRST_ADOPT",
        gameId   = GAME_ID,
        onProgress = true, -- geprüft über AM:HandleProgress (PLAN_AUDIT_2026-11-22, G-15)
        category = "IDLE",
        title_de = "Erste Adoption",
        title_en = "First Adoption",
        desc_de  = "Adoptiere dein erstes Tier.",
        desc_en  = "Adopt your first pet.",
        icon     = 656556, -- INV_Pet_BabyMurlocs_Blue
        condition = function(data, db)
            if data.gameId ~= GAME_ID then return 0 end
            return adoptionCount(db) >= 1 and 1 or 0
        end,
        tiers = {
            { id = "ATG_FIRST_ADOPT_BRONZE", tierName = "Bronze", target = 1, xp = 15,
              desc_de = "Erstes Tier adoptiert.", desc_en = "Adopted first pet." },
        },
    },

    {
        id       = "ATG_FIRST_ADULT",
        gameId   = GAME_ID,
        onProgress = true, -- geprüft über AM:HandleProgress (PLAN_AUDIT_2026-11-22, G-15)
        category = "IDLE",
        title_de = "Erwachsen geworden",
        title_en = "All Grown Up",
        desc_de  = "Ziehe dein erstes Tier auf, bis es erwachsen ist.",
        desc_en  = "Raise your first pet to adulthood.",
        icon     = "Interface\\Icons\\Achievement_Character_Nightelf_Female",
        condition = function(data, db)
            if data.gameId ~= GAME_ID then return 0 end
            return adultCount(db) >= 1 and 1 or 0
        end,
        tiers = {
            { id = "ATG_FIRST_ADULT_BRONZE", tierName = "Bronze", target = 1, xp = 20,
              desc_de = "Erstes Tier ist erwachsen.", desc_en = "First pet has grown up." },
        },
    },

    {
        id       = "ATG_FIRST_RETIRE",
        gameId   = GAME_ID,
        onProgress = true, -- geprüft über AM:HandleProgress (PLAN_AUDIT_2026-11-22, G-15)
        category = "IDLE",
        title_de = "In den Stall",
        title_en = "To the Barn",
        desc_de  = "Schicke dein erstes Tier in den Ruhestand.",
        desc_en  = "Retire your first pet.",
        icon     = "Interface\\Icons\\INV_Misc_Ticket_Tarot_Stack_01",
        condition = function(data, db)
            if data.gameId ~= GAME_ID then return 0 end
            return retiredCount(db)
        end,
        tiers = {
            { id = "ATG_FIRST_RETIRE_BRONZE", tierName = "Bronze", target = 1, xp = 25,
              desc_de = "Erstes Tier im Ruhestand.", desc_en = "First pet retired." },
        },
    },

    {
        id       = "ATG_COLLECTOR_6",
        gameId   = GAME_ID,
        onProgress = true, -- geprüft über AM:HandleProgress (PLAN_AUDIT_2026-11-22, G-15)
        category = "IDLE",
        title_de = "Sammler",
        title_en = "Collector",
        desc_de  = "Besitze alle 6 Tierarten gleichzeitig.",
        desc_en  = "Own all 6 kinds of pets at the same time.",
        icon     = "Interface\\Icons\\INV_Misc_Pet_01",
        condition = function(data, db)
            if data.gameId ~= GAME_ID then return 0 end
            return uniqueStallTypes(db)
        end,
        tiers = {
            { id = "ATG_COLLECTOR_6_BRONZE", tierName = "Bronze", target = 6, xp = 50,
              desc_de = "Alle 6 Tierarten.", desc_en = "All 6 kinds of pets." },
        },
    },

    {
        id       = "ATG_BALANCED",
        gameId   = GAME_ID,
        onProgress = true, -- geprüft über AM:HandleProgress (PLAN_AUDIT_2026-11-22, G-15)
        category = "IDLE",
        title_de = "Ausgewogen",
        title_en = "Balanced Soul",
        desc_de  = "Ziehe ein erwachsenes Tier mit ausgeglichenem Wesen auf.",
        desc_en  = "Raise an adult pet with a balanced nature.",
        icon     = "Interface\\Icons\\Ability_Druid_BalanceofPower",
        condition = function(data, db)
            if data.gameId ~= GAME_ID then return 0 end
            return hasBalancedAdult(db)
        end,
        tiers = {
            { id = "ATG_BALANCED_BRONZE", tierName = "Bronze", target = 1, xp = 30,
              desc_de = "Ausgeglichenes, erwachsenes Tier.", desc_en = "Balanced adult pet." },
        },
    },

    {
        id       = "ATG_STALL_10",
        gameId   = GAME_ID,
        onProgress = true, -- geprüft über AM:HandleProgress (PLAN_AUDIT_2026-11-22, G-15)
        category = "IDLE",
        title_de = "Tierhalter",
        title_en = "Keeper",
        desc_de  = "Besitze 10 Tiere.",
        desc_en  = "Own 10 pets.",
        icon     = "Interface\\Icons\\INV_Misc_Basket_01",
        condition = function(data, db)
            if data.gameId ~= GAME_ID then return 0 end
            return stallCount(db)
        end,
        tiers = {
            { id = "ATG_STALL_10_BRONZE", tierName = "Bronze", target = 10, xp = 60,
              desc_de = "10 Tiere.", desc_en = "10 pets." },
        },
    },

    {
        id       = "ATG_BOND",
        gameId   = GAME_ID,
        onProgress = true,
        category = "IDLE",
        title_de = "Beste Freunde",
        title_en = "Best Friends",
        desc_de  = "Pflege die Bindung zu einem Tier.",
        desc_en  = "Build a bond with one pet.",
        icon     = "Interface\\Icons\\INV_ValentinesCard02",
        condition = function(data, db)
            if data.gameId ~= GAME_ID then return 0 end
            return bestBond(db)
        end,
        tiers = {
            { id = "ATG_BOND_BRONZE", tierName = "Bronze", target = 7, xp = 20,
              desc_de = "7 Pflegetage mit einem Tier.", desc_en = "7 care days with one pet." },
            { id = "ATG_BOND_SILBER", tierName = "Silber", target = 14, xp = 40,
              desc_de = "14 Pflegetage mit einem Tier.", desc_en = "14 care days with one pet." },
            { id = "ATG_BOND_GOLD", tierName = "Gold", target = 30, xp = 70,
              desc_de = "30 Pflegetage mit einem Tier!", desc_en = "30 care days with one pet!" },
        },
    },
})

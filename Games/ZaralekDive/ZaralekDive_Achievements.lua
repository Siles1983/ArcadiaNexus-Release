local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ZaralekDive/ZaralekDive_Achievements.lua
-- Erfolge von Zaralek Dive (GDD §7): 5 Gruppen à 3 Stufen, dazu ein geheimer. Die Bedingungen lesen nur die Bestenlisten-Einträge
-- (Highscore, Bestwerte eines Flugs als customStats, Summen aus Results.lua) und wirken damit auch rückwirkend.
-- Ausnahme „Vorführeffekt“: die Engine meldet den frühen Absturz sofort (AchievementManager:Trigger mit zdEarlyCrash).

local GAME_ID = "ZARALEKDIVE"

--- Größter Wert (oder Summe) über alle Einträge des Spiels.
local function read(get, add)
    return function(data, db)
        if data.gameId ~= GAME_ID and data._retroactive ~= true then return 0 end
        local n = 0
        for _, entry in pairs((db.leaderboard or {})[GAME_ID] or {}) do
            local v = get(entry) or 0
            n = add and n + v or math.max(n, v)
        end
        return n
    end
end
local function best(stat) return read(function(entry) return (entry.customStats or {})[stat] end) end
local function sum(field) return read(function(entry) return entry[field] end, true) end

--- Absturz auf den ersten Metern, obwohl irgendwann vorher schon ein weiter Flug gelang.
local SHOWN_M = 1500
local function earlyCrash(data, db)
    return data.zdEarlyCrash == true and best("meters")(data, db) >= SHOWN_M and 1 or 0
end

local function group(id, icon, condition, targets, title_de, title_en, desc_de, desc_en, tier_de, tier_en, unit)
    local names, suffix, xp = { "Bronze", "Silber", "Gold" }, { "BRONZE", "SILBER", "GOLD" }, { 15, 30, 55 }
    local tiers = {}
    for i, target in ipairs(targets) do
        tiers[i] = { id = "ZD_" .. id .. "_" .. suffix[i], tierName = names[i], target = target, xp = xp[i],
            desc_de = string.format(tier_de, target / (unit or 1)), desc_en = string.format(tier_en, target / (unit or 1)) }
    end
    return { id = "ZD_" .. id, gameId = GAME_ID, category = "ARCADE", title_de = title_de, title_en = title_en,
        desc_de = desc_de, desc_en = desc_en, icon = "Interface\\Icons\\" .. icon, condition = condition, tiers = tiers }
end

ArcadiaNexus.RegisterAchievements({
    group("SCORE", "INV_Misc_Head_Dragon_Red", read(function(entry) return (entry.highscores or {})[1] end),
        { 1500, 5000, 10000 }, "Herr der Höhle", "Lord of the Cavern",
        "Erreiche hohe Punktzahlen in einem Flug.", "Reach high scores in one flight.",
        "Erreiche %d Punkte in einem Flug.", "Score %d points in one flight."),
    group("METERS", "Ability_Druid_FlightForm", best("meters"), { 1000, 2000, 3500 }, "Tiefenflieger", "Deep Flyer",
        "Fliege weit in die Zaralekhöhle.", "Fly far into Zaralek Cavern.",
        "Fliege %d m in einem Flug.", "Fly %d m in one flight."),
    group("DIVE", "Ability_Rogue_Sprint", best("dive"), { 75, 150, 250 }, "Sturzflug", "Nosedive",
        "Halte den vollen Schwung.", "Keep your full momentum.",
        "Fliege %d m am Stück mit ×5.", "Fly %d m in a row at ×5."),
    group("CRYSTALS", "INV_Misc_Gem_Crystal_02", sum("zdCrystals"), { 25, 100, 400 }, "Kristallhort", "Crystal Hoard",
        "Sammle Kristalle in der Zaralekhöhle.", "Collect crystals in Zaralek Cavern.",
        "Sammle insgesamt %d Kristalle.", "Collect %d crystals in total."),
    group("TOTAL", "INV_Misc_Map_01", sum("zdMeters"), { 10000, 50000, 200000 }, "Höhlenkundler", "Cave Explorer",
        "Lege in der Zaralekhöhle große Strecken zurück.", "Cover long distances in Zaralek Cavern.",
        "Fliege insgesamt %d km.", "Fly %d km in total.", 1000),
    { id = "ZD_EARLY", gameId = GAME_ID, category = "ARCADE", hidden = true,
      title_de = "Vorführeffekt", title_en = "It Worked Yesterday",
      desc_de = "Eben ging es doch noch!", desc_en = "I swear it worked a moment ago!",
      icon = "Interface\\Icons\\Ability_Rogue_FeignDeath", condition = earlyCrash,
      tiers = { { id = "ZD_EARLY_GOLD", tierName = "Gold", target = 1, xp = 25,
          desc_de = "Stürze innerhalb der ersten 20 Meter ab, nachdem du zuvor mindestens 1500 Meter erreicht hast.",
          desc_en = "Crash within the first 20 metres after having reached at least 1500 metres before." } } },
})

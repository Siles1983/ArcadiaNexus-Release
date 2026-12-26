local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/WorkWork_Achievements.lua
-- Erfolge von „Arbeit, Arbeit!“ (E-WW26): 6 Gruppen à 3 Stufen. Die Bedingungen lesen nur die Bestenlisten-Einträge
-- (Summen aus Results.lua, Stände als customStats-Maximum) und wirken damit auch rückwirkend. Fortschritt zählt mit
-- jedem verbuchten Schichtbericht.

local GAME_ID = "WORKWORK"

local function entries(db) return (db.leaderboard or {})[GAME_ID] or {} end
local function eligible(data) return data.gameId == GAME_ID or data._retroactive == true end

local function sum(field)
    return function(data, db)
        if not eligible(data) then return 0 end
        local n = 0
        for _, entry in pairs(entries(db)) do n = n + (entry[field] or 0) end
        return n
    end
end

local function best(stat)
    return function(data, db)
        if not eligible(data) then return 0 end
        local n = 0
        for _, entry in pairs(entries(db)) do n = math.max(n, (entry.customStats or {})[stat] or 0) end
        return n
    end
end

local function reputation(data, db)
    return best("rank")(data, db) + best("stars")(data, db)
end

local function tiers(id, targets, de, en, labels)
    local names, suffix, xp = { "Bronze", "Silber", "Gold" }, { "BRONZE", "SILBER", "GOLD" }, { 15, 30, 55 }
    local out = {}
    for i, target in ipairs(targets) do
        local shown = labels and labels[i] or tostring(target)
        out[i] = { id = "WW_" .. id .. "_" .. suffix[i], tierName = names[i], target = target, xp = xp[i],
            desc_de = string.format(de, shown.de or shown), desc_en = string.format(en, shown.en or shown) }
    end
    return out
end

local function group(id, title_de, title_en, desc_de, desc_en, icon, condition, tierList)
    return { id = "WW_" .. id, gameId = GAME_ID, category = "IDLE",
        title_de = title_de, title_en = title_en, desc_de = desc_de, desc_en = desc_en,
        icon = "Interface\\Icons\\" .. icon, condition = condition, tiers = tierList }
end

ArcadiaNexus.RegisterAchievements({
    group("EARN", "Klingende Münze", "Clinking Coin",
        "Verdiene Schmiedemarken in einer Schmiede.", "Earn Forge Marks in one forge.",
        "INV_Misc_Coin_17", best("lifetime"),
        tiers("EARN", { 1e6, 1e11, 1e15 }, "Verdiene %s Schmiedemarken in einer Schmiede.",
            "Earn %s Forge Marks in one forge.",
            { { de = "1 Million", en = "1 million" }, { de = "100 Milliarden", en = "100 billion" },
              { de = "1 Billiarde", en = "1 quadrillion" } })),
    group("STRIKES", "Hammerhand", "Hammer Hand",
        "Schlage auf den Amboss.", "Strike the anvil.",
        "INV_Hammer_14", sum("wwStrikes"),
        tiers("STRIKES", { 1000, 10000, 50000 }, "Schlage insgesamt %s-mal zu.", "Strike %s times in total.")),
    group("WORKPIECES", "Meisterstück", "Masterpiece",
        "Stelle Werkstücke am Amboss fertig.", "Finish workpieces at the anvil.",
        "INV_Sword_04", sum("wwWorkpieces"),
        tiers("WORKPIECES", { 50, 500, 2500 }, "Stelle insgesamt %s Werkstücke fertig.",
            "Finish %s workpieces in total.")),
    group("RUSH", "Goblinpünktlich", "Goblin Punctual",
        "Nimm Eilaufträge des Kuriers an.", "Accept rush orders from the courier.",
        "INV_Letter_04", sum("wwRush"),
        tiers("RUSH", { 10, 100, 500 }, "Nimm insgesamt %s Eilaufträge an.", "Accept %s rush orders in total.")),
    group("LEVEL", "Ausbauwut", "Expansion Fever",
        "Baue eine Station weit aus.", "Upgrade a station far.",
        "INV_Misc_Gear_01", best("maxLevel"),
        tiers("LEVEL", { 100, 1000, 5000 }, "Bringe eine Station auf Stufe %s.", "Bring a station to level %s.")),
    group("REP", "Ruf der Schmiede", "Forge Renown",
        "Steige im Ruf der Schmiede auf.", "Rise in the renown of your forge.",
        "INV_Misc_Gem_Diamond_01", reputation,
        tiers("REP", { 2, 4, 10 }, "Erreiche %s Rufstufen (Ränge und Sterne).",
            "Reach %s renown steps (ranks and stars).")),
})

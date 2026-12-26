local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/GallywixSlots_Achievements.lua
-- Erfolge von „Gallywix - Fistful of Fortune“ (GDD §9.2). Die Bedingungen lesen nur die Bestenlisten-Einträge
-- (Summen aus score.aggregate in Results.lua, Maxima aus customStats) und wirken damit auch rückwirkend.
-- onProgress: Ereignisse zählen schon mit dem Zwischenstand nach jeder Runde, nicht erst beim Partieende.
-- Dev-Partien buchen nie und lösen darum nichts aus.

local GAME_ID = "GALLYWIXSLOTS"
local CATEGORY = "KARTEN"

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

local function once(id, title_de, title_en, desc_de, desc_en, icon, condition, xp)
    return { id = "GWS_" .. id, gameId = GAME_ID, category = CATEGORY, onProgress = true,
        title_de = title_de, title_en = title_en, desc_de = desc_de, desc_en = desc_en,
        icon = "Interface\\Icons\\" .. icon, condition = condition,
        tiers = { { id = "GWS_" .. id .. "_GOLD", tierName = "Gold", target = 1, xp = xp or 20, desc_de = desc_de, desc_en = desc_en } } }
end

--- Tausendertrennung wie in der jeweiligen Sprache: „2.500“ und “2,500”.
local function Grouped(n, sep)
    local s = tostring(n)
    return #s > 3 and (s:sub(1, -4) .. sep .. s:sub(-3)) or s
end

local function tiered(id, title_de, title_en, desc_de, desc_en, icon, condition, targets, fmt_de, fmt_en)
    local names, suffix, xp = { "Bronze", "Silber", "Gold" }, { "BRONZE", "SILBER", "GOLD" }, { 15, 30, 55 }
    local tiers = {}
    for i, target in ipairs(targets) do
        tiers[i] = { id = "GWS_" .. id .. "_" .. suffix[i], tierName = names[i], target = target, xp = xp[i],
            desc_de = string.format(fmt_de, Grouped(target, ".")), desc_en = string.format(fmt_en, Grouped(target, ",")) }
    end
    return { id = "GWS_" .. id, gameId = GAME_ID, category = CATEGORY, onProgress = true,
        title_de = title_de, title_en = title_en, desc_de = desc_de, desc_en = desc_en,
        icon = "Interface\\Icons\\" .. icon, condition = condition, tiers = tiers }
end

ArcadiaNexus.RegisterAchievements({
    once("FIRST_STRIKE", "Erster Treffer", "First Punch",
        "Lande deinen ersten erfolgreichen Schlag.", "Land your first successful punch.",
        "INV_Gauntlets_04", sum("gwsStrikeOk")),
    once("FIRST_BUST", "Kaputtgehauen", "Busted",
        "Erlebe deinen ersten Totalausfall.", "Suffer your first bust.",
        "INV_Misc_Gear_02", sum("gwsBusts")),
    once("OVERPRESSURE", "Überdruck", "Overpressure",
        "Sichere einen Gewinn mit ×5.", "Secure a win at ×5.",
        "Spell_Fire_SelfDestruct", sum("gwsX5"), 30),
    once("GREED", "Gier ist gut", "Greed Is Good",
        "Verliere einen ungesicherten Jackpot durch einen Schlag.", "Lose an unsecured jackpot to a punch.",
        "INV_Misc_Coin_04", sum("gwsJackpotLost"), 30),
    once("JACKPOT", "Handelsprinz", "Trade Prince",
        "Sichere deinen ersten Jackpot.", "Secure your first jackpot.",
        "INV_Misc_Coin_17", sum("gwsJackpots"), 40),
    tiered("BUSTS", "Schrotthändler", "Scrap Dealer",
        "Erlebe Totalausfälle.", "Suffer busts.",
        "Trade_Engineering", sum("gwsBusts"), { 10, 50, 100 },
        "Erlebe insgesamt %s Totalausfälle.", "Suffer %s busts in total."),
    once("GENTLE", "Samthandschuh", "Velvet Glove",
        "Schließe eine Partie ohne einen einzigen Schlag ab.", "Finish a game without a single punch.",
        "INV_Gauntlets_19", best("noStrike")),
    once("BROKE_EARLY", "Pleite vor Feierabend", "Broke Before Closing",
        "Beende eine Partie vor Runde 10 mangels Kapital.", "End a game before round 10 for lack of chips.",
        "INV_Misc_Coin_01", best("brokeEarly")),
    tiered("FORTUNE", "Goblinvermögen", "Goblin Fortune",
        "Häufe Chips in einem Slot an.", "Pile up chips in one slot.",
        "INV_Misc_Coin_02", best("peakCapital"), { 2500, 5000, 10000 },
        "Erreiche %s Chips in einem Slot.", "Reach %s chips in one slot."),
    once("BONUS_FREE", "Überstunden", "Overtime",
        "Schließe die Freidrehungen ab.", "Finish the free spins.",
        "INV_Misc_PocketWatch_01", sum("gwsBonusFree")),
    once("BONUS_VAULT", "Schatzkammer", "Treasure Vault",
        "Öffne den Tresor.", "Open the vault.",
        "INV_Misc_Gear_01", sum("gwsBonusVault")),
    once("BONUS_DYN", "Sprengmeister", "Demolition Expert",
        "Zünde das Dynamit.", "Light the dynamite.",
        "INV_Misc_Bomb_05", sum("gwsBonusDyn")),
})

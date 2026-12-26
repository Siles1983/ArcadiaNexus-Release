local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/RunePuzzle_Achievements.lua
-- Erfolge von Rune Puzzle (GDD §8.1): 5 Gruppen à 3 Stufen. Die Bedingungen lesen nur die Bestenlisten-Einträge
-- (Highscore, Rundenbestwerte als customStats, Summen aus Results.lua) und wirken damit auch rückwirkend.

local GAME_ID = "RUNEPUZZLE"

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

local function bestScore(data, db)
    if not eligible(data) then return 0 end
    local n = 0
    for _, entry in pairs(entries(db)) do n = math.max(n, (entry.highscores or {})[1] or 0) end
    return n
end

local function tiers(id, targets, de, en)
    local names, suffix, xp = { "Bronze", "Silber", "Gold" }, { "BRONZE", "SILBER", "GOLD" }, { 15, 30, 55 }
    local out = {}
    for i, target in ipairs(targets) do
        out[i] = { id = "RP_" .. id .. "_" .. suffix[i], tierName = names[i], target = target, xp = xp[i],
            desc_de = string.format(de, target), desc_en = string.format(en, target) }
    end
    return out
end

local function group(id, title_de, title_en, desc_de, desc_en, icon, condition, tierList)
    return { id = "RP_" .. id, gameId = GAME_ID, category = "DENKSPIELE",
        title_de = title_de, title_en = title_en, desc_de = desc_de, desc_en = desc_en,
        icon = "Interface\\Icons\\" .. icon, condition = condition, tiers = tierList }
end

ArcadiaNexus.RegisterAchievements({
    group("SCORE", "Runenmeister", "Rune Master",
        "Erreiche hohe Punktzahlen in einer Partie Rune Puzzle.", "Reach high scores in one game of Rune Puzzle.",
        "INV_Misc_Rune_06", bestScore,
        tiers("SCORE", { 750, 2500, 6000 }, "Erreiche %d Punkte in einer Partie.", "Score %d points in one game.")),
    group("LINES", "Tafelreiniger", "Tablet Cleaner",
        "Löse Reihen und Spalten in Rune Puzzle auf.", "Clear rows and columns in Rune Puzzle.",
        "INV_Misc_StoneTablet_04", sum("rpLines"),
        tiers("LINES", { 100, 400, 1200 }, "Löse insgesamt %d Reihen oder Spalten auf.", "Clear %d rows or columns in total.")),
    group("COMBO", "Runenkette", "Rune Chain",
        "Halte die Combo in Rune Puzzle am Leben.", "Keep the combo alive in Rune Puzzle.",
        "Spell_Arcane_Arcane04", best("bestCombo"),
        tiers("COMBO", { 5, 10, 18 }, "Erreiche Combo-Stufe %d in einer Partie.", "Reach combo level %d in one game.")),
    group("MULTI", "Kreuzfeuer", "Crossfire",
        "Löse in Rune Puzzle mehrere Reihen oder Spalten gleichzeitig auf.", "Clear several rows or columns at once in Rune Puzzle.",
        "Spell_Holy_PowerInfusion", best("bestMulti"),
        tiers("MULTI", { 2, 3, 4 }, "Löse %d Reihen oder Spalten gleichzeitig auf.", "Clear %d rows or columns at once.")),
    group("CLEAN", "Reine Tafel", "Clean Slate",
        "Räume die Tafel in Rune Puzzle vollständig leer.", "Clear the whole board in Rune Puzzle.",
        "Spell_Holy_DivineIllumination", sum("rpBoardClears"),
        tiers("CLEAN", { 1, 3, 10 }, "Räume die Tafel insgesamt %dx leer.", "Clear the whole board %d times in total.")),
})

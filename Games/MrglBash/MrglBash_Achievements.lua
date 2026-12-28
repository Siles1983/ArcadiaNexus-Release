-- ArcadiaNexus – Games/MrglBash/MrglBash_Achievements.lua
-- Erfolge von Mrgl-Bash (PLAN_MRGLBASH Abschnitt 4): 6 öffentliche, 2 geheime (hidden, wie Gallywix).
-- Bedingungen lesen nur die Bestenlisten-Einträge (Summen aus Results.lua, Rundenbestwerte als customStats);
-- dadurch funktionieren sie auch rückwirkend.

local ArcadiaNexus = _G.ArcadiaNexus
local GAME_ID = "MRGLBASH"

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

-- Overflow-Treffer zählen nur auf Schwer mit Overflow (Schlüssel "hard").
local function floodHits(data, db)
    if not eligible(data) then return 0 end
    return (entries(db).hard or {}).mbhOverflowHits or 0
end

local function tiers(id, targets, de, en)
    local names, suffix, xp = { "Bronze", "Silber", "Gold" }, { "BRONZE", "SILBER", "GOLD" }, { 15, 30, 55 }
    local out = {}
    for i, target in ipairs(targets) do
        out[i] = { id = "MBH_" .. id .. "_" .. suffix[i], tierName = names[i], target = target, xp = xp[i],
            desc_de = string.format(de, target), desc_en = string.format(en, target) }
    end
    return out
end

local function single(id, de, en)
    return { { id = "MBH_" .. id .. "_GOLD", tierName = "Gold", target = 1, xp = 25, desc_de = de, desc_en = en } }
end

local function group(id, title_de, title_en, desc_de, desc_en, icon, condition, tierList, hidden)
    return { id = "MBH_" .. id, gameId = GAME_ID, category = "GESCHICK",
        title_de = title_de, title_en = title_en, desc_de = desc_de, desc_en = desc_en,
        icon = "Interface\\Icons\\" .. icon, condition = condition, tiers = tierList, hidden = hidden }
end

ArcadiaNexus.RegisterAchievements({
    group("HITS", "Mrgl-Jäger", "Mrgl Hunter",
        "Triff Murlocs in Mrgl-Bash. Bomben zählen nicht.", "Hit murlocs in Mrgl-Bash. Bombs don't count.",
        "INV_Misc_Head_Murloc_01", sum("mbhHits"),
        tiers("HITS", { 100, 500, 2000 }, "Triff %d Murlocs.", "Hit %d murlocs.")),
    group("SCORE", "Höhlenkönig", "King of the Caves",
        "Erziele hohe Punktzahlen in einer Runde Mrgl-Bash.", "Score high in a single round of Mrgl-Bash.",
        "INV_Hammer_14", bestScore,
        tiers("SCORE", { 400, 900, 1600 }, "Erziele %d Punkte in einer Runde.", "Score %d points in one round.")),
    group("COMBO", "Mrrglkette", "Mrrgl Chain",
        "Triff viele Murlocs in Folge, ohne danebenzuhauen.", "Hit many murlocs in a row without missing.",
        "Spell_Nature_Lightning", best("maxCombo"),
        tiers("COMBO", { 10, 20, 30 }, "Erreiche eine Combo von %d.", "Reach a combo of %d.")),
    group("COOKIE", "Keksdieb", "Cookie Thief",
        "Triff Captain Cookie.", "Hit Captain Cookie.",
        "INV_Misc_Coin_01", sum("mbhCookies"),
        tiers("COOKIE", { 1, 15, 50 }, "Triff Captain Cookie %d-mal.", "Hit Captain Cookie %d times.")),
    group("FEINT", "Nicht reingelegt", "Not Fooled",
        "Triff Finten, bevor sie wieder abtauchen.", "Hit feints before they duck away.",
        "Ability_Rogue_Feint", sum("mbhFeints"),
        tiers("FEINT", { 10, 50, 150 }, "Triff %d Finten.", "Hit %d feints.")),
    group("FLOOD", "Flutwelle", "Tidal Wave",
        "Triff Murlocs in der Murloc-Flut auf Schwer.", "Hit murlocs during overflow on Hard.",
        "Spell_Frost_SummonWaterElemental", floodHits,
        tiers("FLOOD", { 25, 100, 300 }, "Triff %d Murlocs in der Murloc-Flut auf Schwer.",
            "Hit %d murlocs during overflow on Hard.")),
    group("FINLEY", "Ein Gentleman der Tiefe", "A Gentleman of the Deep",
        "Triff Sir Finley Mrrgglton. Er nimmt es dir nicht übel, die Runde ist trotzdem vorbei.",
        "Hit Sir Finley Mrrgglton. He doesn't mind, but the round is over anyway.",
        "INV_Misc_Map_01", best("finleyHit"),
        single("FINLEY", "Triff Sir Finley Mrrgglton.", "Hit Sir Finley Mrrgglton."), true),
    group("SPLASH", "Aaaaughibbrgubugbugrguburgle!", "Aaaaughibbrgubugbugrguburgle!",
        "Beende eine Runde, weil eine Bombe dir die letzten Sekunden raubt.",
        "End a round because a bomb steals your last seconds.",
        "INV_Misc_Bomb_04", best("bombEnd"),
        single("SPLASH", "Eine Bombe bringt die Restzeit auf 0.", "A bomb brings the remaining time to 0."), true),
})

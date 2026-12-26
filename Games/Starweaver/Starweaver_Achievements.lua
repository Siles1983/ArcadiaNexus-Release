-- ArcadiaNexus – Games/Starweaver/Starweaver_Achievements.lua
-- Erfolge von Starweaver (PLAN_STARWEAVER Abschnitt 4, E-SW7). Bedingungen lesen nur die Bestenlisten-Einträge:
-- Kampagne über customStats des Schlüssels „campaign“ (bester Spielstand), Chaos über die Siege je Stufe.
-- Dadurch wirken sie auch rückwirkend.

local ArcadiaNexus = _G.ArcadiaNexus
local GAME_ID = "STARWEAVER"

local function entries(db) return (db.leaderboard or {})[GAME_ID] or {} end
local function eligible(data) return data.gameId == GAME_ID or data._retroactive == true end

--- Kampagnenwert (bester Spielstand).
local function campaign(stat)
    return function(data, db)
        if not eligible(data) then return 0 end
        local entry = entries(db).campaign
        return entry and (entry.customStats or {})[stat] or 0
    end
end

--- Gelöste Chaos-Rätsel (Siege), alle oder nur eine Stufe.
local function chaosWins(only)
    return function(data, db)
        if not eligible(data) then return 0 end
        local n = 0
        for _, key in ipairs(only and { only } or { "easy", "normal", "hard" }) do
            n = n + ((entries(db)[key] or {}).wins or 0)
        end
        return n
    end
end

local function tiers(id, targets, de, en)
    local names, suffix, xp = { "Bronze", "Silber", "Gold" }, { "BRONZE", "SILBER", "GOLD" }, { 15, 30, 55 }
    local out = {}
    for i, target in ipairs(targets) do
        out[i] = { id = "SW_" .. id .. "_" .. suffix[i], tierName = names[i], target = target, xp = xp[i],
            desc_de = string.format(de, target), desc_en = string.format(en, target) }
    end
    return out
end

local function single(id, target, de, en)
    return { { id = "SW_" .. id .. "_GOLD", tierName = "Gold", target = target, xp = 25, desc_de = de, desc_en = en } }
end

local function group(id, title_de, title_en, desc_de, desc_en, icon, condition, tierList)
    return { id = "SW_" .. id, gameId = GAME_ID, category = "RAETSEL",
        title_de = title_de, title_en = title_en, desc_de = desc_de, desc_en = desc_en,
        icon = "Interface\\Icons\\" .. icon, condition = condition, tiers = tierList }
end

ArcadiaNexus.RegisterAchievements({
    group("LEVELS", "Entwirrer", "Untangler",
        "Löse Level der Starweaver-Kampagne.", "Solve levels of the Starweaver campaign.",
        "INV_Misc_Map_01", campaign("clearedLevel"),
        tiers("LEVELS", { 10, 50, 100 }, "Löse Level %d der Kampagne.", "Solve level %d of the campaign.")),
    group("STARS", "Sternensammler", "Star Collector",
        "Sammle Sterne in der Kampagne (bester Spielstand).", "Collect stars in the campaign (best save).",
        "Spell_Nature_StarFall", campaign("totalStars"),
        tiers("STARS", { 50, 150, 300 }, "Sammle %d Sterne.", "Collect %d stars.")),
    group("PERFECT", "Meisterweber", "Master Weaver",
        "Löse Kampagnenlevel mit drei Sternen.", "Solve campaign levels with three stars.",
        "Spell_Arcane_StarFire", campaign("perfectLevels"),
        tiers("PERFECT", { 10, 50, 100 }, "Bringe %d Level auf drei Sterne.", "Bring %d levels to three stars.")),
    group("CONSTELLATIONS", "Sternenweber", "Starweaver",
        "Enthülle Sternbilder in der Kampagne.", "Reveal constellations in the campaign.",
        "INV_Misc_Gem_Sapphire_02", campaign("constellations"),
        tiers("CONSTELLATIONS", { 3, 6, 10 }, "Enthülle %d Sternbilder.", "Reveal %d constellations.")),
    group("CHAOS", "Fadenzieher", "Threadpuller",
        "Löse Chaos-Rätsel.", "Solve Chaos puzzles.",
        "Spell_Arcane_Arcane04", chaosWins(nil),
        tiers("CHAOS", { 5, 25, 100 }, "Löse %d Chaos-Rätsel.", "Solve %d Chaos puzzles.")),
    group("CHAOS_HARD", "Meisterknoten", "Master Knot",
        "Löse ein Chaos-Rätsel auf Schwer.", "Solve a Chaos puzzle on Hard.",
        "Spell_Shadow_Teleport", chaosWins("hard"),
        single("CHAOS_HARD", 1, "Löse ein Chaos-Rätsel auf Schwer.", "Solve a Chaos puzzle on Hard.")),
    group("CAMPAIGN", "Der Weg ist das Ziel", "The Journey Is the Goal",
        "Löse das letzte Level der Kampagne.", "Solve the final level of the campaign.",
        "Achievement_General", campaign("clearedLevel"),
        single("CAMPAIGN", 100, "Löse Level 100.", "Solve level 100.")),
})

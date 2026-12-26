local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Totemfall/Totemfall_Achievements.lua
-- Erfolge (GDD §6): 5 Gruppen à 3 Stufen, dazu der geheime „BOOM!“. Die Bedingungen lesen nur den Bestenlisten-Eintrag „campaign“
-- (Werte des besten Spielstands als customStats, Summen aus Results.lua) und wirken damit auch rückwirkend.

local GAME_ID = "TOTEMFALL"

local function read(get)
    return function(data, db)
        if data.gameId ~= GAME_ID and data._retroactive ~= true then return 0 end
        local entry = ((db.leaderboard or {})[GAME_ID] or {}).campaign
        return entry and get(entry) or 0
    end
end
local function best(stat) return read(function(entry) return (entry.customStats or {})[stat] end) end
local function sum(field) return read(function(entry) return entry[field] end) end

local function group(id, icon, condition, targets, title_de, title_en, desc_de, desc_en, tier_de, tier_en, first_de, first_en)
    local names, suffix, xp = { "Bronze", "Silber", "Gold" }, { "BRONZE", "SILBER", "GOLD" }, { 15, 30, 55 }
    local tiers = {}
    for i, target in ipairs(targets) do
        tiers[i] = { id = "TF_" .. id .. "_" .. suffix[i], tierName = names[i], target = target, xp = xp[i],
            desc_de = string.format(target == 1 and first_de or tier_de, target), desc_en = string.format(target == 1 and first_en or tier_en, target) }
    end
    return { id = "TF_" .. id, gameId = GAME_ID, category = "STRATEGIE", title_de = title_de, title_en = title_en,
        desc_de = desc_de, desc_en = desc_en, icon = "Interface\\Icons\\" .. icon, condition = condition, tiers = tiers }
end

ArcadiaNexus.RegisterAchievements({
    group("LEVELS", "INV_Misc_Map_01", best("clearedLevel"), { 4, 8, 12 }, "Hüter des Risses", "Keeper of the Rift",
        "Schaffe Level der Totemfall-Kampagne.", "Clear levels of the Totemfall campaign.",
        "Schaffe Level %d.", "Clear level %d."),
    group("STARS", "Spell_Nature_StarFall", best("totalStars"), { 12, 24, 36 }, "Meister der Elemente", "Master of the Elements",
        "Sammle Sterne in der Kampagne (bester Spielstand).", "Collect stars in the campaign (best save).",
        "Sammle %d Sterne.", "Collect %d stars."),
    group("CLEAN", "Spell_Nature_StoneSkinTotem", best("cleanLevels"), { 1, 5, 12 }, "Kein Durchkommen", "None Shall Pass",
        "Schaffe Level, ohne dass ein Dämon den Riss erreicht (bester Spielstand).", "Clear levels without a demon reaching the rift (best save).",
        "Schaffe %d Level ohne Aufladung des Risses.", "Clear %d levels without any charge of the rift.",
        "Schaffe ein Level ohne Aufladung des Risses.", "Clear a level without any charge of the rift."),
    group("ERUPTIONS", "Spell_Fire_Volcano", sum("tfEruptions"), { 100, 500, 2000 }, "Vulkanologe", "Volcanologist",
        "Lass brennende Dämonen mit Erdtotems ausbrechen.", "Make burning demons erupt with earth totems.",
        "Löse insgesamt %d Eruptionen aus.", "Trigger %d eruptions in total."),
    group("CHAINS", "Spell_Nature_ChainLightning", sum("tfChains"), { 300, 1500, 6000 }, "Überspannung", "Overvoltage",
        "Lass Blitze auf nasse Dämonen überspringen.", "Make lightning jump between wet demons.",
        "Löse insgesamt %d Überschläge aus.", "Trigger %d chains in total."),
    { id = "TF_BOOM", gameId = GAME_ID, category = "STRATEGIE", hidden = true, title_de = "BOOM!", title_en = "BOOM!",
      desc_de = "Das hat man bis Orgrimmar gehört.", desc_en = "They heard that all the way to Orgrimmar.",
      icon = "Interface\\Icons\\Spell_Fire_SelfDestruct", condition = best("boom"),
      tiers = { { id = "TF_BOOM_GOLD", tierName = "Gold", target = 8, xp = 25,
          desc_de = "Triff mit einer einzigen Eruption mindestens acht Dämonen.", desc_en = "Hit at least eight demons with a single eruption." } } },
})

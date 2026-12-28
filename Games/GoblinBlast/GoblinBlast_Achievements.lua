local ArcadiaNexus = _G.ArcadiaNexus
local function Sum(db, value)
    local total = 0
    for _, entry in pairs(db.leaderboard and db.leaderboard.GOBLINBLAST or {}) do total = total + value(entry) end
    return total
end

-- Geschaffte Level beider Modi; Altbestand vor ruleVersion 2 zählt mit seinen Siegen.
local function Cleared(entry)
    if entry.runRuleVersion ~= 2 then return entry.wins or 0 end
    return (entry.legacyWins or 0) + (entry.clearedStages or 0) + (entry.campaignWins or 0)
end

ArcadiaNexus.RegisterAchievements({

    {
        id="GB_WINS", gameId="GOBLINBLAST", category="ARCADE",
        onProgress = true,  -- zählt auch bei Zwischenständen (STATS), siehe AM:HandleProgress
        title_de="Sprengmeister", title_en="Demolition Expert",
        desc_de="Schaffe Level in Kampagne und Endlos-Modus.", desc_en="Clear levels in campaign and endless mode.",
        icon="Interface\\Icons\\INV_Misc_Bomb_02",
        condition = function(data, db)
            if data.gameId ~= "GOBLINBLAST" then return 0 end
            return Sum(db, Cleared)
        end,
        tiers = {
            { id="GB_WINS_BRONZE", tierName="Bronze", target=5,  xp=15, desc_de="Schaffe 5 Level.",  desc_en="Clear 5 levels."  },
            { id="GB_WINS_SILBER", tierName="Silber", target=20, xp=30, desc_de="Schaffe 20 Level.", desc_en="Clear 20 levels." },
            { id="GB_WINS_GOLD",   tierName="Gold",   target=40, xp=55, desc_de="Schaffe 40 Level.", desc_en="Clear 40 levels." },
        },
    },

    {
        id="GB_WALLS", gameId="GOBLINBLAST", category="ARCADE",
        onProgress = true,  -- zählt auch bei Zwischenständen (STATS), siehe AM:HandleProgress
        title_de="Abrissbirne", title_en="Wrecking Ball",
        desc_de="Sprenge Kisten in Kampagne und Endlos-Modus.", desc_en="Blow up crates in campaign and endless mode.",
        icon="Interface\\Icons\\INV_Misc_StoneTablet_05",
        condition = function(data, db)
            if data.gameId ~= "GOBLINBLAST" then return 0 end
            return Sum(db, function(entry) return entry.crates or 0 end)
        end,
        tiers = {
            { id="GB_WALLS_BRONZE", tierName="Bronze", target=100,  xp=15, desc_de="Sprenge 100 Kisten.",  desc_en="Blow up 100 crates."  },
            { id="GB_WALLS_SILBER", tierName="Silber", target=500,  xp=35, desc_de="Sprenge 500 Kisten.",  desc_en="Blow up 500 crates."  },
            { id="GB_WALLS_GOLD",   tierName="Gold",   target=2000, xp=60, desc_de="Sprenge 2000 Kisten!", desc_en="Blow up 2000 crates!" },
        },
    },

    {
        id="GB_LEVEL", gameId="GOBLINBLAST", category="ARCADE",
        title_de="Levelstürmer", title_en="Level Crusher",
        desc_de="Arbeite dich durch die Hallen der Kampagne.", desc_en="Work your way through the campaign halls.",
        icon="Interface\\Icons\\INV_Misc_Bomb_04",
        condition = function(data, db)
            if data.gameId ~= "GOBLINBLAST" then return 0 end
            -- Level öffnen sich der Reihe nach: Wer Level 20 schafft, hat Halle 1 und 2 hinter sich.
            return data.mode == "campaign" and data.result == "WIN" and data.stats.level or 0
        end,
        tiers = {
            { id="GB_LEVEL_BRONZE", tierName="Bronze", target=10, xp=20, desc_de="Schaffe Halle 1.",   desc_en="Clear Hall 1."   },
            { id="GB_LEVEL_SILBER", tierName="Silber", target=20, xp=40, desc_de="Schaffe Halle 2.",   desc_en="Clear Hall 2."   },
            { id="GB_LEVEL_GOLD",   tierName="Gold",   target=40, xp=70, desc_de="Schaffe alle 40 Level!", desc_en="Clear all 40 levels!" },
        },
    },

    {
        id="GB_CHAIN", gameId="GOBLINBLAST", category="ARCADE",
        onProgress = true,  -- zählt auch bei Zwischenständen (STATS), siehe AM:HandleProgress
        title_de="Kettenreaktion", title_en="Chain Reaction",
        desc_de="Zünde Bomben und Pulverfässer in einer Kettenreaktion.", desc_en="Set off bombs and powder kegs in a single chain reaction.",
        icon="Interface\\Icons\\Spell_Fire_SelfDestruct",
        condition = function(data, db)
            if data.gameId ~= "GOBLINBLAST" then return 0 end
            return data.stats and data.stats.maxChain or 0
        end,
        tiers = {
            { id="GB_CHAIN_BRONZE", tierName="Bronze", target=3, xp=20, desc_de="3er-Kette.", desc_en="Chain of 3." },
            { id="GB_CHAIN_SILBER", tierName="Silber", target=5, xp=40, desc_de="5er-Kette.", desc_en="Chain of 5." },
            { id="GB_CHAIN_GOLD",   tierName="Gold",   target=8, xp=60, desc_de="8er-Kette!", desc_en="Chain of 8!" },
        },
    },

    {
        id = "GB_STARS", gameId = "GOBLINBLAST", category = "ARCADE",
        title_de = "Sternschnuppen", title_en = "Shooting Stars",
        desc_de = "Sammle Sterne in einem Speicherplatz.",
        desc_en = "Collect stars in one save slot.",
        icon = "Interface\\Icons\\Spell_Nature_StarFall",
        condition = function(data, db)
            if data.gameId ~= "GOBLINBLAST" and not data._retroactive then return 0 end
            local best = 0
            for _, entry in pairs(db.leaderboard and db.leaderboard.GOBLINBLAST or {}) do best = math.max(best, entry.campaignStars or 0) end
            return best
        end,
        tiers = {
            { id = "GB_STARS_BRONZE", tierName = "Bronze", target = 40, xp = 20,
              desc_de = "Sammle 40 Sterne.", desc_en = "Collect 40 stars." },
            { id = "GB_STARS_SILBER", tierName = "Silber", target = 80, xp = 40,
              desc_de = "Sammle 80 Sterne.", desc_en = "Collect 80 stars." },
            { id = "GB_STARS_GOLD", tierName = "Gold", target = 120, xp = 70,
              desc_de = "Sammle 120 Sterne!", desc_en = "Collect 120 stars!" },
        },
    },

    {
        id = "GB_ENDLESS", gameId = "GOBLINBLAST", category = "ARCADE",
        onProgress = true,  -- zählt auch bei Zwischenständen (STATS), siehe AM:HandleProgress
        title_de = "Kein Feierabend", title_en = "No Quitting Time",
        desc_de = "Schaffe Level im Endlos-Modus.",
        desc_en = "Clear levels in endless mode.",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        condition = function(data)
            if data.gameId ~= "GOBLINBLAST" or data.mode ~= nil then return 0 end
            return data.stats and data.stats.clearedLevel or 0
        end,
        tiers = {
            { id = "GB_ENDLESS_BRONZE", tierName = "Bronze", target = 4, xp = 20,
              desc_de = "Schaffe Level 4.", desc_en = "Clear level 4." },
            { id = "GB_ENDLESS_SILBER", tierName = "Silber", target = 8, xp = 40,
              desc_de = "Schaffe Level 8.", desc_en = "Clear level 8." },
            { id = "GB_ENDLESS_GOLD", tierName = "Gold", target = 12, xp = 70,
              desc_de = "Schaffe alle 12 Level!", desc_en = "Clear all 12 levels!" },
        },
    },

    {
        id = "GB_FUSE", gameId = "GOBLINBLAST", category = "ARCADE",
        hidden = true,
        title_de = "Wo war noch mal der Ausgang?", title_en = "Where Was the Exit Again?",
        desc_de = "Lass die Zündschnur ganz abbrennen.",
        desc_en = "Let the fuse burn all the way down.",
        icon = "Interface\\Icons\\Spell_Fire_Fire",
        condition = function(data)
            if data.gameId ~= "GOBLINBLAST" or data.mode ~= "campaign" or (data.stats and data.stats.burned) ~= 1 then return 0 end
            return 1
        end,
        tiers = {
            { id = "GB_FUSE_GOLD", tierName = "Gold", target = 1, xp = 25,
              desc_de = "Lass die Zündschnur ganz abbrennen.", desc_en = "Let the fuse burn all the way down." },
        },
    },
})

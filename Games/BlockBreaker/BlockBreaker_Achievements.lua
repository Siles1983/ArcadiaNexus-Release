--[[
    ArcadiaNexus
    Games/BlockBreaker/BlockBreaker_Achievements.lua
    Achievements fuer BlockBreaker (Kategorie: ARCADE)
    Registriert via ArcadiaNexus.RegisterAchievements({...}).
]]

local ArcadiaNexus = _G.ArcadiaNexus

-- Höchste Schwierigkeit mit einem Sieg: 1 = Einfach, 2 = Normal, 3 = Schwer.
local function BestWonDifficulty(db)
    local board = db.leaderboard and db.leaderboard.BLOCKBREAKER or {}
    for rank, key in ipairs({ "hard", "normal", "easy" }) do
        if ((board[key] or {}).wins or 0) > 0 then return 4 - rank end
    end
    return 0
end

ArcadiaNexus.RegisterAchievements({

    {
        id       = "BB_LEVEL",
        onProgress = true,  -- zählt auch bei Zwischenständen (STATS), siehe AM:HandleProgress
        gameId   = "BLOCKBREAKER",
        category = "ARCADE",
        title_de = "Unaufhaltsam",
        title_en = "Unstoppable",
        desc_de  = "Erreiche hohe Level in BlockBreaker.",
        desc_en  = "Reach high levels in BlockBreaker.",
        icon     = "Interface\\Icons\\Ability_Warrior_Charge",
        condition = function(data, db)
            if data.gameId ~= "BLOCKBREAKER" then return 0 end
            local level = data.stats and data.stats.levelReached or 0
            return level
        end,
        tiers = {
            { id="BB_LEVEL_BRONZE", tierName="Bronze", target=10,  xp=20, desc_de="Erreiche Level 10.",  desc_en="Reach level 10."  },
            { id="BB_LEVEL_SILBER", tierName="Silber", target=50,  xp=45, desc_de="Erreiche Level 50.",  desc_en="Reach level 50."  },
            { id="BB_LEVEL_GOLD",   tierName="Gold",   target=100, xp=80, desc_de="Erreiche Level 100!", desc_en="Reach level 100!" },
        },
    },

    {
        id       = "BB_COMBO",
        onProgress = true,  -- zählt auch bei Zwischenständen (STATS), siehe AM:HandleProgress
        gameId   = "BLOCKBREAKER",
        category = "ARCADE",
        title_de = "Querschläger",
        title_en = "Ricochet",
        desc_de  = "Erziele hohe Combos in BlockBreaker.",
        desc_en  = "Achieve high combos in BlockBreaker.",
        icon     = 1029721, -- Ability_FoundryRaid_BlastWave
        condition = function(data, db)
            if data.gameId ~= "BLOCKBREAKER" then return 0 end
            local combo = data.stats and data.stats.maxCombo or 0
            return combo
        end,
        tiers = {
            { id="BB_COMBO_BRONZE", tierName="Bronze", target=5,  xp=20, desc_de="Zerstöre 5 Blöcke ohne Paddlekontakt.",  desc_en="Destroy 5 blocks without paddle contact."  },
            { id="BB_COMBO_SILBER", tierName="Silber", target=10, xp=40, desc_de="Zerstöre 10 Blöcke ohne Paddlekontakt.", desc_en="Destroy 10 blocks without paddle contact." },
            { id="BB_COMBO_GOLD",   tierName="Gold",   target=20, xp=65, desc_de="Zerstöre 20 Blöcke ohne Paddlekontakt!", desc_en="Destroy 20 blocks without paddle contact!" },
        },
    },

    {
        id = "BB_CLEAR", gameId = "BLOCKBREAKER", category = "ARCADE",
        onProgress = true,  -- zählt auch bei Zwischenständen (STATS), siehe AM:HandleProgress
        title_de = "Kein Stein auf dem anderen", title_en = "No Stone Unturned",
        desc_de = "Räume alle 100 Level in einem Durchgang ab.",
        desc_en = "Clear all 100 levels in one run.",
        icon = "Interface\\Icons\\INV_Stone_15",
        condition = function(data, db)
            if data.gameId ~= "BLOCKBREAKER" and not data._retroactive then return 0 end
            return BestWonDifficulty(db)
        end,
        tiers = {
            { id = "BB_CLEAR_BRONZE", tierName = "Bronze", target = 1, xp = 20,
              desc_de = "Alle 100 Level auf Einfach oder höher.", desc_en = "All 100 levels on Easy or higher." },
            { id = "BB_CLEAR_SILBER", tierName = "Silber", target = 2, xp = 40,
              desc_de = "Alle 100 Level auf Normal oder höher.", desc_en = "All 100 levels on Normal or higher." },
            { id = "BB_CLEAR_GOLD", tierName = "Gold", target = 3, xp = 70,
              desc_de = "Alle 100 Level auf Schwer!", desc_en = "All 100 levels on Hard!" },
        },
    },
})

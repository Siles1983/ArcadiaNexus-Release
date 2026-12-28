--[[
    ArcadiaNexus
    Games/AlienDefense/AlienDefense_Achievements.lua
    Achievements fuer AlienDefense (Kategorie: ARCADE)
    Registriert via ArcadiaNexus.RegisterAchievements({...}).
]]

local ArcadiaNexus = _G.ArcadiaNexus

-- Höchste Schwierigkeit mit einem Sieg: 1 = Einfach, 2 = Normal, 3 = Schwer.
local function BestWonDifficulty(db)
    local board = db.leaderboard and db.leaderboard.ALIENDEFENSE or {}
    for rank, key in ipairs({ "hard", "normal", "easy" }) do
        if ((board[key] or {}).wins or 0) > 0 then return 4 - rank end
    end
    return 0
end

ArcadiaNexus.RegisterAchievements({

    {
        id       = "AD_WAVES",
        onProgress = true,  -- zählt auch bei Zwischenständen (STATS), siehe AM:HandleProgress
        gameId   = "ALIENDEFENSE",
        category = "ARCADE",
        title_de = "Planetenverteidiger",
        title_en = "Planet Defender",
        desc_de  = "Überlebe Angriffswellen in Alien Defense.",
        desc_en  = "Survive attack waves in Alien Defense.",
        icon     = 7554216, -- INV_12_DH_Void_Ability_StarFragments
        condition = function(data, db)
            if data.gameId ~= "ALIENDEFENSE" then return 0 end
            local wave = data.stats and data.stats.clearedWave or 0
            return wave
        end,
        tiers = {
            { id="AD_WAVES_BRONZE", tierName="Bronze", target=5,  xp=20, desc_de="Überlebe Welle 5.",  desc_en="Survive wave 5."  },
            { id="AD_WAVES_SILBER", tierName="Silber", target=10, xp=40, desc_de="Überlebe Welle 10.", desc_en="Survive wave 10." },
            { id="AD_WAVES_GOLD",   tierName="Gold",   target=20, xp=70, desc_de="Überlebe Welle 20!", desc_en="Survive wave 20!" },
        },
    },

    {
        id       = "AD_KILLS",
        onProgress = true,  -- zählt auch bei Zwischenständen (STATS), siehe AM:HandleProgress
        gameId   = "ALIENDEFENSE",
        category = "ARCADE",
        title_de = "Alienvernichter",
        title_en = "Alien Exterminator",
        desc_de  = "Besiege viele Aliens in Alien Defense.",
        desc_en  = "Defeat many aliens in Alien Defense.",
        icon     = "Interface\\Icons\\Ability_Marksmanship",
        condition = function(data, db)
            if data.gameId ~= "ALIENDEFENSE" then return 0 end
            local kills = data.killDelta or (data.stats and data.stats.enemiesKilled) or 0
            if kills <= 0 then return 0 end
            local prog = db.achievements and db.achievements.progress
                         and db.achievements.progress["AD_KILLS"]
            return (prog and prog.current or 0) + kills
        end,
        tiers = {
            { id="AD_KILLS_BRONZE", tierName="Bronze", target=50,  xp=15, desc_de="Besiege 50 Aliens.",  desc_en="Defeat 50 aliens."  },
            { id="AD_KILLS_SILBER", tierName="Silber", target=150, xp=35, desc_de="Besiege 150 Aliens.", desc_en="Defeat 150 aliens." },
            { id="AD_KILLS_GOLD",   tierName="Gold",   target=400, xp=65, desc_de="Besiege 400 Aliens!", desc_en="Defeat 400 aliens!" },
        },
    },

    {
        id = "AD_VICTORY", gameId = "ALIENDEFENSE", category = "ARCADE",
        onProgress = true,  -- zählt auch bei Zwischenständen (STATS), siehe AM:HandleProgress
        title_de = "Erde gerettet", title_en = "Earth Saved",
        desc_de = "Überstehe alle 30 Wellen.",
        desc_en = "Survive all 30 waves.",
        icon = "Interface\\Icons\\INV_BannerPVP_02",
        condition = function(data, db)
            if data.gameId ~= "ALIENDEFENSE" and not data._retroactive then return 0 end
            return BestWonDifficulty(db)
        end,
        tiers = {
            { id = "AD_VICTORY_BRONZE", tierName = "Bronze", target = 1, xp = 20,
              desc_de = "Alle 30 Wellen auf Einfach oder höher.", desc_en = "All 30 waves on Easy or higher." },
            { id = "AD_VICTORY_SILBER", tierName = "Silber", target = 2, xp = 40,
              desc_de = "Alle 30 Wellen auf Normal oder höher.", desc_en = "All 30 waves on Normal or higher." },
            { id = "AD_VICTORY_GOLD", tierName = "Gold", target = 3, xp = 70,
              desc_de = "Alle 30 Wellen auf Schwer!", desc_en = "All 30 waves on Hard!" },
        },
    },

    {
        id = "AD_ENDLESS", gameId = "ALIENDEFENSE", category = "ARCADE",
        onProgress = true,  -- zählt auch bei Zwischenständen (STATS), siehe AM:HandleProgress
        title_de = "Nachsitzen fürs Mutterschiff", title_en = "Mothership Detention",
        desc_de = "Halte nach Welle 30 weiter durch.",
        desc_en = "Hold out beyond wave 30.",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        condition = function(data)
            if data.gameId ~= "ALIENDEFENSE" then return 0 end
            local wave = data.stats and data.stats.clearedWave or 0
            return wave > 30 and wave or 0
        end,
        tiers = {
            { id = "AD_ENDLESS_BRONZE", tierName = "Bronze", target = 33, xp = 20,
              desc_de = "Überstehe Welle 33.", desc_en = "Survive wave 33." },
            { id = "AD_ENDLESS_SILBER", tierName = "Silber", target = 36, xp = 40,
              desc_de = "Überstehe Welle 36.", desc_en = "Survive wave 36." },
            { id = "AD_ENDLESS_GOLD", tierName = "Gold", target = 40, xp = 70,
              desc_de = "Überstehe Welle 40!", desc_en = "Survive wave 40!" },
        },
    },
})

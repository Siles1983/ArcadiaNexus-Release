local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/TitansSeal_Achievements.lua
-- Erfolge von Titan's Seal (E-TS16 b): Siege, wenige Versuche, Siege auf Schwer. Sie zählen nur Titan's-Seal-Siege
-- (eigene Bestenliste TITANSSEAL); Codebreaker-Erfolge werden beim Entfernen von Codebreaker zu Heldentaten (E-TS23).

local GAME_ID = "TITANSSEAL"

local function entries(db) return (db.leaderboard or {})[GAME_ID] or {} end
local function eligible(data) return data.gameId == GAME_ID or data._retroactive == true end

local function totalWins(data, db)
    if not eligible(data) then return 0 end
    local n = 0
    for _, entry in pairs(entries(db)) do n = n + (entry.wins or 0) end
    return n
end

local function hardWins(data, db)
    if not eligible(data) then return 0 end
    return (entries(db).hard or {}).wins or 0
end

local function quick(data)
    if data.gameId ~= GAME_ID or data.result ~= "WIN" then return 0 end
    local attempts = data.stats and data.stats.attemptCount or 999
    if attempts <= 3 then return 3 end
    if attempts <= 4 then return 2 end
    if attempts <= 5 then return 1 end
    return 0
end

ArcadiaNexus.RegisterAchievements({
    {
        id = "TS_WINS", gameId = GAME_ID, category = "DENKSPIELE",
        title_de = "Siegelbrecher", title_en = "Seal Breaker",
        desc_de = "Öffne Siegel in Titan's Seal.", desc_en = "Open seals in Titan's Seal.",
        icon = "Interface\\Icons\\INV_Misc_Rune_01",
        condition = totalWins,
        tiers = {
            { id = "TS_WINS_BRONZE", tierName = "Bronze", target = 5,  xp = 15, desc_de = "Öffne 5 Siegel.",  desc_en = "Open 5 seals."  },
            { id = "TS_WINS_SILBER", tierName = "Silber", target = 20, xp = 30, desc_de = "Öffne 20 Siegel.", desc_en = "Open 20 seals." },
            { id = "TS_WINS_GOLD",   tierName = "Gold",   target = 50, xp = 55, desc_de = "Öffne 50 Siegel!", desc_en = "Open 50 seals!" },
        },
    },
    {
        id = "TS_QUICK", gameId = GAME_ID, category = "DENKSPIELE",
        title_de = "Titanenlogik", title_en = "Titan Logic",
        desc_de = "Öffne das Siegel in wenigen Versuchen.", desc_en = "Open the seal in few attempts.",
        icon = "Interface\\Icons\\Spell_Arcane_Arcane04",
        condition = quick,
        tiers = {
            { id = "TS_QUICK_BRONZE", tierName = "Bronze", target = 1, xp = 25, desc_de = "Sieg in max. 5 Versuchen.", desc_en = "Win in at most 5 attempts." },
            { id = "TS_QUICK_SILBER", tierName = "Silber", target = 2, xp = 45, desc_de = "Sieg in max. 4 Versuchen.", desc_en = "Win in at most 4 attempts." },
            { id = "TS_QUICK_GOLD",   tierName = "Gold",   target = 3, xp = 70, desc_de = "Sieg in max. 3 Versuchen!", desc_en = "Win in at most 3 attempts!" },
        },
    },
    {
        id = "TS_HARD", gameId = GAME_ID, category = "DENKSPIELE",
        title_de = "Bezwinger der Wächter", title_en = "Bane of the Wardens",
        desc_de = "Öffne Siegel auf Schwer.", desc_en = "Open seals on Hard.",
        icon = "Interface\\Icons\\INV_Misc_StoneTablet_05",
        condition = hardWins,
        tiers = {
            { id = "TS_HARD_BRONZE", tierName = "Bronze", target = 1,  xp = 25, desc_de = "Gewinne 1x auf Schwer.",  desc_en = "Win 1 game on Hard."   },
            { id = "TS_HARD_SILBER", tierName = "Silber", target = 10, xp = 50, desc_de = "Gewinne 10x auf Schwer.", desc_en = "Win 10 games on Hard."  },
            { id = "TS_HARD_GOLD",   tierName = "Gold",   target = 25, xp = 80, desc_de = "Gewinne 25x auf Schwer!", desc_en = "Win 25 games on Hard!" },
        },
    },

    {
        id = "TS_LAST", gameId = "TITANSSEAL", category = "DENKSPIELE",
        hidden = true,
        title_de = "Auf den letzten Drücker", title_en = "Down to the Wire",
        desc_de = "Knacke das Siegel mit dem allerletzten Versuch.",
        desc_en = "Break the seal with your very last attempt.",
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        condition = function(data)
            if data.gameId ~= "TITANSSEAL" or data.result ~= "WIN" then return 0 end
            local logic, used = ArcadiaNexus.TS_Logic, data.stats and data.stats.attemptCount
            local config = logic and logic.CONFIGS[data.difficulty]
            return used and config and used == config.attempts and 1 or 0
        end,
        tiers = {
            { id = "TS_LAST_GOLD", tierName = "Gold", target = 1, xp = 25,
              desc_de = "Knacke das Siegel mit dem allerletzten Versuch.", desc_en = "Break the seal with your very last attempt." },
        },
    },
})

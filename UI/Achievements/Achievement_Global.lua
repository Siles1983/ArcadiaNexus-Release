--[[
    ArcadiaNexus
    UI/Achievements/Achievement_Global.lua
    Spielübergreifende Achievement-Definitionen (gameId = "ALLGEMEIN").
]]

local ArcadiaNexus = _G.ArcadiaNexus

local groups = {}

--- Summen über alle Spiele, samt gesicherter Zähler und Kampagnenlevel (Core/ScoreManager.lua).
local function Totals(db)
    return ArcadiaNexus.ScoreManager:GetOverallTotals(db.leaderboard or {})
end

-- ============================================================
-- SPIELÜBERGREIFENDE ACHIEVEMENTS
-- ============================================================

-- Gesamt-Spielanzahl
groups[#groups + 1] = {
    id       = "GLOBAL_GAMES_PLAYED",
    gameId   = "ALLGEMEIN",
    category = nil,
    title_de = "Spielsüchtig",
    title_en = "Game Addict",
    desc_de  = "Spiele eine bestimmte Anzahl an Spielen.",
    desc_en  = "Play a certain number of games.",
    icon     = "Interface\\Icons\\INV_Misc_Dice_02",
    condition = function(data, db)
        if data._retroactive then return data.totalGames or 0 end
        return Totals(db).games
    end,
    tiers = {
        { id="GLOBAL_GAMES_PLAYED_BRONZE", tierName="Bronze", target=25,  xp=15, desc_de="Spiele 25 Spiele.",   desc_en="Play 25 games."   },
        { id="GLOBAL_GAMES_PLAYED_SILBER", tierName="Silber", target=100, xp=30, desc_de="Spiele 100 Spiele.",  desc_en="Play 100 games."  },
        { id="GLOBAL_GAMES_PLAYED_GOLD",   tierName="Gold",   target=500, xp=60, desc_de="Spiele 500 Spiele.",  desc_en="Play 500 games."  },
    },
}

-- Gesamt-Siege
groups[#groups + 1] = {
    id       = "GLOBAL_WINS",
    gameId   = "ALLGEMEIN",
    category = nil,
    title_de = "Siegreicher Held",
    title_en = "Victorious Hero",
    desc_de  = "Gewinne Spiele in Arcadia Nexus.",
    desc_en  = "Win games in Arcadia Nexus.",
    icon     = 236700, -- Achievement_Win_Wintergrasp
    condition = function(data, db)
        if data._retroactive then return data.totalWins or 0 end
        return Totals(db).wins
    end,
    tiers = {
        { id="GLOBAL_WINS_BRONZE", tierName="Bronze", target=10,  xp=15, desc_de="Gewinne 10 Spiele.",  desc_en="Win 10 games."  },
        { id="GLOBAL_WINS_SILBER", tierName="Silber", target=50,  xp=30, desc_de="Gewinne 50 Spiele.",  desc_en="Win 50 games."  },
        { id="GLOBAL_WINS_GOLD",   tierName="Gold",   target=200, xp=60, desc_de="Gewinne 200 Spiele.", desc_en="Win 200 games." },
    },
}

local function BestChallengeStreak(db, kind)
    local history = db.challenges and db.challenges.history
    local streak = history and history[kind]
    return streak and math.max(streak.best or 0, streak.current or 0) or 0
end

groups[#groups + 1] = {
    id = "GLOBAL_LOGIN_STREAK", gameId = "ALLGEMEIN",
    title_de = "Wiedersehen im Nexus", title_en = "Back to the Nexus",
    desc_de = "Logge dich an aufeinanderfolgenden Tagen ein.",
    desc_en = "Log in on consecutive days.",
    icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    condition = function(_, db)
        local streak = db.streak
        return streak and math.max(streak.best or 0, streak.current or 0) or 0
    end,
    tiers = {
        { id="GLOBAL_LOGIN_STREAK_BRONZE", tierName="Bronze", target=7, xp=20, desc_de="Logge dich 7 Tage in Folge ein.", desc_en="Log in for 7 consecutive days." },
        { id="GLOBAL_LOGIN_STREAK_SILBER", tierName="Silber", target=14, xp=40, desc_de="Logge dich 14 Tage in Folge ein.", desc_en="Log in for 14 consecutive days." },
        { id="GLOBAL_LOGIN_STREAK_GOLD", tierName="Gold", target=30, xp=75, desc_de="Logge dich 30 Tage in Folge ein.", desc_en="Log in for 30 consecutive days." },
    },
}

groups[#groups + 1] = {
    id = "GLOBAL_DAILY_STREAK", gameId = "ALLGEMEIN",
    title_de = "Täglicher Spieler", title_en = "Daily Player",
    desc_de = "Schließe an aufeinanderfolgenden Tagen mindestens eine tägliche Herausforderung ab.",
    desc_en = "Complete at least one daily challenge on consecutive days.",
    icon = "Interface\\Icons\\INV_Misc_Note_01",
    condition = function(_, db) return BestChallengeStreak(db, "dailyStreak") end,
    tiers = {
        { id="GLOBAL_DAILY_STREAK_BRONZE", tierName="Bronze", target=10, xp=20, desc_de="Schließe an 10 Tagen in Folge mindestens eine tägliche Herausforderung ab.", desc_en="Complete a daily challenge on 10 consecutive days." },
        { id="GLOBAL_DAILY_STREAK_SILBER", tierName="Silber", target=25, xp=40, desc_de="Schließe an 25 Tagen in Folge mindestens eine tägliche Herausforderung ab.", desc_en="Complete a daily challenge on 25 consecutive days." },
        { id="GLOBAL_DAILY_STREAK_GOLD", tierName="Gold", target=50, xp=75, desc_de="Schließe an 50 Tagen in Folge mindestens eine tägliche Herausforderung ab.", desc_en="Complete a daily challenge on 50 consecutive days." },
    },
}

groups[#groups + 1] = {
    id = "GLOBAL_WEEKLY_STREAK", gameId = "ALLGEMEIN",
    title_de = "Durchhaltevermögen", title_en = "Perseverance",
    desc_de = "Schließe in aufeinanderfolgenden Wochen mindestens eine wöchentliche Herausforderung ab.",
    desc_en = "Complete at least one weekly challenge in consecutive weeks.",
    icon = "Interface\\Icons\\INV_Misc_Calendar_01",
    condition = function(_, db) return BestChallengeStreak(db, "weeklyStreak") end,
    tiers = {
        { id="GLOBAL_WEEKLY_STREAK_BRONZE", tierName="Bronze", target=4, xp=20, desc_de="Schließe in 4 Wochen in Folge mindestens eine wöchentliche Herausforderung ab.", desc_en="Complete a weekly challenge in 4 consecutive weeks." },
        { id="GLOBAL_WEEKLY_STREAK_SILBER", tierName="Silber", target=8, xp=40, desc_de="Schließe in 8 Wochen in Folge mindestens eine wöchentliche Herausforderung ab.", desc_en="Complete a weekly challenge in 8 consecutive weeks." },
        { id="GLOBAL_WEEKLY_STREAK_GOLD", tierName="Gold", target=12, xp=75, desc_de="Schließe in 12 Wochen in Folge mindestens eine wöchentliche Herausforderung ab.", desc_en="Complete a weekly challenge in 12 consecutive weeks." },
    },
}

groups[#groups + 1] = {
    id = "GLOBAL_CHALLENGES", gameId = "ALLGEMEIN",
    title_de = "Pflichtbewusst", title_en = "Sense of Duty",
    desc_de = "Schließe Herausforderungen ab.",
    desc_en = "Complete challenges.",
    icon = "Interface\\Icons\\INV_Scroll_03",
    condition = function(_, db)
        local history = db.challenges and db.challenges.history
        return history and history.completedTotal or 0
    end,
    tiers = {
        { id="GLOBAL_CHALLENGES_BRONZE", tierName="Bronze", target=10, xp=20, desc_de="Schließe 10 Herausforderungen ab.", desc_en="Complete 10 challenges." },
        { id="GLOBAL_CHALLENGES_SILBER", tierName="Silber", target=50, xp=40, desc_de="Schließe 50 Herausforderungen ab.", desc_en="Complete 50 challenges." },
        { id="GLOBAL_CHALLENGES_GOLD", tierName="Gold", target=150, xp=70, desc_de="Schließe 150 Herausforderungen ab!", desc_en="Complete 150 challenges!" },
    },
}

groups[#groups + 1] = {
    id = "GLOBAL_TROPHIES", gameId = "ALLGEMEIN",
    title_de = "Kurator", title_en = "Curator",
    desc_de = "Enthülle Trophäen.",
    desc_en = "Reveal trophies.",
    icon = "Interface\\Icons\\Achievement_General_StayClassy",
    condition = function(data)
        if data.gameId then return nil end  -- Ein Spielergebnis enthüllt nichts; geprüft wird bei TROPHY_REVEALED und beim Einloggen.
        return (ArcadiaNexus.CollectionManager:GetCounts())
    end,
    tiers = {
        { id="GLOBAL_TROPHIES_BRONZE", tierName="Bronze", target=10, xp=20, desc_de="Enthülle 10 Trophäen.", desc_en="Reveal 10 trophies." },
        { id="GLOBAL_TROPHIES_SILBER", tierName="Silber", target=50, xp=40, desc_de="Enthülle 50 Trophäen.", desc_en="Reveal 50 trophies." },
        { id="GLOBAL_TROPHIES_GOLD", tierName="Gold", target=125, xp=70, desc_de="Enthülle 125 Trophäen!", desc_en="Reveal 125 trophies!" },
    },
}

groups[#groups + 1] = {
    id = "GLOBAL_TAVERNGOLD", gameId = "ALLGEMEIN",
    title_de = "Goldener Krug", title_en = "Golden Tankard",
    desc_de = "Verdiene Tavern Gold.",
    desc_en = "Earn Tavern Gold.",
    icon = "Interface\\Icons\\INV_Misc_Coin_17",
    condition = function(_, db) return db.tavernGold and db.tavernGold.lifetime or 0 end,  -- insgesamt verdient, nicht der Bestand
    tiers = {
        { id="GLOBAL_TAVERNGOLD_BRONZE", tierName="Bronze", target=250, xp=20, desc_de="Verdiene insgesamt 250 Tavern Gold.", desc_en="Earn 250 Tavern Gold in total." },
        { id="GLOBAL_TAVERNGOLD_SILBER", tierName="Silber", target=750, xp=40, desc_de="Verdiene insgesamt 750 Tavern Gold.", desc_en="Earn 750 Tavern Gold in total." },
        { id="GLOBAL_TAVERNGOLD_GOLD", tierName="Gold", target=1500, xp=70, desc_de="Verdiene insgesamt 1.500 Tavern Gold!", desc_en="Earn 1,500 Tavern Gold in total!" },
    },
}

-- Ein eigener Gold-Erfolg pro Titel-Freischaltung ab Level 5.
local XPM = ArcadiaNexus.XPManager
local locales = ArcadiaNexus._locales and ArcadiaNexus._locales.UI or {}
local legacyLevelXP = { [5] = 20, [15] = 40, [30] = 75 }
for _, entry in ipairs(XPM:GetTitleCatalog()) do
    local level = entry.level
    if level >= 5 then
        local key = "stats_title_" .. level
        local titleDe = locales.deDE and locales.deDE[key] or entry.key
        local titleEn = locales.enUS and locales.enUS[key] or entry.key
        groups[#groups + 1] = {
            id = "GLOBAL_LEVEL_" .. level,
            gameId = "LEVEL_TITEL", category = "ALLGEMEIN",
            title_de = "Level " .. level, title_en = "Level " .. level,
            desc_de = "Erreiche Level " .. level .. " (" .. titleDe .. ").",
            desc_en = "Reach level " .. level .. " (" .. titleEn .. ").",
            icon = "Interface\\Icons\\Ability_Warrior_Revenge",
            condition = function(_, db)
                local profile = db.profile
                return profile and profile.level or 0
            end,
            tiers = {{
                id = "GLOBAL_LEVEL_" .. level .. "_GOLD", tierName = "Gold",
                target = level, xp = legacyLevelXP[level] or 30,
                desc_de = "Erreiche Level " .. level .. " (" .. titleDe .. ").",
                desc_en = "Reach level " .. level .. " (" .. titleEn .. ").",
            }},
        }
    end
end

-- Vielseitiger Spieler
groups[#groups + 1] = {
    id       = "GLOBAL_VARIETY",
    gameId   = "ALLGEMEIN",
    category = nil,
    title_de = "Alleskönner",
    title_en = "Jack of All Trades",
    desc_de  = "Spiele viele verschiedene Spiele.",
    desc_en  = "Play many different games.",
    icon     = "Interface\\Icons\\INV_Misc_Spyglass_03",
    condition = function(data, db)
        if not db.leaderboard then return 0 end
        local count = 0
        for _ in pairs(db.leaderboard) do count = count + 1 end
        return count
    end,
    tiers = {
        { id="GLOBAL_VARIETY_BRONZE", tierName="Bronze", target=5,  xp=15, desc_de="Spiele 5 verschiedene Spiele.",  desc_en="Play 5 different games."  },
        { id="GLOBAL_VARIETY_SILBER", tierName="Silber", target=10, xp=30, desc_de="Spiele 10 verschiedene Spiele.", desc_en="Play 10 different games." },
        { id="GLOBAL_VARIETY_GOLD",   tierName="Gold",   target=22, xp=75, desc_de="Spiele 22 verschiedene Spiele.", desc_en="Play 22 different games."  },
    },
}

-- Fast alle Spiele: Anders als „Alleskönner“ zählen nur Spiele, die es noch gibt.
groups[#groups + 1] = {
    id = "GLOBAL_ALLGAMES", gameId = "ALLGEMEIN",
    title_de = "Stammgast in Arcadia", title_en = "Arcadia Regular",
    desc_de = "Spiele fast alle Spiele von Arcadia Nexus.",
    desc_en = "Play almost every game in Arcadia Nexus.",
    icon = "Interface\\Icons\\INV_Misc_GroupLooking",
    condition = function(_, db)
        local count = 0
        ArcadiaNexus.GameRegistry.Iterate(ArcadiaNexus.GameRegistry.FILTER_HUB_MANAGE, function(info)
            local board = db.leaderboard and db.leaderboard[info.id]
            if board and next(board) then count = count + 1 end
        end)
        return count
    end,
    tiers = {
        { id="GLOBAL_ALLGAMES_BRONZE", tierName="Bronze", target=30, xp=20, desc_de="Spiele 30 verschiedene Spiele.", desc_en="Play 30 different games." },
        { id="GLOBAL_ALLGAMES_SILBER", tierName="Silber", target=36, xp=40, desc_de="Spiele 36 verschiedene Spiele.", desc_en="Play 36 different games." },
        { id="GLOBAL_ALLGAMES_GOLD", tierName="Gold", target=42, xp=70, desc_de="Spiele 42 verschiedene Spiele!", desc_en="Play 42 different games!" },
    },
}

groups[#groups + 1] = {
    id = "GLOBAL_NIGHT", gameId = "ALLGEMEIN", hidden = true,
    title_de = "Nachtschicht im Nexus", title_en = "Night Shift at the Nexus",
    desc_de = "Beende ein Spiel zwischen 2 und 5 Uhr nachts.",
    desc_en = "Finish a game between 2 and 5 a.m.",
    icon = "Interface\\Icons\\Spell_Holy_BorrowedTime",
    condition = function(data)
        if not data.gameId then return 0 end  -- nur bei einem Spielergebnis, nicht beim Einloggen
        local hour = tonumber(date("%H"))     -- Uhr des eigenen Rechners
        return hour and hour >= 2 and hour < 5 and 1 or 0
    end,
    tiers = {
        { id="GLOBAL_NIGHT_GOLD", tierName="Gold", target=1, xp=25, desc_de="Beende ein Spiel zwischen 2 und 5 Uhr nachts.", desc_en="Finish a game between 2 and 5 a.m." },
    },
}

ArcadiaNexus.RegisterAchievements(groups)

--[[
    ArcadiaNexus – Games/Backgammon/Backgammon_Achievements.lua
    Vier Erfolgsgruppen (docs/GDD/Backgammon/01_GDD.md §7).
    Siege kommen aus der Bestenliste, darum zählen frühere Siege schon beim Laden mit. Gammons zählt nur der Fortschritt
    der Gruppe; die Bestenliste kennt nur den höchsten Siegwert, ein früherer Gammon zählt daher einmal.
]]
local ArcadiaNexus = _G.ArcadiaNexus

local GAME = "BACKGAMMON"
local AI_LEVELS = { "easy", "normal", "hard" }

local function Entry(db, difficulty)
    local board = db.leaderboard and db.leaderboard[GAME]
    return board and board[difficulty]
end

local function Wins(db, difficulty)
    local entry = Entry(db, difficulty)
    return entry and entry.wins or 0
end

local function HadGammon(db)
    for difficulty in pairs(db.leaderboard and db.leaderboard[GAME] or {}) do
        local stats = Entry(db, difficulty).customStats
        if stats and (tonumber(stats.pointsWon) or 0) >= 2 then return true end
    end
    return false
end

ArcadiaNexus.RegisterAchievements({
    {
        id = "BGM_WINS", gameId = GAME, category = "STRATEGIE",
        title_de = "Herr der Zungen", title_en = "Point Taken",
        desc_de = "Gewinne Backgammon-Partien gegen die KI.", desc_en = "Win games of Backgammon against the AI.",
        icon = "Interface\\Icons\\INV_Misc_Dice_01",
        condition = function(_, db)
            local total = 0
            for _, difficulty in ipairs(AI_LEVELS) do total = total + Wins(db, difficulty) end
            return total
        end,
        tiers = {
            { id = "BGM_WINS_BRONZE", tierName = "Bronze", target = 3,  xp = 15,
              desc_de = "3 Siege gegen die KI.",  desc_en = "Win 3 games against the AI." },
            { id = "BGM_WINS_SILBER", tierName = "Silber", target = 15, xp = 35,
              desc_de = "15 Siege gegen die KI.", desc_en = "Win 15 games against the AI." },
            { id = "BGM_WINS_GOLD",   tierName = "Gold",   target = 40, xp = 60,
              desc_de = "40 Siege gegen die KI.", desc_en = "Win 40 games against the AI." },
        },
    },
    {
        id = "BGM_MASTER", gameId = GAME, category = "STRATEGIE",
        title_de = "Meisterlich", title_en = "Masterful",
        desc_de = "Besiege die KI auf der Stufe Meister.", desc_en = "Beat the AI on Master difficulty.",
        icon = "Interface\\Icons\\INV_Misc_Dice_02",
        condition = function(_, db) return Wins(db, "hard") end,
        tiers = {
            { id = "BGM_MASTER_BRONZE", tierName = "Bronze", target = 1,  xp = 20,
              desc_de = "Besiege den Meister einmal.", desc_en = "Beat the Master once." },
            { id = "BGM_MASTER_SILBER", tierName = "Silber", target = 10, xp = 45,
              desc_de = "Besiege den Meister 10-mal.", desc_en = "Beat the Master 10 times." },
            { id = "BGM_MASTER_GOLD",   tierName = "Gold",   target = 25, xp = 75,
              desc_de = "Besiege den Meister 25-mal.", desc_en = "Beat the Master 25 times." },
        },
    },
    {
        id = "BGM_GAMMON", gameId = GAME, category = "STRATEGIE",
        title_de = "Kein Stein im Trockenen", title_en = "Left High and Dry",
        desc_de = "Gewinne, bevor dein Gegner einen einzigen Stein abgetragen hat.",
        desc_en = "Win before your opponent bears off a single checker.",
        icon = "Interface\\Icons\\INV_Misc_Coin_02",
        condition = function(data, db)
            local progress = db.achievements and db.achievements.progress and db.achievements.progress.BGM_GAMMON
            local current = progress and progress.current or 0
            if data.gameId == GAME and data.result == "WIN" and data.stats and (tonumber(data.stats.pointsWon) or 0) >= 2 then
                return current + 1
            end
            return HadGammon(db) and math.max(1, current) or current
        end,
        tiers = {
            { id = "BGM_GAMMON_BRONZE", tierName = "Bronze", target = 1,  xp = 20,
              desc_de = "Ein Sieg mit Gammon oder Backgammon.", desc_en = "Win 1 gammon or backgammon." },
            { id = "BGM_GAMMON_SILBER", tierName = "Silber", target = 5,  xp = 40,
              desc_de = "5 Siege mit Gammon oder Backgammon.",  desc_en = "Win 5 gammons or backgammons." },
            { id = "BGM_GAMMON_GOLD",   tierName = "Gold",   target = 15, xp = 65,
              desc_de = "15 Siege mit Gammon oder Backgammon.", desc_en = "Win 15 gammons or backgammons." },
        },
    },
    {
        id = "BGM_MP", gameId = GAME, category = "STRATEGIE",
        title_de = "Handschlag unter Händlern", title_en = "Merchants' Handshake",
        desc_de = "Gewinne Backgammon-Partien im Mehrspieler.", desc_en = "Win multiplayer games of Backgammon.",
        icon = "Interface\\Icons\\Achievement_PVP_O_H",
        condition = function(_, db) return Wins(db, "multiplayer") end,
        tiers = {
            { id = "BGM_MP_BRONZE", tierName = "Bronze", target = 1,  xp = 20,
              desc_de = "Ein Mehrspieler-Sieg.",  desc_en = "Win 1 multiplayer game." },
            { id = "BGM_MP_SILBER", tierName = "Silber", target = 5,  xp = 40,
              desc_de = "5 Mehrspieler-Siege.",   desc_en = "Win 5 multiplayer games." },
            { id = "BGM_MP_GOLD",   tierName = "Gold",   target = 15, xp = 60,
              desc_de = "15 Mehrspieler-Siege.",  desc_en = "Win 15 multiplayer games." },
        },
    },
})

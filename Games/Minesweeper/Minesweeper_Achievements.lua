local ArcadiaNexus = _G.ArcadiaNexus
local function getTotalWins(db, gameId)
    if not db.leaderboard or not db.leaderboard[gameId] then return 0 end
    local total = 0
    for _, entry in pairs(db.leaderboard[gameId]) do
        total = total + (entry.wins or 0)
    end
    return total
end

ArcadiaNexus.RegisterAchievements({

    {
        id="MS_WINS", gameId="MINESWEEPER", category="DENKSPIELE",
        title_de="Minensuchboot", title_en="Minesweeper",
        desc_de="Räume Minenfelder.", desc_en="Clear minefields.",
        icon=133009, -- INV_Gizmo_FelIronBomb
        condition = function(data, db)
            if data.gameId ~= "MINESWEEPER" then return 0 end
            return getTotalWins(db, "MINESWEEPER")
        end,
        tiers = {
            { id="MS_WINS_BRONZE", tierName="Bronze", target=5,  xp=15, desc_de="Räume 5 Felder.",  desc_en="Clear 5 fields."  },
            { id="MS_WINS_SILBER", tierName="Silber", target=20, xp=30, desc_de="Räume 20 Felder.", desc_en="Clear 20 fields." },
            { id="MS_WINS_GOLD",   tierName="Gold",   target=50, xp=55, desc_de="Räume 50 Felder.", desc_en="Clear 50 fields." },
        },
    },

    {
        id="MS_HARD", gameId="MINESWEEPER", category="DENKSPIELE",
        title_de="Bombensicher", title_en="Bomb Proof",
        desc_de="Räume das schwere Minenfeld.", desc_en="Clear the hard minefield.",
        icon="Interface\\Icons\\INV_Misc_Bomb_05",
        condition = function(data, db)
            if data.gameId ~= "MINESWEEPER" or data.result ~= "WIN" then return 0 end
            local entry = db.leaderboard and db.leaderboard["MINESWEEPER"]
            local h = entry and (entry["hard"] or entry["HARD"]) or {}
            return h.wins or 0
        end,
        tiers = {
            { id="MS_HARD_BRONZE", tierName="Bronze", target=1,  xp=25, desc_de="Einmal auf Schwer.",   desc_en="Clear hard once."    },
            { id="MS_HARD_SILBER", tierName="Silber", target=5,  xp=45, desc_de="Fünfmal auf Schwer.",  desc_en="Clear hard 5 times." },
            { id="MS_HARD_GOLD",   tierName="Gold",   target=20, xp=70, desc_de="Zwanzigmal auf Schwer!", desc_en="Clear hard 20 times!" },
        },
    },

    {
        id = "MS_SPEED", gameId = "MINESWEEPER", category = "DENKSPIELE",
        title_de = "Schnelle Räumung", title_en = "Swift Clearance",
        desc_de = "Räume ein Feld unter der Zeitgrenze.",
        desc_en = "Clear a field within the time limit.",
        icon = "Interface\\Icons\\Ability_Rogue_Sprint",
        condition = function(data, db)
            if data.gameId ~= "MINESWEEPER" and not data._retroactive then return 0 end
            local board = db.leaderboard and db.leaderboard.MINESWEEPER or {}
            for rank, limit in ipairs({ { "hard", 240000 }, { "normal", 120000 }, { "easy", 60000 } }) do
                local record = ((board[limit[1]] or {}).bestTimes or {})[1]
                if record and record.value < limit[2] then return 4 - rank end
            end
            return 0
        end,
        tiers = {
            { id = "MS_SPEED_BRONZE", tierName = "Bronze", target = 1, xp = 20,
              desc_de = "Einfach in unter 60 Sekunden.", desc_en = "Easy in under 60 seconds." },
            { id = "MS_SPEED_SILBER", tierName = "Silber", target = 2, xp = 40,
              desc_de = "Normal in unter 120 Sekunden.", desc_en = "Normal in under 120 seconds." },
            { id = "MS_SPEED_GOLD", tierName = "Gold", target = 3, xp = 70,
              desc_de = "Schwer in unter 240 Sekunden!", desc_en = "Hard in under 240 seconds!" },
        },
    },

    {
        id = "MS_BOOM", gameId = "MINESWEEPER", category = "DENKSPIELE",
        hidden = true,
        title_de = "Das ging schnell", title_en = "That Was Quick",
        desc_de = "Triff in den ersten fünf Sekunden eine Mine.",
        desc_en = "Hit a mine within the first five seconds.",
        icon = "Interface\\Icons\\Spell_Fire_SelfDestruct",
        condition = function(data)
            if data.gameId ~= "MINESWEEPER" or data.result ~= "LOSS" or (data.elapsedMs or 5000) >= 5000 then return 0 end
            return 1
        end,
        tiers = {
            { id = "MS_BOOM_GOLD", tierName = "Gold", target = 1, xp = 25,
              desc_de = "Triff in den ersten fünf Sekunden eine Mine.", desc_en = "Hit a mine within the first five seconds." },
        },
    },
})

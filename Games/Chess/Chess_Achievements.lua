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
        id="CHE_WINS", gameId="CHESS", category="DENKSPIELE",
        title_de="Schachmeister", title_en="Chess Master",
        desc_de="Gewinne Partien in Azeroth Gambit.", desc_en="Win games of Azeroth Gambit.",
        icon=134471, -- INV_Misc_SymbolOfKings_01
        condition = function(data, db)
            if data.gameId ~= "CHESS" then return 0 end
            return getTotalWins(db, "CHESS")
        end,
        tiers = {
            { id="CHE_WINS_BRONZE", tierName="Bronze", target=5,  xp=20, desc_de="Gewinne 5x.",  desc_en="Win 5 matches."  },
            { id="CHE_WINS_SILBER", tierName="Silber", target=20, xp=40, desc_de="Gewinne 20x.", desc_en="Win 20 matches." },
            { id="CHE_WINS_GOLD",   tierName="Gold",   target=50, xp=70, desc_de="Gewinne 50x.", desc_en="Win 50 matches." },
        },
    },

    {
        id="CHE_QUICK", gameId="CHESS", category="DENKSPIELE",
        title_de="Blitzschach", title_en="Lightning Chess",
        desc_de="Setze deinen Gegner in wenigen eigenen Zügen matt.", desc_en="Checkmate your opponent in few moves of your own.",
        icon="Interface\\Icons\\Ability_Rogue_Sprint",
        condition = function(data, db)
            if data.gameId ~= "CHESS" or data.result ~= "WIN" then return 0 end
            if data.resigned then return 0 end  -- Aufgabe des Gegners im Mehrspieler: Nur ein echtes Matt zählt.
            local moves = data.stats and data.stats.moveCount or 999
            if moves <= 8  then return 3 end
            if moves <= 12 then return 2 end
            if moves <= 20 then return 1 end
            return 0
        end,
        tiers = {
            { id="CHE_QUICK_BRONZE", tierName="Bronze", target=1, xp=25, desc_de="Sieg in max. 20 Zügen.", desc_en="Win in at most 20 moves." },
            { id="CHE_QUICK_SILBER", tierName="Silber", target=2, xp=45, desc_de="Sieg in max. 12 Zügen.", desc_en="Win in at most 12 moves." },
            { id="CHE_QUICK_GOLD",   tierName="Gold",   target=3, xp=70, desc_de="Sieg in max. 8 Zügen!",  desc_en="Win in at most 8 moves!"  },
        },
    },

    {
        id = "CHE_HARD", gameId = "CHESS", category = "DENKSPIELE",
        title_de = "Großmeister", title_en = "Grandmaster",
        desc_de = "Gewinne gegen die schwere KI.",
        desc_en = "Beat the hard AI.",
        icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
        condition = function(data, db)
            if data.gameId ~= "CHESS" and not data._retroactive then return 0 end
            local board = db.leaderboard and db.leaderboard.CHESS or {}
            return (board.hard or {}).wins or 0
        end,
        tiers = {
            { id = "CHE_HARD_BRONZE", tierName = "Bronze", target = 1, xp = 20,
              desc_de = "1 Sieg gegen die schwere KI.", desc_en = "1 win against the hard AI." },
            { id = "CHE_HARD_SILBER", tierName = "Silber", target = 5, xp = 40,
              desc_de = "5 Siege gegen die schwere KI.", desc_en = "5 wins against the hard AI." },
            { id = "CHE_HARD_GOLD", tierName = "Gold", target = 20, xp = 70,
              desc_de = "20 Siege gegen die schwere KI!", desc_en = "20 wins against the hard AI!" },
        },
    },

    {
        id = "CHE_MP", gameId = "CHESS", category = "DENKSPIELE",
        title_de = "Königsduell", title_en = "Duel of Kings",
        desc_de = "Gewinne Mehrspieler-Partien.",
        desc_en = "Win multiplayer games.",
        icon = "Interface\\Icons\\Achievement_PVP_O_H",
        condition = function(data, db)
            if data.gameId ~= "CHESS" or data.result ~= "WIN" or (data.stats and data.stats.vsHuman or 0) < 1 then return 0 end
            local prog = db.achievements and db.achievements.progress and db.achievements.progress.CHE_MP
            return (prog and prog.current or 0) + 1
        end,
        tiers = {
            { id = "CHE_MP_BRONZE", tierName = "Bronze", target = 1, xp = 20,
              desc_de = "1 Mehrspieler-Sieg.", desc_en = "Win 1 multiplayer game." },
            { id = "CHE_MP_SILBER", tierName = "Silber", target = 5, xp = 40,
              desc_de = "5 Mehrspieler-Siege.", desc_en = "Win 5 multiplayer games." },
            { id = "CHE_MP_GOLD", tierName = "Gold", target = 15, xp = 70,
              desc_de = "15 Mehrspieler-Siege!", desc_en = "Win 15 multiplayer games!" },
        },
    },

    {
        id = "CHE_STALEMATE", gameId = "CHESS", category = "DENKSPIELE",
        hidden = true,
        title_de = "Nichts geht mehr", title_en = "Nowhere Left to Go",
        desc_de = "Beende eine Partie gegen die KI mit einem Patt.",
        desc_en = "End a game against the AI in stalemate.",
        icon = "Interface\\Icons\\Ability_Rogue_FeignDeath",
        condition = function(data)
            if data.gameId ~= "CHESS" or data.result ~= "DRAW" or data.drawReason ~= "stalemate" then return 0 end
            return 1
        end,
        tiers = {
            { id = "CHE_STALEMATE_GOLD", tierName = "Gold", target = 1, xp = 25,
              desc_de = "Beende eine Partie gegen die KI mit einem Patt.", desc_en = "End a game against the AI in stalemate." },
        },
    },
})

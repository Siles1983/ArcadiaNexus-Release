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
        id = "TC_WINS", gameId = "TAVERNCARDS", category = "KARTEN",
        title_de = "Kartenspieler", title_en = "Card Shark",
        desc_de = "Gewinne Spiele in Tavern Cards.", desc_en = "Win games in Tavern Cards.",
        icon = "Interface\\Icons\\INV_Misc_Gem_Pearl_05",
        condition = function(data, db)
            if data.gameId ~= "TAVERNCARDS" then return 0 end
            return getTotalWins(db, "TAVERNCARDS")
        end,
        tiers = {
            { id = "TC_WINS_BRONZE", tierName = "Bronze", target = 1,  xp = 15, desc_de = "1 Sieg.",  desc_en = "1 win."  },
            { id = "TC_WINS_SILBER", tierName = "Silber", target = 10, xp = 35, desc_de = "10 Siege.", desc_en = "10 wins." },
            { id = "TC_WINS_GOLD",   tierName = "Gold",   target = 50, xp = 70, desc_de = "50 Siege!", desc_en = "50 wins!" },
        },
    },
    {
        id = "TC_UNO", gameId = "TAVERNCARDS", category = "KARTEN",
        title_de = "Letzte Runde", title_en = "Last Call",
        desc_de = "Rufe rechtzeitig „Letzte Runde!“.", desc_en = "Call “Last Call!” in time.",
        icon = 134484, -- INV_Misc_Ticket_Tarot_BlueDragon_01
        condition = function(data, db)
            if data.gameId ~= "TAVERNCARDS" or not data.stats then return 0 end
            local session = data.stats.unosCalled or 0
            if session <= 0 then return 0 end
            local prog = db.achievements and db.achievements.progress and db.achievements.progress["TC_UNO"]
            return (prog and prog.current or 0) + session
        end,
        tiers = {
            { id = "TC_UNO_BRONZE", tierName = "Bronze", target = 10,  xp = 15, desc_de = "10 Rufe.",  desc_en = "10 calls." },
            { id = "TC_UNO_SILBER", tierName = "Silber", target = 50,  xp = 35, desc_de = "50 Rufe.",  desc_en = "50 calls." },
            { id = "TC_UNO_GOLD",   tierName = "Gold",   target = 200, xp = 65, desc_de = "200 Rufe!", desc_en = "200 calls!" },
        },
    },
    {
        id = "TC_WILD", gameId = "TAVERNCARDS", category = "KARTEN",
        title_de = "Wildcards", title_en = "Wildcards",
        desc_de = "Spiele +4-Wild-Karten.", desc_en = "Play Wild Draw Four cards.",
        icon = 237164, -- INV_Inscription_TarotChaos
        condition = function(data, db)
            if data.gameId ~= "TAVERNCARDS" or not data.stats then return 0 end
            local session = data.stats.wild4Played or 0
            if session <= 0 then return 0 end
            local prog = db.achievements and db.achievements.progress and db.achievements.progress["TC_WILD"]
            return (prog and prog.current or 0) + session
        end,
        tiers = {
            { id = "TC_WILD_BRONZE", tierName = "Bronze", target = 10,  xp = 15, desc_de = "Spiele 10 +4-Karten.",  desc_en = "Play 10 Wild +4 cards."  },
            { id = "TC_WILD_SILBER", tierName = "Silber", target = 50,  xp = 35, desc_de = "Spiele 50 +4-Karten.",  desc_en = "Play 50 Wild +4 cards."  },
            { id = "TC_WILD_GOLD",   tierName = "Gold",   target = 150, xp = 60, desc_de = "Spiele 150 +4-Karten!", desc_en = "Play 150 Wild +4 cards!" },
        },
    },

    {
        id = "TC_MP", gameId = "TAVERNCARDS", category = "KARTEN",
        title_de = "Stammtischheld", title_en = "Tavern Regular",
        desc_de = "Gewinne Mehrspieler-Partien.",
        desc_en = "Win multiplayer games.",
        icon = "Interface\\Icons\\INV_Misc_GroupLooking",
        condition = function(data, db)
            if data.gameId ~= "TAVERNCARDS" or data.result ~= "WIN" or (data.stats and data.stats.vsHuman or 0) < 1 then return 0 end
            local prog = db.achievements and db.achievements.progress and db.achievements.progress.TC_MP
            return (prog and prog.current or 0) + 1
        end,
        tiers = {
            { id = "TC_MP_BRONZE", tierName = "Bronze", target = 1, xp = 20,
              desc_de = "1 Mehrspieler-Sieg.", desc_en = "Win 1 multiplayer game." },
            { id = "TC_MP_SILBER", tierName = "Silber", target = 5, xp = 40,
              desc_de = "5 Mehrspieler-Siege.", desc_en = "Win 5 multiplayer games." },
            { id = "TC_MP_GOLD", tierName = "Gold", target = 15, xp = 70,
              desc_de = "15 Mehrspieler-Siege!", desc_en = "Win 15 multiplayer games!" },
        },
    },

    {
        id = "TC_SILENT", gameId = "TAVERNCARDS", category = "KARTEN",
        hidden = true,
        title_de = "Schweigen im Wirtshaus", title_en = "Silence in the Tavern",
        desc_de = "Vergiss in einer Partie dreimal „Letzte Runde!“.",
        desc_en = "Forget “Last Call!” three times in one game.",
        icon = "Interface\\Icons\\INV_Misc_Horn_01",
        condition = function(data)
            if data.gameId ~= "TAVERNCARDS" or (data.stats and data.stats.unosMissed or 0) < 3 then return 0 end
            return 1
        end,
        tiers = {
            { id = "TC_SILENT_GOLD", tierName = "Gold", target = 1, xp = 25,
              desc_de = "Vergiss in einer Partie dreimal „Letzte Runde!“.", desc_en = "Forget “Last Call!” three times in one game." },
        },
    },
})

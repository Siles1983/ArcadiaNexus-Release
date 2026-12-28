local ArcadiaNexus = _G.ArcadiaNexus

local function Increment(db,id)
    local prog=db.achievements and db.achievements.progress and db.achievements.progress[id]
    return (prog and prog.current or 0)+1
end

ArcadiaNexus.RegisterAchievements({

    { id="HOL_PROFIT", gameId="HIGHERORLOWER", category="KARTEN",
      title_de="Richtiger Riecher", title_en="Good Hunch",
      desc_de="Beende mit mehr Chips als gestartet.", desc_en="Finish with more chips than you started.",
      icon="Interface\\Icons\\INV_Misc_Coin_01",
      condition = function(data, db)
          if data.gameId ~= "HIGHERORLOWER" then return 0 end
          return data.result=="WIN" and Increment(db,"HOL_PROFIT") or 0
      end,
      tiers = {
          { id="HOL_PROFIT_BRONZE", tierName="Bronze", target=1,  xp=15, desc_de="1x gewonnen.",   desc_en="Win once."        },
          { id="HOL_PROFIT_SILBER", tierName="Silber", target=5,  xp=30, desc_de="5x gewonnen.",   desc_en="Win five times."  },
          { id="HOL_PROFIT_GOLD",   tierName="Gold",   target=15, xp=60, desc_de="15x gewonnen!",  desc_en="Win 15 times!"    },
      },
    },

    { id="HOL_STREAK5", gameId="HIGHERORLOWER", category="KARTEN",
      title_de="Glücksserie", title_en="Lucky Streak",
      desc_de="Erreiche Serie 5+.", desc_en="Reach a streak of 5 or more.",
      icon=132173, -- Ability_Hunter_FerociousInspiration
      condition = function(data, db)
          if data.gameId ~= "HIGHERORLOWER" then return 0 end
          if (data.stats and data.stats.maxStreak or 0) < 5 then return 0 end
          local prog = db.achievements and db.achievements.progress
                       and db.achievements.progress["HOL_STREAK5"]
          return (prog and prog.current or 0) + 1
      end,
      tiers = {
          { id="HOL_STREAK5_BRONZE", tierName="Bronze", target=1, xp=20, desc_de="Einmal Serie 5+.",    desc_en="Streak 5+ once."   },
          { id="HOL_STREAK5_SILBER", tierName="Silber", target=3, xp=40, desc_de="Dreimal Serie 5+.",   desc_en="Streak 5+ thrice." },
          { id="HOL_STREAK5_GOLD",   tierName="Gold",   target=7, xp=65, desc_de="Siebenmal Serie 5+!", desc_en="Streak 5+ 7 times!" },
      },
    },

    { id="HOL_STREAK10", gameId="HIGHERORLOWER", category="KARTEN",
      title_de="Hellseher", title_en="Clairvoyant",
      desc_de="Erreiche Serie 10+.", desc_en="Reach a streak of 10 or more.",
      icon="Interface\\Icons\\Spell_Holy_BorrowedTime",
      condition = function(data, db)
          if data.gameId ~= "HIGHERORLOWER" then return 0 end
          if (data.stats and data.stats.maxStreak or 0) < 10 then return 0 end
          return math.min(Increment(db,"HOL_STREAK10"),3)
      end,
      tiers = {
          { id="HOL_STREAK10_BRONZE", tierName="Bronze", target=1, xp=35, desc_de="Einmal Serie 10+.",   desc_en="Streak 10+ once."        },
          { id="HOL_STREAK10_SILBER", tierName="Silber", target=3, xp=65, desc_de="Dreimal Serie 10+.",  desc_en="Streak 10+ three times."  },

      },
    },

    { id="HOL_CASHOUT", gameId="HIGHERORLOWER", category="KARTEN",
      title_de="Sichere Bank", title_en="Safe Bet",
      desc_de="Lass dir Gewinne auszahlen.", desc_en="Cash out before your streak ends.",
      icon="Interface\\Icons\\INV_Misc_Coin_02",
      condition = function(data, db)
          if data.gameId ~= "HIGHERORLOWER" then return 0 end
          local cashouts = data.stats and data.stats.cashouts or 0
          if cashouts <= 0 then return 0 end
          local prog = db.achievements and db.achievements.progress
                       and db.achievements.progress["HOL_CASHOUT"]
          return (prog and prog.current or 0) + cashouts
      end,
      tiers = {
          { id="HOL_CASHOUT_BRONZE", tierName="Bronze", target=1,  xp=15, desc_de="1 Auszahlung.",   desc_en="Cash out once."      },
          { id="HOL_CASHOUT_SILBER", tierName="Silber", target=10, xp=30, desc_de="10 Auszahlungen.", desc_en="Cash out 10 times."  },
          { id="HOL_CASHOUT_GOLD",   tierName="Gold",   target=25, xp=55, desc_de="25 Auszahlungen!", desc_en="Cash out 25 times!"  },
      },
    },

    { id="HOL_HIGHROLLER", gameId="HIGHERORLOWER", category="KARTEN",
      title_de="Hoch hinaus", title_en="Aiming High",
      desc_de="Erreiche hohes Kapital.", desc_en="Reach a high capital.",
      icon="Interface\\Icons\\INV_Misc_Coin_04",
      condition = function(data, db)
          if data.gameId ~= "HIGHERORLOWER" then return 0 end
          local chips = data.stats and data.stats.finalChips or 0
          if chips >= 1000 then return 3 end
          if chips >= 500  then return 2 end
          if chips >= 300  then return 1 end
          return 0
      end,
      tiers = {
          { id="HOL_HIGHROLLER_BRONZE", tierName="Bronze", target=1, xp=20, desc_de="300 Chips.",  desc_en="Reach 300 Chips."  },
          { id="HOL_HIGHROLLER_SILBER", tierName="Silber", target=2, xp=50, desc_de="500 Chips.",  desc_en="Reach 500 Chips."  },
          { id="HOL_HIGHROLLER_GOLD",   tierName="Gold",   target=3, xp=90, desc_de="1000 Chips!", desc_en="Reach 1000 Chips!" },
      },
    },

    { id="HOL_VETERAN", gameId="HIGHERORLOWER", category="KARTEN",
      title_de="Kartenleser", title_en="Card Reader",
      desc_de="Spiele viele Runden.", desc_en="Play many rounds.",
      icon=134493, -- INV_Misc_Ticket_Tarot_Stack_01
      condition = function(data, db)
          if data.gameId ~= "HIGHERORLOWER" then return 0 end
          return Increment(db,"HOL_VETERAN")
      end,
      tiers = {
          { id="HOL_VETERAN_BRONZE", tierName="Bronze", target=10, xp=15, desc_de="10 Runden.",  desc_en="Play 10 rounds."  },
          { id="HOL_VETERAN_SILBER", tierName="Silber", target=25, xp=30, desc_de="25 Runden.",  desc_en="Play 25 rounds."  },
          { id="HOL_VETERAN_GOLD",   tierName="Gold",   target=50, xp=60, desc_de="50 Runden!",  desc_en="Play 50 rounds!"  },
      },
    },


})

-- Stillgelegte Achievements (Heldentaten): eingefrorene Metadaten, IDs unverändert.
-- Früher in Core/AchievementArchive.lua (Phase 2.8).
ArcadiaNexus.RegisterAchievements({
    { id="HOL_HARDMODE", gameId="HIGHERORLOWER", category="KARTEN", retired=true, gameLabel="Higher or Lower", retiredVersion=2,
      retiredReason_de="Die alte Schwierigkeitsvariante Schwer wurde entfernt.", retiredReason_en="The old Hard difficulty has been removed.",
      title_de="Joker-Jäger", title_en="Joker Hunter",
      desc_de="Gewinne auf Schwer.", desc_en="Win on Hard.",
      icon="Interface\\Icons\\INV_Misc_Dice_02",
      tiers = {
          { id="HOL_HARDMODE_BRONZE", tierName="Bronze", target=1,  xp=25, desc_de="Einmal auf Schwer.",   desc_en="Win once on Hard."       },
          { id="HOL_HARDMODE_SILBER", tierName="Silber", target=5,  xp=55, desc_de="Fünfmal auf Schwer.",  desc_en="Win five times on Hard."  },
          { id="HOL_HARDMODE_GOLD",   tierName="Gold",   target=10, xp=85, desc_de="Zehnmal auf Schwer!",  desc_en="Win ten times on Hard!"   },
      },
    },

    { id="HOL_HARDSTREAK", gameId="HIGHERORLOWER", category="KARTEN", retired=true, gameLabel="Higher or Lower", retiredVersion=2,
      retiredReason_de="Die alte Schwierigkeitsvariante Schwer wurde entfernt.", retiredReason_en="The old Hard difficulty has been removed.",
      title_de="Joker-Trotzer", title_en="Joker Defier",
      desc_de="Streak 7+ auf Schwer.", desc_en="Reach streak 7+ on Hard.",
      icon="Interface\\Icons\\INV_Misc_Dice_01",
      tiers = {
          { id="HOL_HARDSTREAK_BRONZE", tierName="Bronze", target=1, xp=40, desc_de="Einmal Streak 7+ auf Schwer.",   desc_en="Streak 7+ on Hard once."       },
          { id="HOL_HARDSTREAK_SILBER", tierName="Silber", target=3, xp=70, desc_de="Dreimal Streak 7+ auf Schwer.",  desc_en="Streak 7+ on Hard three times." },
          { id="HOL_HARDSTREAK_GOLD",   tierName="Gold",   target=5, xp=95, desc_de="Fünfmal Streak 7+ auf Schwer!",  desc_en="Streak 7+ on Hard five times!"  },
      },
    },

    { id="HOL_STREAK10_LEGACY_GOLD",retiredProgressSource="HOL_STREAK10",gameId="HIGHERORLOWER",category="KARTEN",retired=true,
      gameLabel="Higher or Lower",retiredVersion=2,
      retiredReason_de="Die alte Schwierigkeitsvariante Schwer wurde entfernt.",
      retiredReason_en="The old Hard difficulty has been removed.",
      title_de="Unfehlbar",title_en="Infallible",
      desc_de="Erreiche Streak 10+.",desc_en="Reach a streak of 10 or more.",
      icon="Interface\\Icons\\Spell_Holy_BorrowedTime",
      tiers={{id="HOL_STREAK10_GOLD",tierName="Gold",target=4,xp=90,
        desc_de="Davon mindestens eine Streak auf Schwer!",desc_en="Complete at least one of them on Hard!"}},
    },

})

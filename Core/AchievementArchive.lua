-- Frozen metadata must outlive removed game modules. Original IDs are unchanged.
local ArcadiaNexus = _G.ArcadiaNexus
local A=_G.ArcadiaNexus
local reason_de="Match-3 wurde entfernt."
local reason_en="Match-3 has been removed."
A.RegisterAchievements({
    {
        id="M3_WINS",gameId="MATCH3",category="DENKSPIELE",retired=true,
        gameLabel="Match-3",retiredVersion=1,retiredReason_de=reason_de,retiredReason_en=reason_en,
        title_de="Drei-Kombinierer",title_en="Triple Matcher",
        desc_de="Gewinne Match-3-Partien.",desc_en="Win Match-3 games.",
        icon="Interface\\Icons\\INV_Misc_Gem_Amethyst_01",
        tiers={
            {id="M3_WINS_BRONZE",tierName="Bronze",target=5,xp=15,desc_de="Gewinne 5x.",desc_en="Win 5 games."},
            {id="M3_WINS_SILBER",tierName="Silber",target=20,xp=30,desc_de="Gewinne 20x.",desc_en="Win 20 games."},
            {id="M3_WINS_GOLD",tierName="Gold",target=60,xp=55,desc_de="Gewinne 60x.",desc_en="Win 60 games."},
        },
    },
    {
        id="M3_COMBO",gameId="MATCH3",category="DENKSPIELE",retired=true,
        gameLabel="Match-3",retiredVersion=1,retiredReason_de=reason_de,retiredReason_en=reason_en,
        title_de="Kaskadenmeister",title_en="Cascade Master",
        desc_de="Erziele hohe Combos in Match-3.",desc_en="Achieve high combos in Match-3.",
        icon="Interface\\Icons\\Spell_Fire_Fireball",
        tiers={
            {id="M3_COMBO_BRONZE",tierName="Bronze",target=3,xp=20,desc_de="Combo x3.",desc_en="Combo x3."},
            {id="M3_COMBO_SILBER",tierName="Silber",target=5,xp=40,desc_de="Combo x5.",desc_en="Combo x5."},
            {id="M3_COMBO_GOLD",tierName="Gold",target=8,xp=65,desc_de="Combo x8!",desc_en="Combo x8!"},
        },
    },
})

A.RegisterAchievements({

    {
        id="WRD_WINS", gameId="AZEROTHWORDS", category="WORT", retired=true, gameLabel="Azeroth Words", retiredVersion=4,
        retiredReason_de="Azeroth Words wurde entfernt.", retiredReason_en="Azeroth Words has been removed.",
        title_de="Worte des Lichts", title_en="Words of Light",
        desc_de="Errate Wörter in Azeroth Words.", desc_en="Guess words in Azeroth Words.",
        icon="Interface\\Icons\\INV_Letter_17",
        tiers = {
            { id="WRD_WINS_BRONZE", tierName="Bronze", target=5,  xp=15, desc_de="Errate 5 Wörter.",  desc_en="Guess 5 words."  },
            { id="WRD_WINS_SILBER", tierName="Silber", target=25, xp=35, desc_de="Errate 25 Wörter.", desc_en="Guess 25 words." },
            { id="WRD_WINS_GOLD",   tierName="Gold",   target=75, xp=60, desc_de="Errate 75 Wörter!", desc_en="Guess 75 words!" },
        },
    },

    {
        id="WRD_FIRSTTRY", gameId="AZEROTHWORDS", category="WORT", retired=true, gameLabel="Azeroth Words", retiredVersion=4,
        retiredReason_de="Azeroth Words wurde entfernt.", retiredReason_en="Azeroth Words has been removed.",
        title_de="Arkane Intuition", title_en="Arcane Intuition",
        desc_de="Errate das Wort im ersten Versuch.", desc_en="Guess the word on the first try.",
        icon=135732, -- Spell_Arcane_ArcanePotency
        tiers = {
            { id="WRD_FIRSTTRY_BRONZE", tierName="Bronze", target=1, xp=30, desc_de="Einmal im ersten Versuch.",  desc_en="First try once."  },
            { id="WRD_FIRSTTRY_SILBER", tierName="Silber", target=3, xp=55, desc_de="Dreimal im ersten Versuch.", desc_en="First try 3 times." },
            { id="WRD_FIRSTTRY_GOLD",   tierName="Gold",   target=7, xp=85, desc_de="Siebenmal im ersten Versuch!", desc_en="First try 7 times!" },
        },
    },

    {
        id="WRD_HARD", gameId="AZEROTHWORDS", category="WORT", retired=true, gameLabel="Azeroth Words", retiredVersion=4,
        retiredReason_de="Azeroth Words wurde entfernt.", retiredReason_en="Azeroth Words has been removed.",
        title_de="Meister der Runen", title_en="Rune Master",
        desc_de="Gewinne auf Schwer.", desc_en="Win on Hard difficulty.",
        icon=136206, -- Spell_Shadow_ShadowWordDominate
        tiers = {
            { id="WRD_HARD_BRONZE", tierName="Bronze", target=1,  xp=25, desc_de="Gewinne 1x auf Schwer.",   desc_en="Win 1 on Hard."   },
            { id="WRD_HARD_SILBER", tierName="Silber", target=10, xp=50, desc_de="Gewinne 10x auf Schwer.",  desc_en="Win 10 on Hard."  },
            { id="WRD_HARD_GOLD",   tierName="Gold",   target=25, xp=80, desc_de="Gewinne 25x auf Schwer!",  desc_en="Win 25 on Hard!"  },
        },
    },
})

-- Whack-a-Mole wurde in 1.3.0 durch Mrgl-Bash ersetzt (PLAN_MRGLBASH Schritt 7). Erspielte Stufen bleiben Heldentaten.
local wam_de = "Whack-a-Mole wurde durch Mrgl-Bash ersetzt."
local wam_en = "Whack-a-Mole has been replaced by Mrgl-Bash."
A.RegisterAchievements({
    {
        id="WAM_HITS", gameId="WHACKAMOLE", category="GESCHICK", retired=true, gameLabel="Whack-a-Mole", retiredVersion=7,
        retiredReason_de=wam_de, retiredReason_en=wam_en,
        title_de="Maulwurfjäger", title_en="Mole Hunter",
        desc_de="Treffe Maulwürfe in Whack-a-Mole.", desc_en="Hit moles in Whack-a-Mole.",
        icon="Interface\\Icons\\Ability_Warrior_ShieldBash",
        tiers = {
            { id="WAM_HITS_BRONZE", tierName="Bronze", target=20,  xp=15, desc_de="Treffe 20 Maulwürfe.",  desc_en="Hit 20 moles."  },
            { id="WAM_HITS_SILBER", tierName="Silber", target=60,  xp=30, desc_de="Treffe 60 Maulwürfe.",  desc_en="Hit 60 moles."  },
            { id="WAM_HITS_GOLD",   tierName="Gold",   target=150, xp=55, desc_de="Treffe 150 Maulwürfe!", desc_en="Hit 150 moles!" },
        },
    },
    {
        id="WAM_SCORE", gameId="WHACKAMOLE", category="GESCHICK", retired=true, gameLabel="Whack-a-Mole", retiredVersion=7,
        retiredReason_de=wam_de, retiredReason_en=wam_en,
        title_de="Hammerhand", title_en="Hammer Hand",
        desc_de="Erziele hohe Punktzahlen in Whack-a-Mole.", desc_en="Score high in Whack-a-Mole.",
        icon="Interface\\Icons\\INV_Hammer_14",
        tiers = {
            { id="WAM_SCORE_BRONZE", tierName="Bronze", target=1, xp=15, desc_de="Erziele 80 Punkte.",  desc_en="Score 80 points."  },
            { id="WAM_SCORE_SILBER", tierName="Silber", target=2, xp=35, desc_de="Erziele 200 Punkte.", desc_en="Score 200 points." },
            { id="WAM_SCORE_GOLD",   tierName="Gold",   target=3, xp=60, desc_de="Erziele 500 Punkte!", desc_en="Score 500 points!" },
        },
    },
})

-- Codebreaker wurde in 1.3.0 durch Titan's Seal ersetzt (docs/GDD/TitansSeal/06 Schritt 10, E-TS23).
-- Erspielte Stufen bleiben Heldentaten; IDs, Zeitstempel und XP bleiben.
local cb_de = "Codebreaker wurde durch Titan's Seal ersetzt."
local cb_en = "Codebreaker has been replaced by Titan's Seal."
A.RegisterAchievements({
    {
        id="CB_WINS", gameId="CODEBREAKER", category="DENKSPIELE", retired=true, gameLabel="Codebreaker", retiredVersion=8,
        retiredReason_de=cb_de, retiredReason_en=cb_en,
        title_de="Codeknacker", title_en="Code Breaker",
        desc_de="Knacke Codes in Codebreaker.", desc_en="Crack codes in Codebreaker.",
        icon="Interface\\Icons\\INV_Misc_Gem_Pearl_01",
        tiers = {
            { id="CB_WINS_BRONZE", tierName="Bronze", target=5,  xp=15, desc_de="Knacke 5 Codes.",  desc_en="Crack 5 codes."  },
            { id="CB_WINS_SILBER", tierName="Silber", target=20, xp=30, desc_de="Knacke 20 Codes.", desc_en="Crack 20 codes." },
            { id="CB_WINS_GOLD",   tierName="Gold",   target=50, xp=55, desc_de="Knacke 50 Codes.", desc_en="Crack 50 codes." },
        },
    },
    {
        id="CB_QUICK", gameId="CODEBREAKER", category="DENKSPIELE", retired=true, gameLabel="Codebreaker", retiredVersion=8,
        retiredReason_de=cb_de, retiredReason_en=cb_en,
        title_de="Meisterstratege", title_en="Master Strategist",
        desc_de="Knacke den Code in wenigen Versuchen.", desc_en="Crack the code in few attempts.",
        icon="Interface\\Icons\\Ability_Warrior_WarCry",
        tiers = {
            { id="CB_QUICK_BRONZE", tierName="Bronze", target=1, xp=25, desc_de="Sieg in max. 5 Versuchen.", desc_en="Crack in at most 5 attempts." },
            { id="CB_QUICK_SILBER", tierName="Silber", target=2, xp=45, desc_de="Sieg in max. 4 Versuchen.", desc_en="Crack in at most 4 attempts." },
            { id="CB_QUICK_GOLD",   tierName="Gold",   target=3, xp=70, desc_de="Sieg in max. 3 Versuchen!", desc_en="Crack in at most 3 attempts!" },
        },
    },
})

-- Barrel Brawl wurde in 1.3.0 durch Kegfall ersetzt (docs/GDD/Kegfall/01_GDD.md §19 Schritt 6).
-- Erspielte Stufen bleiben Heldentaten; IDs, Zeitstempel und XP bleiben.
local brb_de = "Barrel Brawl wurde durch Kegfall ersetzt."
local brb_en = "Barrel Brawl has been replaced by Kegfall."
A.RegisterAchievements({
    {
        id="BRB_WINS", gameId="BARREL_BRAWL", category="ARCADE", retired=true, gameLabel="Barrel Brawl", retiredVersion=9,
        retiredReason_de=brb_de, retiredReason_en=brb_en,
        title_de="Gnomenheld", title_en="Gnomish Hero",
        desc_de="Beende erfolgreiche Läufe mit mindestens einer Rettung.", desc_en="Finish successful runs with at least one rescue.",
        icon="Interface\\Icons\\Achievement_Character_Gnome_Male",
        tiers = {
            { id="BRB_WINS_BRONZE", tierName="Bronze", target=3,  xp=15, desc_de="3 erfolgreiche Durchläufe.",  desc_en="3 successful runs."  },
            { id="BRB_WINS_SILBER", tierName="Silber", target=10, xp=30, desc_de="10 erfolgreiche Durchläufe.", desc_en="10 successful runs." },
            { id="BRB_WINS_GOLD",   tierName="Gold",   target=30, xp=55, desc_de="30 erfolgreiche Durchläufe.", desc_en="30 successful runs." },
        },
    },
    {
        id="BRB_LEVEL", gameId="BARREL_BRAWL", category="ARCADE", retired=true, gameLabel="Barrel Brawl", retiredVersion=9,
        retiredReason_de=brb_de, retiredReason_en=brb_en,
        title_de="Turmstürmer", title_en="Tower Climber",
        desc_de="Erreiche hohe Level in einem Durchlauf.", desc_en="Reach high levels in a single run.",
        icon="Interface\\Icons\\INV_Ammo_FireTar",
        tiers = {
            { id="BRB_LEVEL_BRONZE", tierName="Bronze", target=3,  xp=20, desc_de="Erreiche Level 3.",  desc_en="Reach level 3."  },
            { id="BRB_LEVEL_SILBER", tierName="Silber", target=6,  xp=40, desc_de="Erreiche Level 6.",  desc_en="Reach level 6."  },
            { id="BRB_LEVEL_GOLD",   tierName="Gold",   target=10, xp=70, desc_de="Erreiche Level 10!", desc_en="Reach level 10!" },
        },
    },
    {
        id="BRB_JUMPED", gameId="BARREL_BRAWL", category="ARCADE", retired=true, gameLabel="Barrel Brawl", retiredVersion=9,
        retiredReason_de=brb_de, retiredReason_en=brb_en,
        title_de="Fass-Hüpfer", title_en="Barrel Hopper",
        desc_de="Überspringe viele Fässer in einem Durchlauf.", desc_en="Jump over many barrels in a single run.",
        icon="Interface\\Icons\\Ability_Rogue_Sprint",
        tiers = {
            { id="BRB_JUMPED_BRONZE", tierName="Bronze", target=5,  xp=15, desc_de="5 Fässer in einem Durchlauf.",  desc_en="5 barrels in one run."  },
            { id="BRB_JUMPED_SILBER", tierName="Silber", target=15, xp=35, desc_de="15 Fässer in einem Durchlauf.", desc_en="15 barrels in one run." },
            { id="BRB_JUMPED_GOLD",   tierName="Gold",   target=30, xp=60, desc_de="30 Fässer in einem Durchlauf!", desc_en="30 barrels in one run!" },
        },
    },
    {
        id="BRB_SCORE", gameId="BARREL_BRAWL", category="ARCADE", retired=true, gameLabel="Barrel Brawl", retiredVersion=9,
        retiredReason_de=brb_de, retiredReason_en=brb_en,
        title_de="Bonusjäger", title_en="Bonus Hunter",
        desc_de="Erziele hohe Scores in einem Durchlauf.", desc_en="Achieve high scores in a single run.",
        icon="Interface\\Icons\\INV_Misc_Coin_02",
        tiers = {
            { id="BRB_SCORE_BRONZE", tierName="Bronze", target=5000,  xp=20, desc_de="5.000 Punkte.",  desc_en="5,000 points."  },
            { id="BRB_SCORE_SILBER", tierName="Silber", target=15000, xp=40, desc_de="15.000 Punkte.", desc_en="15,000 points." },
            { id="BRB_SCORE_GOLD",   tierName="Gold",   target=30000, xp=65, desc_de="30.000 Punkte!", desc_en="30,000 points!" },
        },
    },
})

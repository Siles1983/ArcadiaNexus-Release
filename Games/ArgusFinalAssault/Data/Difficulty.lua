local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Regeln und Schwierigkeitsfaktoren (Phase 1a)
    Games/ArgusFinalAssault/Data/Difficulty.lua

    Zahlen = GDD §4, §9, §10 (Balancing-Startwerte [B]); Budgets = Performancekonzept §6.2 (Inhaltsbudgets je
    Schwierigkeit; Produktionsgrenze aus der Ingame-Messung 2026-12-03). Erste Datendatei: legt ArcadiaNexus.AFA_Data an.
]]

local Data = ArcadiaNexus.AFA_Data or {}
ArcadiaNexus.AFA_Data = Data

Data.schemaVersion = 1

Data.Rules = {
    schemaVersion = 1,
    fieldW = 480, fieldH = 540,           -- Welteinheiten (O-03)
    dt = 1 / 60,                          -- fester Simulationsschritt (Umsetzungsvertrag §5.1)
    hitboxR = 3,                          -- Spieler-Hitbox (GDD §4.1)
    bodyR = 10,                           -- Schiffskörper gegen Gegnerkörper
    grazeR = 16,                          -- Streifradius [B]
    grazePoints = 10,                     -- [B]
    grazeCharge = 0.005,                  -- Matrixladung je Streifer [B]
    grazeChargeCap = 0.40,                -- Matrixladung aus Streifern je Abschnitt höchstens [B]
    grazeBudgetWave = 120,                -- Streifer je Welle mit Punkten [B]
    grazeBudgetBoss = 250,                -- Streifer je Bossphase [B]
    grazeMissionMax = 0.50,               -- Streifer-Mission höchstens dieser Anteil des Graze-Budgets (E-7-8)
    ruinGapMin = 40,                      -- Mindestlücke zwischen unzerstörbaren Hindernissen (E-7-7)
    killCharge = 0.02,                    -- Matrixladung je Abschuss [B]
    spawnMinDist = 60,                    -- Fairness 1: kein Projektil näher am Spieler
    maxBulletSpeed = 260,                 -- Fairness 4
    bulletMargin = 32,                    -- Fairness 7: Entfernung am Feldrand + 32 WE
    bulletLimit = 800,                    -- Produktionsgrenze Gegnerprojektile (Performancekonzept §6.2, gemessen)
    enemyLimit = 48,                      -- Produktionsgrenze Gegner gleichzeitig (Performancekonzept §6.2, gemessen)
    enterFireDelay = 0.5,                 -- Fairness 6
    iframes = 1.5,                        -- Unverwundbarkeit nach Treffer
    focusFactor = 0.45,                   -- Präzisionsflug [B]
    baseSpeed = 210,                      -- WE/s [B]
    shipMargin = 8,                       -- Schiffsmitte bleibt so weit im Feld
    startX = 240, startY = 70,
    noHitBonusPerLevel = 500,
    missionBonus = 1000,
    bossBonusMax = 1500, bossBonusPerHit = 300,
    starScoreRatio = 0.70,                -- Punkteschwelle = 70 % der Höchstpunktzahl, falls das Level nichts setzt
    lightwaveRadius = 300, lightwaveDamage = 50,
    ghostPhaseTime = 20,                  -- Geisterlauf: Bossphase wird nach so vielen Sekunden erzwungen (E-4K-4)
    -- Kampagne und Argunit-Boni (GDD §5.4, §7; ganzzahlig, unverändert addiert)
    levelCount = 20, levelsPerChapter = 4,
    argunitFirstBase = 40, argunitFirstPerLevel = 10,   -- Erstabschluss 40 + 10 × Levelnummer
    argunitStarBonus = 30,                               -- je erstmals erfülltem Sternkriterium
    argunitBossBonus = 120,                              -- erstmaliger Bossbonus je Boss und Slot
    pools = { enemyBullets = 1024, playerBullets = 256, enemies = 128, emitters = 384, obstacles = 32, lasers = 4 },
    -- Bestenlistenberechtigung bei Verlangsamung (Umsetzungsvertrag §5.5) – VORSCHLAG, Freigabe ausstehend [F]
    lbLostAbs = 2.0, lbLostRatio = 0.02,
}

Data.Difficulty = {
    order = { "easy", "normal", "hard" },
    easy   = { count = 0.60, speed = 0.75, interval = 1.30, shieldRegen = 5,  hullBase = 5, hullMax = 8,
               react = 1.00, hp = 0.80, points = 0.75, wallGapMin = 40, budget = 200, maxEnemies = 48,
               laser = 0.70 },
    normal = { count = 1.00, speed = 1.00, interval = 1.00, shieldRegen = 8,  hullBase = 3, hullMax = 6,
               react = 0.75, hp = 1.00, points = 1.00, wallGapMin = 40, budget = 300, maxEnemies = 48,
               laser = 1.00 },
    hard   = { count = 1.35, speed = 1.20, interval = 0.85, shieldRegen = 11, hullBase = 2, hullMax = 5,
               react = 0.60, hp = 1.25, points = 1.50, wallGapMin = 34, budget = 400, maxEnemies = 48,
               laser = 1.00 },
}

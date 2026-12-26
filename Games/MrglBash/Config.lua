-- ArcadiaNexus – Games/MrglBash/Config.lua
-- Einzige Quelle für alle Zahlen von Mrgl-Bash (GDD Abschnitt 3, PLAN_MRGLBASH).
-- Logic, Engine und Renderer lesen nur von hier; im Code stehen keine Spielwerte.
-- Layoutwerte (CFG.layout, CFG.holes, CFG.sprites) passt der Layout-Editor im Dev-Addon an.

local ArcadiaNexus = _G.ArcadiaNexus

local CFG = {}
ArcadiaNexus.MBH_Config = CFG

CFG.GAME_ID = "MRGLBASH"
CFG.DIFFICULTIES = { "EASY", "NORMAL", "HARD" }

-- ============================================================
-- Spielwerte je Schwierigkeit (GDD 3, Tabelle 1). Zeiten in Sekunden.
-- ============================================================
CFG.difficulty = {
    EASY = {
        roundTime      = 60,
        visible        = 1.40,   -- Standard / Timer / Bombe
        spawnMin       = 0.85,
        spawnMax       = 1.10,
        maxActive      = 3,
        basePoints     = 10,     -- Standard-Murloc = Basiswert
        timerPoints    = 10,
        timerBonus     = 2.0,
        bombTime       = 1.0,    -- Abzug
        bombPoints     = 10,     -- Abzug
        feintVisible   = 0.50,
        cookieVisible  = 0.65,
        finleyVisible  = 1.40,
        overflowAt     = 10,     -- Restzeit ≤ Wert
    },
    NORMAL = {
        roundTime      = 45,
        visible        = 1.10,
        spawnMin       = 0.65,
        spawnMax       = 0.85,
        maxActive      = 4,
        basePoints     = 15,
        timerPoints    = 15,
        timerBonus     = 1.5,
        bombTime       = 1.5,
        bombPoints     = 15,
        feintVisible   = 0.45,
        cookieVisible  = 0.55,
        finleyVisible  = 1.10,
        overflowAt     = 8,
    },
    HARD = {
        roundTime      = 30,
        visible        = 0.85,
        spawnMin       = 0.45,
        spawnMax       = 0.65,
        maxActive      = 5,
        basePoints     = 20,
        timerPoints    = 20,
        timerBonus     = 1.0,
        bombTime       = 2.0,
        bombPoints     = 20,
        feintVisible   = 0.40,
        cookieVisible  = 0.45,
        finleyVisible  = 0.90,
        overflowAt     = 6,
    },
}

-- ============================================================
-- Für alle Schwierigkeiten gleich (GDD 3, Tabelle 2)
-- ============================================================
CFG.rules = {
    maxTimeBonus      = 8,      -- Sekunden je Runde
    overflowSpawnMul  = 0.72,
    overflowExtra     = 1,      -- zusätzliche aktive Murlocs
    riseTime          = 0.10,   -- Teil der Sichtbarkeit
    retreatTime       = 0.15,   -- nach der Sichtbarkeit
    hitGrace          = 0.10,   -- Treffer-Toleranz nach Rückzugsbeginn
    holeCooldown      = 0.30,
    hitReactTime      = 0.15,   -- Zusammenzucken und Ausblenden (R-17)
    cookieWindow      = { 0.25, 0.75 },  -- Anteil der Basis-Rundendauer
    finleyChance      = 0.10,
    finleyWindow      = { 0.20, 0.80 },
    finleyShift       = 1.5,    -- Verschiebung bei Kollision mit Cookie
    feintFactor       = 1.5,
    cookieFactor      = 5,
    countdown         = 3,      -- 3–2–1
}

-- Zufallsverteilung normaler Spawns in Prozent (GDD 4.1).
-- „limited“ gilt, wenn Overflow aktiv ist oder die Zeitbonus-Grenze erreicht ist.
CFG.spawnTable = {
    normal  = { { "standard", 65 }, { "timer", 15 }, { "bomb", 15 }, { "feint", 5 } },
    limited = { { "standard", 80 }, { "timer", 0 },  { "bomb", 15 }, { "feint", 5 } },
}

-- Combo-Multiplikatoren (R-02): ab Zähler `from` gilt `mul`.
CFG.combo = {
    { from = 1,  mul = 1.0 },
    { from = 3,  mul = 1.25 },
    { from = 5,  mul = 1.5 },
    { from = 8,  mul = 1.75 },
    { from = 12, mul = 2.0 },
}
CFG.comboTextFrom = 3

-- ============================================================
-- Feedback (GDD 8)
-- ============================================================
CFG.feedback = {
    comboPunchScale = 1.4,
    comboPunchTime  = 0.15,
    comboHold       = 0.8,
    comboFade       = 0.2,
    failShakePx     = 4,
    failShakeTime   = 0.25,
    failHold        = 0.6,
    popupRise       = 0.5,
    popupRisePx     = 30,
}

-- ============================================================
-- Layout (Pixel im Design-Canvas; Offsets CENTER → CENTER zum jeweiligen Elternrahmen)
-- ============================================================
CFG.layout = {
    design_w     = 600,
    design_h     = 498,
    -- Spielbereich über der Steuerleiste: 800 × ~502. Der Rahmen füllt die Höhe (sein Bild nutzt ~90 % der Textur),
    -- das HUD steht rechts neben dem Rahmen (Siles, Abnahme Schritt 2).
    bg_ofs_x = 0,
    bg_ofs_y = 0,
    border_h = 635,
    border_ofs_x = 0,
    border_ofs_y = -2,
    border_w = 700,
    btn_h = 32,
    btn_w = 144,
    countdown_size = 72,
    dd_w = 120,
    field_h = 500,
    field_ofs_x = 0,
    field_ofs_y = 20,
    field_w = 570,
    hud_alpha = 0.75,
    hud_h = 74,
    hud_ofs_x = 0,
    hud_ofs_y = 220,
    hud_w = 118,
    logo_h = 320,
    logo_ofs_x = 0,
    logo_ofs_y = 40,
    logo_w = 320,
}

-- Höhlen: Mitte und Breite der dunklen Innenfläche als Anteil am Hintergrund (0..1, oben links = 0/0).
-- Startwerte aus _tools/mrglbash_assets_report.txt; Reihen 3 / 2 / 3 (GDD 2).
-- `rim` verschiebt die Clipping-Kante (Anteil der Hintergrundhöhe, + = tiefer).
CFG.holes = {
    { x = 0.2703, y = 0.7049, w = 0.1292, rim = 0.004 },
    { x = 0.5016, y = 0.7041, w = 0.1292, rim = 0.004 },
    { x = 0.7337, y = 0.7049, w = 0.134, rim = 0.004 },
    { x = 0.327, y = 0.76, w = 0.1467, rim = 0.006 },
    { x = 0.6619, y = 0.7608, w = 0.1435, rim = 0.006 },
    { x = 0.2049, y = 0.8254, w = 0.1643, rim = 0.008 },
    { x = 0.4984, y = 0.8238, w = 0.1643, rim = 0.008 },
    { x = 0.7871, y = 0.8262, w = 0.1675, rim = 0.008 },
}

-- Sprites: Textur 256×256, Inhalt unten mittig (gen_mrglbash_assets.py).
-- size = Anzeigegröße der Textur als Vielfaches der Höhlenbreite.
-- hit  = Hitbox im Texturbild (0..1, oben links = 0/0), R-18; bei der Finte nur der Kopf (GDD 4.4).
-- sink = wie weit das Sprite ganz aufgetaucht noch unter der Kante steckt (Anteil der Anzeigegröße).
local MEDIA = "Interface\\AddOns\\ArcadiaNexus\\Games\\MrglBash\\assets\\"
CFG.media = {
    bg     = MEDIA .. "background\\bg_mrglbash",
    border = MEDIA .. "border\\border_mrglbash",
    logo   = MEDIA .. "logo\\logo_mrglbash",
}
CFG.sprites = {
    standard = { tex = MEDIA .. "murloc\\murloc_standard", size = 1.05, sink = 0.3, hit = { 0.1, 0.02, 0.9, 0.7 } },
    timer = { tex = MEDIA .. "murloc\\murloc_timer", size = 1.05, sink = 0.3, hit = { 0.05, 0.06, 0.95, 0.7 } },
    bomb = { tex = MEDIA .. "murloc\\murloc_bomb", size = 1.05, sink = 0.3, hit = { 0.05, 0.02, 0.95, 0.7 } },
    feint = { tex = MEDIA .. "murloc\\murloc_fake", size = 0.8, sink = 0.08, hit = { 0.15, 0.4, 0.85, 0.92 } },
    cookie = { tex = MEDIA .. "murloc\\murloc_cookie", size = 1.1, sink = 0.3, hit = { 0.05, 0.07, 0.95, 0.7 } },
    finley = { tex = MEDIA .. "murloc\\murloc_sir", size = 1.1, sink = 0.3, hit = { 0.1, 0.02, 0.9, 0.7 } },
}

-- Sounds: Zahl = eingebautes SoundKit, { file = … } = Spieldatei (FileDataID, Auswahl Siles 2026-12-16).
CFG.sounds = {
    start    = { file = 556000 },   -- Murloc-Aggro nach dem Countdown
    hit      = { file = 555999 },   -- Standard-Murloc und Finte
    timer    = { file = 567458 },
    bomb     = { file = 565928 },
    special  = { file = 556007 },   -- Treffer auf Captain Cookie oder Sir Finley
    fail     = 847,
    cookie   = 888,     -- Auftauchen: LEVELUPSOUND
    finley   = 8960,    -- Auftauchen: READY_CHECK
    overflow = 12889,   -- ALARM_CLOCK_WARNING_3
    tick     = 856,
    finish   = 847,
}

-- Runde abbrechen beim Schließen: ja (GDD 7). Kampf: Arcadia beendet Spiele im Kampf nicht,
-- darum auch Mrgl-Bash nicht (GDD 7 „Verhalten der übrigen Spiele übernehmen“).

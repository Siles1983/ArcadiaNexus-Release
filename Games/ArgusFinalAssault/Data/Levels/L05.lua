local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L05
    Games/ArgusFinalAssault/Data/Levels/L05.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L05 = {
    schemaVersion = 1, id = "L05", chapter = 2, index = 5, scroll = 30, duration = 260, complete = { kind = "waves" },
    mission = { kind = "killType", enemy = "en04", count = 5 }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 5 „Nachschubroute“ (Phase 6.2)

GDD §7: Jagd – ein Tanker-Konvoi (en04, Variante „tanker“: unbewaffnet, E-6-5) flieht quer und schräg über das
Feld, Eskorten stören. Abschluss „Konvoi passiert“: alle Wellen (ein entkommener Tanker gilt als geräumt).
Mission: mindestens 5 von 6 Tankern zerstören (killType en04; in L5 fliegen keine bewaffneten Bomber).
Entkommene Tanker kosten Mission und Punkte, kein Leben. Zeitachse absolut (t).]],
    timeline = {
        { t = 1, type = "banner", key = "lv_5" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 12, type = "banner", key = "afa_l05_convoy_hint", note = "Tanker 1: quer von links, Jägerkeil von oben" },
        { t = 12, type = "spawn", wave = "t1", enemy = "en04", variant = "tanker", count = 1,
          path = "pth_tanker_cross" },
        { t = 15, type = "spawn", wave = "t1", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 30, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 30, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 42, type = "spawn", wave = "t2", enemy = "en04", variant = "tanker", count = 1, path = "pth_tanker_diag",
          mirror = true, note = "Tanker 2: schräg von rechts, Drohnenschwarm" },
        { t = 44, type = "spawn", wave = "t2", enemy = "en06", count = 8, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 60, type = "spawn", wave = "w3", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 61, type = "spawn", wave = "w3", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 74, type = "spawn", wave = "t3", enemy = "en04", variant = "tanker", count = 1, path = "pth_tanker_low",
          mirror = true, note = "Tanker 3: flach von rechts, Abfangjäger jagen" },
        { t = 77, type = "spawn", wave = "t3", enemy = "en03", count = 3, interval = 1, path = "pth_chase" },
        { t = 92, type = "spawn", wave = "w4", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 95, type = "spawn", wave = "w4", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross",
          mirror = true },
        { t = 106, type = "spawn", wave = "t4", enemy = "en04", variant = "tanker", count = 1, path = "pth_tanker_diag",
          note = "Tanker 4: schräg von links, schwere Eskorte mit Fächern" },
        { t = 108, type = "spawn", wave = "t4", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 120, 0 } } },
        { t = 124, type = "spawn", wave = "w5", enemy = "en06", count = 10, interval = 0.25,
          path = "pth_waypoints_zig" },
        { t = 126, type = "spawn", wave = "w5", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 140, type = "banner", key = "afa_l05_convoy_last",
          note = "Tanker 5 und 6: der Rest des Konvois kreuzt versetzt von beiden Seiten" },
        { t = 140, type = "spawn", wave = "t5", enemy = "en04", variant = "tanker", count = 1,
          path = "pth_tanker_cross", mirror = true },
        { t = 147, type = "spawn", wave = "t6", enemy = "en04", variant = "tanker", count = 1, path = "pth_tanker_low" },
        { t = 143, type = "spawn", wave = "t5", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l",
          mirror = true },
        { t = 165, type = "spawn", wave = "w6", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -110, 0 }, { 110, 0 } } },
        { t = 166, type = "spawn", wave = "w6", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 180, type = "spawn", wave = "w7", enemy = "en03", count = 4, interval = 1, path = "pth_chase" },
    },
}

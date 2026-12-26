local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L10
    Games/ArgusFinalAssault/Data/Levels/L10.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L10 = {
    schemaVersion = 1, id = "L10", chapter = 3, index = 10, scroll = 30, duration = 230, complete = { kind = "waves" },
    mission = { kind = "noShieldLossAfter", flag = "anom2" }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 10 „Arkane Anomalien“ (Phase 7.2)

GDD §7: Verzögerung – Projektile erscheinen, verharren und starten später gezielt; Teilungsprojektile. Die
Anomalien sind Zeitachsen-Ereignisse emit (E-7-2): Vorwarnung am Ort (FX-08 violett, ≥ Reaktionsfenster), dann
läuft das Muster ohne Gegner; jede setzt ihr Flag beim Ausbruch. Abschluss: alle Wellen (laufende Anomalien
gehören dazu). Mission: kein Schildverlust nach der 2. Anomalie (noShieldLossAfter, Flag anom2). Zeitachse absolut.]],
    timeline = {
        { t = 1, type = "banner", key = "lv_10" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 12, type = "banner", key = "afa_l10_anomaly_hint", note = "erste Anomalie allein" },
        { t = 13, type = "emit", wave = "w2", x = 240, y = 420, flag = "anom1", pattern = "pat_anom_delay",
          telegraph = 1.5 },
        { t = 16, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 28, type = "spawn", wave = "w3", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          attacks = { { at = { 0, -16 }, every = 3, pattern = "pat_delay_ring", start = 1.2 } } },
        { t = 29, type = "spawn", wave = "w3", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 42, type = "banner", key = "afa_l10_mission_hint",
          note = "zweite Anomalie: ab hier zählt jeder Treffer gegen die Mission" },
        { t = 44, type = "emit", wave = "w4", x = 140, y = 440, flag = "anom2", pattern = "pat_anom_split",
          telegraph = 1.5 },
        { t = 46, type = "spawn", wave = "w4", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 60, type = "spawn", wave = "w5", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 62, type = "spawn", wave = "w5", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          attacks = { { at = { 0, -16 }, every = 3.2, pattern = "pat_split", start = 1 } } },
        { t = 76, type = "emit", wave = "w6", x = 340, y = 400, flag = "anom3", pattern = "pat_anom_delay",
          telegraph = 1.5 },
        { t = 78, type = "spawn", wave = "w6", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 92, type = "spawn", wave = "w7", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 94, type = "spawn", wave = "w7", enemy = "en02", count = 1, path = "pth_circle_mid",
          attacks = { { at = { 0, -16 }, every = 3, pattern = "pat_delay_ring", start = 1.2 } } },
        { t = 108, type = "emit", wave = "w8", x = 120, y = 430, flag = "anom4", pattern = "pat_anom_split",
          telegraph = 1.5, note = "zwei Anomalien versetzt" },
        { t = 110, type = "emit", wave = "w8", x = 360, y = 430, flag = "anom5", pattern = "pat_anom_delay",
          telegraph = 1.5 },
        { t = 112, type = "spawn", wave = "w8", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 126, type = "spawn", wave = "w9", enemy = "en06", count = 12, interval = 0.25, path = "pth_waypoints_zig",
          mirror = true },
        { t = 128, type = "spawn", wave = "w9", enemy = "en03", count = 4, interval = 1, path = "pth_chase" },
        { t = 142, type = "banner", key = "afa_l10_last", note = "Schluss: der Riss in der Mitte" },
        { t = 144, type = "emit", wave = "w10", x = 240, y = 440, flag = "anom6", pattern = "pat_anom_storm",
          telegraph = 1.5 },
        { t = 146, type = "spawn", wave = "w10", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 120, 0 } },
          attacks = { { at = { 0, -16 }, every = 3.2, pattern = "pat_split", start = 1 } } },
        { t = 162, type = "spawn", wave = "w11", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 162, type = "spawn", wave = "w11", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 164, type = "spawn", wave = "w11", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
    },
}

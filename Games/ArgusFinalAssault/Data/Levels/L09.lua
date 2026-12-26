local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L09
    Games/ArgusFinalAssault/Data/Levels/L09.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L09 = {
    schemaVersion = 1, id = "L09", chapter = 3, index = 9, scroll = 30, duration = 200, complete = { kind = "time" },
    mission = { kind = "grazes", count = 150 }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 9 „Schwebende Ruinen“ (Phase 7.1)

GDD §7: Enge – unzerstörbare Ruinen (ruin_1/ruin_2, E-7-1) ziehen mit dem Hintergrund und blocken Projektile
beider Seiten; Berührung = Treffer (E-7-7). Gegner weben Wellenmuster (pat_wave_down) durch die Lücken.
Abschluss „Zeitachse endet“ (time, duration). Mission: mindestens 150 Streifer (≤ 50 % des Graze-Budgets, E-7-8).
Lücken zwischen Ruinen ≥ 40 WE (Validator). Zeitachse absolut (t).

Hinweise aus der früheren Datei:
- Weber: schwerer Jäger, der statt Fächern Wellenmuster webt]],
    timeline = {
        { t = 1, type = "banner", key = "lv_9" },
        { t = 2, type = "obstacle",
          items = { { kind = "ruin_1", x = 100, dy = 0 }, { kind = "ruin_2", x = 380, dy = 0 } } },
        { t = 4, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 4, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 10, type = "banner", key = "afa_l09_ruin_hint" },
        { t = 14, type = "obstacle", items = { { kind = "ruin_2", x = 240, dy = 0 } } },
        { t = 16, type = "spawn", wave = "w2", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          attacks = { { at = { 0, -16 }, every = 0.8, pattern = "pat_wave_down", start = 1 } } },
        { t = 18, type = "spawn", wave = "w2", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 28, type = "obstacle",
          items = { { kind = "ruin_1", x = 80, dy = 0 }, { kind = "ruin_1", x = 400, dy = 0 } } },
        { t = 30, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 30, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 40, type = "banner", key = "afa_l09_graze_hint" },
        { t = 44, type = "obstacle",
          items = { { kind = "ruin_2", x = 150, dy = 0 }, { kind = "ruin_1", x = 370, dy = 60 } } },
        { t = 46, type = "spawn", wave = "w4", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 120, 0 } },
          attacks = { { at = { 0, -16 }, every = 0.8, pattern = "pat_wave_down", start = 1 } } },
        { t = 60, type = "obstacle", items = { { kind = "ruin_2", x = 240, dy = 0 } } },
        { t = 62, type = "spawn", wave = "w5", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 64, type = "spawn", wave = "w5", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 76, type = "obstacle",
          items = { { kind = "ruin_1", x = 90, dy = 0 }, { kind = "ruin_2", x = 390, dy = 0 } } },
        { t = 78, type = "spawn", wave = "w6", enemy = "en02", count = 1, path = "pth_circle_mid",
          attacks = { { at = { 0, -16 }, every = 0.8, pattern = "pat_wave_down", start = 1 } } },
        { t = 80, type = "spawn", wave = "w6", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 94, type = "obstacle", items = { { kind = "ruin_1", x = 240, dy = 0 } } },
        { t = 96, type = "spawn", wave = "w7", enemy = "en03", count = 4, interval = 1, path = "pth_chase" },
        { t = 110, type = "obstacle",
          items = { { kind = "ruin_2", x = 110, dy = 0 }, { kind = "ruin_2", x = 370, dy = 0 } } },
        { t = 112, type = "spawn", wave = "w8", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -110, 0 }, { 0, 20 }, { 110, 0 } },
          attacks = { { at = { 0, -16 }, every = 0.8, pattern = "pat_wave_down", start = 1 } } },
        { t = 128, type = "obstacle", items = { { kind = "ruin_1", x = 330, dy = 0 } } },
        { t = 128, type = "spawn", wave = "w9", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 128, type = "spawn", wave = "w9", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 138, type = "obstacle", items = { { kind = "ruin_2", x = 120, dy = 0 } } },
        { t = 140, type = "spawn", wave = "w10", enemy = "en06", count = 12, interval = 0.25,
          path = "pth_waypoints_zig", mirror = true },
        { t = 150, type = "banner", key = "afa_l09_last",
          note = "Schlussphase: zwei Weber hinter dem letzten Ruinenpaar" },
        { t = 150, type = "obstacle",
          items = { { kind = "ruin_1", x = 100, dy = 0 }, { kind = "ruin_1", x = 380, dy = 0 } } },
        { t = 152, type = "spawn", wave = "w11", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -110, 0 }, { 110, 0 } },
          attacks = { { at = { 0, -16 }, every = 0.8, pattern = "pat_wave_down", start = 1 } } },
        { t = 154, type = "spawn", wave = "w11", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 166, type = "obstacle", items = { { kind = "ruin_2", x = 240, dy = 0 } } },
        { t = 168, type = "spawn", wave = "w12", enemy = "en01", count = 6, interval = 0.5, path = "pth_side_cross" },
        { t = 170, type = "spawn", wave = "w12", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
    },
}

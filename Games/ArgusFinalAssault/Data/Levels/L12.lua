local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L12
    Games/ArgusFinalAssault/Data/Levels/L12.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L12 = {
    schemaVersion = 1, id = "L12", chapter = 3, index = 12, scroll = 30, duration = 360, complete = { kind = "boss" },
    mission = { kind = "allPartsEachPhase" }, starRatio = 0.7, bosses = 1,
    notes = [[
Argus – Final Assault – Level 12 „Xal'ithar“ (Phase 7.4)

GDD §7: Boss 3 – kreisende Kristalle, Teleport, Augen-Fenster (Data/Bosses.lua b_xalithar, E-7-3/E-7-5). Kurzer
Anflug über die Ruinen von Eredath (Ruinen, Weber, Elitepaar ohne Paarmission), dann der Verderbte Wächter.
Abschluss: Boss besiegt. Mission: alle Kristalle jeder Phase zerstört (allPartsEachPhase). Zeitachse absolut (t).]],
    timeline = {
        { t = 1, type = "banner", key = "lv_12" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 12, type = "obstacle", items = { { kind = "ruin_1", x = 100 }, { kind = "ruin_2", x = 380 } } },
        { t = 14, type = "spawn", wave = "w2", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          attacks = { { at = { 0, -16 }, every = 1, pattern = "pat_wave_down", start = 1 } } },
        { t = 15, type = "spawn", wave = "w2", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 28, type = "spawn", wave = "w3", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 30, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 42, type = "spawn", wave = "w4", enemy = "en11", count = 1, path = "pth_elite_l" },
        { t = 42, type = "spawn", wave = "w4", enemy = "en11", count = 1, path = "pth_elite_l", mirror = true },
        { t = 62, type = "spawn", wave = "w5", enemy = "en03", count = 4, interval = 1, path = "pth_chase" },
        { t = 63, type = "spawn", wave = "w5", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 78, type = "clearBullets", note = "Bosskampf" },
        { t = 78, type = "banner", key = "afa_l12_warning" },
        { t = 80, type = "boss", boss = "b_xalithar", flag = "xalithar_down" },
        { t = 92, type = "banner", key = "afa_l12_eye_hint" },
    },
}

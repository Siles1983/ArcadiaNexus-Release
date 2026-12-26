local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L04
    Games/ArgusFinalAssault/Data/Levels/L04.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L04 = {
    schemaVersion = 1, id = "L04", chapter = 1, index = 4, scroll = 30, duration = 330, complete = { kind = "boss" },
    mission = { kind = "bossNoHullHit" }, starRatio = 0.7, bosses = 1,
    notes = [[
Argus – Final Assault – Level 4 „Garothis“ (Phase 4K.5)

GDD §7/§8.2: Boss 1 – Geschütze zuerst, dann Kern. Anflug mit Begleitschutz, danach Bosskampf (Data/Bosses.lua).
Abschluss: Boss besiegt. Mission: Boss ohne Hüllentreffer (bossNoHullHit, nur Treffer im Bosskampf zählen).]],
    timeline = {
        { t = 1, type = "banner", key = "lv_4" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l",
          note = "Anflug: Begleitschutz der Fregatte" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l",
          mirror = true },
        { t = 12, type = "spawn", wave = "w2", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -110, 0 }, { 110, 0 } } },
        { t = 13, type = "spawn", wave = "w2", enemy = "en10", count = 1, path = "pth_support" },
        { t = 26, type = "spawn", wave = "w3", enemy = "en03", count = 4, interval = 0.8, path = "pth_chase" },
        { t = 26, type = "spawn", wave = "w3", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -120, 0 }, { -60, 0 }, { 0, 0 }, { 60, 0 }, { 120, 0 } } },
        { t = 38, type = "obstacle",
          items = { { kind = "asteroid_m", x = 120 }, { kind = "asteroid_m", x = 360, dy = 40 } } },
        { t = 40, type = "spawn", wave = "w4", enemy = "en06", count = 12, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 52, type = "spawn", wave = "w5", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          attacks = { { at = { 0, -16 }, every = 4, pattern = "pat_wall_gap", start = 1 } } },
        { t = 53, type = "spawn", wave = "w5", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 64, type = "spawn", wave = "w6", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 64, type = "spawn", wave = "w6", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 76, type = "spawn", wave = "w7", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 76, type = "spawn", wave = "w7", enemy = "en10", count = 1, path = "pth_support",
          formation = { { -100, 0 }, { 100, 0 } } },
        {
            t = 92, type = "obstacle",
            items = {
                { kind = "asteroid_s", x = 80 },
                { kind = "asteroid_l", x = 240, dy = 30 },
                { kind = "asteroid_s", x = 400 },
            },
        },
        { t = 94, type = "spawn", wave = "w8", enemy = "en03", count = 4, interval = 0.8, path = "pth_chase" },
        { t = 96, type = "spawn", wave = "w8", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 96, type = "spawn", wave = "w8", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 108, type = "spawn", wave = "w9", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 0, 20 }, { 120, 0 } } },
        { t = 109, type = "spawn", wave = "w9", enemy = "en10", count = 1, path = "pth_support" },
        { t = 126, type = "clearBullets", note = "Bosskampf" },
        { t = 126, type = "banner", key = "afa_l04_warning" },
        { t = 128, type = "boss", boss = "b_garothis", flag = "garothis_down" },
    },
}

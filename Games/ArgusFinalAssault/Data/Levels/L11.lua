local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L11
    Games/ArgusFinalAssault/Data/Levels/L11.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L11 = {
    schemaVersion = 1, id = "L11", chapter = 3, index = 11, scroll = 30, duration = 230, complete = { kind = "waves" },
    mission = { kind = "pairWithin", seconds = 3 }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 11 „Spiegelflug“ (Phase 7.3)

GDD §7: Symmetrie – Elitegegner (en11) kommen paarweise in Spiegelformation (mirror) und feuern Doppelspiralen
und Fächer; sie wechseln die Position mit Zielmarke (relocate, E-7-4). Abschluss: alle Wellen. Mission: beide
Eliten jedes Paares innerhalb von 3 s zerstören (pairWithin, Spawnfeld pair, E-7-6). Zeitachse absolut.

Hinweise aus der früheren Datei:
- Elitepaar: zwei Spawns mit derselben Paar-Kennung, der zweite gespiegelt.]],
    timeline = {
        { t = 1, type = "banner", key = "lv_11" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 12, type = "banner", key = "afa_l11_pair_hint", note = "erstes Paar allein" },
        { t = 14, type = "spawn", wave = "w2", enemy = "en11", count = 1, path = "pth_elite_l", pair = "p1" },
        { t = 14, type = "spawn", wave = "w2", enemy = "en11", count = 1, path = "pth_elite_l", mirror = true,
          pair = "p1" },
        { t = 34, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 34, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 44, type = "banner", key = "afa_l11_relocate_hint" },
        { t = 46, type = "spawn", wave = "w4", enemy = "en11", count = 1, path = "pth_elite_l", pair = "p2" },
        { t = 46, type = "spawn", wave = "w4", enemy = "en11", count = 1, path = "pth_elite_l", mirror = true,
          pair = "p2" },
        { t = 48, type = "spawn", wave = "w4", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 68, type = "spawn", wave = "w5", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 68, type = "spawn", wave = "w5", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig",
          mirror = true },
        { t = 80, type = "spawn", wave = "w6", enemy = "en11", count = 1, path = "pth_elite_l", pair = "p3" },
        { t = 80, type = "spawn", wave = "w6", enemy = "en11", count = 1, path = "pth_elite_l", mirror = true,
          pair = "p3" },
        { t = 84, type = "spawn", wave = "w6", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 84, type = "spawn", wave = "w6", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l",
          mirror = true },
        { t = 104, type = "spawn", wave = "w7", enemy = "en03", count = 4, interval = 1, path = "pth_chase" },
        { t = 106, type = "spawn", wave = "w7", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 120, type = "banner", key = "afa_l11_last", note = "Schluss: Paar quer über das Feld" },
        { t = 122, type = "spawn", wave = "w8", enemy = "en11", count = 1, path = "pth_elite_c", pair = "p4" },
        { t = 122, type = "spawn", wave = "w8", enemy = "en11", count = 1, path = "pth_elite_c", mirror = true,
          pair = "p4" },
        { t = 144, type = "spawn", wave = "w9", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 144, type = "spawn", wave = "w9", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 146, type = "spawn", wave = "w9", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 160, type = "spawn", wave = "w10", enemy = "en06", count = 10, interval = 0.25,
          path = "pth_waypoints_zig", mirror = true },
        { t = 162, type = "spawn", wave = "w10", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
    },
}

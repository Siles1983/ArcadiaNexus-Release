local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L06
    Games/ArgusFinalAssault/Data/Levels/L06.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L06 = {
    schemaVersion = 1, id = "L06", chapter = 2, index = 6, scroll = 30, duration = 260, complete = { kind = "waves" },
    mission = { kind = "killType", enemy = "en09", count = 12 }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 6 „Die Schmiedegräben“ (Phase 6.3)

GDD §7: Bodenziele – Geschützplattformen (en09) scrollen mit dem Boden (Pfadart ground), ihr Drehturm folgt dem
Spieler (Optik), sie feuern Spiralen. Die Vindikaar fliegt über sie hinweg (keine Kollision). Dazwischen Luftwellen.
Abschluss: alle Wellen. Mission: alle 12 Plattformen zerstören (killType en09, Anzahl = alle Plattformen im Level).
Zeitachse absolut (t).

Hinweise aus der früheren Datei:
- Plattformen an Formationsplätzen (dx relativ zur Feldmitte, dy = später ins Feld)]],
    timeline = {
        { t = 1, type = "banner", key = "lv_6" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 10, type = "banner", key = "afa_l06_ground_hint", note = "erste Plattform allein: Spiralen lesen lernen" },
        { t = 10, type = "spawn", wave = "p1", enemy = "en09", count = 1, path = "pth_ground_scroll",
          formation = { { 0, 0 } } },
        { t = 22, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 22, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 32, type = "spawn", wave = "p2", enemy = "en09", count = 1, path = "pth_ground_scroll",
          formation = { { -120, 0 }, { 120, 0 } } },
        { t = 40, type = "spawn", wave = "w3", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 54, type = "spawn", wave = "p3", enemy = "en09", count = 1, path = "pth_ground_drift",
          formation = { { 0, 0 } }, note = "driftende Plattformen kreuzen den Graben" },
        { t = 58, type = "spawn", wave = "p3", enemy = "en09", count = 1, path = "pth_ground_drift", mirror = true,
          formation = { { 0, 0 } } },
        { t = 64, type = "spawn", wave = "w4", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 65, type = "spawn", wave = "w4", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 80, type = "spawn", wave = "p4", enemy = "en09", count = 1, path = "pth_ground_scroll",
          formation = { { -150, 0 }, { 0, 40 }, { 150, 0 } } },
        { t = 92, type = "spawn", wave = "w5", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 95, type = "spawn", wave = "w5", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross",
          mirror = true },
        { t = 106, type = "spawn", wave = "p5", enemy = "en09", count = 1, path = "pth_ground_drift",
          formation = { { -60, 0 } } },
        { t = 106, type = "spawn", wave = "p5", enemy = "en09", count = 1, path = "pth_ground_drift", mirror = true,
          formation = { { -60, 0 } } },
        { t = 116, type = "spawn", wave = "w6", enemy = "en03", count = 3, interval = 1, path = "pth_chase" },
        { t = 130, type = "banner", key = "afa_l06_last", note = "letzte Batterie unter schwerer Deckung" },
        { t = 130, type = "spawn", wave = "p6", enemy = "en09", count = 1, path = "pth_ground_scroll",
          formation = { { -100, 0 }, { 100, 0 } } },
        { t = 134, type = "spawn", wave = "p6", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 152, type = "spawn", wave = "w7", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l",
          mirror = true },
        { t = 154, type = "spawn", wave = "w7", enemy = "en06", count = 8, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 168, type = "spawn", wave = "w8", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 169, type = "spawn", wave = "w8", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -110, 0 }, { 110, 0 } } },
        { t = 172, type = "spawn", wave = "w8", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
    },
}

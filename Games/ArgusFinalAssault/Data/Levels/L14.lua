local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L14
    Games/ArgusFinalAssault/Data/Levels/L14.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L14 = {
    schemaVersion = 1, id = "L14", chapter = 4, index = 14, scroll = 30, duration = 260,
    complete = { kind = "flag", name = "through" },
    mission = { kind = "flagWithin", from = "wall_stop", seconds = 90, to = "breach" }, starRatio = 0.7,
    waveHold = false,
    notes = [[
Argus – Final Assault – Level 14 „Bollwerk der Legion“ (Phase 8.2)

GDD §7: Durchbruch – das Scrollen stoppt vor einer Mauer; Abschnitte zerstören öffnet den Weg. Anflug mit Jägern,
Geschützplattformen und Mörsern; dann zieht die Mauer (5 zerstörbare Abschnitte wall_seg über die Feldbreite,
E-8-2) mit dem Boden ins Feld, das Bodentempo bremst auf 0 (scroll, E-8-3) und hält sie im oberen Feld. Vor der
Mauer stehen Geschützplattformen (stehen mit dem Boden), Verteidiger fliegen ein. Fallen breach Abschnitte
(Leicht/Normal 2, Schwer 3), ist die Mauer durchbrochen (Flag breach): der Boden läuft wieder an, die restlichen
Abschnitte ziehen nach unten durch – durch die Lücke fliegen. Abschluss: Flag through (4 s nach dem Durchbruch).
Mission: Mauer in unter 90 s ab dem Stopp (flagWithin wall_stop → breach). Zeitachse absolut bis zur Mauer.

Hinweise aus der früheren Datei:
- Mauer bei 120 s (früher WALL_T): erscheint oben; Stopp 4,8 s später (≈ 160 WE gezogen)]],
    timeline = {
        { t = 1, type = "banner", key = "lv_14" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          note = "Anflug über die Ödnis" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 12, type = "spawn", wave = "w2", enemy = "en09", count = 1, path = "pth_ground_scroll",
          formation = { { -140, 0 }, { 140, 0 } } },
        { t = 14, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 26, type = "spawn", wave = "w3", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 27, type = "hazard", wave = "w3", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true } } },
        { t = 30, type = "spawn", wave = "w3", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 38, type = "spawn", wave = "w4", enemy = "en09", count = 1, path = "pth_ground_scroll",
          formation = { { 0, 0 } } },
        { t = 40, type = "spawn", wave = "w4", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 44, type = "hazard", wave = "w4", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { x = 120, y = 160 }, { x = 360, y = 160, d = 0.5 } } },
        { t = 52, type = "spawn", wave = "w5", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 54, type = "spawn", wave = "w5", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 58, type = "hazard", wave = "w5", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true }, { d = 0.9, atPlayer = true } } },
        { t = 66, type = "spawn", wave = "w6", enemy = "en08", count = 1, path = "pth_enter_hover_exit" },
        { t = 70, type = "spawn", wave = "w6", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 74, type = "hazard", wave = "w6", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { x = 240, y = 120 }, { x = 80, y = 200, d = 0.4 }, { x = 400, y = 200, d = 0.4 } } },
        { t = 84, type = "spawn", wave = "w7", enemy = "en03", count = 4, interval = 1, path = "pth_chase" },
        { t = 86, type = "spawn", wave = "w7", enemy = "en09", count = 1, path = "pth_ground_scroll",
          formation = { { -100, 0 }, { 100, 0 } } },
        {
            t = 90, type = "hazard", wave = "w7", r = 44, source = "mortar", telegraph = 1.4,
            zones = {
                { x = 80, y = 140 },
                { x = 160, y = 140, d = 0.3 },
                { x = 240, y = 140, d = 0.6 },
                { x = 320, y = 140, d = 0.9 },
            },
        },
        { t = 96, type = "spawn", wave = "w8", enemy = "en06", count = 12, interval = 0.25, path = "pth_waypoints_zig",
          mirror = true },
        { t = 98, type = "spawn", wave = "w8", enemy = "en02", count = 1, path = "pth_circle_mid" },
        { t = 102, type = "hazard", wave = "w8", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true } } },
        { t = 108, type = "banner", key = "afa_l14_wall_hint",
          note = "Vorposten: Plattformen, die mit dem Boden vor der Mauer stehen bleiben" },
        { t = 112, type = "spawn", wave = "w9", enemy = "en09", count = 1, path = "pth_ground_scroll",
          formation = { { -160, 0 }, { 160, 0 } } },
        { t = 116, type = "spawn", wave = "w9", enemy = "en09", count = 1, path = "pth_ground_scroll",
          formation = { { -60, 0 }, { 60, 0 } } },
        {
            t = 120, type = "obstacle", breach = { count = { easy = 2, normal = 2, hard = 3 }, flag = "breach" },
            items = {
                { kind = "wall_seg", x = 48 },
                { kind = "wall_seg", x = 144 },
                { kind = "wall_seg", x = 240 },
                { kind = "wall_seg", x = 336 },
                { kind = "wall_seg", x = 432 },
            },
            note = "die Mauer: fünf Abschnitte über die Feldbreite, ziehen mit dem Boden ein",
        },
        { t = 124.8, type = "scroll", ramp = 1, speed = 0 },
        { t = 125.8, type = "flag", flag = "wall_stop" },
        { t = 125.8, type = "banner", key = "afa_l14_breach_hint" },
        { delay = 3, when = { flag = "wall_stop" }, type = "spawn", wave = "d1", enemy = "en01", count = 4,
          interval = 0.6, path = "pth_side_l",
          note = "Verteidiger vor der Mauer, solange sie steht (Abstand ab dem Stopp)" },
        { delay = 3, when = { flag = "wall_stop" }, type = "spawn", wave = "d1", enemy = "en01", count = 4,
          interval = 0.6, path = "pth_side_l", mirror = true },
        { delay = 10, when = { flag = "wall_stop" }, type = "hazard", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true }, { d = 0.9, atPlayer = true } } },
        { delay = 16, when = { flag = "wall_stop" }, type = "spawn", wave = "d2", enemy = "en03", count = 3,
          interval = 0.6, path = "pth_sine_down" },
        { delay = 18, when = { flag = "wall_stop" }, type = "spawn", wave = "d2", enemy = "en02", count = 1,
          interval = 0, path = "pth_enter_hover_exit" },
        { delay = 26, when = { flag = "wall_stop" }, type = "hazard", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { x = 120, y = 140 }, { x = 360, y = 140, d = 0.5 }, { x = 240, y = 220, d = 1 } } },
        { delay = 32, when = { flag = "wall_stop" }, type = "spawn", wave = "d3", enemy = "en06", count = 10,
          interval = 0.25, path = "pth_waypoints_zig", mirror = true },
        { delay = 46, when = { flag = "wall_stop" }, type = "spawn", wave = "d4", enemy = "en01", count = 1,
          interval = 0.6, path = "pth_straight_down", formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { delay = 50, when = { flag = "wall_stop" }, type = "hazard", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true } } },
        { delay = 60, when = { flag = "wall_stop" }, type = "spawn", wave = "d5", enemy = "en03", count = 4,
          interval = 1, path = "pth_chase" },
        { delay = 74, when = { flag = "wall_stop" }, type = "spawn", wave = "d6", enemy = "en08", count = 1,
          interval = 0, path = "pth_enter_hover_exit" },
        { when = { flag = "breach" }, type = "banner", key = "afa_l14_through",
          note = "Durchbruch: Boden läuft wieder an, die Reste ziehen durch" },
        { delay = 0.5, when = { flag = "breach" }, type = "scroll", ramp = 1.5, speed = 30 },
        { delay = 4, when = { flag = "breach" }, type = "flag", flag = "through" },
    },
}

local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L20
    Games/ArgusFinalAssault/Data/Levels/L20.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L20 = {
    schemaVersion = 1, id = "L20", chapter = 5, index = 20, backdrop = "hull", scroll = 30, duration = 600,
    complete = { kind = "boss" }, mission = { kind = "noMatrixDuring", from = "md_p4", to = "mothership_down" },
    starRatio = 0.7, bosses = 1,
    notes = [[
Argus – Final Assault – Level 20 „Ewige Verdammnis“ (Phase 9.4)

GDD §7/§8.2: Endboss – Flug über den Rumpf (backdrop = "hull", E-9-2) mit einem Anflug aus allen Gegnerarten des
Kapitels (Einflug von unten, Hangartor, Eliten), dann das Legionsmutterschiff (Data/Bosses.lua b_mothership,
E-9-5/E-9-6) in vier Phasen und Zerstörungssequenz. Abschluss: Boss besiegt. Mission: Phase 4 ohne Matrix-Fähigkeit
(noMatrixDuring von md_p4 bis zum Beginn der Zerstörungssequenz, downFlag). Zeitachse absolut (t).]],
    timeline = {
        { t = 1, type = "banner", key = "lv_20" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 12, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 16, type = "spawn", wave = "w2", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l" },
        { t = 16, type = "spawn", wave = "w2", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l",
          mirror = true },
        { t = 28, type = "spawn", wave = "w3", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 120, 0 } } },
        { t = 30, type = "spawn", wave = "w3", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 44, type = "spawn", wave = "w4", enemy = "en11", count = 1, path = "pth_elite_l" },
        { t = 44, type = "spawn", wave = "w4", enemy = "en11", count = 1, path = "pth_elite_l", mirror = true },
        { t = 48, type = "spawn", wave = "w4", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 62, type = "spawn", wave = "w5", enemy = "en03", count = 3, interval = 1, path = "pth_chase" },
        { t = 66, type = "spawn", wave = "w5", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l" },
        { t = 66, type = "spawn", wave = "w5", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l",
          mirror = true },
        { t = 70, type = "spawn", wave = "w5", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 84, type = "spawn", wave = "g1", enemy = "site_hangar", count = 1, path = "pth_hangar_l",
          flagOnKill = "g1",
          note = "Zweite Hälfte des Anflugs: Hangartor über dem Rumpf, Eliten von unten, letzte Abwehr" },
        { t = 84, type = "spawn", wave = "g1", enemy = "en06", count = 3, interval = 0.3, path = "pth_hangar_launch",
          ["repeat"] = { every = 2.5, reward = 2, untilFlag = "g1" } },
        { t = 98, type = "spawn", wave = "w6", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 112, type = "spawn", wave = "w7", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 112, type = "spawn", wave = "w7", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 118, type = "spawn", wave = "w7", enemy = "en11", count = 1, path = "pth_elite_c" },
        { t = 132, type = "spawn", wave = "w8", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 120, 0 } } },
        { t = 134, type = "spawn", wave = "w8", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l" },
        { t = 134, type = "spawn", wave = "w8", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l",
          mirror = true },
        { t = 140, type = "spawn", wave = "w8", enemy = "en06", count = 10, interval = 0.25,
          path = "pth_waypoints_zig" },
        { t = 158, type = "clearBullets", note = "Mutterschiff" },
        { t = 158, type = "banner", key = "afa_l20_warning" },
        { t = 160, type = "boss", boss = "b_mothership", downFlag = "mothership_down", flag = "mothership_gone" },
        { t = 166, type = "banner", key = "afa_l20_armor_hint" },
    },
}

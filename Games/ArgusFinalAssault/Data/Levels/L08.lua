local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L08
    Games/ArgusFinalAssault/Data/Levels/L08.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L08 = {
    schemaVersion = 1, id = "L08", chapter = 2, index = 8, scroll = 30, duration = 360, complete = { kind = "boss" },
    mission = { kind = "maxRegens", count = 2 }, starRatio = 0.7, bosses = 1,
    notes = [[
Argus – Final Assault – Level 8 „Hulgrath“ (Phase 6.5)

GDD §7: Boss 2 – Schildpylone und Hammerschläge mit Warnzone (Data/Bosses.lua b_hulgrath, E-6-3). Kurzer Anflug
über die Schmieden (Bodenplattformen, Bomber, Jäger), dann der Schmiedekoloss. Abschluss: Boss besiegt.
Mission: höchstens 2 Pylonen-Regenerationen (maxRegens). Zeitachse absolut (t).]],
    timeline = {
        { t = 1, type = "banner", key = "lv_8" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l",
          note = "Anflug über die Schmieden" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l",
          mirror = true },
        { t = 12, type = "spawn", wave = "w2", enemy = "en09", count = 1, path = "pth_ground_scroll",
          formation = { { -130, 0 }, { 130, 0 } } },
        { t = 14, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 28, type = "spawn", wave = "w3", enemy = "en04", count = 1, path = "pth_enter_hover_exit",
          formation = { { -100, 0 }, { 100, 0 } } },
        { t = 29, type = "spawn", wave = "w3", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 42, type = "spawn", wave = "w4", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 44, type = "spawn", wave = "w4", enemy = "en09", count = 1, path = "pth_ground_drift" },
        { t = 56, type = "spawn", wave = "w5", enemy = "en03", count = 4, interval = 0.8, path = "pth_chase" },
        { t = 57, type = "spawn", wave = "w5", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 68, type = "spawn", wave = "w6", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 0, 20 }, { 120, 0 } } },
        { t = 69, type = "spawn", wave = "w6", enemy = "en10", count = 1, path = "pth_support" },
        { t = 86, type = "clearBullets", note = "Bosskampf" },
        { t = 86, type = "banner", key = "afa_l08_warning" },
        { t = 88, type = "boss", boss = "b_hulgrath", flag = "hulgrath_down" },
    },
}

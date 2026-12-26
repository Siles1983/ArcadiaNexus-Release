local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L16
    Games/ArgusFinalAssault/Data/Levels/L16.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L16 = {
    schemaVersion = 1, id = "L16", chapter = 4, index = 16, scroll = 30, duration = 360, complete = { kind = "boss" },
    mission = { kind = "partsBeforeSummons", parts = { "gate_l", "gate_r" }, summons = 3 }, starRatio = 0.7, bosses = 1,
    notes = [[
Argus – Final Assault – Level 16 „Ar'gorok“ (Phase 8.4)

GDD §7: Boss 4 – Festung über die volle Breite, Tore beschwören, Kanone mit Laser (Data/Bosses.lua b_argorok,
E-8-5/E-8-6). Kurzer Anflug über die Ödnis (Jäger, Plattformen, ein Mörserschlag), dann der Belagerungskoloss.
Abschluss: Boss besiegt. Mission (E-8-7): beide Tore zerstört, bevor die 3. beschworene Welle (aus beiden Toren
zusammen) austritt (partsBeforeSummons). Zeitachse absolut (t).]],
    timeline = {
        { t = 1, type = "banner", key = "lv_16" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 12, type = "spawn", wave = "w2", enemy = "en09", count = 1, path = "pth_ground_scroll",
          formation = { { -120, 0 }, { 120, 0 } } },
        { t = 14, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 26, type = "spawn", wave = "w3", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 28, type = "hazard", wave = "w3", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true }, { d = 0.9, atPlayer = true } } },
        { t = 32, type = "spawn", wave = "w3", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 42, type = "spawn", wave = "w4", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 44, type = "spawn", wave = "w4", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 56, type = "clearBullets", note = "Bosskampf" },
        { t = 56, type = "banner", key = "afa_l16_warning" },
        { t = 58, type = "boss", boss = "b_argorok", flag = "argorok_down" },
        { t = 62, type = "banner", key = "afa_l16_gates_hint" },
    },
}

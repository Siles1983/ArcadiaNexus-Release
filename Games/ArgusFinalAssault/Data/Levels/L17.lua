local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L17
    Games/ArgusFinalAssault/Data/Levels/L17.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L17 = {
    schemaVersion = 1, id = "L17", chapter = 5, index = 17, scroll = 30, duration = 240, complete = { kind = "waves" },
    mission = { kind = "noEscape" }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 17 „Vorhut der Flotte“ (Phase 9.1)

GDD §7: Umzingelung – Formationen fliegen auch von unten ein (E-9-1: Randmarke 1 s, nur Außenbahnen, Feuer erst
über dem Schiff), dazu gemischte Eliten (en11, schwere Jäger, Abfangjäger). Wer nach oben oder zur Seite
abzieht, entkommt. Abschluss: alle Wellen. Mission: keine Gegner entkommen (noEscape). Zeitachse absolut.

Hinweise aus der früheren Datei:
- Gegnergruppe auf beiden Seiten (zweite gespiegelt).]],
    timeline = {
        { t = 1, type = "banner", key = "lv_17" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 10, type = "banner", key = "afa_l17_below_hint",
          note = "erste Formation von unten, erst links, dann rechts" },
        { t = 12, type = "spawn", wave = "w2", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l" },
        { t = 15, type = "spawn", wave = "w2", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l",
          mirror = true },
        { t = 26, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 27, type = "spawn", wave = "w3", enemy = "en01", count = 4, interval = 0.5, path = "pth_rise_cross_l" },
        { t = 38, type = "spawn", wave = "w4", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 38, type = "spawn", wave = "w4", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 46, type = "spawn", wave = "w5", enemy = "en01", count = 4, interval = 0.5, path = "pth_rise_l" },
        { t = 46, type = "spawn", wave = "w5", enemy = "en01", count = 4, interval = 0.5, path = "pth_rise_l",
          mirror = true },
        { t = 58, type = "banner", key = "afa_l17_flank", note = "Eliten von oben, Abfangjäger von unten" },
        { t = 60, type = "spawn", wave = "w6", enemy = "en11", count = 1, path = "pth_elite_l" },
        { t = 60, type = "spawn", wave = "w6", enemy = "en11", count = 1, path = "pth_elite_l", mirror = true },
        { t = 64, type = "spawn", wave = "w6", enemy = "en03", count = 2, interval = 0.8, path = "pth_rise_l" },
        { t = 64, type = "spawn", wave = "w6", enemy = "en03", count = 2, interval = 0.8, path = "pth_rise_l",
          mirror = true },
        { t = 90, type = "spawn", wave = "w7", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 92, type = "spawn", wave = "w7", enemy = "en01", count = 4, interval = 0.5, path = "pth_rise_cross_l",
          mirror = true },
        { t = 104, type = "spawn", wave = "w8", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 120, 0 } } },
        { t = 106, type = "spawn", wave = "w8", enemy = "en01", count = 4, interval = 0.5, path = "pth_rise_l" },
        { t = 106, type = "spawn", wave = "w8", enemy = "en01", count = 4, interval = 0.5, path = "pth_rise_l",
          mirror = true },
        { t = 124, type = "spawn", wave = "w9", enemy = "en11", count = 1, path = "pth_elite_c" },
        { t = 128, type = "spawn", wave = "w9", enemy = "en03", count = 2, interval = 0.8, path = "pth_rise_l" },
        { t = 128, type = "spawn", wave = "w9", enemy = "en03", count = 2, interval = 0.8, path = "pth_rise_l",
          mirror = true },
        { t = 144, type = "spawn", wave = "w10", enemy = "en06", count = 10, interval = 0.25,
          path = "pth_waypoints_zig", mirror = true },
        { t = 148, type = "spawn", wave = "w10", enemy = "en01", count = 4, interval = 0.5, path = "pth_rise_cross_l" },
        { t = 166, type = "banner", key = "afa_l17_last", note = "Schluss: Umzingelung von allen Seiten" },
        { t = 168, type = "spawn", wave = "w11", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 168, type = "spawn", wave = "w11", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 170, type = "spawn", wave = "w11", enemy = "en01", count = 5, interval = 0.5, path = "pth_rise_l" },
        { t = 170, type = "spawn", wave = "w11", enemy = "en01", count = 5, interval = 0.5, path = "pth_rise_l",
          mirror = true },
        { t = 167, type = "spawn", wave = "w11", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
    },
}

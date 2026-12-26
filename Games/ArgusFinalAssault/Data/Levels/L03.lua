local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L03
    Games/ArgusFinalAssault/Data/Levels/L03.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L03 = {
    schemaVersion = 1, id = "L03", chapter = 1, index = 3, scroll = 30, duration = 280, complete = { kind = "waves" },
    mission = { kind = "noMatrixDuring", from = "vg_start", to = "vg_down" }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 3 „Die Blockadelinie“ (Phase 4K.5)

GDD §7: Zielpriorität – Unterstützungsschiffe (en10) schirmen Jäger ab; erste Wände mit Lücke; Vorhut: Garothis
zieht über das Feld, nur seine Seitengeschütze sind angreifbar (E-4K-2: Überflüge, bis beide zerstört sind).
Abschluss: Vorhut-Geschütze zerstört + Wellen (Ereignisse nach der Vorhut warten auf das Flag vg_down).
Mission: Vorhut-Geschütze ohne Matrix-Fähigkeit zerstören (noMatrixDuring vg_start → vg_down).]],
    timeline = {
        { t = 1, type = "banner", key = "lv_3" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 5, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 14, type = "banner", key = "afa_l03_shield_hint",
          note = "Erstes Unterstützungsschiff hinter einem Jägerkeil" },
        { t = 14, type = "spawn", wave = "w2", enemy = "en01", count = 1, path = "pth_enter_hover_exit",
          formation = { { -60, 0 }, { 0, 0 }, { 60, 0 } } },
        { t = 15, type = "spawn", wave = "w2", enemy = "en10", count = 1, path = "pth_support" },
        { t = 28, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 28, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 38, type = "banner", key = "afa_l03_wall_hint", note = "Erste Wand mit Lücke" },
        { t = 38, type = "spawn", wave = "w4", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          attacks = { { at = { 0, -16 }, every = 4, pattern = "pat_wall_gap", start = 1 } } },
        { t = 48, type = "spawn", wave = "w5", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 120, 0 } } },
        { t = 49, type = "spawn", wave = "w5", enemy = "en10", count = 1, path = "pth_support" },
        { t = 62, type = "spawn", wave = "w6", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 74, type = "spawn", wave = "w6b", enemy = "en01", count = 1, path = "pth_enter_hover_exit",
          formation = { { -150, 0 }, { -50, 10 }, { 50, 10 }, { 150, 0 } } },
        { t = 75, type = "spawn", wave = "w6b", enemy = "en10", count = 1, path = "pth_support",
          formation = { { -100, 0 }, { 100, 0 } } },
        { t = 90, type = "spawn", wave = "w6c", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          attacks = { { at = { 0, -16 }, every = 4, pattern = "pat_wall_gap", start = 1 } } },
        { t = 91, type = "spawn", wave = "w6c", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 104, type = "clearBullets", note = "Vorhut: Garothis zieht über das Feld" },
        { t = 104, type = "banner", key = "afa_l03_vanguard" },
        { t = 105, type = "flag", flag = "vg_start" },
        { t = 105, type = "boss", boss = "b_garothis_vanguard", flag = "vg_down" },
        { t = 125, type = "spawn", wave = "w7", enemy = "en01", count = 4, interval = 0.7, path = "pth_side_cross" },
        { t = 145, type = "spawn", wave = "w8", enemy = "en01", count = 4, interval = 0.7, path = "pth_side_cross",
          mirror = true },
        { delay = 3, when = { flag = "vg_down" }, type = "spawn", wave = "w9", enemy = "en01", count = 1,
          path = "pth_enter_hover_exit", formation = { { -150, 0 }, { -90, 10 }, { 90, 10 }, { 150, 0 } },
          note = "Nach der Vorhut: die Linie selbst" },
        { delay = 4, when = { flag = "vg_down" }, type = "spawn", wave = "w9", enemy = "en10", count = 1,
          path = "pth_support", formation = { { -90, 0 }, { 90, 0 } } },
        { delay = 16, when = { flag = "vg_down" }, type = "spawn", wave = "w10", enemy = "en02", count = 1,
          path = "pth_enter_hover_exit",
          attacks = { { at = { 0, -16 }, every = 4, pattern = "pat_wall_gap", start = 1 } } },
        { delay = 18, when = { flag = "vg_down" }, type = "spawn", wave = "w10", enemy = "en03", count = 3,
          interval = 0.8, path = "pth_chase" },
        { delay = 30, when = { flag = "vg_down" }, type = "spawn", wave = "w11", enemy = "en02", count = 1,
          path = "pth_enter_hover_exit", formation = { { -120, 0 }, { 120, 0 } } },
        { delay = 31, when = { flag = "vg_down" }, type = "spawn", wave = "w11", enemy = "en10", count = 1,
          path = "pth_support" },
        { delay = 32, when = { flag = "vg_down" }, type = "spawn", wave = "w11", enemy = "en01", count = 4,
          interval = 0.6, path = "pth_dive_l", mirror = true },
    },
}

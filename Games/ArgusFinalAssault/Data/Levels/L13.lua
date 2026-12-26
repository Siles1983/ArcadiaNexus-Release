local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L13
    Games/ArgusFinalAssault/Data/Levels/L13.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L13 = {
    schemaVersion = 1, id = "L13", chapter = 4, index = 13, scroll = 30, duration = 230, complete = { kind = "waves" },
    mission = { kind = "noHitFrom", source = "mortar" }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 13 „Die Ödnis brennt“ (Phase 8.1)

GDD §7: Telegraphie – Mörsereinschläge mit Warnzonen, dazwischen Jäger; Konstrukte (en08) als schwere Ziele.
Die Mörser sind Zeitachsen-Ereignisse hazard (E-8-1): Warnzonen ohne Boss (FX-05, Vorwarnung ≥ Reaktionsfenster,
ein Einschlag, kein Streifer), fest oder an der Spielerposition beim Start der Vorwarnung (atPlayer); d = Versatz
je Zone (Einschlagkette). Jede Zone trägt source = "mortar". Abschluss: alle Wellen (offene Zonen gehören dazu).
Mission: kein Treffer durch Mörser (noHitFrom). Zeitachse absolut.

Hinweise aus der früheren Datei:
- Mörsersalve. zones = { { x, y, d } | { atPlayer = true, d } }.
- Einschlagkette quer über das Feld in Höhe y, von links (dir 1) oder rechts (dir -1), mit einer Lücke bei gap.]],
    timeline = {
        { t = 1, type = "banner", key = "lv_13" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 12, type = "banner", key = "afa_l13_mortar_hint", note = "erste Salve allein: drei feste Einschläge" },
        { t = 13, type = "hazard", wave = "w1", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { x = 120, y = 140 }, { x = 240, y = 220 }, { x = 360, y = 140 } } },
        { t = 17, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 19, type = "hazard", wave = "w2", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true } } },
        { t = 23, type = "hazard", wave = "w2", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true } } },
        { t = 28, type = "banner", key = "afa_l13_construct_hint", note = "erstes Konstrukt" },
        { t = 29, type = "spawn", wave = "w3", enemy = "en08", count = 1, path = "pth_enter_hover_exit" },
        { t = 33, type = "hazard", wave = "w3", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { x = 80, y = 120 }, { x = 400, y = 120 } } },
        { t = 37, type = "hazard", wave = "w3", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true } } },
        { t = 44, type = "spawn", wave = "w4", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        {
            t = 45, type = "hazard", wave = "w4", r = 44, source = "mortar", telegraph = 1.4,
            zones = {
                { x = 40, y = 150, d = 0 },
                { x = 120, y = 150, d = 0.3 },
                { x = 200, y = 150, d = 0.6 },
                { x = 280, y = 150, d = 0.9 },
                { x = 440, y = 150, d = 1.5 },
            },
        },
        { t = 50, type = "spawn", wave = "w4", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        {
            t = 55, type = "hazard", wave = "w4", r = 44, source = "mortar", telegraph = 1.4,
            zones = {
                { x = 440, y = 110, d = 0 },
                { x = 280, y = 110, d = 0.6 },
                { x = 200, y = 110, d = 0.9 },
                { x = 120, y = 110, d = 1.2 },
                { x = 40, y = 110, d = 1.5 },
            },
        },
        { t = 64, type = "spawn", wave = "w5", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig",
          note = "Jäger zwischen den Salven" },
        { t = 66, type = "hazard", wave = "w5", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true }, { d = 0.9, atPlayer = true } } },
        { t = 70, type = "spawn", wave = "w5", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 72, type = "hazard", wave = "w5", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { x = 240, y = 100 }, { x = 160, y = 180, d = 0.4 }, { x = 320, y = 180, d = 0.4 } } },
        { t = 82, type = "spawn", wave = "w6", enemy = "en08", count = 1, path = "pth_circle_mid",
          note = "zwei Konstrukte" },
        { t = 86, type = "hazard", wave = "w6", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true } } },
        {
            t = 91, type = "hazard", wave = "w6", r = 44, source = "mortar", telegraph = 1.4,
            zones = {
                { x = 40, y = 140, d = 0 },
                { x = 120, y = 140, d = 0.3 },
                { x = 280, y = 140, d = 0.9 },
                { x = 360, y = 140, d = 1.2 },
                { x = 440, y = 140, d = 1.5 },
            },
        },
        { t = 97, type = "hazard", wave = "w6", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true }, { d = 0.9, atPlayer = true } } },
        { t = 104, type = "spawn", wave = "w7", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 106, type = "spawn", wave = "w7", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 108, type = "hazard", wave = "w7", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { x = 100, y = 200 }, { x = 380, y = 200 }, { x = 240, y = 80, d = 0.6 } } },
        {
            t = 114, type = "hazard", wave = "w7", r = 44, source = "mortar", telegraph = 1.4,
            zones = {
                { x = 440, y = 120, d = 0 },
                { x = 360, y = 120, d = 0.3 },
                { x = 280, y = 120, d = 0.6 },
                { x = 120, y = 120, d = 1.2 },
                { x = 40, y = 120, d = 1.5 },
            },
        },
        { t = 124, type = "banner", key = "afa_l13_barrage", note = "Feuerwalze: Ketten von beiden Seiten" },
        {
            t = 126, type = "hazard", wave = "w8", r = 44, source = "mortar", telegraph = 1.4,
            zones = {
                { x = 40, y = 180, d = 0 },
                { x = 120, y = 180, d = 0.3 },
                { x = 200, y = 180, d = 0.6 },
                { x = 360, y = 180, d = 1.2 },
                { x = 440, y = 180, d = 1.5 },
            },
        },
        {
            t = 128.5, type = "hazard", wave = "w8", r = 44, source = "mortar", telegraph = 1.4,
            zones = {
                { x = 440, y = 100, d = 0 },
                { x = 360, y = 100, d = 0.3 },
                { x = 200, y = 100, d = 0.9 },
                { x = 120, y = 100, d = 1.2 },
                { x = 40, y = 100, d = 1.5 },
            },
        },
        { t = 130, type = "spawn", wave = "w8", enemy = "en06", count = 12, interval = 0.25, path = "pth_waypoints_zig",
          mirror = true },
        { t = 134, type = "hazard", wave = "w8", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true } } },
        { t = 144, type = "spawn", wave = "w9", enemy = "en03", count = 4, interval = 1, path = "pth_chase" },
        { t = 146, type = "spawn", wave = "w9", enemy = "en08", count = 1, path = "pth_enter_hover_exit" },
        { t = 150, type = "hazard", wave = "w9", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true }, { d = 0.9, atPlayer = true }, { d = 1.8, atPlayer = true } } },
        {
            t = 157, type = "hazard", wave = "w9", r = 44, source = "mortar", telegraph = 1.4,
            zones = {
                { x = 40, y = 140, d = 0 },
                { x = 120, y = 140, d = 0.3 },
                { x = 200, y = 140, d = 0.6 },
                { x = 280, y = 140, d = 0.9 },
                { x = 360, y = 140, d = 1.2 },
            },
        },
        { t = 168, type = "banner", key = "afa_l13_last",
          note = "Schluss: Konstrukte links und rechts, Salven dazwischen" },
        { t = 170, type = "spawn", wave = "w10", enemy = "en08", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 120, 0 } } },
        { t = 174, type = "hazard", wave = "w10", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { x = 240, y = 160 }, { x = 120, y = 100, d = 0.5 }, { x = 360, y = 100, d = 0.5 } } },
        { t = 179, type = "hazard", wave = "w10", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true } } },
        {
            t = 184, type = "hazard", wave = "w10", r = 44, source = "mortar", telegraph = 1.4,
            zones = {
                { x = 360, y = 120, d = 0.3 },
                { x = 280, y = 120, d = 0.6 },
                { x = 200, y = 120, d = 0.9 },
                { x = 120, y = 120, d = 1.2 },
                { x = 40, y = 120, d = 1.5 },
            },
        },
        { t = 186, type = "spawn", wave = "w10", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 186, type = "spawn", wave = "w10", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 190, type = "hazard", wave = "w10", r = 44, source = "mortar", telegraph = 1.4,
          zones = { { atPlayer = true }, { d = 0.9, atPlayer = true } } },
    },
}

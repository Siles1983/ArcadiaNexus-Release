local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L15
    Games/ArgusFinalAssault/Data/Levels/L15.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L15 = {
    schemaVersion = 1, id = "L15", chapter = 4, index = 15, scroll = 30, duration = 120, complete = { kind = "time" },
    mission = { kind = "maxHits", count = 2 }, starRatio = 0.7, reserve = false, waveHold = false,
    notes = [[
Argus – Final Assault – Level 15 „Überlebenskorridor“ (Phase 8.3)

GDD §7: Ausdauer – 120 s in dichter werdenden Mustern, unzerstörbare Konstrukte als Emitter. Emitter sind en08 in
der Variante emitter (E-8-4): Treffer zeigen Funken ohne Schaden, 0 Punkte, keine Drops, Berührung = Treffer; sie
sinken ins obere Feld, feuern und ziehen nach oben ab (pth_emitter_*). Vier Abschnitte zu je etwa 30 s, jeder
dichter: Drehgeschütze → Ringe → Spiralen → alles zusammen. Dazwischen Jäger als Punkteziele. Abschluss: Zeit
abgelaufen (time, duration 120). Mission: höchstens 2 Treffer (maxHits). Zeitachse absolut.]],
    timeline = {
        { t = 1, type = "banner", key = "lv_15" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 6, type = "banner", key = "afa_l15_emitter_hint", note = "1: zwei Drehgeschütze" },
        { t = 7, type = "spawn", wave = "e1", enemy = "en08", variant = "emitter", count = 1,
          path = "pth_emitter_short", formation = { { -150, 0 }, { 150, 0 } },
          attacks = { { at = { 0, 0 }, every = 3, pattern = "pat_turret", start = 1 } } },
        { t = 14, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 22, type = "spawn", wave = "w3", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 34, type = "spawn", wave = "e2", enemy = "en08", variant = "emitter", count = 1,
          path = "pth_emitter_short", formation = { { 0, 0 } },
          attacks = { { at = { 0, 0 }, every = 5, pattern = "pat_ring16_slow", start = 1.5 } },
          note = "2: Ringe in der Mitte, Geschütze außen" },
        { t = 36, type = "spawn", wave = "e2", enemy = "en08", variant = "emitter", count = 1,
          path = "pth_emitter_short", formation = { { -170, -20 }, { 170, -20 } },
          attacks = { { at = { 0, 0 }, every = 3, pattern = "pat_turret", start = 1 } } },
        { t = 40, type = "spawn", wave = "w4", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 50, type = "spawn", wave = "w5", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 62, type = "banner", key = "afa_l15_denser", note = "3: Spiralen" },
        { t = 63, type = "spawn", wave = "e3", enemy = "en08", variant = "emitter", count = 1,
          path = "pth_emitter_long", formation = { { -120, 0 }, { 120, 0 } },
          attacks = { { at = { 0, 0 }, every = 6, pattern = "pat_spiral3", start = 1.5 } } },
        { t = 68, type = "spawn", wave = "w6", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 78, type = "spawn", wave = "w7", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 88, type = "banner", key = "afa_l15_last", note = "4: alles zusammen bis zum Ende" },
        {
            t = 89, type = "spawn", wave = "e4", enemy = "en08", variant = "emitter", count = 1,
            path = "pth_emitter_long", formation = { { 0, 20 } },
            attacks = {
                { at = { 0, 0 }, every = 6, pattern = "pat_dspiral", start = 2 },
                { at = { 0, 0 }, every = 6, pattern = "pat_turret", start = 4 },
            },
        },
        { t = 92, type = "spawn", wave = "w8", enemy = "en06", count = 12, interval = 0.25, path = "pth_waypoints_zig",
          mirror = true },
        { t = 102, type = "spawn", wave = "w9", enemy = "en03", count = 4, interval = 1, path = "pth_chase" },
        { t = 110, type = "spawn", wave = "w10", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
    },
}

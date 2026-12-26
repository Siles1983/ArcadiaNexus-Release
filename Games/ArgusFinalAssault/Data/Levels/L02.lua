local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L02
    Games/ArgusFinalAssault/Data/Levels/L02.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L02 = {
    schemaVersion = 1, id = "L02", chapter = 1, index = 2, scroll = 30, duration = 230, complete = { kind = "waves" },
    mission = { kind = "minesCleared", enemy = "en07" }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 2 „Trümmerfeld“ (Phase 4K.5)

GDD §7: Deckung – zerstörbare Asteroiden fangen Gegnerfeuer ab, Minen zwischen den Brocken, Seiteneinflug.
Mission: alle 6 Minen vor der Explosion zerstören (E-4K-5: immer 6, drei Paare). Abschluss: alle Wellen.
Zeitachse absolut (t), damit die Dauer nicht vom Abschusstempo abhängt. Format: Umsetzungsvertrag §7.7.

Hinweise aus der früheren Datei:
- Minen zünden erst 5 s nach dem Spawn (Normal; × Reaktionsfaktor): ≥ 3 s scharf im Feld (GDD §8.1), sonst ist die
  Mission „alle Minen vor der Explosion“ nicht fair erfüllbar. Paare kommen versetzt.]],
    timeline = {
        { t = 1, type = "banner", key = "lv_2" },
        { t = 2, type = "obstacle",
          items = { { kind = "asteroid_l", x = 120, dy = 0 }, { kind = "asteroid_m", x = 360, dy = 40 } } },
        { t = 4, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 4, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 9, type = "banner", key = "afa_l02_cover_hint" },
        { t = 14, type = "spawn", wave = "w2", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 15, type = "spawn", wave = "w2", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        {
            t = 20, type = "obstacle",
            items = {
                { kind = "asteroid_s", x = 60, dy = 0 },
                { kind = "asteroid_m", x = 240, dy = 30 },
                { kind = "asteroid_s", x = 420, dy = 60 },
            },
        },
        { t = 24, type = "banner", key = "afa_l02_mine_hint", note = "Minenpaar 1" },
        { t = 24, type = "spawn", wave = "m1", enemy = "en07", count = 1, path = "pth_ground",
          formation = { { -110, 0 } }, attacks = { { at = { 0, 0 }, pattern = "pat_ring12", start = 5 } } },
        { t = 25.5, type = "spawn", wave = "m1", enemy = "en07", count = 1, path = "pth_ground",
          formation = { { 110, 0 } }, attacks = { { at = { 0, 0 }, pattern = "pat_ring12", start = 5 } } },
        { t = 30, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 30, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 40, type = "obstacle", items = { { kind = "asteroid_l", x = 240, dy = 0 } } },
        { t = 44, type = "spawn", wave = "w4", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 47, type = "spawn", wave = "w4", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross",
          mirror = true },
        { t = 52, type = "spawn", wave = "m2", enemy = "en07", count = 1, path = "pth_ground",
          formation = { { -70, 0 } }, attacks = { { at = { 0, 0 }, pattern = "pat_ring12", start = 5 } },
          note = "Minenpaar 2: hinter dem großen Brocken" },
        { t = 53.5, type = "spawn", wave = "m2", enemy = "en07", count = 1, path = "pth_ground",
          formation = { { 70, 0 } }, attacks = { { at = { 0, 0 }, pattern = "pat_ring12", start = 5 } } },
        { t = 60, type = "spawn", wave = "w5", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        {
            t = 70, type = "obstacle",
            items = {
                { kind = "asteroid_m", x = 100, dy = 0 },
                { kind = "asteroid_m", x = 380, dy = 20 },
                { kind = "asteroid_s", x = 240, dy = 70 },
            },
        },
        { t = 72, type = "spawn", wave = "w6", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -110, 0 }, { 110, 0 } } },
        { t = 84, type = "spawn", wave = "w7", enemy = "en03", count = 4, interval = 1, path = "pth_chase" },
        { t = 92, type = "obstacle",
          items = { { kind = "asteroid_s", x = 160, dy = 0 }, { kind = "asteroid_s", x = 320, dy = 40 } },
          note = "Minenpaar 3: zwischen den Brocken, versetzt" },
        { t = 96, type = "spawn", wave = "m3", enemy = "en07", count = 1, path = "pth_ground",
          formation = { { -150, 0 } }, attacks = { { at = { 0, 0 }, pattern = "pat_ring12", start = 5 } } },
        { t = 97.5, type = "spawn", wave = "m3", enemy = "en07", count = 1, path = "pth_ground",
          formation = { { 150, 40 } }, attacks = { { at = { 0, 0 }, pattern = "pat_ring12", start = 5 } } },
        { t = 102, type = "spawn", wave = "w8", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_l" },
        { t = 102, type = "spawn", wave = "w8", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_l",
          mirror = true },
        { t = 114, type = "obstacle",
          items = { { kind = "asteroid_l", x = 90, dy = 0 }, { kind = "asteroid_l", x = 390, dy = 50 } } },
        { t = 118, type = "spawn", wave = "w9", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 118, type = "spawn", wave = "w9", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -120, 0 }, { -60, 0 }, { 0, 0 }, { 60, 0 }, { 120, 0 } } },
        { t = 130, type = "spawn", wave = "w10", enemy = "en06", count = 12, interval = 0.25,
          path = "pth_waypoints_zig", mirror = true },
        { t = 142, type = "spawn", wave = "w11", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 142, type = "spawn", wave = "w11", enemy = "en02", count = 1, path = "pth_circle_mid" },
        {
            t = 156, type = "obstacle",
            items = {
                { kind = "asteroid_m", x = 80, dy = 0 },
                { kind = "asteroid_s", x = 200, dy = 30 },
                { kind = "asteroid_s", x = 280, dy = 30 },
                { kind = "asteroid_m", x = 400, dy = 0 },
            },
            note = "Schlussphase: schwere Jäger hinter einem letzten Trümmerschwarm, dann zwei Abschlusswellen",
        },
        { t = 160, type = "spawn", wave = "w12", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 0, 20 }, { 120, 0 } } },
        { t = 162, type = "spawn", wave = "w12", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 162, type = "spawn", wave = "w12", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l",
          mirror = true },
        { t = 176, type = "obstacle",
          items = { { kind = "asteroid_s", x = 140, dy = 0 }, { kind = "asteroid_m", x = 300, dy = 30 } } },
        { t = 178, type = "spawn", wave = "w13", enemy = "en01", count = 6, interval = 0.5, path = "pth_side_cross" },
        { t = 180, type = "spawn", wave = "w13", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 192, type = "spawn", wave = "w14", enemy = "en02", count = 1, path = "pth_circle_mid" },
        { t = 192, type = "spawn", wave = "w14", enemy = "en01", count = 5, interval = 0.6, path = "pth_side_l" },
        { t = 192, type = "spawn", wave = "w14", enemy = "en01", count = 5, interval = 0.6, path = "pth_side_l",
          mirror = true },
    },
}

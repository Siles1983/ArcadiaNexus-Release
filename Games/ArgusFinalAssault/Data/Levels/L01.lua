local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L01
    Games/ArgusFinalAssault/Data/Levels/L01.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L01 = {
    schemaVersion = 1, id = "L01", chapter = 1, index = 1, scroll = 30, duration = 260, complete = { kind = "waves" },
    mission = { kind = "noHullHit" }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 1 „Durchbruch im Orbit“ (Phase 1a: repräsentatives Prototyplevel)

GDD §7: Einführung, sichere Wellen, Präzisionsflug an einer langsamen Kreisexplosion am Ende.
Format: Umsetzungsvertrag §7.7. Zeitachse in Simulationssekunden; t = absolut, after = Welle geräumt (+ delay).
Welle = alle Spawn-Ereignisse mit gleicher wave-ID. Inhalte sind Startwerte für den Prototyp, keine
abgenommene Leveldramaturgie (Phase 6). Phase 4K.6 (E-4K-9): Mittelteil w7–w13 mit festen Zeiten, Finale bei
t = 162 s; Einleitung w1–w5 bleibt (die Validator-Tests verweisen auf ihre Ereignisnummern).

Hinweise aus der früheren Datei:
- Formation „Keil“: { -40, 0 }, { 0, 20 }, { 40, 0 } (Versatz je Gegner zum Spawnpunkt).]],
    timeline = {
        { t = 1, type = "banner", key = "afa_l01_title" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l",
          mirror = true },
        { after = "w1", delay = 1.5, type = "spawn", wave = "w2", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -120, 0 }, { -60, 0 }, { 0, 0 }, { 60, 0 }, { 120, 0 } } },
        { after = "w2", delay = 1, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 0.8,
          path = "pth_sine_down" },
        { after = "w2", delay = 1, type = "spawn", wave = "w3", enemy = "en01", count = 1,
          path = "pth_enter_hover_exit", formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { after = "w3", delay = 1.5, type = "spawn", wave = "w4", enemy = "en06", count = 10, interval = 0.25,
          path = "pth_waypoints_zig" },
        { after = "w4", delay = 1, type = "spawn", wave = "w5", enemy = "en02", count = 1,
          path = "pth_enter_hover_exit" },
        { after = "w4", delay = 1, type = "spawn", wave = "w5", enemy = "en01", count = 3, interval = 0.7,
          path = "pth_dive_l", mirror = true },
        { t = 50, type = "spawn", wave = "w7", enemy = "en01", count = 5, interval = 0.6, path = "pth_sine_down",
          note = "Mittelteil (E-4K-9, Phase 4K.6): feste Zeiten, damit L1 auch bei schnellem Abschuss etwa 3 min dauert. Nur bekannte Elemente (leichte/schwere Jäger, Abfangjäger, Drohnen), Dichte steigt langsam." },
        { t = 50, type = "spawn", wave = "w7", enemy = "en01", count = 5, interval = 0.6, path = "pth_sine_down",
          mirror = true },
        { t = 64, type = "spawn", wave = "w8", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -120, 0 }, { -60, 0 }, { 0, 0 }, { 60, 0 }, { 120, 0 } } },
        { t = 66, type = "spawn", wave = "w8", enemy = "en03", count = 2, interval = 1, path = "pth_chase" },
        { t = 80, type = "spawn", wave = "w9", enemy = "en06", count = 12, interval = 0.25, path = "pth_waypoints_zig",
          mirror = true },
        { t = 94, type = "spawn", wave = "w10", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -100, 0 }, { 100, 0 } } },
        { t = 95, type = "spawn", wave = "w10", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 110, type = "spawn", wave = "w11", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 110, type = "spawn", wave = "w11", enemy = "en01", count = 1, path = "pth_enter_hover_exit",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 126, type = "spawn", wave = "w12", enemy = "en01", count = 6, interval = 0.5, path = "pth_dive_l" },
        { t = 126, type = "spawn", wave = "w12", enemy = "en01", count = 6, interval = 0.5, path = "pth_dive_l",
          mirror = true },
        { t = 142, type = "spawn", wave = "w13", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 143, type = "spawn", wave = "w13", enemy = "en06", count = 10, interval = 0.25,
          path = "pth_waypoints_zig" },
        { t = 158, type = "banner", key = "afa_l01_focus_hint" },
        { t = 162, type = "spawn", wave = "w6", enemy = "en02", count = 1, path = "pth_circle_mid",
          attacks = { { at = { 0, 0 }, every = 3, pattern = "pat_ring16_slow", start = 1.5 } }, grazeBudget = 150,
          note = "Finale: langsame Kreisexplosion zum Üben des Präzisionsflugs" },
    },
}

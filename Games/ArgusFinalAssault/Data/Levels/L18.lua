local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L18
    Games/ArgusFinalAssault/Data/Levels/L18.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L18 = {
    schemaVersion = 1, id = "L18", chapter = 5, index = 18, backdrop = "hull", scroll = 30, duration = 240,
    complete = { kind = "waves" }, mission = { kind = "firstOpenKill" }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 18 „Die Hangardecks“ (Phase 9.2)

GDD §7: Quelle versiegen lassen – Flug über den Rumpf des Mutterschiffs (backdrop = "hull", E-9-2). Hangartore
(Ortsobjekt site_hangar, E-9-3) scrollen mit dem Boden heran: 4 s geschlossen (versiegelt), 6 s offen (verwundbar,
Drohnenstrom über repeat, nur bei offenem Tor), bis sie zerstört sind (flagOnKill beendet den Strom). Vier Tore, dazu
Luftwellen. Abschluss: alle Wellen (die Tore zählen mit). Mission: jedes Tor fällt in seinem ersten offenen Fenster.

Hinweise aus der früheren Datei:
- Gegnergruppe auf beiden Seiten (zweite gespiegelt).
- Hangartor mit seinem Drohnenstrom (3 Drohnen alle 2,5 s offener Zeit, 2 Gruppen belohnt).]],
    timeline = {
        { t = 1, type = "banner", key = "lv_18" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 14, type = "banner", key = "afa_l18_gate_hint", note = "erstes Tor links" },
        { t = 16, type = "spawn", wave = "g1", enemy = "site_hangar", count = 1, path = "pth_hangar_l",
          flagOnKill = "g1" },
        { t = 16, type = "spawn", wave = "g1", enemy = "en06", count = 3, interval = 0.3, path = "pth_hangar_launch",
          ["repeat"] = { every = 2.5, reward = 2, untilFlag = "g1" } },
        { t = 30, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 46, type = "spawn", wave = "g2", enemy = "site_hangar", count = 1, path = "pth_hangar_l", mirror = true,
          flagOnKill = "g2", note = "zweites Tor rechts, schwere Jäger als Deckung" },
        { t = 46, type = "spawn", wave = "g2", enemy = "en06", count = 3, interval = 0.3, path = "pth_hangar_launch",
          mirror = true, ["repeat"] = { every = 2.5, reward = 2, untilFlag = "g2" } },
        { t = 50, type = "spawn", wave = "g2", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 66, type = "spawn", wave = "w3", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 72, type = "spawn", wave = "w3", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l" },
        { t = 72, type = "spawn", wave = "w3", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l",
          mirror = true },
        { t = 92, type = "banner", key = "afa_l18_twin", note = "zwei Tore zugleich" },
        { t = 96, type = "spawn", wave = "g3", enemy = "site_hangar", count = 1, path = "pth_hangar_l",
          flagOnKill = "g3" },
        { t = 96, type = "spawn", wave = "g3", enemy = "en06", count = 3, interval = 0.3, path = "pth_hangar_launch",
          ["repeat"] = { every = 2.5, reward = 2, untilFlag = "g3" } },
        { t = 102, type = "spawn", wave = "g4", enemy = "site_hangar", count = 1, path = "pth_hangar_l", mirror = true,
          flagOnKill = "g4" },
        { t = 102, type = "spawn", wave = "g4", enemy = "en06", count = 3, interval = 0.3, path = "pth_hangar_launch",
          mirror = true, ["repeat"] = { every = 2.5, reward = 2, untilFlag = "g4" } },
        { t = 120, type = "spawn", wave = "w4", enemy = "en03", count = 3, interval = 1, path = "pth_chase" },
        { t = 124, type = "spawn", wave = "w4", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 120, 0 } } },
        { t = 146, type = "banner", key = "afa_l18_last", note = "Schluss: Abwehr aus der Luft" },
        { t = 148, type = "spawn", wave = "w5", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 148, type = "spawn", wave = "w5", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 152, type = "spawn", wave = "w5", enemy = "en06", count = 10, interval = 0.25,
          path = "pth_waypoints_zig" },
        { t = 160, type = "spawn", wave = "w5", enemy = "en11", count = 1, path = "pth_elite_c" },
        { t = 164, type = "spawn", wave = "w5", enemy = "en03", count = 2, interval = 0.8, path = "pth_rise_l" },
        { t = 164, type = "spawn", wave = "w5", enemy = "en03", count = 2, interval = 0.8, path = "pth_rise_l",
          mirror = true },
    },
}

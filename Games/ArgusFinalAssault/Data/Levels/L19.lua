local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L19
    Games/ArgusFinalAssault/Data/Levels/L19.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L19 = {
    schemaVersion = 1, id = "L19", chapter = 5, index = 19, scroll = 30, duration = 300, complete = { kind = "waves" },
    mission = { kind = "noRevive" }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 19 „Kommandantenduell“ (Phase 9.3)

GDD §7: Paar-Mechanik – nach einem Anflug mit Eliten zwei Eredar-Kommandanten (en11, Variante commander, 1 800 LP
Normal) als Doppel-Zwischenboss. Fällt einer, muss der andere binnen revive.within s fallen (Leicht 8, Normal 5,
Schwer 4), sonst kehrt der Gefallene nach der Marke (1 s) mit 50 % LP zurück (E-9-4). Lebensanzeige über den
Boss-Balken (bar). Abschluss: alle Wellen. Mission: keine Wiederbelebung auslösen (noRevive).

Hinweise aus der früheren Datei:
- Gegnergruppe auf beiden Seiten (zweite gespiegelt).]],
    timeline = {
        { t = 1, type = "banner", key = "lv_19" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          note = "Anflug: Leibwachen und Eliten" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 12, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 12, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 24, type = "spawn", wave = "w3", enemy = "en11", count = 1, path = "pth_elite_c" },
        { t = 26, type = "spawn", wave = "w3", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 48, type = "spawn", wave = "w4", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -120, 0 }, { 120, 0 } } },
        { t = 50, type = "spawn", wave = "w4", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l" },
        { t = 50, type = "spawn", wave = "w4", enemy = "en01", count = 3, interval = 0.5, path = "pth_rise_l",
          mirror = true },
        { t = 66, type = "spawn", wave = "w5", enemy = "en11", count = 1, path = "pth_elite_l" },
        { t = 66, type = "spawn", wave = "w5", enemy = "en11", count = 1, path = "pth_elite_l", mirror = true },
        { t = 72, type = "spawn", wave = "w5", enemy = "en06", count = 10, interval = 0.25, path = "pth_waypoints_zig" },
        { after = "w5", delay = 2, type = "banner", key = "afa_l19_warning",
          note = "Duell: Feld räumen, dann das Kommandantenpaar" },
        { after = "w5", delay = 4, type = "clearBullets" },
        { after = "w5", delay = 5, type = "banner", key = "afa_l19_revive_hint" },
        { after = "w5", delay = 6, type = "spawn", wave = "cmd", enemy = "en11", variant = "commander", count = 1,
          path = "pth_commander_l", pair = "cmd", bar = "afa_l19_commanders",
          revive = { warn = 1, within = { easy = 8, normal = 5, hard = 4 } } },
        { after = "w5", delay = 6, type = "spawn", wave = "cmd", enemy = "en11", variant = "commander", count = 1,
          path = "pth_commander_l", mirror = true, pair = "cmd", bar = "afa_l19_commanders",
          revive = { warn = 1, within = { easy = 8, normal = 5, hard = 4 } } },
    },
}

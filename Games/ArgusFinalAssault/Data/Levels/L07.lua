local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level L07
    Games/ArgusFinalAssault/Data/Levels/L07.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.L07 = {
    schemaVersion = 1, id = "L07", chapter = 2, index = 7, scroll = 30, duration = 240, complete = { kind = "waves" },
    mission = { kind = "killWithin", seconds = 20 }, starRatio = 0.7,
    notes = [[
Argus – Final Assault – Level 7 „Teufelsportale“ (Phase 6.4)

GDD §7: Ursache bekämpfen – Portalwirker (en10, Variante caster, flagOnKill) öffnen Portale (Effekt FX-08),
aus denen Gruppen kommen (Zeitachse repeat), bis der Wirker fällt. Je Wirker 3 belohnte Gruppen (E-6-6).
Abschluss: alle Wellen (also alle Wirker weg). Mission: jeden Wirker binnen 20 s nach Portalöffnung zerstören.
Ein Wirker zieht nach etwa 40 s ab (Portal schließt, Mission verfehlt). Zeitachse absolut (t); ein Wirker
trägt mehr Panzerung als ein Unterstützungsschiff (Variante caster, hp 480).

Hinweise aus der früheren Datei:
- Wirker und sein Portal: Wirker spawnt mit dem Auslöser, das Portal öffnet open s später.]],
    timeline = {
        { t = 1, type = "banner", key = "lv_7" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l" },
        { t = 3, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_side_l",
          mirror = true },
        { t = 14, type = "banner", key = "afa_l07_portal_hint", note = "erster Wirker allein" },
        { t = 14, type = "spawn", wave = "c1", enemy = "en10", variant = "caster", count = 1, path = "pth_caster_mid",
          flagOnKill = "c1" },
        { t = 15.5, type = "spawn", wave = "c1", enemy = "en01", count = 3, interval = 0.5, path = "pth_portal_drop",
          ["repeat"] = { every = 6, reward = 3, untilFlag = "c1" } },
        { t = 44, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
        { t = 44, type = "spawn", wave = "w2", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down",
          mirror = true },
        { t = 48, type = "spawn", wave = "w2", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 60, type = "spawn", wave = "c2", enemy = "en10", variant = "caster", count = 1, path = "pth_caster_l",
          flagOnKill = "c2", note = "Wirker links, schnelle Jäger aus dem Portal, Bomber als Deckung" },
        { t = 61.5, type = "spawn", wave = "c2", enemy = "en06", count = 4, interval = 0.5, path = "pth_portal_swoop",
          ["repeat"] = { every = 6, reward = 3, untilFlag = "c2" } },
        { t = 66, type = "spawn", wave = "c2", enemy = "en02", count = 1, path = "pth_enter_hover_exit" },
        { t = 92, type = "spawn", wave = "w3", enemy = "en01", count = 5, interval = 0.5, path = "pth_side_cross" },
        { t = 94, type = "spawn", wave = "w3", enemy = "en03", count = 3, interval = 1, path = "pth_chase" },
        { t = 108, type = "spawn", wave = "c3", enemy = "en10", variant = "caster", count = 1, path = "pth_caster_l",
          mirror = true, flagOnKill = "c3", note = "Wirker rechts hinter einer Formation" },
        { t = 109.5, type = "spawn", wave = "c3", enemy = "en01", count = 3, interval = 0.5, path = "pth_portal_drop",
          mirror = true, ["repeat"] = { every = 6, reward = 3, untilFlag = "c3" } },
        { t = 110, type = "spawn", wave = "c3", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -40, 0 }, { 0, 20 }, { 40, 0 } } },
        { t = 140, type = "spawn", wave = "w4", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l" },
        { t = 141, type = "spawn", wave = "w4", enemy = "en06", count = 8, interval = 0.25, path = "pth_waypoints_zig" },
        { t = 156, type = "banner", key = "afa_l07_last", note = "zwei Wirker zugleich" },
        { t = 156, type = "spawn", wave = "c4", enemy = "en10", variant = "caster", count = 1, path = "pth_caster_l",
          flagOnKill = "c4" },
        { t = 156, type = "spawn", wave = "c5", enemy = "en10", variant = "caster", count = 1, path = "pth_caster_l",
          mirror = true, flagOnKill = "c5" },
        { t = 157.5, type = "spawn", wave = "c4", enemy = "en01", count = 3, interval = 0.5, path = "pth_portal_drop",
          ["repeat"] = { every = 7, reward = 3, untilFlag = "c4" } },
        { t = 157.5, type = "spawn", wave = "c5", enemy = "en06", count = 3, interval = 0.5, path = "pth_portal_swoop",
          mirror = true, ["repeat"] = { every = 7, reward = 3, untilFlag = "c5" } },
        { t = 190, type = "spawn", wave = "w5", enemy = "en02", count = 1, path = "pth_enter_hover_exit",
          formation = { { -110, 0 }, { 110, 0 } } },
        { t = 192, type = "spawn", wave = "w5", enemy = "en03", count = 3, interval = 0.8, path = "pth_sine_down" },
    },
}

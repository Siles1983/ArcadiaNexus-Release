local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Level T01
    Games/ArgusFinalAssault/Data/Levels/T01.lua

    Kanonische Form (Phase 5, E-11-1): reine Daten, geschrieben vom Export des Argus-Editors (Dev-Addon).
    Beschreibung im Feld notes, Anmerkungen zu einzelnen Ereignissen im Feld note; das Spiel ignoriert beide.
    Änderungen im Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_roundtrip).
]]

local Data = ArcadiaNexus.AFA_Data
Data.Levels = Data.Levels or {}

Data.Levels.T01 = {
    schemaVersion = 1, id = "T01", chapter = 1, index = 0, scroll = 30, duration = 240, complete = { kind = "waves" },
    starRatio = 0.7,
    notes = [[
Argus – Final Assault – Testlevel T01 (Phase 1b: technischer Prototyp)

Roadmap Phase 1b: Wellen mit EN-01…03 und den Grundmustern Fächer, Ring und Spirale, damit Eingabe, Renderer,
Pools und Leistung ingame geprüft werden können. Kein Kampagnenlevel: index = 0, keine Mission, keine Sterne.]],
    timeline = {
        { t = 1, type = "banner", key = "afa_t01_title" },
        { t = 2.5, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l",
          attacks = { { at = { 0, -10 }, every = 2, pattern = "pat_fan3", start = 0.8 } },
          note = "Welle 1: Jäger im Sturzflug mit Fächer" },
        { t = 2.5, type = "spawn", wave = "w1", enemy = "en01", count = 4, interval = 0.6, path = "pth_dive_l",
          mirror = true, attacks = { { at = { 0, -10 }, every = 2, pattern = "pat_fan3", start = 0.8 } } },
        { after = "w1", delay = 1.5, type = "spawn", wave = "w2", enemy = "en02", count = 2, interval = 1.2,
          path = "pth_enter_hover_exit",
          attacks = { { at = { 0, 0 }, every = 1.6, pattern = "pat_ring12", start = 1 } },
          note = "Welle 2: schwere Jäger mit Ring" },
        { after = "w2", delay = 1.5, type = "spawn", wave = "w3", enemy = "en03", count = 1, path = "pth_circle_mid",
          attacks = { { at = { 0, 0 }, every = 4.5, pattern = "pat_spiral3", start = 1 } },
          note = "Welle 3: Abfangjäger mit Spirale über einer Jägerreihe" },
        { after = "w2", delay = 2.5, type = "spawn", wave = "w3", enemy = "en01", count = 1, path = "pth_straight_down",
          formation = { { -120, 0 }, { -60, 0 }, { 0, 0 }, { 60, 0 }, { 120, 0 } } },
        { after = "w3", delay = 1.5, type = "banner", key = "afa_t01_mixed",
          note = "Welle 4: alles gemischt (Last für die Messung)" },
        { after = "w3", delay = 2, type = "spawn", wave = "w4", enemy = "en02", count = 1, path = "pth_circle_mid",
          attacks = { { at = { 0, 0 }, every = 3, pattern = "pat_ring16_slow", start = 1.5 } } },
        { after = "w3", delay = 2.5, type = "spawn", wave = "w4", enemy = "en03", count = 3, interval = 0.8,
          path = "pth_sine_down" },
        { after = "w3", delay = 3, type = "spawn", wave = "w4", enemy = "en01", count = 4, interval = 0.7,
          path = "pth_dive_l", mirror = true },
    },
}

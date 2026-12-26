local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Angriffsmuster
    Games/ArgusFinalAssault/Data/Patterns.lua

    Kanonische Form (Phase 5, 11.7): reine Daten, geschrieben vom Export des Muster-Editors (Dev-Addon, Argus-Editor).
    Format: Umsetzungsvertrag §7.3. Winkel in Grad, 0 = nach oben (+y), positiv im Uhrzeigersinn, 180 = nach unten.
    Jeder Zahlenwert darf { easy = …, normal = …, hard = … } sein. Danach wirken die Faktoren aus Difficulty
    (Anzahl, Geschwindigkeit, Intervall), außer das Muster nennt die Größe in fixed.
    Arten: single, fan, ring, multi, wall, aimed, spiral, doubleSpiral, turret, seq, par.
    Gemeinsam: bullet, speed, rep, every, rotate, behavior, variants, fixed, jitter (Grad, Streuung per
    deterministischem Zufall der Sitzung). Beschreibung im Feld note; das Spiel ignoriert es.
    Änderungen im Muster-Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_patterns).
]]

local Data = ArcadiaNexus.AFA_Data

Data.Patterns = {
    pat_accel_fan = { kind = "fan", bullet = "shard", speed = 40, count = 7, arc = 90, angle = 180,
      behavior = { kind = "accel", accel = 120, maxSpeed = 200 }, note = "Wände und verzögerte Projektile" },
    pat_aim1 = { kind = "single", bullet = "orb_s", speed = 120, aimed = true, jitter = 3,
      note = "Einzel- und gezielte Schüsse" },
    pat_aim3 = { kind = "aimed", bullet = "orb_s", speed = 130, count = 3, interval = 0.18,
      note = "Einzel- und gezielte Schüsse" },
    pat_anom_delay = { kind = "ring", bullet = "star", speed = 70, count = 12, rep = 4, every = 1.6, rotate = 15,
      behavior = { kind = "stopAim", stopAt = 0.7, wait = 0.6, speed2 = 140 },
      note = "Anomalien (7.2, L10): Umgebungs-Emitter ohne Gegner – verzögerte Ringe und Teilungsprojektile" },
    pat_anom_split = { kind = "fan", bullet = "orb_l", speed = 60, count = 3, arc = 120, angle = 180, rep = 3,
      every = 2, behavior = { kind = "split", at = 1.4, pattern = "pat_ring12" },
      note = "Anomalien (7.2, L10): Umgebungs-Emitter ohne Gegner – verzögerte Ringe und Teilungsprojektile" },
    pat_anom_storm = { kind = "par", parts = { "pat_anom_delay", "pat_anom_split" },
      note = "Anomalien (7.2, L10): Umgebungs-Emitter ohne Gegner – verzögerte Ringe und Teilungsprojektile" },
    pat_argorok_wall = { kind = "wall", bullet = "orb_m", speed = 70, spacing = 24, angle = 180,
      gaps = { { pos = 36, width = 64 }, { pos = 444, width = 64 } }, fixed = { "count" },
      note = "Ar'gorok P2 (8.4): Wand mit Lücken an beiden Seiten – dort, wo der drehende Laser nie hinreicht" },
    pat_bomb_carpet = { kind = "multi", bullet = "orb_m", speed = 60, count = 4, spacing = 26, angle = 180,
      behavior = { kind = "split", at = 1, pattern = "pat_fan3" }, variants = { easy = "pat_single_down" },
      note = "Varianten je Schwierigkeit" },
    pat_combo_l1 = { kind = "seq", steps = { { pattern = "pat_fan3" }, { wait = 0.4 }, { pattern = "pat_ring12" } },
      note = "Kombinationen" },
    pat_combo_par = { kind = "par", parts = { "pat_spiral3", "pat_aim3" }, note = "Kombinationen" },
    pat_curve_ring = { kind = "ring", bullet = "rice", speed = 80, count = 8, behavior = { kind = "curve", turn = 40 },
      note = "Wände und verzögerte Projektile" },
    pat_delay_ring = { kind = "ring", bullet = "star", speed = 70, count = 10,
      behavior = { kind = "stopAim", stopAt = 0.6, wait = 0.5, speed2 = 150 },
      note = "Wände und verzögerte Projektile" },
    pat_double_row = { kind = "multi", bullet = "rice", speed = 140, count = 2, spacing = 18, angle = 180, rep = 3,
      every = 0.2, note = "Einzel- und gezielte Schüsse" },
    pat_dspiral = { kind = "doubleSpiral", bullet = "orb_s", speed = 95, arms = 2, shots = 30, step = 9, interval = 0.1,
      note = "Kreise und Spiralen" },
    pat_fan3 = { kind = "fan", bullet = "orb_s", speed = 105, count = 3, arc = 30, aimed = true,
      note = "Einzel- und gezielte Schüsse" },
    pat_fan5 = { kind = "fan", bullet = "orb_m", speed = { easy = 95, normal = 110, hard = 120 }, count = 5, arc = 60,
      aimed = true, note = "Einzel- und gezielte Schüsse" },
    pat_homing = { kind = "single", bullet = "arrow", speed = 90, angle = 180,
      behavior = { kind = "homing", turn = 60, dur = 1.5 }, note = "Wände und verzögerte Projektile" },
    pat_ring12 = { kind = "ring", bullet = "orb_s", speed = 90, count = 12, note = "Kreise und Spiralen" },
    pat_ring16_slow = { kind = "ring", bullet = "orb_m", speed = 60, count = 16, rep = 3, every = 0.6, rotate = 11.25,
      note = "Kreise und Spiralen" },
    pat_single_down = { kind = "single", bullet = "orb_s", speed = 110, angle = 180,
      note = "Einzel- und gezielte Schüsse" },
    pat_spiral3 = { kind = "spiral", bullet = "rice", speed = 100, arms = 3, shots = 30, step = 11, interval = 0.12,
      note = "Kreise und Spiralen" },
    pat_split = { kind = "single", bullet = "orb_l", speed = 70, angle = 180,
      behavior = { kind = "split", at = 1.2, pattern = "pat_ring12" }, note = "Wände und verzögerte Projektile" },
    pat_turret = { kind = "turret", bullet = "arrow", speed = 120, count = 1, shots = 10, angleStart = 135,
      rotSpeed = 45, interval = 0.2, note = "Kreise und Spiralen" },
    pat_wall_gap = { kind = "wall", bullet = "orb_m", speed = 70, spacing = 24, angle = 180,
      gaps = { { pos = 240, width = 56 } }, fixed = { "count" }, note = "Wände und verzögerte Projektile" },
    pat_wave_down = { kind = "multi", bullet = "orb_s", speed = 90, count = 3, spacing = 30, angle = 180,
      behavior = { kind = "wave", amp = 20, freq = 1.2 }, note = "Wände und verzögerte Projektile" },
    pat_xal_crystal = { kind = "doubleSpiral", bullet = "orb_s", speed = 80, arms = 1, shots = 12, step = 16,
      interval = 0.16,
      note = "Xal'ithar (7.4): Spiralen aus den kreisenden Kristallen, gespiegelte Fächer (P2), verzögerte Ringe (P3/P4)" },
    pat_xal_delay = { kind = "ring", bullet = "star", speed = 70, count = 14, rep = 2, every = 1.2, rotate = 13,
      behavior = { kind = "stopAim", stopAt = 0.7, wait = 0.6, speed2 = 140 },
      note = "Xal'ithar (7.4): Spiralen aus den kreisenden Kristallen, gespiegelte Fächer (P2), verzögerte Ringe (P3/P4)" },
    pat_xal_mirror = { kind = "par", parts = { "pat_xal_sweep_l", "pat_xal_sweep_r" },
      note = "Xal'ithar (7.4): Spiralen aus den kreisenden Kristallen, gespiegelte Fächer (P2), verzögerte Ringe (P3/P4)" },
    pat_xal_sweep_l = { kind = "turret", bullet = "rice", speed = 115, count = 1, shots = 14, angleStart = 135,
      rotSpeed = 32, interval = 0.14,
      note = "Xal'ithar (7.4): Spiralen aus den kreisenden Kristallen, gespiegelte Fächer (P2), verzögerte Ringe (P3/P4)" },
    pat_xal_sweep_r = { kind = "turret", bullet = "rice", speed = 115, count = 1, shots = 14, angleStart = 225,
      rotSpeed = -32, interval = 0.14,
      note = "Xal'ithar (7.4): Spiralen aus den kreisenden Kristallen, gespiegelte Fächer (P2), verzögerte Ringe (P3/P4)" },
}

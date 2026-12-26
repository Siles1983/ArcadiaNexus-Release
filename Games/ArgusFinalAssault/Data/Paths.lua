local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Bewegungspfade
    Games/ArgusFinalAssault/Data/Paths.lua

    Kanonische Form (Phase 5, 11.6): reine Daten, geschrieben vom Export des Pfad-Editors (Dev-Addon, Argus-Editor).
    Format: Umsetzungsvertrag §7.4. Positionen absolut in Feld-WE (Ursprung unten links); Formationsversatz und
    Spiegelung (x → 480 − x) wendet die Wave-Engine an. start = Spawnpunkt (y < 0: Einflug von unten mit warn).
    Bewegungsarten (moves[].kind): line, bezier (vier Punkte, p[1] = Ende der vorigen Bewegung), sine, circle,
    hover, waypoints, chase, exit, ground, relocate. Beschreibung im Feld note; das Spiel ignoriert es.
    Änderungen im Pfad-Editor vornehmen und die Datei mit dem Export ersetzen (Suite afa_editor_paths).
]]

local Data = ArcadiaNexus.AFA_Data

Data.Paths = {
    pth_caster_l = {
        start = { 130, 570 },
        moves = {
            { kind = "line", to = { 130, 480 }, speed = 80 },
            { kind = "hover", dur = 40 },
            { kind = "exit", dir = 0, speed = 70 },
        },
        note = "Portalwirker (6.4, L7): fliegt ein, hält lange (Portal offen), zieht nach oben ab (mirror = rechte Seite)",
    },
    pth_caster_mid = {
        start = { 240, 570 },
        moves = {
            { kind = "line", to = { 240, 490 }, speed = 80 },
            { kind = "hover", dur = 40 },
            { kind = "exit", dir = 0, speed = 70 },
        },
    },
    pth_chase = {
        start = { 240, 570 },
        moves = {
            { kind = "line", to = { 240, 440 }, speed = 160 },
            { kind = "chase", speed = 120, dur = 2.5, turn = 90 },
            { kind = "exit", dir = 180, speed = 150 },
        },
    },
    pth_circle_mid = {
        start = { 240, 570 },
        moves = {
            { kind = "line", to = { 240, 380 }, speed = 140 },
            { kind = "circle", center = { 240, 330 }, w = 60, dur = 6 },
            { kind = "exit", dir = 0, speed = 120 },
        },
    },
    pth_commander_l = {
        start = { 130, 570 },
        moves = {
            { kind = "line", to = { 130, 420 }, speed = 110 },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 4 },
            { kind = "relocate", warn = 1, pick = { { 130, 420 }, { 70, 330 }, { 190, 350 }, { 100, 470 } } },
            { kind = "hover", dur = 3 },
            { kind = "exit", dir = 0, speed = 80 },
        },
        note = "Kommandant (9.3, L19): Eintritt links, 14 Positionswechsel mit Zielmarke zwischen vier Punkten der linken Hälfte (gut 75 s), dann Abflug nach oben. Gespiegelt der zweite Kommandant.",
    },
    pth_dive_l = {
        start = { 60, 570 },
        moves = {
            { kind = "bezier", p = { { 60, 570 }, { 60, 380 }, { 240, 300 }, { 420, 360 } }, speed = 150 },
            { kind = "exit", dir = 45, speed = 160 },
        },
    },
    pth_elite_c = {
        start = { 200, 570 },
        moves = {
            { kind = "line", to = { 200, 410 }, speed = 120 },
            { kind = "hover", dur = 3 },
            { kind = "relocate", warn = 1, to = { 60, 380 } },
            { kind = "hover", dur = 3 },
            { kind = "relocate", warn = 1, to = { 200, 330 } },
            { kind = "hover", dur = 3 },
            { kind = "relocate", warn = 1, to = { 100, 440 } },
            { kind = "hover", dur = 4 },
            { kind = "exit", dir = 0, speed = 90 },
        },
        note = "Elite mittig (Schlusspaar): Wechsel quer über das Feld",
    },
    pth_elite_l = {
        start = { 140, 570 },
        moves = {
            { kind = "line", to = { 140, 430 }, speed = 120 },
            { kind = "hover", dur = 3.5 },
            { kind = "relocate", warn = 1, pick = { { 140, 430 }, { 70, 340 }, { 190, 320 } } },
            { kind = "hover", dur = 3.5 },
            { kind = "relocate", warn = 1, pick = { { 140, 430 }, { 70, 340 }, { 190, 320 } } },
            { kind = "hover", dur = 3.5 },
            { kind = "relocate", warn = 1, pick = { { 140, 430 }, { 70, 340 }, { 190, 320 } } },
            { kind = "hover", dur = 4 },
            { kind = "exit", dir = 0, speed = 90 },
        },
        note = "Elite (7.3): Eintritt links oben, Positionswechsel mit Zielmarke (relocate, E-7-4) zwischen drei Punkten, dann Abflug nach oben. Gespiegelt (mirror) ergibt die rechte Hälfte des Paares.",
    },
    pth_emitter_long = {
        start = { 240, 570 },
        moves = {
            { kind = "line", to = { 240, 460 }, speed = 50 },
            { kind = "hover", dur = 48 },
            { kind = "exit", dir = 0, speed = 45 },
        },
    },
    pth_emitter_short = {
        start = { 240, 570 },
        moves = {
            { kind = "line", to = { 240, 460 }, speed = 50 },
            { kind = "hover", dur = 24 },
            { kind = "exit", dir = 0, speed = 45 },
        },
        note = "Emitter (8.3, E-8-4, L15): unzerstörbares Konstrukt sinkt langsam ins obere Feld, hält und zieht nach oben ab (Abzugspfad). x über formation; kurz ≈ 28 s, lang ≈ 52 s im Feld.",
    },
    pth_enter_hover_exit = {
        start = { 240, 570 },
        moves = {
            { kind = "line", to = { 240, 420 }, speed = 120 },
            { kind = "hover", dur = 3 },
            { kind = "exit", dir = 0, speed = 110 },
        },
    },
    pth_ground = { start = { 240, 580 }, moves = { { kind = "exit", dir = 180, speed = 30 } },
      note = "exit-Tempo 30 = Scrolltempo" },
    pth_ground_drift = { start = { 120, 600 }, moves = { { kind = "ground", vx = 14 } } },
    pth_ground_scroll = { start = { 240, 600 }, moves = { { kind = "ground" } },
      note = "Bodenziele (6.3, L6): scrollen mit dem Boden (Tempo = level.scroll); drift zusätzlich seitlich (mirror = nach links)" },
    pth_hangar_l = { start = { 110, 600 }, moves = { { kind = "ground" } },
      note = "Hangartor (9.2, L18): links am Boden, gespiegelt rechts" },
    pth_hangar_launch = {
        start = { 110, 300 },
        moves = {
            { kind = "line", to = { 110, 360 }, speed = 150 },
            { kind = "bezier", p = { { 110, 360 }, { 110, 420 }, { 180, 450 }, { 240, 440 } }, speed = 140 },
            { kind = "exit", dir = 30, speed = 120 },
        },
        note = "Drohnenstart aus einem Hangartor (9.2): Pfad relativ zum Tor (Start = Tor), steigt auf, schwenkt zur Mitte und zieht schräg nach oben ab (kein Sturzflug durch die Schiffszone)",
    },
    pth_hold = { start = { 240, 470 }, moves = { { kind = "hover", dur = 9999 } } },
    pth_portal_drop = {
        start = { 240, 480 },
        moves = {
            { kind = "line", to = { 240, 410 }, speed = 100 },
            { kind = "sine", dir = 180, speed = 70, amp = 40, dur = 8, freq = 0.5 },
            { kind = "exit", dir = 180, speed = 90 },
        },
        note = "Portalgruppen (6.4): Anfang = Wirker (die Simulation verschiebt den Pfad auf seine Position). Absolute Punkte gelten relativ zu start { 240, 480 }.",
    },
    pth_portal_swoop = {
        start = { 240, 480 },
        moves = {
            { kind = "bezier", p = { { 240, 480 }, { 240, 380 }, { 340, 320 }, { 400, 380 } }, speed = 140 },
            { kind = "exit", dir = 45, speed = 150 },
        },
    },
    pth_rise_cross_l = {
        start = { 90, -40 }, warn = 1,
        moves = {
            { kind = "line", to = { 90, 300 }, speed = 160 },
            { kind = "bezier", p = { { 90, 300 }, { 90, 440 }, { 330, 470 }, { 520, 430 } }, speed = 130 },
        },
        note = "von unten links hoch, quer über das obere Feld nach rechts hinaus",
    },
    pth_rise_l = {
        start = { 60, -40 }, warn = 1,
        moves = {
            { kind = "line", to = { 60, 330 }, speed = 170 },
            { kind = "bezier", p = { { 60, 330 }, { 60, 430 }, { 170, 470 }, { 230, 440 } }, speed = 140 },
            { kind = "hover", dur = 2 },
            { kind = "exit", dir = 0, speed = 110 },
        },
        note = "Einflug von unten (9.1, E-9-1, L17): Start unter dem Feld in der linken Außenbahn, warn s Randmarke, dann hoch an der Seite, über dem Feld einschwenken, halten, nach oben abziehen (gespiegelt: rechte Außenbahn). Wer oben entkommt, zählt als Flucht (Mission noEscape).",
    },
    pth_side_cross = { start = { -24, 470 },
      moves = { { kind = "line", to = { 504, 400 }, speed = 120 }, { kind = "exit", dir = 90, speed = 120 } },
      note = "Seitenquerung (4K.1): flach von links nach rechts durchs obere Feld" },
    pth_side_l = {
        start = { -24, 430 },
        moves = {
            { kind = "bezier", p = { { -24, 430 }, { 120, 450 }, { 200, 400 }, { 240, 380 } }, speed = 150 },
            { kind = "hover", dur = 1.2 },
            { kind = "exit", dir = 90, speed = 140 },
        },
        note = "Seiteneinflug (4K.1, L2): von links ins Feld, kurz halten, nach rechts ab (mirror = von rechts)",
    },
    pth_sine_down = {
        start = { 120, 570 },
        moves = {
            { kind = "sine", dir = 180, speed = 70, amp = 50, dur = 12, freq = 0.4 },
            { kind = "exit", dir = 180, speed = 90 },
        },
    },
    pth_straight_down = { start = { 240, 570 }, moves = { { kind = "exit", dir = 180, speed = 90 } } },
    pth_support = {
        start = { 240, 570 },
        moves = {
            { kind = "line", to = { 240, 480 }, speed = 90 },
            { kind = "hover", dur = 14 },
            { kind = "exit", dir = 0, speed = 80 },
        },
        note = "Unterstützungsschiff (4K.5, L3): fliegt ein, hält lange Abstand hinter den Jägern, zieht nach oben ab",
    },
    pth_tanker_cross = { start = { -70, 450 },
      moves = { { kind = "line", to = { 550, 410 }, speed = 32 }, { kind = "exit", dir = 90, speed = 32 } },
      note = "Tanker-Fluchtpfade (6.2, L5): langsam von links nach rechts über das Feld (mirror = von rechts); wer das Feld verlässt, ist entkommen. Quer im oberen Feld, schräg von oben links nach rechts unten, flach in der Mitte." },
    pth_tanker_diag = { start = { -70, 520 },
      moves = { { kind = "line", to = { 550, 290 }, speed = 36 }, { kind = "exit", dir = 110, speed = 36 } } },
    pth_tanker_low = { start = { -70, 340 },
      moves = { { kind = "line", to = { 550, 360 }, speed = 32 }, { kind = "exit", dir = 90, speed = 32 } } },
    pth_waypoints_zig = {
        start = { 40, 570 },
        moves = {
            { kind = "waypoints", pts = { { 40, 450 }, { 440, 400 }, { 40, 350 }, { 440, 300 } }, speed = 160,
              hold = 0.4 },
            { kind = "exit", dir = 90, speed = 160 },
        },
    },
}

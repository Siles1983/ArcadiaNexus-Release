local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Gegnertypen
    Games/ArgusFinalAssault/Data/Enemies.lua

    Kanonische Form (Phase 5, 11.8): reine Daten, geschrieben vom Export des Gegner-Editors (Dev-Addon, Argus-Editor).
    Zehn reguläre Typen (O-24, GDD §8.1); IDs stabil, en05 und en12 bleiben frei. Werte = Startwerte [B].
    r = Kollisionsradius (WE), asset = Asset-ID laut Assetmanifest, attacks = { pattern, start, every, at = { dx, dy } }.
    drop = ganzzahlige Argunit je Abschuss, dropEvery = n → 1 Drop je n Abschüsse der Gruppe (Drohnen).
    variants = { [name] = { … } }: Spielart desselben Typs (gleiche Grafik); ersetzt hp, points, drop, attacks, setzt
    invulnerable, faceMove (Grafik zeigt in Flugrichtung, nur Optik) oder beam = false. Der Spawn wählt sie mit variant.
    beam = Schildstrahl (4K.2): schirmt einen Gegner mit shieldable in range ab, neues Ziel nach retarget s.
    Ortsobjekte (9.2, E-9-3): ID site_*, site = true – keine reguläre Gegnerart (nicht in der Typzahl, nicht in
    Abschuss- und Typzählern), Bodenziel mit cycle = { closed, open } in s; Grafik aus dem Bossasset.
    Beschreibung im Feld note; das Spiel ignoriert es.
]]

local Data = ArcadiaNexus.AFA_Data

Data.Enemies = {
    en01 = { name = "fighter", asset = "AFA-EN-01", hp = 20, r = 10, points = 100, drop = 1, shieldable = true,
      attacks = { { pattern = "pat_aim1", start = 0.8, every = 1.8, at = { 0, -10 } } } },
    en02 = { name = "heavy", asset = "AFA-EN-02", hp = 90, r = 16, points = 300, drop = 3, shieldable = true,
      attacks = { { pattern = "pat_fan5", start = 1, every = 2.4, at = { 0, -16 } } } },
    en03 = { name = "interceptor", asset = "AFA-EN-03", hp = 30, r = 9, points = 200, drop = 2, shieldable = true,
      attacks = { { pattern = "pat_aim3", start = 0.6, every = 2, at = { 0, -9 } } } },
    en04 = {
        name = "bomber", asset = "AFA-EN-04", hp = 160, r = 20, points = 500, drop = 5,
        attacks = { { pattern = "pat_bomb_carpet", start = 1.2, every = 3, at = { 0, -12 } } },
        variants = {
            tanker = { faceMove = true, attacks = {},
              note = "Tanker (6.2, E-6-5, L5): unbewaffneter Bomber, Grafik in Flugrichtung" },
        },
    },
    en06 = { name = "drone", asset = "AFA-EN-06", hp = 8, r = 6, points = 50, drop = 1, dropEvery = 2, attacks = {} },
    en07 = { name = "mine", asset = "AFA-EN-07", hp = 15, r = 8, points = 150, drop = 1, dieAfterAttack = true,
      attacks = { { pattern = "pat_ring12", start = 3, at = { 0, 0 } } },
      note = "Mine: zündet nach start s einmal (dieAfterAttack) und vergeht ohne Belohnung" },
    en08 = {
        name = "construct", asset = "AFA-EN-08", hp = 400, r = 24, points = 800, drop = 8,
        attacks = { { pattern = "pat_turret", start = 1, every = 3, at = { 0, 0 } } },
        variants = {
            emitter = { points = 0, drop = 0, invulnerable = true,
              note = "Emitter (8.3, E-8-4, L15): unzerstörbar, 0 Punkte, keine Drops; Treffer zeigen Funken, Berührung trifft" },
        },
    },
    en09 = { name = "platform", asset = "AFA-EN-09", hp = 140, r = 22, points = 400, drop = 4, ground = true,
      attacks = { { pattern = "pat_spiral3", start = 1.5, every = 5, at = { 0, 0 } } } },
    en10 = {
        name = "support", asset = "AFA-EN-10", hp = 120, r = 18, points = 600, drop = 6,
        beam = { range = 220, retarget = 0.5 }, attacks = {},
        variants = {
            caster = { hp = 480, beam = false, attacks = {},
              note = "Portalwirker (6.4, L7): kein Schildstrahl, öffnet ein Portal (Zeitachse repeat, Effekt FX-08)" },
        },
        note = "Schildstrahl (4K.2): ein Jäger (shieldable) in Reichweite wird unverwundbar; neues Ziel nach retarget s",
    },
    en11 = {
        name = "elite", asset = "AFA-EN-11", hp = 600, r = 22, points = 2000, drop = 20,
        attacks = {
            { pattern = "pat_dspiral", start = 1, every = 5, at = { 0, 0 } },
            { pattern = "pat_fan5", start = 3, every = 5, at = { 0, -20 } },
        },
        variants = {
            commander = {
                hp = 1800, points = 5000, drop = 40,
                attacks = {
                    { pattern = "pat_dspiral", start = 6, every = 16, at = { 0, 0 } },
                    { pattern = "pat_fan5", start = 4, every = 6, at = { 0, -20 } },
                    { pattern = "pat_aim3", start = 2, every = 3.5, at = { 0, -20 } },
                },
                note = "Kommandant (9.3, E-9-4, L19): 1 800 LP, kombinierte Muster; Paar mit Wiederbelebung (Spawnfeld revive)",
            },
        },
    },
    site_hangar = { name = "hangar", asset = "AFA-BO-5E", hp = 450, r = 30, points = 1500, drop = 12, ground = true,
      site = true, cycle = { closed = 4, open = 6 }, launchMinY = 200, attacks = {},
      note = "Hangartor (9.2, E-9-3, L18): Bodenziel aus AFA-BO-5E, geschlossen 4 s versiegelt, offen 6 s verwundbar; der Drohnenstrom (Zeitachse repeat, untilFlag = flagOnKill des Tors) läuft nur bei offenem Tor oberhalb von launchMinY (WE), damit keine Drohne direkt neben dem Schiff startet" },
}

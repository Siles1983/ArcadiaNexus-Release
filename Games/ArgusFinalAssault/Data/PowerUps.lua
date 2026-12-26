local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Temporäre Power-ups und Droptabellen (Phase 4.1)
    Games/ArgusFinalAssault/Data/PowerUps.lua

    GDD §6 [V] [B]. Strikt getrennt von permanenten Upgrades: nichts davon wird gespeichert.
        timed      zeitbasiert (duration s); erneutes Einsammeln setzt die Dauer neu (keine Addition)
        maxTimed   höchstens so viele zeitbasierte Arten gleichzeitig; eine weitere ersetzt die mit der kürzesten
                   Restzeit (Gleichstand: Reihenfolge in order) – Regel der Umsetzung, das GDD nennt nur die Grenze
        repair     höchstens perLevel je Level. Das GDD nennt 2× für Normal; für Leicht/Schwer fehlt ein Wert,
                   Startwert deshalb 2 für alle Schwierigkeiten (offen, im Balancing prüfen)
        invuln     höchstens perBoss je Bosskampf (außerhalb von Bosskämpfen ohne Grenze)
        pulse      wie Lichtwelle mit kleinerem Radius; entfernte Projektile zählen nicht als Streifer
    Erschöpfte Arten (Reparatur, Unverwundbarkeit im Bosskampf) werden beim Würfeln übersprungen.

    Drops (GDD §6): feste Zuordnung in den Level-Daten (Spawn-Ereignis `powerup = "<art>"`, nur count = 1 ohne
    Formation) plus Zufallsdrops aus einer Tabelle je Level (`level.powerups = { table = "<id>" }`) mit Zufallsstrom
    "drop" aus dem Startwert des Versuchs. Gewürfelt wird bei jedem belohnungsfähigen Abschuss; Mitleidsregel:
    nach pity s ohne Drop ist der nächste belohnungsfähige Abschuss ein garantierter Drop. Ohne `level.powerups`
    fallen keine Power-ups (L01 bleibt in Phase 4.1 unverändert).
    Pickups sinken mit sink WE/s, Aufsammelradius radius WE, verlassen das Feld unten (margin).
]]

local Data = ArcadiaNexus.AFA_Data

Data.PowerUps = {
    order = { "rapid", "multi", "damage", "shield", "repair", "invuln", "charge", "pulse" },
    kinds = {
        rapid  = { timed = true, duration = 10, rate = 1.5 },      -- Feuerrate aller Waffen
        multi  = { timed = true, duration = 10, bolts = 2 },       -- Hauptgeschütz + Bolzen
        damage = { timed = true, duration = 10, mult = 1.3 },      -- Schaden aller Waffen
        shield = {},                                               -- Schild sofort voll
        repair = { amount = 1, perLevel = 2 },                     -- + Hülle, nie über Maximum
        invuln = { timed = true, duration = 4, perBoss = 1 },      -- unverwundbar, Schiff golden
        charge = { amount = 0.5 },                                 -- + Anteil einer Matrixladung (ohne Ausbaufaktor)
        pulse  = { radius = 200, damage = 50 },                    -- Lichtimpuls
    },
    maxTimed = 3,
    pity = 25, sink = 40, radius = 18, margin = 16, pool = 16,
    tables = {
        std = { chance = 0.08, weights = { rapid = 3, multi = 3, damage = 3, shield = 2, repair = 1, invuln = 1,
                                          charge = 2, pulse = 1 } },
    },
}

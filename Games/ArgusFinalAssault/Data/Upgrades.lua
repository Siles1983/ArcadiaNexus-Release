local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Schiffssysteme und Kosten (Phase 1a: Daten + Ausbauwerte für die Simulation)
    Games/ArgusFinalAssault/Data/Upgrades.lua

    GDD §5.2/§5.3 (Startwerte [B]). cost[k] = Preis der Stufe k; Hauptgeschütz Stufe 1 ist gratis (cost 0).
    Summe aller Stufen: 8 380 Argunit (Test afa_validate). Hangar und Kauf folgen in Phase 4 (Progression.lua).

    Phase 4.1: Waffenvarianten (GDD §5.2, ab Stufe variantFrom, erster Eintrag = Standard) und Matrix-Fähigkeiten.
    Das GDD nennt für die Varianten nur die Idee; die Zahlen sind Startwerte [B] für das Balancing:
        Seitengeschütze  parallel | homing   (lenkt bis homingTurn °/s auf den nächsten Gegner vor dem Bolzen)
        Streugeschütz    wide | focused      (Fächer × focusedArc)
        Lichtkanone      pierce | pulse      (pierce: durchgehender Strahl, trifft alle Ziele im Strahl;
                                              pulse: Impuls alle pulseEvery s auf das erste Ziel, × pulseFactor,
                                              breiterer Strahl pulseWidth)
    width = halbe Strahlbreite in WE (Segment-Kreis-Kollision).
]]

local Data = ArcadiaNexus.AFA_Data

Data.Upgrades = {
    order = { "main", "side", "spread", "light", "shield", "hull", "engine", "matrix" },
    main   = { min = 1, max = 5, cost = { 0, 120, 220, 360, 540 },
               damage = { 10, 12, 14, 16, 18 }, rate = { 8, 9, 10, 11, 12 }, bolts = { 1, 1, 2, 2, 3 } },
    side   = { min = 0, max = 4, cost = { 150, 200, 300, 450 }, secondary = true, unlockAfter = 2,
               bolts = { 2, 2, 3, 4 }, damage = { 5, 6, 7, 8 }, rate = 6,
               variants = { "parallel", "homing" }, homingTurn = 90 },
    spread = { min = 0, max = 4, cost = { 150, 200, 300, 450 }, secondary = true, unlockAfter = 3,
               bolts = { 3, 4, 5, 7 }, arc = { 30, 40, 50, 60 }, damage = { 3, 3, 4, 4 }, rate = 4,
               variants = { "wide", "focused" }, focusedArc = 0.4 },
    light  = { min = 0, max = 4, cost = { 150, 200, 300, 450 }, secondary = true, unlockAfter = 6,
               dps = { 40, 50, 65, 80 }, on = { 3, 3.3, 3.6, 4 }, cool = { 2, 1.8, 1.6, 1.5 },
               variants = { "pierce", "pulse" }, width = 6, pulseWidth = 14, pulseEvery = 0.25, pulseFactor = 1.5 },
    shield = { min = 0, max = 3, cost = { 180, 300, 480 }, capacity = { [0] = 1, 1, 2, 2 }, regenBonus = 1 },
    hull   = { min = 0, max = 3, cost = { 180, 300, 480 }, perLevel = 1 },
    engine = { min = 0, max = 3, cost = { 180, 300, 480 }, unlockAfter = 4, perLevel = 0.05 },
    matrix = { min = 0, max = 3, cost = { 180, 300, 480 }, chargeBonus = 0.15, twoChargesFrom = 2 },
    secondaries = { "side", "spread", "light" },
    variantFrom = 3,                                   -- Varianten ab Stufe 3 des Systems (GDD §5.2)
    slotAfter = { 2, 8 },                              -- Sekundärslot 1 nach L2, Slot 2 nach L8 (GDD §5.1)
    -- Matrix-Fähigkeiten (GDD §5.2); Lichtwelle: Radius/Schaden in Rules (lightwaveRadius/lightwaveDamage)
    abilityOrder = { "lightwave", "naaru", "bastion" },
    abilities = { lightwave = { unlockAfter = 0 },
                  naaru = { unlockAfter = 8, dps = 250, duration = 2.5, speed = 0.6, width = 24 },
                  bastion = { unlockAfter = 12, duration = 3, radius = 24 } },
}

--- Summe aller Stufenkosten (GDD §5.3).
function Data.UpgradeTotalCost()
    local sum = 0
    for _, id in ipairs(Data.Upgrades.order) do
        for _, c in ipairs(Data.Upgrades[id].cost) do sum = sum + c end
    end
    return sum
end

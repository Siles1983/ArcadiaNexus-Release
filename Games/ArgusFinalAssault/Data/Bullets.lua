local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Projektiltypen
    Games/ArgusFinalAssault/Data/Bullets.lua

    Kanonische Form (Phase 5, 11.7): reine Daten, geschrieben vom Export des Muster-Editors (Dev-Addon, Argus-Editor).
    size = sichtbarer Durchmesser in WE (bzw. Länge bei länglichen Formen), radius = Trefferradius.
    Regel (Assetvertrag §5.1, Katalog AFA-EN-P1): radius = 0,3 × size (Trefferkreis 60 % des sichtbaren
    Durchmessers); der weiße Kern deckt den Trefferkreis. Der Validator prüft die Regel.
    sprite = Zelle im Atlas AFA-EN-P1 bzw. AFA-PL-08; damage = Trefferpunkte gegen den Spieler (1 normal, 2 schwer).
    Gegnerprojektile sind graustufig und werden zur Laufzeit eingefärbt; Spielerprojektile nehmen den Schaden aus
    dem Ausbau (Player.lua). Beschreibung im Feld note; das Spiel ignoriert es.
]]

local Data = ArcadiaNexus.AFA_Data

Data.Bullets = {
    arrow = { owner = "enemy", sprite = "arrow", size = 12, radius = 3.6, damage = 1, blend = "BLEND", oriented = true,
      note = "Gegnerprojektile (graustufig, zur Laufzeit eingefärbt)" },
    orb_l = { owner = "enemy", sprite = "orb_l", size = 32, radius = 9.6, damage = 2, blend = "BLEND",
      note = "Gegnerprojektile (graustufig, zur Laufzeit eingefärbt)" },
    orb_m = { owner = "enemy", sprite = "orb_m", size = 16, radius = 4.8, damage = 1, blend = "BLEND",
      note = "Gegnerprojektile (graustufig, zur Laufzeit eingefärbt)" },
    orb_s = { owner = "enemy", sprite = "orb_s", size = 8, radius = 2.4, damage = 1, blend = "BLEND",
      note = "Gegnerprojektile (graustufig, zur Laufzeit eingefärbt)" },
    pl_bolt = { owner = "player", sprite = "bolt", size = 10, radius = 3, blend = "ADD", oriented = true,
      note = "Spielerprojektile (Schaden kommt aus dem Ausbau, Player.lua)" },
    pl_side = { owner = "player", sprite = "side", size = 8, radius = 2.4, blend = "ADD", oriented = true,
      note = "Spielerprojektile (Schaden kommt aus dem Ausbau, Player.lua)" },
    pl_spread = { owner = "player", sprite = "spread", size = 8, radius = 2.4, blend = "ADD",
      note = "Spielerprojektile (Schaden kommt aus dem Ausbau, Player.lua)" },
    rice = { owner = "enemy", sprite = "rice", size = 12, radius = 3.6, damage = 1, blend = "BLEND", oriented = true,
      note = "Gegnerprojektile (graustufig, zur Laufzeit eingefärbt)" },
    ring_m = { owner = "enemy", sprite = "ring_m", size = 16, radius = 4.8, damage = 1, blend = "BLEND",
      note = "Gegnerprojektile (graustufig, zur Laufzeit eingefärbt)" },
    shard = { owner = "enemy", sprite = "shard", size = 12, radius = 3.6, damage = 1, blend = "BLEND", oriented = true,
      note = "Gegnerprojektile (graustufig, zur Laufzeit eingefärbt)" },
    star = { owner = "enemy", sprite = "star", size = 16, radius = 4.8, damage = 1, blend = "BLEND",
      note = "Gegnerprojektile (graustufig, zur Laufzeit eingefärbt)" },
}

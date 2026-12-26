local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Hindernisse (Phase 4K.1)
    Games/ArgusFinalAssault/Data/Obstacles.lua

    GDD §7 (L2 Trümmerfeld: zerstörbare Asteroiden als Deckung), Umsetzungsvertrag §7.9 (Projektile ↔ Hindernisse).
    Hindernisse blocken Projektile beider Seiten; Berührung = normaler Treffer, das Hindernis verliert 20 % seiner LP
    (E-4K-3). Keine Punkte, keine Drops, kein Teil einer Welle. hp = nil → unzerstörbar (Ruinen, Kapitel III).
    LP skalieren mit der Schwierigkeit (Difficulty.hp). Darstellung bis Phase 3 als Platzhalter (E-4K-1).
    Ruinen (Phase 7.1, E-7-1): mehrere Kreise circles = { { x, y, r }, … } in WE relativ zur Zellmitte (y nach oben),
    aus dem Assetbild AFA-ENV-OB2 ausgemessen (Zelle 128 × 128 WE, Maßstab 1). Deckung ≈ 78 % (ruin_1, Bogen mit
    Durchblick) bzw. 84 % (ruin_2) der deckenden Fläche. cell = feste Zelle, keine Drehung.
    Mauerabschnitt (Phase 8.2, E-8-2): zerstörbar, gezeichnet aus ENV-4C prop_1 (schräges Mauersegment), um rot
    gedreht und mit scale verkleinert, sodass es waagerecht ≈ 107 WE lang ist; fünf Abschnitte im Abstand 96 WE
    schließen das Feld. Drei Kreise r 18 decken die Länge ohne Lücke. wall = Darstellung beschädigt (Abdunklung + Funken).
]]

local Data = ArcadiaNexus.AFA_Data

Data.Obstacles = {
    asteroid_s = { asset = "AFA-ENV-OB1", r = 14, hp = 60 },
    asteroid_m = { asset = "AFA-ENV-OB1", r = 22, hp = 150 },
    asteroid_l = { asset = "AFA-ENV-OB1", r = 32, hp = 300 },
    -- Bogenruine: Bogen oben links, breiter Sockel unten
    ruin_1 = { asset = "AFA-ENV-OB2", cell = "ruin_1",
               circles = { { -26, 26, 28 }, { -40, -26, 24 }, { 0, -26, 24 }, { 40, -26, 24 } } },
    -- Turmruine: geschlossener Block
    ruin_2 = { asset = "AFA-ENV-OB2", cell = "ruin_2",
               circles = { { -26, 18, 28 }, { 26, 18, 28 }, { -26, -26, 28 }, { 26, -26, 28 } } },
    wall_seg = { asset = "AFA-ENV-4C", cell = "prop_1", hp = 6000, wall = true, scale = 0.75, rot = -0.82,
                 circles = { { -32, 0, 18 }, { 0, 0, 18 }, { 32, 0, 18 } } },
}

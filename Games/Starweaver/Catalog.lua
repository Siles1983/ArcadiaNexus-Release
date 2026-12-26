-- ArcadiaNexus – Games/Starweaver/Catalog.lua
-- GENERIERT von _tools/starweaver_constellations.py – nicht von Hand ändern (Formen dort pflegen).
-- Die zehn Sternbilder (GDD 10, PLAN_STARWEAVER Schritt 6) für Level 10, 20, …, 100. Nur Daten: Namen und Lore
-- stehen in Language.lua (const_<ID>_name / _lore). Eintrag: { id, level, nodes = { {x, y}, … } (Feldeinheiten
-- 0..1000), edges = { {a, b}, … } (1-basiert, a < b), figure = { Kantenindizes der echten Figur } }. Übrige Kanten
-- sind Zusatzlinien fürs Rätsel (E-SW11); der Reveal blendet sie aus.

local ArcadiaNexus = _G.ArcadiaNexus

local CAT = { VERSION = 2 }
ArcadiaNexus.SW_Catalog = CAT

CAT.entries = {
    { id = "CASSIOPEIA", level = 10,
      nodes = { { 120, 330 }, { 300, 620 }, { 480, 420 }, { 690, 660 }, { 880, 360 }, { 560, 860 }, { 330, 160 } },
      edges = { { 1, 2 }, { 1, 7 }, { 2, 3 }, { 2, 6 }, { 3, 4 }, { 3, 5 }, { 3, 7 }, { 4, 5 }, { 4, 6 } },
      figure = { 1, 3, 5, 8 } },
    { id = "GREATBEAR", level = 20,
      nodes = { { 90, 260 }, { 250, 300 }, { 410, 370 }, { 560, 430 }, { 580, 680 }, { 840, 700 }, { 870, 430 }, { 300, 600 } },
      edges = { { 1, 2 }, { 1, 8 }, { 2, 3 }, { 3, 4 }, { 3, 8 }, { 4, 5 }, { 4, 7 }, { 5, 6 }, { 5, 8 }, { 6, 7 } },
      figure = { 1, 3, 4, 6, 7, 8, 10 } },
    { id = "TURALYON", level = 30,
      nodes = { { 300, 150 }, { 500, 150 }, { 700, 150 }, { 700, 400 }, { 500, 400 }, { 300, 400 }, { 500, 580 }, { 500, 760 }, { 370, 900 }, { 630, 900 } },
      edges = { { 1, 2 }, { 1, 6 }, { 2, 3 }, { 2, 5 }, { 3, 4 }, { 4, 5 }, { 4, 7 }, { 5, 6 }, { 5, 7 }, { 7, 8 }, { 8, 9 }, { 8, 10 }, { 9, 10 } },
      figure = { 1, 2, 3, 4, 5, 6, 8, 9, 10, 11, 12, 13 } },
    { id = "ORION", level = 40,
      nodes = { { 490, 90 }, { 290, 210 }, { 690, 230 }, { 110, 110 }, { 890, 110 }, { 900, 390 }, { 360, 530 }, { 510, 500 }, { 660, 470 }, { 320, 860 }, { 720, 830 } },
      edges = { { 1, 2 }, { 1, 3 }, { 1, 4 }, { 2, 3 }, { 2, 4 }, { 2, 7 }, { 3, 5 }, { 3, 6 }, { 3, 9 }, { 5, 6 }, { 7, 8 }, { 7, 10 }, { 8, 9 }, { 9, 11 }, { 10, 11 } },
      figure = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15 } },
    { id = "STAFF", level = 50,
      nodes = { { 150, 900 }, { 290, 760 }, { 430, 620 }, { 570, 480 }, { 560, 300 }, { 690, 170 }, { 860, 230 }, { 880, 420 }, { 730, 480 }, { 730, 320 }, { 330, 930 }, { 190, 600 } },
      edges = { { 1, 2 }, { 1, 11 }, { 2, 3 }, { 2, 11 }, { 2, 12 }, { 3, 4 }, { 3, 12 }, { 4, 5 }, { 4, 9 }, { 5, 6 }, { 6, 7 }, { 6, 10 }, { 7, 8 }, { 7, 10 }, { 8, 9 }, { 8, 10 } },
      figure = { 1, 2, 3, 4, 6, 8, 9, 10, 11, 12, 13, 15, 16 } },
    { id = "CYGNUS", level = 60,
      nodes = { { 500, 90 }, { 500, 400 }, { 500, 630 }, { 500, 880 }, { 700, 330 }, { 860, 230 }, { 900, 70 }, { 300, 470 }, { 140, 560 }, { 100, 760 }, { 720, 560 }, { 300, 240 }, { 680, 90 } },
      edges = { { 1, 2 }, { 1, 12 }, { 1, 13 }, { 2, 3 }, { 2, 5 }, { 2, 8 }, { 3, 4 }, { 3, 11 }, { 4, 11 }, { 5, 6 }, { 6, 7 }, { 7, 13 }, { 8, 9 }, { 8, 10 }, { 8, 12 }, { 9, 10 } },
      figure = { 1, 4, 5, 6, 7, 10, 11, 13, 16 } },
    { id = "TOME", level = 70,
      nodes = { { 120, 200 }, { 300, 170 }, { 500, 250 }, { 700, 170 }, { 880, 200 }, { 100, 500 }, { 900, 500 }, { 120, 800 }, { 300, 880 }, { 500, 850 }, { 700, 880 }, { 880, 800 }, { 500, 450 }, { 500, 650 }, { 300, 520 } },
      edges = { { 1, 2 }, { 1, 6 }, { 2, 3 }, { 3, 4 }, { 3, 13 }, { 4, 5 }, { 5, 7 }, { 6, 8 }, { 6, 15 }, { 7, 12 }, { 8, 9 }, { 9, 10 }, { 10, 11 }, { 10, 14 }, { 11, 12 }, { 13, 14 }, { 13, 15 }, { 14, 15 } },
      figure = { 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16 } },
    { id = "SCORPIUS", level = 80,
      nodes = { { 880, 90 }, { 900, 300 }, { 690, 70 }, { 760, 220 }, { 640, 380 }, { 560, 530 }, { 480, 670 }, { 370, 800 }, { 220, 880 }, { 80, 760 }, { 110, 580 }, { 200, 430 }, { 360, 400 }, { 340, 600 }, { 770, 490 }, { 920, 520 } },
      edges = { { 1, 2 }, { 1, 3 }, { 1, 4 }, { 2, 4 }, { 2, 16 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 5, 15 }, { 6, 7 }, { 7, 8 }, { 7, 14 }, { 8, 9 }, { 9, 10 }, { 10, 11 }, { 11, 12 }, { 12, 13 }, { 13, 14 }, { 15, 16 } },
      figure = { 3, 4, 6, 7, 8, 9, 10, 11, 13, 14, 15, 16, 17 } },
    { id = "SEER", level = 90,
      nodes = { { 500, 70 }, { 652, 180 }, { 594, 359 }, { 406, 359 }, { 348, 180 }, { 500, 230 }, { 300, 480 }, { 700, 480 }, { 360, 700 }, { 640, 700 }, { 220, 900 }, { 500, 900 }, { 780, 900 }, { 130, 600 }, { 880, 120 }, { 880, 300 }, { 880, 560 }, { 900, 780 } },
      edges = { { 1, 2 }, { 1, 5 }, { 1, 6 }, { 2, 3 }, { 2, 15 }, { 3, 4 }, { 3, 6 }, { 3, 8 }, { 4, 5 }, { 4, 7 }, { 7, 9 }, { 7, 14 }, { 8, 10 }, { 8, 17 }, { 9, 10 }, { 9, 11 }, { 9, 14 }, { 10, 13 }, { 11, 12 }, { 12, 13 }, { 13, 18 }, { 15, 16 }, { 16, 17 }, { 17, 18 } },
      figure = { 1, 2, 3, 4, 6, 8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 19, 20, 22, 23, 24 } },
    { id = "YSERA", level = 100,
      nodes = { { 120, 190 }, { 280, 110 }, { 190, 360 }, { 340, 330 }, { 460, 430 }, { 580, 520 }, { 730, 570 }, { 500, 270 }, { 620, 110 }, { 790, 80 }, { 760, 320 }, { 900, 230 }, { 910, 430 }, { 470, 700 }, { 680, 760 }, { 840, 700 }, { 910, 870 }, { 730, 930 }, { 540, 880 }, { 330, 850 } },
      edges = { { 1, 2 }, { 1, 3 }, { 2, 4 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 5, 8 }, { 6, 7 }, { 6, 11 }, { 6, 14 }, { 7, 13 }, { 7, 15 }, { 7, 16 }, { 8, 9 }, { 9, 10 }, { 10, 11 }, { 10, 12 }, { 12, 13 }, { 14, 19 }, { 14, 20 }, { 15, 16 }, { 16, 17 }, { 17, 18 }, { 18, 19 }, { 19, 20 } },
      figure = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 22, 23, 24, 25 } },
}

local byId, byLevel = {}, {}
for _, entry in ipairs(CAT.entries) do
    byId[entry.id] = entry
    if entry.level then byLevel[entry.level] = entry end
    entry.isFigure = {}
    for _, k in ipairs(entry.figure or {}) do entry.isFigure[k] = true end
end

function CAT.Get(id) return byId[id] end

--- Sternbild des Kampagnenlevels (nil für normale Level).
function CAT.ForLevel(level) return byLevel[level] end

--- Prüft ein Sternbild wie den Zielzustand eines Levels (GDD 5.3): konfliktfrei, Abstände, zusammenhängend,
--- gültige Kanten, jeder Stern mit mindestens zwei Linien (E-SW11). Rückgabe true oder false, Grund.
function CAT.Validate(entry)
    local Logic = ArcadiaNexus.SW_Logic
    local geo = ArcadiaNexus.SW_Config.geo
    if type(entry) ~= "table" or type(entry.id) ~= "string" or type(entry.nodes) ~= "table"
        or type(entry.edges) ~= "table" then return false, "form" end
    local n, seen = #entry.nodes, {}
    for _, e in ipairs(entry.edges) do
        local a, b = e[1], e[2]
        if type(a) ~= "number" or type(b) ~= "number" or a >= b or a < 1 or b > n then return false, "edge" end
        if seen[a * 100 + b] then return false, "duplicate" end
        seen[a * 100 + b] = true
    end
    if Logic.ConflictCount(entry.nodes, entry.edges) ~= 0 then return false, "conflicts" end
    if not Logic.LayoutOk(entry.nodes, geo.TARGET_GAP) then return false, "layout" end
    if not Logic.Connected(n, entry.edges) then return false, "disconnected" end
    for _, d in ipairs(Logic.Degrees(n, entry.edges)) do
        if d < 2 then return false, "degree" end
    end
    for _, k in ipairs(entry.figure or {}) do
        if not entry.edges[k] then return false, "figure" end
    end
    return true
end

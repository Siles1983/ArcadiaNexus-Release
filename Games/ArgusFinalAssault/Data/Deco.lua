local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – platzierte Deko (Phase 5, Schritt 11.5, E-11-3)
    Games/ArgusFinalAssault/Data/Deco.lua

    Levelfeld deco = { { asset, cell, x, at, scale, depth, flip, rot }, … } – reine Optik, die Simulation liest es nie.
      asset  Kapitelblatt afa_props_c1…c5 (cell prop_1…prop_4) oder Einzelstück afa_setpiece_argus (ohne cell)
      x      Mitte in WE (0…fieldW)
      at     Bodenzeit in s, zu der das Objekt den oberen Feldrand erreicht (Unterkante = Oberkante des Felds, ohne
             Drehung). Bodenzeit = zurückgelegter Boden / Grundtempo (st.scrollDist / st.scrollBase, wie der
             Hintergrund): bei Scroll-Stopp und Rampen bleibt das Objekt an seiner Stelle im Boden.
      scale  Größe = Grundgröße des Assets (WE) × scale (Standard 1)
      depth  Tempo = speed × depth (wie die Zufallsdeko mit midSpeed × Tiefe) und Abdunklung (fern dunkler); Standard 0,6
      flip   waagerecht gespiegelt; rot = Drehung in Grad (0…359, gegen den Uhrzeigersinn)
    decoAuto = false schaltet die Zufallsdeko des Kapitels ab (Render/Backdrop.lua); platzierte Deko zeigt jede
    Effektstufe, sie ist Leveldesign. Validate.lua prüft Felder, Anzahl und gleichzeitig sichtbare Objekte.
    speed muss gleich Config.backdrops[*].midSpeed sein (Prüfung in afa_render).
]]

local Data = ArcadiaNexus.AFA_Data
local floor = math.floor

local Deco = {
    speed = 22,                         -- WE/s bei depth 1 (= midSpeed der mittleren Ebene)
    depth = { 0.2, 1.0 }, defaultDepth = 0.6,
    scale = { 0.25, 4 },
    atMin = -60,                        -- s: schon zu Beginn im Feld
    dark = { 0.4, 0.8 },                -- Abdunklung nah … fern (wie propLayer.dark)
    maxCount = 200,                     -- Objekte je Level
    maxVisible = 24,                    -- gleichzeitig sichtbar (Validator)
    assets = {
        afa_props_c1 = { size = 128, cells = { "prop_1", "prop_2", "prop_3", "prop_4" } },
        afa_props_c2 = { size = 128, cells = { "prop_1", "prop_2", "prop_3", "prop_4" } },
        afa_props_c3 = { size = 128, cells = { "prop_1", "prop_2", "prop_3", "prop_4" } },
        afa_props_c4 = { size = 128, cells = { "prop_1", "prop_2", "prop_3", "prop_4" } },
        afa_props_c5 = { size = 128, cells = { "prop_1", "prop_2", "prop_3", "prop_4" } },
        afa_setpiece_argus = { size = 256 },
    },
    order = { "afa_props_c1", "afa_props_c2", "afa_props_c3", "afa_props_c4", "afa_props_c5", "afa_setpiece_argus" },
    FIELDS = { asset = true, cell = true, x = true, at = true, scale = true, depth = true, flip = true, rot = true },
}
Data.Deco = Deco

--- Palette: { { asset, cell }, … } in fester Reihenfolge (20 Kapitelzellen, dann das Einzelstück).
function Deco.Palette()
    local out = {}
    for _, a in ipairs(Deco.order) do
        local def = Deco.assets[a]
        if def.cells then
            for _, c in ipairs(def.cells) do out[#out + 1] = { asset = a, cell = c } end
        else
            out[#out + 1] = { asset = a }
        end
    end
    return out
end

function Deco.Size(d)
    local def = Deco.assets[d.asset]
    return (def and def.size or 128) * (d.scale or 1)
end

function Deco.Depth(d) return d.depth or Deco.defaultDepth end

--- Halbe Ausdehnung für Sichtbarkeit (gedreht bis zur Diagonale).
function Deco.Extent(d)
    local s = Deco.Size(d) / 2
    local r = d.rot or 0
    if r % 90 ~= 0 then s = s * 1.4143 end
    return s
end

--- Mittelpunkt y in WE bei Bodenzeit g.
function Deco.Y(d, g, fieldH)
    return fieldH + Deco.Size(d) / 2 - (g - (d.at or 0)) * Deco.speed * Deco.Depth(d)
end

--- at so, dass die Mitte bei Bodenzeit g auf Höhe y liegt (Umkehrung von Y).
function Deco.AtFor(d, g, y, fieldH)
    return g - (fieldH + Deco.Size(d) / 2 - y) / (Deco.speed * Deco.Depth(d))
end

--- Sichtbarkeit als Bodenzeit-Spanne [von, bis).
function Deco.Span(d, fieldH)
    local v, half, e = Deco.speed * Deco.Depth(d), Deco.Size(d) / 2, Deco.Extent(d)
    local at = d.at or 0
    return at - (e - half) / v, at + (fieldH + half + e) / v
end

--- Abdunklung 0…1 (Farbfaktor): nah heller.
function Deco.Shade(d)
    local lo, hi = Deco.depth[1], Deco.depth[2]
    local near = (Deco.Depth(d) - lo) / (hi - lo)
    return 1 - (Deco.dark[2] - (Deco.dark[2] - Deco.dark[1]) * near)
end

--- Höchstzahl gleichzeitig sichtbarer Objekte und die Bodenzeit, zu der sie erreicht wird.
function Deco.PeakVisible(list, fieldH)
    local ev = {}
    for _, d in ipairs(list or {}) do
        local a, b = Deco.Span(d, fieldH)
        ev[#ev + 1] = { a, 1 }
        ev[#ev + 1] = { b, -1 }
    end
    table.sort(ev, function(p, q) if p[1] ~= q[1] then return p[1] < q[1] end return p[2] < q[2] end)
    local n, peak, at = 0, 0, nil
    for _, e in ipairs(ev) do
        n = n + e[2]
        if n > peak then peak, at = n, e[1] end
    end
    return peak, at and floor(at * 10 + 0.5) / 10 or nil
end

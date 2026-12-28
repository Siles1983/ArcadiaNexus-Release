-- ============================================================
--  AlienDefense – Waves.lua
--  Die 30 Wellen (GDD §7), ihr Punktwert (GDD §9) und die Endlos-Wellen.
--  Prüfung nach jeder Änderung: _tools/aliendefense_waves.py
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
local Logic = ArcadiaNexus.AD_Logic

-- S Späher, D Sturzflieger, B Bomber, P Panzer, H Heiler; boss = Kennung aus Foes.lua
Logic.WAVES = {
    { S = 10 }, { S = 14 }, { S = 10, D = 3 }, { S = 12, D = 4 }, { S = 10, B = 2 },
    { S = 14, D = 4 }, { S = 8, D = 4, B = 3 }, { S = 16, B = 3 }, { S = 12, D = 6, B = 3 }, { S = 6, boss = "HOOK" },
    { S = 10, P = 2 }, { S = 12, D = 4, P = 2 }, { S = 8, B = 4, P = 2 }, { S = 4, D = 12 }, { S = 10, P = 4 },
    { S = 8, D = 4, B = 4, P = 2 }, { S = 6, B = 6, P = 2 }, { S = 10, D = 6, P = 4 }, { S = 8, D = 4, B = 4, P = 4 }, { D = 6, boss = "SHEEP" },
    { S = 12, P = 2, H = 1 }, { S = 10, D = 6, H = 2 }, { S = 6, B = 4, P = 4, H = 1 }, { S = 4, D = 14 }, { S = 8, P = 6, H = 2 },
    { S = 6, D = 4, B = 6, H = 2 }, { S = 8, D = 6, P = 4, H = 2 }, { S = 4, B = 8, P = 4, H = 2 }, { S = 6, D = 6, B = 4, P = 6, H = 2 },
    { S = 6, D = 4, boss = "CLAIM" },
}
Logic.WAVE_COUNT = #Logic.WAVES
Logic.MAX_FOES   = 24                           -- je Angriff
Logic.ASSAULTS   = 2                            -- normale Wellen kommen in zwei Angriffen, Bosswellen in einem
Logic.SQUAD_GAP, Logic.ASSAULT_REST = 3.5, 6     -- Sekunden zwischen Trupps; so viele Gegner dürfen beim zweiten Angriff noch da sein
Logic.ROW_ORDER  = { "H", "B", "S", "D", "P" }     -- von oben nach unten; Panzer schirmen die anderen ab
Logic.SLOT_W, Logic.SLOT_H, Logic.SLOT_TOP, Logic.PER_ROW = 50, 36, 34, 8

-- Höchstwert je Welle bis 1.3.0 (alle Abschüsse plus 500). Dadurch bleiben die Bestenlisten vergleichbar.
Logic.WAVE_VALUES = {
    easy   = { 770, 924, 1028, 1020, 1148, 928, 968, 1298, 1214, 1182, 1145, 1155, 1124, 1414, 1367, 1538, 1256, 1796, 1298, 2047,
               2240, 1798, 2453, 2825, 3140, 3401, 3743, 4303, 4556, 5756 },
    normal = { 824, 1033, 1145, 1151, 1310, 1033, 1076, 1487, 1385, 1364, 1292, 1322, 1280, 1638, 1571, 1787, 1436, 2133, 1478, 2429,
               2675, 2118, 2918, 3388, 3776, 4140, 4512, 5259, 5570, 7052 },
    hard   = { 1040, 1361, 1556, 1558, 1796, 1375, 1436, 2120, 1928, 1892, 1790, 1833, 1748, 2348, 2234, 2600, 2012, 3127, 2096, 3620,
               3980, 3118, 4406, 5187, 5780, 6350, 6986, 8161, 8612, 11084 },
}
local BOSS_ORDER = { "HOOK", "SHEEP", "CLAIM" }

function Logic:WaveValue(diff, wave) return self.WAVE_VALUES[diff][wave] or self.WAVE_VALUES[diff][20] end

--- Kapitel 1 bis 3; Endlos bleibt im letzten.
function Logic:Chapter(wave) return math.min(3, math.floor((wave - 1) / 10) + 1) end

--- Zusammensetzung einer Welle. Endlos wiederholt Kapitel 3 mit mehr Gegnern (Grenze MAX_FOES) und wechselnden Bossen.
function Logic:WaveDef(wave)
    if wave <= self.WAVE_COUNT then return self.WAVES[wave], 0 end
    local loop = math.floor((wave - 1) / 10) - 2
    local def = self:Copy(self.WAVES[21 + (wave - 1) % 10])
    if def.boss then def.boss = BOSS_ORDER[(loop - 1) % 3 + 1] end
    local total = 0
    for _, kind in ipairs(self.ROW_ORDER) do total = total + (def[kind] or 0) end
    for _, kind in ipairs({ "S", "D", "B" }) do
        local more = math.min(def[kind] and loop or 0, self.MAX_FOES - total)
        if more > 0 then def[kind], total = def[kind] + more, total + more end
    end
    return def, loop
end

--- Härte 0 bis 1 über die 30 Wellen, im Endlos-Modus bis höchstens 1,35.
function Logic:Heat(wave)
    if wave <= self.WAVE_COUNT then return (wave - 1) / (self.WAVE_COUNT - 1) end
    return math.min(1.35, 1 + (wave - self.WAVE_COUNT) * 0.015)
end

--- Reihen zu höchstens acht Gegnern bilden; jede Reihe ist ein Trupp und fliegt gemeinsam ein.
function Logic:BuildWave(s)
    local def, loop = self:WaveDef(s.wave)
    local rows, row = {}, nil
    for _, kind in ipairs(self.ROW_ORDER) do
        if kind == "P" then row = nil end
        for _ = 1, def[kind] or 0 do
            if not row or #row >= self.PER_ROW then row = {}; rows[#rows + 1] = row end
            row[#row + 1] = kind
        end
    end
    s.squads, s.squadT, s.restT, s.weightTotal, s.weightDone, s.boss = {}, 0, 0, 0, 0, nil
    local crate
    for n = 1, #rows * (def.boss and 1 or self.ASSAULTS) do
        local r = (n - 1) % #rows + 1
        local kinds = rows[r]
        local squad = { gap = n == 1 and 0 or self.SQUAD_GAP, assault = n > 1 and r == 1 or nil, side = n % 2 == 1 and -1 or 1, foes = {} }
        for c, kind in ipairs(kinds) do
            squad.foes[c] = { kind = kind, sx = self.FIELD_W / 2 + (c - (#kinds + 1) / 2) * self.SLOT_W, sy = self.SLOT_TOP + (r - 1) * self.SLOT_H }
            s.weightTotal = s.weightTotal + self.FOES[kind].weight
        end
        -- Kistenträger: fest der mittlere Gegner des ersten Trupps, der angreifen kann, ab Welle 2
        local mid = squad.foes[math.ceil(#kinds / 2)]
        if not crate and s.wave > 1 and (mid.kind == "S" or mid.kind == "D") then mid.crate, crate = true, true end
        s.squads[n] = squad
    end
    if def.boss then
        s.weightTotal = s.weightTotal * 2           -- der Boss ist so viel wert wie sein ganzes Gefolge
        s.squads[#s.squads + 1] = { gap = 4, boss = def.boss, loop = loop }
    end
end

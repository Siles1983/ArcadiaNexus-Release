local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Kegfall
    Games/Kegfall/LevelFormat.lua
    Lesen und Prüfen der Level (docs/GDD/Kegfall/01_GDD.md §12 und §13). Von Logik, Editor und Tests gemeinsam benutzt.

    Feld 14 × 13 Kacheln zu 32 px. Spalten x und Zeilen y ab 0 von links oben. „Etage y“ ist die Oberkante der Zeile y;
    wer dort steht, füllt die Kachel darüber (Zeile y - 1).
    Zeichen (Halle 1): . Luft, = Träger, H Leiter (ganz oben zugleich Träger), S Start, E Ausgang, 1–4 Ventil, P Rohr,
    A–D Weiche (über dem Träger) oder Klappe (im Träger), a–d Hebel dazu, % Bretterwand.
    pipes = { { x, dir = "left"/"right", valve, first, every } }, gear = { A = "left"/"right" (Weiche) oder "open"/"closed" (Klappe) }.
    Die Zeichen für Halle 2 und 3 kommen mit diesen Hallen dazu.
]]

ArcadiaNexus.KF_LevelFormat = {}
local F = ArcadiaNexus.KF_LevelFormat

F.W, F.H, F.TILE = 14, 13, 32
F.GOALS = { valves = true, hops = true, pressure = true, load = true }
F.FLIP = { left = "right", right = "left", open = "closed", closed = "open" }
F.PAR = { 10, 300 }
F.FIRST = { 0.6, 10 }     -- erstes Fass; das Rohr rüttelt 0,6 s vorher
F.EVERY = { 1.6, 10 }     -- Takt auf Normal
F.PRESSURE = { 15, 180 }  -- Ziel Kessel: Sekunden bis zum vollen Druck
F.NEED = { 1, 8 }         -- Ziel Verladen: Fässer für den Karren

local KNOWN = "^[%.=HSEP1-4A-Da-d%%h#XU%^~<>]+$"
local ON_FLOOR = "^[SE1-4a-d%%hXU%^]$"
local BEAM = { ["="] = true, ["~"] = true, ["<"] = true, [">"] = true }

local function Key(x, y) return y * 100 + x end
F.Key = Key

function F.Symbol(def, x, y)
    local row = def.grid[y + 1]
    return x >= 0 and x < F.W and row and row:sub(x + 1, x + 1) or ""
end
local Symbol = F.Symbol

-- ============================================================
-- Lesen
-- ============================================================
--- Zerlegt ein Level in Nachschlagetabellen. Die Karte ändert sich im Spiel nicht mehr; Stellungen und Wände stehen im Board.
---   floor[key]  true oder Buchstabe der Klappe        ladder[key]  Leiterkachel
---   valves, levers, switches, flaps, planks [key] = Zeichen       pipes  Liste wie im Level, dazu y (valve "0" = nicht abzustellen)
---   foam, solid, bumpers, carts, vents, hops [key] = true          belts[key]  1 oder -1
---   lifts  Liste { x, top, bottom } (Etagen)                       liftAt[x]   Nummer des Aufzugs in dieser Spalte
function F.Parse(def)
    local map = { floor = {}, ladder = {}, valves = {}, levers = {}, switches = {}, flaps = {}, planks = {}, pipes = {}, valveCount = 0,
        foam = {}, solid = {}, bumpers = {}, carts = {}, vents = {}, hops = {}, hopCount = 0, belts = {}, lifts = {}, liftAt = {} }
    local pipeRow = {}
    for y = 0, F.H - 1 do
        for x = 0, F.W - 1 do
            local ch, key = Symbol(def, x, y), Key(x, y)
            if BEAM[ch] then
                map.floor[key] = true
                if ch == "~" then map.foam[key] = true elseif ch ~= "=" then map.belts[key] = ch == ">" and 1 or -1 end
            elseif ch == "H" then
                map.ladder[key] = true
                if Symbol(def, x, y - 1) ~= "H" or BEAM[Symbol(def, x - 1, y)] or BEAM[Symbol(def, x + 1, y)] then map.floor[key] = true end
            elseif ch == "S" then map.start = { x = x, y = y }
            elseif ch == "E" then map.exit = { x = x, y = y }
            elseif ch == "P" then pipeRow[x] = y
            elseif ch == "%" then map.planks[key] = true
            elseif ch == "#" then map.solid[key] = true
            elseif ch == "X" then map.bumpers[key] = true
            elseif ch == "U" then map.carts[key] = true
            elseif ch == "^" then map.vents[key] = true
            elseif ch == "h" then map.hops[key] = true; map.hopCount = map.hopCount + 1
            elseif ch:find("^[1-4]$") then map.valves[key] = ch; map.valveCount = map.valveCount + 1
            elseif ch:find("^[a-d]$") then map.levers[key] = ch:upper()
            elseif ch:find("^[A-D]$") then
                local state = def.gear and def.gear[ch]
                if state == "open" or state == "closed" then map.flaps[key] = ch; map.floor[key] = ch
                else map.switches[key] = ch end
            end
        end
    end
    for i, p in ipairs(def.pipes or {}) do
        map.pipes[i] = { x = p.x, y = pipeRow[p.x] or 0, dir = p.dir == "left" and -1 or 1, valve = tostring(p.valve), first = p.first, every = p.every }
    end
    for i, lift in ipairs(def.lifts or {}) do
        map.lifts[i] = { x = lift.x, top = lift.top, bottom = lift.bottom }
        map.liftAt[lift.x] = i
    end
    return map
end

--- Aufbau als Zeichenkette. Ein unterbrochenes Level geht nur weiter, wenn sie noch stimmt.
function F.Signature(def)
    local out = { def.goal, table.concat(def.grid, "/") }
    for _, p in ipairs(def.pipes) do out[#out + 1] = string.format("%d%s%d:%.2f:%.2f", p.x, p.dir, p.valve, p.first, p.every) end
    for _, letter in ipairs({ "A", "B", "C", "D" }) do out[#out + 1] = def.gear and def.gear[letter] or "-" end
    for _, l in ipairs(def.lifts or {}) do out[#out + 1] = string.format("L%d:%d:%d", l.x, l.top, l.bottom) end
    if def.goal == "pressure" then out[#out + 1] = "D" .. def.pressure elseif def.goal == "load" then out[#out + 1] = "U" .. def.need end
    return table.concat(out, "|")
end

-- ============================================================
-- Boden, Leitern, Wände (auch von der Logik benutzt)
-- ============================================================
--- Trägt Etage y in Spalte x? gear = Stellungen der Klappen.
function F.Floor(map, gear, x, y)
    local f = map.floor[Key(x, y)]
    if f == nil then return false end
    return f == true or gear[f] == "closed"
end

--- Wie Floor, zählt aber auch die Plattform eines Aufzugs an ihrer oberen Haltestelle. Nur für Wege, nicht für die Physik.
function F.Stand(map, gear, x, y)
    local lift = map.lifts[map.liftAt[x]]
    return lift ~= nil and lift.top == y or F.Floor(map, gear, x, y)
end

--- Versperrt eine Bretterwand oder Mauer die Kachel? Beide reichen bis zum nächsten Träger darüber, höchstens zwei Kacheln:
--- Der Sprung ist höher als eine Kachel, sonst käme man darüber hinweg.
function F.Blocked(map, gear, walls, x, y)
    local here, below = Key(x, y), Key(x, y + 1)
    if walls[here] or map.solid[here] then return true end
    return (walls[below] or map.solid[below]) == true and not F.Floor(map, gear, x, y + 1)
end

--- Nächste Etage auf der Leiter in Spalte x ab Etage y; step -1 hoch, 1 runter. nil ohne Leiter.
function F.LadderTo(map, gear, x, y, step)
    local k = step < 0 and y - 1 or y
    while map.ladder[Key(x, k)] do
        local floor = step < 0 and k or k + 1
        if F.Floor(map, gear, x, floor) then return floor end
        k = k + step
    end
    return nil
end

--- Alle Züge der Figur von Etage y in Spalte x: { x, y, art, richtung, sekunden }, art = "walk", "jump", "climb" oder "lift".
--- Grundlage sind die gemessenen Sprungwerte (Entwurf §2): eine Reihe hoch, eine Kachel Lücke sicher, zwei Reihen tief.
--- wide = true nimmt auch Lücken von zwei Kacheln auf (nur auf den letzten 14 px zu schaffen).
function F.Routes(map, gear, walls, x, y, wide)
    local out = {}
    local function Add(nx, ny, kind, dir, cost)
        if nx >= 0 and nx < F.W and (kind == "jump" and F.Floor or F.Stand)(map, gear, nx, ny) and not F.Blocked(map, gear, walls, nx, ny - 1) then
            out[#out + 1] = { nx, ny, kind, dir, cost }
            return true
        end
    end
    local lift = map.lifts[map.liftAt[x]]
    if lift and (y == lift.top or y == lift.bottom) then
        Add(x, lift.top + lift.bottom - y, "lift", 0, (lift.bottom - lift.top) * F.TILE / 40 + 3)
        if y == lift.top then      -- von der Plattform nur zur Seite hinunter
            for d = -1, 1, 2 do if F.Floor(map, gear, x + d, y) then Add(x + d, y, "walk", d, 0.34) end end
            return out
        end
    end
    for d = -1, 1, 2 do
        if x + d >= 0 and x + d < F.W and not F.Blocked(map, gear, walls, x + d, y - 1) then
            if F.Stand(map, gear, x + d, y) then Add(x + d, y, "walk", d, 0.34)
            else
                for drop = 1, 2 do
                    if F.Floor(map, gear, x + d, y + drop) then Add(x + d, y + drop, "walk", d, 0.8); break end
                end
                if not F.Blocked(map, gear, walls, x + 2 * d, y - 1) then
                    Add(x + 2 * d, y, "jump", d, 0.9)
                    Add(x + 2 * d, y - 1, "jump", d, 1.0)
                    if wide and not F.Floor(map, gear, x + 2 * d, y) then Add(x + 3 * d, y, "jump", d, 1.0) end
                end
            end
            if F.Floor(map, gear, x + d, y - 1) then Add(x + d, y - 1, "jump", d, 0.9) end
        end
        local floor = F.LadderTo(map, gear, x, y, d)
        if floor then Add(x, floor, "climb", d, math.abs(floor - y) * 0.5 + 0.1) end
    end
    return out
end

-- ============================================================
-- Prüfen
-- ============================================================
local function Num(n, range) return type(n) == "number" and n >= range[1] and n <= range[2] end

--- Lange Träger (ab zwölf Kacheln) von oben nach unten und die Seite, an der sie verbunden sind.
local function Zigzag(map, gear)
    local long = {}
    for y = 0, F.H - 1 do
        local run = 0
        for x = 0, F.W - 1 do
            run = F.Floor(map, gear, x, y) and run + 1 or 0
            if run == 12 then long[#long + 1] = y end
        end
    end
    local before
    for i = 2, #long do
        local left, right, middle
        for x = 0, F.W - 1 do
            local through = true
            for y = long[i - 1], long[i] - 1 do through = through and map.ladder[Key(x, y)] == true end
            if through then if x <= 3 then left = true elseif x >= 10 then right = true else middle = true end end
        end
        local side = not middle and (left and not right and "left" or right and not left and "right") or nil
        if side and before and side ~= before then return long[i] end
        before = side
    end
end

--- Liste der Fehler: { key = Textschlüssel, x, y }. Leer heißt spielbar aufgebaut; ob es schaffbar ist, prüft kegfall_workshop.py.
function F.Validate(def)
    local errors = {}
    local function Bad(key, x, y) errors[#errors + 1] = { key = key, x = x, y = y } end
    if type(def.grid) ~= "table" or #def.grid ~= F.H then Bad("size"); return errors end
    for y = 1, F.H do
        if type(def.grid[y]) ~= "string" or #def.grid[y] ~= F.W then Bad("size", 0, y - 1); return errors end
        if not def.grid[y]:find(KNOWN) then Bad("symbol", 0, y - 1); return errors end
    end
    if not F.GOALS[def.goal] then Bad("goal") end
    if not Num(def.par, F.PAR) then Bad("par") end

    local count, spots = {}, {}
    for y = 0, F.H - 1 do
        for x = 0, F.W - 1 do
            local ch = Symbol(def, x, y)
            count[ch] = (count[ch] or 0) + 1
            spots[#spots + 1] = { ch, x, y }
        end
    end
    if count.S ~= 1 then Bad("start") end
    if count.E ~= 1 then Bad("exit") end

    -- Zum Ziel gehört genau das Passende im Feld. Bei Hopfen und Verladen laufen alle Rohre durch: Ein Ventil könnte
    -- die Fässer abstellen, die das Level noch braucht.
    local withValves = def.goal == "valves" or def.goal == "pressure"
    if (def.goal == "hops") ~= (count.h ~= nil) or (def.goal == "load") ~= (count.U ~= nil) or (count.U or 0) > 1
        or def.goal == "pressure" and not Num(def.pressure, F.PRESSURE) or def.goal == "load" and not Num(def.need, F.NEED) then Bad("goal_field") end

    -- Hebel, Weichen und Klappen
    local gear = type(def.gear) == "table" and def.gear or {}
    for _, letter in ipairs({ "A", "B", "C", "D" }) do
        local part, lever, state = count[letter] ~= nil, count[letter:lower()] ~= nil, gear[letter]
        if part ~= lever then Bad("lever") end
        if part ~= (F.FLIP[state] ~= nil) then Bad("gear") end
    end
    if #errors > 0 then return errors end

    -- Rohre und Ventile
    local map = F.Parse(def)
    local closed, piped = {}, {}
    for letter, state in pairs(gear) do closed[letter] = (state == "open" or state == "closed") and "closed" or state end
    local pipes = type(def.pipes) == "table" and def.pipes or {}
    if #pipes ~= (count.P or 0) or #pipes == 0 then Bad("pipes") end
    for _, p in ipairs(pipes) do
        local row
        for y = 0, F.H - 1 do if Symbol(def, p.x, y) == "P" then row = y end end
        if not row or p.dir ~= "left" and p.dir ~= "right" or not Num(p.first, F.FIRST) or not Num(p.every, F.EVERY)
            or withValves and not count[tostring(p.valve)] or not withValves and p.valve ~= 0 then Bad("pipe_data", p.x, row)
        else
            piped[tostring(p.valve)] = true
            local y = row + 1
            while y < F.H and not F.Floor(map, closed, p.x, y) do y = y + 1 end
            if map.ladder[Key(p.x, y)] or map.start.x == p.x and map.start.y + 1 == y or map.liftAt[p.x] then Bad("pipe_above", p.x, row) end
        end
    end
    local numbers = 0
    for i = 1, 4 do
        local n = count[tostring(i)] or 0
        numbers = numbers + n
        if n > 1 or n == 1 and not piped[tostring(i)] then Bad("valve") end
    end
    if (numbers > 0) ~= withValves then Bad("valve") end

    -- Aufzug: leerer Schacht über festem Boden, oben auf mindestens einer Seite ein Träger
    for _, l in ipairs(type(def.lifts) == "table" and def.lifts or {}) do
        local ok = l.x >= 0 and l.x < F.W and l.top >= 1 and l.bottom < F.H and l.bottom - l.top >= 2 and F.Floor(map, closed, l.x, l.bottom)
            and (F.Floor(map, closed, l.x - 1, l.top) or F.Floor(map, closed, l.x + 1, l.top))
        for y = l.top - 1, l.bottom - 1 do ok = ok and Symbol(def, l.x, y) == "." end
        if not ok then Bad("lift", l.x, l.top) end
    end

    -- Boden unter allem, was steht; Leitern brauchen oben und unten Boden
    for _, s in ipairs(spots) do
        local ch, x, y = s[1], s[2], s[3]
        if (ch:find(ON_FLOOR) or map.switches[Key(x, y)]) and not F.Floor(map, closed, x, y + 1) then Bad("no_floor", x, y) end
        if ch == "H" then
            if Symbol(def, x, y - 1) ~= "H" and not F.Floor(map, closed, x - 1, y) and not F.Floor(map, closed, x + 1, y) then Bad("ladder", x, y) end
            if Symbol(def, x, y + 1) ~= "H" and not F.Floor(map, closed, x, y + 1) then Bad("ladder", x, y) end
        end
    end

    -- Lücken von genau zwei Kacheln: nicht in Halle 1, sonst nur mit Auffangboden. Offene Klappen zählen als Lücke.
    local opened = {}
    for letter, state in pairs(closed) do opened[letter] = state == "closed" and "open" or state end
    for y = 0, F.H - 1 do
        for x = 0, F.W - 4 do
            if F.Floor(map, opened, x, y) and not F.Floor(map, opened, x + 1, y) and not F.Floor(map, opened, x + 2, y) and F.Floor(map, opened, x + 3, y) then
                local caught = def.hall ~= 1
                for gx = x + 1, x + 2 do
                    caught = caught and (F.Floor(map, opened, gx, y + 1) or F.Floor(map, opened, gx, y + 2))
                end
                if not caught then Bad("gap", x + 1, y) end
            end
        end
    end
    local zig = Zigzag(map, closed)
    if zig then Bad("zigzag", 0, zig) end
    if #errors > 0 then return errors end

    -- Alles erreichbar, wenn die Klappen zu und die Bretter weg sind
    local seen, list = { [Key(map.start.x, map.start.y + 1)] = true }, { { map.start.x, map.start.y + 1 } }
    local i = 1
    while list[i] do
        for _, to in ipairs(F.Routes(map, closed, {}, list[i][1], list[i][2])) do
            local key = Key(to[1], to[2])
            if not seen[key] then seen[key] = true; list[#list + 1] = to end
        end
        i = i + 1
    end
    for _, s in ipairs(spots) do
        if s[1]:find("^[E1-4a-dh]$") and not seen[Key(s[2], s[3] + 1)] then Bad("unreachable", s[2], s[3]) end
    end
    return errors
end

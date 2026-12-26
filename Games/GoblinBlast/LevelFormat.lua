local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Goblin Blast
    Games/GoblinBlast/LevelFormat.lua
    Kampagnenlevel aus Text (docs/GDD/GoblinBlast/01_GDD.md §11): lesen, prüfen, vergleichen.
    Reine Daten, ohne UI. Benutzt von CampaignLogic.lua, dem Editor (/angbedit) und den Tests.

    Level = { hall, name_de, name_en, tip_de, tip_en, goal = "enemies"|"exit"|"target"|"escape"|"boss",
              par = Sekunden, fuse = Sekunden der Zündschnur (nur Flucht),
              start = { radius, bombs, speed, kick, remote, shield }, grid = { 11 Zeilen zu 13 Zeichen },
              items = { { x, y, kind } }, extra = { normal = { { x, y, kind } }, hard = { … } } }
    Koordinaten zählen ab 0, links oben, wie im Spielfeld. extra.normal gilt ab Normal, also auch auf Schwer.

    Zeichen: # Mauer, . Boden, S Start, w Holzkiste, i Eisenkiste, p Pulverfass, X Kiste mit Ausgang, E offener Ausgang,
             T Tresor, K Kessel, < > ^ v Förderband, = Schiene, H Haltestelle auf der Schiene, L Lore auf der Schiene,
             k Kobold, r Ratte, o Oger, g Geist, b Bombengoblin, B Boss der Halle (in Halle 3 auf der Schiene).
]]

ArcadiaNexus.GB_LevelFormat = {}
local F = ArcadiaNexus.GB_LevelFormat

F.W, F.H = 13, 11
F.MAX_ENEMIES = 8
F.GOALS   = { enemies = true, exit = true, target = true, escape = true, boss = true }
F.ENEMY   = { k = "kobold", r = "rat", o = "ogre", g = "ghost", b = "bomber" }          -- Zeichen → Art
F.BOSS    = { "ratking", "powderogre", "cartbaron", "overseer" }                        -- je Halle
F.ITEMS   = { radius = true, bombs = true, speed = true, kick = true, remote = true, shield = true }
F.GEAR    = { "kick", "remote", "shield" }                                              -- an/aus in start
F.TARGETS = { T = "safe", K = "kettle" }
F.BELTS   = { ["<"] = "left", [">"] = "right", ["^"] = "up", v = "down" }
F.SYMBOLS = "#.SwipXETK<>^v=HLkrogbB"
F.LIMITS  = { radius = { 1, 6 }, bombs = { 1, 5 }, speed = { 4.5, 6 } }
F.FUSE    = { 30, 120 }
F.STATIONS = 3                                                                          -- Haltestellen des Lorenbarons

-- Zelltypen wie in GB_Logic und CampaignLogic; alles andere ist Boden
local CELL = { ["#"] = 1, w = 2, X = 2, i = 3, p = 5, T = 6, K = 6 }

local STEPS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function Symbol(def, x, y)
    local row = def.grid[y + 1]
    return type(row) == "string" and row:sub(x + 1, x + 1) or ""
end
F.Symbol = Symbol

--- Versperrt den Weg, bis es gesprengt ist.
local function IsCrate(ch) return ch == "w" or ch == "X" or ch == "i" or ch == "p" end

local function IsRail(def, x, y)
    local ch = Symbol(def, x, y)
    return ch == "=" or ch == "H" or ch == "L" or ch == "B" and F.BOSS[def.hall] == "cartbaron"
end

--- Zusätzliche Gegner einer Schwierigkeit in fester Reihenfolge.
function F.Extras(def, difficulty)
    local out, extra = {}, def.extra or {}
    if difficulty ~= "easy" then for _, e in ipairs(extra.normal or {}) do out[#out + 1] = e end end
    if difficulty == "hard" then for _, e in ipairs(extra.hard or {}) do out[#out + 1] = e end end
    return out
end

--- Kennung des Aufbaus. Ein laufendes Level wird nur fortgesetzt, wenn sie noch stimmt.
function F.Signature(def)
    local parts = { def.goal, tostring(def.par), tostring(def.fuse), tostring(def.hall), table.concat(def.grid, "") }
    local start = def.start or {}
    parts[#parts + 1] = table.concat({ start.radius or 2, start.bombs or 1, start.speed or 4.5 }, ",")
    for _, key in ipairs(F.GEAR) do if start[key] then parts[#parts + 1] = key end end
    for _, it in ipairs(def.items or {}) do parts[#parts + 1] = it.x .. "," .. it.y .. it.kind end
    for _, diff in ipairs({ "normal", "hard" }) do
        for _, e in ipairs(def.extra and def.extra[diff] or {}) do parts[#parts + 1] = diff .. e.x .. "," .. e.y .. e.kind end
    end
    return table.concat(parts, "|")
end

-- ============================================================
-- Prüfung: Liste von Meldungen { key, x, y, arg }, leer = in Ordnung
-- ============================================================

--- Felder, die vom Start aus erreichbar sind. through: Kisten gelten als gesprengt.
local function Flood(def, sx, sy, through)
    local seen, list = {}, { { sx, sy } }
    seen[sy * 100 + sx] = true
    local i = 1
    while list[i] do
        local x, y = list[i][1], list[i][2]
        for _, d in ipairs(STEPS) do
            local nx, ny = x + d[1], y + d[2]
            local ch, key = Symbol(def, nx, ny), ny * 100 + nx
            if ch ~= "" and ch ~= "#" and not F.TARGETS[ch] and not seen[key] and (through or not IsCrate(ch)) then
                seen[key] = true
                list[#list + 1] = { nx, ny }
            end
        end
        i = i + 1
    end
    return seen, list
end

--- Schienen: überall höchstens zwei Nachbarn, je Strecke genau eine Lore; beim Lorenbaron ein geschlossener Ring.
local function CheckRails(def, Bad)
    local seen, baron = {}, def.goal == "boss" and F.BOSS[def.hall] == "cartbaron"
    local stations = 0
    for y = 0, F.H - 1 do
        for x = 0, F.W - 1 do
            if IsRail(def, x, y) then
                local near = 0
                for _, d in ipairs(STEPS) do if IsRail(def, x + d[1], y + d[2]) then near = near + 1 end end
                if near < 1 or near > 2 or baron and near ~= 2 then Bad("rail", x, y) end
                if Symbol(def, x, y) == "H" then stations = stations + 1 end
            end
            if IsRail(def, x, y) and not seen[y * 100 + x] then
                local list, i, carts = { { x, y } }, 1, 0
                seen[y * 100 + x] = true
                while list[i] do
                    local cx, cy = list[i][1], list[i][2]
                    local ch = Symbol(def, cx, cy)
                    if ch == "L" or ch == "B" then carts = carts + 1 end
                    for _, d in ipairs(STEPS) do
                        local nx, ny = cx + d[1], cy + d[2]
                        if IsRail(def, nx, ny) and not seen[ny * 100 + nx] then
                            seen[ny * 100 + nx] = true
                            list[#list + 1] = { nx, ny }
                        end
                    end
                    i = i + 1
                end
                if carts ~= 1 then Bad("cart", x, y, carts) end
            end
        end
    end
    if stations ~= (baron and F.STATIONS or 0) then Bad("station", nil, nil, stations) end
end

function F.Validate(def)
    local out = {}
    local function Bad(key, x, y, arg) out[#out + 1] = { key = key, x = x, y = y, arg = arg } end
    if type(def) ~= "table" or type(def.grid) ~= "table" or #def.grid ~= F.H then Bad("size"); return out end
    for y = 1, F.H do
        if type(def.grid[y]) ~= "string" or #def.grid[y] ~= F.W then Bad("size", nil, y - 1); return out end
    end
    if not F.GOALS[def.goal] then Bad("goal") end
    if type(def.par) ~= "number" or def.par < 10 or def.par > 600 then Bad("par") end
    for key, range in pairs(F.LIMITS) do
        local v = def.start and def.start[key]
        if v ~= nil and (type(v) ~= "number" or v < range[1] or v > range[2]) then Bad("gear", nil, nil, key) end
    end

    for _, key in ipairs(F.GEAR) do
        local v = def.start and def.start[key]
        if v ~= nil and v ~= true then Bad("gear", nil, nil, key) end
    end
    if (def.goal == "escape") ~= (def.fuse ~= nil) or def.fuse ~= nil and (type(def.fuse) ~= "number"
        or def.fuse < F.FUSE[1] or def.fuse > F.FUSE[2] or type(def.par) == "number" and def.par >= def.fuse) then Bad("fuse") end

    -- targets: Kacheln, die erreichbar sein müssen; blasts: Sprengziele, neben denen man stehen können muss
    local starts, enemies, bosses, exits, targets, blasts, openExit = {}, 0, 0, 0, {}, {}, false
    for y = 0, F.H - 1 do
        for x = 0, F.W - 1 do
            local ch = Symbol(def, x, y)
            if not F.SYMBOLS:find(ch, 1, true) then Bad("symbol", x, y, ch) end
            if (x == 0 or y == 0 or x == F.W - 1 or y == F.H - 1) and ch ~= "#" then Bad("border", x, y) end
            if ch == "S" then starts[#starts + 1] = { x, y } end
            if F.ENEMY[ch] then enemies = enemies + 1; targets[#targets + 1] = { x, y } end
            if ch == "B" then bosses = bosses + 1; targets[#targets + 1] = { x, y } end
            if F.TARGETS[ch] then blasts[#blasts + 1] = { x, y } end
            if ch == "E" then openExit = true end
            if ch == "X" or ch == "E" then exits = exits + 1; targets[#targets + 1] = { x, y } end
        end
    end
    local wantsExit = def.goal == "exit" or def.goal == "escape"
    if exits ~= (wantsExit and 1 or 0) or def.goal == "escape" and not openExit then Bad("exit") end
    if (def.goal == "target") ~= (#blasts > 0) then Bad("target") end
    CheckRails(def, Bad)
    if def.goal == "boss" and (bosses ~= 1 or not F.BOSS[def.hall]) or def.goal ~= "boss" and bosses > 0 then Bad("boss") end
    if def.goal == "enemies" and enemies == 0 then Bad("no_enemies") end

    local taken = {}
    local all = F.Extras(def, "hard")
    if enemies + bosses + #all > F.MAX_ENEMIES then Bad("too_many", nil, nil, enemies + bosses + #all) end
    for _, e in ipairs(all) do
        local known = false
        for _, kind in pairs(F.ENEMY) do known = known or kind == e.kind end
        if not known or Symbol(def, e.x, e.y) ~= "." or taken[e.y * 100 + e.x] then Bad("extra", e.x, e.y) end
        taken[e.y * 100 + e.x] = true
        targets[#targets + 1] = { e.x, e.y }
    end
    taken = {}
    for _, it in ipairs(def.items or {}) do
        if not F.ITEMS[it.kind] or not (Symbol(def, it.x, it.y) == "w" or Symbol(def, it.x, it.y) == "i") or taken[it.y * 100 + it.x] then Bad("item", it.x, it.y) end
        taken[it.y * 100 + it.x] = true
        targets[#targets + 1] = { it.x, it.y }
    end

    if #starts ~= 1 then Bad("start", nil, nil, #starts); return out end
    local sx, sy = starts[1][1], starts[1][2]
    for _, d in ipairs(STEPS) do
        if IsCrate(Symbol(def, sx + d[1], sy + d[2])) then Bad("start_blocked", sx + d[1], sy + d[2]) end
    end
    -- Platz für die erste Bombe: um eine Ecke oder weiter weg, als sie reicht.
    local _, free = Flood(def, sx, sy, false)
    local radius, safe = def.start and def.start.radius or 2, false
    for i = 1, #free do
        for j = i + 1, #free do
            local dx, dy = math.abs(free[i][1] - free[j][1]), math.abs(free[i][2] - free[j][2])
            if dx > 0 and dy > 0 or dx + dy > radius then safe = true end
        end
    end
    if not safe then Bad("no_cover", sx, sy) end
    local reach = Flood(def, sx, sy, true)
    for _, t in ipairs(targets) do
        if not reach[t[2] * 100 + t[1]] then Bad("unreachable", t[1], t[2]) end
    end
    for _, t in ipairs(blasts) do
        local near = false
        for _, d in ipairs(STEPS) do near = near or reach[(t[2] + d[2]) * 100 + t[1] + d[1]] end
        if not near then Bad("unreachable", t[1], t[2]) end
    end
    return out
end

--- Verlauf der Zündschnur: kürzester Weg vom Start zum Ausgang, Kisten zählen nicht als Hindernis. Liste von { x, y }.
function F.FusePath(def)
    local from, list, start, exit = {}, {}, nil, nil
    for y = 0, F.H - 1 do
        for x = 0, F.W - 1 do
            local ch = Symbol(def, x, y)
            if ch == "S" then start = { x, y } elseif ch == "E" then exit = y * 100 + x end
        end
    end
    if not start or not exit then return {} end
    list[1], from[start[2] * 100 + start[1]] = start, start
    local i = 1
    while list[i] do
        local at = list[i]
        if at[2] * 100 + at[1] == exit then
            local path = {}
            while at ~= start do table.insert(path, 1, at); at = from[at[2] * 100 + at[1]] end
            table.insert(path, 1, start)
            return path
        end
        for _, d in ipairs(STEPS) do
            local x, y = at[1] + d[1], at[2] + d[2]
            local ch = Symbol(def, x, y)
            if ch ~= "" and ch ~= "#" and not F.TARGETS[ch] and not from[y * 100 + x] then
                from[y * 100 + x] = at
                list[#list + 1] = { x, y }
            end
        end
        i = i + 1
    end
    return {}
end

-- ============================================================
-- Lesen
-- ============================================================

--- Zerlegt ein geprüftes Level in Bauteile.
function F.Parse(def, difficulty)
    local out = { grid = {}, enemies = {}, items = {}, belts = {}, rails = {}, stations = {}, carts = {}, targets = {} }
    for y = 0, F.H - 1 do
        out.grid[y] = {}
        for x = 0, F.W - 1 do
            local ch = Symbol(def, x, y)
            out.grid[y][x] = CELL[ch] or 0
            out.belts[y * 100 + x] = F.BELTS[ch]
            if IsRail(def, x, y) then out.rails[y * 100 + x] = true end
            if ch == "H" then out.stations[y * 100 + x] = true end
            if ch == "L" then out.carts[#out.carts + 1] = { x = x, y = y } end
            if F.TARGETS[ch] then out.targets[#out.targets + 1] = { x = x, y = y, kind = F.TARGETS[ch] } end
            if ch == "S" then out.start = { x = x, y = y } end
            if ch == "X" or ch == "E" then out.exit = { x = x, y = y } end
            local kind = F.ENEMY[ch] or ch == "B" and F.BOSS[def.hall]
            if kind then out.enemies[#out.enemies + 1] = { x = x, y = y, kind = kind } end
        end
    end
    for _, e in ipairs(F.Extras(def, difficulty)) do
        out.enemies[#out.enemies + 1] = { x = e.x, y = e.y, kind = e.kind }
    end
    for _, it in ipairs(def.items or {}) do out.items[it.y * 100 + it.x] = it.kind end
    return out
end

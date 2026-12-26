local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Hindernisse (Phase 4K.1)
    Games/ArgusFinalAssault/Sim/Obstacles.lua

    Umsetzungsvertrag §7.9. Hindernisse sind Kreise, die mit dem Hintergrund scrollen (vx, vy je Sekunde). Kollision
    zeitsynchron über die Relativbewegung (Collision.ClosestApproachSq), wie alle Paare der Simulation:
        Gegnerprojektil ↔ Hindernis    Projektil entfällt (kein Treffer; war es nah am Spieler → Streiferprüfung)
        Spielerprojektil ↔ Hindernis   Projektil entfällt, Hindernis verliert LP (vor der Gegnerprüfung: Deckung
                                       wirkt in beide Richtungen)
        Schiff ↔ Hindernis             normaler Treffer, Hindernis verliert 20 % seiner LP (E-4K-3)
    Strahlen (Naaru, Lichtkanone) und die Lichtwelle wirken nicht auf Hindernisse. Grobtest: Hüllrechteck aller
    Hindernisse; Projektile außerhalb werden ohne Paarprüfung übersprungen.
    Form (E-7-1, Phase 7.1): ein Kreis (def.r) oder mehrere Kreise def.circles = { { x, y, r }, … } relativ zur Mitte
    (Ruinen). o.r ist dann der Umkreis aller Kreise: Grobtest je Paar und Hüllrechteck; getroffen ist das Hindernis,
    wenn einer seiner Kreise getroffen ist (zeitsynchron mit demselben Versatz für Anfang und Ende des Schritts).
]]

local Ob = {}
ArcadiaNexus.AFA_Obstacles = Ob

local floor = math.floor
local Col = ArcadiaNexus.AFA_Collision
local PAD = 16                                   -- größter Projektilradius + Weg je Schritt

--- Umkreis eines Hindernistyps: def.r oder der größte Abstand Mitte → Kreisrand über alle def.circles.
function Ob.Radius(def)
    if not def.circles then return def.r end
    local m = 0
    for _, c in ipairs(def.circles) do
        local d = math.sqrt(c[1] * c[1] + c[2] * c[2]) + c[3]
        if d > m then m = d end
    end
    return m
end

--- Trifft ein Kreis mit Radius rad, der sich in diesem Schritt von (x0, y0) nach (x1, y1) bewegt, das Hindernis?
local function Hits(o, x0, y0, x1, y1, rad)
    local rr = o.r + rad
    if Col.ClosestApproachSq(o.px, o.py, o.x, o.y, x0, y0, x1, y1) > rr * rr then return false end
    local cs = o.def.circles
    if not cs then return true end
    for k = 1, #cs do
        local c = cs[k]
        local cx, cy = c[1], c[2]
        rr = c[3] + rad
        if Col.ClosestApproachSq(o.px + cx, o.py + cy, o.x + cx, o.y + cy, x0, y0, x1, y1) <= rr * rr then return true end
    end
    return false
end
Ob.Hits = Hits

local function Make() return {} end
local function Reset(o)
    o.def, o.kind = nil, nil
    o.x, o.y, o.px, o.py, o.vx, o.vy = 0, 0, 0, 0, 0, 0
    o.r, o.hp, o.maxHp = 0, 0, 0
    o.indestructible = false
    o.hitT = -1
    o.seq = 0
    o.follow = false                                 -- zieht mit dem laufenden Bodentempo (8.2, E-8-3)
    o.group = 0                                      -- Mauer: Ereignisindex für den Durchbruch (8.2, E-8-2)
end

function Ob.NewPool(capacity)
    return ArcadiaNexus.AFA_Pool.New(capacity, Make, Reset)
end

--- Hindernis anlegen. f = Schwierigkeitseintrag (LP-Faktor). Rückgabe: Objekt oder nil (unbekannt/Pool voll).
function Ob.Spawn(pool, data, kind, x, y, vx, vy, f)
    local def = data.Obstacles and data.Obstacles[kind]
    if not def then return nil end
    local o = pool:Acquire()
    if not o then return nil end
    o.def, o.kind = def, kind
    pool.seq = (pool.seq or 0) + 1
    o.seq = pool.seq                                 -- laufende Nummer (Darstellung: feste Zelle und Drehung, 3.4)
    o.x, o.y, o.px, o.py = x, y, x, y
    o.vx, o.vy = vx or 0, vy or 0
    o.r = Ob.Radius(def)
    if def.hp then
        o.maxHp = floor(def.hp * (f and f.hp or 1) + 0.5)
        o.hp = o.maxHp
    else
        o.indestructible = true
    end
    return o
end

--- Bewegen; Hindernisse, die das Feld unten/seitlich verlassen haben, entfallen. Rückgabe: Anzahl entfernt.
function Ob.Update(pool, dt, W, H)
    local removed, a = 0, pool.active
    local i = pool.n
    while i >= 1 do
        local o = a[i]
        o.px, o.py = o.x, o.y
        o.x, o.y = o.x + o.vx * dt, o.y + o.vy * dt
        local r = o.r + 8
        if o.y < -r or o.x < -r - 200 or o.x > W + r + 200 or o.y > H + 400 then
            pool:ReleaseAt(i)
            removed = removed + 1
        end
        i = i - 1
    end
    return removed
end

--- Schaden. Rückgabe: true, wenn zerstört (der Aufrufer gibt das Objekt frei).
function Ob.Damage(o, n, t)
    o.hitT = t or o.hitT
    if o.indestructible then return false end
    o.hp = o.hp - n
    return o.hp <= 0
end

local function Bounds(pool)
    local a = pool.active
    local x0, y0, x1, y1 = 1e9, 1e9, -1e9, -1e9
    for i = 1, pool.n do
        local o = a[i]
        local r = o.r + PAD
        local lx, hx = o.px, o.x
        if lx > hx then lx, hx = hx, lx end
        local ly, hy = o.py, o.y
        if ly > hy then ly, hy = hy, ly end
        if lx - r < x0 then x0 = lx - r end
        if hx + r > x1 then x1 = hx + r end
        if ly - r < y0 then y0 = ly - r end
        if hy + r > y1 then y1 = hy + r end
    end
    return x0, y0, x1, y1
end

--- Projektile eines Pools gegen alle Hindernisse prüfen. onBlock(bullet, obstacle) wird vor dem Freigeben gerufen
--- und gibt true zurück, wenn das Hindernis dabei zerstört wurde (dann gibt Ob es frei, onDestroy(obstacle) davor).
--- Rückgabe: Anzahl geblockter Projektile.
function Ob.Block(pool, bullets, onBlock, onDestroy)
    if pool.n == 0 or bullets.n == 0 then return 0 end
    local x0, y0, x1, y1 = Bounds(pool)
    local oa, ba = pool.active, bullets.active
    local blocked = 0
    local i = bullets.n
    while i >= 1 do
        local b = ba[i]
        local bx, by = b.x, b.y
        if bx >= x0 and bx <= x1 and by >= y0 and by <= y1 then
            for j = 1, pool.n do
                local o = oa[j]
                if Hits(o, b.px, b.py, bx, by, b.radius) then
                    if onBlock(b, o) then
                        if onDestroy then onDestroy(o) end
                        pool:ReleaseAt(j)
                    end
                    bullets:ReleaseAt(i)
                    blocked = blocked + 1
                    if pool.n == 0 then return blocked end
                    break
                end
            end
        end
        i = i - 1
    end
    return blocked
end

--- Schiff gegen Hindernisse (Körperradius R.bodyR). onTouch(obstacle) entscheidet über Treffer/Schaden und gibt true
--- zurück, wenn das Hindernis zerstört wurde. Höchstens eine Berührung je Schritt.
function Ob.Touch(pool, p, R, onTouch, onDestroy)
    local a = pool.active
    for j = pool.n, 1, -1 do
        local o = a[j]
        if Hits(o, p.px, p.py, p.x, p.y, R.bodyR) then
            if onTouch(o) then
                if onDestroy then onDestroy(o) end
                pool:ReleaseAt(j)
            end
            return true
        end
    end
    return false
end

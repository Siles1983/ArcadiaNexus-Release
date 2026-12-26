-- ArcadiaNexus – Games/Starweaver/Logic.lua
-- Spielregeln von Starweaver ohne UI und ohne Timer (PLAN_STARWEAVER Schritt 2, GDD 4/5).
-- Lua-Gegenstück zur Python-Referenz _tools/starweaver_core.py: gleicher Zufall (Park–Miller), gleiche ganzzahlige
-- Geometrie, gleiche Reihenfolge – derselbe Seed ergibt dasselbe Chaos-Level (Suite starweaver_logic prüft das).
-- Knoten sind 1-basiert, Positionen { x, y } in Feldeinheiten 0..1000, Kanten { a, b } mit a < b.
--
-- Begriffe: Kreuzung (echter Schnitt zweier Kanten ohne gemeinsamen Knoten), Knoten auf Linie (Abstand < NODE_CLEAR
-- zu einer fremden Kante), Konflikt = eines von beidem. Gelöst = keine Konflikte. Zug = Ablegen an neuer Stelle.

local ArcadiaNexus = _G.ArcadiaNexus
local CFG = ArcadiaNexus.SW_Config
local G = CFG.geo
local floor = math.floor

local L = {}
ArcadiaNexus.SW_Logic = L

-- ============================================================
-- Zufall: Park–Miller (16807, Modul 2^31−1). state·16807 < 2^53, also exakt in Gleitkomma.
-- ============================================================
local PM_MOD, PM_MUL = 2147483647, 16807
local Rng = {}
Rng.__index = Rng

function L.NewRng(seed)
    seed = floor(tonumber(seed) or 1) % PM_MOD
    return setmetatable({ state = seed > 0 and seed or 1 }, Rng)
end

function Rng:Next()
    self.state = (self.state * PM_MUL) % PM_MOD
    return self.state
end

--- Ganze Zahl in [lo, hi] (wie Python: lo + floor(next·(hi−lo+1) / M)).
function Rng:Int(lo, hi)
    return lo + floor(self:Next() * (hi - lo + 1) / PM_MOD)
end

--- Fisher–Yates von hinten (Index 1-basiert, gleiche Folge wie Python mit 0-basiertem Index).
function Rng:Shuffle(t)
    for i = #t, 2, -1 do
        local j = self:Int(1, i)
        t[i], t[j] = t[j], t[i]
    end
    return t
end

-- ============================================================
-- Geometrie (ganzzahlig)
-- ============================================================
local function Cross(ox, oy, ax, ay, bx, by)
    return (ax - ox) * (by - oy) - (ay - oy) * (bx - ox)
end

--- Echter Schnitt; Berührungen und kollineare Lagen zählen nicht (die fängt „Knoten auf Linie“ ab).
function L.SegmentsCross(a, b, c, d)
    local d1 = Cross(c[1], c[2], d[1], d[2], a[1], a[2])
    local d2 = Cross(c[1], c[2], d[1], d[2], b[1], b[2])
    local d3 = Cross(a[1], a[2], b[1], b[2], c[1], c[2])
    local d4 = Cross(a[1], a[2], b[1], b[2], d[1], d[2])
    return ((d1 > 0 and d2 < 0) or (d1 < 0 and d2 > 0)) and ((d3 > 0 and d4 < 0) or (d3 < 0 and d4 > 0))
end

--- Abstand Punkt–Strecke < r, ohne Teilen und ohne Wurzel.
function L.NearSegment(p, a, b, r)
    local abx, aby = b[1] - a[1], b[2] - a[2]
    local apx, apy = p[1] - a[1], p[2] - a[2]
    local ab2 = abx * abx + aby * aby
    local dot = apx * abx + apy * aby
    if dot <= 0 then return apx * apx + apy * apy < r * r end
    if dot >= ab2 then
        local bpx, bpy = p[1] - b[1], p[2] - b[2]
        return bpx * bpx + bpy * bpy < r * r
    end
    return (apx * apx + apy * apy) * ab2 - dot * dot < r * r * ab2
end

local function Dist2(p, q)
    local dx, dy = p[1] - q[1], p[2] - q[2]
    return dx * dx + dy * dy
end
L.Dist2 = Dist2

function L.InField(p)
    return p[1] >= G.MARGIN and p[1] <= G.FIELD - G.MARGIN and p[2] >= G.MARGIN and p[2] <= G.FIELD - G.MARGIN
end

--- Punkt in das Spielfeld ziehen (Clamp beim Ziehen, GDD 6.1). Rundet auf ganze Einheiten.
function L.Clamp(x, y)
    local lo, hi = G.MARGIN, G.FIELD - G.MARGIN
    x, y = floor((tonumber(x) or 0) + 0.5), floor((tonumber(y) or 0) + 0.5)
    return math.max(lo, math.min(hi, x)), math.max(lo, math.min(hi, y))
end

-- ============================================================
-- Konflikte
-- ============================================================
--- Liste der Konflikte; jeder Konflikt ist die Liste seiner Knoten (Kreuzung: 4, Knoten auf Linie: 3).
--- Reihenfolge wie in der Python-Referenz (Kante i: erst Kreuzungen mit j > i, dann Knoten auf i).
function L.Conflicts(pos, edges)
    local out, m, n = {}, #edges, #pos
    for i = 1, m do
        local a, b = edges[i][1], edges[i][2]
        local pa, pb = pos[a], pos[b]
        for j = i + 1, m do
            local c, d = edges[j][1], edges[j][2]
            if c ~= a and c ~= b and d ~= a and d ~= b and L.SegmentsCross(pa, pb, pos[c], pos[d]) then
                out[#out + 1] = { a, b, c, d }
            end
        end
        for v = 1, n do
            if v ~= a and v ~= b and L.NearSegment(pos[v], pa, pb, G.NODE_CLEAR) then
                out[#out + 1] = { v, a, b }
            end
        end
    end
    return out
end

function L.ConflictCount(pos, edges) return #L.Conflicts(pos, edges) end

function L.IsSolved(pos, edges) return #L.Conflicts(pos, edges) == 0 end

--- Kanten, die an einem Konflikt beteiligt sind (rot, GDD 7.2): Menge edgeIndex → true.
function L.BadEdges(pos, edges)
    local bad, m, n = {}, #edges, #pos
    for i = 1, m do
        local a, b = edges[i][1], edges[i][2]
        for j = i + 1, m do
            local c, d = edges[j][1], edges[j][2]
            if c ~= a and c ~= b and d ~= a and d ~= b and L.SegmentsCross(pos[a], pos[b], pos[c], pos[d]) then
                bad[i], bad[j] = true, true
            end
        end
        for v = 1, n do
            if v ~= a and v ~= b and L.NearSegment(pos[v], pos[a], pos[b], G.NODE_CLEAR) then bad[i] = true end
        end
    end
    return bad
end

--- Kanten an Knoten v (für die schnelle Neuberechnung beim Ziehen, GDD 6.1).
function L.EdgesAt(edges, v)
    local out = {}
    for i = 1, #edges do
        if edges[i][1] == v or edges[i][2] == v then out[#out + 1] = i end
    end
    return out
end

function L.LayoutOk(pos, gap)
    gap = gap or G.NODE_GAP
    for i = 1, #pos do
        if not L.InField(pos[i]) then return false end
        for j = i + 1, #pos do
            if Dist2(pos[i], pos[j]) < gap * gap then return false end
        end
    end
    return true
end

function L.Degrees(n, edges)
    local deg = {}
    for v = 1, n do deg[v] = 0 end
    for i = 1, #edges do
        local a, b = edges[i][1], edges[i][2]
        deg[a], deg[b] = deg[a] + 1, deg[b] + 1
    end
    return deg
end

function L.Connected(n, edges)
    local adj = {}
    for v = 1, n do adj[v] = {} end
    for i = 1, #edges do
        local a, b = edges[i][1], edges[i][2]
        adj[a][#adj[a] + 1] = b
        adj[b][#adj[b] + 1] = a
    end
    local seen, stack, count = { [1] = true }, { 1 }, 1
    while #stack > 0 do
        local v = table.remove(stack)
        for _, u in ipairs(adj[v]) do
            if not seen[u] then seen[u] = true; count = count + 1; stack[#stack + 1] = u end
        end
    end
    return count == n
end

-- ============================================================
-- Untergrenze (exakt): kleinste Knotenmenge, die jeden Konflikt berührt. Kein Spieler löst in weniger Zügen.
-- ============================================================
local function Hit(confs, k, chosen)
    for i = 1, #confs do
        local c, hit = confs[i], false
        for j = 1, #c do if chosen[c[j]] then hit = true; break end end
        if not hit then
            if k == 0 then return false end
            for j = 1, #c do
                local v = c[j]
                chosen[v] = true
                local ok = Hit(confs, k - 1, chosen)
                chosen[v] = nil
                if ok then return true end
            end
            return false
        end
    end
    return true
end

function L.LowerBound(confs)
    local k = 0
    while not Hit(confs, k, {}) do k = k + 1 end
    return k
end

-- ============================================================
-- Erzeugung (Chaos-Modus zur Laufzeit; Kampagnenlevel kommen fertig aus Levels.lua)
-- ============================================================
local function RandomPoints(rng, n, gap, tries)
    local pts, lo, hi = {}, G.MARGIN, G.FIELD - G.MARGIN
    for _ = 1, tries or 4000 do
        if #pts == n then break end
        local p = { rng:Int(lo, hi), rng:Int(lo, hi) }
        local ok = true
        for i = 1, #pts do
            if Dist2(p, pts[i]) < gap * gap then ok = false; break end
        end
        if ok then pts[#pts + 1] = p end
    end
    return #pts == n and pts or nil
end

--- Kürzeste Paare zuerst; Kante nur, wenn sie keine gesetzte Kante schneidet und keinen fremden Knoten streift.
local function GreedyTriangulation(pts)
    local n, pairs = #pts, {}
    for i = 1, n do
        for j = i + 1, n do pairs[#pairs + 1] = { Dist2(pts[i], pts[j]), i, j } end
    end
    table.sort(pairs, function(p, q)
        if p[1] ~= q[1] then return p[1] < q[1] end
        if p[2] ~= q[2] then return p[2] < q[2] end
        return p[3] < q[3]
    end)
    local edges = {}
    for _, pr in ipairs(pairs) do
        local i, j, ok = pr[2], pr[3], true
        for v = 1, n do
            if v ~= i and v ~= j and L.NearSegment(pts[v], pts[i], pts[j], G.NODE_CLEAR) then ok = false; break end
        end
        if ok then
            for _, e in ipairs(edges) do
                local a, b = e[1], e[2]
                if a ~= i and a ~= j and b ~= i and b ~= j and L.SegmentsCross(pts[i], pts[j], pts[a], pts[b]) then
                    ok = false; break
                end
            end
        end
        if ok then edges[#edges + 1] = { i, j } end
    end
    return edges
end

local function MinOf(t)
    local m = math.huge
    for i = 1, #t do if t[i] < m then m = t[i] end end
    return m
end

--- Zufällig Kanten streichen bis `target`; zusammenhängend, jeder Knoten mit mindestens zwei Kanten.
local function ThinEdges(rng, n, edges, target)
    local order = {}
    for k = 1, #edges do order[k] = k end
    rng:Shuffle(order)
    local removed, nRemoved = {}, 0
    for _, idx in ipairs(order) do
        if #edges - nRemoved <= target then break end
        local rest = {}
        for k = 1, #edges do
            if not removed[k] and k ~= idx then rest[#rest + 1] = edges[k] end
        end
        if MinOf(L.Degrees(n, rest)) >= 2 and L.Connected(n, rest) then
            removed[idx] = true
            nRemoved = nRemoved + 1
        end
    end
    local out = {}
    for k = 1, #edges do if not removed[k] then out[#out + 1] = edges[k] end end
    return #out == target and out or nil
end

local function SortEdges(edges)
    table.sort(edges, function(p, q)
        if p[1] ~= q[1] then return p[1] < q[1] end
        return p[2] < q[2]
    end)
    return edges
end

function L.MakeTarget(rng, n, eLo, eHi, tries)
    for _ = 1, tries or 200 do
        local pts = RandomPoints(rng, n, G.TARGET_GAP)
        if pts then
            local tri = GreedyTriangulation(pts)
            local target = rng:Int(eLo, eHi)
            if #tri >= target and L.Connected(n, tri) then
                local edges = ThinEdges(rng, n, tri, target)
                if edges and L.ConflictCount(pts, edges) == 0 then return pts, SortEdges(edges) end
            end
        end
    end
    return nil
end

--- Bereich der Startkonflikte: um den gemessenen Mittelwert ≈ 0,105·e² (Hälfte bis Anderthalbfaches).
function L.XBand(e, lb)
    local mid = floor(105 * e * e / 1000)
    return math.max(lb + 1, floor(mid / 2)), floor((mid * 3 + 1) / 2)
end

--- Alle Knoten zufällig verteilen, bis Konflikte und Untergrenze im Band liegen. Rückgabe pos, Versuche.
function L.Scramble(rng, n, edges, xLo, xHi, lbLo, lbHi, tries)
    tries = tries or 600
    for attempt = 1, tries do
        local pos = RandomPoints(rng, n, G.NODE_GAP)
        if pos then
            local confs = L.Conflicts(pos, edges)
            if #confs >= xLo and #confs <= xHi then
                local lb = L.LowerBound(confs)
                if lb >= lbLo and lb <= lbHi then return pos, attempt end
            end
        end
    end
    return nil, tries
end

--- Ein Level: Zielzustand (erzeugt oder vorgegeben, z. B. Sternbild) und gemischter Start.
--- Rückgabe { target, edges, start, conflicts, lb, attempts } oder nil.
function L.MakeLevel(rng, n, eLo, eHi, lbLo, lbHi, target, rounds)
    lbLo = lbLo or CFG.LB_MIN[n]
    lbHi = lbHi or lbLo + 1
    local attempts = 0
    for _ = 1, rounds or 80 do
        local pts, edges
        if target then pts, edges = target[1], target[2]
        else pts, edges = L.MakeTarget(rng, n, eLo, eHi) end
        if pts then
            local xLo, xHi = L.XBand(#edges, lbLo)
            local pos, tried = L.Scramble(rng, n, edges, xLo, xHi, lbLo, lbHi, 150)
            attempts = attempts + tried
            if pos then
                local confs = L.Conflicts(pos, edges)
                return { target = pts, edges = edges, start = pos, conflicts = #confs,
                    lb = L.LowerBound(confs), attempts = attempts }
            end
        end
    end
    return nil
end

--- Chaos-Level aus Seed und Stufe (GDD 5.2). Gleiche Folge wie sim_starweaver.chaos_level.
function L.ChaosLevel(seed, tier)
    local t = CFG.CHAOS[tier]
    if not t then return nil end
    local rng = L.NewRng(seed)
    local n = rng:Int(t[1], t[2])
    local lv = L.MakeLevel(rng, n, t[3], t[4])
    if lv then lv.n, lv.seed, lv.tier = n, seed, tier end
    return lv
end

-- ============================================================
-- Prüfer (GDD 5.3) für Kampagnenlevel und Sternbilder
-- ============================================================
--- Level { n, target, edges, start, lb, par } gültig? Rückgabe true oder false, Grund.
function L.ValidateLevel(lv)
    if type(lv) ~= "table" or type(lv.target) ~= "table" or type(lv.start) ~= "table" or type(lv.edges) ~= "table" then
        return false, "form"
    end
    local n = lv.n
    if #lv.target ~= n or #lv.start ~= n or n < 3 then return false, "nodes" end
    local seen = {}
    for _, e in ipairs(lv.edges) do
        local a, b = e[1], e[2]
        if type(a) ~= "number" or type(b) ~= "number" or a >= b or a < 1 or b > n then return false, "edge" end
        local key = a * 100 + b
        if seen[key] then return false, "duplicate" end
        seen[key] = true
    end
    if L.ConflictCount(lv.target, lv.edges) ~= 0 then return false, "target-conflicts" end
    if not L.LayoutOk(lv.target, G.TARGET_GAP) then return false, "target-layout" end
    if not L.LayoutOk(lv.start, G.NODE_GAP) then return false, "start-layout" end
    if not L.Connected(n, lv.edges) then return false, "disconnected" end
    if MinOf(L.Degrees(n, lv.edges)) < 2 then return false, "degree" end
    local confs = L.Conflicts(lv.start, lv.edges)
    if #confs == 0 then return false, "solved" end
    local lb = L.LowerBound(confs)
    if lb < 2 or (lv.lb and lv.lb ~= lb) then return false, "lb" end
    if lv.par and (lv.par < lb or lv.par > n) then return false, "par" end
    return true
end

-- ============================================================
-- Spielzug und Sterne
-- ============================================================
--- Ablegen von Knoten v bei (x, y), Ausgangsstelle from (GDD 4.2/4.3). Ändert pos nur bei einem gültigen Zug.
--- Rückgabe "moved" (Zug), "same" (zu kurzer Weg, kein Zug), "blocked" (Überlappung oder außerhalb, Rücksprung).
function L.Drop(pos, v, x, y, from)
    local p = { floor(x + 0.5), floor(y + 0.5) }
    from = from or pos[v]
    if Dist2(p, from) < G.MOVE_MIN * G.MOVE_MIN then
        pos[v] = { from[1], from[2] }
        return "same"
    end
    if not L.InField(p) then pos[v] = { from[1], from[2] }; return "blocked" end
    for u = 1, #pos do
        if u ~= v and Dist2(p, pos[u]) < G.NODE_GAP * G.NODE_GAP then
            pos[v] = { from[1], from[2] }
            return "blocked"
        end
    end
    pos[v] = p
    return "moved"
end

local function CeilMul(par, tenths)
    return floor((par * tenths + 9) / 10)
end

--- Sterne für eine Lösung (GDD 3.3). Ganzzahlig wie die Python-Referenz.
function L.Stars(moves, par)
    if moves <= CeilMul(par, CFG.STARS.three) then return 3 end
    if moves <= CeilMul(par, CFG.STARS.two) then return 2 end
    return 1
end

--- Schwellen zur Anzeige (Karten-Tooltip): ★★★ bis, ★★ bis.
function L.StarLimits(par)
    return CeilMul(par, CFG.STARS.three), CeilMul(par, CFG.STARS.two)
end

function L.CopyPositions(pos)
    local out = {}
    for i = 1, #pos do out[i] = { pos[i][1], pos[i][2] } end
    return out
end

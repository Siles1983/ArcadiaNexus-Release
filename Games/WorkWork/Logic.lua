local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/Logic.lua
-- Reine Regeln von „Arbeit, Arbeit!“ (docs/GDD/Arbeit, Arbeit!/01_GDD.md §3, 02 §2, 06): Ertrag, Hammerschlag,
-- Werkstück, Käufe, Ausbau, Ruf, Meilensteine, Eilauftrag, Abwesenheit, nächstes Ziel, Spielstand.
-- Kein UI, kein Timer, keine Locale, keine WoW-API: Zeit kommt immer als Parameter herein (Sitzungszeit t in Sekunden,
-- Serverzeit nur bei der Abwesenheit). Die Simulation _tools/sim_workwork.py treibt genau diese Datei.

local D = ArcadiaNexus.WW_Data
local Lg = {}
ArcadiaNexus.WW_Logic = Lg

Lg.SAVE_VERSION = 1
Lg.MOD = 2147483647
Lg.MUL = 48271

local floor, max, min, huge = math.floor, math.max, math.min, math.huge
local NSTATIONS = #D.STATIONS

local TOOL_BY_ID = {}
for i, t in ipairs(D.TOOLS) do TOOL_BY_ID[t.id] = t; t.index = i end
Lg.TOOL_BY_ID = TOOL_BY_ID

local function Finite(x) return type(x) == "number" and x == x and x > -huge and x < huge end
Lg.Finite = Finite

-- ============================================================
-- Zufall (Park–Miller, eigener Zustand; Kurierabstände)
-- ============================================================
local function NormSeed(seed)
    seed = floor(tonumber(seed) or 1) % Lg.MOD
    if seed <= 0 then seed = seed + Lg.MOD - 1 end
    return seed
end

function Lg.NextRandom(state)
    state.rng = (NormSeed(state.rng) * Lg.MUL) % Lg.MOD
    return (state.rng - 1) / (Lg.MOD - 1)
end

-- ============================================================
-- Neuer Spielstand
-- ============================================================
function Lg:New(seed)
    local levels = {}
    for i = 1, NSTATIONS do levels[i] = 0 end
    return {
        v = Lg.SAVE_VERSION, rule = D.RULE_VERSION,
        marks = 0, lifetime = 0, stage = 1, levels = levels, tools = {},
        wp = 0, rank = 0, stars = 0, bestRate = 0, seconds = 0, lastSeen = 0,
        rng = NormSeed(seed),
        totals = { strikes = 0, workpieces = 0, rush = 0, buys = 0, milestones = 0,
                   click = 0, passive = 0, offline = 0, bonus = 0 },
    }
end

--- Laufzeitteil (nie gespeichert): Sitzungszeit, Eilauftrag, Kurier, Schlag-Eimer.
local function RT(state)
    local rt = state._rt
    if not rt then
        rt = { t = 0, rushUntil = 0, courierAt = nil, courierUntil = nil, bucket = D.STRIKE_BURST, bucketT = 0 }
        state._rt = rt
    end
    return rt
end
Lg.RT = RT

-- ============================================================
-- Faktoren
-- ============================================================
local LAST_FIXED = D.MILESTONE_LEVELS[#D.MILESTONE_LEVELS]

--- Anzahl der Verdopplungen einer Station bei Stufe `level`.
function Lg.Doublings(level)
    local d = 0
    for _, m in ipairs(D.MILESTONE_LEVELS) do if level >= m then d = d + 1 end end
    local m = LAST_FIXED * 2
    while level >= m do d = d + 1; m = m * 2 end
    return d
end

--- Nächste Meilensteinstufe über `level` (1 für eine noch nicht gebaute Station).
function Lg.NextMilestoneLevel(level)
    if level < 1 then return 1 end
    for _, m in ipairs(D.MILESTONE_LEVELS) do if level < m then return m end end
    local m = LAST_FIXED * 2
    while level >= m do m = m * 2 end
    return m
end

--- Alle Meilensteinstufen in (from, to] (inklusive der ersten Stufe 1).
function Lg.MilestoneLevelsBetween(from, to)
    local out, lvl = {}, Lg.NextMilestoneLevel(from)
    while lvl <= to do
        out[#out + 1] = lvl
        lvl = Lg.NextMilestoneLevel(lvl)
    end
    return out
end

function Lg.StationTier(level)
    if level >= D.TIER_LEVELS[2] then return 2 end
    if level >= D.TIER_LEVELS[1] then return 1 end
    return 0
end

function Lg:RankMult(state)
    return D.RANK_FACTOR ^ (state.rank or 0) * D.STAR_FACTOR ^ (state.stars or 0)
end

function Lg:StageMult(state)
    return D.STAGES[state.stage].mult
end

function Lg:GlobalMult(state)
    return self:StageMult(state) * self:RankMult(state)
end

local function HasTool(state, id) return state.tools[id] == true end

function Lg:StationMult(state, i)
    local m = D.MILESTONE_FACTOR ^ Lg.Doublings(state.levels[i])
    for _, t in ipairs(D.TOOLS) do
        if t.station == i and HasTool(state, t.id) then m = m * 2 end
    end
    return m
end

--- Ertrag einer Station je Sekunde ohne Eilauftrag (mit globalen Faktoren).
function Lg:StationRate(state, i)
    local lvl = state.levels[i]
    if lvl <= 0 then return 0 end
    return lvl * D.STATIONS[i].rate * self:StationMult(state, i) * self:GlobalMult(state)
end

--- Ertrag je Sekunde ohne Eilauftrag.
function Lg:Rate(state)
    local r = 0
    for i = 1, NSTATIONS do r = r + self:StationRate(state, i) end
    return r
end

function Lg:IsRush(state)
    local rt = RT(state)
    return rt.t < rt.rushUntil
end

--- Ertrag je Sekunde, wie er gerade läuft (mit Eilauftrag).
function Lg:CurrentRate(state)
    return self:Rate(state) * (self:IsRush(state) and D.RUSH_FACTOR or 1)
end

function Lg:ClickMult(state)
    local m = 1
    for _, t in ipairs(D.TOOLS) do if t.clickMult and HasTool(state, t.id) then m = m * t.clickMult end end
    return m
end

function Lg:ClickShare(state)
    local s = 0
    for _, t in ipairs(D.TOOLS) do if t.clickShare and HasTool(state, t.id) then s = s + t.clickShare end end
    return s
end

--- Wert eines Hammerschlags ohne Eilauftrag: fester Teil und Anteil am Ertrag.
function Lg:ClickValue(state)
    local fixed = D.CLICK_BASE * self:ClickMult(state) * self:GlobalMult(state)
    return fixed + self:ClickShare(state) * self:Rate(state), fixed
end

local function ToolValue(state, field, default, pick)
    local v = default
    for _, t in ipairs(D.TOOLS) do
        if t[field] and HasTool(state, t.id) then v = pick(v, t[field]) end
    end
    return v
end

function Lg:WorkpieceNeed(state) return ToolValue(state, "workpiece", D.WORKPIECE_STRIKES, min) end
function Lg:CourierStay(state) return ToolValue(state, "courierStay", D.COURIER_STAY, max) end
function Lg:RushSeconds(state) return ToolValue(state, "rushSeconds", D.RUSH_SECONDS, max) end
function Lg:OfflineEff(state) return ToolValue(state, "offlineEff", D.OFFLINE_EFF, max) end
function Lg:OfflineCap(state) return ToolValue(state, "offlineCap", D.OFFLINE_CAP, max) end

-- ============================================================
-- Ruf (Lebenszeit) und Meilensteine
-- ============================================================
--- Meilenstein melden. Meilensteine leiten sich aus Werten ab, die nur steigen (Stufen, Ausbau, Rang, Sterne):
--- jeder kommt in einer Schmiede genau einmal, ohne gespeicherte Liste.
local function Mark(state, key, out)
    state.totals.milestones = state.totals.milestones + 1
    out[#out + 1] = key
end

--- Ränge und Sterne aus der Lebenszeit nachziehen; neue Meilensteine an `out`.
function Lg:UpdateReputation(state, out)
    out = out or {}
    local rank = 0
    for r = #D.RANKS, 1, -1 do
        if state.lifetime >= D.RANKS[r] then rank = r - 1; break end
    end
    while (state.rank or 0) < rank do
        state.rank = (state.rank or 0) + 1
        Mark(state, "rank:" .. state.rank, out)
    end
    if state.rank >= #D.RANKS - 1 then
        while state.lifetime >= D.STAR_BASE * D.STAR_STEP ^ (state.stars or 0) and (state.stars or 0) < D.MAX_STARS do
            state.stars = (state.stars or 0) + 1
            Mark(state, "star:" .. state.stars, out)
        end
    end
    return out
end

--- Lebenszeit, ab der der nächste Rang bzw. Stern kommt.
function Lg:NextReputation(state)
    local nextRank = (state.rank or 0) + 2
    if D.RANKS[nextRank] then return D.RANKS[nextRank], "rank", nextRank - 1 end
    return D.STAR_BASE * D.STAR_STEP ^ (state.stars or 0), "star", (state.stars or 0) + 1
end

local function Earn(state, amount, kind)
    if not Finite(amount) or amount <= 0 then return 0 end
    state.marks = state.marks + amount
    state.lifetime = state.lifetime + amount
    state.totals[kind] = state.totals[kind] + amount
    return amount
end

-- ============================================================
-- Zeit in der offenen Schmiede
-- ============================================================
--- Sitzungszeit auf t vorrücken: Ertrag mit genauer Aufteilung auf den Eilauftrag. Rückgabe: verdient, neue Meilensteine.
function Lg:Advance(state, t)
    local rt = RT(state)
    local dt = t - rt.t
    if not Finite(dt) or dt <= 0 then
        if Finite(t) and t > rt.t then rt.t = t end
        return 0, {}
    end
    dt = min(dt, D.SESSION_MAX_STEP)
    local t0 = rt.t
    local rushPart = max(0, min(rt.rushUntil - t0, dt))
    local rate = self:Rate(state)
    local gained = Earn(state, rate * (dt + rushPart * (D.RUSH_FACTOR - 1)), "passive")
    state.seconds = state.seconds + dt
    rt.t = t
    if rate > (state.bestRate or 0) then state.bestRate = rate end
    return gained, self:UpdateReputation(state, {})
end

--- Hammerschlag zur Sitzungszeit t. Rückgabe: Lohn (0 = über der Schlaggrenze), Werkstück fertig (Lohn), Meilensteine.
function Lg:Strike(state, t)
    local rt = RT(state)
    if Finite(t) and t > rt.bucketT then
        rt.bucket = min(D.STRIKE_BURST, rt.bucket + (t - rt.bucketT) * D.STRIKE_RATE)
        rt.bucketT = t
    end
    if rt.bucket < 1 then return 0, nil, {} end
    rt.bucket = rt.bucket - 1
    local rush = self:IsRush(state) and D.RUSH_FACTOR or 1
    local value, fixed = self:ClickValue(state)
    local gained = Earn(state, value * rush, "click")
    state.totals.strikes = state.totals.strikes + 1
    state.wp = state.wp + 1
    local piece
    if state.wp >= self:WorkpieceNeed(state) then
        state.wp = 0
        state.totals.workpieces = state.totals.workpieces + 1
        piece = Earn(state, (D.WORKPIECE_SECONDS * self:Rate(state) + D.WORKPIECE_CLICKS * fixed) * rush, "bonus")
    end
    return gained, piece, self:UpdateReputation(state, {})
end

-- ============================================================
-- Kurier und Eilauftrag
-- ============================================================
function Lg:_ScheduleCourier(state, from)
    local rt = RT(state)
    rt.courierAt = from + D.COURIER_MIN + (D.COURIER_MAX - D.COURIER_MIN) * Lg.NextRandom(state)
    rt.courierUntil = nil
end

--- Kurier zur Sitzungszeit t prüfen. Rückgabe: "arrive", "leave" oder nil.
function Lg:CourierTick(state, t)
    local rt = RT(state)
    if not rt.courierAt then
        rt.courierAt = t + D.COURIER_FIRST
        return nil
    end
    if rt.courierUntil then
        if t >= rt.courierUntil then
            self:_ScheduleCourier(state, t)
            return "leave"
        end
        return nil
    end
    if t >= rt.courierAt then
        rt.courierUntil = t + self:CourierStay(state)
        return "arrive"
    end
    return nil
end

function Lg:CourierWaiting(state)
    local rt = RT(state)
    return rt.courierUntil ~= nil and rt.t < rt.courierUntil
end

--- Eilauftrag annehmen (nur solange der Kurier wartet). Rückgabe: Ende des Eilauftrags in Sitzungszeit oder nil.
function Lg:AcceptRush(state, t)
    local rt = RT(state)
    if not rt.courierUntil or t >= rt.courierUntil then return nil end
    rt.rushUntil = max(rt.rushUntil, t) + self:RushSeconds(state)
    state.totals.rush = state.totals.rush + 1
    self:_ScheduleCourier(state, t)
    return rt.rushUntil
end

-- ============================================================
-- Käufe
-- ============================================================
function Lg.StationUnlocked(state, i)
    return D.STATIONS[i] ~= nil and state.stage >= D.STATIONS[i].stage
end

--- Preis der einzelnen Stufe `level` (0-basiert) der Station i.
function Lg.LevelPrice(i, level)
    return D.STATIONS[i].cost * (1 + level / D.COST_SCALE) ^ D.COST_POWER
end

--- Kosten von n Stufen der Station i ab der aktuellen Stufe (Summe der Einzelpreise, n ≤ MAX_BUY).
function Lg:StationCost(state, i, n)
    n = min(n or 1, D.MAX_BUY)
    local lvl, sum = state.levels[i], 0
    for j = 0, n - 1 do sum = sum + Lg.LevelPrice(i, lvl + j) end
    return sum
end

--- Kosten von n Stufen ohne Mengengrenze (nächstes Ziel im HUD, Audit A-10). Bis 64 Stufen als Summe, darüber nach
--- Euler–Maclaurin (Integral plus Randglieder bis zur dritten Ableitung): für die Potenz 3 exakt, sonst sehr nah.
function Lg:StationCostTotal(state, i, n)
    local lvl = state.levels[i]
    if n <= 64 then
        local sum = 0
        for j = 0, n - 1 do sum = sum + Lg.LevelPrice(i, lvl + j) end
        return sum
    end
    local c, S, p = D.STATIONS[i].cost, D.COST_SCALE, D.COST_POWER
    local function g(x) return 1 + x / S end
    local function F(x) return c * S / (p + 1) * g(x) ^ (p + 1) end
    local function f(x) return c * g(x) ^ p end
    local function f1(x) return c * p / S * g(x) ^ (p - 1) end
    local function f3(x) return c * p * (p - 1) * (p - 2) / S ^ 3 * g(x) ^ (p - 3) end
    local a, b = lvl, lvl + n
    return F(b) - F(a) + (f(a) - f(b)) / 2 + (f1(b) - f1(a)) / 12 - (f3(b) - f3(a)) / 720
end

--- Höchste bezahlbare Stufenzahl (0 = keine), höchstens D.MAX_BUY und nie über D.MAX_LEVEL.
function Lg:MaxAffordable(state, i)
    if not Lg.StationUnlocked(state, i) then return 0 end
    local lvl, sum, n = state.levels[i], 0, 0
    while n < D.MAX_BUY and lvl + n < D.MAX_LEVEL do
        local price = Lg.LevelPrice(i, lvl + n)
        if sum + price > state.marks then break end
        sum, n = sum + price, n + 1
    end
    return n
end

--- n Stufen kaufen. Rückgabe: true, Meilensteine | false, Grund.
function Lg:BuyStation(state, i, n)
    if type(i) ~= "number" or not D.STATIONS[i] then return false, "station" end
    if not Lg.StationUnlocked(state, i) then return false, "locked" end
    if type(n) ~= "number" or n < 1 or n ~= floor(n) or n > D.MAX_BUY then return false, "amount" end
    if state.levels[i] + n > D.MAX_LEVEL then return false, "max" end
    local cost = self:StationCost(state, i, n)
    if not Finite(cost) or cost > state.marks then return false, "cost" end
    local from = state.levels[i]
    state.marks = max(0, state.marks - cost)
    state.levels[i] = from + n
    state.totals.buys = state.totals.buys + n
    local out = {}
    for _, lvl in ipairs(Lg.MilestoneLevelsBetween(from, from + n)) do Mark(state, "s" .. i .. ":" .. lvl, out) end
    return true, out
end

--- Ertragszuwachs je Sekunde (ohne Eilauftrag), wenn Station i um n Stufen wächst.
function Lg:StationGain(state, i, n)
    local before = self:StationRate(state, i)
    local lvl = state.levels[i]
    state.levels[i] = lvl + n
    local after = self:StationRate(state, i)
    state.levels[i] = lvl
    return after - before
end

--- Menge für einen Kauf: "1" → 1, "10" → 10, "max" → höchste bezahlbare Zahl (mindestens 1 zum Anzeigen des Preises).
function Lg:ResolveAmount(state, i, amount)
    if amount == "max" then
        local n = self:MaxAffordable(state, i)
        return n > 0 and n or 1, n > 0
    end
    local n = tonumber(amount) or 1
    return n, Lg.StationUnlocked(state, i) and state.levels[i] + n <= D.MAX_LEVEL and self:StationCost(state, i, n) <= state.marks
end

function Lg:RenovateCost(state)
    local nextStage = D.STAGES[state.stage + 1]
    return nextStage and nextStage.cost or nil
end

function Lg:Renovate(state)
    local cost = self:RenovateCost(state)
    if not cost then return false, "max" end
    if cost > state.marks then return false, "cost" end
    state.marks = max(0, state.marks - cost)
    state.stage = state.stage + 1
    local out = {}
    Mark(state, "stage:" .. state.stage, out)
    return true, out
end

--- Werkzeug verfügbar (Bedingung erfüllt, noch nicht gekauft)?
function Lg:ToolAvailable(state, id)
    local t = TOOL_BY_ID[id]
    if not t or HasTool(state, id) then return false end
    local need = t.need
    if need then
        if need.stage and state.stage < need.stage then return false end
        if need.station and (state.levels[need.station] or 0) < (need.level or 1) then return false end
    end
    return true
end

function Lg:BuyTool(state, id)
    local t = TOOL_BY_ID[id]
    if not t then return false, "tool" end
    if not self:ToolAvailable(state, id) then return false, "locked" end
    if t.cost > state.marks then return false, "cost" end
    state.marks = max(0, state.marks - t.cost)
    state.tools[id] = true
    state.totals.buys = state.totals.buys + 1
    return true, {}
end

--- Verfügbare Werkzeuge, nach Preis sortiert.
function Lg:AvailableTools(state)
    local list = {}
    for _, t in ipairs(D.TOOLS) do if self:ToolAvailable(state, t.id) then list[#list + 1] = t end end
    table.sort(list, function(a, b) return a.cost < b.cost or (a.cost == b.cost and a.index < b.index) end)
    return list
end

-- ============================================================
-- Abwesenheit
-- ============================================================
--- Ertrag seit `lastSeen` (Serverzeit) gutschreiben und lastSeen auf `now` setzen.
--- Rückgabe: Gutschrift, Abwesenheit in Sekunden, gewertete Sekunden, Meilensteine.
--- Negative Abstände (Uhr zurück) geben nichts. Die Marke bleibt dabei stehen, damit schon abgerechnete Zeit nie ein
--- zweites Mal zählt (Audit A-06); nur eine Marke mehr als D.CLOCK_REPAIR in der Zukunft gilt als beschädigt und wird
--- auf jetzt gesetzt (E-WW18: ein beschädigter Stand blockiert nicht dauerhaft).
function Lg:ApplyOffline(state, now)
    if not Finite(now) or now <= 0 then return 0, 0, 0, {} end
    local last = state.lastSeen or 0
    if now < last then
        if last - now > D.CLOCK_REPAIR then state.lastSeen = now end
        return 0, 0, 0, {}
    end
    state.lastSeen = now
    if last <= 0 or now == last then return 0, 0, 0, {} end
    local away = now - last
    local counted = min(away, self:OfflineCap(state))
    local gained = Earn(state, self:Rate(state) * self:OfflineEff(state) * counted, "offline")
    return gained, away, counted, self:UpdateReputation(state, {})
end

-- ============================================================
-- Nächstes Ziel (HUD)
-- ============================================================
--- Günstigstes sichtbares Ziel: Meilenstein einer Station, Ausbau, sonst nächster Rang.
--- Rückgabe: { kind = "station"|"stage"|"rank"|"star", station, level, cost, missing }.
function Lg:NextGoal(state)
    local best
    local function Offer(goal)
        if not best or goal.cost < best.cost then best = goal end
    end
    for i = 1, NSTATIONS do
        if Lg.StationUnlocked(state, i) then
            local lvl = state.levels[i]
            local target = Lg.NextMilestoneLevel(lvl)
            if target <= D.MAX_LEVEL then
                Offer({ kind = "station", station = i, level = target, cost = self:StationCostTotal(state, i, target - lvl) })
            end
        end
    end
    local rc = self:RenovateCost(state)
    if rc then Offer({ kind = "stage", level = state.stage + 1, cost = rc }) end
    if not best then
        local need, kind, n = self:NextReputation(state)
        return { kind = kind, level = n, cost = need, missing = max(0, need - state.lifetime) }
    end
    best.missing = max(0, best.cost - state.marks)
    return best
end

-- ============================================================
-- Spielstand
-- ============================================================
local function CopyPlain(t)
    if type(t) ~= "table" then return t end
    local r = {}
    for k, v in pairs(t) do if k ~= "_rt" then r[k] = CopyPlain(v) end end
    return r
end
Lg.Copy = CopyPlain

function Lg:Snapshot(state) return CopyPlain(state) end

local TOTAL_KEYS = { "strikes", "workpieces", "rush", "buys", "milestones", "click", "passive", "offline", "bonus" }
local TOTAL_COUNTS = { "strikes", "workpieces", "rush", "buys", "milestones" }

local function Int(x) return Finite(x) and x == floor(x) end

--- Spielstand prüfen (Audit A-09): Version und Regelversion, Zählerdomänen (ganzzahlig, in den Grenzen der Regeln).
--- Eine spätere Regelversion braucht eine eigene Umstellung; bis dahin ist jede andere Regelversion ungültig.
function Lg:ValidateSave(s)
    if type(s) ~= "table" or s.v ~= Lg.SAVE_VERSION or s.rule ~= D.RULE_VERSION then return false end
    for _, k in ipairs({ "marks", "lifetime", "bestRate", "seconds", "lastSeen", "wp", "rank", "stars" }) do
        if not Finite(s[k]) or s[k] < 0 then return false end
    end
    if s.marks > s.lifetime * (1 + 1e-9) + 1e-6 then return false end
    if type(s.stage) ~= "number" or not D.STAGES[s.stage] or s.stage ~= floor(s.stage) then return false end
    if type(s.levels) ~= "table" or #s.levels ~= NSTATIONS then return false end
    for i = 1, NSTATIONS do
        local l = s.levels[i]
        if not Int(l) or l < 0 or l > D.MAX_LEVEL then return false end
        if l > 0 and not Lg.StationUnlocked(s, i) then return false end
    end
    if type(s.tools) ~= "table" or type(s.totals) ~= "table" then return false end
    for id, on in pairs(s.tools) do if not TOOL_BY_ID[id] or on ~= true then return false end end
    for _, k in ipairs(TOTAL_KEYS) do
        if not Finite(s.totals[k]) or s.totals[k] < 0 then return false end
    end
    for _, k in ipairs(TOTAL_COUNTS) do if not Int(s.totals[k]) then return false end end
    if s.rank > #D.RANKS - 1 or not Int(s.rank) then return false end
    if s.stars > D.MAX_STARS or not Int(s.stars) or (s.stars > 0 and s.rank < #D.RANKS - 1) then return false end
    if not Int(s.wp) then return false end
    if not Int(s.rng) or s.rng < 1 or s.rng >= Lg.MOD then return false end
    return true
end

--- Spielstand laden. Schicht und runId gehören der Engine, nicht der Schmiede.
function Lg:Restore(save)
    if not self:ValidateSave(save) then return nil end
    local s = CopyPlain(save)
    s._rt, s.shift, s.runId = nil, nil, nil
    return s
end

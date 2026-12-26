-- ArcadiaNexus – Games/MrglBash/Logic.lua
-- Spielregeln von Mrgl-Bash ohne UI (GDD 3–6, PLAN_MRGLBASH Schritt 3). Zeiten kommen von außen (`now` in Sekunden),
-- Zufall über round.rng() ∈ [0,1) – Tests setzen eine feste Folge ein, im Spiel gilt math.random (kein fester Seed).
-- Alle Zahlen aus MBH_Config.
--
-- Ablauf je Frame: L:Update(round, now) → Ereignisliste { {type=…}, … }
--   spawn    {murloc}            Murloc taucht auf (murloc.kind/hole/spawnAt/visibleUntil/goneAt)
--   gone     {murloc}            vollständig verschwunden (Höhle danach im Cooldown)
--   overflow {}                  Overflow beginnt (R-19)
--   finish   {reason}            Runde vorbei: "TIME" | "BOMB" | "FINLEY"
-- Klick: L:Click(round, now, hole, onHitbox) → Ergebnis { result = "hit"|"bomb"|"finley"|"fail"|"ignored", … }

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.MBH_Logic = {}
local L = ArcadiaNexus.MBH_Logic
local CFG = ArcadiaNexus.MBH_Config

local SPECIAL = { cookie = true, finley = true }

-- ============================================================
-- Rechenregeln
-- ============================================================

--- Kaufmännisch auf ganze Zahlen (GDD 3: nach allen Multiplikatoren). Kleiner Zuschlag gegen Gleitkomma-Reste.
function L.Round(x)
    if x >= 0 then return math.floor(x + 0.5 + 1e-9) end
    return -math.floor(-x + 0.5 + 1e-9)
end

--- R-02: Multiplikator zum Combo-Zähler.
function L.ComboMultiplier(combo)
    local mul = 1
    for _, step in ipairs(CFG.combo) do
        if combo >= step.from then mul = step.mul end
    end
    return mul
end

--- Grundpunkte eines Treffers vor Combo (R-04: Finten- und Cookie-Faktor × Combo).
function L.BasePoints(d, kind)
    if kind == "timer" then return d.timerPoints end
    if kind == "feint" then return d.basePoints * CFG.rules.feintFactor end
    if kind == "cookie" then return d.basePoints * CFG.rules.cookieFactor end
    return d.basePoints
end

function L.VisibleTime(d, kind)
    if kind == "feint" then return d.feintVisible end
    if kind == "cookie" then return d.cookieVisible end
    if kind == "finley" then return d.finleyVisible end
    return d.visible
end

--- Bestenlisten-Schlüssel (E-MB3): "easy"/"normal"/"hard" mit Overflow, "<stufe>_calm" ohne.
function L.VariantKey(difficulty, overflowEnabled)
    return difficulty:lower() .. (overflowEnabled and "" or "_calm")
end

local function Uniform(rng, lo, hi) return lo + (hi - lo) * rng() end

-- ============================================================
-- Runde
-- ============================================================

--- Neue Runde ab Spielbeginn `now` (nach dem Countdown). Cookie und Finley werden hier geplant (4.2, 4.3).
function L:NewRound(difficulty, overflowEnabled, now, rng)
    local d = CFG.difficulty[difficulty]
    assert(d, "MBH_Logic: unknown difficulty " .. tostring(difficulty))
    rng = rng or math.random
    local rules = CFG.rules
    local round = {
        difficulty = difficulty,
        d = d,
        rng = rng,
        overflowEnabled = overflowEnabled and true or false,
        overflowActive = false,
        startedAt = now,
        baseTime = d.roundTime,
        endsAt = now + d.roundTime,
        timeLeft = d.roundTime,
        score = 0,
        combo = 0,
        maxCombo = 0,
        bonusGranted = 0,
        finished = false,
        holes = {},
        murlocs = {},
        serial = 0,
        cookie = { at = Uniform(rng, rules.cookieWindow[1], rules.cookieWindow[2]) * d.roundTime, state = "planned" },
        finley = { state = "none" },
        stats = {
            hits = 0, fails = 0, bombs = 0, escaped = 0, overflowHits = 0, timeBonus = 0,
            hitsByKind = { standard = 0, timer = 0, feint = 0, cookie = 0, finley = 0 },
            spawns = { standard = 0, timer = 0, bomb = 0, feint = 0, cookie = 0, finley = 0 },
        },
    }
    if rng() < rules.finleyChance then
        round.finley = { at = Uniform(rng, rules.finleyWindow[1], rules.finleyWindow[2]) * d.roundTime, state = "planned" }
    end
    for i = 1, #CFG.holes do round.holes[i] = { index = i, murloc = nil, freeAt = now } end
    round.nextSpawnAt = now + self:SpawnInterval(round)
    return round
end

function L:Limit(round)
    return round.d.maxActive + (round.overflowActive and CFG.rules.overflowExtra or 0)
end

--- R-10/R-20: gleichverteilt im Bereich, im Overflow × Faktor.
function L:SpawnInterval(round)
    local d = round.d
    local t = Uniform(round.rng, d.spawnMin, d.spawnMax)
    if round.overflowActive then t = t * CFG.rules.overflowSpawnMul end
    return t
end

--- R-07/4.1: Im Overflow oder an der Zeitbonus-Grenze gilt die eingeschränkte Verteilung (keine Timer).
function L:IsLimited(round)
    return round.overflowActive or round.bonusGranted >= CFG.rules.maxTimeBonus
end

function L:PickKind(round)
    local list = CFG.spawnTable[self:IsLimited(round) and "limited" or "normal"]
    local total = 0
    for _, e in ipairs(list) do total = total + e[2] end
    local r, acc = round.rng() * total, 0
    for _, e in ipairs(list) do
        acc = acc + e[2]
        if e[2] > 0 and r < acc then return e[1] end
    end
    for i = #list, 1, -1 do if list[i][2] > 0 then return list[i][1] end end
    return "standard"
end

--- R-13: frei = kein Murloc mehr da und Cooldown abgelaufen.
function L:FreeHoles(round, now)
    local free = {}
    for _, hole in ipairs(round.holes) do
        if not hole.murloc and now >= hole.freeAt then free[#free + 1] = hole.index end
    end
    return free
end

local function IsPresent(round, kind)
    for _, m in ipairs(round.murlocs) do if m.kind == kind then return true end end
    return false
end

function L:_Spawn(round, kind, holeIndex, now, events)
    local d = round.d
    round.serial = round.serial + 1
    local visibleUntil = now + L.VisibleTime(d, kind)
    local m = {
        id = round.serial, kind = kind, hole = holeIndex, special = SPECIAL[kind] or false,
        spawnAt = now, visibleUntil = visibleUntil, goneAt = visibleUntil + CFG.rules.retreatTime,
    }
    round.holes[holeIndex].murloc = m
    round.murlocs[#round.murlocs + 1] = m
    round.stats.spawns[kind] = round.stats.spawns[kind] + 1
    events[#events + 1] = { type = "spawn", murloc = m }
    return m
end

function L:_PickHole(round, now)
    local free = self:FreeHoles(round, now)
    if #free == 0 then return nil end
    return free[math.floor(round.rng() * #free) + 1]                   -- R-14
end

function L:_Expire(round, now, events)
    local list = round.murlocs
    for i = #list, 1, -1 do
        local m = list[i]
        if now >= m.goneAt then
            table.remove(list, i)
            local hole = round.holes[m.hole]
            hole.murloc = nil
            hole.freeAt = m.goneAt + CFG.rules.holeCooldown                -- R-13
            if not m.hitAt then round.stats.escaped = round.stats.escaped + 1 end
            if events then events[#events + 1] = { type = "gone", murloc = m } end
        end
    end
end

function L:_Finish(round, now, reason, events)
    round.finished = true
    round.reason = reason
    local left = round.endsAt - now
    round.timeLeft = left > 0 and left or 0
    if events then events[#events + 1] = { type = "finish", reason = reason } end
end

--- Sonder-Murloc (Cookie/Finley): darf die Grenze um 1 überschreiten (4.2, R-12), braucht eine freie Höhle.
function L:_TrySpecial(round, kind, now, events)
    if #round.murlocs >= self:Limit(round) + 1 then return false end
    local hole = self:_PickHole(round, now)
    if not hole then return false end
    self:_Spawn(round, kind, hole, now, events)
    return true
end

function L:_UpdateSpecials(round, now, events)
    local elapsed = now - round.startedAt
    local cookie, finley = round.cookie, round.finley
    if cookie.state == "planned" and elapsed >= cookie.at then cookie.state = "due" end
    if finley.state == "planned" and elapsed >= finley.at then
        -- 4.2: nie gleichzeitig mit Cookie sichtbar; bei Kollision wird Finley verschoben.
        if cookie.state == "due" or IsPresent(round, "cookie") then
            finley.at = finley.at + CFG.rules.finleyShift
            finley.shifted = (finley.shifted or 0) + 1
        else
            finley.state = "due"
        end
    end
    if cookie.state == "due" and not IsPresent(round, "finley") then
        if self:_TrySpecial(round, "cookie", now, events) then cookie.state = "spawned"; cookie.spawnedAt = elapsed end
    end
    if finley.state == "due" and not IsPresent(round, "cookie") then
        if self:_TrySpecial(round, "finley", now, events) then finley.state = "spawned"; finley.spawnedAt = elapsed end
    end
end

--- Ein Schritt der Runde. Rückgabe: Ereignisliste (leer, wenn nichts passiert).
function L:Update(round, now)
    local events = {}
    if round.finished then return events end
    local left = round.endsAt - now
    round.timeLeft = left > 0 and left or 0
    if left <= 0 then                                                   -- R-09
        self:_Finish(round, now, "TIME", events)
        return events
    end
    -- R-19: Overflow beginnt an der Schwelle und bleibt bis zum Rundenende.
    if round.overflowEnabled and not round.overflowActive and left <= round.d.overflowAt then
        round.overflowActive = true
        round.overflowAt = now
        events[#events + 1] = { type = "overflow" }
    end
    self:_Expire(round, now, events)
    self:_UpdateSpecials(round, now, events)
    -- R-10/R-11: fälliger Spawn wartet auf einen Platz und entfällt nicht; danach beginnt das nächste Intervall.
    if now >= round.nextSpawnAt and #round.murlocs < self:Limit(round) then
        local hole = self:_PickHole(round, now)
        if hole then
            self:_Spawn(round, self:PickKind(round), hole, now, events)
            round.nextSpawnAt = now + self:SpawnInterval(round)
        end
    end
    return events
end

-- ============================================================
-- Klick (GDD 5). `hole` = Höhle unter dem Klick oder nil (außerhalb aller Höhlen),
-- `onHitbox` = Klick liegt in der Hitbox des Murlocs dieser Höhle (Renderer, R-18 / 4.4).
-- ============================================================

--- R-15/R-16: treffbar ab Auftauchen bis Ende der Sichtbarkeit plus Toleranz; getroffene nie erneut (R-17).
function L.IsHittable(m, now)
    return not m.hitAt and now >= m.spawnAt and now < m.visibleUntil + CFG.rules.hitGrace
end

local function Fail(round, why)
    round.combo = 0
    round.stats.fails = round.stats.fails + 1
    return { result = "fail", why = why }
end

function L:Click(round, now, holeIndex, onHitbox)
    if round.finished or now >= round.endsAt then return { result = "ignored", why = "finished" } end
    if not holeIndex then return { result = "ignored", why = "outside" } end      -- GDD 2
    self:_Expire(round, now, nil)
    local hole = round.holes[holeIndex]
    if not hole then return { result = "ignored", why = "outside" } end
    local m = hole.murloc
    if not m then return Fail(round, "empty") end
    -- Ein bereits getroffener Murloc in seiner Treffer-Reaktion: Doppelklick ohne Folgen (im GDD offen, PLAN E-MB6).
    if m.hitAt then return { result = "ignored", why = "already_hit", murloc = m } end
    if not L.IsHittable(m, now) then return Fail(round, "late") end
    if not onHitbox then return Fail(round, "miss") end

    local d, stats = round.d, round.stats
    m.hitAt = now
    m.goneAt = now + CFG.rules.hitReactTime                             -- R-17

    if m.kind == "bomb" then
        local before = round.score
        round.score = math.max(0, round.score - d.bombPoints)           -- R-03, R-05
        round.endsAt = round.endsAt - d.bombTime                         -- R-08: Bonus bleibt
        round.combo = 0
        stats.bombs = stats.bombs + 1
        local res = { result = "bomb", murloc = m, points = round.score - before, time = -d.bombTime }
        if round.endsAt - now <= 0 then                                  -- R-09
            self:_Finish(round, now, "BOMB", nil)
            res.finished = "BOMB"
        else
            round.timeLeft = round.endsAt - now
        end
        return res
    end

    if m.kind == "finley" then                                           -- 4.3: Runde endet, Punkte bleiben
        stats.hitsByKind.finley = 1
        self:_Finish(round, now, "FINLEY", nil)
        return { result = "finley", murloc = m, points = 0, finished = "FINLEY" }
    end

    round.combo = round.combo + 1                                        -- R-01: erst zählen, dann multiplizieren
    if round.combo > round.maxCombo then round.maxCombo = round.combo end
    local mul = L.ComboMultiplier(round.combo)
    local points = L.Round(L.BasePoints(d, m.kind) * mul)
    round.score = round.score + points
    stats.hits = stats.hits + 1
    stats.hitsByKind[m.kind] = stats.hitsByKind[m.kind] + 1
    if round.overflowActive then stats.overflowHits = stats.overflowHits + 1 end
    local res = { result = "hit", murloc = m, points = points, combo = round.combo, mul = mul,
        showCombo = round.combo >= CFG.comboTextFrom }
    if m.kind == "timer" then                                            -- R-06: Grenze auf gewährte Sekunden
        local bonus = math.min(d.timerBonus, CFG.rules.maxTimeBonus - round.bonusGranted)
        if bonus > 0 then
            round.bonusGranted = round.bonusGranted + bonus
            stats.timeBonus = round.bonusGranted
            round.endsAt = round.endsAt + bonus
        end
        res.time = bonus > 0 and bonus or 0
    end
    round.timeLeft = round.endsAt - now
    return res
end

-- ============================================================
-- Dev-Hilfen (Abnahmekriterium 11, aufgerufen nur aus dem Dev-Addon über die Engine)
-- ============================================================

--- Cookie/Finley sofort fällig machen; Finley auch dann, wenn er in dieser Runde nicht ausgewürfelt wurde.
function L:ForceSpecial(round, kind, now)
    local ev = round[kind]
    if not ev or ev.state == "spawned" or round.finished then return false end
    ev.at = now - round.startedAt
    ev.state = "planned"
    return true
end

function L:ForceOverflow(round, now)
    if round.finished or round.overflowActive then return false end
    round.overflowEnabled = true
    round.overflowActive = true
    round.overflowAt = now
    round.forcedOverflow = true
    return true
end

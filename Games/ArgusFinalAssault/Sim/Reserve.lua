local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Nachschub und Warteschleife (Remaster, Schritt 1)
    Games/ArgusFinalAssault/Sim/Reserve.lua

    Konzept: docs/GDD/ArgusFinalAssault/Remaster/01_GDD.md §3, Werte und Gruppen: Data/Reserve.lua.

    Nachschub: Ist das Feld (fast) leer und kommt das nächste feste Ereignis erst in minGap s oder später, startet eine
    Gruppe des Kapitels. Feste Ereignisse sind Wellen, Bosse, Einblendungen und clearBullets, auch hinter after und when,
    sobald ihr Zeitpunkt feststeht. Kein Nachschub im Bosskampf, bei Hindernissen im Feld, vor einer Mauer, bei offenem
    Portal, laufender Anomalie oder Warnzone. Die Gruppen laufen reihum ab einem Startpunkt aus dem Seed, jede zweite gespiegelt.
    Nachschub bringt gedeckelte Punkte (Scoring.lua), sonst nichts: kein Argunit, keine Ladung, keine Power-ups, keine
    gewerteten Streifer und Abschüsse, keine Flucht.

    Warteschleife: Ist eine neue Welle fällig und sind noch holdHp LP im Feld, steht die Zeitachse (höchstens holdMax s je
    Welle). Alles Spätere rückt mit. Nicht, solange ein Ereignis noch Gegner bringt oder ein Portal offen ist.

    Kein Zufall und keine WoW-API: gleicher Seed + gleiche Eingaben → gleicher Verlauf.
]]

local Rv = {}
ArcadiaNexus.AFA_Reserve = Rv

local huge = math.huge
local GATE = { spawn = true, boss = true, banner = true, clearBullets = true }

--- Laufzeitzustand eines Levels.
function Rv.New(level, data, seed)
    local D = data.Reserve
    local groups = D and level.reserve ~= false and level.chapter and D.chapters[level.chapter] or nil
    return {
        def = D, groups = groups, start = groups and (seed or 1) % #groups or 0,
        hold = D ~= nil and level.waveHold ~= false and not (level.complete and level.complete.kind == "time"),
        launched = 0, beaten = 0,                       -- gestartete, vollständig abgeschossene Gruppen
        inGap = 0, gapAt = nil,                         -- Gruppen in dieser Pause, Zeitpunkt des Ereignisses danach
        queue = {}, qn = 0, quiet = 0,
        holdWave = nil, held = 0, heldTotal = 0, holding = false,
    }
end

function Rv.Stage(rv)
    local s = 1 + math.floor(rv.beaten / rv.def.beatenPerStage)
    return s < rv.def.stages and s or rv.def.stages
end

--- Gegner einer Gruppe ist weg. Nur eine vollständig abgeschossene Gruppe hebt die Stufe.
function Rv.Gone(rv, group, killed)
    group.left = group.left - 1
    if not killed then group.lost = true end
    if group.left <= 0 and not group.lost then rv.beaten = rv.beaten + 1 end
end

local function Launch(rv, st)
    local n = rv.launched
    local stage = Rv.Stage(rv)
    local flip = n % 2 == 1
    local group = { left = 0, lost = false }
    for _, s in ipairs(rv.groups[(rv.start + n) % #rv.groups + 1]) do
        if stage >= (s.from or 1) and stage <= (s.to or rv.def.stages) then
            local mirror = (s.mirror or false) ~= flip
            for i = 0, (s.count or 1) - 1 do
                rv.qn = rv.qn + 1
                rv.queue[rv.qn] = { at = st.time + (s.delay or 0) + i * (s.interval or 0), spec = s, mirror = mirror,
                                    group = group }
                group.left = group.left + (s.formation and #s.formation or 1)
            end
        end
    end
    rv.launched, rv.inGap, rv.quiet = n + 1, rv.inGap + 1, 0
    st.emit(st.EV.RESERVE, rv.inGap, stage)
end

--- Fällige Einflüge starten. Ein abgewiesener Gegner gilt als entkommen.
local function Flush(rv, st)
    local i = 1
    while i <= rv.qn do
        local q = rv.queue[i]
        if st.time >= q.at - 1e-9 then
            local form = q.spec.formation
            for k = 1, form and #form or 1 do
                local off = form and form[k]
                if not st.spawnReserve(q.spec, off and off[1] or 0, off and off[2] or 0, q.mirror, q.group) then
                    Rv.Gone(rv, q.group, false)
                end
            end
            table.remove(rv.queue, i)
            rv.qn = rv.qn - 1
        else
            i = i + 1
        end
    end
end

--- Höchstens ein leichter Rest im Feld? Ziele mit eigener Aufgabe (Tor, Wirker, Paar) zählen nie als Rest.
local function FieldCalm(rv, st)
    local D, es = rv.def, st.enemies
    if rv.qn > 0 or es.n > D.left or st.obstacles.n > 0 or st.zones.n > 0 or st.anomN > 0 then return false end
    for i = 1, es.n do
        local e = es.active[i]
        if e.maxHp > D.leftHp * st.f.hp or e.invulnerable or e.flagOnKill or e.pair or e.site or e.bossPart then
            return false
        end
    end
    for _, b in pairs(st.breach) do if b.down < b.need then return false end end
    return true
end

local function FieldHp(st)
    local hp, es = 0, st.enemies
    for i = 1, es.n do
        local e = es.active[i]
        if not e.invulnerable and not e.ground then hp = hp + e.hp end
    end
    return hp
end

--- Ein Schritt vor der Zeitachse. Rückgabe: true = Zeitachse in diesem Schritt anhalten.
function Rv.Step(rv, st, dt)
    rv.holding = false
    if not rv.def or not (rv.groups or rv.hold) then return false end
    if rv.qn > 0 then Flush(rv, st) end
    if st.boss then
        rv.quiet = 0
        return false
    end
    local Wv, ws = ArcadiaNexus.AFA_Waves, st.waves
    local gate, boss, due, wave = huge, huge, huge, nil
    local running, portal = false, false
    local events = ws.cw.events
    for i = 1, #events do
        local ev, state = events[i], ws.ev[i].state
        if state == 1 then
            running = true
            if ev["repeat"] then portal = true end
        elseif state == 0 and GATE[ev.type] then
            local at = Wv.DueAt(ws, ev)
            if at then
                if at < gate then gate = at end
                if ev.type == "boss" and at < boss then boss = at end
                if ev.type == "spawn" and at < due then due, wave = at, ev.wave end
            end
        end
    end
    -- Nachschub
    if rv.groups then
        if gate < huge and not running and FieldCalm(rv, st) then rv.quiet = rv.quiet + dt else rv.quiet = 0 end
        local D = rv.def
        if rv.quiet >= D.quiet and gate - ws.t >= (boss - gate <= D.bossLead and D.bossGap or D.minGap) then
            if rv.gapAt ~= gate then rv.gapAt, rv.inGap = gate, 0 end
            Launch(rv, st)
            Flush(rv, st)
        end
    end
    -- Warteschleife
    if rv.hold and wave and not running and not portal and ws.t + dt >= due - 1e-9 then
        local w = ws.wave[wave]
        if rv.holdWave ~= wave then rv.holdWave, rv.held = wave, 0 end
        if w.doneEvents == 0 and w.alive == 0 and rv.held < rv.def.holdMax - 1e-9 and FieldHp(st) >= rv.def.holdHp then
            rv.held, rv.heldTotal, rv.holding = rv.held + dt, rv.heldTotal + dt, true
            return true
        end
    end
    return false
end

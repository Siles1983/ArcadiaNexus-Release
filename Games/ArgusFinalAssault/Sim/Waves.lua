local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Wave Engine (Phase 1a, Ereignisse/Flags 4K.1)
    Games/ArgusFinalAssault/Sim/Waves.lua

    Umsetzungsvertrag §7.7. Die Zeitachse eines Levels wird beim Start kompiliert:
        t = absolut (Simulationssekunden), after = Welle geräumt (+ delay).
        Welle = alle Spawn-Ereignisse mit gleicher wave-ID; geräumt = alle ihre Spawns erfolgt und kein Gegner der
        Welle mehr am Leben (abgeschossen, entkommen, vergangen).
        Abschnitt (seg) = Welle; Graze-Budget = grazeBudget des Ereignisses (größter Wert der Welle) oder
        Rules.grazeBudgetWave.
    Spawn-Ereignis: enemy, path, count, interval, mirror, formation (Liste von {dx, dy} – je Takt ein Gegner je
    Formationsplatz), attacks (Override), variant (Spielart des Typs, 6.2). Alle Zeitachsen-Spawns sind belohnungsfähig (GDD §10.1).
    Abschluss: complete.kind = "waves" (alle Ereignisse ausgelöst, alle Wellen geräumt) | "time" (duration).

    Phase 4K.1: Auslöser when = { flag = name } (+ delay) – Flag gesetzt (durch ein flag-Ereignis oder Wv.SetFlag
    aus der Simulation, z. B. Boss/Mission). Ereignisse ohne Welle: banner, flag (flag = name), obstacle (items =
    { { kind, x, dy, vx } }, speed; über api.obstacle), clearBullets (api.clearBullets). Ein Ereignis, dessen Auslöser
    nie eintritt, verhindert den Abschluss "waves" (Validator prüft die Flags).
    Phase 4K.3: boss (boss = id, flag = name; api.boss) – eigener Abschnitt mit Graze-Budget
    grazeBudgetBoss × gespielte Phasen (Boss.PhaseCount, braucht data/diff beim Kompilieren).
    Phase 6.4 (Portale): Spawnfeld flagOnKill = name (ein Gegner, Flag beim Verlassen des Pools, Sim.lua).
    Spawn-Ereignis mit ["repeat"] = { every, untilFlag, reward }: beim Start api.portal(ev); danach wiederholt es
    seine Gruppe (count × Formation) alle every s ab Start, bis untilFlag gesetzt ist (auch mitten in der Gruppe;
    war das Flag schon beim Auslösen gesetzt, endet es ohne Spawn). Belohnt sind nur die ersten reward Gruppen
    (E-6-6: danach 0 Punkte/Drops); api.spawn(ev, offx, offy, reward).
]]

local Wv = {}
ArcadiaNexus.AFA_Waves = Wv

--- Zeitachse kompilieren. Rückgabe: { events, waves = { [id] = {seg, budget, spawnEvents} }, segBudgets, nseg }.
--- data/diff (optional): für das Graze-Budget der Bossabschnitte (ohne: eine Phase).
function Wv.Compile(level, rules, data, diff)
    local out = { events = {}, waves = {}, segBudgets = {}, nseg = 0, waveOrder = {} }
    for i, ev in ipairs(level.timeline) do
        local c = {}
        for k, v in pairs(ev) do c[k] = v end
        c.idx = i
        out.events[i] = c
        if ev.type == "spawn" then
            local w = out.waves[ev.wave]
            if not w then
                out.nseg = out.nseg + 1
                w = { id = ev.wave, seg = out.nseg, budget = rules.grazeBudgetWave, spawnEvents = 0 }
                out.waves[ev.wave] = w
                out.waveOrder[out.nseg] = ev.wave
            end
            w.spawnEvents = w.spawnEvents + 1
            if ev.grazeBudget and (not w.explicit or ev.grazeBudget > w.explicit) then w.explicit = ev.grazeBudget end
        elseif ev.type == "boss" then
            out.nseg = out.nseg + 1
            c.seg = out.nseg
            local def = data and data.Bosses and data.Bosses[ev.boss]
            out.segBudgets[out.nseg] = rules.grazeBudgetBoss * ArcadiaNexus.AFA_Boss.PhaseCount(def, diff)
        end
    end
    for _, w in pairs(out.waves) do
        if w.explicit then w.budget = w.explicit end
        out.segBudgets[w.seg] = w.budget
    end
    -- Anomalien (7.2): Streifer zählen zum Abschnitt der genannten Welle (ohne wave: kein Budget, keine Punkte)
    for _, c in ipairs(out.events) do
        if c.type == "emit" then c.seg = c.wave and out.waves[c.wave] and out.waves[c.wave].seg or 0 end
    end
    return out
end

--- Laufzeitzustand.
function Wv.New(cw)
    local st = { cw = cw, ev = {}, wave = {}, fired = 0, total = #cw.events, t = 0, flags = {} }
    for i = 1, #cw.events do
        st.ev[i] = { state = 0, startT = 0, spawned = 0, nextT = 0, batch = 0 }   -- 0 wartet, 1 läuft, 2 fertig
    end
    for id, w in pairs(cw.waves) do
        st.wave[id] = { doneEvents = 0, total = w.spawnEvents, alive = 0, cleared = false, clearT = 0 }
    end
    return st
end

local function Ready(st, ev)
    if ev.t then return st.t >= ev.t - 1e-9 end
    if ev.after then
        local w = st.wave[ev.after]
        return w and w.cleared and st.t >= w.clearT + (ev.delay or 0) - 1e-9
    end
    if ev.when then
        local ft = st.flags[ev.when.flag]
        return ft ~= nil and st.t >= ft + (ev.delay or 0) - 1e-9
    end
    return true
end

--- Zeitpunkt eines wartenden Ereignisses auf der Zeitachse; nil, solange er nicht feststeht (Reserve.lua).
function Wv.DueAt(st, ev)
    if ev.t then return ev.t end
    if ev.after then
        local w = st.wave[ev.after]
        return w and w.cleared and w.clearT + (ev.delay or 0) or nil
    end
    if ev.when then
        local ft = st.flags[ev.when.flag]
        return ft and ft + (ev.delay or 0) or nil
    end
    return st.t
end

--- Flag setzen (erstes Setzen zählt; Zeit = aktuelle Zeitachsenzeit). Rückgabe: true, wenn neu gesetzt.
function Wv.SetFlag(st, name)
    if st.flags[name] then return false end
    st.flags[name] = st.t
    return true
end

function Wv.HasFlag(st, name) return st.flags[name] ~= nil end

--- Gegner einer Welle ist weg (Abschuss, Flucht, vergangen).
function Wv.EnemyGone(st, waveId)
    local w = st.wave[waveId]
    if w then w.alive = w.alive - 1 end
end

local function FinishSpawn(st, rs, ev)
    rs.state = 2
    st.fired = st.fired + 1
    local w = st.wave[ev.wave]
    w.doneEvents = w.doneEvents + 1
end

--- Einen Schritt. api: { spawn(ev, offx, offy, reward) → Gegner|nil, banner(ev), flag(ev), obstacle(ev),
--- clearBullets(ev), boss(ev), portal(ev), hold(ev) }. hold (9.2): true hält die Uhr eines repeat-Ereignisses an
--- (Hangartor geschlossen) – Start und nächster Spawn verschieben sich um dt, nichts wird nachgeholt.
function Wv.Step(st, dt, api)
    st.t = st.t + dt
    local events = st.cw.events
    for i = 1, #events do
        local ev, rs = events[i], st.ev[i]
        local rep = ev["repeat"]
        if rs.state == 0 and Ready(st, ev) then
            rs.state, rs.startT, rs.nextT, rs.batch = 1, st.t, st.t, 0
            if rep then
                if st.flags[rep.untilFlag] then
                    FinishSpawn(st, rs, ev)
                elseif api.portal then
                    api.portal(ev)
                end
            elseif ev.type ~= "spawn" then
                local ty = ev.type
                if ty == "banner" then
                    if api.banner then api.banner(ev) end
                elseif ty == "flag" then
                    if Wv.SetFlag(st, ev.flag) and api.flag then api.flag(ev) end
                elseif ty == "obstacle" then
                    if api.obstacle then api.obstacle(ev) end
                elseif ty == "emit" then
                    if api.emit then api.emit(ev) end
                elseif ty == "hazard" then
                    if api.hazard then api.hazard(ev) end
                elseif ty == "scroll" then
                    if api.scroll then api.scroll(ev) end
                elseif ty == "clearBullets" then
                    if api.clearBullets then api.clearBullets(ev) end
                elseif ty == "boss" then
                    if api.boss then api.boss(ev) end
                end
                rs.state = 2
                st.fired = st.fired + 1
            end
        end
        if rs.state == 1 and rep and st.flags[rep.untilFlag] then FinishSpawn(st, rs, ev) end
        if rs.state == 1 and rep and api.hold and api.hold(ev) then
            rs.startT, rs.nextT = rs.startT + dt, rs.nextT + dt
        elseif rs.state == 1 then
            local count = ev.count or 1
            local reward = not rep or rs.batch < (rep.reward or 0)
            while rs.spawned < count and st.t >= rs.nextT - 1e-9 do
                local w = st.wave[ev.wave]
                local form = ev.formation
                if form then
                    for _, off in ipairs(form) do
                        if api.spawn(ev, off[1], off[2], reward) then w.alive = w.alive + 1 end
                    end
                else
                    if api.spawn(ev, 0, 0, reward) then w.alive = w.alive + 1 end
                end
                rs.spawned = rs.spawned + 1
                rs.nextT = rs.nextT + (ev.interval or 0)
            end
            if rs.spawned >= count then
                if rep then                                  -- nächste Gruppe (Ende über untilFlag)
                    rs.batch, rs.spawned = rs.batch + 1, 0
                    rs.nextT = rs.startT + rep.every * rs.batch
                else
                    FinishSpawn(st, rs, ev)
                end
            end
        end
    end
    for _, w in pairs(st.wave) do
        if not w.cleared and w.doneEvents >= w.total and w.alive <= 0 then
            w.cleared, w.clearT = true, st.t
        end
    end
end

--- Abschluss prüfen.
function Wv.Complete(st, level)
    local kind = level.complete and level.complete.kind or "waves"
    if kind == "time" then return st.t >= (level.duration or 0) end
    if st.fired < st.total then return false end
    for _, w in pairs(st.wave) do if not w.cleared then return false end end
    return true
end

--- Anzahl belohnungsfähiger Gegner der Zeitachse (Formation × count), je Gegnertyp – für Validator/MaxScore.
--- Wiederholte Spawns (6.4) zählen mit ihren belohnten Gruppen (repeat.reward).
function Wv.SpawnCounts(level)
    local out, total = {}, 0
    for _, ev in ipairs(level.timeline) do
        if ev.type == "spawn" then
            local rep = ev["repeat"]
            local n = (ev.count or 1) * (ev.formation and #ev.formation or 1) * (rep and (rep.reward or 0) or 1)
            out[ev.enemy] = (out[ev.enemy] or 0) + n
            total = total + n
        end
    end
    return out, total
end

--- Gegner mit flagOnKill (Portalwirker, 6.4). Rückgabe: { [flag] = Ereignis }, Anzahl.
function Wv.FlagOnKillCount(level)
    local out, n = {}, 0
    for _, ev in ipairs(level.timeline) do
        if ev.type == "spawn" and ev.flagOnKill then
            out[ev.flagOnKill] = ev
            n = n + 1
        end
    end
    return out, n
end

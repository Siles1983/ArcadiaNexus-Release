local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Enemy Engine (Phase 1a, Schildstrahl 4K.2)
    Games/ArgusFinalAssault/Sim/Enemies.lua

    Umsetzungsvertrag §7.5. Gegner sind gepoolte Tabellen. gen zählt jede Wiederverwendung hoch: Emitter merken sich
    gen ihres Besitzers und enden, wenn der Gegner stirbt oder das Objekt neu vergeben wird.
    Angriffe: je Angriff nächster Zeitpunkt (start, dann every); geschossen wird erst, wenn der Gegner im Feld ist
    und seit dem Eintritt enterFireDelay vergangen ist (Fairness 6). dieAfterAttack: Gegner vergeht nach der ersten
    Salve OHNE Punkte/Drops (Mine). Belohnung nur, wenn reward = true (belohnungsfähiger Spawn, GDD §10.1).

    Schildstrahl (4K.2, GDD §8.1 Unterstützungsschiff): Ein Gegner mit def.beam schirmt das nächste Ziel mit
    def.shieldable im Feld innerhalb von beam.range ab (je Ziel höchstens ein Strahl). Abgeschirmte Gegner nehmen
    keinen Schaden (Treffer zeigen Funken: shieldHit). Stirbt das Ziel oder verlässt es die Reichweite, sucht der
    Strahl nach beam.retarget s ein neues; stirbt der Träger, ist das Ziel sofort verwundbar (En.Unlink).
    Eine Variante mit beam = false hat keinen Strahl (6.4 Portalwirker); e.beam ist der wirksame Strahl.

    Positionswechsel (7.3, relocate, Sim/Movement.lua): phased = ausgeblendet – keine Körperkollision, kein Schaden,
    keine Angriffe; nach dem Einblenden gilt die Eintrittsverzögerung neu (Fairness 6). pair: Paar-Kennung aus dem
    Spawn (Mission pairWithin, E-7-6).

    Ortsobjekte (9.2, E-9-3, Hangartor site_hangar): def.site, Bodenziel mit Zyklus def.cycle = { closed, open } ab
    dem Eintritt ins Feld – geschlossen versiegelt (Funken), offen verwundbar. Zustand: open, cycT (Zeit im Zyklus),
    cycN (abgeschlossene offene Fenster); jeden Wechsel meldet ctx.onSite(e, open). Den Drohnenstrom hält die Zeitachse
    an, solange das Tor geschlossen ist (Sim.lua waveApi.hold).

    Wiederbelebung (9.3, E-9-4): revive aus dem Spawn (Paar). Der erste Gefallene eines Paares bleibt als downed im
    Pool (phased, unsichtbar, ohne Bewegung und Angriffe), bis der Partner fällt oder Sim.lua ihn zurückholt.

    Portale (6.4): flagOnKill aus dem Spawn – die Simulation setzt dieses Flag, sobald der Gegner den Pool verlässt
    (Sim.lua); portalT = Zeitpunkt der Portalöffnung (nur Effekt und Mission killWithin, keine Kollision).
]]

local En = {}
ArcadiaNexus.AFA_Enemies = En

local Mv = ArcadiaNexus.AFA_Movement
local Pat = ArcadiaNexus.AFA_Patterns

local function Make() return { gen = 0, atkNext = {}, atkEvery = {}, atkProg = {}, atkOx = {}, atkOy = {} } end

local function Reset(e)
    e.gen = e.gen + 1
    e.alive = true
    e.type, e.def = nil, nil
    e.x, e.y, e.px, e.py = 0, 0, 0, 0
    e.hp, e.maxHp, e.r = 1, 1, 8
    e.points, e.drop, e.reward = 0, 0, false
    e.variant = nil                 -- Spielart aus dem Spawn (6.2, z. B. Tanker)
    e.powerup = nil                 -- feste Power-up-Zuordnung aus dem Spawn-Ereignis (Phase 4.1)
    e.ground, e.dieAfterAttack = false, false
    e.age, e.inField, e.enterT = 0, false, -1
    e.wave, e.seg = nil, 0
    e.natk = 0
    e.hitFlash = 0
    e.bodyHitT = -99
    e.beamTarget, e.shieldedBy, e.beamWait, e.shieldHit = nil, nil, 0, 0
    e.beam = nil                    -- wirksamer Schildstrahl (def.beam, außer Variante beam = false)
    e.flagOnKill, e.portalT = nil, nil                      -- Portalwirker (6.4)
    e.bossPart, e.sealed, e.partId = false, false, nil      -- Bosskomponente (4K.3, Sim/Boss.lua)
    e.salvo, e.relocated, e.pair = 0, false, nil            -- relocate und Paare (7.3)
    e.revive, e.downed, e.downT, e.finish = nil, false, 0, false             -- Wiederbelebung im Paar (9.3, E-9-4)
    e.rl, e.phased, e.fade = 0, false, 1
    e.reserve = nil                 -- Gruppe des Nachschubs (Reserve.lua)
    e.site, e.open, e.cycT, e.cycN = false, false, 0, 0   -- Ortsobjekt mit Zyklus (9.2, E-9-3)
    e.invulnerable = false          -- unzerstörbar (8.3, E-8-4: Variante emitter): Funken statt Schaden, keine Flucht
end

function En.NewPool(capacity)
    return ArcadiaNexus.AFA_Pool.New(capacity, Make, Reset)
end

--- opts: { mirror, ox, oy, attacks (Override), variant, wave, seg, reward, diff (Difficulty-Eintrag), powerup, flagOnKill,
---         pair, revive, reserve }
--- Angriffe: attacks des Spawns vor denen der Variante (def.variants[variant]) vor denen des Typs.
--- progs: kompilierte Muster, paths: kompilierte Pfade.
function En.Spawn(pool, data, progs, paths, typeId, pathId, opts)
    local def = data.Enemies[typeId]
    local cpath = paths[pathId]
    if not def or not cpath then error("AFA enemy: unbekannter Typ/Pfad " .. tostring(typeId) .. "/" .. tostring(pathId)) end
    local e = pool:Acquire()
    if not e then return nil end
    local f = opts.diff
    local var = opts.variant and def.variants and def.variants[opts.variant]
    if opts.variant and not var then error("AFA enemy: unbekannte Variante " .. tostring(opts.variant)) end
    e.type, e.def = typeId, def
    e.maxHp = math.floor(((var and var.hp) or def.hp) * f.hp + 0.5)     -- Variante kann hp ersetzen (6.4)
    e.hp = e.maxHp
    e.r = def.r
    e.points = math.floor(((var and var.points) or def.points) * f.points + 0.5)    -- Variante: points/drop (8.3)
    e.drop = (var and var.drop) or def.drop or 0
    e.invulnerable = var and var.invulnerable and true or false
    e.dropEvery = def.dropEvery or 1
    e.reward = opts.reward and true or false
    e.powerup = opts.powerup
    e.ground = def.ground and true or false
    if def.site then e.site, e.sealed = true, true end      -- Hangartor: geschlossen bis zum ersten Fenster
    e.dieAfterAttack = def.dieAfterAttack and true or false
    e.wave, e.seg = opts.wave, opts.seg or 0
    Mv.Begin(e, cpath, opts.mirror, opts.ox, opts.oy)
    e.variant = opts.variant
    e.beam = def.beam
    if var and var.beam == false then e.beam = nil end
    e.flagOnKill = opts.flagOnKill
    e.pair = opts.pair
    e.revive = opts.revive
    e.reserve = opts.reserve
    local attacks = opts.attacks or (var and var.attacks) or def.attacks or {}
    local n = 0
    for _, a in ipairs(attacks) do
        n = n + 1
        e.atkProg[n] = progs[a.pattern]
        if not e.atkProg[n] then error("AFA enemy: unbekanntes Muster " .. tostring(a.pattern)) end
        e.atkNext[n] = (a.start or 0) * f.react / 0.75          -- Reaktionszeit relativ zu Normal
        e.atkEvery[n] = a.every and a.every * f.interval or nil
        local at = a.at or { 0, 0 }
        e.atkOx[n], e.atkOy[n] = at[1], at[2]
    end
    e.natk = n
    return e
end

--- Bosskomponente anlegen (Sim/Boss.lua): keine Punkte, keine Drops, kein Pfad; Position und Angriffe setzt der Boss.
function En.SpawnPart(pool, def, x, y, hpScale)
    local e = pool:Acquire()
    if not e then return nil end
    e.type, e.def = "boss", def
    e.maxHp = math.floor(def.hp * (hpScale or 1) + 0.5)
    e.hp = e.maxHp
    e.r = def.r
    e.bossPart, e.sealed = true, true
    e.x, e.y, e.px, e.py = x, y, x, y
    e.inField, e.enterT = true, 0
    return e
end

local function InField(e, W, H)
    return e.x >= 0 and e.x <= W and e.y >= 0 and e.y <= H
end

--- Alle Gegner einen Schritt weiterführen. ctx: { rules, tx, ty, scroll (Bodentempo), emitters, onEscape(e) }.
function En.Update(pool, dt, ctx)
    local rules = ctx.rules
    local W, H = rules.fieldW, rules.fieldH
    local margin = 64
    local active = pool.active
    local i = pool.n
    while i >= 1 do
        local e = active[i]
        e.age = e.age + dt
        if e.hitFlash > 0 then e.hitFlash = e.hitFlash - dt end
        if not e.bossPart and not e.downed then             -- Bosskomponenten führt Sim/Boss.lua; downed ruht (9.3)
            local running = Mv.Step(e, dt, ctx.tx, ctx.ty, ctx.scroll)
            if not e.inField and InField(e, W, H) then
                e.inField, e.enterT = true, e.age
            end
            if e.relocated then e.relocated, e.enterT = false, e.age end
            local cy = e.site and e.inField and e.def.cycle
            if cy then                                          -- Hangartor (9.2): geschlossen → offen → …
                local t = e.age - e.enterT
                local per = cy.closed + cy.open
                local ct = t - math.floor(t / per) * per
                local open = ct >= cy.closed
                if e.open ~= open then
                    if not open then e.cycN = e.cycN + 1 end
                    if ctx.onSite then ctx.onSite(e, open) end
                end
                e.open, e.sealed, e.cycT = open, not open, ct
            end
            local remove = false
            local low = e.mv.below and e.y < (ctx.ty or 0) + Mv.BELOW_FIRE   -- von unten (9.1): erst über dem Schiff
            if e.phased then                                    -- ausgeblendet (7.3): keine Angriffe
            elseif e.inField and not low and e.age - e.enterT >= rules.enterFireDelay then
                for k = 1, e.natk do
                    local t = e.atkNext[k]
                    if t and e.age >= t then
                        local ox = e.mirror and -e.atkOx[k] or e.atkOx[k]
                        local em = Pat.Start(ctx.emitters, e.atkProg[k], e.x + ox, e.y + e.atkOy[k], e, ox, e.atkOy[k], e.seg, 0, ctx)
                        if not em then ctx.stats.refusedEmitters = ctx.stats.refusedEmitters + 1 end
                        -- im Takt weiter; während einer Sperre (von unten, ausgeblendet) verpasste Schüsse entfallen (N-037)
                        local nx = e.atkEvery[k] and (t + e.atkEvery[k]) or nil
                        if nx and nx <= e.age then nx = e.age + e.atkEvery[k] end
                        e.atkNext[k] = nx
                        if e.dieAfterAttack then remove = true end
                    end
                end
            elseif e.inField then
                -- Fairness 6: Angriffe, die vor Ablauf der Eintrittsverzögerung fällig wären, rücken nach
                for k = 1, e.natk do
                    local t = e.atkNext[k]
                    if t and t < e.enterT + rules.enterFireDelay then e.atkNext[k] = e.enterT + rules.enterFireDelay end
                end
            end
            if remove then
                -- Mine: zündet und vergeht ohne Belohnung; die t=0-Salve hat Pat.Start bereits ausgelöst
                ctx.onExpire(e)
            elseif not running or (e.inField and (e.x < -margin or e.x > W + margin or e.y < -margin or e.y > H + margin)) then
                ctx.onEscape(e)
            elseif not e.inField and e.age > 30 then
                ctx.onEscape(e)                                 -- nie eingetreten: Datenfehler, nicht hängenbleiben
            end
        end
        i = i - 1
    end
end

--- Schaden zufügen. Rückgabe: true, wenn der Gegner dadurch zerstört wurde. Abgeschirmt: kein Schaden, Funken.
function En.Damage(e, amount)
    if not e.alive or e.phased then return false end
    if e.shieldedBy or e.sealed or e.invulnerable then
        e.shieldHit = 0.08
        return false
    end
    e.hp = e.hp - amount
    e.hitFlash = 0.08
    return e.hp <= 0
end

--- Strahlverbindungen eines Gegners lösen, bevor er den Pool verlässt (Abschuss, Flucht, vergangen).
function En.Unlink(e)
    local t = e.beamTarget
    if t then t.shieldedBy = nil; e.beamTarget = nil end
    local s = e.shieldedBy
    if s then s.beamTarget = nil; s.beamWait = s.beam.retarget; e.shieldedBy = nil end
end

--- Schildstrahlen einen Schritt weiterführen (nach En.Update). Ziel = nächster freier abschirmbarer Gegner im Feld.
function En.UpdateBeams(pool, dt)
    local a = pool.active
    for i = 1, pool.n do
        local e = a[i]
        if e.shieldHit > 0 then e.shieldHit = e.shieldHit - dt end
        local beam = e.beam
        if beam then
            local t, r2 = e.beamTarget, beam.range * beam.range
            if t then
                local dx, dy = t.x - e.x, t.y - e.y
                if dx * dx + dy * dy > r2 or not e.inField then
                    t.shieldedBy, e.beamTarget = nil, nil
                    e.beamWait = beam.retarget
                end
            elseif e.beamWait > 0 then
                e.beamWait = e.beamWait - dt
            elseif e.inField then
                local best, bestD
                for j = 1, pool.n do
                    local c = a[j]
                    if c ~= e and c.def.shieldable and c.inField and not c.shieldedBy then
                        local dx, dy = c.x - e.x, c.y - e.y
                        local d2 = dx * dx + dy * dy
                        if d2 <= r2 and (not bestD or d2 < bestD) then best, bestD = c, d2 end
                    end
                end
                if best then best.shieldedBy, e.beamTarget = e, best end
            end
        end
    end
end

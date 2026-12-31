local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Simulationszustand und Schrittfolge (Phase 1a, Waffen/Power-ups 4.1)
    Games/ArgusFinalAssault/Sim/Sim.lua

    Umsetzungsvertrag §5, §7. Reine Lua-Logik ohne WoW-API: läuft headless (Werkzeuge, Tests, Benchmarks) und
    später unverändert in der Engine. Ein Schritt = Rules.dt. Gleicher Seed + gleiche Eingabefolge + gleiche Daten
    → gleicher Zustand (Checksum, Test afa_determinism).

    Schrittfolge (fest, Reihenfolge ist Teil des Determinismus):
        1 Spieler: Zustände (i-frames, Schild, Abklingzeiten), Bewegung
        2 Matrix (Flanke: Lichtwelle, Naaru-Strahl oder Bastion), 3 Spielerwaffen (Bolzen, Lichtkanonen-Zustand)
        4 Nachschub und Warteschleife (Reserve.lua), Zeitachse (Spawns, Hindernisse, Flags), 5 Gegner (Bewegung, Angriffe → Emitter), 6 Emitter (Salven)
        7 Gegnerprojektile, 8 Spielerprojektile (zielsuchende vorher gelenkt), 8b Hindernisse bewegen,
        8c Projektile beider Seiten ↔ Hindernisse (Deckung, 4K.1),
        9 Spielerprojektile ↔ Gegner (Raster), danach Strahlen (Naaru, Lichtkanone),
        10 Gegnerprojektile ↔ Spieler (Treffer/Streifer/Bastion), 11 Schiff ↔ Gegnerkörper und Hindernisse,
        11b Pickups (sinken, aufsammeln, Wirkung), 12 Ende (Hülle 0 → verloren; Zeitachse fertig → gewonnen, Boni)

    Ereignisse für Renderer/Sound/Statistik: Zahlencodes in einem Ringpuffer (EVENT_RING Einträge, laufender Kopf
    st.evHead). Leser merken sich ihren letzten Kopf; nichts wird im Takt allokiert.
]]

local Sim = {}
ArcadiaNexus.AFA_Sim = Sim

local floor = math.floor
local Rng = ArcadiaNexus.AFA_Rng
local Proj = ArcadiaNexus.AFA_Projectiles
local Pat = ArcadiaNexus.AFA_Patterns
local Mv = ArcadiaNexus.AFA_Movement
local En = ArcadiaNexus.AFA_Enemies
local Pl = ArcadiaNexus.AFA_Player
local Wv = ArcadiaNexus.AFA_Waves
local Rv = ArcadiaNexus.AFA_Reserve
local Sc = ArcadiaNexus.AFA_Scoring
local Col = ArcadiaNexus.AFA_Collision
local Pu = ArcadiaNexus.AFA_PowerUps
local Ob = ArcadiaNexus.AFA_Obstacles
local Zn = ArcadiaNexus.AFA_Zones
local Lz = ArcadiaNexus.AFA_Lasers
local Boss = ArcadiaNexus.AFA_Boss

Sim.EVENT_RING = 512
Sim.EV = { SPAWN = 1, KILL = 2, ESCAPE = 3, HIT = 4, GRAZE = 5, MATRIX = 6, BANNER = 7, WIN = 8, LOSS = 9,
           SHIELD_UP = 10, BODY = 11, EXPIRE = 12,
           PICKUP = 13, POWERUP = 14, PICKUP_LOST = 15,     -- a = Index der Art in PowerUps.order
           OBSTACLE_DOWN = 16,                              -- Hindernis zerstört (a = 0)
           CLEAR = 17,                                      -- Projektile geräumt (a = Anzahl)
           FLAG = 18,                                       -- Flag-Ereignis der Zeitachse (a = Ereignisindex)
           BOSS_START = 19, BOSS_PHASE = 20, BOSS_WARN = 21, -- 4K.3: a = Ereignisindex / Phase / Angriffsindex
           BOSS_DOWN = 22, BOSS_REBUILD = 23,
           PORTAL = 24,                                     -- 6.4: a = 1 Portal öffnet / 0 schließt, Ort = Wirker
           ZONE = 25,                                       -- 6.5: a = 1 Vorwarnung / 2 Einschlag, b = 1 getroffen;
                                                            --      Ort = Zone, s = Radius (Rechteck: größere Halbseite)
           BOSS_REGEN = 26,                                 -- 6.5: Komponente regeneriert, Ort = Komponente
           ANOMALY = 27,                                    -- 7.2: a = 1 Vorwarnung / 2 Ausbruch / 0 vorbei, b = Ereignisindex;
                                                            --      Ort = Anomalie, s = Vorwarnzeit
           BOSS_EYE = 28,                                   -- 7.4: a = 1 Fenster öffnet / 0 schließt / 2 aufgeladen
           TELEPORT = 29,                                   -- 7.4: a = 1 Marke (Ort = Ziel) / 2 Ausblenden / 0 angekommen
           SITE = 30,                                       -- 9.2: Hangartor a = 1 öffnet / 0 schließt, Ort = Tor
           REVIVE = 31,                                     -- 9.3: a = 1 gefallen (Fenster) / 2 Marke / 0 zurück, Ort = Gegner
           RESERVE = 33,                                    -- Remaster: Nachschub startet, a = Nummer in der Pause, b = Stufe
           LASER = 32 }                                     -- 10 (E-10-7): Laser feuert (nach der Vorwarnung), Ort = Mündung
-- EV.MATRIX: a = entfernte Projektile, b = Fähigkeit (Index in Upgrades.abilityOrder)
-- EV.KILL: a = Punkte, b = 1 Belohnung + 2 Bosskomponente. Ort (x, y, s) für die Darstellung (3.5): KILL/EXPIRE/
-- OBSTACLE_DOWN Ort und Radius, HIT/BODY/MATRIX Schiff, BOSS_* Bossursprung. Nicht in der Prüfsumme (nur Anzeige).
local EV = Sim.EV

--- Daten für eine Schwierigkeit kompilieren (einmal beim Laden).
function Sim.Compile(data, diff)
    if not data.Difficulty[diff] then error("AFA sim: unbekannte Schwierigkeit " .. tostring(diff)) end
    local comp = { data = data, diff = diff, f = data.Difficulty[diff], progs = Pat.CompileAll(data, diff), paths = {} }
    for id, p in pairs(data.Paths) do comp.paths[id] = Mv.CompilePath(id, p) end
    return comp
end

local function Emit(st, code, a, b, x, y, s)
    local h = st.evHead + 1
    st.evHead = h
    local slot = (h - 1) % Sim.EVENT_RING + 1
    local r, q = st.evRing, st.evPos
    r[slot * 3 - 2], r[slot * 3 - 1], r[slot * 3] = code, a or 0, b or 0
    q[slot * 3 - 2], q[slot * 3 - 1], q[slot * 3] = x or 0, y or 0, s or 0
end
Sim.Emit = Emit

--- Ereignis Nummer h lesen (nur gültig, solange h > evHead − EVENT_RING). Rückgabe: code, a, b, x, y, s.
function Sim.ReadEvent(st, h)
    if h <= st.evHead - Sim.EVENT_RING or h > st.evHead then return nil end
    local slot = (h - 1) % Sim.EVENT_RING + 1
    local r, q = st.evRing, st.evPos
    local i = slot * 3
    return r[i - 2], r[i - 1], r[i], q[i - 2], q[i - 1], q[i]
end

--- Neue Levelsimulation. opts: { seed, loadout, levelData (statt data.Levels[levelId]), ghost (Geisterlauf, E-4K-4) }.
function Sim.New(comp, levelId, opts)
    opts = opts or {}
    local data, R = comp.data, comp.data.Rules
    local level = opts.levelData or data.Levels[levelId]
    if not level then error("AFA sim: unbekanntes Level " .. tostring(levelId)) end
    local cw = Wv.Compile(level, R, data, comp.diff)
    local st = {
        comp = comp, data = data, R = R, f = comp.f, level = level,
        seed = opts.seed or 1,
        rng = Rng.New(Rng.Derive(opts.seed or 1, "patterns")),
        tick = 0, time = 0,
        result = nil,                                  -- nil läuft, "win" | "loss"
        bullets = Proj.NewPool(R.pools.enemyBullets),
        pbullets = Proj.NewPool(R.pools.playerBullets),
        enemies = En.NewPool(R.pools.enemies),
        obstacles = Ob.NewPool(R.pools.obstacles or 32),
        zones = Zn.NewPool(R.pools.zones or 16),
        lasers = Lz.NewPool(R.pools.lasers or 4),         -- Gegnerlaser (8.4, E-8-5)
        emitters = Pat.NewEmitterPool(R.pools.emitters),
        grid = Col.NewGrid(R.fieldW, R.fieldH, 60, 24),
        player = Pl.New(data, comp.diff, opts.loadout),
        waves = Wv.New(cw), cw = cw,
        reserve = Rv.New(level, data, opts.seed),
        evRing = {}, evPos = {}, evHead = 0,
        stats = { spawned = 0, fairSkips = 0, refusedBullets = 0, refusedEmitters = 0, refusedPlayerBullets = 0,
                  refusedEnemies = 0, collisionChecks = 0, peakBullets = 0, peakEnemies = 0, matrixUses = 0,
                  matrixCleared = 0, bodyHits = 0, beamHits = 0, bastionCleared = 0, pulseCleared = 0,
                  blocked = 0, obstacleHits = 0, obstaclesDown = 0, refusedObstacles = 0, cleared = 0,
                  detonations = 0 },
        missionOk = nil,
        missionBroken = false,                         -- ereignisgebundene Mission verfehlt (4K.2)
        casters = {}, castersKilled = 0,               -- Portalwirker je flagOnKill-Flag (6.4)
        sites = 0, sitesKilled = 0,                    -- Hangartore (9.2, E-9-3, firstOpenKill)
        inBoss = false,                                -- Bosskampf läuft (Treffer zählen als Bosstreffer)
        boss = nil, bossesDown = 0, bossHitsList = {}, -- Boss Engine (4K.3)
        bossRegens = 0,                                -- Regenerationen von Bosskomponenten (6.5, maxRegens)
        partsMissed = false,                           -- eine Phase endete mit lebenden spawn-Komponenten (7.4)
        anomalies = {}, anomN = 0,                     -- Anomalien (7.2, E-7-2): Vorwarnung → Umgebungs-Emitter
        flagHits = nil,                                -- Treffer beim Setzen des Missionsflags (noShieldLossAfter, 7.2)
        hitsFrom = {},                                 -- Zonentreffer je Herkunft source (8.1, noHitFrom; Laser 8.4)
        summonWaves = 0,                               -- Beschwörungswellen eines Bosses (8.4, partsBeforeSummons)
        pairs = {}, pairN = 0,                         -- Elitepaare (7.3, E-7-6): [id] = { n, dead, t (erster Abschuss) }
        reviveList = {}, revives = 0,                  -- Paare mit Wiederbelebung (9.3, E-9-4), ausgelöste Rückkehren
        pairBar = nil, pairBarName = nil,              -- Paar im Boss-Balken (9.3)
        ghost = opts.ghost and true or false,
    }
    for i = 1, Sim.EVENT_RING * 3 do st.evRing[i], st.evPos[i] = 0, 0 end
    st.score = Sc.New(R, comp.f, cw.segBudgets, Sc.ReserveCap(data, level, comp.diff))
    st.pu = Pu.New(data, level, st.seed)
    st.abilityIdx = {}
    for i, id in ipairs(data.Upgrades.abilityOrder) do st.abilityIdx[id] = i end

    -- Rückrufe einmal anlegen (keine Closures im Takt)
    -- killed: abgeschossen (nicht entkommen/vergangen). Portalwirker (6.4) setzen ihr Flag in jedem Fall, damit das
    -- Portal schließt und die Zeitachse endet; killWithin verlangt den Abschuss binnen seconds nach der Öffnung.
    local function removeEnemy(e, killed)
        local pr = e.pair and st.pairs[e.pair]
        if pr then                                     -- pairWithin (7.3): Flucht bricht, Abschuss startet das Fenster
            local m = st.level.mission
            if killed then
                pr.dead = pr.dead + 1
                if not pr.t then pr.t = st.time
                elseif m and m.kind == "pairWithin" and st.time - pr.t > (m.seconds or 3) then st.missionBroken = true end
            elseif m and m.kind == "pairWithin" then
                st.missionBroken = true
            end
        end
        if e.site then                                 -- Hangartor (9.2): Flucht bricht firstOpenKill
            if killed then st.sitesKilled = st.sitesKilled + 1
            elseif st.level.mission and st.level.mission.kind == "firstOpenKill" then st.missionBroken = true end
        end
        local fk = e.flagOnKill
        if fk then
            local m = st.level.mission
            if killed then st.castersKilled = st.castersKilled + 1 end
            if m and m.kind == "killWithin" and (not killed or (e.portalT and st.time - e.portalT > (m.seconds or 20))) then
                st.missionBroken = true
            end
            if e.portalT then Emit(st, EV.PORTAL, 0, 0, e.x, e.y, e.r) end
            if st.casters[fk] == e then st.casters[fk] = nil end
            if Wv.SetFlag(st.waves, fk) then Emit(st, EV.FLAG, 0, 0) end
        end
        local mate = e.revive and Sim.Mate(st, e)
        e.alive = false
        En.Unlink(e)
        if e.reserve then Rv.Gone(st.reserve, e.reserve, killed) else Wv.EnemyGone(st.waves, e.wave) end
        st.enemies:Release(e)
        -- Wiederbelebung (9.3): fällt oder geht der Partner, ist der Liegende endgültig besiegt (schon gewertet).
        -- Entfernt wird er erst in Sim.UpdateRevive, nicht mitten in einer Schleife über den Gegnerpool.
        if mate and mate.downed then mate.finish = true end
    end
    st.removeEnemy = removeEnemy
    st.EV = EV
    st.emit = function(code, a, b, x, y, s) Emit(st, code, a, b, x, y, s) end
    st.clearBullets = function() return Sim.ClearBullets(st) end
    st.onKill = function(e)
        if not e.alive or e.downed then return end
        local pts = Sc.Kill(st.score, e)
        -- b = Marken: 1 belohnt, 2 Bosskomponente, 4 Bodenziel (6.3: Wrack), 8 Ortsobjekt (9.2: Tor-Wrack)
        Emit(st, EV.KILL, pts, (e.reward and 1 or 0) + (e.bossPart and 2 or 0) + (e.ground and 4 or 0)
            + (e.site and 8 or 0), e.x, e.y, e.r)
        if e.reward then
            Pl.AddCharge(st.player, R.killCharge)
            local o = Pu.OnRewardKill(st.pu, e)
            if o then Emit(st, EV.PICKUP, o.ki, 0) end
        end
        -- Wiederbelebung (9.3, E-9-4): der Erste des Paares fällt nur vorläufig, bis der Partner im Fenster fällt
        local mate = e.revive and Sim.Mate(st, e)
        if mate and not mate.downed then
            e.downed, e.phased, e.fade, e.downT, e.hp, e.rl, e.hitFlash = true, true, 0, st.time, 0, 0, 0
            Emit(st, EV.REVIVE, 1, 0, e.x, e.y, e.r)
            return
        end
        removeEnemy(e, true)
    end
    st.onEscape = function(e)
        -- Emitter (8.3) und Nachschub zählen nicht als Flucht
        if not e.invulnerable and not e.reserve then st.score.escapes = st.score.escapes + 1 end
        Emit(st, EV.ESCAPE, 0, 0)
        removeEnemy(e)
    end
    st.onExpire = function(e)
        if e.dieAfterAttack then st.stats.detonations = st.stats.detonations + 1 end
        Emit(st, EV.EXPIRE, e.dieAfterAttack and 1 or 0, 0, e.x, e.y, e.r)
        removeEnemy(e)
    end
    st.patCtx = { bullets = st.bullets, tx = 0, ty = 0, rules = R, stats = st.stats, spawn = Proj.Spawn, rng = st.rng }
    -- Bodentempo (8.2, E-8-3): st.scroll läuft, scrollDist = zurückgelegter Boden (Hintergrund liest ihn)
    st.scroll, st.scrollBase, st.scrollDist, st.scrollRamp = level.scroll or 30, level.scroll or 30, 0, nil
    st.breach = {}                                   -- Mauerdurchbruch je obstacle-Ereignis: { need, down, flag }
    st.enCtx = { rules = R, tx = 0, ty = 0, scroll = level.scroll or 30, emitters = st.emitters, stats = st.stats, onEscape = st.onEscape,
                 onExpire = st.onExpire, spawn = Proj.Spawn, bullets = st.bullets, rng = st.rng,
                 -- Hangartor öffnet/schließt (9.2): firstOpenKill verlangt den Abschuss im ersten offenen Fenster
                 onSite = function(e, open)
                     local m = st.level.mission
                     if not open and m and m.kind == "firstOpenKill" then st.missionBroken = true end
                     Emit(st, EV.SITE, open and 1 or 0, 0, e.x, e.y, e.r)
                 end }
    st.onSplit = Pat.SplitHandler(st.emitters, st.patCtx)
    local function graze(o)
        local _, charge = Sc.Graze(st.score, o.seg)
        if charge > 0 then Pl.AddCharge(st.player, charge) end
        Emit(st, EV.GRAZE, o.seg, 0)
    end
    st.onLeaveNear = function(o)
        if not o.grazed and not o.hit and not Pl.Invulnerable(st.player) then
            o.grazed = true
            graze(o)
        end
    end
    st.bulletCb = {
        onHit = function(o)
            local p = st.player
            if Pl.TakeHit(p, o.damage, R, st.inBoss) then Emit(st, EV.HIT, o.damage, p.hull, p.x, p.y) end
        end,
        onGraze = graze,
        bastionR = data.Upgrades.abilities.bastion.radius,
    }
    st.onCollect = function(kind, ki)
        Pu.Apply(st, kind)
        Emit(st, EV.POWERUP, ki, 0, st.player.x, st.player.y)
    end
    st.onPickupLost = function(ki) Emit(st, EV.PICKUP_LOST, ki, 0) end
    -- Warnzonen (6.5): Einschlag trifft nach den Trefferregeln; Schiff ↔ Zone
    st.onZoneStrike = function(z, inside)
        local pl = st.player
        local hit = inside and Pl.TakeHit(pl, z.damage, R, st.inBoss)
        if hit then
            st.stats.zoneHits = (st.stats.zoneHits or 0) + 1
            if z.source then st.hitsFrom[z.source] = (st.hitsFrom[z.source] or 0) + 1 end
            Emit(st, EV.HIT, z.damage, pl.hull, pl.x, pl.y)
        end
        Emit(st, EV.ZONE, 2, hit and 1 or 0, z.x, z.y, z.rect and math.max(z.w, z.h) / 2 or z.r)
    end
    -- Laser (8.4, E-8-5): Treffer nach den Trefferregeln, Herkunft source (Standard "laser")
    st.onLaserHit = function(l)
        local pl = st.player
        if not Pl.TakeHit(pl, 1, R, st.inBoss) then return false end
        st.stats.laserHits = (st.stats.laserHits or 0) + 1
        st.hitsFrom[l.source] = (st.hitsFrom[l.source] or 0) + 1
        Emit(st, EV.HIT, 1, pl.hull, pl.x, pl.y)
        return true
    end
    st.onLaserFire = function(l)                       -- nur Klang (E-10-7)
        local x0, y0 = Lz.Segment(l)
        Emit(st, EV.LASER, 0, 0, x0, y0)
    end
    --- Warnzone anlegen (Boss, später Zeitachse). o: siehe Zones.Spawn. Vorwarnung mindestens f.react.
    st.spawnZone = function(o)
        if o.warn < st.f.react then o.warn = st.f.react end
        local z = Zn.Spawn(st.zones, o)
        if z then
            Emit(st, EV.ZONE, 1, 0, z.x, z.y, z.rect and math.max(z.w, z.h) / 2 or z.r)
        else
            st.stats.refusedZones = (st.stats.refusedZones or 0) + 1
        end
        return z
    end
    st.pbCb = { onKill = st.onKill }
    st.spawnReserve = function(s, offx, offy, mirror, group)
        local e = En.Spawn(st.enemies, data, comp.progs, comp.paths, s.enemy, s.path, {
            mirror = mirror, ox = offx, oy = offy, seg = Sc.RESERVE_SEG, reward = false, diff = comp.f, reserve = group })
        if e then Emit(st, EV.SPAWN, 0, 0) else st.stats.refusedEnemies = st.stats.refusedEnemies + 1 end
        return e
    end
    st.waveApi = {
        -- reward: false ab der (repeat.reward + 1)-ten Portalgruppe (E-6-6). Portalgruppen starten am Wirker:
        -- Pfadanfang wird auf dessen aktuelle Position verschoben (Spiegelung berücksichtigt).
        spawn = function(ev, offx, offy, reward)
            local rep = ev["repeat"]
            if rep then
                local c = st.casters[rep.untilFlag]
                if c then
                    local s0 = data.Paths[ev.path].start
                    offx = offx + (ev.mirror and R.fieldW - c.x or c.x) - s0[1]
                    offy = offy + c.y - s0[2]
                end
            end
            local e = En.Spawn(st.enemies, data, comp.progs, comp.paths, ev.enemy, ev.path, {
                mirror = ev.mirror, ox = offx, oy = offy, attacks = ev.attacks, variant = ev.variant, wave = ev.wave,
                seg = cw.waves[ev.wave].seg, reward = reward ~= false, diff = comp.f, powerup = ev.powerup,
                flagOnKill = ev.flagOnKill, pair = ev.pair, revive = ev.revive })
            if e then
                if ev.flagOnKill then st.casters[ev.flagOnKill] = e end
                if e.site then st.sites = st.sites + 1 end
                if ev.pair then
                    local pr = st.pairs[ev.pair]
                    if not pr then
                        pr = { n = 0, dead = 0, t = nil }
                        st.pairs[ev.pair], st.pairN = pr, st.pairN + 1
                    end
                    pr.n = pr.n + 1
                    pr[pr.n], pr["g" .. pr.n] = e, e.gen         -- Mitglieder für Wiederbelebung und Balken (9.3)
                    if ev.revive and pr.n == 1 then
                        pr.revive = ev.revive
                        st.reviveList[#st.reviveList + 1] = pr
                    end
                    if ev.bar then st.pairBar, st.pairBarName = ev.pair, ev.bar end
                end
                Emit(st, EV.SPAWN, 0, 0)
            else
                st.stats.refusedEnemies = st.stats.refusedEnemies + 1
            end
            return e
        end,
        banner = function(ev) Emit(st, EV.BANNER, ev.idx, 0) end,
        flag = function(ev) Emit(st, EV.FLAG, ev.idx, 0) end,
        -- ohne speed ziehen Hindernisse mit dem laufenden Bodentempo (8.2); breach = Mauer (E-8-2)
        obstacle = function(ev)
            local follow = ev.speed == nil
            local vy = -(ev.speed or st.scroll)
            local br = ev.breach
            if br then
                local need = type(br.count) == "table" and br.count[comp.diff] or br.count
                st.breach[ev.idx] = { need = need, down = 0, flag = br.flag, t0 = st.time }
            end
            for _, it in ipairs(ev.items or {}) do
                local def = data.Obstacles and data.Obstacles[it.kind]
                local y = R.fieldH + (def and Ob.Radius(def) or 0) + 8 + (it.dy or 0)
                local o = Ob.Spawn(st.obstacles, data, it.kind, it.x, y, it.vx or 0, vy, comp.f)
                if o then
                    o.follow = follow
                    if br then o.group = ev.idx end
                else
                    st.stats.refusedObstacles = st.stats.refusedObstacles + 1
                end
            end
        end,
        -- Bodentempo (8.2, E-8-3): lineare Rampe vom aktuellen Tempo auf speed in ramp s (Standard 1)
        scroll = function(ev)
            local ramp = ev.ramp or 1
            if ramp <= 0 then
                st.scroll, st.scrollRamp = ev.speed, nil
            else
                st.scrollRamp = { from = st.scroll, to = ev.speed, t0 = st.time, dur = ramp }
            end
        end,
        clearBullets = function() Sim.ClearBullets(st) end,
        -- Anomalie (7.2, E-7-2): Vorwarnung am Ort (≥ Reaktionsfenster), danach startet das Muster ohne Besitzer
        emit = function(ev)
            local n = st.anomN + 1
            local a = st.anomalies[n] or {}
            st.anomalies[n], st.anomN = a, n
            a.idx, a.x, a.y, a.t0, a.fired, a.endT = ev.idx, ev.x, ev.y, st.time, false, 0
            local w = ev.telegraph or 0
            a.warn = w > comp.f.react and w or comp.f.react
            a.prog, a.seg, a.flag = comp.progs[ev.pattern], ev.seg or 0, ev.flag
            Emit(st, EV.ANOMALY, 1, ev.idx, a.x, a.y, a.warn)
        end,
        -- Gefahr (8.1, E-8-1): Warnzonen ohne Boss, fester Ort oder Spielerposition beim Start der Vorwarnung;
        -- Vorwarnung max(telegraph, f.react) + Versatz d je Zone, Herkunft source am Treffer
        hazard = function(ev)
            local p = st.player
            for _, zd in ipairs(ev.zones) do
                local x, y = zd.x, zd.y
                if zd.atPlayer then x, y = p.x, p.y end
                local w = ev.telegraph or 0
                if w < st.f.react then w = st.f.react end
                st.spawnZone({ x = x, y = y, r = zd.r or ev.r or 40, warn = w + (zd.d or 0),
                               damage = ev.damage or 1, source = ev.source })
            end
        end,
        boss = function(ev) Boss.Start(st, ev) end,
        -- Drohnenstrom eines Hangartors (9.2, E-9-3) nur bei offenem Tor oberhalb von launchMinY
        hold = function(ev)
            local c = st.casters[ev["repeat"].untilFlag]
            return c ~= nil and c.site and (not c.open or c.y < (c.def.launchMinY or 0))
        end,
        portal = function(ev)
            local c = st.casters[ev["repeat"].untilFlag]
            if c and not c.portalT and not c.site then          -- Hangartore öffnen kein Portal (9.2)
                c.portalT = st.time
                Emit(st, EV.PORTAL, 1, 0, c.x, c.y, c.r)
            end
        end,
    }
    -- Hindernisse: Deckung gegen Gegnerfeuer, Ziel für Spielerfeuer, Berührung = Treffer (E-4K-3)
    st.onObstacleDown = function(o)
        st.stats.obstaclesDown = st.stats.obstaclesDown + 1
        Emit(st, EV.OBSTACLE_DOWN, 0, 0, o.x, o.y, o.r)
        local b = o.group > 0 and st.breach[o.group]
        if b then
            b.down = b.down + 1
            if b.down >= b.need and b.flag and Wv.SetFlag(st.waves, b.flag) then Emit(st, EV.FLAG, 0, 0) end
        end
    end
    st.blockEnemy = function(b)
        if b.near then st.onLeaveNear(b) end
        st.stats.blocked = st.stats.blocked + 1
        return false
    end
    st.blockPlayer = function(b, o)
        st.stats.obstacleHits = st.stats.obstacleHits + 1
        return Ob.Damage(o, b.damage, st.time)
    end
    st.touchBody = function()
        local pl = st.player
        if Pl.Invulnerable(pl) then return false end
        Pl.TakeHit(pl, 1, R, st.inBoss)
        st.stats.bodyHits = st.stats.bodyHits + 1
        Emit(st, EV.BODY, 1, pl.hull, pl.x, pl.y)
        return true
    end
    st.touchObstacle = function(o)
        local pl = st.player
        if Pl.Invulnerable(pl) then return false end
        Pl.TakeHit(pl, 1, R, st.inBoss)
        st.stats.bodyHits = st.stats.bodyHits + 1
        Emit(st, EV.BODY, 1, pl.hull, pl.x, pl.y)
        return Ob.Damage(o, floor(o.maxHp * 0.2 + 0.5), st.time)
    end
    return st
end

local function MissionCheck(st)
    local m = st.level.mission
    if not m then return false end
    local p, s = st.player, st.score
    if m.kind == "noHullHit" then return p.hullHits == 0 end
    if m.kind == "noHit" then return p.hitsTaken == 0 end
    if m.kind == "grazes" then return s.grazes >= (m.count or 0) end
    if m.kind == "maxHits" then return p.hitsTaken <= (m.count or 0) end
    if m.kind == "noEscape" then return s.escapes == 0 end
    if m.kind == "noMatrix" then return st.stats.matrixUses == 0 end
    if m.kind == "killType" then return (s.typeKills[m.enemy] or 0) >= (m.count or 1) end
    -- ereignisgebunden (4K.2)
    if m.kind == "minesCleared" then
        local id = m.enemy or "en07"
        local spawned = Wv.SpawnCounts(st.level)[id] or 0
        return spawned > 0 and (s.typeKills[id] or 0) >= spawned
    end
    if m.kind == "noMatrixDuring" then return not st.missionBroken and Wv.HasFlag(st.waves, m.to) end
    if m.kind == "bossNoHullHit" then return p.bossHullHits == 0 end
    if m.kind == "noShieldLossAfter" then return not st.missionBroken and st.flagHits ~= nil end
    if m.kind == "firstOpenKill" then return not st.missionBroken and st.sites > 0 and st.sitesKilled >= st.sites end
    if m.kind == "allPartsEachPhase" then return st.bossesDown > 0 and not st.partsMissed end
    if m.kind == "noRevive" then                       -- 9.3: alle Paare mit Wiederbelebung besiegt, keine Rückkehr
        if st.missionBroken or #st.reviveList == 0 then return false end
        for _, pr in ipairs(st.reviveList) do if pr.dead < pr.n then return false end end
        return true
    end
    if m.kind == "pairWithin" then
        if st.missionBroken or st.pairN == 0 then return false end
        for _, pr in pairs(st.pairs) do if pr.dead < pr.n then return false end end
        return true
    end
    if m.kind == "flagWithin" then
        local a, b = st.waves.flags[m.from], st.waves.flags[m.to]
        return a ~= nil and b ~= nil and b - a <= (m.seconds or 0) + 1e-9
    end
    if m.kind == "noHitFrom" then return (st.hitsFrom[m.source] or 0) == 0 end
    if m.kind == "partsBeforeSummons" then return st.bossesDown > 0 and not st.missionBroken end
    if m.kind == "maxRegens" then return st.bossesDown > 0 and st.bossRegens <= (m.count or 0) end
    if m.kind == "killWithin" then
        local _, n = Wv.FlagOnKillCount(st.level)
        return not st.missionBroken and n > 0 and st.castersKilled >= n
    end
    if m.kind == "killRatio" then
        local _, total = Wv.SpawnCounts(st.level)
        return total > 0 and s.rewardKills / total >= (m.ratio or 1)
    end
    return false
end
Sim.MissionCheck = MissionCheck

--- Alle Gegnerprojektile räumen (Druckring, Zeitachse clearBullets): kein Streifer, kein Treffer.
--- Laufende Salven (Emitter) bleiben – Muster laufen weiter. Rückgabe: Anzahl entfernt.
function Sim.ClearBullets(st)
    local b = st.bullets
    local n = b.n
    for i = n, 1, -1 do
        b.active[i].grazed = true
        b:ReleaseAt(i)
    end
    st.stats.cleared = st.stats.cleared + n
    Emit(st, EV.CLEAR, n, 0)
    return n
end

--- Abschluss: "boss" = alle Bosse des Levels besiegt (Zerstörungssequenz vorbei), sonst Zeitachse (Waves).
function Sim.Complete(st)
    local L = st.level
    if L.complete and L.complete.kind == "boss" then
        return st.boss == nil and st.bossesDown >= (L.bosses or 1)
    end
    if L.complete and L.complete.kind == "time" then return st.boss == nil and Wv.Complete(st.waves, L) end
    if L.complete and L.complete.kind == "flag" then return st.boss == nil and Wv.HasFlag(st.waves, L.complete.name) end
    -- laufende Anomalien und offene Warnzonen (Gefahr 8.1) gehören dazu
    return st.boss == nil and st.anomN == 0 and st.zones.n == 0 and Wv.Complete(st.waves, L)
end

--- Anomalien einen Schritt weiterführen (7.2). Freigegebene Einträge rücken nach (Liste bleibt dicht).
function Sim.StepAnomalies(st)
    local list, i = st.anomalies, 1
    while i <= st.anomN do
        local a = list[i]
        local keep = true
        if not a.fired then
            if st.time - a.t0 >= a.warn - 1e-9 then
                a.fired = true
                a.endT = st.time + a.prog.dur
                if not Pat.Start(st.emitters, a.prog, a.x, a.y, nil, 0, 0, a.seg, 0, st.enCtx) then
                    st.stats.refusedEmitters = st.stats.refusedEmitters + 1
                end
                Emit(st, EV.ANOMALY, 2, a.idx, a.x, a.y, a.warn)
                if a.flag and Wv.SetFlag(st.waves, a.flag) then Emit(st, EV.FLAG, a.idx, 0) end
            end
        elseif st.time >= a.endT then
            Emit(st, EV.ANOMALY, 0, a.idx, a.x, a.y, a.warn)
            keep = false
        end
        if keep then
            i = i + 1
        else
            list[i], list[st.anomN] = list[st.anomN], a
            st.anomN = st.anomN - 1
        end
    end
end

local NO_INPUT = {}

--- Einen Simulationsschritt ausführen. input: siehe Player.lua (nil = keine Eingabe).
function Sim.Step(st, input)
    if st.result then return st.result end
    input = input or NO_INPUT
    local R, dt = st.R, st.R.dt
    local p = st.player
    st.tick = st.tick + 1
    st.time = st.tick * dt

    -- 1 Spieler
    local shieldBefore = p.shield
    Pl.Tick(p, dt)
    if p.shield > shieldBefore then Emit(st, EV.SHIELD_UP, p.shield, 0) end
    Pl.Move(p, input, dt, R)
    -- 2 Matrix (Flanke)
    local m = input.matrix and true or false
    if m and not p.matrixWas and p.charges > 0 and p.naaru <= 0 and p.bastion <= 0 and not p.dead then
        p.charges = p.charges - 1
        st.stats.matrixUses = st.stats.matrixUses + 1
        local mi = st.level.mission
        if mi and mi.kind == "noMatrixDuring" and Wv.HasFlag(st.waves, mi.from) and not Wv.HasFlag(st.waves, mi.to) then
            st.missionBroken = true
        end
        local ab, n = p.ability, 0
        local AB = st.data.Upgrades.abilities
        if ab == "naaru" then
            p.naaru = AB.naaru.duration
        elseif ab == "bastion" then
            p.bastion = AB.bastion.duration
        else
            n = Pl.Lightwave(p, st.bullets, st.enemies, R, st.onKill)
            st.stats.matrixCleared = st.stats.matrixCleared + n
        end
        Emit(st, EV.MATRIX, n, st.abilityIdx[ab], p.x, p.y)
    end
    p.matrixWas = m
    -- 3 Waffen
    Pl.Fire(p, input, st.pbullets, st.data, st.stats)

    local tx, ty = p.x, p.y
    st.patCtx.tx, st.patCtx.ty = tx, ty
    st.enCtx.tx, st.enCtx.ty = tx, ty
    -- 4 Zeitachse
    Wv.Step(st.waves, Rv.Step(st.reserve, st, dt) and 0 or dt, st.waveApi)
    -- 4b Bodentempo (8.2): Rampe, zurückgelegter Boden, Bodenziele und mitziehende Hindernisse
    local sr = st.scrollRamp
    if sr then
        local f = sr.dur > 0 and (st.time - sr.t0) / sr.dur or 1
        if f >= 1 then st.scroll, st.scrollRamp = sr.to, nil else st.scroll = sr.from + (sr.to - sr.from) * f end
    end
    st.scrollDist = st.scrollDist + st.scroll * dt
    st.enCtx.scroll = st.scroll
    -- Geisterlauf (E-4K-4): Mauer nach R.ghostPhaseTime s durchbrochen (je Schritt ein Abschnitt)
    if st.ghost then
        for idx, b in pairs(st.breach) do
            if b.down < b.need and st.time - b.t0 >= (R.ghostPhaseTime or 20) then
                local oa = st.obstacles.active
                for i = 1, st.obstacles.n do
                    local o = oa[i]
                    if o.group == idx and o.hp > 0 then
                        o.hp = 0
                        st.onObstacleDown(o)
                        st.obstacles:ReleaseAt(i)
                        break
                    end
                end
            end
        end
    end
    if st.scroll ~= st.scrollBase or sr then
        local oa = st.obstacles.active
        for i = 1, st.obstacles.n do local o = oa[i]; if o.follow then o.vy = -st.scroll end end
    end
    -- 4a Mission killWithin (6.4): offenes Portal länger als seconds → verfehlt
    local mi = st.level.mission
    if mi and mi.kind == "killWithin" and not st.missionBroken then
        local lim = mi.seconds or 20
        for _, c in pairs(st.casters) do
            if c.portalT and st.time - c.portalT > lim then st.missionBroken = true end
        end
    end
    -- 4b Anomalien (7.2): nach der Vorwarnung Muster starten und Flag setzen; vorbei, wenn das Muster durch ist
    if st.anomN > 0 then Sim.StepAnomalies(st) end
    if mi and mi.kind == "noShieldLossAfter" and not st.flagHits and Wv.HasFlag(st.waves, mi.flag) then
        st.flagHits = p.hitsTaken
    end
    -- 4c Boss (Position, Versiegelung, Angriffe, Phasen)
    if st.boss then Boss.Step(st, dt) end
    -- 4d Mission partsBeforeSummons (8.4, E-8-7): tritt die n-te Welle aus, solange eine der Komponenten steht → verfehlt
    if mi and mi.kind == "partsBeforeSummons" and not st.missionBroken and st.summonWaves >= (mi.summons or 3) then
        local b = st.boss
        for _, id in ipairs(mi.parts or {}) do
            if b and Boss.PartAlive(b, id) then st.missionBroken = true end
        end
    end
    -- 5 Gegner (enCtx trägt auch die Felder für sofortige t=0-Salven in Pat.Start)
    En.Update(st.enemies, dt, st.enCtx)
    Sim.UpdateRevive(st)
    En.UpdateBeams(st.enemies, dt)
    -- 6 Emitter
    Pat.Update(st.emitters, dt, st.patCtx)
    -- 7/8 Projektile
    Proj.Update(st.bullets, dt, R.fieldW, R.fieldH, R.bulletMargin, tx, ty, st.onSplit, st.onLeaveNear)
    Pl.SteerHoming(st.pbullets, st.enemies, dt)
    Proj.Update(st.pbullets, dt, R.fieldW, R.fieldH, R.bulletMargin, nil, nil, nil, nil)
    -- 8b/8c Hindernisse (vor den Gegnern: Deckung wirkt in beide Richtungen)
    local obs = st.obstacles
    if obs.n > 0 then
        Ob.Update(obs, dt, R.fieldW, R.fieldH)
        Ob.Block(obs, st.pbullets, st.blockPlayer, st.onObstacleDown)
        Ob.Block(obs, st.bullets, st.blockEnemy, nil)
    end
    -- 9 Spielerprojektile ↔ Gegner
    local grid = st.grid
    grid:Clear()
    local ea = st.enemies.active
    for i = 1, st.enemies.n do
        local e = ea[i]
        if not e.phased then grid:Insert(e, e.x, e.y, e.r + 16) end     -- ausgeblendet (7.3): nicht treffbar          -- + Projektilradius + Weg je Schritt (600/60 = 10)
    end
    Pl.CheckPlayerBullets(st.pbullets, grid, st.pbCb, st.stats)
    Pl.Beams(p, st.enemies, st.data, st.onKill, st.stats)
    -- 10 Gegnerprojektile ↔ Spieler
    Pl.CheckBullets(p, st.bullets, R, st.bulletCb, st.stats)
    -- 10b Warnzonen (6.5)
    if st.zones.n > 0 then Zn.Step(st.zones, dt, p.x, p.y, R.hitboxR, st.onZoneStrike) end
    -- 10c Laser (8.4)
    if st.lasers.n > 0 then Lz.Step(st.lasers, dt, p.x, p.y, R.hitboxR, st.onLaserHit, st.onLaserFire) end
    -- 11 Schiff ↔ Gegnerkörper (Bodenziele nicht kollidierbar)
    local i = st.enemies.n
    while i >= 1 do
        local e = ea[i]
        if e and e.alive and not e.ground and not e.phased then
            local rr = R.bodyR + e.r
            local d2 = Col.ClosestApproachSq(p.px, p.py, p.x, p.y, e.px, e.py, e.x, e.y)
            if d2 <= rr * rr and not Pl.Invulnerable(p) then
                Pl.TakeHit(p, 1, R, st.inBoss)
                st.stats.bodyHits = st.stats.bodyHits + 1
                Emit(st, EV.BODY, 1, p.hull, p.x, p.y)
                if not e.bossPart and En.Damage(e, floor(e.maxHp * 0.2 + 0.5)) then st.onKill(e) end
            end
        end
        i = i - 1
    end
    if obs.n > 0 then Ob.Touch(obs, p, R, st.touchObstacle, st.onObstacleDown) end
    if st.boss then Boss.Touch(st) end
    -- 11b Pickups
    Pu.Update(st.pu, p, dt, st.onCollect, st.onPickupLost)
    -- Statistik
    if st.bullets.n > st.stats.peakBullets then st.stats.peakBullets = st.bullets.n end
    if st.enemies.n > st.stats.peakEnemies then st.stats.peakEnemies = st.enemies.n end
    -- 11c Mission noShieldLossAfter (7.2): jeder angerechnete Treffer nach dem Flag kostet Schild (oder Hülle)
    if st.flagHits and p.hitsTaken > st.flagHits then st.missionBroken = true end
    -- 11d Mission pairWithin (7.3): Fenster nach dem ersten Abschuss eines Paares abgelaufen
    if st.pairN > 0 and not st.missionBroken then
        local m = st.level.mission
        if m and m.kind == "pairWithin" then
            for _, pr in pairs(st.pairs) do
                if pr.t and pr.dead < pr.n and st.time - pr.t > (m.seconds or 3) then st.missionBroken = true end
            end
        end
    end
    -- 12 Ende
    if p.dead then
        st.result = "loss"
        Emit(st, EV.LOSS, 0, 0)
    elseif Sim.Complete(st) then
        st.result = "win"
        st.missionOk = MissionCheck(st)
        Sc.FinishBonuses(st.score, st.level.index or 1, p.hullHits == 0, st.missionOk, st.bossHitsList)
        Emit(st, EV.WIN, st.score.score, 0)
    end
    return st.result
end

--- Mehrere Schritte (Werkzeuge). inputFn(st) → input oder nil. Rückgabe: Ergebnis oder nil.
--- Paarpartner eines Gegners (9.3), solange er lebt (auch liegend); sonst nil.
function Sim.Mate(st, e)
    local pr = e.pair and st.pairs[e.pair]
    if not pr then return nil end
    for i = 1, pr.n do
        local m = pr[i]
        if m ~= e and m.alive and m.gen == pr["g" .. i] then return m end
    end
    return nil
end

--- Wiederbelebung (9.3, E-9-4): liegt ein Paargegner länger als within[Schwierigkeit] s, startet die Rückkehr – Marke
--- am Platz für warn s (rl = 1 wie relocate, weiter phased und unsichtbar), dann zurück mit 50 % LP ohne Belohnung und
--- mit neuer Eintrittsverzögerung. Die Rückkehr zählt ab dem Start (Mission noRevive).
function Sim.UpdateRevive(st)
    local list = st.reviveList
    for i = 1, #list do
        local pr = list[i]
        local rv = pr.revive
        for j = 1, pr.n do
            local m = pr[j]
            if m.alive and m.finish and m.gen == pr["g" .. j] then
                st.removeEnemy(m, true)
            elseif m.alive and m.downed and m.gen == pr["g" .. j] then
                local within = type(rv.within) == "table" and rv.within[st.comp.diff] or rv.within
                local warn = rv.warn or 1
                local t = st.time - m.downT - within
                if t >= 0 and m.rl == 0 then
                    m.rl, m.rlT, m.rlWarn, m.rlX, m.rlY = 1, 0, warn, m.x, m.y
                    st.revives = st.revives + 1
                    local mi = st.level.mission
                    if mi and mi.kind == "noRevive" then st.missionBroken = true end
                    Emit(st, EV.REVIVE, 2, 0, m.x, m.y, m.r)
                elseif m.rl == 1 then
                    m.rlT = t
                    if t >= warn then
                        m.downed, m.phased, m.fade, m.rl = false, false, 1, 0
                        m.hp = math.ceil(m.maxHp * 0.5)
                        m.reward, m.relocated = false, true
                        Emit(st, EV.REVIVE, 0, 0, m.x, m.y, m.r)
                    end
                end
            end
        end
    end
end

--- Paar im Boss-Balken (9.3): Anteil LP der beiden Mitglieder (liegend/besiegt = 0) und Namensschlüssel; nil ohne Paar
--- oder wenn beide besiegt sind.
function Sim.PairBar(st)
    local pr = st.pairBar and st.pairs[st.pairBar]
    if not pr or pr.dead >= pr.n then return nil end
    local function Ratio(j)
        local m = pr[j]
        if not m or not m.alive or m.gen ~= pr["g" .. j] or m.downed then return 0 end
        return m.hp / m.maxHp
    end
    return Ratio(1), Ratio(2), st.pairBarName
end

function Sim.Run(st, maxTicks, inputFn)
    for _ = 1, maxTicks do
        local r = Sim.Step(st, inputFn and inputFn(st) or nil)
        if r then return r end
    end
    return st.result
end

local MOD = 2147483647
local function Mix(h, v)
    v = floor(v * 1000 + 0.5) % MOD
    return (h * 31 + v) % MOD
end

--- Prüfsumme über den gesamten simulationsrelevanten Zustand (Determinismus).
function Sim.Checksum(st)
    local h = 17
    local p = st.player
    h = Mix(h, st.tick); h = Mix(h, p.x); h = Mix(h, p.y); h = Mix(h, p.hull); h = Mix(h, p.shield)
    h = Mix(h, p.charge); h = Mix(h, p.charges)
    local tp = p.temp
    h = Mix(h, tp.rapid); h = Mix(h, tp.multi); h = Mix(h, tp.damage); h = Mix(h, tp.invuln)
    h = Mix(h, p.naaru); h = Mix(h, p.bastion); h = Mix(h, p.lightHeat); h = Mix(h, p.lightCool)
    local pu = st.pu
    h = Mix(h, pu.sinceDrop); h = Mix(h, pu.repairs); h = Mix(h, pu.rng:Get()); h = Mix(h, pu.pool.n)
    for i = 1, pu.pool.n do
        local o = pu.pool.active[i]
        h = Mix(h, o.ki); h = Mix(h, o.x); h = Mix(h, o.y)
    end
    local s = st.score
    h = Mix(h, s.score); h = Mix(h, s.kills); h = Mix(h, s.grazes); h = Mix(h, s.drops)
    h = Mix(h, st.rng:Get())
    local b = st.bullets
    h = Mix(h, b.n)
    for i = 1, b.n do
        local o = b.active[i]
        h = Mix(h, o.x); h = Mix(h, o.y)
    end
    local e = st.enemies
    h = Mix(h, e.n)
    for i = 1, e.n do
        local o = e.active[i]
        h = Mix(h, o.x); h = Mix(h, o.y); h = Mix(h, o.hp); h = Mix(h, o.rl or 0)
    end
    local bs = st.boss
    if bs then h = Mix(h, bs.x); h = Mix(h, bs.y); h = Mix(h, bs.phase); h = Mix(h, bs.pt) end
    h = Mix(h, st.bossesDown)
    local rv = st.reserve
    h = Mix(h, rv.launched); h = Mix(h, rv.beaten); h = Mix(h, rv.qn); h = Mix(h, rv.heldTotal)
    h = Mix(h, st.scroll); h = Mix(h, st.scrollDist)
    local zs = st.zones
    h = Mix(h, zs.n)
    for i = 1, zs.n do
        local o = zs.active[i]
        h = Mix(h, o.x); h = Mix(h, o.y); h = Mix(h, o.t)
    end
    local lz = st.lasers
    h = Mix(h, lz.n)
    for i = 1, lz.n do
        local o = lz.active[i]
        h = Mix(h, o.a); h = Mix(h, o.t); h = Mix(h, o.hit and 1 or 0)
    end
    h = Mix(h, st.anomN)
    for i = 1, st.anomN do
        local a = st.anomalies[i]
        h = Mix(h, a.x); h = Mix(h, a.y); h = Mix(h, a.fired and 1 or 0)
    end
    local ob = st.obstacles
    h = Mix(h, ob.n)
    for i = 1, ob.n do
        local o = ob.active[i]
        h = Mix(h, o.x); h = Mix(h, o.y); h = Mix(h, o.hp)
    end
    return h
end

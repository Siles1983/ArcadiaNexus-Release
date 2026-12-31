local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Effekte und Effektstufe (Phase 3.5)
    Games/ArgusFinalAssault/Render/Fx.lua

    Explosionen klein/groß (AFA-FX-01/02, Flipbook), Treffer-Funken (FX-03), Partikel (FX-06), Lichtwelle (FX-04),
    Glow (FX-07), Druckring (FX-09), Bildschirmwackeln. Auslöser sind die Ereignisse der Simulation mit Ort
    (Sim.EV, x/y/s seit 3.5) und Zustände, die der Renderer ohnehin liest (hitFlash, shieldHit, Vorwarnung, Abschirmung).

    Effektstufe (Umsetzungsvertrag §8.5, GDD §14): wirkt nur auf Partikelzahl, Glow-Unterlagen, Explosionsgröße und
    Wackeln (Deko: Backdrop). Funken, Vorwarnungen, Druckring und Lichtwelle sind auf jeder Stufe gleich. Eigener
    FX-Zufallsstrom (Park-Miller) – die Simulation und ihr Zufall bleiben unberührt (Suite afa_fx_invariance).
    Rein lesend; Zeitbasis = Simulationszeit (Pause friert ein). Effekte liegen in einer festen Liste (wiederverwendete
    Einträge, höchstens fx.cap), kein Müll je Frame.

    Ebene fx (Unterebenen): −1 Glow unter Explosionen · 0 Explosionen, Partikel, Funken, Ringe · 1 Lichtwelle
    Wrack (6.3): Abschuss eines Bodenziels (KILL-Marke 4) hinterlässt Plattform (abgedunkelt) und zerstörten Turm, die mit
    dem Boden scrollen (Pool groundWreck in der Hintergrundebene, unter den Bodenzielen), bis sie das Feld verlassen.
    Ihre Lage folgt dem zurückgelegten Boden (st.scrollDist), auch bei Scroll-Stopp und Weiterfahrt (Audit 1.3.0, N-028).
]]

local A = ArcadiaNexus
local Fx = {}
A.AFA_Fx = Fx

local floor, max, min, sin, cos, sqrt, atan2 = math.floor, math.max, math.min, math.sin, math.cos, math.sqrt,
    math.atan2
local TWO_PI = 2 * math.pi
local STEP = 1 / 60

-- Arten der Listeneinträge
local EXP_S, EXP_L, PART, WAVE, SHOCK, WRECK = 1, 2, 3, 4, 5, 6

local function CFG() return A.AFA_Renderer.CFG end
local function Media() return A.AFA_Media end
local function Lerp(p, c, t) return p + (c - p) * t end

Fx.list, Fx.n = {}, 0

--- Zustand für einen Lauf zurücksetzen (neuer Seed aus der Simulation, nur gelesen).
function Fx:Reset(st)
    self.n = 0
    self.st = st
    self.seed = st and (floor(st.seed or 1) % 2147483646 + 1) or 1
    self.shakeT, self.shakeAmp, self.shakeX, self.shakeY = -1, 0, 0, 0
    self.dyingT = nil
    self.autoLevel, self.autoT, self.autoN, self.autoSum = nil, 0, 0, 0
end

local LOWER = { high = "medium", medium = "low" }
--- Automatische Absenkung (Einstellung autoEffects, B3-17; Performancekonzept §7): mittlere Bildrate über
--- CFG.fx.auto.window s unter auto.fps → eine Stufe tiefer, nur für diesen Lauf (Einstellung bleibt). Frame-Dauer aus
--- GetTime, keine Messaufrufe; Lücken (Pause, Ladebildschirm) über auto.gap zählen nicht. Rückgabe: neue Stufe oder nil.
function Fx:AutoTick(dt)
    if not A.AFA_Settings:Get("autoEffects") or Fx.devLevel then return nil end
    local C = CFG().fx.auto
    if dt <= 0 or dt > C.gap then return nil end
    self.autoT, self.autoN, self.autoSum = self.autoT + dt, self.autoN + 1, self.autoSum + dt
    if self.autoT < C.window then return nil end
    local fps = self.autoN / self.autoSum
    self.autoT, self.autoN, self.autoSum = 0, 0, 0
    if fps >= C.fps then return nil end
    local _, cur = Fx.Level()
    local nxt = LOWER[cur]
    if not nxt then return nil end
    self.autoLevel = nxt
    return nxt
end

--- FX-Zufall 0…1 (Park-Miller, eigener Strom).
function Fx:Rand()
    self.seed = (self.seed * 16807) % 2147483647
    return self.seed / 2147483647
end

--- Werte der eingestellten Effektstufe.
function Fx.Level()
    local C = CFG().fx
    local id = Fx.devLevel or Fx.autoLevel or A.AFA_Settings:Get("effects")   -- devLevel: Messlauf; autoLevel: B3-17
    return C.levels[id] or C.levels.high, id
end

local function Now(self)
    local st = self.st
    return st and st.time or 0
end

--- Eintrag anlegen (nil, wenn die Liste voll ist).
function Fx:_Add(kind, x, y, size, life)
    local C = CFG().fx
    if self.n >= C.cap then return nil end
    self.n = self.n + 1
    local e = self.list[self.n]
    if not e then e = {}; self.list[self.n] = e end
    e.kind, e.x, e.y, e.size, e.life, e.t0 = kind, x, y, size, life, Now(self)
    e.vx, e.vy, e.rot, e.spin, e.cell, e.blend = 0, 0, 0, 0, nil, "ADD"
    e.r, e.g, e.b = 1, 1, 1
    return e
end

local function Clamp(v, lo, hi) return v < lo and lo or (v > hi and hi or v) end

--- Partikel um (x, y): Anzahl n × Partikelfaktor der Stufe (gerundet).
function Fx:Particles(cellName, n, x, y, spread)
    local C = CFG().fx.particles
    local L = Fx.Level()
    local count = floor(n * L.particles + 0.5)
    for _ = 1, count do
        local life = C.life[1] + (C.life[2] - C.life[1]) * self:Rand()
        local e = self:_Add(PART, x, y, C.size[1] + (C.size[2] - C.size[1]) * self:Rand(), life)
        if not e then return end
        local ang, sp = self:Rand() * TWO_PI, C.speed[1] + (C.speed[2] - C.speed[1]) * self:Rand()
        e.x, e.y = x + cos(ang) * spread * self:Rand(), y + sin(ang) * spread * self:Rand()
        e.vx, e.vy = cos(ang) * sp, sin(ang) * sp
        e.rot, e.spin = self:Rand() * TWO_PI, (self:Rand() - 0.5) * 6
        e.cell = cellName
        e.blend = C.additive[cellName] and "ADD" or "BLEND"
    end
end

--- Explosion: klein (Radius s → Größe), groß (feste Größe). Glow-Unterlage nur mit Glow-Stufe.
function Fx:Explosion(big, x, y, s)
    local C, L = CFG().fx, Fx.Level()
    local e
    if big then
        e = self:_Add(EXP_L, x, y, s * L.explosion, C.explosionL.frames / C.explosionL.fps)
    else
        local ex = C.explosionS
        e = self:_Add(EXP_S, x, y, Clamp(s * ex.perRadius, ex.min, ex.max) * L.explosion, ex.frames / ex.fps)
    end
    if e then e.rot = self:Rand() * TWO_PI end
    return e
end

function Fx:Shock(x, y, size)
    local C = CFG().fx.shock
    local e = self:_Add(SHOCK, x, y, size, C.time)
    if e then e.r, e.g, e.b = C.color[1], C.color[2], C.color[3] end
end

function Fx:Shake(amp)
    local L = Fx.Level()
    if not A.AFA_Settings:Get("shake") or L.shake <= 0 then return end
    amp = amp * L.shake
    local t = Now(self)
    local C = CFG().fx.shake
    local left = self.shakeT >= 0 and max(0, 1 - (t - self.shakeT) / C.time) * self.shakeAmp or 0
    if amp >= left then self.shakeT, self.shakeAmp = t, amp end
end

--- Ereignis der Simulation (Engine → Renderer). x, y, s = Ort und Radius (WE).
function Fx:OnEvent(st, code, a, b, x, y, s)
    if st ~= self.st then self:Reset(st) end
    local EV, C = A.AFA_Sim.EV, CFG().fx
    if code == EV.KILL then
        b = b or 0
        local part = floor(b / 2) % 2 == 1                   -- Marken: 1 belohnt, 2 Bosskomponente, 4 Bodenziel
        if floor(b / 8) % 2 == 1 then self:Wreck(st, x, y, true)            -- 8 Hangartor (9.2)
        elseif floor(b / 4) % 2 == 1 then self:Wreck(st, x, y) end
        if part then
            self:Explosion(true, x, y, C.explosionL.part)
            self:Particles("ember", C.particles.part, x, y, s)
            self:Particles("debris", C.particles.part / 2, x, y, s)
            self:Shake(C.shake.part)
        else
            self:Explosion(false, x, y, s)
            self:Particles("ember", C.particles.kill, x, y, s * 0.5)
            if s >= C.particles.debrisFrom then self:Particles("debris", C.particles.kill / 2, x, y, s * 0.5) end
        end
    elseif code == EV.EXPIRE and a == 1 then                  -- Mine detoniert
        self:Explosion(false, x, y, s)
        self:Shock(x, y, C.shock.mine)
    elseif code == EV.OBSTACLE_DOWN then
        self:Explosion(false, x, y, s)
        self:Particles("debris", C.particles.obstacle, x, y, s * 0.6)
        self:Particles("smoke", C.particles.obstacle / 2, x, y, s * 0.6)
    elseif code == EV.HIT or code == EV.BODY then
        self:Shake(C.shake.hit)
    elseif code == EV.MATRIX then
        local ab = st.data.Upgrades.abilityOrder[b]
        if ab == "lightwave" then self:Wave(x, y) end
    elseif code == EV.POWERUP then
        if st.pu.PU.order[a] == "pulse" then self:Wave(x, y) end
    elseif code == EV.BOSS_PHASE or code == EV.BOSS_REBUILD then
        self:Shock(x, y, C.shock.boss)
        self:Shake(C.shake.phase)
    elseif code == EV.BOSS_DOWN then
        local bs = st.boss
        if bs and bs.kind == "boss" then
            self:Shock(x, y, C.shock.boss)
            self:Explosion(true, x, y, C.explosionL.boss)
            self:Shake(C.shake.boss)
        end
    elseif code == EV.ZONE and a == 2 then                    -- Warnzone schlägt ein (6.5)
        self:Shock(x, y, s * 2.4)
        self:Particles("debris", C.particles.obstacle / 2, x, y, s * 0.6)
        self:Shake(C.shake.zone)
    elseif code == EV.TELEPORT and a == 0 then                -- Boss angekommen (7.4)
        self:Shock(x, y, C.shock.teleport)
        self:Particles("light_shard", C.particles.part / 2, x, y, 40)
    elseif code == EV.REVIVE and a == 0 then                  -- Kommandant kehrt zurück (9.3)
        self:Shock(x, y, C.shock.teleport)
        self:Particles("light_shard", C.particles.part / 2, x, y, s)
    elseif code == EV.BOSS_EYE and a == 1 then                -- Auge öffnet (7.4)
        self:Shock(x, y, C.shock.eye)
    elseif code == EV.CLEAR then
        local p = st.player
        self:Shock(p.x, p.y, C.shock.clear)
    end
end

--- Wrack eines Bodenziels (6.3): lebt, bis es mit dem Boden unten aus dem Feld gescrollt ist. site (9.2): Hangartor
--- (Zelle destroyed von AFA-BO-5E statt Plattform mit Turm). ground0 = Boden beim Abschuss, half = halbe Höhe.
function Fx:Wreck(st, x, y, site)
    local plat = site and Media().Get(CFG().site.asset) or Media().ById(st.data.Enemies.en09.asset)
    local half = plat and (site and plat.cells.destroyed.h or plat.h) / 2 or 32
    local e = self:_Add(WRECK, x, y, 0, math.huge)
    if e then
        e.ground0, e.half, e.blend = st.scrollDist, half, "BLEND"
        e.rot = site and 0 or self:Rand() * TWO_PI
        e.cell = site and "site" or nil
    end
end

function Fx:Wave(x, y)
    local C = CFG().fx.lightwave
    self:_Add(WAVE, x, y, C.size, C.time)
    self:Particles("light_shard", CFG().fx.particles.wave, x, y, 20)
end

--- Bildschirmwackeln: Versatz in WE für die Feldebenen (0, 0 ohne Wackeln).
function Fx:ShakeOffset(t)
    if self.shakeT < 0 then return 0, 0 end
    local C = CFG().fx.shake
    local f = 1 - (t - self.shakeT) / C.time
    if f <= 0 then self.shakeT = -1; return 0, 0 end
    local a = self.shakeAmp * f
    return (self:Rand() * 2 - 1) * a, (self:Rand() * 2 - 1) * a
end

--- Zerstörungssequenz des Bosses: Folgeexplosionen auf dem Rumpf.
function Fx:_Dying(st, t)
    local b = st.boss
    if not (b and b.kind == "boss" and b.state == "dying") then self.dyingT = nil; return end
    local C, L = CFG().fx.dying, Fx.Level()
    if not self.dyingT then self.dyingT = t end
    local every = C.every / max(0.25, L.particles)
    while t - self.dyingT >= every do
        self.dyingT = self.dyingT + every
        local body = b.def.body
        local c = body[floor(self:Rand() * #body) + 1]
        local ang, d = self:Rand() * TWO_PI, self:Rand() * c.r
        self:Explosion(false, b.x + c.x + cos(ang) * d, b.y + c.y + sin(ang) * d, C.radius)
    end
end

local function Put(pool, a, cell, x, y, size, k, r, g, b, alpha, rot, blend)
    pool:Put(a.path, x * k, y * k, size * k, size * k, r, g, b, alpha, cell, rot, blend)
end

--- Alles zeichnen. pools: fx (0), fxUnder (−1), fxOver (1). Glow-Stufe aus der Effektstufe.
function Fx:Draw(pools, st, alpha, k)
    if st ~= self.st then self:Reset(st) end
    local C, M = CFG(), Media()
    local F = C.fx
    local L = Fx.Level()
    local pf, pu, po, pw = pools.fx, pools.fxUnder, pools.fxOver, pools.groundWreck
    pf:Begin(); pu:Begin(); po:Begin(); pw:Begin()
    local t = st.time - (1 - alpha) * STEP
    self:_Dying(st, st.time)

    local glow = Fx.devGlow or M.Get(F.glow.asset)                   -- devGlow: PR-07 (E:DevRenderProbe)
    local sw = M.Get(F.shock.asset)
    local sp = M.Get(F.sparks.asset)
    -- Zustandsgebunden: Schildstrahl, Abschirmring, Funken bei Treffern und auf Versiegeltem
    local ea = st.enemies.active
    local bc, rc = C.beam_color, F.shieldRing.color
    local spCells, fl = sp.cells, C.enemy_flash
    for i = 1, st.enemies.n do
        local e = ea[i]
        local ex, ey = Lerp(e.px, e.x, alpha), Lerp(e.py, e.y, alpha)
        local tg = e.beamTarget
        if tg then
            local tx, ty = Lerp(tg.px, tg.x, alpha), Lerp(tg.py, tg.y, alpha)
            local dx, dy = (tx - ex) * k, (ty - ey) * k
            local len = sqrt(dx * dx + dy * dy)
            if len > 1 then
                pf:Put(C.media.white, ex * k + dx / 2, ey * k + dy / 2, len, C.beam_width, bc[1], bc[2], bc[3], bc[4],
                    nil, atan2(dy, dx), "ADD")
            end
        end
        if e.shieldedBy then
            Put(pf, sw, nil, ex, ey, e.r * F.shieldRing.scale, k, rc[1], rc[2], rc[3], rc[4], nil, "ADD")
        end
        local hit = e.shieldHit > 0 and e.shieldHit or (e.hitFlash > 0 and e.hitFlash or 0)
        if hit > 0 then
            local f = min(4, floor((1 - hit / fl.time) * 4) + 1)
            local sc = e.shieldHit > 0 and F.sparks.sealed or F.sparks.color
            Put(pf, sp, spCells["f" .. max(1, f)], ex, ey - e.r * F.sparks.below, F.sparks.size, k,
                sc[1], sc[2], sc[3], 1, nil, "ADD")
        end
    end
    -- Beschädigte Mauerabschnitte (8.2, E-8-2): Funken wandern im Takt wallSparkEvery über die Länge
    local OC, oa = C.obstacles, st.obstacles.active
    for i = 1, st.obstacles.n do
        local o = oa[i]
        if o.def.wall and o.hp < o.maxHp * 0.5 then
            local n = floor(t / OC.wallSparkEvery)
            local h = ((o.seq * 7919 + n * 104729) % 1000) / 1000
            local ox = (h - 0.5) * 2 * (o.r - 18)
            Put(pf, sp, spCells["f" .. (n % 4 + 1)], Lerp(o.px, o.x, alpha) + ox, Lerp(o.py, o.y, alpha) - 6,
                F.sparks.size, k, F.sparks.color[1], F.sparks.color[2], F.sparks.color[3], 1, nil, "ADD")
        end
    end
    -- Vorwarnung eines Bossangriffs: Glow wächst, Ring zieht sich auf die Komponente zusammen
    local b = st.boss
    if b and b.state == "fight" then
        local ph = b.def.phases[b.phase]
        local wc = F.warn.color
        for i, at in ipairs(ph and ph.attacks or {}) do
            local s = b.atk and b.atk[i]
            local c = b.parts[at.from]
            local e = c and c.e
            if s and s.warned and s.next and e and e.alive and e.gen == c.gen then
                local prog = 1 - max(0, min(1, (s.next - b.pt) / max(s.warn, 1e-6)))
                local ex, ey = Lerp(e.px, e.x, alpha), Lerp(e.py, e.y, alpha)
                local ring = e.r * 2 * (F.warn.ringFrom - (F.warn.ringFrom - F.warn.ringTo) * prog)
                Put(pf, sw, nil, ex, ey, ring, k, wc[1], wc[2], wc[3], 0.5 + 0.5 * prog, nil, "ADD")
                Put(pu, glow, nil, ex, ey, e.r * 2 * F.warn.glow * (0.6 + 0.4 * prog), k, wc[1], wc[2], wc[3],
                    0.3 + 0.5 * prog, nil, "ADD")
            end
        end
    end

    -- Listeneinträge: abgelaufene entfernen (mit dem letzten tauschen), übrige zeichnen
    local list = self.list
    local es, el, pa, lw = M.Get(F.explosionS.asset), M.Get(F.explosionL.asset), M.Get(F.particles.asset),
        M.Get(F.lightwave.asset)
    local gc = F.glow.color
    local ground = st.scrollDist - (1 - alpha) * STEP * st.scroll    -- gezeichneter Boden, wie Backdrop
    local i = 1
    while i <= self.n do
        local e = list[i]
        local age = t - e.t0
        local wy = e.kind == WRECK and e.y - max(0, ground - e.ground0) or nil
        if age >= e.life or (wy and wy + e.half <= 0) then
            list[i], list[self.n] = list[self.n], e
            self.n = self.n - 1
        else
            if age < 0 then age = 0 end
            local p = age / e.life
            local kind = e.kind
            if kind == EXP_S or kind == EXP_L then
                local a, ex = kind == EXP_S and es or el, kind == EXP_S and F.explosionS or F.explosionL
                local f = min(ex.frames, floor(age * ex.fps) + 1)
                Put(pf, a, a.cells["f" .. f], e.x, e.y, e.size, k, 1, 1, 1, 1, e.rot, "BLEND")  -- gemalt, mit dunkler Kontur
                if L.glow and age < F.glow.time then
                    Put(pu, glow, nil, e.x, e.y, e.size * F.glow.scale, k, gc[1], gc[2], gc[3],
                        F.glow.alpha * (1 - age / F.glow.time), nil, "ADD")
                end
            elseif kind == PART then
                local x, y = e.x + e.vx * age, e.y + e.vy * age
                local size = e.cell == "smoke" and e.size * (1 + p) or e.size
                Put(pf, pa, pa.cells[e.cell], x, y, size, k, 1, 1, 1, 1 - p, e.rot + e.spin * age, e.blend)
            elseif kind == WAVE then
                Put(po, lw, nil, e.x, e.y, e.size * p, k, 1, 1, 1, 1 - p * p, nil, "ADD")
            elseif kind == SHOCK then
                Put(pf, sw, nil, e.x, e.y, e.size * p, k, e.r, e.g, e.b, 1 - p, nil, "ADD")
            elseif kind == WRECK and e.cell == "site" then
                local SI = CFG().site
                local hg = M.Get(SI.asset)
                local c, sh = hg.cells.destroyed, SI.wreckShade
                pw:Put(hg.path, (e.x + c.ox) * k, (wy + c.oy) * k, c.w * k, c.h * k, sh, sh, sh, 1, c)
            elseif kind == WRECK then
                local G = C.ground
                local plat, tur = M.ById(st.data.Enemies.en09.asset), M.Get(G.turret)
                local sh = G.wreckShade
                pw:Put(plat.path, (e.x + plat.ox) * k, (wy + plat.oy) * k, plat.w * k, plat.h * k, sh, sh, sh, 1)
                local tc = tur.cells.destroyed
                local cx, cy = e.x - G.turretCenter * sin(e.rot), wy + G.turretCenter * cos(e.rot)
                pw:Put(tur.path, cx * k, cy * k, tc.w * k, tc.h * k, sh, sh, sh, 1, tc, e.rot)
            end
            i = i + 1
        end
    end
    pf:End(); pu:End(); po:End(); pw:End()
end

local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Schiff, Gegner, Projektile, Strahlen, Pickups (Phase 3.3)
    Games/ArgusFinalAssault/Render/Actors.lua

    Zeichnet mit den Kapitel-I-Assets aus der Medientabelle (Render/Media.lua). Größe aus dem Asset (E-P3-2:
    1 WE = 2 Texturpixel, Media liefert WE), nicht aus dem Kollisionsradius; die Hitbox bleibt in den Daten.
    Ankerpunkte (Sockel, Düsen, Bug) stehen im Assetvertrag (Katalog AFA-PL-01…05) und als WE in Config.lua.
    Rein lesend: nichts hier wirkt auf die Simulation. Zeitbasis = Simulationszeit (Pause friert ein); nur
    Rückmeldungen ohne Simulationsbezug (Schildtreffer, Zusammenbruch) merkt sich dieses Modul selbst.

    Ebenen (Unterebenen im selben Ebenen-Frame, damit die Reihenfolge fest ist):
      back        −5…−2 Bodenziele (6.3) · 5 Portalwirbel FX-08 am Wirker (6.4, additiv, dreht und pulsiert)
      enemies     0 Gegner · 1 Trefferblitz (additive Kopie) · 2 Pickups
      playerShots −1 Strahlen (Lichtkanone, Naaru) · 0 Spielerprojektile
      player      −1 Triebwerk · 0 Rumpf · 1 Module, Beschädigung · 2 Matrixkern, Trefferblitz, Schild
      enemyShots  0 Gegnerprojektile (immer oben) · hitbox Hitbox-Marker
]]

local A = ArcadiaNexus
local Ac = {}
A.AFA_Actors = Ac

local floor, sin, max, min = math.floor, math.sin, math.max, math.min
local TWO_PI = 2 * math.pi
local STEP = 1 / 60
local MIRROR = { 1, 0, 0, 1 }                     -- waagrecht gespiegelt (Seitengeschütz rechts)

local function CFG() return A.AFA_Renderer.CFG end
local function Media() return A.AFA_Media end
local function Lerp(p, c, t) return p + (c - p) * t end

--- Rückmeldungen ohne Simulationsbezug für einen Lauf zurücksetzen (neuer Zustand st).
function Ac:Reset()
    self.st, self.prevShield, self.shieldHitT, self.collapseT = nil, nil, nil, nil
end

--- Asset (oder Zelle) mit Pivot an (x, y) in WE ablegen; scale vergrößert um den Pivot.
local function PutAt(pool, a, g, x, y, k, scale, r, gg, b, alpha, uv, rot, blend)
    local w, h = g.w * scale, g.h * scale
    return pool:Put(a.path, (x + g.ox * scale) * k, (y + g.oy * scale) * k, w * k, h * k, r, gg, b, alpha,
        uv, rot, blend)
end

-- ── Schiff ──────────────────────────────────────────────────────
--- Beschädigungsstufe. Die Hülle hat nur 2–8 Punkte: leicht ab der aufgerundeten Hälfte, schwer ab einem Viertel,
--- spätestens beim letzten Punkt (sonst bliebe „schwer“ bei 3 Punkten unsichtbar). nil = unbeschädigt.
function Ac.DamageCell(hull, hullMax, at)
    if hull <= 0 then return nil end
    if hull <= max(1, floor(hullMax * at.heavy)) then return "heavy" end
    if hull <= math.ceil(hullMax * at.light) then return "light" end
    return nil
end

--- Schiffsteile. flash = 0…1 Trefferblitz (Renderer), showHitbox = Präzisionsflug oder Einstellung.
function Ac:DrawShip(pools, st, alpha, k, flash, showHitbox)
    local C, M = CFG(), Media()
    local S = C.ship
    local under, hull, over, glow, hb = pools.playerUnder, pools.player, pools.playerOver, pools.playerGlow,
        pools.hitbox
    under:Begin(); hull:Begin(); over:Begin(); glow:Begin(); hb:Begin()
    local p = st.player
    if st ~= self.st then self:Reset(); self.st = st end
    local t = st.time - (1 - alpha) * STEP
    -- Schild: Treffer (Kapazität sinkt) und Zusammenbruch (auf 0) merken – reine Anzeige
    local prev = self.prevShield
    if prev and p.shield < prev then
        self.shieldHitT = t
        if p.shield <= 0 then self.collapseT = t end
    end
    self.prevShield = p.shield
    if not p.dead then
        local x, y = Lerp(p.px, p.x, alpha), Lerp(p.py, p.y, alpha)
        local a = p.iframes > 0 and floor(st.time * C.blink_hz) % 2 == 0 and S.blinkAlpha or 1
        -- Triebwerk (AFA-PL-02): zwei Flammen an den Düsen, Flipbook
        local eg = S.engine
        local ea = M.Get(eg.asset)
        local cell = ea.cells["f" .. (floor(t * eg.fps) % 4 + 1)]
        for _, n in ipairs(eg.nozzles) do
            under:Put(ea.path, (x + n[1]) * k, (y + n[2] + eg.oy) * k, cell.w * k, cell.h * k, 1, 1, 1,
                eg.alpha * a, cell, nil, "ADD")
        end
        -- Rumpf (AFA-PL-01)
        local sa = M.Get(S.asset)
        PutAt(hull, sa, sa, x, y, k, 1, 1, 1, 1, a)
        -- Module nach Ausrüstung (AFA-PL-03…05): Seitengeschütz L/R (rechts gespiegelt), Streu/Licht am Bug
        local eq, md = p.equip, S.modules
        if eq.side then
            local m = M.Get(md.side.asset)
            local s = md.side.at
            PutAt(over, m, m, x - s[1], y + s[2], k, 1, 1, 1, 1, a)
            PutAt(over, m, m, x + s[1], y + s[2], k, 1, 1, 1, 1, a, MIRROR)
        end
        for _, id in ipairs({ "spread", "light" }) do
            if eq[id] then
                local m = M.Get(md[id].asset)
                local s = md[id].at
                PutAt(over, m, m, x + s[1], y + s[2], k, 1, 1, 1, 1, a)
            end
        end
        -- Beschädigung (AFA-PL-12) deckungsgleich mit dem Rumpf
        local dmg = Ac.DamageCell(p.hull, p.hullMax, S.damageAt)
        if dmg then
            local da = M.Get(S.damage)
            local c = da.cells[dmg]
            over:Put(da.path, (x + sa.ox) * k, (y + sa.oy) * k, c.w * k, c.h * k, 1, 1, 1, a, c)
        end
        -- Matrixkern (AFA-PL-07): lädt = Alpha 0,3–0,7 und Größe mit der Ladung, voll = Pulsieren
        local co = S.core
        local ca = M.Get(co.asset)
        if p.charges > 0 then
            local pulse = 0.5 + 0.5 * sin(t * co.pulseHz * TWO_PI)
            PutAt(glow, ca, ca, x, y, k, co.scale[2], 1, 1, 1, co.full[1] + (co.full[2] - co.full[1]) * pulse,
                nil, nil, "ADD")
        elseif p.charge > 0 then
            local c = min(1, p.charge)
            PutAt(glow, ca, ca, x, y, k, co.scale[1] + (co.scale[2] - co.scale[1]) * c, 1, 1, 1,
                co.charging[1] + (co.charging[2] - co.charging[1]) * c, nil, nil, "ADD")
        end
        -- Trefferblitz: additive Kopie des Rumpfs
        if flash > 0 then PutAt(glow, sa, sa, x, y, k, 1, 1, 1, 1, S.flash * flash, nil, nil, "ADD") end
        -- Schild (AFA-PL-06): aktiv pulsierend, Treffer, Zusammenbruch blendet aus, Bastion golden
        local sh = S.shield
        local bub = M.Get(sh.asset)
        local hitAge = self.shieldHitT and (t - self.shieldHitT) or math.huge
        local colAge = self.collapseT and (t - self.collapseT) or math.huge
        local bastion = p.bastion > 0
        local cellName, al
        if p.shield > 0 or bastion then
            cellName = hitAge < sh.hitTime and "hit" or "active"
            al = sh.alpha * (1 + sh.pulse * sin(t * sh.pulseHz * TWO_PI))
        elseif colAge < sh.fadeTime then
            cellName, al = "hit", sh.alpha * (1 - colAge / sh.fadeTime)
        end
        if cellName then
            local c = bub.cells[cellName]
            local tint = bastion and sh.bastion or sh.color
            glow:Put(bub.path, x * k, y * k, c.w * k, c.h * k, tint[1], tint[2], tint[3], al, c, nil, "ADD")
        end
        -- Hitbox-Marker (AFA-PL-10): weißer Kern (6 von 32 px) = Kollisionskreis
        if showHitbox then
            local H = S.hitbox
            local ha = M.Get(H.asset)
            local size = 2 * st.R.hitboxR * H.texPx / H.corePx
            hb:Put(ha.path, x * k, y * k, size * k, size * k, 1, 1, 1, 1)
        end
    end
    under:End(); hull:End(); over:End(); glow:End(); hb:End()
end

-- ── Gegner ──────────────────────────────────────────────────────
--- Gegnerzustand: Minen idle/armed (Blinken vor der Detonation), sonst normal/damaged ab der Hälfte der LP.
function Ac.EnemyCell(a, e, C)
    local cells = a.cells
    if not cells then return nil end
    if cells.armed then
        local mi = C.mine
        local due = e.atkNext[1]
        local left = due and (due - e.age) or math.huge
        if left > mi.arm then return cells.idle end
        if left <= mi.blink and floor(e.age * mi.blinkHz) % 2 == 1 then return cells.idle end
        return cells.armed
    end
    if cells.damaged and e.hp <= e.maxHp * 0.5 then return cells.damaged end
    return cells.normal
end

--- Drehung für Varianten mit faceMove (6.2, Tanker): Grafik zeigt nach unten, gedreht in die Flugrichtung des
--- letzten Schritts (Gegenuhrzeigersinn wie SetRotation); steht der Gegner, bleibt sie ungedreht.
function Ac.FaceRot(e)
    local var = e.variant and e.def.variants and e.def.variants[e.variant]
    if not (var and var.faceMove) then return nil end
    local dx, dy = e.x - e.px, e.y - e.py
    if dx * dx + dy * dy < 1e-8 then return nil end
    return math.pi - math.atan2(dx, dy)
end

--- Drehturm einer Plattform (6.3): Winkel zum Spieler (Läufe zeigen unten = 0, SetRotation gegen den Uhrzeigersinn)
--- und Zellmitte um die Drehachse versetzt. Rückgabe: rot, cx, cy.
function Ac.TurretPose(x, y, tx, ty, center)
    local rot = math.pi - math.atan2(tx - x, ty - y)
    return rot, x - center * math.sin(rot), y + center * math.cos(rot)
end

--- Normale Gegner (Bosskomponenten zeichnet Render/Boss.lua, 3.4). Jeder Gegner der gebauten Level hat sein Asset
--- (Suite afa_media); die Platzhalter sind seit 3.7b gelöscht (E-P3-6).
function Ac:DrawEnemies(pools, st, alpha, k)
    local C, M = CFG(), Media()
    local pe, pf = pools.enemies, pools.enemyFlash
    local pg, pt, pgf, pp = pools.ground, pools.groundTop, pools.groundFlash, pools.portals
    pf:Begin(); pg:Begin(); pt:Begin(); pgf:Begin(); pp:Begin()
    local P = C.portal
    local vx = M.Get(P.asset)
    local now = st.time - (1 - alpha) * STEP
    local ea, fl = st.enemies.active, C.enemy_flash
    local G = C.ground
    local tur = M.Get(G.turret)
    local p = st.player
    local px, py = Lerp(p.px, p.x, alpha), Lerp(p.py, p.y, alpha)
    local RL = C.relocate
    local vw = M.Get(RL.asset)
    for i = 1, st.enemies.n do
        local e = ea[i]
        local x, y = Lerp(e.px, e.x, alpha), Lerp(e.py, e.y, alpha)
        local a = not e.bossPart and M.ById(e.def.asset)
        if e.portalT then Ac.DrawPortal(pp, vx, P, x, y, now - e.portalT, k) end
        if a and e.site then
            Ac.DrawSite(pg, a, C.site, e, x, y, k)
            if e.hitFlash > 0 then
                local c = e.open and a.cells.open or a.cells.closed
                PutAt(pgf, a, c, x, y, k, 1, 1, 1, 1, fl.alpha * min(1, e.hitFlash / fl.time), c, nil, "ADD")
            end
        elseif a and e.ground then
            -- Bodenziel (6.3): unter den Luftgegnern, Turm dreht zum Spieler (nur Optik)
            local c = Ac.EnemyCell(a, e, C)
            local g = c or a
            PutAt(pg, a, g, x, y, k, 1, 1, 1, 1, 1, c)
            local rot, cx, cy = Ac.TurretPose(x, y, px, py, G.turretCenter)
            local tc = tur.cells.intact
            pt:Put(tur.path, cx * k, cy * k, tc.w * k, tc.h * k, 1, 1, 1, 1, tc, rot)
            if e.hitFlash > 0 then
                PutAt(pgf, a, g, x, y, k, 1, 1, 1, 1, fl.alpha * min(1, e.hitFlash / fl.time), c, nil, "ADD")
            end
        elseif a then
            local c = Ac.EnemyCell(a, e, C)
            local g = c or a
            local rot = Ac.FaceRot(e)
            -- ausgeblendet (relocate, 7.3): ohne Zwischenstand springen, damit der Sprung nicht gleitet
            if e.phased then x, y = e.x, e.y end
            local ea_ = e.phased and max(RL.minAlpha, e.fade) or 1
            if ea_ > 0 then PutAt(pe, a, g, x, y, k, 1, 1, 1, 1, ea_, c, rot) end
            if e.hitFlash > 0 then
                PutAt(pf, a, g, x, y, k, 1, 1, 1, 1, fl.alpha * min(1, e.hitFlash / fl.time), c, rot, "ADD")
            end
            if e.rl and e.rl > 0 then Ac.DrawRelocate(pp, vw, RL, e, k) end
            local bm = A.AFA_Movement.BelowMark(e)
            if bm then Ac.DrawBelow(pp, M.Get(C.below.asset), C.below, x, bm, e.mt, k) end
        end
    end
    local AN = C.anomaly
    local va = M.Get(AN.asset)
    for i = 1, st.anomN or 0 do
        local an = st.anomalies[i]
        Ac.DrawAnomaly(pp, va, AN, an.x, an.y, now, an, k)
    end
    pf:End(); pg:End(); pt:End(); pgf:End(); pp:End()
end

--- Zielmarke eines Positionswechsels (7.3, E-7-4): während der Marke (rl = 1) zieht sie sich von RL.start auf volle
--- Größe zusammen und wird deutlicher, in der Blinkphase (rl = 2) bleibt sie voll. Rückgabe: Größe in WE und Alpha.
function Ac.DrawRelocate(pool, vw, RL, e, k)
    local u = 1
    if e.rl == 1 and e.rlWarn > 0 then u = min(1, e.rlT / e.rlWarn) end
    local size = RL.size * (RL.start + (1 - RL.start) * u)
    local alpha = RL.alpha[1] + (RL.alpha[2] - RL.alpha[1]) * u
    local c = RL.tint
    pool:Put(vw.path, e.rlX * k, e.rlY * k, size * k, size * k, c[1], c[2], c[3], alpha, nil, e.rlT * RL.spin, "ADD")
    return size, alpha
end

--- Hangartor (9.2, E-9-3): Zelle closed oder open nach dem Zyklus; in den letzten SI.hint s vor dem Öffnen blendet
--- die offene Zelle zunehmend über die geschlossene. Rückgabe: Alpha der Vorwarnung (0 ohne).
function Ac.DrawSite(pool, a, SI, e, x, y, k)
    local cells = a.cells
    local c = e.open and cells.open or cells.closed
    PutAt(pool, a, c, x, y, k, 1, 1, 1, 1, 1, c)
    local cy = e.def.cycle
    local left = (not e.open and e.inField and cy) and (cy.closed - e.cycT) or math.huge
    if left < SI.hint then
        local ha = SI.hintAlpha * (1 - left / SI.hint)
        PutAt(pool, a, cells.open, x, y, k, 1, 1, 1, 1, ha, cells.open)
        return ha
    end
    return 0
end

--- Randmarke eines Einflugs von unten (9.1, E-9-1): u = Fortschritt der Vorwarnung 0…1. Rückgabe: Größe und Alpha.
function Ac.DrawBelow(pool, vw, BL, x, u, t, k)
    if u > 1 then u = 1 end
    local size = BL.size * (BL.start + (1 - BL.start) * u)
    local alpha = BL.alpha[1] + (BL.alpha[2] - BL.alpha[1]) * u
    local c = BL.tint
    pool:Put(vw.path, x * k, BL.y * k, size * k, size * k, c[1], c[2], c[3], alpha, nil, t * BL.spin, "ADD")
    return size, alpha
end

--- Anomalie (7.2): Vorwarnung wächst von AN.start auf volle Größe, danach voll bis zum Ende des Musters, Ausblenden in
--- AN.fade s. Rückgabe: Größe in WE und Alpha (für Tests).
function Ac.DrawAnomaly(pool, va, AN, x, y, now, an, k)
    local age = now - an.t0
    if age < 0 then return end
    local grow, alpha
    if not an.fired then
        local u = an.warn > 0 and min(1, age / an.warn) or 1
        grow, alpha = AN.start + (1 - AN.start) * u, AN.alpha[1] + (AN.alpha[2] - AN.alpha[1]) * u
    else
        local left = an.endT - now
        grow, alpha = 1, AN.alpha[2] * (left < AN.fade and max(0, left / AN.fade) or 1)
    end
    local size = AN.size * grow * (1 + AN.pulse * sin(age * AN.pulseHz * TWO_PI))
    local c = AN.tint
    pool:Put(va.path, x * k, y * k, size * k, size * k, c[1], c[2], c[3], alpha, nil, age * AN.spin, "ADD")
    return size, alpha
end

--- Portalwirbel am Wirker (6.4, reiner Effekt): öffnet in P.open s, dreht sich, pulsiert. age = Zeit seit Öffnung.
--- Rückgabe: Größe in WE und Drehung (für Tests).
function Ac.DrawPortal(pool, vx, P, x, y, age, k)
    if age < 0 then return end
    local grow = P.open > 0 and min(1, age / P.open) or 1
    local size = P.size * grow * (1 + P.pulse * sin(age * P.pulseHz * TWO_PI))
    local rot = age * P.spin
    local c = P.tint
    pool:Put(vx.path, x * k, y * k, size * k, size * k, c[1], c[2], c[3], P.alpha * grow, nil, rot, "ADD")
    return size, rot
end

-- ── Projektile und Strahlen ─────────────────────────────────────
--- Spielerprojektile (AFA-PL-08, additiv, höchstens 85 % Alpha): Datenname → Zelle, Hauptbolzen ab Stufe 5,
--- Seitengeschütz „Zielsuche“ mit Splitter.
function Ac:DrawPlayerShots(pool, st, alpha, k)
    local C, M = CFG(), Media()
    local PS = C.player_shots
    local a = M.Get(PS.asset)
    local p = st.player
    local names = PS.cells
    local bolt = a.cells[p.lv.main >= PS.lvl5From and PS.bolt_lvl5 or names.bolt]
    local side = a.cells[p.var.side == "homing" and PS.homing or names.side]
    local spread = a.cells[names.spread]
    pool:Begin()
    local pa = st.pbullets.active
    for i = 1, st.pbullets.n do
        local o = pa[i]
        local s = o.def.sprite
        local c = s == "bolt" and bolt or s == "side" and side or spread
        pool:Put(a.path, Lerp(o.px, o.x, alpha) * k, Lerp(o.py, o.y, alpha) * k, c.w * k, c.h * k, 1, 1, 1, PS.alpha,
            c, o.def.oriented and -o.ang or nil, "ADD")
    end
    pool:End()
end

--- Gegnerprojektile (AFA-EN-P1, graustufig, zur Laufzeit eingefärbt), längliche gedreht.
--- Gegnerprojektile; mit glowOn (Effektstufe, 3.5) Glow-Unterlage unter großen Kugeln und Erscheinungsblitz in
--- glowPool (additiv, unter den Projektilen). Form, Farbe und Größe der Projektile sind auf jeder Stufe gleich.
function Ac:DrawEnemyShots(pool, st, alpha, k, glowPool, glowOn)
    local C, M = CFG(), Media()
    local a = M.Get(C.enemy_shots.asset)
    local cells, colors = a.cells, C.bullet_colors
    local G = C.fx.shotGlow
    pool:Begin()
    if glowPool then glowPool:Begin() end
    local ba = st.bullets.active
    for i = 1, st.bullets.n do
        local o = ba[i]
        local d = o.def
        local c, col = cells[d.sprite], colors[d.sprite] or colors.orb_s
        local x, y = Lerp(o.px, o.x, alpha) * k, Lerp(o.py, o.y, alpha) * k
        pool:Put(a.path, x, y, c.w * k, c.h * k, col[1], col[2], col[3], 1, c, d.oriented and -o.ang or nil)
        if glowOn and glowPool then
            local gn = G.cells[d.sprite]
            if gn then
                local g = cells[gn]
                glowPool:Put(a.path, x, y, g.w * G.scale * k, g.h * G.scale * k, col[1], col[2], col[3], G.alpha, g,
                    nil, "ADD")
            end
            local age = o.age - o.delay
            if age >= 0 and age < G.flash then
                local f = cells.spawn_flash
                local s = c.w * G.flashScale * (2 - age / G.flash) * k
                glowPool:Put(a.path, x, y, s, s, col[1], col[2], col[3], 1 - age / G.flash, f, nil, "ADD")
            end
        end
    end
    pool:End()
    if glowPool then glowPool:End() end
end

--- Ein Strahl nach oben (AFA-PL-09): Startstück ab dem Austritt, gestrecktes Mittelstück bis zum Feldrand.
local function Beam(pool, a, x, y0, top, width, k, al)
    local cs, mt = a.cells.cap_start, a.cells.middle_tile
    local h = cs.h * width / cs.w
    pool:Put(a.path, x * k, (y0 + h / 2) * k, width * k, h * k, 1, 1, 1, al, cs, nil, "ADD")
    local y1 = y0 + h
    if top > y1 then
        pool:Put(a.path, x * k, (y1 + top) / 2 * k, width * k, (top - y1) * k, 1, 1, 1, al, mt, nil, "ADD")
    end
end

--- Lichtkanone (Dauerstrahl bzw. kurz nach jedem Impuls) und Naaru-Strahl. Sichtbare Kernbreite = Trefferbreite
--- (Katalog: ± 10 %), Textur = Kern × texScale; leichter Breitenpuls.
function Ac:DrawBeams(pool, st, alpha, k)
    local C, M, U = CFG(), Media(), A.AFA_Data.Upgrades
    local B = C.beam
    local a = M.Get(B.asset)
    local p = st.player
    pool:Begin()
    if not p.dead then
        local t = st.time - (1 - alpha) * STEP
        local x, y = Lerp(p.px, p.x, alpha), Lerp(p.py, p.y, alpha)
        local y0, top = y + B.originY, st.R.fieldH
        local puls = 1 + B.pulse * sin(t * B.pulseHz * TWO_PI)
        if p.naaru > 0 then
            Beam(pool, a, x, y0, top, 2 * U.abilities.naaru.width * B.texScale * puls, k, B.alpha)
        end
        if p.lightOn then
            local L = U.light
            if p.var.light == "pulse" then
                if p.lightPulse < B.pulseShow then
                    Beam(pool, a, x, y0, top, 2 * L.pulseWidth * B.texScale, k, B.alpha * (1 - p.lightPulse / B.pulseShow))
                end
            else
                Beam(pool, a, x, y0, top, 2 * L.width * B.texScale * puls, k, B.alpha)
            end
        end
    end
    pool:End()
end

-- ── Pickups ─────────────────────────────────────────────────────
--- Power-up-Kapseln (AFA-PU-01) mit Laufzeit-Puls. Argunit fällt nicht als Objekt (nur gezählt, B3-10).
function Ac:DrawPickups(pool, st, alpha, k)
    local C, M = CFG(), Media()
    local PU = C.pickups
    local a = M.Get(PU.asset)
    local t = st.time - (1 - alpha) * STEP
    pool:Begin()
    local pp = st.pu and st.pu.pool
    if pp then
        local s = 1 + PU.pulse * sin(t * PU.pulseHz * TWO_PI)
        for i = 1, pp.n do
            local o = pp.active[i]
            local c = a.cells[PU.cells[o.kind]]
            pool:Put(a.path, Lerp(o.px, o.x, alpha) * k, Lerp(o.py, o.y, alpha) * k, c.w * s * k, c.h * s * k,
                1, 1, 1, 1, c)
        end
    end
    pool:End()
end

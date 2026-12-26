local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Spieler: Bewegung, Waffen, Treffer, Streifer, Matrix (Phase 1a, Waffen 4.1)
    Games/ArgusFinalAssault/Sim/Player.lua

    GDD §3, §4, §5; Umsetzungsvertrag §6 (Eingabe), §7.8 (Treffer/Graze).
    Eingabe je Schritt (vom Eingabemodul der Engine geliefert, hier nur Daten):
        input.mx, input.my   Richtungsvektor (Tastatur: −1/0/1 je Achse; Stick: analog, Betrag ≤ 1 nach Totzone)
        input.followX/Y      Ziel der Maussteuerung (oder nil): Schiff fliegt mit aktueller Geschwindigkeit dorthin,
                             kein Teleport (O-22)
        input.focus          Präzisionsflug (× focusFactor, wirkt für alle Eingabearten, O-22)
        input.fire           Feuern (Auto-Fire-Logik liegt in der Engine; hier zählt nur „feuert jetzt“, O-21)
        input.matrix         Matrix auslösen (Flanke, manuell)
    Geschwindigkeit: Basis × (1 + Antriebsstufe × 5 %) × Fokusfaktor; der Richtungsvektor wird auf Betrag ≤ 1
    begrenzt – diagonal also nicht schneller (O-22).

    Treffer/Streifer (GDD §4.1): Zeitsynchrone Prüfung der Bahnen von Hitbox und Projektil im Schritt.
        Treffer:  kleinster Abstand ≤ hitboxR + Projektilradius → Schaden (Schild zuerst, dann Hülle), i-frames.
        Nah:      Abstand der Mittelpunkte am Schrittende < grazeR → near = true.
        Streifer: near war true und ist es nicht mehr (oder das Projektil verlässt das Feld), ohne Treffer →
                  höchstens einmal je Projektil (grazed), nicht während der Unverwundbarkeit, nicht für
                  Matrix-entfernte Projektile; Punkte/Ladung nur bis zum Budget des Abschnitts (Scoring).

    Phase 4.1 (GDD §5, §6; Umsetzungsvertrag §7.8):
        Loadout (unveränderlich, aus dem Slot beim Levelstart): Stufen je System, slots = { "<sekundär>", … }
        (höchstens zwei; ohne slots feuern alle ausgebauten Sekundärwaffen – Werkzeug-/Messmodus der Phase 1),
        variants = { side, spread, light } (wirksam ab Stufe variantFrom, sonst Standard), ability.
        Temporäre Effekte getrennt in p.temp (Restzeit je Art); p.rateMul/p.dmgMul daraus je Schritt.
        Lichtkanone und Naaru-Strahl sind Segment-Kollider (kein Projektil), Schaden in Pl.Beams.
        Bastion: unverwundbar, berührende Gegnerprojektile werden entfernt (kein Streifer).
        Unverwundbar (Pl.Invulnerable) = i-frames, Power-up „Unverwundbarkeit“, Bastion oder
        Zerstörungssequenz eines Bosses (bossDown, setzt Sim/Boss.lua).
]]

local Pl = {}
ArcadiaNexus.AFA_Player = Pl

local sqrt, rad, max = math.sqrt, math.rad, math.max
local Col = ArcadiaNexus.AFA_Collision
local Proj = ArcadiaNexus.AFA_Projectiles

Pl.PLAYER_BULLET_SPEED = 600

local EPS = 1e-9

local function Contains(list, v)
    for _, x in ipairs(list) do if x == v then return true end end
    return false
end

--- Ausrüstung aus dem Loadout auflösen (Fehler bei unbekannten Kennungen: Programmierfehler, nie Spielerdaten).
local function ResolveEquip(U, lv, loadout)
    local equip, var = {}, {}
    if loadout.slots then
        if #loadout.slots > #U.slotAfter then error("AFA player: zu viele Sekundärslots") end
        for _, id in ipairs(loadout.slots) do
            if not Contains(U.secondaries, id) then error("AFA player: unbekannte Sekundärwaffe " .. tostring(id)) end
            equip[id] = true
        end
    else
        for _, id in ipairs(U.secondaries) do equip[id] = true end
    end
    local wanted = loadout.variants or {}
    for _, id in ipairs(U.secondaries) do
        local list = U[id].variants
        local v = wanted[id]
        if v ~= nil and not Contains(list, v) then error("AFA player: unbekannte Variante " .. tostring(v)) end
        var[id] = (v and lv[id] >= U.variantFrom) and v or list[1]
        if lv[id] <= 0 then equip[id] = nil end
    end
    local ability = loadout.ability or U.abilityOrder[1]
    if not U.abilities[ability] then error("AFA player: unbekannte Fähigkeit " .. tostring(ability)) end
    return equip, var, ability
end

--- loadout: { main = 1…5, side/spread/light = 0…4, shield/hull/engine/matrix = 0…3, slots?, variants?, ability? }
function Pl.New(data, diff, loadout)
    local R, U, f = data.Rules, data.Upgrades, data.Difficulty[diff]
    local PU = data.PowerUps
    loadout = loadout or {}
    local lv = {}
    for _, id in ipairs(U.order) do lv[id] = loadout[id] or U[id].min end
    local equip, var, ability = ResolveEquip(U, lv, loadout)
    local hullMax = f.hullBase + lv.hull * U.hull.perLevel
    if hullMax > f.hullMax then hullMax = f.hullMax end
    local p = {
        lv = lv,
        x = R.startX, y = R.startY, px = R.startX, py = R.startY,
        speed = R.baseSpeed * (1 + lv.engine * U.engine.perLevel),
        hull = hullMax, hullMax = hullMax,
        shield = U.shield.capacity[lv.shield], shieldMax = U.shield.capacity[lv.shield],
        shieldRegen = f.shieldRegen - lv.shield * U.shield.regenBonus,
        sinceHit = 0, iframes = 0,
        hitsTaken = 0, hullHits = 0, bossHits = 0, bossHullHits = 0,
        charge = 0, charges = 0, maxCharges = lv.matrix >= U.matrix.twoChargesFrom and 2 or 1,
        chargeRate = 1 + lv.matrix * U.matrix.chargeBonus,
        cdMain = 0, cdSide = 0, cdSpread = 0,
        matrixWas = false, dead = false,
        -- 4.1: Ausrüstung, Fähigkeiten, Lichtkanone, temporäre Effekte
        equip = equip, var = var, ability = ability,
        naaru = 0, bastion = 0, naaruSpeed = U.abilities.naaru.speed,
        lightOn = false, lightHeat = 0, lightCool = 0, lightPulse = U.light.pulseEvery,
        temp = { rapid = 0, multi = 0, damage = 0, invuln = 0 },
        rateMul = 1, dmgMul = 1, extraBolts = 0,
        puRate = PU.kinds.rapid.rate, puDmg = PU.kinds.damage.mult, puBolts = PU.kinds.multi.bolts,
    }
    if p.shieldRegen < 1 then p.shieldRegen = 1 end
    return p
end

--- Unverwundbar: i-frames, Power-up „Unverwundbarkeit“ oder Bastion; devGod nur im Editor-Testlauf (Phase 5, 11.4,
--- setzt die Engine bei devTest, nie im gewerteten Spiel).
function Pl.Invulnerable(p)
    return p.devGod == true or p.bossDown == true or p.iframes > 0 or p.temp.invuln > 0 or p.bastion > 0
end

--- Matrixladung hinzufügen (Anteil 0…1 einer Ladung, mit Ausbaufaktor; raw = ohne Ausbaufaktor, Power-up).
function Pl.AddCharge(p, amount, raw)
    if p.charges >= p.maxCharges then return end
    p.charge = p.charge + amount * (raw and 1 or p.chargeRate)
    while p.charge >= 1 and p.charges < p.maxCharges do
        p.charge = p.charge - 1
        p.charges = p.charges + 1
    end
    if p.charges >= p.maxCharges then p.charge = 0 end
end

--- Bewegung für einen Schritt.
function Pl.Move(p, input, dt, R)
    p.px, p.py = p.x, p.y
    local spd = p.speed
    if input.focus then spd = spd * R.focusFactor end
    if p.naaru > 0 then spd = spd * p.naaruSpeed end
    local step = spd * dt
    local fx, fy = input.followX, input.followY
    if fx then
        local dx, dy = fx - p.x, fy - p.y
        local d = sqrt(dx * dx + dy * dy)
        if d <= step then
            p.x, p.y = fx, fy
        elseif d > 0 then
            p.x, p.y = p.x + dx / d * step, p.y + dy / d * step
        end
    else
        local mx, my = input.mx or 0, input.my or 0
        local m = sqrt(mx * mx + my * my)
        if m > 1 then mx, my = mx / m, my / m end            -- keine diagonale Übergeschwindigkeit
        p.x, p.y = p.x + mx * step, p.y + my * step
    end
    local mg = R.shipMargin
    if p.x < mg then p.x = mg elseif p.x > R.fieldW - mg then p.x = R.fieldW - mg end
    if p.y < mg then p.y = mg elseif p.y > R.fieldH - mg then p.y = R.fieldH - mg end
end

local function Dec(v, dt)
    if v <= 0 then return 0 end
    v = v - dt
    if v < EPS then return 0 end
    return v
end

--- Zeitbasiertes Power-up aktivieren (GDD §6): erneut = Dauer neu setzen; bei maxTimed verschiedenen Arten ersetzt
--- die neue die mit der kürzesten Restzeit (Gleichstand: Reihenfolge order). Rückgabe: ersetzte Art oder nil.
function Pl.ActivateTimed(p, kind, duration, maxTimed, order)
    local temp = p.temp
    if temp[kind] > 0 then temp[kind] = duration; return nil end
    local active, shortest = 0, nil
    for _, k in ipairs(order) do
        local t = temp[k]
        if t and t > 0 then
            active = active + 1
            if not shortest or t < temp[shortest] then shortest = k end
        end
    end
    local replaced
    if active >= maxTimed then temp[shortest] = 0; replaced = shortest end
    temp[kind] = duration
    return replaced
end

--- Zeitabhängige Zustände: Unverwundbarkeit, Schildregeneration, Waffen-Abklingzeiten, temporäre Effekte.
function Pl.Tick(p, dt)
    local temp = p.temp
    temp.rapid, temp.multi = Dec(temp.rapid, dt), Dec(temp.multi, dt)
    temp.damage, temp.invuln = Dec(temp.damage, dt), Dec(temp.invuln, dt)
    p.naaru, p.bastion = Dec(p.naaru, dt), Dec(p.bastion, dt)
    p.rateMul = temp.rapid > 0 and p.puRate or 1
    p.dmgMul = temp.damage > 0 and p.puDmg or 1
    p.extraBolts = temp.multi > 0 and p.puBolts or 0
    if p.iframes > 0 then
        p.iframes = p.iframes - dt
        if p.iframes < 0 then p.iframes = 0 end
    end
    p.sinceHit = p.sinceHit + dt
    if p.shield < p.shieldMax and p.sinceHit >= p.shieldRegen then
        p.shield = p.shield + 1
        p.sinceHit = 0
    end
    p.cdMain, p.cdSide, p.cdSpread = p.cdMain - dt, p.cdSide - dt, p.cdSpread - dt
end

--- Treffer anrechnen (ganzzahlig, O-05). Rückgabe: true, wenn angerechnet.
function Pl.TakeHit(p, damage, R, inBoss)
    if p.dead or Pl.Invulnerable(p) then return false end
    local fromHull = 0
    for _ = 1, damage do
        if p.shield > 0 then p.shield = p.shield - 1 else p.hull = p.hull - 1; fromHull = fromHull + 1 end
    end
    p.hitsTaken = p.hitsTaken + 1
    if fromHull > 0 then p.hullHits = p.hullHits + 1 end
    if inBoss then
        p.bossHits = p.bossHits + 1
        if fromHull > 0 then p.bossHullHits = p.bossHullHits + 1 end
    end
    p.iframes = R.iframes
    p.sinceHit = 0
    if p.hull <= 0 then p.hull = 0; p.dead = true end
    return true
end

local function FireBolt(pool, def, x, y, angDeg, dmg, stats)
    local o = Proj.Spawn(pool, def, x, y, rad(angDeg), Pl.PLAYER_BULLET_SPEED, nil, 0, 0)
    if o then o.damage = dmg else stats.refusedPlayerBullets = stats.refusedPlayerBullets + 1 end
    return o
end

--- Lichtkanone: an solange gefeuert wird, bis die Hitze `on` erreicht; dann `cool` s Kühlung. Ohne Feuern kühlt sie
--- anteilig ab (volle Hitze in `cool` s). Schaden in Pl.Beams.
local function LightTick(p, firing, L, dt)
    local i = p.lv.light
    if p.lightCool > 0 then
        p.lightOn = false
        p.lightCool = Dec(p.lightCool, dt)
        if p.lightCool <= 0 then p.lightHeat = 0 end
    elseif firing then
        p.lightOn = true
        p.lightHeat = p.lightHeat + dt
        if p.lightHeat >= L.on[i] - EPS then p.lightCool = L.cool[i] end      -- dieser Schritt brennt noch
    else
        p.lightOn = false
        p.lightHeat = max(0, p.lightHeat - dt * L.on[i] / L.cool[i])
    end
    if not p.lightOn then p.lightPulse = L.pulseEvery end                      -- erster Impuls sofort
end

--- Waffen abfeuern (wenn input.fire): Haupt-, Seiten-, Streugeschütz (Bolzen) und Lichtkanone (Zustand).
--- Power-ups: Feuerrate × rateMul, Schaden × dmgMul (multiplizieren), Hauptgeschütz + extraBolts.
function Pl.Fire(p, input, pool, data, stats)
    local U, B, lv = data.Upgrades, data.Bullets, p.lv
    local firing = input.fire and not p.dead
    if p.equip.light then LightTick(p, firing, U.light, data.Rules.dt) end
    if not firing then return end
    local rate, dm = p.rateMul, p.dmgMul
    if p.cdMain <= 0 then
        local i = lv.main
        local n, dmg = U.main.bolts[i] + p.extraBolts, U.main.damage[i] * dm
        local off0 = -(n - 1) * 4
        for k = 0, n - 1 do FireBolt(pool, B.pl_bolt, p.x + off0 + k * 8, p.y + 12, 0, dmg, stats) end
        p.cdMain = p.cdMain + 1 / (U.main.rate[i] * rate)
        if p.cdMain < 0 then p.cdMain = 0 end
    end
    if p.equip.side and p.cdSide <= 0 then
        local i = lv.side
        local n, dmg = U.side.bolts[i], U.side.damage[i] * dm
        local spreadDeg = input.focus and 2 or 8
        local home = p.var.side == "homing" and rad(U.side.homingTurn) or 0
        for k = 1, n do
            local sideSign = (k % 2 == 1) and -1 or 1
            local pair = math.floor((k + 1) / 2)
            local o = FireBolt(pool, B.pl_side, p.x + sideSign * (14 + 4 * pair), p.y + 4, sideSign * spreadDeg * pair,
                               dmg, stats)
            if o then o.home = home end
        end
        p.cdSide = p.cdSide + 1 / (U.side.rate * rate)
        if p.cdSide < 0 then p.cdSide = 0 end
    end
    if p.equip.spread and p.cdSpread <= 0 then
        local i = lv.spread
        local n, arc, dmg = U.spread.bolts[i], U.spread.arc[i], U.spread.damage[i] * dm
        if p.var.spread == "focused" then arc = arc * U.spread.focusedArc end
        local step = n > 1 and arc / (n - 1) or 0
        for k = 0, n - 1 do FireBolt(pool, B.pl_spread, p.x, p.y + 8, -arc / 2 + k * step, dmg, stats) end
        p.cdSpread = p.cdSpread + 1 / (U.spread.rate * rate)
        if p.cdSpread < 0 then p.cdSpread = 0 end
    end
end

--- Zielsuchende Spielerbolzen lenken (vor der Projektilbewegung): nächster lebender Gegner vor dem Bolzen.
function Pl.SteerHoming(pool, enemies, dt)
    local ea, en = enemies.active, enemies.n
    for i = 1, pool.n do
        local o = pool.active[i]
        if o.home > 0 then
            local best, bd = nil, 0
            for j = 1, en do
                local e = ea[j]
                if e.alive and not e.phased and e.y > o.y then
                    local dx, dy = e.x - o.x, e.y - o.y
                    local d = dx * dx + dy * dy
                    if not best or d < bd then best, bd = e, d end
                end
            end
            if best then
                Proj.TurnToward(o, best.x, best.y, o.home * dt)
                Proj.SetVel(o)
            end
        end
    end
end

--- Strahl nach oben ab dem Schiff: alle Gegner im Strahl (Segment-Kreis) erhalten dmg. Rückgabe: getroffene Ziele.
local function BeamAll(p, enemies, width, top, dmg, onKill, Damage)
    local x0, y0 = p.x, p.y + 12
    local hits = 0
    local i = enemies.n
    while i >= 1 do
        local e = enemies.active[i]
        if e.alive and not e.phased then
            local rr = width + e.r
            if Col.PointSegmentSq(e.x, e.y, x0, y0, x0, top) <= rr * rr then
                hits = hits + 1
                if Damage(e, dmg) then onKill(e) end
            end
        end
        i = i - 1
    end
    return hits
end

--- Erstes Ziel im Strahl (kleinster Abstand nach oben) erhält dmg. Rückgabe: 1 bei Treffer, sonst 0.
local function BeamFirst(p, enemies, width, top, dmg, onKill, Damage)
    local x0, y0 = p.x, p.y + 12
    local best
    for i = 1, enemies.n do
        local e = enemies.active[i]
        if e.alive and not e.phased then
            local rr = width + e.r
            if Col.PointSegmentSq(e.x, e.y, x0, y0, x0, top) <= rr * rr and (not best or e.y < best.y) then best = e end
        end
    end
    if not best then return 0 end
    if Damage(best, dmg) then onKill(best) end
    return 1
end

--- Strahlschaden eines Schritts: Naaru-Strahl (Fähigkeit) und Lichtkanone (Sekundärwaffe, mit Power-up-Faktoren).
function Pl.Beams(p, enemies, data, onKill, stats)
    if p.dead then return end
    local R, U = data.Rules, data.Upgrades
    local Damage = ArcadiaNexus.AFA_Enemies.Damage
    local top, dt = R.fieldH + R.bulletMargin, R.dt
    if p.naaru > 0 then
        local N = U.abilities.naaru
        stats.beamHits = stats.beamHits + BeamAll(p, enemies, N.width, top, N.dps * dt, onKill, Damage)
    end
    if p.lightOn then
        local L, i = U.light, p.lv.light
        local mul = p.rateMul * p.dmgMul
        if p.var.light == "pulse" then
            p.lightPulse = p.lightPulse + dt
            if p.lightPulse >= L.pulseEvery - EPS then
                p.lightPulse = p.lightPulse - L.pulseEvery
                stats.beamHits = stats.beamHits + BeamFirst(p, enemies, L.pulseWidth, top,
                    L.dps[i] * L.pulseEvery * L.pulseFactor * mul, onKill, Damage)
            end
        else
            stats.beamHits = stats.beamHits + BeamAll(p, enemies, L.width, top, L.dps[i] * dt * mul, onKill, Damage)
        end
    end
end

--- Gegnerprojektile gegen den Spieler: Treffer und Streifer. cb: { onHit(o), onGraze(o) }.
--- Muss NACH der Bewegung von Spieler und Projektilen im selben Schritt laufen (px/py = Schrittanfang).
function Pl.CheckBullets(p, pool, R, cb, stats)
    local active = pool.active
    local hr, gr2 = R.hitboxR, R.grazeR * R.grazeR
    local x0, y0, x1, y1 = p.px, p.py, p.x, p.y
    local inv = Pl.Invulnerable(p)
    local bastionR = p.bastion > 0 and cb.bastionR or nil
    local i = pool.n
    while i >= 1 do
        local o = active[i]
        stats.collisionChecks = stats.collisionChecks + 1
        local bounce = false
        if bastionR and o.age >= o.delay then
            local br = bastionR + o.radius
            bounce = Col.ClosestApproachSq(x0, y0, x1, y1, o.px, o.py, o.x, o.y) <= br * br
        end
        if bounce then                               -- prallt am goldenen Schild ab: entfernt, kein Streifer
            o.grazed = true
            pool:ReleaseAt(i)
            stats.bastionCleared = stats.bastionCleared + 1
        else
            local rr = hr + o.radius
            -- Grobtest: Bahnen weit auseinander → nur near-Zustand pflegen
            local dx, dy = o.x - x1, o.y - y1
            local far = dx * dx + dy * dy > (rr + 40) * (rr + 40)
            local hit = false
            if not far and o.age >= o.delay then
                local d2 = Col.ClosestApproachSq(x0, y0, x1, y1, o.px, o.py, o.x, o.y)
                if d2 <= rr * rr then hit = true end
            end
            if hit and not p.dead and not inv then
                o.hit = true
                cb.onHit(o)
                pool:ReleaseAt(i)
            else
                local nowNear = dx * dx + dy * dy < gr2
                if hit then nowNear = true end    -- unverwundbar durchfliegend: bleibt „nah“, zählt nicht
                if inv and nowNear then o.grazed = true end
                if o.near and not nowNear then
                    if not o.grazed and not o.hit then
                        o.grazed = true
                        cb.onGraze(o)
                    end
                end
                o.near = nowNear
            end
        end
        i = i - 1
    end
end

--- Spielerprojektile gegen Gegner (Raster). onKill(e) bei Zerstörung.
function Pl.CheckPlayerBullets(pool, grid, cb, stats)
    local active = pool.active
    local count, items, k = grid.count, grid.items, grid.k
    local Damage = ArcadiaNexus.AFA_Enemies.Damage
    local i = pool.n
    while i >= 1 do
        local o = active[i]
        local idx = grid:CellAt(o.x, o.y)
        local consumed = false
        if idx then
            local n = count[idx]
            local base = (idx - 1) * k
            for j = 1, n do
                local e = items[base + j]
                if e.alive and not e.phased then
                    stats.collisionChecks = stats.collisionChecks + 1
                    local rr = e.r + o.radius
                    local d2 = Col.ClosestApproachSq(e.px, e.py, e.x, e.y, o.px, o.py, o.x, o.y)
                    if d2 <= rr * rr then
                        if Damage(e, o.damage) then cb.onKill(e) end
                        consumed = true
                        break
                    end
                end
            end
        end
        if consumed then pool:ReleaseAt(i) end
        i = i - 1
    end
end

--- Lichtwelle (Matrix) bzw. Lichtimpuls (Power-up, radius/damage): entfernt Gegnerprojektile im Radius
--- (KEIN Streifer), schadet Gegnern im Radius. Rückgabe: Anzahl entfernter Projektile.
function Pl.Lightwave(p, bullets, enemies, R, onKill, radius, damage)
    radius, damage = radius or R.lightwaveRadius, damage or R.lightwaveDamage
    local r2 = radius * radius
    local removed = 0
    local i = bullets.n
    while i >= 1 do
        local o = bullets.active[i]
        local dx, dy = o.x - p.x, o.y - p.y
        if dx * dx + dy * dy <= r2 then
            o.grazed = true
            bullets:ReleaseAt(i)
            removed = removed + 1
        end
        i = i - 1
    end
    local Damage = ArcadiaNexus.AFA_Enemies.Damage
    i = enemies.n
    while i >= 1 do
        local e = enemies.active[i]
        local dx, dy = e.x - p.x, e.y - p.y
        if e.alive and not e.phased and dx * dx + dy * dy <= r2 and Damage(e, damage) then onKill(e) end
        i = i - 1
    end
    return removed
end


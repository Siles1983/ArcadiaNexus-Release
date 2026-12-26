local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Garothis, Vorhut, Hindernisse (Phase 3.4)
    Games/ArgusFinalAssault/Render/Boss.lua

    Zeichnet den Boss aus Rumpf (AFA-BO-1A), Seitengeschützen (AFA-BO-1B), Kern (AFA-BO-1C) und Schadens-Overlay
    (AFA-BO-1D) sowie die Asteroiden (AFA-ENV-OB1). Größe aus dem Asset (E-P3-2), Komponenten an ihren Datenpositionen
    (Katalog AFA-BO-1A: Sockel und Kernöffnung = Komponentenversatz in Data/Bosses.lua).
      Geschütze    intakt / zerstört; drehen sich nur in der Darstellung zum Spieler, höchstens ±60°, geglättet
                   (E-P3-7, auch bei reduzierter Effektstufe). Drehpunkt = Komponenten-Pivot (64, 80) px, die Zelle
                   (Pivot 64, 64) wird darum versetzt gezeichnet (B3-11). Rechts gespiegelt.
      Kern         versiegelt / offen (verwundbar) / überlastet (Vorwarnung eines Kernangriffs) / zerstört.
      Schaden      ab Phase 3 und in der Zerstörungssequenz.
      Vorhut       derselbe Rumpf und dieselben Geschütze, Kern dauerhaft versiegelt, kein Schadens-Overlay (E-P3-4).
      Asteroiden   feste Zelle und Drehung je Hindernis (laufende Nummer `seq`), „beschädigt“ unter 50 % LP;
                   Sichtradius = Kollisionsradius / 0,8 (Katalog AFA-ENV-OB1).
    Rein lesend; Zeitbasis = Simulationszeit. Die Geschützdrehung merkt sich dieses Modul (reine Anzeige).

    Ebene back (Unterebenen): −1 Hindernisse · 0 Rumpf · 1 Kern · 2 Geschütze · 3 Schadens-Overlay · 4 Trefferblitz

    Hulgrath (6.5, AFA-BO-2A…2E, CFG.boss2): 0 Rumpf · 1 Pylonen und Kern · 2 Hammerarme · 3 Kuppel (additiv) ·
    4 Trefferblitz.
      Pylonen      aktiv / überlastet (zerstört, Regeneration läuft: Alpha steigt mit dem Fortschritt) / zerstört.
      Kern         wie Garothis (versiegelt / offen / überlastet / zerstört).
      Kuppel       solange ein Pylon steht (def.dome), flackert bei höchstens einem Pylon, aus in der Sequenz.
      Hammerarme   Ankerpunkte arm_l/arm_r; Schwung aus b.swing (Vorwarnung: heben nach außen, Einschlag: Schlag
                   zur Mitte, dann zurück), rechts gespiegelt. Nur Optik.

    Xal'ithar (7.4, AFA-BO-3A…3D, CFG.boss3): 0 Runenring (dreht, unter dem Körper) und Körper · 1 Kristalle und Auge ·
    3 Teleport-Marke (additiv) · 4 Trefferblitz.
      Kristalle    auf der Kreisbahn (Sim/Boss.lua PartOffset), Spitze radial nach außen; geladen kurz vor ihrem
                   Angriff, sonst ruhend; zerbrochen (halb durchsichtig) bis zum nächsten Satz.
      Auge         geschlossen / offen (Fenster) / aufgeladen (kurz vor dem Fenster und nach dem letzten Kristall) /
                   zerstört.
      Teleport     Marke FX-08 violett am Ziel, wächst während der Marke; Boss mit Ring, Kristallen und Auge blendet
                   in der Blinkphase aus (b.fade).

    Ar'gorok (8.4, AFA-BO-4A…4F, CFG.boss4): 0 Festung · 1 Mörser, Tore, Kern · 2 Kanone · 3 Wrack-Overlay · 4 Trefferblitz.
      Mörser       intakt / zerstört, rechts gespiegelt.
      Tore         geschlossen / offen (b.open: Vorwarnung einer Beschwörung bis OPEN_HOLD danach) / zerstört.
      Kanone       dreht um ihren Pivot (Media oy) mit dem Winkel ihres Lasers, sonst geglättet zurück auf 0; bleibt als
                   Trümmer liegen, wenn sie fällt (nur Kern zählt zum Sieg).
      Kern         wie Garothis (versiegelt / offen / überlastet / zerstört).
      Wrack        ab def.wreck.from und in der Zerstörungssequenz.
    Ewige Verdammnis (9.4, AFA-BO-5A…5H, CFG.boss5): 0 Rumpf · 1 Platten, Batterien, Generatoren, Tore, Reaktor ·
    2 Lanze · 3 Brand-Overlay und Kuppel (additiv) · 4 Trefferblitz.
      Platten      intakt / beschädigt (< 50 % LP) / zerstört, rechts gespiegelt.
      Batterien    intakt / zerstört; Generatoren aktiv / zerstört; Tore wie Ar'gorok (b.open).
      Reaktor      wie Garothis (versiegelt / offen / überlastet / zerstört).
      Lanze        am Anker lance, je Laser eine (Winkel des Lasers), ohne Laser eine geglättet zurück auf 0.
      Kuppel       über dem Reaktor, solange ein Generator steht (def.dome, wie Hulgrath).
      Brand        ab def.wreck.from und in der Zerstörungssequenz.
    Laser (8.4, AFA-EN-P2, CFG.laser; Ebene Gegnerprojektile −2): Vorwarnung als dünne FX-05-Linie entlang der Bahn,
    dann Anfangs-, Mittel- (gestreckt) und Endstück additiv mit Breitenpuls; am Feldrand abgeschnitten (ohne Endstück).
]]

local A = ArcadiaNexus
local BV = {}
A.AFA_BossView = BV

local max, min, sin, cos, atan2 = math.max, math.min, math.sin, math.cos, math.atan2
local STEP = 1 / 60
local AST_CELLS = { "a1", "a2", "a3", "a4" }

local function CFG() return A.AFA_Renderer.CFG end
local function Media() return A.AFA_Media end
local function Lerp(p, c, t) return p + (c - p) * t end

BV.MIRROR = { 1, 0, 0, 1 }                -- ganzes Bild waagrecht gespiegelt (Hammerarm rechts)
local mirrored = {}
--- Zelle waagrecht gespiegelt (einmal je Zelle angelegt, kein Müll je Frame).
local function Mirror(c)
    local m = mirrored[c]
    if not m then
        m = { c[2], c[1], c[3], c[4], w = c.w, h = c.h, ox = c.ox, oy = c.oy }
        mirrored[c] = m
    end
    return m
end

--- Anzeige-Zustand für einen Lauf zurücksetzen.
function BV:Reset()
    self.st, self.boss, self.t = nil, nil, nil
    self.aim = {}
end
BV.aim = {}

local function PartAlive(b, id)
    local c = b.parts[id]
    local e = c and c.e
    return e ~= nil and e.alive and e.gen == c.gen, e
end

--- Kernzustand: "sealed" | "open" | "overload" | "destroyed".
function BV.CoreCell(b, id)
    if b.kind == "vanguard" then return "sealed" end
    local alive, e = PartAlive(b, id)
    if not alive then return "destroyed" end
    if b.state == "fight" then
        local ph = b.def.phases[b.phase]
        for i, a in ipairs(ph and ph.attacks or {}) do
            local s = b.atk and b.atk[i]
            if a.from == id and s and s.warned then return "overload" end
        end
    end
    return e.sealed and "sealed" or "open"
end

--- Schadens-Overlay sichtbar? (nur Boss, ab Phase damageFrom oder in der Zerstörungssequenz)
function BV.ShowDamage(b, C)
    if b.kind ~= "boss" then return false end
    if b.state == "dying" then return true end
    return b.phase >= C.damageFrom
end

--- Zieldrehung eines Geschützes zum Spieler (Front nach unten = 0, gegen den Uhrzeigersinn), begrenzt.
function BV.AimAngle(px, py, x, y, limit)
    local a = atan2(px - x, -(py - y))
    if a > limit then return limit elseif a < -limit then return -limit end
    return a
end

local function PutCell(pool, a, c, x, y, k, scale, alpha, rot, blend)
    local w, h = c.w * scale, c.h * scale
    pool:Put(a.path, x * k, y * k, w * k, h * k, 1, 1, 1, alpha, c, rot, blend)
end

--- Drehung eines Hammerarms (Front nach unten = 0, gegen den Uhrzeigersinn, links). sw = b.swing[id] oder nil,
--- t = Bosszeit. Vorwarnung: weich nach außen heben; Einschlag: in slamTime zur Mitte, in back zurück auf 0.
function BV.ArmAngle(sw, t, C)
    if not sw then return 0 end
    local age = t - sw.t0
    if age < 0 then return 0 end
    if age < sw.warn then
        local u = age / sw.warn
        return -C.lift * u * u * (3 - 2 * u)
    end
    local s = age - sw.warn
    if s < C.slamTime then return -C.lift + (C.lift + C.slam) * (s / C.slamTime) end
    s = s - C.slamTime
    if s < C.back then return C.slam * (1 - s / C.back) end
    return 0
end

--- Pylonenzustand: "active" | "overload" (Regeneration läuft) | "destroyed"; zweiter Wert = Fortschritt 0…1.
function BV.PylonCell(b, id, regenTime)
    if PartAlive(b, id) then return "active", 1 end
    local at = b.regenAt and b.regenAt[id]
    if at and b.state == "fight" then
        local left = at - b.pt
        return "overload", regenTime and regenTime > 0 and max(0, min(1, 1 - left / regenTime)) or 0
    end
    return "destroyed", 0
end

--- Kuppel: sichtbar, solange ein Pylon der Kuppel steht (nicht in der Sequenz). Rückgabe: Alpha-Faktor 0…1.
function BV.DomeAlpha(b, t, C)
    local dome = b.def.dome
    if not dome or b.state == "dying" then return 0 end
    local n = 0
    for _, id in ipairs(dome.pylons) do if PartAlive(b, id) then n = n + 1 end end
    if n == 0 then return 0 end
    if n == 1 then return 0.55 + 0.45 * (0.5 + 0.5 * sin(t * C.flickerHz * 2 * math.pi)) end
    return 1
end

local function RegenTimeOf(b, diff)
    local ph = b.def.phases[b.phase]
    local rg = ph and ph.regen
    if not rg then return nil end
    if type(rg.time) == "table" then return rg.time[diff] or rg.time.normal end
    return rg.time
end

function BV:DrawHulgrath(pools, st, alpha, k, b, bx, by, fade, t)
    local C, M = CFG().boss2, Media()
    local fl = CFG().enemy_flash
    local ch = M.Get(C.chassis)
    pools.back:Put(ch.path, (bx + ch.ox) * k, (by + ch.oy) * k, ch.w * k, ch.h * k, 1, 1, 1, fade)
    -- Hammerarme (Ankerpunkte)
    local arm = M.Get(C.arm)
    local bt = b.t - (1 - alpha) * STEP
    for id, an in pairs(b.def.anchors or {}) do
        local right = an.x > 0
        local ang = BV.ArmAngle(b.swing and b.swing[id], bt, C)
        if right then ang = -ang end
        local ox, oy = C.armCenter[1], C.armCenter[2]
        local px, py = bx + an.x, by + an.y
        local cx = px + ox * cos(ang) - oy * sin(ang)
        local cy = py + ox * sin(ang) + oy * cos(ang)
        local cell = right and BV.MIRROR or nil
        pools.bossCannons:Put(arm.path, cx * k, cy * k, arm.w * k, arm.h * k, 1, 1, 1, fade, cell, ang)
    end
    -- Pylonen und Kern
    local py, co = M.Get(C.pylon), M.Get(C.core)
    local rt = RegenTimeOf(b, st.comp.diff)
    for id, pd in pairs(b.def.parts) do
        local alive, e = PartAlive(b, id)
        local x, y = bx + pd.x, by + pd.y
        if pd.asset == py.id then
            if not (pd.skip and pd.skip[st.comp.diff]) then
                local name, prog = BV.PylonCell(b, id, rt)
                local cell = py.cells[name]
                local a = fade
                if name == "overload" then a = fade * (C.regenAlpha[1] + (C.regenAlpha[2] - C.regenAlpha[1]) * prog) end
                local cy = y + C.pylonCellDy
                if name == "overload" then
                    PutCell(pools.bossCore, py, py.cells.destroyed, x, cy, k, 1, fade)
                end
                PutCell(pools.bossCore, py, cell, x, cy, k, 1, a)
                if alive and e.hitFlash > 0 then
                    PutCell(pools.backFlash, py, cell, x, cy, k, 1, fl.alpha * min(1, e.hitFlash / fl.time), nil, "ADD")
                end
            end
        elseif pd.asset == co.id then
            local cell = co.cells[BV.CoreCell(b, id)]
            PutCell(pools.bossCore, co, cell, x, y, k, 1, fade)
            if alive and e.hitFlash > 0 then
                PutCell(pools.backFlash, co, cell, x, y, k, 1, fl.alpha * min(1, e.hitFlash / fl.time), nil, "ADD")
            end
        end
    end
    -- Kuppel um den Kern
    local da = BV.DomeAlpha(b, t, C)
    if da > 0 then
        local sh, cp = M.Get(C.shield), b.def.parts[b.def.dome.part]
        pools.bossDamage:Put(sh.path, (bx + cp.x) * k, (by + cp.y) * k, sh.w * k, sh.h * k, 1, 1, 1,
            C.shieldAlpha * da * fade, nil, nil, "ADD")
    end
end

--- Kristallzustand (7.4): "charged" (Angriff in chargeLead s oder Vorwarnung) | "idle" | "broken".
function BV.CrystalCell(b, id, lead)
    if not PartAlive(b, id) then return "broken" end
    if b.state == "fight" and not b.phased then
        local ph = b.def.phases[b.phase]
        for i, a in ipairs(ph and ph.attacks or {}) do
            local s = b.atk and b.atk[i]
            if a.from == id and s and s.next and (s.warned or s.next - b.pt <= lead) then return "charged" end
        end
    end
    return "idle"
end

--- Augenzustand (7.4): "destroyed" | "open" | "charged" | "closed".
function BV.EyeCell(b, id)
    if not PartAlive(b, id) then return "destroyed" end
    local w = A.AFA_Boss.WindowState(b)
    if w == "open" and not b.phased then return "open" end
    if w == "charged" then return "charged" end
    return "closed"
end

--- Teleport-Marke (7.4): Größe und Alpha während der Marke. Rückgabe: size (WE), alpha oder nil ohne Marke.
function BV.TeleportMark(b, C)
    if not b.rl or b.rl == 0 then return nil end
    local u = 1
    if b.rl == 1 and (b.rlWarn or 0) > 0 then u = min(1, (b.rlT or 0) / b.rlWarn) end
    return C.tpSize * (C.tpStart + (1 - C.tpStart) * u), C.tpAlpha[1] + (C.tpAlpha[2] - C.tpAlpha[1]) * u
end

function BV:DrawXalithar(pools, st, alpha, k, b, bx, by, fade, t)
    local C, M = CFG().boss3, Media()
    local fl = CFG().enemy_flash
    if b.phased then fade = fade * (b.fade or 1) end
    -- Teleport-Marke am Ziel (bleibt sichtbar, während der Boss ausblendet)
    local size, ta = BV.TeleportMark(b, C)
    if size then
        local vx, c = M.Get(C.tpAsset), C.tpTint
        pools.bossDamage:Put(vx.path, b.rlX * k, b.rlY * k, size * k, size * k, c[1], c[2], c[3], ta, nil,
            (b.rlT or 0) * C.tpSpin, "ADD")
    end
    if fade <= 0 then return end
    local ring, body = M.Get(C.ring), M.Get(C.body)
    pools.back:Put(ring.path, bx * k, by * k, C.ringSize * k, C.ringSize * k, 1, 1, 1, C.ringAlpha * fade, nil,
        (t * C.ringSpin) % (2 * math.pi))
    pools.back:Put(body.path, (bx + body.ox) * k, (by + body.oy) * k, body.w * k, body.h * k, 1, 1, 1, fade)
    local cr, ey = M.Get(C.crystal), M.Get(C.eye)
    local Boss = A.AFA_Boss
    for id, pd in pairs(b.def.parts) do
        if not (pd.skip and pd.skip[st.comp.diff]) then
            local alive, e = PartAlive(b, id)
            local ox, oy, ang = Boss.PartOffset(b, id)
            local x, y = bx + ox, by + oy
            if pd.asset == cr.id then
                local name = BV.CrystalCell(b, id, C.chargeLead)
                local cell = cr.cells[name]
                local rot = ang and -ang or nil
                PutCell(pools.bossCore, cr, cell, x, y, k, 1, name == "broken" and fade * C.brokenAlpha or fade, rot)
                if alive and e.hitFlash > 0 then
                    PutCell(pools.backFlash, cr, cell, x, y, k, 1, fl.alpha * min(1, e.hitFlash / fl.time), rot, "ADD")
                end
            elseif pd.asset == ey.id then
                local cell = ey.cells[BV.EyeCell(b, id)]
                PutCell(pools.bossCore, ey, cell, x, y, k, 1, fade)
                if alive and e.hitFlash > 0 then
                    PutCell(pools.backFlash, ey, cell, x, y, k, 1, fl.alpha * min(1, e.hitFlash / fl.time), nil, "ADD")
                end
            end
        end
    end
end

--- Torzustand (8.4): "closed" | "open" (b.open) | "destroyed".
function BV.GateCell(b, id)
    if not PartAlive(b, id) then return "destroyed" end
    local until_ = b.open and b.open[id]
    if until_ and b.state == "fight" and b.t < until_ then return "open" end
    return "closed"
end

--- Wrack-Overlay sichtbar? (8.4: ab def.wreck.from und in der Zerstörungssequenz)
function BV.ShowWreck(b)
    if not b.def.wreck then return false end
    if b.state == "dying" then return true end
    return b.state == "fight" and b.phase >= b.def.wreck.from
end

local function Flash(pools, a, cell, x, y, k, e, rot)
    local fl = CFG().enemy_flash
    if e and e.hitFlash > 0 then
        PutCell(pools.backFlash, a, cell, x, y, k, 1, fl.alpha * min(1, e.hitFlash / fl.time), rot, "ADD")
    end
end

function BV:DrawArgorok(pools, st, alpha, k, b, bx, by, fade, dt)
    local C, M = CFG().boss4, Media()
    local fo = M.Get(C.fortress)
    pools.back:Put(fo.path, (bx + fo.ox) * k, (by + fo.oy) * k, fo.w * k, fo.h * k, 1, 1, 1, fade)
    if BV.ShowWreck(b) then
        local wr = M.Get(C.wreck)
        pools.bossDamage:Put(wr.path, (bx + wr.ox) * k, (by + wr.oy) * k, wr.w * k, wr.h * k, 1, 1, 1, fade)
    end
    local mo, ga, ca, co = M.Get(C.mortar), M.Get(C.gate), M.Get(C.cannon), M.Get(C.core)
    local Lz = A.AFA_Lasers
    for id, pd in pairs(b.def.parts) do
        local alive, e = PartAlive(b, id)
        local x, y = bx + pd.x, by + pd.y
        if pd.asset == mo.id then
            local cell = mo.cells[alive and "intact" or "destroyed"]
            if pd.mirror then cell = Mirror(cell) end
            PutCell(pools.bossCore, mo, cell, x, y, k, 1, fade)
            if alive then Flash(pools, mo, cell, x, y, k, e) end
        elseif pd.asset == ga.id then
            local cell = ga.cells[BV.GateCell(b, id)]
            PutCell(pools.bossCore, ga, cell, x, y, k, 1, fade)
            if alive then Flash(pools, ga, cell, x, y, k, e) end
        elseif pd.asset == ca.id then
            local l = alive and Lz.Of(st.lasers, e)
            local ang = self.aim[id] or 0
            if l then ang = l.a else ang = ang * (1 - min(1, dt * C.aimRate)) end
            self.aim[id] = ang
            local ox, oy = ca.ox, ca.oy                    -- Mitte relativ zum Drehpunkt (Media), mit drehen
            local cx = x + ox * cos(ang) - oy * sin(ang)
            local cy = y + ox * sin(ang) + oy * cos(ang)
            pools.bossCannons:Put(ca.path, cx * k, cy * k, ca.w * k, ca.h * k, 1, 1, 1,
                alive and fade or fade * 0.55, nil, ang)
            if alive and e.hitFlash > 0 then
                local fl = CFG().enemy_flash
                pools.backFlash:Put(ca.path, cx * k, cy * k, ca.w * k, ca.h * k, 1, 1, 1,
                    fl.alpha * min(1, e.hitFlash / fl.time), nil, ang, "ADD")
            end
        elseif pd.asset == co.id then
            local cell = co.cells[BV.CoreCell(b, id)]
            PutCell(pools.bossCore, co, cell, x, y, k, 1, fade)
            if alive then Flash(pools, co, cell, x, y, k, e) end
        end
    end
end

--- Plattenzelle (9.4): "intact" | "damaged" (< 50 % LP) | "destroyed".
function BV.ArmorCell(b, id)
    local alive, e = PartAlive(b, id)
    if not alive then return "destroyed" end
    return e.hp < e.maxHp * 0.5 and "damaged" or "intact"
end

--- Winkel der Lanzen (9.4): je laufendem Laser des Ankers einer; ohne Laser einer, geglättet zurück auf 0.
--- Rückgabe: Anzahl n, Winkel in out[1..n].
function BV:LanceAngles(st, owner, dt, rate, out)
    local n = 0
    local lz = st.lasers
    for i = 1, (owner and lz and lz.n or 0) do
        local l = lz.active[i]
        if l.owner == owner and l.gen == owner.gen then n = n + 1; out[n] = l.a end
    end
    if n == 0 then
        local a = (self.aim.lance or 0) * (1 - min(1, dt * rate))
        n, out[1] = 1, a
    end
    self.aim.lance = out[1]
    for i = n + 1, #out do out[i] = nil end
    return n
end

local lanceOut = {}
function BV:DrawMothership(pools, st, alpha, k, b, bx, by, fade, dt, t)
    local C, M = CFG().boss5, Media()
    local hu = M.Get(C.hull)
    pools.back:Put(hu.path, (bx + hu.ox) * k, (by + hu.oy) * k, hu.w * k, hu.h * k, 1, 1, 1, fade)
    if BV.ShowWreck(b) then
        local bu = M.Get(C.burning)
        pools.bossDamage:Put(bu.path, (bx + bu.ox) * k, (by + bu.oy) * k, bu.w * k, bu.h * k, 1, 1, 1, fade)
    end
    local ar, ba, sg, hg, re = M.Get(C.armor), M.Get(C.battery), M.Get(C.shieldgen), M.Get(C.hangar), M.Get(C.reactor)
    for id, pd in pairs(b.def.parts) do
        local alive, e = PartAlive(b, id)
        local x, y = bx + pd.x, by + pd.y
        local a, cell
        if pd.asset == ar.id then
            a, cell = ar, ar.cells[BV.ArmorCell(b, id)]
            if pd.mirror then cell = Mirror(cell) end
        elseif pd.asset == ba.id then
            a, cell = ba, ba.cells[alive and "intact" or "destroyed"]
        elseif pd.asset == sg.id then
            a, cell = sg, sg.cells[alive and "active" or "destroyed"]
        elseif pd.asset == hg.id then
            a, cell = hg, hg.cells[BV.GateCell(b, id)]
        elseif pd.asset == re.id then
            a, cell = re, re.cells[BV.CoreCell(b, id)]
        end
        if a then
            PutCell(pools.bossCore, a, cell, x, y, k, 1, fade)
            if alive then Flash(pools, a, cell, x, y, k, e) end
        end
    end
    -- Teufelslanze(n) am Anker
    local an = b.def.anchors and b.def.anchors.lance
    if an then
        local la = M.Get(C.lance)
        local n = self:LanceAngles(st, b.anchorObj and b.anchorObj.lance, dt, C.aimRate, lanceOut)
        local px, py = bx + an.x, by + an.y
        for i = 1, n do
            local ang = lanceOut[i]
            local ox, oy = la.ox, la.oy
            local cx = px + ox * cos(ang) - oy * sin(ang)
            local cy = py + ox * sin(ang) + oy * cos(ang)
            pools.bossCannons:Put(la.path, cx * k, cy * k, la.w * k, la.h * k, 1, 1, 1, fade, nil, ang)
        end
    end
    -- Kuppel über dem Reaktor (wie Hulgrath)
    local da = BV.DomeAlpha(b, t, C)
    if da > 0 then
        local sh, cp, c = M.Get(C.dome), b.def.parts[b.def.dome.part], C.domeTint
        pools.bossDamage:Put(sh.path, (bx + cp.x) * k, (by + cp.y) * k, C.domeSize * k, C.domeSize * k, c[1], c[2], c[3],
            C.domeAlpha * da * fade, sh.cells.active, nil, "ADD")
    end
end

--- Sichtbare Länge eines Strahls ab (x0, y0) in Richtung (dx, dy) bis zum Feldrand (höchstens len).
function BV.ClipLength(x0, y0, dx, dy, len, W, H)
    local t = len
    if dx > 1e-6 then t = min(t, (W - x0) / dx) elseif dx < -1e-6 then t = min(t, -x0 / dx) end
    if dy < -1e-6 then t = min(t, -y0 / dy) elseif dy > 1e-6 then t = min(t, (H - y0) / dy) end
    return max(0, t)
end

--- Vorwarnlinie (Alpha, r, g, b) zum Zeitpunkt u = t / warn (wie Warnzonen: Bernstein, im letzten Viertel Rot).
function BV.LaserWarnLook(u, t, C)
    local a = C.warnAlpha[1] + (C.warnAlpha[2] - C.warnAlpha[1]) * min(1, u)
    a = a * (0.75 + 0.25 * sin(t * C.warnHz * 2 * math.pi))
    if u >= 0.75 then return a, 1, 0.25, 0.1 end
    return a, 1, 0.75, 0.2
end

--- Laser zeichnen (pool = lasers).
function BV:DrawLasers(pool, st, alpha, k)
    pool:Begin()
    local lz = st.lasers
    if lz and lz.n > 0 then
        local C, M, R = CFG().laser, Media(), st.R
        local la, wa = M.Get(C.asset), M.Get(C.warnAsset)
        local t = st.time - (1 - alpha) * STEP
        local Lz = A.AFA_Lasers
        for i = 1, lz.n do
            local l = lz.active[i]
            local x0, y0 = Lz.Segment(l)
            local dx, dy = sin(l.a), -cos(l.a)
            local len = BV.ClipLength(x0, y0, dx, dy, l.length, R.fieldW, R.fieldH)
            if len > 0 then
                local mx, my = x0 + dx * len / 2, y0 + dy * len / 2
                if not l.firing then
                    local a, r, g, b = BV.LaserWarnLook(l.t / l.warn, t, C)
                    pool:Put(wa.path, mx * k, my * k, C.warnWidth * k, len * k, r, g, b, a, nil, l.a, "ADD")
                else
                    local s = l.width / C.visible * (1 + C.pulse * sin(t * C.pulseHz * 2 * math.pi))
                    local cs, cm, ce = la.cells.cap_start, la.cells.middle_tile, la.cells.cap_end
                    local w, cap = cs.w * s, cs.h * s
                    local mid = len - cap - (len >= l.length - 1e-6 and ce.h * s or 0)
                    local cx, cy = x0 + dx * cap / 2, y0 + dy * cap / 2
                    pool:Put(la.path, cx * k, cy * k, w * k, cap * k, 1, 1, 1, C.alpha, cs, l.a, "ADD")
                    if mid > 0 then
                        local d = cap + mid / 2
                        pool:Put(la.path, (x0 + dx * d) * k, (y0 + dy * d) * k, w * k, mid * k, 1, 1, 1, C.alpha, cm,
                            l.a, "ADD")
                    end
                    if len >= l.length - 1e-6 then
                        local d = len - ce.h * s / 2
                        pool:Put(la.path, (x0 + dx * d) * k, (y0 + dy * d) * k, w * k, ce.h * s * k, 1, 1, 1, C.alpha,
                            ce, l.a, "ADD")
                    end
                end
            end
        end
    end
    pool:End()
end

--- Boss zeichnen. pools: back, bossCore, bossCannons, bossDamage, backFlash.
function BV:DrawBoss(pools, st, alpha, k)
    local b = st.boss
    if not b then self.boss = nil; return end
    local C, M = CFG().boss, Media()
    if st ~= self.st then self:Reset(); self.st = st end
    local t = st.time - (1 - alpha) * STEP
    local dt = self.t and max(0, t - self.t) or 0
    self.t = t
    if b ~= self.boss then self.boss = b; self.aim = {} end

    local bx, by = Lerp(b.px, b.x, alpha), Lerp(b.py, b.y, alpha)
    local fade = 1
    if b.state == "dying" then fade = max(0, min(1, b.dying / C.fadeOut)) end
    local fl = CFG().enemy_flash
    if b.def.asset == M.Get(CFG().boss2.chassis).id then
        return self:DrawHulgrath(pools, st, alpha, k, b, bx, by, fade, t)
    end
    if b.def.asset == M.Get(CFG().boss3.body).id then
        return self:DrawXalithar(pools, st, alpha, k, b, bx, by, fade, t)
    end
    if b.def.asset == M.Get(CFG().boss4.fortress).id then
        return self:DrawArgorok(pools, st, alpha, k, b, bx, by, fade, dt)
    end
    if b.def.asset == M.Get(CFG().boss5.hull).id then
        return self:DrawMothership(pools, st, alpha, k, b, bx, by, fade, dt, t)
    end

    -- Rumpf (Pivot = Bossursprung)
    local hull = M.Get(C.hull)
    pools.back:Put(hull.path, (bx + hull.ox) * k, (by + hull.oy) * k, hull.w * k, hull.h * k, 1, 1, 1, fade)
    if BV.ShowDamage(b, C) then
        local d = M.Get(C.damage)
        pools.bossDamage:Put(d.path, (bx + d.ox) * k, (by + d.oy) * k, d.w * k, d.h * k, 1, 1, 1, fade)
    end

    local p = st.player
    local plx, ply = Lerp(p.px, p.x, alpha), Lerp(p.py, p.y, alpha)
    local ca, co = M.Get(C.cannon), M.Get(C.core)
    local smooth = min(1, dt * C.aimRate)
    for id, pd in pairs(b.def.parts) do
        local alive, e = PartAlive(b, id)
        local x, y = bx + pd.x, by + pd.y
        if pd.asset == ca.id then
            local cell = ca.cells[alive and "intact" or "destroyed"]
            if pd.mirror then cell = Mirror(cell) end
            local ang = self.aim[id]
            if alive and not p.dead then
                local goal = BV.AimAngle(plx, ply, x, y, C.aimLimit)
                ang = ang and (ang + (goal - ang) * smooth) or goal
            end
            ang = ang or 0
            self.aim[id] = ang
            -- Zelle um den Komponenten-Pivot drehen: Mitte liegt pivot (0, +oy) über dem Drehpunkt (B3-11)
            local ox, oy = C.cannonPivot[1], C.cannonPivot[2]
            local cx = x + ox * cos(ang) - oy * sin(ang)
            local cy = y + ox * sin(ang) + oy * cos(ang)
            PutCell(pools.bossCannons, ca, cell, cx, cy, k, 1, fade, ang)
            if alive and e.hitFlash > 0 then
                PutCell(pools.backFlash, ca, cell, cx, cy, k, 1, fl.alpha * min(1, e.hitFlash / fl.time), ang, "ADD")
            end
        elseif pd.asset == co.id then
            local cell = co.cells[BV.CoreCell(b, id)]
            PutCell(pools.bossCore, co, cell, x, y, k, 1, fade)
            if alive and e.hitFlash > 0 then
                PutCell(pools.backFlash, co, cell, x, y, k, 1, fl.alpha * min(1, e.hitFlash / fl.time), nil, "ADD")
            end
        end
    end
end

--- Asteroidenzelle (fest je Hindernis, beschädigt unter 50 % LP).
function BV.ObstacleCell(o)
    local name = AST_CELLS[(o.seq - 1) % #AST_CELLS + 1]
    if not o.indestructible and o.hp < o.maxHp * 0.5 then name = name .. "_dmg" end
    return name
end

--- Helligkeit eines Mauerabschnitts (8.2, E-8-2): voll bis 50 % LP, darunter C.wallDamaged.
function BV.WallShade(o, C)
    if o.hp < o.maxHp * 0.5 then return C.wallDamaged end
    return 1
end

--- Hindernisse zeichnen (pool = obstacles, Blitz in backFlash). Ruinen ohne Blitz: unzerstörbar, kein Schaden.
function BV:DrawObstacles(pool, flash, st, alpha, k)
    local C = CFG().obstacles
    local t = st.time - (1 - alpha) * STEP
    local oa = st.obstacles.active
    for i = 1, st.obstacles.n do
        local o = oa[i]
        local a = Media().ById(o.def.asset)
        if a and o.def.wall then                            -- Mauerabschnitt (8.2): gedreht, beschädigt abgedunkelt
            local c, s = a.cells[o.def.cell], o.def.scale or 1
            local x, y = Lerp(o.px, o.x, alpha), Lerp(o.py, o.y, alpha)
            local sh = BV.WallShade(o, C)
            pool:Put(a.path, x * k, y * k, c.w * s * k, c.h * s * k, sh, sh, sh, 1, c, o.def.rot or 0)
            local age = st.time - o.hitT
            if o.hitT >= 0 and age < C.flash then
                PutCell(flash, a, c, x, y, k, s, C.flashAlpha * (1 - age / C.flash), o.def.rot or 0, "ADD")
            end
        elseif a and o.def.cell then                        -- Ruine (7.1): feste Zelle, Maßstab 1, keine Drehung
            PutCell(pool, a, a.cells[o.def.cell], Lerp(o.px, o.x, alpha), Lerp(o.py, o.y, alpha), k, 1, 1, 0)
        elseif a then
            local cell = a.cells[BV.ObstacleCell(o)]
            local scale = o.r / C.hitRatio / C.cellRadius      -- Sichtradius / sichtbarer Radius der Zelle
            local spin = (o.seq % 2 == 0 and 1 or -1) * C.spin
            local rot = (o.seq * C.turn + t * spin) % (2 * math.pi)
            local x, y = Lerp(o.px, o.x, alpha), Lerp(o.py, o.y, alpha)
            PutCell(pool, a, cell, x, y, k, scale, 1, rot)
            local age = st.time - o.hitT
            if o.hitT >= 0 and age < C.flash then
                PutCell(flash, a, cell, x, y, k, scale, C.flashAlpha * (1 - age / C.flash), rot, "ADD")
            end
        end
    end
end

--- Alles im Hintergrund-Ebenen-Frame: Hindernisse, Boss.
function BV:Draw(pools, st, alpha, k)
    pools.obstacles:Begin(); pools.back:Begin(); pools.bossCore:Begin(); pools.bossCannons:Begin()
    pools.bossDamage:Begin(); pools.backFlash:Begin()
    self:DrawObstacles(pools.obstacles, pools.backFlash, st, alpha, k)
    self:DrawBoss(pools, st, alpha, k)
    pools.obstacles:End(); pools.back:End(); pools.bossCore:End(); pools.bossCannons:End()
    pools.bossDamage:End(); pools.backFlash:End()
end

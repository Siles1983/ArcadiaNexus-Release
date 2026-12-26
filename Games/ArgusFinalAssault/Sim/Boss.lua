local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Boss Engine (Phase 4K.3)
    Games/ArgusFinalAssault/Sim/Boss.lua

    Umsetzungsvertrag §7.6, GDD §8.2. Ein Boss besteht aus einem Grundkörper (Kreise `body` für Schiff ↔ Boss) und
    Komponenten (`parts`). Jede Komponente ist ein gepooltes Gegnerobjekt (Enemies.SpawnPart, `bossPart = true`):
    Raster, Strahlen, Lichtwelle und Spielerbolzen wirken ohne Sonderweg; versiegelte Komponenten (`sealed`) nehmen
    keinen Schaden (Funken). Der Boss setzt Position, Versiegelung und Angriffe; Enemies.Update überspringt sie.

    Bossdaten (Data/Bosses.lua):
        kind = "boss" | "vanguard"     boss: Einflug, Bosskampf (inBoss, Bossbonus); vanguard: Überflug ohne Bosskampf
        enter = { from, to, speed }    Einflug (boss), versiegelt, ohne Angriffe
        pass = { y, speed, margin }    Überflug (vanguard): von links nach rechts und zurück, bis `defeat` erfüllt ist,
                                       dann bis aus dem Feld (E-4K-2)
        body = { { x, y, r } }         Körperkreise relativ zum Ursprung (+y oben)
        parts = { id = { x, y, r, hp } }  hp × Difficulty.hp
        defeat = { ids }               besiegt, wenn alle zerstört sind
        phases = { { id, vulnerable = { ids }, attacks = { { from, pattern, start, every, at, telegraph } },
                     move = { kind = "sway", amp, period } | nil,
                     exit = { allDestroyed = { ids } } | { hpBelow, part } | { time },
                     skip = { easy = true }, rebuild = { diff, part, hpBelow, to, respawn = { ids } } } }
        death = s                      Zerstörungssequenz ohne Gefahr (boss)
    Phasenwechsel: Druckring (alle Gegnerprojektile weg, laufende Boss-Salven enden), switchInvuln s alles versiegelt,
    danach neue Muster. Angriffsvorbereitung: telegraph = Mindestdauer; tatsächlich max(telegraph, Reaktionsfenster).
    Ein Phasenende ohne folgende (nicht übersprungene) Phase gilt nicht – die Phase läuft bis `defeat`.
    Geisterlauf (E-4K-4, st.ghost): nach R.ghostPhaseTime s wird die Exit-Bedingung erzwungen; Überflug nach zwei
    Durchgängen.

    Phase 6.5 (Hulgrath, E-6-3):
        parts[id].skip = { easy = true }   Komponente fehlt auf dieser Schwierigkeit (auch bei Neuaufbau/Regeneration)
        anchors = { id = { x, y } }        Ankerpunkte ohne LP (z. B. Hammerarme) als Angriffsursprung `from`
        rewardSpawns = n                   Belohnungsbudget der Beschwörungen (GDD §10.1): die ersten n beschworenen
                                           Gegner sind belohnt, danach 0 Punkte/Drops
        phases[i].regen = { parts = { ids }, time = s | { easy, normal, hard } }
                                           zerstörte Komponente der Liste baut sich nach time s neu auf, solange noch
                                           eine der Liste steht (zählt als Regeneration: b.regens, st.bossRegens);
                                           ihre Angriffe setzen frühestens enterFireDelay s danach im alten Takt ein,
                                           verpasste werden nicht nachgeholt (Audit 1.3.0, N-037)
        phases[i].exits = { { hpBelow, part | allDestroyed | time, to = id, respawn = { ids } } }
                                           der Reihe nach geprüft (nach `exit`): Wechsel zur Phase `to`, vorher werden
                                           `respawn` neu aufgebaut (keine Regeneration). Ziel übersprungen → Eintrag gilt nicht.
        Angriff { zone = { r, damage } }   Warnzone an der Spielerposition (Sim/Zones.lua), angelegt bei der
                                           Vorwarnung (telegraph Pflicht), schlägt beim Angriffszeitpunkt ein;
                                           b.swing[from] = { t0, warn } für die Darstellung (Hammer)
        Angriff { summon = { enemy, path, formation } }  beschwört über einen Portaleffekt (EV.PORTAL a = 2) am Ursprung
        Angriff skip = { easy = true }     Angriff fehlt auf dieser Schwierigkeit
    Phasenwechsel und Bossende räumen auch offene Warnzonen. Geisterlauf mit `exits`: erzwungen wird der erste Eintrag
    ohne `time` (sonst die Niederlage), spätestens nach der halben kürzesten Zeitbedingung.

    Phase 7.4 (Xal'ithar, E-7-3/E-7-4/E-7-5):
        orbit = { r, speed }               Kreisbahn um den Ursprung (speed Grad/s im Uhrzeigersinn, 0 = oben);
        parts[id].orbit = true             Komponente auf der Bahn; die auf dieser Schwierigkeit vorhandenen verteilen
                                           sich gleichmäßig (Reihenfolge der ids), Winkel b.orbitA + 2π·(i−1)/n
        bar = { ids }                      Boss-LP-Balken aus diesen Komponenten statt aus `vulnerable`
        phases[i].spawn = { ids }          neuer Satz beim Eintritt in die Phase (fehlende werden neu aufgebaut, keine
                                           Regeneration). Endet die Phase (Wechsel oder Sieg) mit einer lebenden, ist
                                           st.partsMissed gesetzt (Mission allPartsEachPhase)
        phases[i].window = { part, first, every, open, warn, charge } | { part, always = true }
                                           Augen-Fenster: `part` ist nur in den Fenstern verwundbar (ab first alle every
                                           s für open s; warn s vorher „aufgeladen“ als Anzeige). Sind alle `spawn`
                                           gefallen, ist es charge s aufgeladen und danach bis zum Phasenende offen
        phases[i].teleport = { every, first, warn, to = { { x, y } } }
                                           Positionswechsel des Bosses mit Zielmarke wie relocate (Mv.Relocate, eine
                                           Umsetzung): Ziel = entferntester Punkt, Marke max(warn, Reaktionsfenster),
                                           0,3 s ausgeblendet (Boss und Komponenten ohne Kollision/Schaden, laufende
                                           Salven enden, keine Angriffe); danach rücken fällige Angriffe auf
                                           Ankunft + enterFireDelay
        Angriff { onTeleport = true }       feuert enterFireDelay s nach jeder Ankunft (statt start/every)
    Ereignisse: EV.BOSS_EYE (a = 1 offen / 0 zu / 2 aufgeladen), EV.TELEPORT (a = 1 Marke / 2 Ausblenden / 0 da).

    Phase 8.4 (Ar'gorok, E-8-5/E-8-6/E-8-7):
        Angriff start/every                Wert oder je Schwierigkeit { easy, normal, hard } (Schwer: Tore doppelt so oft)
        Angriff { laser = { muzzle, length, width, sweep = { from, to }, speed, alternate } }
                                           drehender Laser (Sim/Lasers.lua) ab der Mündung der Komponente: Grad, 0 =
                                           nach unten; speed Grad/s × Difficulty.laser (Leicht 0,7); alternate = jede
                                           zweite Salve von to nach from. Angelegt bei der Vorwarnung (telegraph Pflicht)
        Angriff { laser = { muzzle, length, width, aim = true, limit, duration } }
                                           fester Laserstoß zum Spieler (Richtung bei der Vorwarnung, begrenzt auf ±limit°)
        Angriff { zone = { r, damage, source, count, area = { x0, x1, y0, y1 } } }
                                           count Zonen an zufälligen Punkten der Fläche (Mörser) statt am Spieler
        Beschwörung                        b.open[from] = Bosszeit, bis zu der das Tor offen gezeigt wird (Vorwarnung +
                                           OPEN_HOLD); jede Beschwörung zählt st.summonWaves (Mission partsBeforeSummons)
    Phasenwechsel und Bossende räumen auch die Laser.

    Phase 9.4 (Ewige Verdammnis, E-9-5/E-9-6):
        parts[id].sealedBy = id | { ids }  bleibt versiegelt (Funken), solange eine der genannten Komponenten steht,
                                           auch wenn die Phase sie als verwundbar führt (Panzerplatte → Batterien)
        Ankerpunkte                        sind Angriffsbesitzer (b.anchorObj[id], ohne LP): Muster und Laser vom Anker
                                           (Lanze, Batterie-Reste); Phasenwechsel/Bossende beenden sie wie Komponenten
        exit/exits hpBelow                 Wert oder je Schwierigkeit { easy, normal, hard }
        phases[i].flag = name              Flag beim Eintritt in die Phase (Mission noMatrixDuring)
        Zeitachsenfeld downFlag            Flag beim Beginn der Zerstörungssequenz (Bossende für Missionen; `flag`
                                           fällt erst nach der Sequenz)
]]

local Boss = {}
ArcadiaNexus.AFA_Boss = Boss

local floor, sin, pi = math.floor, math.sin, math.pi
local Col = ArcadiaNexus.AFA_Collision
local En = ArcadiaNexus.AFA_Enemies
local Pat = ArcadiaNexus.AFA_Patterns
local Zn = ArcadiaNexus.AFA_Zones
local Mv = ArcadiaNexus.AFA_Movement
local Lz = ArcadiaNexus.AFA_Lasers
local Pu = ArcadiaNexus.AFA_PowerUps
local rad = math.rad
local atan2 = math.atan2 or math.atan

Boss.SWITCH_INVULN = 1.5          -- ≤ 2 s (GDD §8.2)
Boss.OPEN_HOLD = 0.8              -- Tor bleibt nach der Beschwörung so lange offen (Anzeige, 8.4)

--- Wert oder Tabelle je Schwierigkeit (8.4).
local function PerDiff(v, diff)
    if type(v) == "table" then return v[diff] or v.normal end
    return v
end
Boss.PerDiff = PerDiff

local function Skipped(ph, diff) return ph.skip and ph.skip[diff] and true or false end
Boss.Skipped = Skipped

--- Anzahl der Phasen, die auf dieser Schwierigkeit gespielt werden (Graze-Budget, Validator).
function Boss.PhaseCount(def, diff)
    if not def then return 1 end
    local n = 0
    for _, ph in ipairs(def.phases or {}) do
        if not Skipped(ph, diff) then
            n = n + 1
            if ph.rebuild and ph.rebuild.diff == diff then n = n + 1 end
        end
    end
    return n > 0 and n or 1
end

local function NextPhase(def, i, diff)
    local phases = def.phases
    for k = i + 1, #phases do
        if not Skipped(phases[k], diff) then return k end
    end
end

local function PhaseIndex(def, id)
    for k, ph in ipairs(def.phases) do if ph.id == id then return k end end
end

local function Alive(b, id)
    local c = b.parts[id]
    local e = c and c.e
    return e ~= nil and e.alive and e.gen == c.gen
end
Boss.PartAlive = Alive

--- Belohnte Punkte der Beschwörungen eines Bosses auf dieser Schwierigkeit (Höchstpunktzahl): rewardSpawns × höchster
--- Punktwert der beschworenen Typen, wenn mindestens eine Beschwörung gespielt wird.
function Boss.SummonMaxPoints(data, def, diff)
    local best
    for _, ph in ipairs(def.phases or {}) do
        if not Skipped(ph, diff) then
            for _, a in ipairs(ph.attacks or {}) do
                local en = a.summon and not Skipped(a, diff) and data.Enemies[a.summon.enemy]
                if en and (not best or en.points > best) then best = en.points end
            end
        end
    end
    if not best then return 0 end
    return (def.rewardSpawns or 0) * floor(best * data.Difficulty[diff].points + 0.5)
end

--- Lage einer Komponente relativ zum Ursprung (Kreisbahn 7.4 oder fester Versatz).
local function PartOffset(b, id)
    local slot = b.orbitSlot and b.orbitSlot[id]
    if slot then
        local a = b.orbitA + 2 * pi * (slot - 1) / b.orbitN
        local r = b.def.orbit.r
        return r * sin(a), r * math.cos(a), a
    end
    local pd = b.def.parts[id]
    return pd.x, pd.y, nil
end
Boss.PartOffset = PartOffset

local function SpawnPart(st, b, id)
    local pd = b.def.parts[id]
    local ox, oy = PartOffset(b, id)
    local e = En.SpawnPart(st.enemies, pd, b.x + ox, b.y + oy, st.f.hp)
    if not e then
        st.stats.refusedEnemies = st.stats.refusedEnemies + 1
        b.parts[id] = { e = nil, gen = -1 }
        return
    end
    e.partId = id
    b.parts[id] = { e = e, gen = e.gen }
end

--- Komponenten an die Bossposition setzen (px/py = vorher, zeitsynchrone Kollision).
local function PlaceParts(b)
    local ao = b.anchorObj
    if ao then
        for id, an in pairs(b.def.anchors) do
            local o = ao[id]
            o.px, o.py = o.x, o.y
            o.x, o.y = b.x + an.x, b.y + an.y
        end
    end
    for id, c in pairs(b.parts) do
        local e = c.e
        if e and e.alive and e.gen == c.gen then
            local ox, oy = PartOffset(b, id)
            e.px, e.py = e.x, e.y
            e.x, e.y = b.x + ox, b.y + oy
            e.phased = b.phased and true or false
        end
    end
end

local function Respawn(st, b, list)
    local diff = st.comp.diff
    for _, id in ipairs(list or {}) do
        if not Skipped(b.def.parts[id], diff) and not Alive(b, id) then SpawnPart(st, b, id) end
    end
    PlaceParts(b)
end

--- Augen-Fenster offen? (7.4)
local function WindowOpen(b, w)
    if w.always then return true end
    if b.unlocked then return b.pt >= b.unlockAt end
    if b.pt < (w.first or 0) then return false end
    return (b.pt - (w.first or 0)) % w.every < w.open
end

--- Anzeige des Fensters: "open" | "charged" | "closed" (nil ohne Fenster).
function Boss.WindowState(b)
    local ph = b.def.phases[b.phase]
    local w = ph and ph.window
    if not w then return nil end
    if b.state == "fight" and b.invuln <= 0 and WindowOpen(b, w) then return "open" end
    if b.unlocked then return "charged" end
    if b.state == "fight" and not w.always and w.warn then
        local first = w.first or 0
        local nextOpen = b.pt < first and first or first + (math.floor((b.pt - first) / w.every) + 1) * w.every
        if nextOpen - b.pt <= w.warn then return "charged" end
    end
    return "closed"
end

--- Steht eine Komponente, die id abdeckt (sealedBy, 9.4)?
function Boss.Covered(b, id)
    local by = b.def.parts[id] and b.def.parts[id].sealedBy
    if not by then return false end
    if type(by) == "string" then return Alive(b, by) end
    for _, pid in ipairs(by) do if Alive(b, pid) then return true end end
    return false
end

local function Seal(b, all)
    local ph = b.def.phases[b.phase]
    local open = {}
    if not all and ph then for _, id in ipairs(ph.vulnerable or {}) do open[id] = true end end
    local w = ph and ph.window
    if w and not all then open[w.part] = WindowOpen(b, w) end
    for id, c in pairs(b.parts) do
        local e = c.e
        if e and e.alive and e.gen == c.gen then e.sealed = not open[id] or Boss.Covered(b, id) end
    end
end

local function StopEmitters(st)
    local ep = st.emitters
    for i = ep.n, 1, -1 do
        local o = ep.active[i].owner
        if o and o.bossPart then ep:ReleaseAt(i) end
    end
end

local function ResetAttacks(st, b)
    local ph = b.def.phases[b.phase]
    local f = st.f
    b.atk = {}
    local diff = st.comp.diff
    for k, a in ipairs(ph and ph.attacks or {}) do
        local first = (PerDiff(a.start, diff) or 0) * f.react / 0.75
        if a.onTeleport then first = nil end                 -- erst nach einer Ankunft (Teleport, 7.4)
        local every = PerDiff(a.every, diff)
        b.atk[k] = { next = not Skipped(a, diff) and first or nil, warned = false,
                     every = every and every * f.interval or nil,
                     warn = a.telegraph and math.max(a.telegraph, f.react) or 0 }
    end
end

local function CancelTeleport(b)
    b.tp, b.rl, b.phased, b.fade = nil, 0, false, 1
end

local function EnterPhase(st, b, k, quiet)
    b.phase, b.pt = k, 0
    b.regenAt, b.glide = {}, nil
    b.invuln = quiet and 0 or Boss.SWITCH_INVULN
    b.unlocked, b.unlockAt, b.eyeOpen = false, 0, false
    CancelTeleport(b)
    local ph = b.def.phases[k]
    b.tpNext = ph.teleport and (ph.teleport.first or ph.teleport.every) or nil
    if ph.spawn and not quiet then Respawn(st, b, ph.spawn) end
    ResetAttacks(st, b)
    Seal(b, b.invuln > 0)
    st.emit(st.EV.BOSS_PHASE, k, 0, b.x, b.y)
    if ph.flag and ArcadiaNexus.AFA_Waves.SetFlag(st.waves, ph.flag) then st.emit(st.EV.FLAG, 0, 0) end
end

--- Mission allPartsEachPhase (7.4): endet die Phase mit einer lebenden spawn-Komponente, ist sie verfehlt.
local function CheckPhaseParts(st, b)
    local ph = b.def.phases[b.phase]
    for _, id in ipairs(ph and ph.spawn or {}) do
        if Alive(b, id) then st.partsMissed, b.partsMissed = true, true end
    end
end

local function Switch(st, b, k)
    CheckPhaseParts(st, b)
    st.clearBullets()
    StopEmitters(st)
    Zn.Clear(st.zones)
    Lz.Clear(st.lasers)
    EnterPhase(st, b, k, false)
end

--- Boss starten (Zeitachsenereignis type = "boss"). Rückgabe: true oder false (schon ein Boss aktiv / unbekannt).
function Boss.Start(st, ev)
    local def = st.data.Bosses and st.data.Bosses[ev.boss]
    if not def or st.boss then
        st.stats.refusedBoss = (st.stats.refusedBoss or 0) + 1
        return false
    end
    local b = { def = def, ev = ev, id = ev.boss, kind = def.kind or "boss", seg = ev.seg or 0,
                parts = {}, phase = 0, pt = 0, t = 0, invuln = 0, atk = {}, passes = 0, dir = 1,
                state = "enter", dying = 0, rebuilt = false, hitsAtStart = st.player.bossHits,
                regenAt = {}, regens = 0, rewardLeft = def.rewardSpawns or 0, swing = {},
                orbitA = 0, orbitN = 0, orbitSlot = nil, teleports = 0, salvo = 0, rl = 0, phased = false, fade = 1 }
    if def.orbit then
        local ids = {}
        for id, pd in pairs(def.parts) do
            if pd.orbit and not Skipped(pd, st.comp.diff) then ids[#ids + 1] = id end
        end
        table.sort(ids)
        b.orbitSlot, b.orbitN = {}, #ids
        for i, id in ipairs(ids) do b.orbitSlot[id] = i end
    end
    if b.kind == "vanguard" then
        local ps = def.pass
        b.x, b.y = -ps.margin, ps.y
        b.state = "fight"
    else
        b.x, b.y = def.enter.from[1], def.enter.from[2]
    end
    b.px, b.py = b.x, b.y
    if def.anchors then                                 -- Ankerpunkte als Angriffsbesitzer (9.4)
        b.anchorObj = {}
        for id, an in pairs(def.anchors) do
            b.anchorObj[id] = { x = b.x + an.x, y = b.y + an.y, px = b.x + an.x, py = b.y + an.y, alive = true,
                                gen = 0, salvo = 0, bossPart = true, anchor = id }
        end
    end
    for id, pd in pairs(def.parts) do
        if pd.sealedBy then b.sealDeps = true end
        if not Skipped(pd, st.comp.diff) then SpawnPart(st, b, id) end
    end
    st.boss = b
    st.emit(st.EV.BOSS_START, ev.idx or 0, 0, b.x, b.y)
    local first = NextPhase(def, 0, st.comp.diff)
    EnterPhase(st, b, first, true)
    if b.state == "enter" then Seal(b, true) end
    return true
end

local function Defeated(b)
    for _, id in ipairs(b.def.defeat) do
        if Alive(b, id) then return false end
    end
    return true
end

local function RemoveParts(st, b)
    for _, c in pairs(b.parts) do
        local e = c.e
        if e and e.alive and e.gen == c.gen then st.removeEnemy(e) end
    end
end

local function Finish(st, b)
    RemoveParts(st, b)
    for _, o in pairs(b.anchorObj or {}) do o.alive = false end
    st.boss = nil
    st.player.bossDown = nil
    if b.kind == "boss" then st.bossesDown = st.bossesDown + 1 end
    if b.ev.flag then ArcadiaNexus.AFA_Waves.SetFlag(st.waves, b.ev.flag) end
end

local function BeginDefeat(st, b)
    CheckPhaseParts(st, b)
    CancelTeleport(b)
    PlaceParts(b)
    st.inBoss = false
    Pu.SetBoss(st.pu, false)
    st.clearBullets()
    StopEmitters(st)
    Zn.Clear(st.zones)
    Lz.Clear(st.lasers)
    Seal(b, true)
    st.emit(st.EV.BOSS_DOWN, 0, 0, b.x, b.y)
    if b.ev.downFlag and ArcadiaNexus.AFA_Waves.SetFlag(st.waves, b.ev.downFlag) then st.emit(st.EV.FLAG, 0, 0) end
    if b.kind == "boss" then
        st.bossHitsList[#st.bossHitsList + 1] = st.player.bossHits - b.hitsAtStart
        b.state, b.dying = "dying", b.def.death or 2.0
        st.player.bossDown = true          -- §7.6: Ab hier ist der Boss besiegt, nichts schadet dem Schiff mehr (N-036)
    else
        b.state = "leaving"
    end
end

local function DestroyPart(st, b, id)
    local c = b.parts[id]
    if c and c.e and c.e.alive and c.e.gen == c.gen then
        c.e.sealed = false
        En.Damage(c.e, c.e.hp)
        st.onKill(c.e)
    end
end

local function ForceExit(st, b, ex)
    if ex.allDestroyed then
        for _, id in ipairs(ex.allDestroyed) do DestroyPart(st, b, id) end
    elseif ex.hpBelow then
        local c = b.parts[ex.part]
        local hb = PerDiff(ex.hpBelow, st.comp.diff)
        if c and c.e and c.e.alive then c.e.hp = math.max(1, floor(c.e.maxHp * hb) - 1) end
    elseif ex.time then
        b.pt = ex.time
    end
end

--- Ziel eines exits-Eintrags (Phasenindex) oder nil, wenn unbekannt oder auf dieser Schwierigkeit übersprungen.
local function ExitTarget(def, ex, diff)
    local k = PhaseIndex(def, ex.to)
    if k and not Skipped(def.phases[k], diff) then return k end
end

--- Erster erzwingbarer exits-Eintrag (ohne Zeitbedingung, Ziel gespielt).
local function HardExit(def, ph, diff)
    for _, ex in ipairs(ph.exits or {}) do
        if not ex.time and ExitTarget(def, ex, diff) then return ex end
    end
end

--- Geisterlauf: Exit-Bedingung der Phase erzwingen.
local function Force(st, b)
    local def, diff = b.def, st.comp.diff
    local ph = def.phases[b.phase]
    if ph.exits then
        local ex = HardExit(def, ph, diff)
        if ex then return ForceExit(st, b, ex) end
        for _, id in ipairs(def.defeat) do DestroyPart(st, b, id) end
        return
    end
    local nxt = NextPhase(def, b.phase, diff)
    local ex = ph.exit
    if not nxt or not ex then
        for _, id in ipairs(def.defeat) do DestroyPart(st, b, id) end
    else
        ForceExit(st, b, ex)
    end
end

--- Dev-Phasensprung (4K.6, nur über E:DevBossPhase für devTouched-Läufe): vorwärts bis zur Phase mit Index k; jede
--- übersprungene Phase erfüllt ihre Exit-Bedingung wie im Geisterlauf, der Wechsel läuft sofort (Druckring, Sperre).
--- Rückgabe: true oder false (kein Bosskampf, Phase ungültig, ausgelassen oder nicht vor uns).
function Boss.DevPhase(st, k)
    local b = st.boss
    if not b or b.kind ~= "boss" or b.state ~= "fight" then return false end
    local def, diff = b.def, st.comp.diff
    local target = def.phases[k]
    if not target or Skipped(target, diff) or k <= b.phase then return false end
    while b.phase < k do
        local ex = HardExit(def, def.phases[b.phase], diff)
        local nxt = ex and ExitTarget(def, ex, diff) or NextPhase(def, b.phase, diff)
        if not nxt or nxt <= b.phase then return false end
        Force(st, b)
        if ex and ex.respawn then Respawn(st, b, ex.respawn) end
        Switch(st, b, nxt)
    end
    return true
end

local function ExitReached(b, ex, diff)
    if ex.allDestroyed then
        for _, id in ipairs(ex.allDestroyed) do if Alive(b, id) then return false end end
        return true
    elseif ex.hpBelow then
        local c = b.parts[ex.part]
        local e = c and c.e
        if not (e and e.alive and e.gen == c.gen) then return true end
        return e.hp < e.maxHp * PerDiff(ex.hpBelow, diff)
    elseif ex.time then
        return b.pt >= ex.time
    end
    return false
end

--- Beschwörung (6.5): Gegner am Ursprung (x, y) über einen Portaleffekt; Pfadanfang wird dorthin verschoben
--- (Formationsplatz { dx, dy, mirror }). Belohnt, solange das Budget rewardSpawns reicht.
local function Summon(st, b, sm, x, y)
    local data, W = st.data, st.R.fieldW
    local s0 = data.Paths[sm.path].start
    local form = sm.formation or { { 0, 0 } }
    st.emit(st.EV.PORTAL, 2, 0, x, y, 30)
    for _, off in ipairs(form) do
        local mirror = off[3] and true or false
        local tx, ty = x + off[1], y + off[2]
        local e = En.Spawn(st.enemies, data, st.comp.progs, st.comp.paths, sm.enemy, sm.path, {
            mirror = mirror, ox = (mirror and W - tx or tx) - s0[1], oy = ty - s0[2], diff = st.f, seg = b.seg,
            reward = b.rewardLeft > 0 })
        if e then
            if e.reward then b.rewardLeft = b.rewardLeft - 1 end
            b.summoned = (b.summoned or 0) + 1
            st.emit(st.EV.SPAWN, 0, 0)
        else
            st.stats.refusedEnemies = st.stats.refusedEnemies + 1
        end
    end
    st.summonWaves = st.summonWaves + 1
end

--- Laser (8.4, E-8-5) bei der Vorwarnung anlegen: drehend (sweep) oder Stoß zum Spieler (aim).
local function StartLaser(st, b, k, a, owner, warn)
    local L = a.laser
    local a0, a1, speed
    if L.sweep then
        a0, a1 = rad(L.sweep.from), rad(L.sweep.to)
        if L.alternate then                                  -- Wechsel je Phase neu (9.4: P4 beginnt gegenläufig)
            local s = b.atk[k]
            if s.flip then a0, a1 = a1, a0 end
            s.flip = not s.flip
        end
        speed = rad(L.speed) * (st.f.laser or 1)
    else
        local p, lim = st.player, rad(L.limit or 70)
        a0 = atan2(p.x - owner.x, -(p.y - owner.y))
        if a0 > lim then a0 = lim elseif a0 < -lim then a0 = -lim end
    end
    local l = Lz.Start(st.lasers, { owner = owner, from = a.from, muzzle = L.muzzle, length = L.length,
                                    width = L.width, warn = warn, a0 = a0, a1 = a1, speed = speed,
                                    dur = L.duration, source = L.source })
    if not l then st.stats.refusedLasers = (st.stats.refusedLasers or 0) + 1 end
end

--- Zonen eines Angriffs (Vorwarnung): an der Spielerposition oder count zufällige Punkte der Fläche area (Mörser).
local function AttackZones(st, b, a, rest)
    local zd = a.zone
    if zd.area then
        local ar, rng = zd.area, st.rng
        for _ = 1, zd.count or 1 do
            st.spawnZone({ x = rng:Range(ar[1], ar[2]), y = rng:Range(ar[3], ar[4]), r = zd.r, warn = rest,
                           damage = zd.damage, source = zd.source })
        end
        return
    end
    local p = st.player
    st.spawnZone({ x = p.x, y = p.y, r = zd.r, warn = rest, damage = zd.damage, source = zd.source })
    b.swing[a.from] = { t0 = b.t, warn = rest > st.f.react and rest or st.f.react, x = p.x, y = p.y }
end

--- Ursprung eines Angriffs: lebende Komponente oder Ankerpunkt. Rückgabe: x, y, Besitzer (Komponente) oder nil.
local function Origin(b, id)
    local c = b.parts[id]
    if c then
        local e = c.e
        if e and e.alive and e.gen == c.gen then return e.x, e.y, e end
        return nil
    end
    local an = b.def.anchors and b.def.anchors[id]
    if an then return b.x + an.x, b.y + an.y, b.anchorObj and b.anchorObj[id] end
end

local function Attacks(st, b)
    if b.phased then return end                             -- ausgeblendet (Teleport): keine Angriffe
    local ph = b.def.phases[b.phase]
    local ctx = st.enCtx
    for k, a in ipairs(ph.attacks or {}) do
        local s = b.atk[k]
        local ox, oy, owner = Origin(b, a.from)
        if s.next and ox then
            if s.warn > 0 and not s.warned and b.pt >= s.next - s.warn then
                s.warned = true
                st.emit(st.EV.BOSS_WARN, k, 0)
                local rest = s.next - b.pt
                if a.zone then                       -- Warnzone (Hammerschlag am Spieler, Mörser in der Fläche)
                    AttackZones(st, b, a, rest)
                elseif a.laser and owner then        -- Laser (8.4): Vorwarnung läuft im Laser selbst
                    StartLaser(st, b, k, a, owner, rest)
                elseif a.summon then                 -- Tor öffnet (Anzeige, 8.4)
                    b.open = b.open or {}
                    b.open[a.from] = b.t + rest + Boss.OPEN_HOLD
                end
            end
            if b.pt >= s.next then
                if a.summon then
                    Summon(st, b, a.summon, ox, oy)
                elseif not a.zone and not a.laser then
                    local at = a.at or { 0, 0 }
                    local em = Pat.Start(st.emitters, st.comp.progs[a.pattern], ox + at[1], oy + at[2], owner,
                        at[1], at[2], b.seg, 0, ctx)
                    if not em then st.stats.refusedEmitters = st.stats.refusedEmitters + 1 end
                end
                s.next = (s.every and not a.onTeleport) and (s.next + s.every) or nil
                s.warned = false
            end
        end
    end
end

--- Regeneration (6.5): zerstörte Komponenten der Liste nach time s neu, solange eine der Liste steht.
local function RegenTime(rg, diff)
    local t = rg.time
    if type(t) == "table" then return t[diff] or t.normal end
    return t
end

--- Angriffe einer zurückgekehrten Komponente (Audit 1.3.0, N-037): was in ihrer Abwesenheit fällig war, entfällt;
--- der nächste Angriff liegt im alten Takt, frühestens enterFireDelay s nach der Rückkehr (Vorwarnung danach).
local function Resched(st, b, id)
    local ready = b.pt + st.R.enterFireDelay
    for k, a in ipairs(b.def.phases[b.phase].attacks or {}) do
        local s = b.atk[k]
        if a.from == id and s.next then
            s.warned = false
            local miss = ready + s.warn - s.next
            if miss > 0 then s.next = s.next + (s.every and math.ceil(miss / s.every) * s.every or miss) end
        end
    end
end

local function Regen(st, b, rg)
    local diff = st.comp.diff
    local any = false
    for _, id in ipairs(rg.parts) do
        if Alive(b, id) then any = true; break end
    end
    for _, id in ipairs(rg.parts) do
        if not Skipped(b.def.parts[id], diff) and not Alive(b, id) then
            local at = b.regenAt[id]
            if not any then
                b.regenAt[id] = nil
            elseif not at then
                b.regenAt[id] = b.pt + RegenTime(rg, diff)
            elseif b.pt >= at - 1e-9 then
                b.regenAt[id] = nil
                SpawnPart(st, b, id)
                PlaceParts(b)
                Seal(b, false)
                Resched(st, b, id)
                b.regens = b.regens + 1
                st.bossRegens = st.bossRegens + 1
                local pd = b.def.parts[id]
                st.emit(st.EV.BOSS_REGEN, 0, 0, b.x + pd.x, b.y + pd.y)
            end
        end
    end
end

--- Augen-Fenster (7.4): Freischaltung durch alle spawn-Komponenten, Versiegelung je Takt, Ereignisse.
local function Window(st, b, ph)
    local w = ph.window
    if not b.unlocked and not w.always and ph.spawn and #ph.spawn > 0 then
        local diff, any, all = st.comp.diff, false, true
        for _, id in ipairs(ph.spawn) do
            if not Skipped(b.def.parts[id], diff) then
                any = true
                if Alive(b, id) then all = false; break end
            end
        end
        if any and all then
            b.unlocked, b.unlockAt = true, b.pt + (w.charge or 1)
            st.emit(st.EV.BOSS_EYE, 2, 0, b.x, b.y)
        end
    end
    local open = WindowOpen(b, w)
    if open ~= b.eyeOpen then
        b.eyeOpen = open
        st.emit(st.EV.BOSS_EYE, open and 1 or 0, 0, b.x, b.y)
    end
    local c = b.parts[w.part]
    local e = c and c.e
    if e and e.alive and e.gen == c.gen then e.sealed = not open end
end

--- Teleport (7.4, E-7-4): Marke am entferntesten Ziel, Blinkphase wie relocate; Komponenten folgen (PlaceParts).
local function Teleport(st, b, tp)
    if not b.tp then
        if b.tpNext and b.pt >= b.tpNext then
            b.rlX, b.rlY = Mv.PickFarthest(tp.to, b.x, b.y)
            b.tp = { t0 = b.pt, warn = math.max(tp.warn or 1, st.f.react) }
            b.rlWarn = b.tp.warn
            st.emit(st.EV.TELEPORT, 1, 0, b.rlX, b.rlY)
        else
            return
        end
    end
    local before = b.rl
    local done = Mv.Relocate(b, b.pt - b.tp.t0, b.tp.warn)
    if b.rl == 2 and before ~= 2 then
        for _, c in pairs(b.parts) do                    -- laufende Salven der Komponenten enden
            local e = c.e
            if e and e.alive and e.gen == c.gen then e.salvo = (e.salvo or 0) + 1 end
        end
        st.emit(st.EV.TELEPORT, 2, 0, b.x, b.y)
    end
    if done then
        b.tp = nil
        b.teleports = b.teleports + 1
        b.tpNext = b.pt + tp.every
        local ready = b.pt + st.R.enterFireDelay
        local ph = b.def.phases[b.phase]
        for k, a in ipairs(ph.attacks or {}) do
            local s = b.atk[k]
            if a.onTeleport and not Skipped(a, st.comp.diff) then
                s.next, s.warned = ready + s.warn, false
            elseif s.next and s.next - s.warn < ready then
                s.next, s.warned = ready + s.warn, false
            end
        end
        st.emit(st.EV.TELEPORT, 0, 0, b.x, b.y)
    end
    PlaceParts(b)
end

local function Move(st, b, dt)
    b.px, b.py = b.x, b.y
    local def = b.def
    if def.orbit then
        local ph = def.phases[b.phase]
        b.orbitA = (b.orbitA + math.rad(ph and ph.orbitSpeed or def.orbit.speed) * dt) % (2 * pi)
    end
    if b.kind == "vanguard" then
        local ps, W = def.pass, st.R.fieldW
        b.x = b.x + b.dir * ps.speed * dt
        if (b.dir > 0 and b.x > W + ps.margin) or (b.dir < 0 and b.x < -ps.margin) then
            b.passes = b.passes + 1
            if b.state == "leaving" then return true end
            b.dir = -b.dir
        end
        return false
    end
    if b.state == "enter" then
        local to, spd = def.enter.to, def.enter.speed
        local dx, dy = to[1] - b.x, to[2] - b.y
        local d = math.sqrt(dx * dx + dy * dy)
        if d <= spd * dt then
            b.x, b.y = to[1], to[2]
            b.state = "fight"
            st.inBoss = true
            Pu.SetBoss(st.pu, true)                  -- Unverwundbarkeit höchstens perBoss je Bosskampf (10.1)
            b.hitsAtStart = st.player.bossHits
            Seal(b, false)
        else
            b.x, b.y = b.x + dx / d * spd * dt, b.y + dy / d * spd * dt
        end
        return false
    end
    local mv = def.phases[b.phase] and def.phases[b.phase].move
    if mv and mv.kind == "sway" and b.state == "fight" then
        -- Audit 1.3.0, N-035: aus der Lage beim Phasenwechsel weich auf die Bahn, solange der Boss unverwundbar ist
        local x = def.enter.to[1] + mv.amp * sin(2 * pi * b.t / mv.period)
        local g = b.glide
        if not g then g = { t = 0, off = b.x - x }; b.glide = g end
        g.t = g.t + dt
        local f = math.min(1, g.t / Boss.SWITCH_INVULN)
        b.x = x + g.off * (1 - f * f * (3 - 2 * f))
    end
    return false
end

--- Einen Schritt (nach der Zeitachse, vor den Gegnern).
function Boss.Step(st, dt)
    local b = st.boss
    if not b then return end
    b.t = b.t + dt
    local gone = Move(st, b, dt)
    PlaceParts(b)
    if b.state == "dying" then
        b.dying = b.dying - dt
        if b.dying <= 0 then Finish(st, b) end
        return
    elseif b.state == "leaving" then
        if gone then Finish(st, b) end
        return
    elseif b.state ~= "fight" then
        return
    end
    if b.invuln > 0 then
        b.invuln = b.invuln - dt
        if b.invuln <= 0 then Seal(b, false) end
        return
    end
    b.pt = b.pt + dt
    if Defeated(b) then return BeginDefeat(st, b) end
    local ph = b.def.phases[b.phase]
    local diff = st.comp.diff
    local rb = ph.rebuild
    if rb and rb.diff == diff and not b.rebuilt then
        local c = b.parts[rb.part]
        if c and c.e and c.e.alive and c.e.hp < c.e.maxHp * rb.hpBelow then
            b.rebuilt = true
            Respawn(st, b, rb.respawn)
            st.emit(st.EV.BOSS_REBUILD, 0, 0, b.x, b.y)
            return Switch(st, b, PhaseIndex(b.def, rb.to))
        end
    end
    if ph.regen then Regen(st, b, ph.regen) end
    if b.sealDeps then Seal(b, false) end               -- sealedBy (9.4): Abdeckung fällt mit der Komponente
    if ph.window then Window(st, b, ph) end
    if ph.teleport then Teleport(st, b, ph.teleport) end
    local nxt = NextPhase(b.def, b.phase, diff)
    if nxt and ph.exit and ExitReached(b, ph.exit, diff) then return Switch(st, b, nxt) end
    for _, ex in ipairs(ph.exits or {}) do
        local k = ExitTarget(b.def, ex, diff)
        if k and ExitReached(b, ex, diff) then
            Respawn(st, b, ex.respawn)
            return Switch(st, b, k)
        end
    end
    if st.ghost then
        local limit = st.R.ghostPhaseTime or 20
        for _, ex in ipairs(ph.exits or {}) do
            if ex.time and ex.time * 0.5 < limit then limit = ex.time * 0.5 end
        end
        if b.kind == "vanguard" then
            if b.passes >= 2 then for _, id in ipairs(b.def.defeat) do DestroyPart(st, b, id) end end
        elseif b.pt >= limit then
            Force(st, b)
        end
    end
    Attacks(st, b)
end

--- Schiff ↔ Bosskörper (Körperradius R.bodyR). Normaler Treffer; kein Schaden am Boss.
function Boss.Touch(st)
    local b = st.boss
    if not b or b.state == "dying" or b.phased then return false end
    local p, R = st.player, st.R
    for _, c in ipairs(b.def.body or {}) do
        local rr = R.bodyR + c.r
        local d2 = Col.ClosestApproachSq(p.px, p.py, p.x, p.y, b.px + c.x, b.py + c.y, b.x + c.x, b.y + c.y)
        if d2 <= rr * rr then return st.touchBody() end
    end
    return false
end

--- Boss-LP-Balken (§7.6): Summe der LP der verwundbaren Komponenten der aktuellen Phase. Rückgabe: cur, max, Phase.
function Boss.Bar(st)
    local b = st.boss
    if not b then return 0, 0, 0 end
    local ph = b.def.phases[b.phase]
    local cur, max = 0, 0
    for _, id in ipairs(b.def.bar or ph and ph.vulnerable or {}) do
        local c = b.parts[id]
        local e = c and c.e
        local pd = b.def.parts[id]
        max = max + floor(pd.hp * st.f.hp + 0.5)
        if e and e.alive and e.gen == c.gen then cur = cur + e.hp end
    end
    return cur, max, b.phase
end

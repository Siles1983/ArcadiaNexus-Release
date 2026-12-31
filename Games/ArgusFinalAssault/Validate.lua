local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Datenvalidierung (Phase 1a)
    Games/ArgusFinalAssault/Validate.lua

    Umsetzungsvertrag §7.10, Testvertrag. Reine Lua-Logik: läuft headless (_tools/afa_validate.py, Test afa_validate)
    und später im Editor. Prüft:
        Schema        schemaVersion von Daten, Regeln und Leveln
        Projektile    owner, damage ∈ {1, 2} (Gegner), radius = 0,3 × size (Assetvertrag §5.1), note Text (11.7)
        Muster        Referenzen (Projektil, Untermuster, Varianten), kompilierbar für alle Schwierigkeiten,
                      Geschwindigkeit × Faktor ≤ maxBulletSpeed, Wandlücken ≥ wallGapMin und im Feld, note Text (11.7)
        Pfade         kompilierbar, Geschwindigkeiten > 0, note Text (11.6)
        Gegner        Werte > 0, Drops ganzzahlig, Muster vorhanden, Asset-IDs (opts.assetIds) vorhanden, note Text (11.8)
        Ausbau        Kostensumme = 8 380 (GDD §5.3)
        Hindernisse   r > 0, hp > 0 oder unzerstörbar, Asset-IDs (4K.1)
        Bosse         Art, Einflug/Überflug, Körper, Komponenten, defeat, Phasen (verwundbar, Angriffe, Exit, Rebuild),
                      Muster vorhanden, note Text an Boss und Phase (11.9); Level: bosses = Anzahl Bosskämpfe,
                      Abschluss "boss" nur mit Boss (4K.3)
        Level         Ereignistypen, Referenzen, after-Wellen vorhanden und nicht selbstbezüglich, Formationen,
                      when-Flags gesetzt (flag-Ereignis, flagOnKill oder level.flags), repeat (6.4), Hindernisse im Feld,
                      Höchstpunktzahl je Schwierigkeit (GDD §10.1), Sternschwelle
        Simulation    (opts.simulate) Geisterlauf je Level und Schwierigkeit: Spitzenzahl Projektile ≤ Budget,
                      keine abgewiesenen Spawns, Level wird abgeschlossen, Punkte ≤ Höchstpunktzahl;
                      opts.levels = { [id] = true } beschränkt den Geisterlauf (Pfad-Editor 11.6)
    Rückgabe: { ok, errors = {…}, warnings = {…}, info = { maxScore = { [level] = { [diff] = n } }, sim = {…} } }
]]

local V = {}
ArcadiaNexus.AFA_Validate = V

local function Each(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local i = 0
    return function()
        i = i + 1
        local k = keys[i]
        if k ~= nil then return k, t[k] end
    end
end
V.SortedPairs = Each

local function Pick(v, diff) if type(v) == "table" then return v[diff] end return v end

local function IsFixed(p, key)
    for _, k in ipairs(p.fixed or {}) do if k == key then return true end end
    return false
end

function V.Run(data, opts)
    opts = opts or {}
    local errors, warnings = {}, {}
    local info = { maxScore = {}, sim = {}, spawnCounts = {} }
    local function err(msg) errors[#errors + 1] = msg end
    local function warn(msg) warnings[#warnings + 1] = msg end
    local R = data.Rules
    local Mv = ArcadiaNexus.AFA_Movement
    local Boss = ArcadiaNexus.AFA_Boss
    local BELOW_LANE = 120                              -- Außenbahn beim Einflug von unten (9.1, E-9-1)
    local BACKDROPS = { hull = true }                  -- Render/Config.lua backdropVariants (9.0, E-9-2)
    local diffs = data.Difficulty and data.Difficulty.order or {}

    --- Platzierte Deko (Phase 5, 11.5, E-11-3, Data/Deco.lua): Felder, Bereiche, Anzahl, gleichzeitig sichtbar.
    local function CheckDeco(lid, L)
        local Dc = data.Deco
        local w = "Level " .. lid .. ": "
        if L.decoAuto ~= nil and type(L.decoAuto) ~= "boolean" then err(w .. "decoAuto ist kein Wahrheitswert") end
        if L.deco == nil then return end
        if type(L.deco) ~= "table" or not Dc then err(w .. "deco ist keine Liste") return end
        if #L.deco > Dc.maxCount then err(("%sdeco hat %d Objekte (höchstens %d)"):format(w, #L.deco, Dc.maxCount)) end
        local ok = true
        for i, d in ipairs(L.deco) do
            local where = ("%sdeco[%d]"):format(w, i)
            local function bad(msg) err(where .. ": " .. msg); ok = false end
            local function num(k, lo, hi, hiEx)
                local v = d[k]
                if v == nil then return end
                if type(v) ~= "number" or v ~= v or v < lo or (hiEx and v >= hi) or (not hiEx and v > hi) then
                    bad(("%s außerhalb %s…%s"):format(k, tostring(lo), tostring(hi)))
                end
            end
            if type(d) ~= "table" then bad("keine Tabelle")
            else
                for k in pairs(d) do if not Dc.FIELDS[k] then bad("Feld unbekannt " .. tostring(k)) end end
                local def = Dc.assets[d.asset]
                if not def then bad("asset unbekannt " .. tostring(d.asset))
                elseif def.cells then
                    local found = false
                    for _, c in ipairs(def.cells) do if c == d.cell then found = true end end
                    if not found then bad("cell unbekannt " .. tostring(d.cell)) end
                elseif d.cell ~= nil then bad("cell bei Einzelbild " .. tostring(d.asset))
                end
                if type(d.x) ~= "number" then bad("x fehlt") else num("x", 0, R.fieldW) end
                if type(d.at) ~= "number" then bad("at fehlt") else num("at", Dc.atMin, 1e6) end
                num("scale", Dc.scale[1], Dc.scale[2])
                num("depth", Dc.depth[1], Dc.depth[2])
                num("rot", 0, 360, true)
                if d.flip ~= nil and type(d.flip) ~= "boolean" then bad("flip ist kein Wahrheitswert") end
            end
        end
        if ok then
            local peak, at = Dc.PeakVisible(L.deco, R.fieldH)
            if peak > Dc.maxVisible then
                err(("%sdeco: %d Objekte gleichzeitig sichtbar bei Bodenzeit %s s (höchstens %d)"):format(
                    w, peak, tostring(at), Dc.maxVisible))
            end
        end
    end

    --- Nachschub und Warteschleife (Remaster, Data/Reserve.lua): Zahlen, Gegner, Pfade, je Stufe mindestens ein Einflug.
    local function CheckReserve()
        local D = data.Reserve
        if D == nil then return end
        for _, k in ipairs({ "minGap", "bossGap", "bossLead", "quiet", "left", "leftHp", "beatenPerStage", "stages",
                             "scoreShare", "holdMax", "holdHp" }) do
            if type(D[k]) ~= "number" or D[k] <= 0 then err("Nachschub: " .. k .. " keine Zahl > 0") end
        end
        if type(D.scoreShare) == "number" and D.scoreShare > 0.25 then err("Nachschub: scoreShare > 0.25") end
        local stages = type(D.stages) == "number" and D.stages or 0
        for ch, groups in Each(D.chapters or {}) do
            if #groups == 0 then err("Nachschub Kapitel " .. ch .. ": keine Gruppen") end
            for g, group in ipairs(groups) do
                local where = ("Nachschub Kapitel %s Gruppe %d"):format(tostring(ch), g)
                for stage = 1, stages do
                    local n = 0
                    for _, s in ipairs(group) do
                        if stage >= (s.from or 1) and stage <= (s.to or stages) then n = n + 1 end
                    end
                    if n == 0 then err(where .. ": Stufe " .. stage .. " ohne Einflug") end
                end
                for _, s in ipairs(group) do
                    local def = data.Enemies[s.enemy]
                    if not def then err(where .. ": Gegner unbekannt " .. tostring(s.enemy))
                    elseif def.ground or def.site or def.dieAfterAttack or def.beam then
                        err(where .. ": Gegner nicht für Nachschub geeignet " .. s.enemy)
                    end
                    if not data.Paths[s.path] then err(where .. ": Pfad unbekannt " .. tostring(s.path)) end
                    local c = s.count or 1
                    if type(c) ~= "number" or c < 1 or c % 1 ~= 0 then err(where .. ": count ungültig") end
                    if c ~= 1 and not (type(s.interval) == "number" and s.interval > 0) then
                        err(where .. ": count > 1 ohne interval")
                    end
                    if s.delay ~= nil and (type(s.delay) ~= "number" or s.delay < 0) then err(where .. ": delay < 0") end
                    for _, off in ipairs(s.formation or {}) do
                        if type(off[1]) ~= "number" or type(off[2]) ~= "number" then err(where .. ": Formation ungültig") end
                    end
                end
            end
        end
    end

    -- Schema
    if data.schemaVersion ~= 1 then err("Daten: schemaVersion " .. tostring(data.schemaVersion) .. " ≠ 1") end
    if not R or R.schemaVersion ~= 1 then err("Regeln: schemaVersion fehlt oder ≠ 1") return { ok = false, errors = errors, warnings = warnings, info = info } end
    for _, d in ipairs(diffs) do
        local f = data.Difficulty[d]
        if not f then
            err("Schwierigkeit fehlt: " .. d)
        else
            -- Inhaltsbudgets dürfen die gemessene Produktionsgrenze nie übersteigen (Performancekonzept §6.2)
            if type(f.budget) ~= "number" or f.budget > (R.bulletLimit or 0) then
                err(("Schwierigkeit %s: Budget %s > Produktionsgrenze %s"):format(d, tostring(f.budget), tostring(R.bulletLimit)))
            end
            if type(f.maxEnemies) ~= "number" or f.maxEnemies > (R.enemyLimit or 0) then
                err(("Schwierigkeit %s: maxEnemies %s > Produktionsgrenze %s"):format(d, tostring(f.maxEnemies), tostring(R.enemyLimit)))
            end
        end
    end

    CheckReserve()

    -- Projektile
    for id, b in Each(data.Bullets) do
        if b.owner ~= "enemy" and b.owner ~= "player" then err("Projektil " .. id .. ": owner ungültig") end
        if b.owner == "enemy" and b.damage ~= 1 and b.damage ~= 2 then err("Projektil " .. id .. ": damage ∉ {1,2}") end
        if type(b.size) ~= "number" or b.size <= 0 then err("Projektil " .. id .. ": size fehlt") end
        if b.note ~= nil and type(b.note) ~= "string" then err("Projektil " .. id .. ": note ist kein Text") end
        if type(b.radius) ~= "number" or math.abs(b.radius - 0.3 * (b.size or 0)) > 1e-6 then
            err(("Projektil %s: radius %s ≠ 0,3 × size %s"):format(id, tostring(b.radius), tostring(b.size)))
        end
    end

    -- Muster
    local function checkSpeed(id, v, p, d)
        local s = Pick(v, d)
        if type(s) ~= "number" then return end
        if not IsFixed(p, "speed") then s = s * data.Difficulty[d].speed end
        if s > R.maxBulletSpeed + 1e-9 then
            err(("Muster %s (%s): Geschwindigkeit %.1f > %d"):format(id, d, s, R.maxBulletSpeed))
        end
    end
    for id, p in Each(data.Patterns) do
        if p.note ~= nil and type(p.note) ~= "string" then err("Muster " .. id .. ": note ist kein Text") end
        if p.kind == "seq" then
            for _, st in ipairs(p.steps or {}) do
                if st.pattern and not data.Patterns[st.pattern] then err("Muster " .. id .. ": Schritt → unbekannt " .. st.pattern) end
            end
        elseif p.kind == "par" then
            for _, part in ipairs(p.parts or {}) do
                if not data.Patterns[part] then err("Muster " .. id .. ": Teil → unbekannt " .. part) end
            end
        else
            if not data.Bullets[p.bullet] then err("Muster " .. id .. ": Projektil unbekannt " .. tostring(p.bullet))
            elseif data.Bullets[p.bullet].owner ~= "enemy" then err("Muster " .. id .. ": Spielerprojektil in Gegnermuster") end
            if p.speed == nil then err("Muster " .. id .. ": speed fehlt") end
        end
        for v, target in pairs(p.variants or {}) do
            if not data.Patterns[target] then err("Muster " .. id .. ": Variante " .. v .. " → unbekannt " .. target) end
        end
        local b = p.behavior
        if b and b.kind == "split" and not data.Patterns[b.pattern] then
            err("Muster " .. id .. ": Teilung → unbekannt " .. tostring(b.pattern))
        end
        for _, d in ipairs(diffs) do
            checkSpeed(id, p.speed, p, d)
            if b then
                checkSpeed(id, b.maxSpeed, p, d)
                checkSpeed(id, b.speed2, p, d)
            end
            if p.kind == "wall" then
                for _, g in ipairs(p.gaps or {}) do
                    local w, pos = Pick(g.width, d), Pick(g.pos, d)
                    if not w or w < data.Difficulty[d].wallGapMin then
                        err(("Muster %s (%s): Wandlücke %s < Mindestlücke %d"):format(id, d, tostring(w), data.Difficulty[d].wallGapMin))
                    end
                    if pos and w and (pos - w / 2 < 0 or pos + w / 2 > R.fieldW) then
                        err(("Muster %s (%s): Wandlücke außerhalb des Felds"):format(id, d))
                    end
                end
                if not p.gaps or #p.gaps == 0 then err("Muster " .. id .. ": Wand ohne Lücke") end
            end
        end
    end
    local compiled = {}
    if #errors == 0 then
        for _, d in ipairs(diffs) do
            local ok, res = pcall(ArcadiaNexus.AFA_Sim.Compile, data, d)
            if ok then compiled[d] = res else err("Kompilieren (" .. d .. "): " .. tostring(res)) end
        end
    end

    -- Pfade
    for id, p in Each(data.Paths) do
        -- Einflug von unten (9.1, E-9-1): Randmarke mindestens so lang wie das größte Reaktionsfenster, Außenbahn
        if p.start and p.start[2] < 0 then
            for _, d in ipairs(diffs) do
                if type(p.warn) ~= "number" or p.warn < data.Difficulty[d].react then
                    err(("Pfad %s (%s): Einflug von unten, warn %s < Reaktionsfenster %.2f"):format(id, d,
                        tostring(p.warn), data.Difficulty[d].react))
                end
            end
            if p.start[1] > BELOW_LANE and p.start[1] < R.fieldW - BELOW_LANE then
                err("Pfad " .. id .. ": Einflug von unten nur in den Außenbahnen (x ≤ " .. BELOW_LANE .. " oder ≥ "
                    .. (R.fieldW - BELOW_LANE) .. ")")
            end
        elseif p.warn ~= nil then
            err("Pfad " .. id .. ": warn nur beim Einflug von unten")
        end
        if p.note ~= nil and type(p.note) ~= "string" then err("Pfad " .. id .. ": note ist kein Text") end   -- 11.6
        for _, m in ipairs(p.moves or {}) do
            if m.speed ~= nil and m.speed <= 0 then err("Pfad " .. id .. ": speed ≤ 0") end
            if (m.kind == "hover" or m.kind == "sine" or m.kind == "circle" or m.kind == "chase") and (m.dur or 0) <= 0 then
                err("Pfad " .. id .. ": " .. m.kind .. " ohne Dauer")
            end
            -- ground (6.3) läuft wie exit bis zum Feldrand: danach folgt nichts mehr
            if (m.kind == "ground" or m.kind == "exit") and m ~= p.moves[#p.moves] then
                err("Pfad " .. id .. ": " .. m.kind .. " nicht als letzte Bewegung")
            end
            -- relocate (7.3, E-7-4): Ziel im Feld, Marke mindestens so lang wie das größte Reaktionsfenster
            if m.kind == "relocate" then
                local pts = m.to and { m.to } or m.pick
                if not pts or #pts == 0 then err("Pfad " .. id .. ": relocate ohne Ziel (to | pick)") end
                for _, pt in ipairs(pts or {}) do
                    if type(pt[1]) ~= "number" or type(pt[2]) ~= "number" or pt[1] < 0 or pt[1] > R.fieldW
                        or pt[2] < 0 or pt[2] > R.fieldH then
                        err("Pfad " .. id .. ": relocate-Ziel außerhalb des Felds")
                    end
                end
                for _, d in ipairs(diffs) do
                    if type(m.warn) ~= "number" or m.warn < data.Difficulty[d].react then
                        err(("Pfad %s (%s): relocate.warn %s < Reaktionsfenster %.2f"):format(id, d, tostring(m.warn),
                            data.Difficulty[d].react))
                    end
                end
            end
        end
    end

    -- Gegner
    for id, e in Each(data.Enemies) do
        if not (e.hp and e.hp > 0) then err("Gegner " .. id .. ": hp ≤ 0") end
        if not (e.r and e.r > 0) then err("Gegner " .. id .. ": r ≤ 0") end
        if not (e.points and e.points >= 0) then err("Gegner " .. id .. ": points fehlt") end
        if e.note ~= nil and type(e.note) ~= "string" then err("Gegner " .. id .. ": note ist kein Text") end   -- 11.8
        if e.drop and e.drop ~= math.floor(e.drop) then err("Gegner " .. id .. ": drop nicht ganzzahlig") end
        for _, a in ipairs(e.attacks or {}) do
            if not data.Patterns[a.pattern] then err("Gegner " .. id .. ": Muster unbekannt " .. tostring(a.pattern)) end
        end
        for vn, v in Each(e.variants or {}) do
            if v.hp ~= nil and not (type(v.hp) == "number" and v.hp > 0) then err("Gegner " .. id .. "." .. vn .. ": hp ≤ 0") end
            if v.note ~= nil and type(v.note) ~= "string" then err("Gegner " .. id .. "." .. vn .. ": note ist kein Text") end
            for _, a in ipairs(v.attacks or {}) do
                if not data.Patterns[a.pattern] then err("Gegner " .. id .. "." .. vn .. ": Muster unbekannt " .. tostring(a.pattern)) end
            end
        end
        if opts.assetIds and not opts.assetIds[e.asset] then err("Gegner " .. id .. ": Asset " .. tostring(e.asset) .. " nicht im Manifest") end
        -- Ortsobjekt (9.2, E-9-3): ID site_*, Bodenziel mit Zyklus geschlossen/offen
        local isSite = type(id) == "string" and id:sub(1, 5) == "site_"
        if isSite ~= (e.site == true) then err("Gegner " .. id .. ": Ortsobjekt nur mit ID site_* und site = true") end
        if e.site then
            local cy = e.cycle
            if not e.ground then err("Gegner " .. id .. ": Ortsobjekt ohne ground") end
            if not (type(cy) == "table" and type(cy.closed) == "number" and cy.closed > 0 and type(cy.open) == "number"
                    and cy.open > 0) then
                err("Gegner " .. id .. ": Ortsobjekt ohne cycle closed/open > 0")
            end
        elseif e.cycle ~= nil then
            err("Gegner " .. id .. ": cycle nur für Ortsobjekte")
        end
    end
    -- Hindernisse (4K.1)
    for id, o in Each(data.Obstacles or {}) do
        if o.circles ~= nil then                                    -- Mehrkreisform (E-7-1)
            if type(o.circles) ~= "table" or #o.circles < 2 or #o.circles > 4 then err("Hindernis " .. id .. ": circles nicht 2–4 Kreise") end
            for _, c in ipairs(type(o.circles) == "table" and o.circles or {}) do
                if type(c[1]) ~= "number" or type(c[2]) ~= "number" or not (type(c[3]) == "number" and c[3] > 0) then
                    err("Hindernis " .. id .. ": Kreis ungültig")
                end
            end
            if o.r ~= nil then err("Hindernis " .. id .. ": r und circles zugleich") end
        elseif not (o.r and o.r > 0) then err("Hindernis " .. id .. ": r ≤ 0") end
        if o.cell ~= nil and o.hp ~= nil and not o.wall then err("Hindernis " .. id .. ": feste Zelle nur für unzerstörbare Hindernisse oder Mauern") end
        if o.hp ~= nil and o.hp <= 0 then err("Hindernis " .. id .. ": hp ≤ 0") end
        if opts.assetIds and not opts.assetIds[o.asset] then err("Hindernis " .. id .. ": Asset " .. tostring(o.asset) .. " nicht im Manifest") end
    end
    -- Bosse (4K.3)
    for id, b in Each(data.Bosses or {}) do
        local where = "Boss " .. id
        local function part(pid, what) if not (b.parts and b.parts[pid]) then err(where .. ": " .. what .. " → unbekannte Komponente " .. tostring(pid)) end end
        if b.kind ~= "boss" and b.kind ~= "vanguard" then err(where .. ": kind ∉ {boss, vanguard}") end
        if b.note ~= nil and type(b.note) ~= "string" then err(where .. ": note ist kein Text") end   -- 11.9
        if opts.assetIds and b.asset and not opts.assetIds[b.asset] then err(where .. ": Asset " .. b.asset .. " nicht im Manifest") end
        for pid, pd in pairs(b.parts or {}) do
            if opts.assetIds and pd.asset and not opts.assetIds[pd.asset] then err(where .. ": Komponente " .. pid .. " Asset nicht im Manifest") end
        end
        if b.kind == "boss" and not (b.enter and b.enter.from and b.enter.to and (b.enter.speed or 0) > 0) then err(where .. ": enter unvollständig") end
        if b.kind == "vanguard" and not (b.pass and b.pass.y and (b.pass.speed or 0) > 0 and b.pass.margin) then err(where .. ": pass unvollständig") end
        local nParts = 0
        for _, pid in ipairs(b.bar or {}) do part(pid, "bar") end                          -- 7.4
        if b.orbit and not (type(b.orbit.r) == "number" and b.orbit.r > 0 and type(b.orbit.speed) == "number") then
            err(where .. ": orbit braucht r > 0 und speed")
        end
        for pid, pd in pairs(b.parts or {}) do
            nParts = nParts + 1
            if pd.orbit and not b.orbit then err(where .. ": Komponente " .. pid .. " auf Kreisbahn ohne orbit") end
            if not (pd.r and pd.r > 0) then err(where .. ": Komponente " .. pid .. " r ≤ 0") end
            if not (pd.hp and pd.hp > 0) then err(where .. ": Komponente " .. pid .. " hp ≤ 0") end
            if type(pd.x) ~= "number" or type(pd.y) ~= "number" then err(where .. ": Komponente " .. pid .. " ohne Versatz") end
            if pd.sealedBy ~= nil then                                  -- 9.4, E-9-5
                local list = type(pd.sealedBy) == "table" and pd.sealedBy or { pd.sealedBy }
                if #list == 0 then err(where .. ": Komponente " .. pid .. " sealedBy leer") end
                for _, by in ipairs(list) do
                    part(by, "Komponente " .. pid .. " sealedBy")
                    if by == pid then err(where .. ": Komponente " .. pid .. " versiegelt sich selbst") end
                    local bd = b.parts and b.parts[by]
                    if bd and bd.sealedBy then err(where .. ": Komponente " .. pid .. " sealedBy " .. by .. " ist selbst abgedeckt") end
                end
            end
        end
        if nParts == 0 then err(where .. ": keine Komponenten") end
        for _, c in ipairs(b.body or {}) do if not (c.r and c.r > 0) then err(where .. ": Körperkreis r ≤ 0") end end
        if type(b.defeat) ~= "table" or #b.defeat == 0 then err(where .. ": defeat fehlt") end
        for _, pid in ipairs(b.defeat or {}) do part(pid, "defeat") end
        if type(b.phases) ~= "table" or #b.phases == 0 then err(where .. ": keine Phasen") end
        local ids = {}
        for _, ph in ipairs(b.phases or {}) do if ph.id then ids[ph.id] = true end end
        for k, ph in ipairs(b.phases or {}) do
            local pw = where .. " Phase " .. tostring(ph.id or k)
            if not ph.id then err(pw .. ": id fehlt") end
            if ph.note ~= nil and type(ph.note) ~= "string" then err(pw .. ": note ist kein Text") end
            if ph.flag ~= nil and type(ph.flag) ~= "string" then err(pw .. ": flag kein Name") end   -- 9.4
            for _, pid in ipairs(ph.vulnerable or {}) do part(pid, pw .. " vulnerable") end
            for _, a in ipairs(ph.attacks or {}) do
                local anchor = b.anchors and b.anchors[a.from]
                if not anchor then part(a.from, pw .. " Angriff") end
                local kinds = (a.pattern and 1 or 0) + (a.zone and 1 or 0) + (a.summon and 1 or 0) + (a.laser and 1 or 0)
                for _, d in ipairs(diffs) do                                -- Wert oder je Schwierigkeit (8.4)
                    local st0, ev0 = Boss.PerDiff(a.start, d), Boss.PerDiff(a.every, d)
                    if st0 ~= nil and not (type(st0) == "number" and st0 >= 0) then err(pw .. ": start < 0 (" .. d .. ")") end
                    if ev0 ~= nil and not (type(ev0) == "number" and ev0 > 0) then err(pw .. ": every ≤ 0 (" .. d .. ")") end
                end
                if kinds ~= 1 then err(pw .. ": Angriff braucht genau eines von pattern/zone/summon/laser")
                elseif a.laser then                                        -- Laser (8.4, E-8-5)
                    local L = a.laser
                    if not (a.telegraph and a.telegraph > 0) then err(pw .. ": Laser ohne telegraph") end
                    if not (type(L.length) == "number" and L.length > 0 and type(L.width) == "number"
                            and L.width >= 10 and L.width <= 60) then
                        err(pw .. ": Laser braucht length > 0 und width 10–60 WE (EN-P2)")
                    end
                    if L.sweep then
                        if not (type(L.sweep.from) == "number" and type(L.sweep.to) == "number"
                                and L.sweep.from ~= L.sweep.to and type(L.speed) == "number" and L.speed > 0) then
                            err(pw .. ": Laser sweep braucht from ≠ to und speed > 0")
                        end
                    elseif not (L.aim and type(L.duration) == "number" and L.duration > 0) then
                        err(pw .. ": Laser braucht sweep oder aim mit duration > 0")
                    end
                elseif a.pattern then
                    if not data.Patterns[a.pattern] then err(pw .. ": Muster unbekannt " .. tostring(a.pattern)) end
                elseif a.zone then                                         -- Warnzone (6.5)
                    if not (type(a.zone.r) == "number" and a.zone.r > 0) then err(pw .. ": Zone r ≤ 0") end
                    if not (a.telegraph and a.telegraph > 0) then err(pw .. ": Zone ohne telegraph") end
                    local ar = a.zone.area                                 -- Mörser (8.4): Fläche im Feld
                    if ar and not (type(ar[1]) == "number" and type(ar[2]) == "number" and type(ar[3]) == "number"
                                   and type(ar[4]) == "number" and ar[1] < ar[2] and ar[3] < ar[4] and ar[1] >= 0
                                   and ar[2] <= R.fieldW and ar[3] >= 0 and ar[4] <= R.fieldH) then
                        err(pw .. ": Zone area { x0 < x1, y0 < y1 } im Feld")
                    end
                else                                                       -- Beschwörung (6.5)
                    local sm = a.summon
                    if not data.Enemies[sm.enemy] then err(pw .. ": Beschwörung Gegner unbekannt " .. tostring(sm.enemy)) end
                    if not data.Paths[sm.path] then err(pw .. ": Beschwörung Pfad unbekannt " .. tostring(sm.path)) end
                    if not (b.rewardSpawns and b.rewardSpawns >= 0 and b.rewardSpawns % 1 == 0) then
                        err(where .. ": Beschwörung ohne rewardSpawns (ganze Zahl ≥ 0)")
                    end
                end
            end
            for _, pid in ipairs(ph.spawn or {}) do part(pid, pw .. " spawn") end          -- 7.4
            local w = ph.window
            if w then
                part(w.part, pw .. " window")
                if not w.always and not (type(w.every) == "number" and type(w.open) == "number" and w.open > 0
                                         and w.open < w.every) then
                    err(pw .. ": window braucht 0 < open < every")
                end
            end
            local tp = ph.teleport
            if tp then
                if not (type(tp.every) == "number" and tp.every > Mv.BLINK + (tp.warn or 1)) then
                    err(pw .. ": teleport.every ≤ Marke + Blinkphase")
                end
                if type(tp.to) ~= "table" or #tp.to < 2 then err(pw .. ": teleport braucht ≥ 2 Ziele") end
                for _, pt in ipairs(type(tp.to) == "table" and tp.to or {}) do
                    if type(pt[1]) ~= "number" or type(pt[2]) ~= "number" or pt[1] < 0 or pt[1] > R.fieldW
                        or pt[2] < 0 or pt[2] > R.fieldH then
                        err(pw .. ": teleport-Ziel außerhalb des Felds")
                    end
                end
            end
            local rg = ph.regen
            if rg then
                if type(rg.parts) ~= "table" or #rg.parts == 0 then err(pw .. ": regen ohne parts") end
                for _, pid in ipairs(rg.parts or {}) do part(pid, pw .. " regen") end
                for _, d in ipairs(diffs) do
                    local t = type(rg.time) == "table" and (rg.time[d] or rg.time.normal) or rg.time
                    if not (type(t) == "number" and t > 0) then err(pw .. ": regen.time ≤ 0 (" .. d .. ")") end
                end
            end
            for _, ex in ipairs(ph.exits or {}) do
                if not ids[ex.to] then err(pw .. ": exits.to unbekannt " .. tostring(ex.to)) end
                if ex.allDestroyed then for _, pid in ipairs(ex.allDestroyed) do part(pid, pw .. " exits") end
                elseif ex.hpBelow then
                    part(ex.part, pw .. " exits")
                    for _, d in ipairs(diffs) do                    -- Wert oder je Schwierigkeit (9.4)
                        local hb = Boss.PerDiff(ex.hpBelow, d)
                        if not (type(hb) == "number" and hb > 0 and hb < 1) then err(pw .. ": hpBelow ∉ (0, 1) (" .. d .. ")") end
                    end
                elseif not (ex.time and ex.time > 0) then err(pw .. ": exits ohne Bedingung") end
                for _, pid in ipairs(ex.respawn or {}) do part(pid, pw .. " exits.respawn") end
            end
            local ex = ph.exit
            if ex then
                if ex.allDestroyed then for _, pid in ipairs(ex.allDestroyed) do part(pid, pw .. " exit") end
                elseif ex.hpBelow then
                    part(ex.part, pw .. " exit")
                    for _, d in ipairs(diffs) do                    -- Wert oder je Schwierigkeit (9.4)
                        local hb = Boss.PerDiff(ex.hpBelow, d)
                        if not (type(hb) == "number" and hb > 0 and hb < 1) then err(pw .. ": hpBelow ∉ (0, 1) (" .. d .. ")") end
                    end
                elseif not (ex.time and ex.time > 0) then err(pw .. ": exit ohne Bedingung") end
            end
            local rb = ph.rebuild
            if rb then
                if not ids[rb.to] then err(pw .. ": rebuild.to unbekannt " .. tostring(rb.to)) end
                part(rb.part, pw .. " rebuild")
                for _, pid in ipairs(rb.respawn or {}) do part(pid, pw .. " rebuild.respawn") end
            end
        end
    end
    local nTypes = 0
    for _, e in pairs(data.Enemies) do if not e.site then nTypes = nTypes + 1 end end    -- ohne Ortsobjekte (9.2)
    info.enemyTypes = nTypes
    if opts.expectEnemyTypes and nTypes ~= opts.expectEnemyTypes then
        err("Gegner: " .. nTypes .. " Typen ≠ " .. opts.expectEnemyTypes)
    end

    -- Ausbau
    local total = data.UpgradeTotalCost and data.UpgradeTotalCost() or -1
    info.upgradeTotal = total
    if total ~= 8380 then err("Ausbau: Kostensumme " .. tostring(total) .. " ≠ 8380") end
    local U = data.Upgrades
    for _, id in ipairs(U.secondaries or {}) do
        local vs = U[id] and U[id].variants
        if type(vs) ~= "table" or #vs ~= 2 then err("Ausbau " .. id .. ": zwei Varianten erwartet") end
    end
    for _, id in ipairs(U.abilityOrder or {}) do
        if not U.abilities[id] then err("Ausbau: Fähigkeit " .. id .. " fehlt") end
    end

    -- Power-ups (GDD §6)
    local PU = data.PowerUps
    if not PU then
        err("Power-ups: Daten fehlen")
    else
        for _, k in ipairs(PU.order) do
            local d = PU.kinds[k]
            if not d then err("Power-up " .. k .. ": Eintrag fehlt")
            elseif d.timed and not (d.duration and d.duration > 0) then err("Power-up " .. k .. ": Dauer fehlt") end
        end
        for tid, t in Each(PU.tables) do
            if not (t.chance and t.chance >= 0 and t.chance <= 1) then err("Droptabelle " .. tid .. ": chance ∉ [0, 1]") end
            for k, w in pairs(t.weights or {}) do
                if not PU.kinds[k] then err("Droptabelle " .. tid .. ": Art unbekannt " .. tostring(k)) end
                if type(w) ~= "number" or w < 0 then err("Droptabelle " .. tid .. ": Gewicht ungültig") end
            end
        end
    end
    local EVENT_TYPES = { spawn = true, banner = true, flag = true, obstacle = true, clearBullets = true, boss = true,
                          emit = true, hazard = true, scroll = true }    -- emit 7.2, hazard 8.1, scroll 8.2
    local MISSIONS = { minesCleared = true, noMatrixDuring = true, bossNoHullHit = true,       -- ereignisgebunden (4K.2)
                       noHullHit = true, noHit = true, grazes = true, killRatio = true, maxHits = true,
                       noEscape = true, noMatrix = true, killType = true, killWithin = true,    -- killWithin 6.4
                       maxRegens = true,                                                        -- 6.5
                       noShieldLossAfter = true,                                                -- 7.2
                       pairWithin = true,                                                       -- 7.3
                       allPartsEachPhase = true,                                                -- 7.4
                       firstOpenKill = true,                                                    -- 9.2
                       noRevive = true,                                                         -- 9.3
                       noHitFrom = true,                                                        -- 8.1
                       flagWithin = true,                                                       -- 8.2
                       partsBeforeSummons = true }                                              -- 8.4

    -- Level
    local Wv, Sc = ArcadiaNexus.AFA_Waves, ArcadiaNexus.AFA_Scoring
    local Ob = ArcadiaNexus.AFA_Obstacles
    local function Circles(def, x, y)                                -- Kreise eines Hindernisses in Weltlage
        if not def.circles then return { { x, y, def.r } } end
        local out = {}
        for i, c in ipairs(def.circles) do out[i] = { x + c[1], y + c[2], c[3] } end
        return out
    end
    --- E-7-7: Lücke zwischen zwei unzerstörbaren Hindernissen ≥ ruinGapMin (oder sie überlappen nicht einmal im
    --- Umkreis). Lage beim Spawn: y = Startlinie + r + dy, ein späteres Ereignis mit Tempo v liegt um v·Δt höher.
    --- Nur Paare, die gleich schnell und senkrecht ziehen (sonst ändert sich der Abstand); sonst Warnung.
    --- Level mit einem Boss, der alle parts hat und beschwört (Mission partsBeforeSummons, 8.4).
    local function BossSummonsFrom(L, parts, summons)
        if type(parts) ~= "table" or #parts == 0 or not (type(summons) == "number" and summons >= 1) then return false end
        for _, ev in ipairs(L.timeline or {}) do
            local bd = ev.type == "boss" and data.Bosses and data.Bosses[ev.boss]
            if bd then
                local ok = true
                for _, id in ipairs(parts) do if not bd.parts[id] then ok = false end end
                local sum = false
                for _, ph in ipairs(bd.phases or {}) do
                    for _, a in ipairs(ph.attacks or {}) do if a.summon then sum = true end end
                end
                if ok and sum then return true end
            end
        end
        return false
    end
    --- Level mit einem Boss, dessen Phasen Komponentensätze (spawn) haben (Mission allPartsEachPhase, 7.4).
    local function BossWithSpawn(L)
        for _, ev in ipairs(L.timeline or {}) do
            local bd = ev.type == "boss" and data.Bosses and data.Bosses[ev.boss]
            if bd then
                for _, ph in ipairs(bd.phases or {}) do if ph.spawn and #ph.spawn > 0 then return true end end
            end
        end
        return false
    end
    --- Zurückgelegter Boden bis Zeit t (8.2, E-8-3): Grundtempo L.scroll, scroll-Ereignisse mit t als lineare Rampen.
    --- Rückgabe nil, wenn ein scroll-Ereignis ohne feste Zeit (after/when) davor liegen kann.
    local function FloorDist(L, t)
        local evs = {}
        for _, ev in ipairs(L.timeline or {}) do
            if ev.type == "scroll" then
                if not ev.t then return nil end
                if ev.t < t then evs[#evs + 1] = ev end
            end
        end
        table.sort(evs, function(a, b) return a.t < b.t end)
        local d, v, now = 0, L.scroll or 30, 0
        for _, ev in ipairs(evs) do
            d, now = d + v * math.max(0, ev.t - now), math.max(now, ev.t)       -- Rampen überlappen nicht
            local ramp = ev.ramp or 1
            local tr = math.min(ramp, t - now)
            if ramp > 0 then d = d + tr * (v + (ev.speed - v) * tr / ramp / 2) end
            now, v = now + tr, (tr >= ramp) and ev.speed or v + (ev.speed - v) * tr / ramp
        end
        return d + v * (t - now)
    end
    local function RuinGaps(lid, L, evs)
        local items = {}
        for _, ev in ipairs(evs) do
            local v = ev.speed or "floor"                            -- ohne speed: mit dem Bodentempo (8.2)
            local dist = ev.speed and ev.speed * ev.t or FloorDist(L, ev.t)
            if not dist then v, dist = "?" .. tostring(ev.t), 0 end
            for _, it in ipairs(ev.items or {}) do
                local def = data.Obstacles and data.Obstacles[it.kind]
                if def and not def.hp then
                    items[#items + 1] = { def = def, x = it.x, y = Ob.Radius(def) + (it.dy or 0) + dist, v = v,
                                          moving = (it.vx or 0) ~= 0, t = ev.t }
                end
            end
        end
        for i = 1, #items do
            for j = i + 1, #items do
                local a, b = items[i], items[j]
                if a.v ~= b.v or a.moving or b.moving then
                    warn(("Level %s: Lücke zwischen Hindernissen bei t = %s/%s nicht geprüft (Tempo/Seitwärtsbewegung)"):format(
                        lid, tostring(a.t), tostring(b.t)))
                else
                    local gap = 1e9
                    for _, ca in ipairs(Circles(a.def, a.x, a.y)) do
                        for _, cb in ipairs(Circles(b.def, b.x, b.y)) do
                            local dx, dy = ca[1] - cb[1], ca[2] - cb[2]
                            local g = math.sqrt(dx * dx + dy * dy) - ca[3] - cb[3]
                            if g < gap then gap = g end
                        end
                    end
                    if gap < R.ruinGapMin then
                        err(("Level %s: Lücke %.1f WE zwischen Hindernissen bei t = %s/%s < %d"):format(
                            lid, gap, tostring(a.t), tostring(b.t), R.ruinGapMin))
                    end
                end
            end
        end
    end
    for lid, L in Each(data.Levels or {}) do
        if L.schemaVersion ~= 1 then err("Level " .. lid .. ": schemaVersion ≠ 1") end
        -- Phase 5 (E-11-2): Beschreibung notes und Anmerkungen note sind Text, das Spiel liest sie nicht
        if L.notes ~= nil and type(L.notes) ~= "string" then err("Level " .. lid .. ": notes ist kein Text") end
        for i, ev in ipairs(L.timeline or {}) do
            if ev.note ~= nil and type(ev.note) ~= "string" then
                err(("Level %s Ereignis %d: note ist kein Text"):format(lid, i))
            end
        end
        local waves, flags, killFlags = {}, {}, {}
        for name in pairs(L.flags or {}) do flags[name] = true end      -- von der Simulation gesetzt (Boss, Mission)
        for _, ev in ipairs(L.timeline or {}) do
            if ev.type == "spawn" then waves[ev.wave or "?"] = true end
            if ev.type == "flag" and ev.flag then flags[ev.flag] = true end
            if ev.type == "boss" and ev.flag then flags[ev.flag] = true end
            if ev.type == "boss" then                                   -- 9.4: Bossende und Phasen-Flags
                if ev.downFlag then flags[ev.downFlag] = true end
                local bd = data.Bosses and data.Bosses[ev.boss]
                for _, ph in ipairs(bd and bd.phases or {}) do if ph.flag then flags[ph.flag] = true end end
            end
            if ev.type == "emit" and ev.flag then flags[ev.flag] = true end
            if ev.type == "obstacle" and type(ev.breach) == "table" and ev.breach.flag then flags[ev.breach.flag] = true end
            if ev.type == "spawn" and ev.flagOnKill then             -- Portalwirker (6.4)
                if flags[ev.flagOnKill] then err(("Level %s: flagOnKill doppelt %s"):format(lid, tostring(ev.flagOnKill))) end
                flags[ev.flagOnKill] = true
                killFlags[ev.flagOnKill] = true
            end
        end
        local repeats = 0
        local sites = 0                                             -- Ortsobjekte (9.2, firstOpenKill)
        local reviveCount, reviveSig = 0, {}                        -- Paare mit Wiederbelebung (9.3)
        local fights = 0
        local ruinEvents = {}
        local pairCount = {}                                         -- Elitepaare je pair-Name (7.3)
        local hazardSources = {}                                     -- Herkunft der Gefahren (8.1, noHitFrom)
        for i, ev in ipairs(L.timeline or {}) do
            local where = ("Level %s Ereignis %d"):format(lid, i)
            if not EVENT_TYPES[ev.type] then err(where .. ": Typ unbekannt " .. tostring(ev.type)) end
            if not ev.t and not ev.after and not ev.when then err(where .. ": weder t noch after noch when") end
            if ev.when then
                if type(ev.when) ~= "table" or not flags[ev.when.flag] then
                    err(where .. ": when → Flag wird nie gesetzt " .. tostring(type(ev.when) == "table" and ev.when.flag))
                elseif ev.type == "flag" and ev.flag == ev.when.flag then
                    err(where .. ": Flag wartet auf sich selbst")
                end
            end
            if ev.type == "flag" and type(ev.flag) ~= "string" then err(where .. ": flag fehlt") end
            if ev.type == "boss" then
                local bd = data.Bosses and data.Bosses[ev.boss]
                if not bd then err(where .. ": Boss unbekannt " .. tostring(ev.boss))
                elseif bd.kind == "boss" then fights = fights + 1 end
            end
            if ev.type == "obstacle" then
                if type(ev.items) ~= "table" or #ev.items == 0 then err(where .. ": Hindernisse ohne items") end
                for _, it in ipairs(ev.items or {}) do
                    if not (data.Obstacles and data.Obstacles[it.kind]) then err(where .. ": Hindernis unbekannt " .. tostring(it.kind))
                    elseif type(it.x) ~= "number" or it.x < 0 or it.x > R.fieldW then err(where .. ": Hindernis außerhalb des Felds") end
                end
                if ev.speed ~= nil and ev.speed <= 0 then err(where .. ": speed ≤ 0") end
                if ev.breach ~= nil then                                 -- Mauer (8.2, E-8-2)
                    local br, n = ev.breach, 0
                    for _, it in ipairs(ev.items or {}) do
                        local def = data.Obstacles and data.Obstacles[it.kind]
                        if def and def.hp then n = n + 1 end
                    end
                    if type(br) ~= "table" or type(br.flag) ~= "string" then err(where .. ": breach ohne flag")
                    else
                        for _, d in ipairs(diffs) do
                            local c = type(br.count) == "table" and br.count[d] or br.count
                            if type(c) ~= "number" or c < 1 or c > n then
                                err(where .. ": breach.count ungültig auf " .. d .. " (1 … zerstörbare Abschnitte)")
                            end
                        end
                    end
                    if ev.speed ~= nil then err(where .. ": Mauer mit eigenem speed (muss mit dem Boden ziehen)") end
                end
            end
            if ev.type == "obstacle" and ev.t then ruinEvents[#ruinEvents + 1] = ev end
            if ev.type == "emit" then                                   -- Anomalie (7.2, E-7-2)
                if not data.Patterns[ev.pattern] then err(where .. ": Muster unbekannt " .. tostring(ev.pattern)) end
                if type(ev.x) ~= "number" or type(ev.y) ~= "number" or ev.x < 0 or ev.x > R.fieldW or ev.y < 0
                    or ev.y > R.fieldH then err(where .. ": Anomalie außerhalb des Felds") end
                if ev.telegraph ~= nil and (type(ev.telegraph) ~= "number" or ev.telegraph < 0) then
                    err(where .. ": telegraph < 0")
                end
                if ev.wave ~= nil and not waves[ev.wave] then err(where .. ": wave → unbekannte Welle " .. tostring(ev.wave)) end
                if ev.flag ~= nil and type(ev.flag) ~= "string" then err(where .. ": flag kein Name") end
                if type(ev.y) == "number" and ev.y < R.fieldH * 0.4 then warn(where .. ": Anomalie im unteren Feld (Spielerbereich)") end
            end
            if ev.type == "hazard" then                                 -- Gefahr ohne Boss (8.1, E-8-1)
                if type(ev.zones) ~= "table" or #ev.zones == 0 then err(where .. ": Gefahr ohne zones") end
                for _, zd in ipairs(ev.zones or {}) do
                    local r = zd.r or ev.r or 40
                    if not zd.atPlayer and (type(zd.x) ~= "number" or type(zd.y) ~= "number" or zd.x < 0
                        or zd.x > R.fieldW or zd.y < 0 or zd.y > R.fieldH) then err(where .. ": Zone außerhalb des Felds") end
                    if type(r) ~= "number" or r <= 0 or r > R.fieldW / 4 then err(where .. ": Zonenradius ungültig") end
                    if zd.d ~= nil and (type(zd.d) ~= "number" or zd.d < 0) then err(where .. ": Zonenversatz d < 0") end
                end
                if ev.telegraph ~= nil and (type(ev.telegraph) ~= "number" or ev.telegraph < 0) then
                    err(where .. ": telegraph < 0")
                end
                if ev.damage ~= nil and (type(ev.damage) ~= "number" or ev.damage < 1) then err(where .. ": damage < 1") end
                if type(ev.source) ~= "string" then err(where .. ": Gefahr ohne source") else hazardSources[ev.source] = true end
                if ev.wave ~= nil and not waves[ev.wave] then err(where .. ": wave → unbekannte Welle " .. tostring(ev.wave)) end
            end
            if ev.type == "scroll" then                                 -- Bodentempo (8.2, E-8-3)
                if type(ev.speed) ~= "number" or ev.speed < 0 or ev.speed > 120 then err(where .. ": scroll.speed ungültig") end
                if ev.ramp ~= nil and (type(ev.ramp) ~= "number" or ev.ramp < 0) then err(where .. ": scroll.ramp < 0") end
            end
            if ev.after and not waves[ev.after] then err(where .. ": after → unbekannte Welle " .. tostring(ev.after)) end
            if ev.after and ev.after == ev.wave then err(where .. ": after verweist auf die eigene Welle") end
            if ev.type == "spawn" then
                if not ev.wave then err(where .. ": wave fehlt") end
                if not data.Enemies[ev.enemy] then err(where .. ": Gegner unbekannt " .. tostring(ev.enemy)) end
                if not data.Paths[ev.path] then err(where .. ": Pfad unbekannt " .. tostring(ev.path)) end
                if (ev.count or 1) < 1 then err(where .. ": count < 1") end
                if (ev.count or 1) > 1 and (ev.interval or 0) <= 0 then warn(where .. ": count > 1 ohne interval") end
                for _, a in ipairs(ev.attacks or {}) do
                    if not data.Patterns[a.pattern] then err(where .. ": Muster unbekannt " .. tostring(a.pattern)) end
                end
                if ev.variant ~= nil then
                    local def = data.Enemies[ev.enemy]
                    if not (def and def.variants and def.variants[ev.variant]) then
                        err(where .. ": Variante unbekannt " .. tostring(ev.variant))
                    end
                end
                for _, off in ipairs(ev.formation or {}) do
                    if type(off[1]) ~= "number" or type(off[2]) ~= "number" then err(where .. ": Formation ungültig") end
                end
                local pth = data.Paths[ev.path]
                if pth and pth.start and pth.start[2] < 0 then        -- Außenbahn auch mit Formationsversatz (E-9-1)
                    for _, off in ipairs(ev.formation or { { 0, 0 } }) do
                        local x = pth.start[1] + (off[1] or 0)
                        if x > BELOW_LANE and x < R.fieldW - BELOW_LANE then
                            err(where .. ": Einflug von unten mit Formation außerhalb der Außenbahn (x " .. x .. ")")
                        end
                    end
                end
                local sdef = data.Enemies[ev.enemy]
                if sdef and sdef.site then                            -- Hangartor (9.2): eins je Ereignis, mit Flag, am Boden
                    local mv = pth and pth.moves
                    if ev.flagOnKill == nil then err(where .. ": Ortsobjekt ohne flagOnKill") end
                    if not (mv and mv[#mv] and mv[#mv].kind == "ground") then err(where .. ": Ortsobjekt ohne Bodenpfad") end
                    sites = sites + 1
                end
                if ev.flagOnKill ~= nil and ((ev.count or 1) ~= 1 or ev.formation or ev["repeat"]) then
                    err(where .. ": flagOnKill nur bei count = 1 ohne Formation und ohne repeat")
                end
                local rep = ev["repeat"]
                if rep ~= nil then
                    repeats = repeats + 1
                    if type(rep) ~= "table" or not killFlags[rep.untilFlag] then
                        err(where .. ": repeat → untilFlag ist kein flagOnKill " .. tostring(type(rep) == "table" and rep.untilFlag))
                    else
                        if type(rep.every) ~= "number" or rep.every <= 0 then err(where .. ": repeat.every ≤ 0") end
                        if type(rep.reward) ~= "number" or rep.reward < 0 or rep.reward % 1 ~= 0 then
                            err(where .. ": repeat.reward keine ganze Zahl ≥ 0")
                        end
                        if ev.powerup ~= nil then err(where .. ": repeat mit festem Power-up") end
                    end
                end
                if ev.pair ~= nil then                                          -- Elitepaare (7.3, E-7-6)
                    if type(ev.pair) ~= "string" then err(where .. ": pair ist kein Name") end
                    if (ev.count or 1) ~= 1 or ev.formation or ev["repeat"] then
                        err(where .. ": pair nur bei count = 1 ohne Formation und ohne repeat")
                    end
                    pairCount[ev.pair] = (pairCount[ev.pair] or 0) + 1
                end
                -- Wiederbelebung und Balken (9.3, E-9-4): nur am Paar, Fenster je Schwierigkeit > 0, Marke ≥ Reaktionsfenster,
                -- beide Mitglieder gleich
                if ev.revive ~= nil or ev.bar ~= nil or ev.pair ~= nil then
                    if ev.pair == nil then err(where .. ": revive/bar nur an einem Paar (pair)") end
                    local key = tostring(ev.pair)
                    local rv = ev.revive
                    local sig = rv and ("" .. tostring(rv.warn)) or "-"
                    if rv ~= nil then
                        if type(rv.within) ~= "table" then err(where .. ": revive.within keine Tabelle je Schwierigkeit") end
                        for _, d in ipairs(diffs) do
                            local w = type(rv.within) == "table" and rv.within[d]
                            if not (type(w) == "number" and w > 0) then err(where .. ": revive.within." .. d .. " ≤ 0") end
                            sig = sig .. "/" .. tostring(w)
                            if type(rv.warn) ~= "number" or rv.warn < data.Difficulty[d].react then
                                err(where .. ": revive.warn < Reaktionsfenster (" .. d .. ")")
                            end
                        end
                        reviveCount = reviveCount + 1
                    end
                    if ev.bar ~= nil and type(ev.bar) ~= "string" then err(where .. ": bar ist kein Textschlüssel") end
                    sig = sig .. "|" .. tostring(ev.bar)
                    if reviveSig[key] ~= nil and reviveSig[key] ~= sig then err(where .. ": revive/bar im Paar ungleich") end
                    reviveSig[key] = sig
                end
                if ev.powerup ~= nil then
                    if not (PU and PU.kinds[ev.powerup]) then err(where .. ": Power-up unbekannt " .. tostring(ev.powerup)) end
                    if (ev.count or 1) ~= 1 or ev.formation then err(where .. ": Power-up nur bei count = 1 ohne Formation") end
                end
            end
        end
        RuinGaps(lid, L, ruinEvents)
        for pid, n in pairs(pairCount) do
            if n ~= 2 then err(("Level %s: Paar %s hat %d Gegner statt 2"):format(lid, tostring(pid), n)) end
        end
        if fights ~= (L.bosses or 0) then err(("Level %s: bosses = %s, aber %d Bosskämpfe"):format(lid, tostring(L.bosses), fights)) end
        if L.complete and L.complete.kind == "boss" and fights == 0 then err("Level " .. lid .. ": Abschluss boss ohne Bosskampf") end
        if L.complete and L.complete.kind == "flag" and not flags[L.complete.name] then
            err("Level " .. lid .. ": Abschluss flag – Flag wird nie gesetzt " .. tostring(L.complete.name))
        end
        if L.powerups and not (PU and PU.tables[L.powerups.table]) then
            err("Level " .. lid .. ": Droptabelle unbekannt " .. tostring(L.powerups.table))
        end
        if L.mission then
            if not MISSIONS[L.mission.kind] then err("Level " .. lid .. ": Missionsart unbekannt " .. tostring(L.mission.kind))
            elseif L.mission.kind == "killType" and not data.Enemies[L.mission.enemy] then
                err("Level " .. lid .. ": Missionsziel Gegner unbekannt " .. tostring(L.mission.enemy))
            elseif L.mission.kind == "minesCleared" and (Wv.SpawnCounts(L)[L.mission.enemy or "en07"] or 0) == 0 then
                err("Level " .. lid .. ": Mission minesCleared ohne Minen im Level")
            elseif L.mission.kind == "noMatrixDuring" and not (flags[L.mission.from] and flags[L.mission.to]) then
                err("Level " .. lid .. ": Mission noMatrixDuring – Flag from/to wird nie gesetzt")
            elseif L.mission.kind == "killWithin" and (next(killFlags) == nil or repeats == 0) then
                err("Level " .. lid .. ": Mission killWithin ohne Portalwirker (flagOnKill + repeat)")
            elseif L.mission.kind == "noShieldLossAfter" and not flags[L.mission.flag] then
                err("Level " .. lid .. ": Mission noShieldLossAfter – Flag wird nie gesetzt " .. tostring(L.mission.flag))
            elseif L.mission.kind == "pairWithin" and (next(pairCount) == nil
                or not (type(L.mission.seconds) == "number" and L.mission.seconds > 0)) then
                err("Level " .. lid .. ": Mission pairWithin ohne Paare oder ohne seconds > 0")
            elseif L.mission.kind == "noRevive" and reviveCount == 0 then
                err("Level " .. lid .. ": Mission noRevive ohne Paar mit revive")
            elseif L.mission.kind == "firstOpenKill" and sites == 0 then
                err("Level " .. lid .. ": Mission firstOpenKill ohne Ortsobjekt (site_*)")
            elseif L.mission.kind == "allPartsEachPhase" and not BossWithSpawn(L) then
                err("Level " .. lid .. ": Mission allPartsEachPhase ohne Boss mit Komponentensatz je Phase (spawn)")
            elseif L.mission.kind == "flagWithin" and not (flags[L.mission.from] and flags[L.mission.to]
                and type(L.mission.seconds) == "number" and L.mission.seconds > 0) then
                err("Level " .. lid .. ": Mission flagWithin – Flag from/to wird nie gesetzt oder seconds ≤ 0")
            elseif L.mission.kind == "noHitFrom" and not hazardSources[L.mission.source] then
                err("Level " .. lid .. ": Mission noHitFrom ohne Gefahr mit source " .. tostring(L.mission.source))
            elseif L.mission.kind == "partsBeforeSummons" and not BossSummonsFrom(L, L.mission.parts,
                                                                                    L.mission.summons) then
                err("Level " .. lid .. ": Mission partsBeforeSummons – Boss ohne diese Komponenten, ohne Beschwörung oder summons < 1")
            elseif L.mission.kind == "maxRegens" and (L.bosses or 0) == 0 then
                err("Level " .. lid .. ": Mission maxRegens ohne Boss")
            elseif L.mission.kind == "bossNoHullHit" and (L.bosses or 0) == 0 then
                err("Level " .. lid .. ": Mission bossNoHullHit ohne Boss")
            elseif L.mission.kind == "grazes" then                     -- E-7-8: erreichbar im Graze-Budget
                for _, d in ipairs(diffs) do
                    local cap = math.floor(Sc.LevelGrazeBudget(data, L, d) * R.grazeMissionMax)
                    if not (type(L.mission.count) == "number" and L.mission.count > 0) then
                        err("Level " .. lid .. ": Mission grazes ohne count")
                        break
                    elseif L.mission.count > cap then
                        err(("Level %s (%s): Mission grazes %d > %d %% des Graze-Budgets (%d)"):format(
                            lid, d, L.mission.count, math.floor(R.grazeMissionMax * 100 + 0.5), cap))
                    end
                end
            end
        end
        if not (L.starRatio and L.starRatio > 0 and L.starRatio < 1) then err("Level " .. lid .. ": starRatio ∉ (0, 1)") end
        if L.backdrop ~= nil and not BACKDROPS[L.backdrop] then                 -- Hintergrund je Level (9.0, E-9-2)
            err("Level " .. lid .. ": backdrop unbekannt " .. tostring(L.backdrop))
        end
        for _, k in ipairs({ "reserve", "waveHold" }) do
            if L[k] ~= nil and type(L[k]) ~= "boolean" then err("Level " .. lid .. ": " .. k .. " ist kein Wahrheitswert") end
        end
        CheckDeco(lid, L)                                                       -- platzierte Deko (11.5, E-11-3)
        -- Höchstpunktzahl
        local counts = Wv.SpawnCounts(L)
        info.spawnCounts[lid] = counts
        info.maxScore[lid] = {}
        for _, d in ipairs(diffs) do info.maxScore[lid][d] = Sc.LevelMaxScore(data, L, d) end
    end

    -- Simulation (Geisterlauf: Spieler unverwundbar, unbewegt, schießt nicht – prüft Zeitachse und Budgets)
    if opts.simulate and #errors == 0 then
        local Sim = ArcadiaNexus.AFA_Sim
        for lid, L in Each(data.Levels or {}) do
          if not opts.levels or opts.levels[lid] then          -- Pfad-Editor (11.6): nur betroffene Level
            info.sim[lid] = {}
            for _, d in ipairs(diffs) do
                local comp = compiled[d]
                local st = Sim.New(comp, lid, { seed = opts.seed or 1, ghost = true })
                local maxTicks = math.floor(((L.duration or 240) * 2) / R.dt)
                local r
                for _ = 1, maxTicks do
                    st.player.iframes = 1e9
                    r = Sim.Step(st, opts.input)
                    if r then break end
                end
                local s = st.stats
                local budget = data.Difficulty[d].budget
                info.sim[lid][d] = { result = r, ticks = st.tick, peakBullets = s.peakBullets, peakEnemies = s.peakEnemies,
                                     refused = s.refusedBullets + s.refusedEmitters + s.refusedEnemies + s.refusedObstacles,
                                     fairSkips = s.fairSkips, score = st.score.score, checksum = Sim.Checksum(st) }
                local where = ("Simulation %s (%s)"):format(lid, d)
                if r ~= "win" then
                    -- im Geisterlauf schießt niemand: Wellen enden nur durch Flucht. Endlos-Hover = Datenfehler.
                    err(where .. ": Level nicht abgeschlossen (" .. tostring(r) .. ")")
                end
                if s.peakBullets > budget then
                    err(("%s: Spitze %d Projektile > Budget %d"):format(where, s.peakBullets, budget))
                end
                if s.refusedBullets + s.refusedEmitters + s.refusedEnemies + s.refusedObstacles > 0 then
                    err(where .. ": abgewiesene Spawns")
                end
                if st.score.score - st.score.reserveScore > info.maxScore[lid][d] then err(where .. ": Punkte > Höchstpunktzahl") end
                if st.stats.peakEnemies > data.Difficulty[d].maxEnemies then err(where .. ": zu viele Gegner gleichzeitig") end
            end
          end
        end
    end

    return { ok = #errors == 0, errors = errors, warnings = warnings, info = info }
end

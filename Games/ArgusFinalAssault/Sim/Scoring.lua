local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Grundlegende Punkteberechnung (Phase 1a)
    Games/ArgusFinalAssault/Sim/Scoring.lua

    GDD §10.1 (Auftrag 02 §4.5, O-11). Alle Werte ganzzahlig. Schwierigkeitsfaktor f.points:
        Abschuss  = Gegnerpunkte × f (beim Spawn gerundet) – nur belohnungsfähige Spawns
        Streifer  = round(grazePoints × f) – nur bis zum Graze-Budget des Abschnitts; Matrixladung aus Streifern
                    höchstens grazeChargeCap je Abschnitt
        Ohne Hüllentreffer = round(Level × noHitBonusPerLevel × f), Mission = round(missionBonus × f),
        Boss = round(max(0, bossBonusMax − bossBonusPerHit × Treffer) × f) – unabhängig vom Ausbau.
    Drops: ganzzahlig je Abschuss; dropEvery n → ein Drop je n Abschüsse dieses Typs (Zähler je Typ).
    Nachschub (Remaster, Reserve.lua): Abschüsse zählen nur in reserveKills, Punkte in reserveScore (gedeckelt mit
                  ReserveCap, in score enthalten); Streifer seiner Projektile (Abschnitt RESERVE_SEG) zählen nicht.
    MaxScore liefert die Obergrenze aus den Daten (Validator, später validate im Ergebnisvertrag).
]]

local Sc = {}
ArcadiaNexus.AFA_Scoring = Sc

local floor = math.floor
local function Round(x) return floor(x + 0.5) end
Sc.Round = Round
Sc.RESERVE_SEG = -1

--- reserveCap: Obergrenze der Punkte aus Nachschub (Standard 0).
function Sc.New(rules, f, segBudgets, reserveCap)
    return {
        rules = rules, f = f,
        score = 0, killScore = 0, grazeScore = 0, bonusScore = 0,
        kills = 0, rewardKills = 0, escapes = 0,
        grazes = 0, grazesScored = 0,
        drops = 0, dropCount = {}, typeKills = {},
        segBudget = segBudgets or {}, segGraze = {}, segCharge = {},
        reserveScore = 0, reserveKills = 0, reserveCap = reserveCap or 0,
        grazeValue = Round(rules.grazePoints * f.points),
    }
end

--- Abschuss. Rückgabe: Punkte.
--- Ortsobjekte (9.2, E-9-3: site) zählen nicht als Abschuss und nicht je Typ, bringen aber Punkte und Drops.
function Sc.Kill(s, e)
    if e.reserve then
        local pts = math.min(e.points, s.reserveCap - s.reserveScore)
        s.reserveKills = s.reserveKills + 1
        s.reserveScore = s.reserveScore + pts
        s.score = s.score + pts
        return pts
    end
    if not e.site then s.kills = s.kills + 1 end
    if not e.reward then return 0 end
    if not e.site then
        s.rewardKills = s.rewardKills + 1
        s.typeKills[e.type] = (s.typeKills[e.type] or 0) + 1
    end
    s.score = s.score + e.points
    s.killScore = s.killScore + e.points
    if e.drop > 0 then
        local every = e.dropEvery or 1
        if every <= 1 then
            s.drops = s.drops + e.drop
        else
            local c = (s.dropCount[e.type] or 0) + 1
            if c >= every then
                c = 0
                s.drops = s.drops + e.drop
            end
            s.dropCount[e.type] = c
        end
    end
    return e.points
end

--- Streifer im Abschnitt seg. Rückgabe: Punkte, Matrixladung (Anteil einer Ladung, vor Ausbaufaktor).
function Sc.Graze(s, seg)
    if seg == Sc.RESERVE_SEG then return 0, 0 end
    s.grazes = s.grazes + 1
    local used = s.segGraze[seg] or 0
    local budget = s.segBudget[seg] or 0
    if used >= budget then return 0, 0 end
    s.segGraze[seg] = used + 1
    s.grazesScored = s.grazesScored + 1
    s.score = s.score + s.grazeValue
    s.grazeScore = s.grazeScore + s.grazeValue
    local r = s.rules
    local ch = s.segCharge[seg] or 0
    local add = r.grazeCharge
    if ch + add > r.grazeChargeCap then add = r.grazeChargeCap - ch end
    if add < 0 then add = 0 end
    s.segCharge[seg] = ch + add
    return s.grazeValue, add
end

--- Levelboni bei erfolgreichem Abschluss. Rückgabe: Summe.
function Sc.FinishBonuses(s, levelIndex, noHullHit, missionOk, bossHitsList)
    local r, f = s.rules, s.f.points
    local b = 0
    if noHullHit then b = b + Round(levelIndex * r.noHitBonusPerLevel * f) end
    if missionOk then b = b + Round(r.missionBonus * f) end
    for _, hits in ipairs(bossHitsList or {}) do
        local v = r.bossBonusMax - r.bossBonusPerHit * hits
        if v < 0 then v = 0 end
        b = b + Round(v * f)
    end
    s.bonusScore = s.bonusScore + b
    s.score = s.score + b
    return b
end

--- Höchstpunktzahl eines Levels (GDD §10.1). spawnPoints = Σ Punkte aller belohnungsfähigen Spawns (bereits mit
--- Faktor), grazeBudgetSum = Σ Graze-Budgets aller Abschnitte, bosses = Anzahl Bosse.
function Sc.MaxScore(rules, f, levelIndex, spawnPoints, grazeBudgetSum, bosses, hasMission)
    local p = f.points
    local m = spawnPoints + grazeBudgetSum * Round(rules.grazePoints * p)
    m = m + Round(levelIndex * rules.noHitBonusPerLevel * p)
    if hasMission then m = m + Round(rules.missionBonus * p) end
    m = m + (bosses or 0) * Round(rules.bossBonusMax * p)
    return m
end

--- Höchstpunktzahl eines Levels aus den Daten (Validator und Ergebnisvertrag rechnen gleich).
function Sc.LevelMaxScore(data, level, diff)
    local Wv = ArcadiaNexus.AFA_Waves
    local R, f = data.Rules, data.Difficulty[diff]
    local pts = 0
    for en, n in pairs(Wv.SpawnCounts(level)) do
        local def = data.Enemies[en]
        if def then pts = pts + n * Round(def.points * f.points) end
    end
    -- Varianten mit eigenen Punkten (8.3: Emitter 0): Differenz zum Typ
    for _, ev in ipairs(level.timeline) do
        local def = ev.type == "spawn" and ev.variant and data.Enemies[ev.enemy]
        local var = def and def.variants and def.variants[ev.variant]
        if var and var.points then
            local rep = ev["repeat"]
            local n = (ev.count or 1) * (ev.formation and #ev.formation or 1) * (rep and (rep.reward or 0) or 1)
            pts = pts + n * (Round(var.points * f.points) - Round(def.points * f.points))
        end
    end
    -- Beschwörungen der Bosse (6.5): nur das Belohnungsbudget zählt
    for _, ev in ipairs(level.timeline) do
        local bd = ev.type == "boss" and data.Bosses and data.Bosses[ev.boss]
        if bd then pts = pts + ArcadiaNexus.AFA_Boss.SummonMaxPoints(data, bd, diff) end
    end
    return Sc.MaxScore(R, f, level.index or 1, pts, Sc.LevelGrazeBudget(data, level, diff), level.bosses or 0,
                       level.mission ~= nil)
end

--- Obergrenze der Punkte aus Nachschub je Versuch (zusätzlich zur Höchstpunktzahl).
function Sc.ReserveCap(data, level, diff)
    local D = data.Reserve
    if not D or level.reserve == false or not (level.chapter and D.chapters[level.chapter]) then return 0 end
    return floor(Sc.LevelMaxScore(data, level, diff) * D.scoreShare)
end

--- Summe der Streifer-Budgets aller Abschnitte (Wellen und Bossphasen) eines Levels.
function Sc.LevelGrazeBudget(data, level, diff)
    local cw = ArcadiaNexus.AFA_Waves.Compile(level, data.Rules, data, diff)
    local budgetSum = 0
    for s = 1, cw.nseg do budgetSum = budgetSum + (cw.segBudgets[s] or 0) end
    return budgetSum
end

--- Punkteanteil der Streifer an der Höchstpunktzahl (volles Budget × Streiferpunkte).
function Sc.LevelGrazeMax(data, level, diff)
    return Sc.LevelGrazeBudget(data, level, diff) * Round(data.Rules.grazePoints * data.Difficulty[diff].points)
end

--- Argunit-Gutschrift einer Buchung (GDD §5.4, O-23): floor(drops × Faktor) einmal je Buchung, Boni ganzzahlig.
--- outcome: "firstWin" | "win" | "loss" | "abort".
Sc.ARGUNIT_FACTOR = { firstWin = 1, win = 0.5, loss = 0.25, abort = 0 }
function Sc.Argunit(outcome, drops, bonuses)
    local fct = Sc.ARGUNIT_FACTOR[outcome]
    if not fct then error("AFA scoring: unbekanntes Ergebnis " .. tostring(outcome)) end
    if fct == 0 then return 0 end
    local v = floor(drops * fct + 1e-9)
    if outcome ~= "loss" then v = v + (bonuses or 0) end
    return v
end

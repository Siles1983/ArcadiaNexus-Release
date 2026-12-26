local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Logic.lua
-- Reine Regeln von „Gallywix - Fistful of Fortune“ (docs/GDD/GallywixSlots/01_GDD.md §2–§6, 02 §3–§6): Linien,
-- Auszahlung, Schlag, Sichern, Boni, Rundenabschluss, Partieende, Ansicht, Ergebnisdaten, Spielstand prüfen.
-- Kein UI, kein Timer, keine Locale, keine WoW-API. Arbeitet auf einer Slot-Tabelle (02 §5.2); jede Funktion prüft
-- zuerst alle Vorbedingungen und ändert erst danach (Rückgabe nil = abgelehnt, nichts geändert).
-- Der Abnahmesimulator (_tools/gws/sim.lua) treibt genau diese Datei; _tools/gws_reference.py bildet sie unabhängig
-- nach (gleiche Zugreihenfolge, Suite gws_sim). Regeländerungen immer an beiden Stellen.

local D = ArcadiaNexus.GWS_Data
local R = ArcadiaNexus.GWS_Rng
local Lg = {}
ArcadiaNexus.GWS_Logic = Lg

Lg.SLOT_VERSION = 1
Lg.GAME_ID = "GALLYWIXSLOTS"

local floor, max = math.floor, math.max
local NSYM = #D.SYMBOLS
local BET_OK = {}
for _, b in ipairs(D.BETS) do BET_OK[b] = true end

-- ============================================================
-- Hilfen
-- ============================================================
local function Copy(t)
    local o = {}
    for i = 1, #t do o[i] = t[i] end
    return o
end

local function IsInt(v, lo, hi)
    return type(v) == "number" and v == floor(v) and v >= (lo or 0) and v <= (hi or 2147483647)
end

local COUNTER_KEYS = { "rounds", "busts", "jackpots", "jackpotLines", "jackpotLost", "bonusDyn", "bonusVault",
    "bonusFree", "freeSpins", "x5Wins", "bestPayout" }
Lg.COUNTER_KEYS = COUNTER_KEYS

local function NewCounters()
    local c = { strikeTry = { 0, 0, 0 }, strikeOk = { 0, 0, 0 } }
    for _, k in ipairs(COUNTER_KEYS) do c[k] = 0 end
    return c
end

-- ============================================================
-- Linien und Auszahlung
-- ============================================================

--- Linienfaktor in Viertel-Einheiten (GDD §3.4).
function Lg.LineFactorQ(a, b, c)
    if a == b and b == c and a <= D.WIN_SYMBOLS then return D.THREE_Q[a] end
    if a == b and a <= D.COINS then return D.PAIR_Q[a] end
    return 0
end

--- Bewertung eines Rasters: Linien (Viertel), Summe, Gallywix-Linien, Scatter-Zählung je Bonussymbol.
function Lg.Evaluate(grid)
    local lines, total, jl = {}, 0, 0
    for i, L in ipairs(D.LINES) do
        local a, b, c = grid[L[1]], grid[L[2]], grid[L[3]]
        local q = Lg.LineFactorQ(a, b, c)
        lines[i] = q
        total = total + q
        if a == D.GALLYWIX and b == a and c == a then jl = jl + 1 end
    end
    local sc = { clock = 0, vault = 0, dynamite = 0 }
    for i = 1, 9 do
        local s = grid[i]
        if s == D.CLOCK then sc.clock = sc.clock + 1
        elseif s == D.VAULT then sc.vault = sc.vault + 1
        elseif s == D.DYNAMITE then sc.dynamite = sc.dynamite + 1 end
    end
    return { lines = lines, totalQ = total, jackpotLines = jl, scatter = sc }
end

--- floor(Einsatz · Q · Zähler / (4 · Nenner)); stage = erfolgreiche Schläge 0..3.
function Lg.PayoutQ(bet, q, stage)
    local f = D.STAGE[(stage or 0) + 1]
    return floor(bet * q * f[1] / (4 * f[2]))
end

--- Bonusarten, die ein Raster beim Sichern auslösen würde, in Abwicklungsreihenfolge.
function Lg.Triggers(ev)
    local out = {}
    if ev.scatter.dynamite >= D.SCATTER then out[#out + 1] = "dyn" end
    if ev.scatter.vault >= D.SCATTER then out[#out + 1] = "vault" end
    if ev.scatter.clock >= D.SCATTER then out[#out + 1] = "free" end
    return out
end

local function DrawGrid(p)
    local g = {}
    for i = 1, 9 do g[i] = R.Weighted(p, D.WEIGHTS) end
    return g
end

-- ============================================================
-- Slot und Konto
-- ============================================================
function Lg.NewSlot()
    local st = NewCounters()
    st.partien, st.aborted = 0, 0
    return { v = Lg.SLOT_VERSION, capital = D.START_CAPITAL, peakCapital = D.START_CAPITAL, lastBet = D.BETS[1],
        stats = st, partie = nil }
end

--- "PARTIE" | "BANKRUPT" | "READY"
function Lg.Status(slot)
    if slot.partie then return "PARTIE" end
    if slot.capital < D.MIN_BET then return "BANKRUPT" end
    return "READY"
end

--- Vorbelegung: letzter Einsatz, sonst die höchste bezahlbare Stufe darunter (GDD §2.2); nil = nichts bezahlbar.
function Lg.DefaultBet(slot)
    if BET_OK[slot.lastBet] and slot.lastBet <= slot.capital then return slot.lastBet end
    local best
    for _, b in ipairs(D.BETS) do
        if b <= slot.capital and b < (slot.lastBet or 0) then best = b end
    end
    if not best then
        for _, b in ipairs(D.BETS) do if b <= slot.capital then best = b end end
    end
    return best
end

function Lg.SetBet(slot, bet)
    if slot.partie or not BET_OK[bet] or bet > slot.capital then return nil end
    slot.lastBet = bet
    return true
end

--- Kapital auf Start, Slotstatistik leer (nur ohne laufende Partie).
function Lg.ResetSlot(slot)
    if slot.partie then return nil end
    local fresh = Lg.NewSlot()
    slot.capital, slot.peakCapital, slot.lastBet, slot.stats = fresh.capital, fresh.peakCapital, fresh.lastBet,
        fresh.stats
    return true
end

-- Zähler in Partie und Slot gleichzeitig
local function Count(slot, key, n)
    n = n or 1
    local p = slot.partie
    p.counters[key] = p.counters[key] + n
    slot.stats[key] = slot.stats[key] + n
end

local function CountIdx(slot, key, i)
    local p = slot.partie
    p.counters[key][i] = p.counters[key][i] + 1
    slot.stats[key][i] = slot.stats[key][i] + 1
end

local function Credit(slot, amount, kind)
    local p = slot.partie
    slot.capital = slot.capital + amount
    p.roundPayout = p.roundPayout + amount
    if slot.capital > slot.peakCapital then slot.peakCapital = slot.capital end
    if slot.capital > p.peakCapital then p.peakCapital = slot.capital end
    if amount > p.counters.bestPayout then
        p.counters.bestPayout = amount
        p.best = { payout = amount, kind = kind }
    end
    if amount > slot.stats.bestPayout then slot.stats.bestPayout = amount end
end

local function CountJackpot(slot, lines)
    if lines > 0 then
        Count(slot, "jackpots")
        Count(slot, "jackpotLines", lines)
    end
end

local function Step(p, phase)
    p.phase = phase
    p.seq = p.seq + 1
end

-- ============================================================
-- Partie und Runde
-- ============================================================

--- Partiebeginn mit dem ersten Hebelzug (E-GS18): legt die Partie an und zieht Runde 1 in einem Schritt.
function Lg.Begin(slot, bet, seed, runId)
    if slot.partie or not BET_OK[bet] or bet > slot.capital or type(runId) ~= "string" or runId == "" then
        return nil
    end
    slot.lastBet = bet
    slot.partie = {
        runId = runId, ruleVersion = D.RULE_VERSION, bet = bet, startCapital = slot.capital, round = 0,
        phase = "ROUND_READY", seq = 0, rng = R.Seed(seed), roundPayout = 0, peakCapital = slot.capital,
        best = { payout = 0 }, counters = NewCounters(), bookedRound = 0, qi = 0,
    }
    return Lg.Pull(slot)
end

--- Bezahlte Runde: Einsatz genau einmal abbuchen, L und Raster ziehen (Zugreihenfolge 02 §2.2).
function Lg.Pull(slot)
    local p = slot.partie
    if not p or p.phase ~= "ROUND_READY" or p.round >= D.ROUNDS or slot.capital < p.bet then return nil end
    slot.capital = slot.capital - p.bet
    p.round = p.round + 1
    p.roundPayout = 0
    local L = R.Int(p, #D.LIMITS)
    p.cur = { L = D.LIMITS[L], k = 0, grid = DrawGrid(p) }
    p.secured, p.queue, p.qi, p.ended = nil, nil, 0, nil
    Count(slot, "rounds")
    Step(p, "SPINNING")
    return true
end

local function DoSecure(slot)
    local p = slot.partie
    local cur = p.cur
    local ev = Lg.Evaluate(cur.grid)
    local pay = Lg.PayoutQ(p.bet, ev.totalQ, cur.k)
    Credit(slot, pay, "round")
    if cur.k == D.MAX_STRIKES and pay > 0 then Count(slot, "x5Wins") end
    CountJackpot(slot, ev.jackpotLines)
    p.secured = { grid = Copy(cur.grid), stage = cur.k, payout = pay, lines = Copy(ev.lines),
        jackpotLines = ev.jackpotLines }
    -- Bonuszufälle beim Sichern ziehen und ablegen (Reihenfolge: Dynamit, Tresor, Freispiele)
    local queue = {}
    for _, kind in ipairs(Lg.Triggers(ev)) do
        if kind == "dyn" then
            local repl = {}
            for pos = 1, 9 do
                repl[pos] = (cur.grid[pos] == D.DYNAMITE) and R.Weighted(p, D.WEIGHTS, D.WIN_SYMBOLS) or 0
            end
            queue[#queue + 1] = { kind = "dyn", repl = repl, payout = 0, done = false }
            Count(slot, "bonusDyn")
        elseif kind == "vault" then
            local perm = { 1, 2, 3, 4, 5 }
            for i = D.VAULT_DOORS, 2, -1 do
                local j = R.Int(p, i)
                perm[i], perm[j] = perm[j], perm[i]
            end
            queue[#queue + 1] = { kind = "vault", perm = perm, picks = {}, payout = 0, done = false }
            Count(slot, "bonusVault")
        else
            queue[#queue + 1] = { kind = "free", i = 0, grids = {}, payouts = {}, payout = 0, done = false }
            Count(slot, "bonusFree")
        end
    end
    p.queue, p.qi = queue, 0
    Step(p, "SECURED")
end

--- Ende einer Animation: Ergebnisvorschau freigeben; nach dem dritten Erfolg automatisch sichern.
function Lg.Reveal(slot)
    local p = slot.partie
    if not p or (p.phase ~= "SPINNING" and p.phase ~= "STRIKING") then return nil end
    if p.cur.k >= D.MAX_STRIKES then
        DoSecure(slot)
    else
        Step(p, "PREVIEW")
    end
    return true
end

--- Schlag n = k + 1: Erfolg bei n ≤ L (neues Raster, Stufe n), sonst Totalausfall.
function Lg.Strike(slot)
    local p = slot.partie
    if not p or p.phase ~= "PREVIEW" or p.cur.k >= D.MAX_STRIKES then return nil end
    local cur = p.cur
    local n = cur.k + 1
    local hadJackpot = Lg.Evaluate(cur.grid).jackpotLines > 0
    CountIdx(slot, "strikeTry", n)
    if hadJackpot then Count(slot, "jackpotLost") end
    if n <= cur.L then
        CountIdx(slot, "strikeOk", n)
        cur.k = n
        cur.grid = DrawGrid(p)
        Step(p, "STRIKING")
    else
        cur.bust = true
        Count(slot, "busts")
        Step(p, "BUST")
    end
    return true
end

--- Niete in der Vorschau: keine Auszahlung und kein Bonus. Dann darf der Hebel die Runde beenden und neu ziehen
--- (E-GS12 präzisiert, Siles 2026-12-12: der Hebel schlägt nie und sichert nie einen Gewinn oder Bonus).
function Lg.IsBlank(slot)
    local p = slot and slot.partie
    if not p or p.phase ~= "PREVIEW" then return false end
    local ev = Lg.Evaluate(p.cur.grid)
    return Lg.PayoutQ(p.bet, ev.totalQ, p.cur.k) == 0 and #Lg.Triggers(ev) == 0
end

--- Aktuelles Ergebnis sichern (auch eine Niete): reguläre Auszahlung, Bonus-Warteschlange.
function Lg.Secure(slot)
    local p = slot.partie
    if not p or p.phase ~= "PREVIEW" then return nil end
    DoSecure(slot)
    return true
end

local function EndRound(slot)
    local p = slot.partie
    p.ended = (p.round >= D.ROUNDS or slot.capital < p.bet) or nil
    Step(p, "ROUND_DONE")
end

local function CurrentBonus(p)
    return p.queue and p.queue[p.qi]
end

local function ApplyDynamite(slot, entry)
    local p = slot.partie
    local old = p.secured.grid
    local new = {}
    for pos = 1, 9 do new[pos] = entry.repl[pos] > 0 and entry.repl[pos] or old[pos] end
    local evOld, evNew = Lg.Evaluate(old), Lg.Evaluate(new)
    local diffQ, diffs, newJackpot = 0, {}, 0
    for i = 1, #D.LINES do
        local d = max(0, evNew.lines[i] - evOld.lines[i])
        diffs[i] = d
        diffQ = diffQ + d
        if d > 0 and evNew.lines[i] == D.THREE_Q[D.GALLYWIX] then newJackpot = newJackpot + 1 end
    end
    local pay = floor(p.bet * diffQ / 4)
    entry.grid, entry.diffs, entry.payout, entry.jackpotLines, entry.done = new, diffs, pay, newJackpot, true
    CountJackpot(slot, newJackpot)
    Credit(slot, pay, "dyn")
end

--- Nächster Schritt der Bonus-Warteschlange; leer → Rundenabschluss.
function Lg.NextBonus(slot)
    local p = slot.partie
    if not p then return nil end
    local ph = p.phase
    if ph == "SECURED" or ph == "BONUS_DYNAMITE" then
        -- ok
    elseif ph == "BONUS_VAULT" or ph == "BONUS_FREE" then
        local e = CurrentBonus(p)
        if not (e and e.done) then return nil end
    else
        return nil
    end
    p.qi = p.qi + 1
    local e = CurrentBonus(p)
    if not e then
        EndRound(slot)
    elseif e.kind == "dyn" then
        ApplyDynamite(slot, e)
        Step(p, "BONUS_DYNAMITE")
    elseif e.kind == "vault" then
        Step(p, "BONUS_VAULT")
    else
        Step(p, "BONUS_FREE")
    end
    return true
end

--- Tresor öffnen (1…5, verschieden); nach der dritten Wahl einmal abgerundet gutschreiben.
function Lg.PickVault(slot, door)
    local p = slot.partie
    local e = p and CurrentBonus(p)
    if not p or p.phase ~= "BONUS_VAULT" or not e or e.done or not IsInt(door, 1, D.VAULT_DOORS) then return nil end
    for _, d in ipairs(e.picks) do if d == door then return nil end end
    e.picks[#e.picks + 1] = door
    if #e.picks >= D.VAULT_PICKS then
        local h = 0
        for _, d in ipairs(e.picks) do h = h + D.VAULT_H[e.perm[d]] end
        e.payout = floor(p.bet * h / 2)
        e.done = true
        Credit(slot, e.payout, "vault")
    end
    p.seq = p.seq + 1
    return true
end

--- Freidrehung i: ziehen und abrechnen in einem Schritt (Animation ist nur Darstellung).
function Lg.StartFreeSpin(slot)
    local p = slot.partie
    local e = p and CurrentBonus(p)
    if not p or p.phase ~= "BONUS_FREE" or not e or e.done then return nil end
    local g = DrawGrid(p)
    local ev = Lg.Evaluate(g)
    local pay = Lg.PayoutQ(p.bet, ev.totalQ, 0)
    e.i = e.i + 1
    e.grids[e.i], e.payouts[e.i] = g, pay
    e.payout = e.payout + pay
    if e.i >= D.FREE_SPINS then e.done = true end
    Count(slot, "freeSpins")
    CountJackpot(slot, ev.jackpotLines)
    Credit(slot, pay, "free")
    p.seq = p.seq + 1
    return true
end

--- Rundenabschluss nach Totalausfall (Boni gibt es dort keine).
function Lg.FinishRound(slot)
    local p = slot.partie
    if not p or p.phase ~= "BUST" then return nil end
    EndRound(slot)
    return true
end

--- Nach dem Rundenabschluss: nächste Runde möglich oder Partie zu Ende.
function Lg.ContinueRound(slot)
    local p = slot.partie
    if not p or p.phase ~= "ROUND_DONE" then return nil end
    Step(p, p.ended and "PARTIE_DONE" or "ROUND_READY")
    return true
end

--- Partie aus dem Slot nehmen (nach SavePending des Abschlusses, 02 §4.3).
function Lg.ClosePartie(slot)
    local p = slot.partie
    if not p or p.phase ~= "PARTIE_DONE" then return nil end
    slot.stats.partien = slot.stats.partien + 1
    slot.partie = nil
    return true
end

function Lg.CanAbort(slot)
    local p = slot.partie
    return p ~= nil and p.phase == "ROUND_READY" and p.round >= 1
end

--- Abbruch zwischen vollständig abgerechneten Runden: Kapital bleibt, Partie zählt nicht als abgeschlossen.
function Lg.Abort(slot)
    if not Lg.CanAbort(slot) then return nil end
    slot.stats.aborted = slot.stats.aborted + 1
    slot.partie = nil
    return true
end

-- ============================================================
-- Ergebnisdaten (02 §6.1)
-- ============================================================
local function Sum3(t) return t[1] + t[2] + t[3] end

--- kind = "STATS" (Zwischenstand) oder "FINAL" (Abschluss, nur in PARTIE_DONE).
function Lg.ResultData(slot, kind)
    local p = slot.partie
    if not p then return nil end
    local final = kind == "FINAL"
    if final and p.phase ~= "PARTIE_DONE" then return nil end
    if not final and p.phase ~= "ROUND_DONE" and p.phase ~= "ROUND_READY" and p.phase ~= "PARTIE_DONE" then
        return nil
    end
    local c = p.counters
    local net = slot.capital - p.startCapital
    local strikes = Sum3(c.strikeTry)
    local st = {
        net = net, rounds = c.rounds, busts = c.busts, jackpots = c.jackpots, jackpotLines = c.jackpotLines,
        jackpotLost = c.jackpotLost, bonusDyn = c.bonusDyn, bonusVault = c.bonusVault, bonusFree = c.bonusFree,
        bonuses = c.bonusDyn + c.bonusVault + c.bonusFree, freeSpins = c.freeSpins, x5Wins = c.x5Wins,
        bestPayout = c.bestPayout, peakCapital = slot.peakCapital, strikeOk = Sum3(c.strikeOk),
        noStrike = (final and strikes == 0) and 1 or 0,
        brokeEarly = (final and p.round < D.ROUNDS) and 1 or 0,
    }
    for i = 1, 3 do
        st["strikeTry" .. i] = c.strikeTry[i]
        st["strikeOk" .. i] = c.strikeOk[i]
    end
    local result = "STATS"
    if final then result = (net > 0 and "WIN") or (net < 0 and "LOSS") or "DRAW" end
    return {
        gameId = Lg.GAME_ID, runId = p.runId, ruleVersion = p.ruleVersion, difficulty = "bet" .. p.bet, bet = p.bet,
        result = result, score = final and max(net, 0) or 0, closed = final, round = p.round,
        startCapital = p.startCapital, finalCapital = slot.capital, stats = st,
    }
end

local STAT_FIELDS = { "net", "rounds", "busts", "jackpots", "jackpotLines", "jackpotLost", "bonusDyn", "bonusVault",
    "bonusFree", "bonuses", "freeSpins", "x5Wins", "bestPayout", "peakCapital", "strikeOk", "noStrike", "brokeEarly",
    "strikeTry1", "strikeTry2", "strikeTry3", "strikeOk1", "strikeOk2", "strikeOk3" }
Lg.STAT_FIELDS = STAT_FIELDS

--- Plausibilität einer Buchung (02 §6.1); old = früherer Beleg desselben Laufs (Monotonie).
function Lg.ValidResult(d, old)
    if type(d) ~= "table" or type(d.stats) ~= "table" or d.gameId ~= Lg.GAME_ID then return false end
    if type(d.runId) ~= "string" or d.runId == "" or not BET_OK[d.bet] or d.difficulty ~= "bet" .. d.bet then
        return false
    end
    local s = d.stats
    if not IsInt(s.net, -2147483647) then return false end
    for _, k in ipairs(STAT_FIELDS) do
        if k ~= "net" and not IsInt(s[k]) then return false end
    end
    if not IsInt(d.startCapital) or not IsInt(d.finalCapital) or d.finalCapital ~= d.startCapital + s.net then
        return false
    end
    if not IsInt(d.round, 1, D.ROUNDS) or s.rounds ~= d.round then return false end
    if s.net < -d.bet * s.rounds then return false end
    local busts = 0
    for n = 1, 3 do
        local try, ok = s["strikeTry" .. n], s["strikeOk" .. n]
        if ok > try then return false end
        if n == 1 and try > s.rounds then return false end
        if n > 1 and try > s["strikeOk" .. (n - 1)] then return false end
        busts = busts + try - ok
    end
    if busts ~= s.busts or s.strikeOk ~= s.strikeOk1 + s.strikeOk2 + s.strikeOk3 then return false end
    if s.bonuses ~= s.bonusDyn + s.bonusVault + s.bonusFree then return false end
    if s.freeSpins ~= s.bonusFree * D.FREE_SPINS then return false end
    if s.x5Wins > s.strikeOk3 or s.jackpotLines < s.jackpots or s.jackpotLines > 5 * s.jackpots then return false end
    if s.bestPayout > D.MAX_PAYOUT_PER_BET * d.bet then return false end
    if s.peakCapital < d.startCapital or s.peakCapital < d.finalCapital then return false end
    local closed = d.closed == true
    if closed then
        local want = (s.net > 0 and "WIN") or (s.net < 0 and "LOSS") or "DRAW"
        if d.result ~= want or d.score ~= max(s.net, 0) then return false end
        if s.noStrike ~= ((s.strikeTry1 == 0) and 1 or 0) then return false end
        if s.brokeEarly ~= ((d.round < D.ROUNDS) and 1 or 0) then return false end
    else
        if d.result ~= "STATS" or d.score ~= 0 or s.noStrike ~= 0 or s.brokeEarly ~= 0 then return false end
    end
    if old then
        local os = old.stats
        if type(os) ~= "table" or old.runId ~= d.runId or old.bet ~= d.bet or old.startCapital ~= d.startCapital then
            return false
        end
        if old.closed then
            if not closed or d.finalCapital ~= old.finalCapital or d.round ~= old.round then return false end
            for _, k in ipairs(STAT_FIELDS) do if os[k] ~= s[k] then return false end end
        else
            if d.round < old.round then return false end
            -- Gleiche Runde = gleicher Stand: nur der Abschluss darf noStrike/brokeEarly setzen (Suite replay_stats).
            if d.round == old.round then
                if d.finalCapital ~= old.finalCapital then return false end
                for _, k in ipairs(STAT_FIELDS) do
                    if k ~= "noStrike" and k ~= "brokeEarly" and os[k] ~= s[k] then return false end
                end
            end
            for _, k in ipairs(STAT_FIELDS) do
                if k ~= "net" and k ~= "noStrike" and k ~= "brokeEarly" and (os[k] or 0) > s[k] then return false end
            end
        end
    end
    return true
end

-- ============================================================
-- Ansicht für den Renderer (ohne L, ohne Zufallszustand, ohne verdeckte Werte)
-- ============================================================
function Lg.View(slot)
    local v = { status = Lg.Status(slot), capital = slot.capital, peakCapital = slot.peakCapital,
        bet = Lg.DefaultBet(slot), rounds = D.ROUNDS }
    local p = slot.partie
    if not p then
        v.phase = v.status
        return v
    end
    v.phase, v.seq, v.bet, v.round, v.runId = p.phase, p.seq, p.bet, p.round, p.runId
    v.startCapital, v.net, v.roundPayout, v.ended = p.startCapital, slot.capital - p.startCapital, p.roundPayout,
        p.ended == true
    v.canAbort = Lg.CanAbort(slot)
    v.devTouched = p.devTouched == true
    local cur = p.cur
    if cur then
        local ev = Lg.Evaluate(cur.grid)
        v.k, v.bust, v.grid, v.lines = cur.k, cur.bust == true, Copy(cur.grid), Copy(ev.lines)
        v.jackpotLines = ev.jackpotLines
        if p.phase == "PREVIEW" or p.phase == "SPINNING" or p.phase == "STRIKING" then
            v.preview = { payout = Lg.PayoutQ(p.bet, ev.totalQ, cur.k), bonuses = Lg.Triggers(ev) }
            v.preview.blank = p.phase == "PREVIEW" and v.preview.payout == 0 and #v.preview.bonuses == 0
        end
    end
    if p.secured then
        local s = p.secured
        v.secured = { grid = Copy(s.grid), stage = s.stage, payout = s.payout, lines = Copy(s.lines),
            jackpotLines = s.jackpotLines }
    end
    if p.queue then
        v.queue = {}
        for i, e in ipairs(p.queue) do
            local q = { kind = e.kind, done = e.done == true, active = (i == p.qi), payout = e.done and e.payout or nil }
            if i <= p.qi then
                if e.kind == "dyn" then
                    q.grid, q.diffs, q.jackpotLines = Copy(e.grid), Copy(e.diffs), e.jackpotLines
                    q.payout = e.payout
                elseif e.kind == "vault" then
                    q.picks, q.values = Copy(e.picks), {}
                    for _, d in ipairs(e.picks) do q.values[d] = D.VAULT_H[e.perm[d]] end
                    if e.done then
                        for d = 1, D.VAULT_DOORS do q.values[d] = D.VAULT_H[e.perm[d]] end
                    end
                else
                    q.i, q.grids, q.payouts = e.i, {}, Copy(e.payouts)
                    for j = 1, e.i do q.grids[j] = Copy(e.grids[j]) end
                    q.payout = e.payout
                end
            end
            v.queue[i] = q
        end
    end
    return v
end

-- ============================================================
-- Spielstand prüfen (02 §5.3): nicht reparieren, nur ja/nein + Grund
-- ============================================================
local function ValidGrid(g)
    if type(g) ~= "table" then return false end
    for i = 1, 9 do if not IsInt(g[i], 1, NSYM) then return false end end
    return g[10] == nil
end

local PHASES = { ROUND_READY = true, SPINNING = true, PREVIEW = true, STRIKING = true, BUST = true, SECURED = true,
    BONUS_DYNAMITE = true, BONUS_VAULT = true, BONUS_FREE = true, ROUND_DONE = true, PARTIE_DONE = true }

local function ValidCounters(c)
    if type(c) ~= "table" or type(c.strikeTry) ~= "table" or type(c.strikeOk) ~= "table" then return false end
    for _, k in ipairs(COUNTER_KEYS) do if not IsInt(c[k]) then return false end end
    for i = 1, 3 do
        if not IsInt(c.strikeTry[i]) or not IsInt(c.strikeOk[i]) or c.strikeOk[i] > c.strikeTry[i] then return false end
    end
    return true
end

local function ValidQueue(p)
    if p.queue == nil then return p.qi == 0 or p.qi == nil end
    if type(p.queue) ~= "table" or not IsInt(p.qi, 0, #p.queue + 1) or #p.queue > 3 then return false end
    local seen = {}
    for _, e in ipairs(p.queue) do
        if type(e) ~= "table" or seen[e.kind] or not IsInt(e.payout) then return false end
        seen[e.kind] = true
        if e.kind == "dyn" then
            if type(e.repl) ~= "table" then return false end
            for i = 1, 9 do if not IsInt(e.repl[i], 0, D.WIN_SYMBOLS) then return false end end
            if e.done and not ValidGrid(e.grid) then return false end
        elseif e.kind == "vault" then
            if type(e.perm) ~= "table" or type(e.picks) ~= "table" or #e.picks > D.VAULT_PICKS then return false end
            local have = {}
            for i = 1, D.VAULT_DOORS do
                local x = e.perm[i]
                if not IsInt(x, 1, D.VAULT_DOORS) or have[x] then return false end
                have[x] = true
            end
            local picked = {}
            for _, d in ipairs(e.picks) do
                if not IsInt(d, 1, D.VAULT_DOORS) or picked[d] then return false end
                picked[d] = true
            end
            if (e.done == true) ~= (#e.picks == D.VAULT_PICKS) then return false end
        elseif e.kind == "free" then
            if not IsInt(e.i, 0, D.FREE_SPINS) or type(e.grids) ~= "table" or type(e.payouts) ~= "table" then
                return false
            end
            for j = 1, e.i do if not ValidGrid(e.grids[j]) or not IsInt(e.payouts[j]) then return false end end
            if (e.done == true) ~= (e.i == D.FREE_SPINS) then return false end
        else
            return false
        end
    end
    return true
end

--- true oder false, grund
function Lg.ValidateSave(slot)
    if type(slot) ~= "table" or slot.v ~= Lg.SLOT_VERSION then return false, "version" end
    if not IsInt(slot.capital) or not IsInt(slot.peakCapital) or slot.peakCapital < slot.capital then
        return false, "capital"
    end
    if not BET_OK[slot.lastBet] then return false, "bet" end
    local st = slot.stats
    if not ValidCounters(st) or not IsInt(st.partien) or not IsInt(st.aborted) then return false, "stats" end
    local p = slot.partie
    if p == nil then return true end
    if type(p) ~= "table" or type(p.runId) ~= "string" or p.runId == "" then return false, "run" end
    if not IsInt(p.ruleVersion, 1) or not BET_OK[p.bet] or not IsInt(p.startCapital) then return false, "partie" end
    if not IsInt(p.round, 1, D.ROUNDS) or not PHASES[p.phase] or not IsInt(p.seq) then return false, "phase" end
    if not IsInt(p.rng, 1, R.MOD - 1) or not IsInt(p.roundPayout) or not IsInt(p.bookedRound, 0, D.ROUNDS) then
        return false, "partie"
    end
    if not IsInt(p.peakCapital) or not ValidCounters(p.counters) or p.counters.rounds ~= p.round then
        return false, "counters"
    end
    local cur = p.cur
    if type(cur) ~= "table" or not IsInt(cur.L, 1, 3) or not IsInt(cur.k, 0, D.MAX_STRIKES) or not ValidGrid(cur.grid) then
        return false, "round"
    end
    if cur.k > cur.L then return false, "round" end
    if (p.phase == "BUST") and not cur.bust then return false, "round" end
    if not ValidQueue(p) then return false, "bonus" end
    local needSecured = p.phase == "SECURED" or p.phase:find("^BONUS_") ~= nil
    if needSecured and (type(p.secured) ~= "table" or not ValidGrid(p.secured.grid) or not p.queue) then
        return false, "secured"
    end
    if p.phase:find("^BONUS_") then
        local e = p.queue[p.qi]
        local want = { BONUS_DYNAMITE = "dyn", BONUS_VAULT = "vault", BONUS_FREE = "free" }
        if not e or e.kind ~= want[p.phase] then return false, "bonus" end
    end
    return true
end

-- ============================================================
--  ShellGame – Logic.lua
--  Reine Spielregeln: Sequenzgenerierung, Fake-Moves,
--  Becher-State, Auswertung.
--  KEIN UI-Code hier.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.SHG_Logic = {}
local Logic = ArcadiaNexus.SHG_Logic

-- ── Schwierigkeitskonfiguration ───────────────────────────────
Logic.DIFFICULTY = {
    easy = {
        cups         = 3,
        swaps        = 5,
        swapDuration = 0.45,
        swapPause    = 0.20,
        fakes        = 0,
        payout       = 0.6,
        scoreFactor  = 1.0,
    },
    normal = {
        cups         = 3,
        swaps        = 9,
        swapDuration = 0.28,
        swapPause    = 0.12,
        fakes        = 0,
        payout       = 1.0,
        scoreFactor  = 1.5,
    },
    hard = {
        cups         = 4,
        swaps        = 14,
        swapDuration = 0.18,
        swapPause    = 0.06,
        fakes        = 4,
        payout       = 1.5,
        scoreFactor  = 2.0,
    },
}

-- ── Auszahlung und Tischlimit (docs/GDD/ShellGame/04_KONZEPT_Konten.md) ──
-- gs.rule 3: Auszahlung aus DIFFICULTY. Fehlt rule (Stände aus 1.3.0) oder ist sie 2, gilt die alte Auszahlung;
-- so wird eine dort entschiedene Runde noch nach alter Regel gebucht.
Logic.RULE       = 3
Logic.OLD_PAYOUT = { easy = 1.0, normal = 1.5, hard = 2.0 }
Logic.MIN_BET2   = 50   -- 25 Chips, zugleich die Schrittweite der Einsätze

function Logic:IsRule(rule) return rule == nil or rule == 2 or rule == self.RULE end

--- Rückzahlung eines Treffers in halben Chips, Einsatz eingeschlossen. Bei 25er-Schritten immer ganzzahlig.
function Logic:WinReturn2(bet2, difficulty, rule)
    local payout = rule == self.RULE and self.DIFFICULTY[difficulty].payout or self.OLD_PAYOUT[difficulty]
    return bet2 + math.floor(bet2 * payout + 0.5)
end

--- Tischlimit: 25 % des Kapitals, abgerundet auf 25er-Schritte, mindestens 25.
function Logic:Limit2(chips2)
    return math.max(self.MIN_BET2, math.floor(chips2 / (4 * self.MIN_BET2)) * self.MIN_BET2)
end

--- Einsatz der Knöpfe „Letzter Einsatz“, „Hälfte“ (halbes Tischlimit) und „Maximum“; nil ohne letzten Einsatz.
function Logic:PresetBet2(gs, kind)
    local limit = self:Limit2(gs.chips2)
    if kind == "max" then return limit end
    if kind == "half" then return math.max(self.MIN_BET2, math.floor(limit / (2 * self.MIN_BET2)) * self.MIN_BET2) end
    return kind == "last" and gs.lastBet2 and math.min(gs.lastBet2, limit) or nil
end

--- Werte der vier Chipstapel in ganzen Chips. Der erste bleibt 25, die anderen wachsen mit dem Tischlimit.
local CHIP_STEPS = { 1, 2.5, 5 }
function Logic:ChipValues(chips2)
    local limit, ladder = self:Limit2(chips2) / 2, { 50 }
    local base = 100
    while true do
        for _, step in ipairs(CHIP_STEPS) do
            local value = base * step
            if value > limit and #ladder >= 3 then
                local n = #ladder
                return { 25, ladder[n - 2], ladder[n - 1], ladder[n] }
            end
            ladder[#ladder + 1] = value
        end
        base = base * 10
    end
end

-- ── Gewinnserie ───────────────────────────────────────────────
-- Je Sieg in Folge 3 % schneller, nach jedem zweiten ein Tausch mehr, auf Schwer nach jedem dritten eine Täuschung mehr.
Logic.STREAK_CAP = 6

function Logic:Shuffle(difficulty, streak)
    local cfg = self.DIFFICULTY[difficulty] or self.DIFFICULTY.easy
    local n = math.min(streak or 0, self.STREAK_CAP)
    local speed = 1 - 0.03 * n
    return {
        cups         = cfg.cups,
        swaps        = cfg.swaps + math.floor(n / 2),
        fakes        = cfg.fakes > 0 and cfg.fakes + math.floor(n / 3) or 0,
        swapDuration = cfg.swapDuration * speed,
        swapPause    = cfg.swapPause * speed,
    }
end

-- ── Neues Spiel-State ─────────────────────────────────────────
function Logic:NewGameState(difficulty, chips, bet)
    local cfg = self.DIFFICULTY[difficulty] or self.DIFFICULTY.easy
    return {
        difficulty  = difficulty,
        cups        = cfg.cups,
        ballCup     = math.random(1, cfg.cups),  -- welcher Becher hat die Kugel (1-basiert)
        sequence    = {},
        guess       = nil,
        chips2      = (chips or 100) * 2,
        bet2        = (bet or 0) * 2,
        chips       = chips or 100,
        bet         = bet or 0,
        phase       = "BETTING",
        saveVersion = 2,
        rule        = self.RULE,
        streak      = 0,
        roundNo     = 0,
        cupAtSlot   = {},
        roundsPlayed  = 0,
        roundsWon     = 0,
        roundsLost    = 0,
        _gameOverFired = false,
    }
end

-- ── Misch-Sequenz generieren ──────────────────────────────────
-- Gibt eine Liste von Tausch-Schritten zurück.
-- Fake-Schritt: b == nil, aktualisiert ballCup NICHT.
function Logic:GenerateSequence(difficulty, streak)
    local cfg = self:Shuffle(difficulty, streak)
    local cupCount = cfg.cups
    local seq = {}

    -- Echte Tausche
    local lastA, lastB = -1, -1
    for _ = 1, cfg.swaps do
        local a, b
        for attempt = 1, 20 do
            a = math.random(1, cupCount)
            b = math.random(1, cupCount)
            if a ~= b and not (a == lastA and b == lastB) then break end
        end
        if a == b or (a == lastA and b == lastB) then
            -- Deterministic bounded fallback, even with a degenerate RNG.
            for x = 1, cupCount do
                for y = 1, cupCount do
                    if x ~= y and not (x == lastA and y == lastB) then a,b=x,y; break end
                end
                if a ~= b and not (a == lastA and b == lastB) then break end
            end
        end
        lastA, lastB = a, b
        table.insert(seq, {
            a        = a,
            b        = b,
            duration = cfg.swapDuration,
            pause    = cfg.swapPause,
            fake     = false,
        })
    end

    -- Fake-Moves einfügen (nur Schwer, an zufälligen Positionen)
    for _ = 1, cfg.fakes do
        local pos = math.random(1, #seq)
        table.insert(seq, pos, {
            a        = math.random(1, cupCount),
            b        = nil,
            duration = cfg.swapDuration * 0.5,
            pause    = cfg.swapPause    * 0.5,
            fake     = true,
        })
    end

    return seq
end

-- ── Becher tauschen (State aktualisieren) ─────────────────────
-- Only Logic/Engine apply steps; Renderer reports animation completion.
-- SwapCups: tauscht ballCup wenn er an einem der beiden Slots steht.
-- a und b sind SLOT-Indizes (identisch zur Sequenz).
function Logic:SwapCups(gs, slotA, slotB)
    gs.cupAtSlot[slotA], gs.cupAtSlot[slotB] = gs.cupAtSlot[slotB], gs.cupAtSlot[slotA]
    if gs.ballCup == slotA then
        gs.ballCup = slotB
    elseif gs.ballCup == slotB then
        gs.ballCup = slotA
    end
end

-- ── Score berechnen ───────────────────────────────────────────
function Logic:CalcScore(gs)
    return 0
end

function Logic:IsDifficulty(diff) return self.DIFFICULTY[diff] ~= nil end
function Logic:IsUnits(n) return type(n)=="number" and n==math.floor(n) and n>=0 and n<=2147483647 end
function Logic:Copy(value)
    if type(value)~="table" then return value end
    local out={}; for k,v in pairs(value) do out[k]=self:Copy(v) end; return out
end
function Logic:SyncAmounts(gs) gs.chips,gs.bet=gs.chips2/2,gs.bet2/2 end
function Logic:AdjustBet(gs,delta2)
    if gs.phase~="BETTING" or type(delta2)~="number" or delta2~=math.floor(delta2)
        or delta2==0 or delta2%50~=0 then return false end
    local nextBet=gs.bet2+delta2
    if nextBet<0 or nextBet>self:Limit2(gs.chips2) then return false end
    gs.bet2=nextBet; gs.betConfirmed=nextBet>=50; self:SyncAmounts(gs); return true
end
function Logic:PlacePreset(gs,kind)
    local bet2=gs.phase=="BETTING" and self:PresetBet2(gs,kind)
    if not bet2 then return false end
    gs.bet2=bet2; gs.betConfirmed=true; self:SyncAmounts(gs); return true
end
--- Geladener Tisch beim Setzen: Ab hier gilt die neue Regel. Ein Einsatz aus 1.3.0 über dem Tischlimit wird gesenkt, das Geld
--- liegt noch im Kapital.
function Logic:AdoptRule(gs)
    if gs.phase~="BETTING" then return end
    gs.rule,gs.streak=self.RULE,gs.streak or 0
    gs.bet2=math.min(gs.bet2,self:Limit2(gs.chips2)); self:SyncAmounts(gs)
end
function Logic:ResetBet(gs)
    if gs.phase~="BETTING" then return false end
    gs.bet2=0; gs.betConfirmed=false; self:SyncAmounts(gs); return true
end
function Logic:BeginRound(gs)
    if gs.phase~="BETTING" or gs.chips2<50 or gs.bet2<50 or gs.bet2%50~=0 or gs.bet2>self:Limit2(gs.chips2) then return false end
    if gs.chips2-gs.bet2+self:WinReturn2(gs.bet2,gs.difficulty,self.RULE)>2147483647 then return false end
    gs.rule,gs.lastBet2=self.RULE,gs.bet2
    gs.roundNo=gs.roundNo+1; gs.startChips2=gs.chips2; gs.chips2=gs.chips2-gs.bet2
    gs.ballCup=math.random(1,gs.cups); gs.guess=nil; gs.settled=false
    gs.return2,gs.net2,gs.reason,gs.resultData=nil,nil,nil,nil
    gs.cupAtSlot={}; for i=1,gs.cups do gs.cupAtSlot[i]=i end
    gs.phase="REVEAL"; self:SyncAmounts(gs); return true
end
function Logic:ApplyStep(gs,step)
    if gs.phase~="SHUFFLE" then return false end
    if not step.fake then self:SwapCups(gs,step.a,step.b) end
    return true
end
function Logic:Settle(gs,guess,reason)
    if gs.settled or (gs.phase~="REVEAL" and gs.phase~="SHUFFLE" and gs.phase~="GUESSING") then return false end
    if reason~="ABORT" and (gs.phase~="GUESSING" or not self:IsUnits(guess) or guess<1 or guess>gs.cups) then return false end
    gs.guess=guess; gs.reason=reason
    local won=reason~="ABORT" and guess==gs.ballCup
    gs.return2=won and self:WinReturn2(gs.bet2,gs.difficulty,gs.rule) or 0
    gs.streak=won and (gs.streak or 0)+1 or 0
    gs.net2=gs.return2-gs.bet2; gs.chips2=gs.chips2+gs.return2
    gs.roundsPlayed=gs.roundsPlayed+1
    gs.roundsWon=gs.roundsWon+(won and 1 or 0); gs.roundsLost=gs.roundsLost+(won and 0 or 1)
    gs.settled=true; gs.phase="RESULT_PENDING"; gs.sequence={}; self:SyncAmounts(gs); return true
end
function Logic:ResetRound(gs)
    if gs.phase~="RESULT" or gs.chips2<50 then return false end
    gs.lastBet2=gs.lastBet2 or gs.bet2                       -- Stände aus 1.3.0 kennen das Feld nicht
    gs.rule,gs.streak=self.RULE,gs.streak or 0
    gs.phase="BETTING"; gs.bet2=0; gs.betConfirmed=false; gs.settled=nil
    gs.guess,gs.return2,gs.net2,gs.startChips2,gs.reason,gs.resultData=nil,nil,nil,nil,nil,nil
    gs.sequence={}; gs.cupAtSlot={}; self:SyncAmounts(gs); return true
end
function Logic:ValidateSave(gs)
    if type(gs)~="table" or gs.saveVersion~=2 or not self:IsDifficulty(gs.difficulty)
        or gs.cups~=self.DIFFICULTY[gs.difficulty].cups or not self:IsUnits(gs.chips2) or not self:IsUnits(gs.bet2)
        or gs.bet2%50~=0 or gs.chips~=gs.chips2/2 or gs.bet~=gs.bet2/2
        or type(gs.tableId)~="string" or type(gs.runId)~="string" then return false end
    for _,key in ipairs({"roundNo","roundsPlayed","roundsWon","roundsLost"}) do if not self:IsUnits(gs[key]) then return false end end
    if gs.roundsPlayed~=gs.roundsWon+gs.roundsLost then return false end
    if not self:IsRule(gs.rule) or gs.streak~=nil and not self:IsUnits(gs.streak)
        or gs.lastBet2~=nil and (not self:IsUnits(gs.lastBet2) or gs.lastBet2<50 or gs.lastBet2%50~=0) then return false end
    if gs.phase=="BETTING" then return gs.bet2<=gs.chips2 and gs.chips2>=50 and gs.roundNo==gs.roundsPlayed end
    if gs.phase~="RESULT" and gs.phase~="GAMEOVER" and gs.phase~="RESULT_PENDING"
        and gs.phase~="REVEAL" and gs.phase~="SHUFFLE" and gs.phase~="GUESSING" then return false end
    if gs.roundNo<1 or gs.bet2<50 or not self:IsUnits(gs.startChips2) or gs.startChips2<gs.bet2
        or not self:IsUnits(gs.ballCup) or gs.ballCup<1 or gs.ballCup>gs.cups then return false end
    if type(gs.cupAtSlot)~="table" or #gs.cupAtSlot~=gs.cups then return false end
    local seen={}
    for _,index in ipairs(gs.cupAtSlot) do
        if not self:IsUnits(index) or index<1 or index>gs.cups or seen[index] then return false end
        seen[index]=true
    end
    if gs.phase=="REVEAL" or gs.phase=="SHUFFLE" or gs.phase=="GUESSING" then
        return not gs.settled and gs.chips2==gs.startChips2-gs.bet2 and gs.roundsPlayed==gs.roundNo-1
    end
    if not gs.settled or gs.roundsPlayed~=gs.roundNo or not self:IsUnits(gs.return2)
        or gs.net2~=gs.return2-gs.bet2 or gs.chips2~=gs.startChips2+gs.net2
        or (gs.reason~="GUESS" and gs.reason~="ABORT") then return false end
    if gs.reason=="GUESS" and (not self:IsUnits(gs.guess) or gs.guess<1 or gs.guess>gs.cups) then return false end
    local expected=gs.reason=="GUESS" and gs.guess==gs.ballCup and self:WinReturn2(gs.bet2,gs.difficulty,gs.rule) or 0
    return gs.return2==expected and (gs.phase=="RESULT_PENDING" or (gs.phase=="GAMEOVER")== (gs.chips2<50))
end

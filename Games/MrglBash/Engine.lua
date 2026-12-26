-- ArcadiaNexus – Games/MrglBash/Engine.lua
-- Sitzung, Zustände und Zeitablauf von Mrgl-Bash. Regeln liegen in Logic.lua, Darstellung im Renderer.
-- Zustände: IDLE → COUNTDOWN → PLAYING → GAMEOVER. Wertung über GAME_RESULT (Results.lua); eine gescheiterte
-- Buchung bleibt in gameSettings.MRGLBASH.pendingResults und wird beim nächsten Start nachgeholt.

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.MBH_Engine = {}
local E = ArcadiaNexus.MBH_Engine
local CFG = ArcadiaNexus.MBH_Config
local GAME_ID = CFG.GAME_ID

E.state = "IDLE"
E._round = nil
E._sessionId = nil
E.rng = nil              -- Tests setzen eine feste Folge; im Spiel math.random (GDD 7: kein fester Seed)

local _guard = ArcadiaNexus.TimerGuard.New()
E._timerGuard = _guard
E._loop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_MBH_Loop")

local function R() return ArcadiaNexus.MBH_Renderer end
local function S() return ArcadiaNexus.MBH_Settings end
local function Logic() return ArcadiaNexus.MBH_Logic end

-- Treffer-Sound je Murloc-Art: { Schalter, Eintrag in CFG.sounds }; alle übrigen Arten klingen wie „hit“.
local HIT_SOUND = {
    timer  = { "soundOnTimer", "timer" },
    bomb   = { "soundOnBomb", "bomb" },
    cookie = { "soundOnSpecial", "special" },
    finley = { "soundOnSpecial", "special" },
}
local HIT_DEFAULT = { "soundOnHit", "hit" }

local function PlayHitSound(murloc)
    local entry = HIT_SOUND[murloc.kind] or HIT_DEFAULT
    S():PlaySound(entry[1], CFG.sounds[entry[2]])
end

--- Offener Dialog, vor allem „Laufendes Spiel verlassen?“: Das Spiel wartet, Tasten gehen weiter (Audit 1.3.0, N-059).
function E:DialogOpen()
    local UI = ArcadiaNexus.UI
    return UI ~= nil and UI.IsInputOverlayOpen ~= nil and UI.IsInputOverlayOpen()
end
local function Held() return E:DialogOpen() end

--- Spielzeit: GetTime() ohne die Zeit unter offenen Rückfragen. Alle Zeitpunkte der Runde (endsAt, Auftauchen, Höhlen,
--- Murlocs) stammen aus ihr und wandern darum mit.
function E:_Now()
    return (self._heldSince or GetTime()) - (self._heldTotal or 0)
end

--- @return boolean  true, solange die Uhr steht
function E:_HoldClock()
    if self:DialogOpen() then
        self._heldSince = self._heldSince or GetTime()
        return true
    end
    if self._heldSince then
        self._heldTotal = (self._heldTotal or 0) + GetTime() - self._heldSince
        self._heldSince = nil
    end
    return false
end

--- Gehört `round` noch zur laufenden Sitzung?
function E:IsCurrent(round, sid)
    return self._round == round and ArcadiaNexus.GameSession:IsSession(self, sid or self._sessionId)
end

function E:GetRound() return self._round end

-- ============================================================
-- Start: Schwierigkeit und Overflow werden für die Runde festgehalten, dann Countdown 3–2–1 (GDD 7).
-- Während des Countdowns ist _round ein Platzhalter; ab Spielbeginn die Runde aus Logic.lua.
-- ============================================================
function E:StartGame(difficulty)
    if self._layoutEditing then return false end           -- Layout-Editor des Dev-Addons ist offen
    self:StopGame()
    self:FlushPendingResults()
    local previous = self._sessionId
    self._sessionId = ArcadiaNexus.Lifecycle:BeginGame(GAME_ID)
    if not self._sessionId then self._sessionId = previous; return false end
    local s = S()
    difficulty = s:NormalizeDifficulty(difficulty or s:Get("difficulty"))
    local d = CFG.difficulty[difficulty]
    local pending = {
        difficulty = difficulty,
        overflowEnabled = s:Get("overflow") ~= false,
        baseTime = d.roundTime,
        timeLeft = d.roundTime,
        score = 0,
        combo = 0,
        maxCombo = 0,
        countdown = CFG.rules.countdown,
    }
    self._round, self.state = pending, "COUNTDOWN"
    if R() then R():EnterCountdown(pending) end
    self:_CountdownStep(pending, self._sessionId)
    return true
end

function E:_CountdownStep(pending, sid)
    if not self:IsCurrent(pending, sid) or self.state ~= "COUNTDOWN" then return end
    if pending.countdown <= 0 then
        self:_BeginPlay(pending, sid)
        return
    end
    if R() then R():ShowCountdown(pending.countdown) end
    S():PlaySound("soundOnRound", CFG.sounds.tick)
    pending.countdown = pending.countdown - 1
    _guard:AfterHold(1, Held, function() E:_CountdownStep(pending, sid) end)
end

function E:_BeginPlay(pending, sid)
    self._heldSince, self._heldTotal = nil, 0
    local round = Logic():NewRound(pending.difficulty, pending.overflowEnabled, self:_Now(), self.rng)
    round.runId = ArcadiaNexus.LocalResults:NewRun(GAME_ID)
    self._round, self.state = round, "PLAYING"
    if R() then R():EnterPlay(round) end
    S():PlaySound("soundOnStart", CFG.sounds.start)
    self._loop:Start(function() E:_Tick() end, {
        stateCheck = function() return E.state == "PLAYING" and E:IsCurrent(round, sid) end,
    })
end

-- ============================================================
-- Je Frame: Logik fortschreiben, Ereignisse an den Renderer weitergeben.
-- ============================================================
function E:_Tick()
    local round = self._round
    if self.state ~= "PLAYING" or not round then return end
    if self:_HoldClock() then return end
    local now = self:_Now()
    local r = R()
    for _, ev in ipairs(Logic():Update(round, now)) do
        if ev.type == "spawn" then
            if r then r:OnSpawn(ev.murloc) end
            if ev.murloc.kind == "cookie" then S():PlaySound("soundOnEvent", CFG.sounds.cookie)
            elseif ev.murloc.kind == "finley" then S():PlaySound("soundOnEvent", CFG.sounds.finley) end
        elseif ev.type == "gone" then
            if r then r:OnGone(ev.murloc) end
        elseif ev.type == "overflow" then
            if r then r:OnOverflow() end
            S():PlaySound("soundOnEvent", CFG.sounds.overflow)
        elseif ev.type == "finish" then
            self:_Finish(ev.reason)
            return
        end
    end
    if r then r:Frame(round, now) end
end

-- ============================================================
-- Eingabe vom Renderer: Höhle unter dem Klick (nil = außerhalb aller Höhlen) und ob die Hitbox getroffen ist.
-- ============================================================
function E:OnFieldClick(holeIndex, onHitbox)
    local round = self._round
    if self.state ~= "PLAYING" or not round or self:_HoldClock() then return nil end
    local res = Logic():Click(round, self:_Now(), holeIndex, onHitbox)
    local r = R()
    if res.result == "hit" then
        PlayHitSound(res.murloc)
        if r then r:OnHit(res) end
    elseif res.result == "bomb" then
        PlayHitSound(res.murloc)
        if r then r:OnBomb(res) end
    elseif res.result == "fail" then
        S():PlaySound("soundOnFail", CFG.sounds.fail)
        if r then r:OnFail(holeIndex) end
    elseif res.result == "finley" then
        PlayHitSound(res.murloc)
        if r then r:OnHit(res) end
    end
    if r and res.result ~= "ignored" then r:UpdateHUD(round) end
    if res.finished then self:_Finish(res.finished) end
    return res
end

-- ============================================================
-- Ende
-- ============================================================
function E:_Finish(reason)
    local round = self._round
    if self.state ~= "PLAYING" or not round then return false end
    self.state = "GAMEOVER"
    self._loop:Stop()
    _guard:Cancel()
    round.reason = round.reason or reason
    if reason == "TIME" then round.timeLeft = 0 end
    self:_Book(round)
    -- Ergebnis-Empfänger können die Sitzung synchron beenden oder ersetzen.
    if self._round ~= round or self.state ~= "GAMEOVER" then return true end
    S():PlaySound("soundOnRound", CFG.sounds.finish)
    if R() then R():ShowGameOver(round) end
    return true
end

-- ============================================================
-- Wertung (PLAN_MRGLBASH Schritt 5)
-- ============================================================
function E.BuildResult(round)
    local st = round.stats
    return {
        gameId = GAME_ID, runId = round.runId, ruleVersion = 1,
        difficulty = Logic().VariantKey(round.difficulty, round.overflowEnabled),
        overflow = round.overflowEnabled, score = round.score, result = "WIN", reason = round.reason,
        stats = {
            hits = st.hits, maxCombo = round.maxCombo, cookieHits = st.hitsByKind.cookie,
            feintHits = st.hitsByKind.feint, overflowHits = st.overflowHits, fails = st.fails, bombs = st.bombs,
            finleyHit = round.reason == "FINLEY" and 1 or 0, bombEnd = round.reason == "BOMB" and 1 or 0,
            hardRound = round.difficulty == "HARD" and 1 or 0,
        },
    }
end

local function Pending()
    local settings = ArcadiaNexus.Persistence:GetGameSettings(GAME_ID)
    settings.pendingResults = settings.pendingResults or {}
    return settings.pendingResults
end

function E:_Book(round)
    if not round.runId or round.devTouched then return end           -- Dev-Eingriff: Runde ohne Wertung
    round.resultData = E.BuildResult(round)
    Pending()[round.runId] = round.resultData
    self:RetryResult(round)
end

function E:RetryResult(round)
    local data = round and round.resultData
    if not data or data.processed or self._booking then return false end
    self._booking = true
    ArcadiaNexus.Engine:Emit("GAME_RESULT", data)
    self._booking = false
    if data.processed then Pending()[data.runId] = nil end
    return data.processed == true
end

function E:FlushPendingResults()
    local list = Pending()
    for id, data in pairs(list) do
        ArcadiaNexus.Engine:Emit("GAME_RESULT", data)
        if data.processed then list[id] = nil end
    end
end

-- ============================================================
-- Dev-Einstieg (GDD-Abnahmekriterium 11): Bedienung im Dev-Addon, Schranke und Buchungsschutz hier.
-- kind = "cookie" | "finley" | "overflow". Nach einem Eingriff bucht die Runde nicht (devTouched).
-- ============================================================
function E:DevTrigger(kind)
    if not (ArcadiaNexus.IsDevMode and ArcadiaNexus.IsDevMode()) then return false end
    local round = self._round
    if self.state ~= "PLAYING" or not round then return false end
    local now, ok = self:_Now(), false
    if kind == "overflow" then
        ok = Logic():ForceOverflow(round, now)
        if ok then
            if R() then R():OnOverflow() end
            S():PlaySound("soundOnEvent", CFG.sounds.overflow)
        end
    elseif kind == "cookie" or kind == "finley" then
        ok = Logic():ForceSpecial(round, kind, now)
    end
    if ok then round.devTouched = true end
    return ok
end

--- Abbruch ohne Wertung (Beenden-Knopf, Fenster schließen, Verlassen).
function E:StopGame()
    self._loop:Stop()
    _guard:Cancel()
    if self._sessionId then
        ArcadiaNexus.Lifecycle:EndGame(GAME_ID, self._sessionId)
        self._sessionId = nil
    end
    self.state, self._round = "IDLE", nil
    if R() and R().CancelEffects then R():CancelEffects() end
end

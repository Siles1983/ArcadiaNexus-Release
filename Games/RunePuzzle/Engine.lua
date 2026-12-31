local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/Engine.lua
-- Ablauf von Rune Puzzle (docs/GDD/RunePuzzle/02_Umsetzungsvertrag.md §3): ein Lauf, gespeichert nach jedem Zug
-- (immer der finale Zustand, nie ein Animationsschritt), genau ein lokales Ergebnis je Lauf. Beim Spielende wird das
-- Ergebnis erst gesichert, dann der Spielstand gelöscht (V4). Keine Frames; der einzige Timer verzögert den Ergebniston.

local A = _G.ArcadiaNexus
local GAME_ID = "RUNEPUZZLE"
local E = { state = "IDLE", activeSlot = 1 }   -- ein Spielstand (save.slots = 1)
A.RP_Engine = E

E.MAX_SEGMENT = 6 * 3600   -- höchstens 6 h je Spielabschnitt (02 §3)

-- Eigene Klänge aus _tools/gen_rp_sounds.py, alles andere aus dem gemeinsamen Satz. Höchstens ein Ton je Zug.
local sounds = A.UI.Sounds.New({
    dir      = "Games\\RunePuzzle\\assets\\sounds\\",
    settings = function() return A.RP_Settings end,
    cues = {
        select    = { shared = "click",    switch = "soundOnPlace" },
        place     = { shared = "place",    switch = "soundOnPlace" },
        invalid   = { shared = "invalid",  switch = "soundOnPlace" },
        clear     = { file   = "rp_clear", switch = "soundOnClear" },
        multi     = { file   = "rp_multi", switch = "soundOnClear" },
        combo     = { file   = "rp_combo", switch = "soundOnCombo" },
        highscore = { shared = "win",      switch = "soundOnGameOver" },
        gameOver  = { shared = "lose",     switch = "soundOnGameOver" },
    },
})
-- Erst der letzte Zug, dann das Ergebnis (der Dialog kommt frühestens 0,75 s nach dem Zug). Verlassen bricht es ab, und jede
-- neue Partie geht über SaveAndPause.
local RESULT_DELAY = 0.35
local soundGuard = A.TimerGuard.New()

local function PlayResult(data)
    if data.localReplay then return end
    local cue = data.newHighscore and "highscore" or "gameOver"
    soundGuard:After(RESULT_DELAY, function() sounds:Play(cue) end)
end

--- Ton aus der Bedienung: Form wählen („select“) oder ungültig abgelegt („invalid“).
function E:PlayCue(name) sounds:Play(name) end

--- Ton eines Zugs nach GDD §9: Mehrfachauflösung vor Combo vor Auflösung vor Platzieren.
function E.MoveSound(ev)
    if ev.k >= 2 then return "multi" end
    if ev.k == 1 and ev.combo >= 3 then return "combo" end
    if ev.k == 1 then return "clear" end
    return "place"
end

-- ── Spielzeit ────────────────────────────────────────────────
function E:_Seconds()
    local total = self._seconds or 0
    if self._segmentStart then
        total = total + math.min(E.MAX_SEGMENT, math.max(0, GetTime() - self._segmentStart))
    end
    return math.floor(total)
end

function E:_CloseSegment()
    self._seconds = self:_Seconds()
    self._segmentStart = nil
end

-- ── Spielstand ───────────────────────────────────────────────
function E:_Snapshot()
    if self.state ~= "PLAYING" or not self.board then return true end
    local save = A.RP_Logic:Snapshot(self.board)
    save.runId, save.seconds = self.runId, self:_Seconds()
    return A.RP_Settings:SaveSlot(1, save)
end

function E:_EndSession(paused)
    if self._sessionId then
        if paused then A.Lifecycle:PauseGame(GAME_ID, self._sessionId) end
        A.Lifecycle:EndGame(GAME_ID, self._sessionId)
        self._sessionId = nil
    end
end

--- Lässt sich der gespeicherte Lauf fortsetzen? (gültige Form, Lauf vom Journal ausgegeben, noch kein Beleg)
function E:CanContinueSave(save)
    if not A.RP_Logic:ValidateSave(save) or type(save.runId) ~= "string" then return false end
    local serial = A.LocalResults:GetSerial(GAME_ID, save.runId)
    if not serial or A.LocalResults:GetReceipt(save.runId) then return false end
    local j = A.LocalResults:GetJournal()
    if not j.issued[save.runId] and serial <= j.retiredThrough then return false end
    return true
end

function E:HasSave()
    return self:CanContinueSave(A.RP_Settings:LoadSave())
end

--- Offene Ergebnisse nachbuchen (V4). Startet nie ein Spiel.
function E:RetryPending()
    local S = A.RP_Settings
    for id, data in pairs(S.Copy(S:GetPending())) do
        A.Engine:Emit("GAME_RESULT", data)
        if data.processed then S:ClearPending(id) end
    end
end

local function NewSeed()
    local t = GetServerTime and GetServerTime() or 0
    return (t % 1000003) * 2003 + math.random(1, 2000000)
end

--- config = { mode = "new"|"continue", overwrite = bool }. Ohne mode: fortsetzen, wenn möglich.
function E:StartGame(config)
    if self.board then return false end
    config = type(config) == "table" and config or {}
    local S, Lg = A.RP_Settings, A.RP_Logic
    local mode = config.mode
    if mode ~= nil and mode ~= "new" and mode ~= "continue" then return false end
    self:RetryPending()
    local save = S:LoadSave()
    local canContinue = self:CanContinueSave(save)
    if mode == nil then mode = (canContinue and not config.overwrite) and "continue" or "new" end
    local board, runId, seconds
    if mode == "continue" then
        if not canContinue then return false end
        board = Lg:Restore(save)
        if not board or board.over then return false end
        runId, seconds = save.runId, save.seconds or 0
    else
        if canContinue and not config.overwrite then return false end
        board = Lg:NewRun(config.seed or NewSeed())
        seconds = 0
    end
    local sid = A.Lifecycle:ClaimRestart(GAME_ID, self._sessionId)
    if not sid then return false end
    if mode ~= "continue" then runId = A.LocalResults:NewRun(GAME_ID) end
    self.board, self.runId, self._sessionId = board, runId, sid
    self._seconds, self._segmentStart = seconds, GetTime()
    self._lastResult, self._lastEvent = nil, nil
    self.state = "PLAYING"
    self:_Snapshot()
    A.Engine:Emit("RP_GAME_STARTED", self:GetView(), mode)
    A.LocalResults:Prune()
    return true
end

--- Sicht für die Darstellung (Kopie der Werte, keine Verweise auf den Logikzustand).
function E:GetView()
    local b = self.board
    if not b then return nil end
    local cells = {}
    for r = 1, A.RP_Logic.SIZE do
        cells[r] = {}
        for c = 1, A.RP_Logic.SIZE do cells[r][c] = b.cells[r][c] end
    end
    return { cells = cells, offer = { b.offer[1], b.offer[2], b.offer[3] }, playable = A.RP_Logic:Playable(b),
        score = b.score, combo = b.combo, comboMiss = b.comboMiss, over = b.over, best = self:GetBest(),
        stats = A.RP_Settings.Copy(b.stats) }
end

function E:GetBest()
    return A.ScoreManager:GetBestScore(GAME_ID, "normal") or 0
end

function E:Preview(slot, row, col)
    if self.state ~= "PLAYING" or not self.board then return nil end
    return A.RP_Logic:Preview(self.board, slot, row, col)
end

function E:CanPlace(slot, row, col)
    local b = self.board
    return self.state == "PLAYING" and b ~= nil and A.RP_Logic:CanPlace(b, b.offer[slot] or 0, row, col)
end

--- Form aus `slot` an (row, col). true bei Erfolg; Ereignis RP_PLACED(ev, view), am Ende RP_GAME_OVER.
function E:HandlePlace(slot, row, col)
    if self.state ~= "PLAYING" or not self.board then return false end
    local ev = A.RP_Logic:Place(self.board, slot, row, col)
    if not ev then return false end
    self._lastEvent = ev
    if not ev.over then
        self:_Snapshot()
        sounds:Play(E.MoveSound(ev))
        A.Engine:Emit("RP_PLACED", ev, self:GetView())
        return true
    end
    sounds:Play(E.MoveSound(ev))
    A.Engine:Emit("RP_PLACED", ev, self:GetView())
    self:_Finish()
    return true
end

--- Spielende (V4): Ergebnis sichern, Spielstand löschen, buchen. Bleibt beides aus, bleibt der Lauf offen.
function E:_Finish()
    self:_CloseSegment()
    local S = A.RP_Settings
    local data = A.RP_Logic:ResultData(self.board, self.runId, self._seconds)
    local saved = S:SavePending(data)
    if saved then S:DeleteSlot(1) end
    A.Engine:Emit("GAME_RESULT", data)
    if data.processed then
        S:ClearPending(self.runId)
        if not saved then S:DeleteSlot(1) end
    elseif not saved then
        -- Weder gebucht noch gesichert: Der Spielstand bleibt, RetryResult bucht nach.
        if GH_LogError then GH_LogError("RunePuzzle", "Ergebnis nicht gesichert, Spielstand bleibt erhalten") end
        self._pendingData = data
        self.state = "RESULT_PENDING"
        A.Engine:Emit("RP_RESULT_FAILED", self:GetView())
        return false
    end
    self._pendingData = nil
    self._lastResult = data
    self.state = "FINISHED"
    PlayResult(data)
    A.Engine:Emit("RP_GAME_OVER", self:GetView(), data)
    return true
end

function E:RetryResult()
    if self.state ~= "RESULT_PENDING" or not self._pendingData then return false end
    local S = A.RP_Settings
    local data = S.Copy(self._pendingData)
    local saved = S:SavePending(data)
    if saved then S:DeleteSlot(1) end
    A.Engine:Emit("GAME_RESULT", data)
    if not data.processed and not saved then
        A.Engine:Emit("RP_RESULT_FAILED", self:GetView())
        return false
    end
    if data.processed then S:ClearPending(self.runId); S:DeleteSlot(1) end
    self._pendingData, self._lastResult = nil, data
    self.state = "FINISHED"
    PlayResult(data)
    A.Engine:Emit("RP_GAME_OVER", self:GetView(), data)
    return true
end

function E:GetLastResult() return self._lastResult end

--- Speichern (nur laufende Partie), Sitzung pausieren und beenden. false, wenn das Speichern scheitert.
function E:SaveAndPause()
    soundGuard:Cancel()
    if not self.board then
        self:_EndSession(false)
        self.state = "IDLE"
        return true
    end
    if self.state == "PLAYING" then
        self:_CloseSegment()
        if self:_Snapshot() == false then
            self._segmentStart = GetTime()
            return false
        end
    end
    self:_EndSession(self.state == "PLAYING")
    self.board, self.runId, self._lastResult, self._lastEvent, self._pendingData = nil, nil, nil, nil, nil
    self._seconds, self._segmentStart = nil, nil
    self.state = "IDLE"
    A.Engine:Emit("RP_GAME_STOPPED")
    return true
end
function E:StopGame() return self:SaveAndPause() end

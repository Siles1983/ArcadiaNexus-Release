local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Engine.lua
-- Ablauf von Titan's Seal (nach dem Muster des früheren Codebreaker): eingefrorene Regeln, gespeicherte Eingaben und genau
-- ein lokales Ergebnis je Lauf. Das Ergebnis wird vor jeder Darstellung verbucht; scheitert die Buchung, bleibt der
-- Lauf in RESULT_PENDING und lässt sich wiederholen.

local A = _G.ArcadiaNexus
local GAME_ID = "TITANSSEAL"
local E = { state = "IDLE" }
A.TS_Engine = E

-- Eigene Klänge aus _tools/gen_ts_sounds.py, Setzen und Niederlage aus dem gemeinsamen Satz. Setzen, Prüfen,
-- Verriegelung und Niederlage spielt die Engine beim Ereignis; Ring und Tor gehören zur Öffnungssequenz und kommen
-- über E:PlayCue und E:StopSpin aus dem Renderer (04 §6.4, 02 §9).
local sounds = A.UI.Sounds.New({
    dir      = "Games\\TitansSeal\\assets\\sounds\\",
    settings = function() return A.TS_Settings end,
    cues = {
        place  = { shared = "place",     switch = "soundOnPlace" },
        check  = { file   = "ts_check",  switch = "soundOnSubmit" },
        unlock = { file   = "ts_unlock", switch = "soundOnSubmit" },
        spin   = { file   = "ts_spin",   switch = "soundOnSpin" },
        open   = { file   = "ts_open",   switch = "soundOnWin" },
        lose   = { shared = "lose",      switch = "soundOnLose" },
    },
})

--- Klang der Öffnungssequenz: Ring läuft an („spin“), Tor öffnet („open“).
function E:PlayCue(name) sounds:Play(name) end
--- Der Ringklang läuft so lange wie die Drehung; endet die Sequenz früher, endet auch er.
function E:StopSpin() sounds:Stop("spin", 100) end

--- Eine beendete Partie wird nicht mehr gespeichert, ihr Spielstand ist frei (PLAN_REMASTER_9, A1).
function E:_Snapshot()
    if not self.activeGame or self.activeGame.board.phase ~= "PLAYING" then return true end
    return A.TS_Settings:SaveGame(self.activeGame:Snapshot())
end

function E:_EndSession(paused)
    if self._sessionId then
        if paused then A.Lifecycle:PauseGame(GAME_ID, self._sessionId) end
        A.Lifecycle:EndGame(GAME_ID, self._sessionId)
        self._sessionId = nil
    end
end

function E:CanContinueSave(save)
    if not A.TS_Logic:ValidateSave(save) or (save.phase ~= "PLAYING" and not save.resultPending) then return false end
    local serial = A.LocalResults:GetSerial(GAME_ID, save.runId)
    if not serial then return false end
    local j, receipt = A.LocalResults:GetJournal(), A.LocalResults:GetReceipt(save.runId)
    if not receipt and not j.issued[save.runId] and serial <= j.retiredThrough then return false end
    if receipt and (save.phase == "PLAYING" or receipt.difficulty ~= save.difficulty
        or receipt.result ~= (save.phase == "WON" and "WIN" or "LOSS")) then return false end
    return true
end

function E:StartGame(config)
    if self.activeGame then return false end
    config = type(config) == "table" and config or {}
    local S = A.TS_Settings
    local mode = config.mode
    if mode ~= nil and mode ~= "new" and mode ~= "continue" then return false end
    S:CleanSlots()
    local save = S:LoadSave()
    if mode == nil then
        mode = (not config.overwrite and self:CanContinueSave(save)) and "continue" or "new"
    end
    local game = A.TS_Game:New()
    if mode == "continue" then
        if not self:CanContinueSave(save) or not game:Load(save) then return false end
    else
        local diff = config.difficulty or S:Get("difficulty")
        if not A.TS_Logic.CONFIGS[diff] then return false end
        if self:CanContinueSave(save) then
            if not config.overwrite then return false end
            -- Ein offenes Ergebnis wird vor dem Überschreiben gebucht oder als offen gesichert.
            if save.resultPending then self:StartGame({ mode = "continue" }); self:SaveAndPause() end
        end
        game:Init(diff)
    end
    local sid = A.Lifecycle:ClaimRestart(GAME_ID, self._sessionId)
    if not sid then return false end
    if mode ~= "continue" then game.runId = A.LocalResults:NewRun(GAME_ID) end
    self.activeGame, self.activeSlot = game, 1
    self.activeConfig = { difficulty = game.board.difficulty }
    self._lastResult = nil
    self._sessionId = sid
    self.state = game.board.phase == "PLAYING" and "PLAYING" or "RESULT_PENDING"
    self:_Snapshot()
    A.Engine:Emit("TS_GAME_STARTED", game:GetBoardState())
    if self.state == "RESULT_PENDING" then self:RetryResult() end
    A.LocalResults:Prune()
    return true
end

function E:_Edit(action, ...)
    if self.state ~= "PLAYING" or not self.activeGame then return false end
    local Lg = A.TS_Logic
    if Lg[action](Lg, self.activeGame.board, ...) ~= "ok" then return false end
    self:_Snapshot()
    if action == "SetSlot" then sounds:Play("place") end
    A.Engine:Emit("TS_INPUT_UPDATED", self.activeGame:GetBoardState(), action)
    return true
end
function E:HandleSetSlot(slot, rune) return self:_Edit("SetSlot", slot, rune) end
function E:HandleClearSlot(slot) return self:_Edit("ClearSlot", slot) end
function E:HandleClearGuess() return self:_Edit("ClearGuess") end
function E:HandleCopyPrevious() return self:_Edit("CopyPrevious") end

function E:IsLocked(slot)
    return self.activeGame ~= nil and A.TS_Logic:IsLocked(self.activeGame.board, slot)
end

function E:_Result()
    local game = self.activeGame
    local state = game:GetBoardState()
    local data = { gameId = GAME_ID, difficulty = state.difficulty, runId = game.runId,
        result = state.phase == "WON" and "WIN" or "LOSS", score = state.score,
        stats = { attemptCount = state.attemptCount } }
    if game.devTouched then
        -- Dev-Eingriff (Schritt 8): keine Buchung, keine Bestenliste, keine Erfolge; Anzeige mit „[DEV]“.
        data.dev, data.processed = true, true
    end
    A.TS_Settings:BookFinished(data)
    if not data.processed then
        game.resultPending = true
        self.state = "RESULT_PENDING"
        self:_Snapshot()
        A.Engine:Emit("TS_RESULT_FAILED")
        return false
    end
    game.resultPending = nil
    self._lastResult = data
    self.state = state.phase
    self:_Snapshot()
    -- Die Session bleibt bis SaveAndPause/StopGame, damit Tabwechsel und Hub-Hide den Ergebnisdialog über
    -- HandleRendererHide aufräumen.
    if not data.localReplay and state.phase ~= "WON" then sounds:Play("lose") end
    A.Engine:Emit(state.phase == "WON" and "TS_GAME_WON" or "TS_GAME_LOST", game:GetBoardState(), data)
    return true
end

function E:HandleSubmit()
    if self.state ~= "PLAYING" or not self.activeGame then return false end
    local board = self.activeGame.board
    local lockedBefore = 0
    for i = 1, board.codeLength do if A.TS_Logic:IsLocked(board, i) then lockedBefore = lockedBefore + 1 end end
    local result = self.activeGame:SubmitGuess()
    if result == "incomplete" then A.Engine:Emit("TS_INCOMPLETE"); return false end
    if result == "game_over" then return false end
    if result == "won" or result == "lost" then
        self.activeGame.resultPending = true
        self:_Snapshot()
        self.state = "RESULT_PENDING"
        return self:_Result()
    end
    self:_Snapshot()
    local green = A.TS_Logic:CountMarks(board.attempts[#board.attempts].marks)
    sounds:Play(green > lockedBefore and "unlock" or "check")
    A.Engine:Emit("TS_BOARD_UPDATED", self.activeGame:GetBoardState())
    return true
end

-- ============================================================
-- Dev-Einstiege (Schritt 8): Bedienung im Dev-Addon (Dev/TitansSealDebug.lua), Schranke und Buchungsschutz hier.
-- Eine so berührte Partie ist devTouched (auch nach dem Fortsetzen): kein GAME_RESULT, Marke „[DEV]“.
-- ============================================================
function E:_DevReady()
    return A.IsDevMode and A.IsDevMode() and self.state == "PLAYING" and self.activeGame ~= nil
end

--- Füllt die offenen Positionen: kind "solution" mit dem Code, "wrong" mit lauter falschen Runen (je Position
--- um `shift` versetzt, nie der Code).
function E:_DevGuess(kind, shift)
    local board, Lg = self.activeGame.board, A.TS_Logic
    for i = 1, board.codeLength do
        if not Lg:IsLocked(board, i) then
            local s = board.secretCode[i]
            board.currentGuess[i] = kind == "solution" and s or (s - 1 + (shift or 1)) % Lg.RUNE_COUNT + 1
        end
    end
end

--- Eingabe mit der Lösung ("solution") oder einer falschen Folge ("wrong") füllen; Prüfen bleibt beim Spieler.
function E:DevFill(kind)
    if not self:_DevReady() or (kind ~= "solution" and kind ~= "wrong") then return false end
    self.activeGame.devTouched = true
    self:_DevGuess(kind, 1)
    self:_Snapshot()
    A.Engine:Emit("TS_INPUT_UPDATED", self.activeGame:GetBoardState(), "DevFill")
    return true
end

--- Falsche Versuche einreichen, bis nur noch einer übrig ist (für die Niederlage-Sequenz).
function E:DevLastAttempt()
    if not self:_DevReady() then return false end
    local game, Lg = self.activeGame, A.TS_Logic
    local board = game.board
    if board.maxAttempts - #board.attempts <= 1 then return false end
    game.devTouched = true
    while board.maxAttempts - #board.attempts > 1 do
        self:_DevGuess("wrong", #board.attempts % (Lg.RUNE_COUNT - 1) + 1)
        Lg:SubmitGuess(board)
    end
    self:_Snapshot()
    A.Engine:Emit("TS_BOARD_UPDATED", game:GetBoardState())
    return true
end

--- Liefert den Code (Kopie); die Partie gilt danach als Dev-Partie.
function E:DevSecret()
    if not self:_DevReady() then return nil end
    self.activeGame.devTouched = true
    self:_Snapshot()
    A.Engine:Emit("TS_INPUT_UPDATED", self.activeGame:GetBoardState(), "DevSecret")
    local code = {}
    for i, v in ipairs(self.activeGame.board.secretCode) do code[i] = v end
    return code
end

function E:RetryResult()
    if self.state ~= "RESULT_PENDING" or not self.activeGame then return false end
    return self:_Result()
end

function E:SaveAndPause()
    if not self.activeGame then return true end
    if self:_Snapshot() == false then return false end
    self:_EndSession(true)
    self.activeGame, self.activeSlot, self.activeConfig, self._lastResult = nil, nil, nil, nil
    self.state = "IDLE"
    A.Engine:Emit("TS_GAME_STOPPED")
    return true
end
function E:StopGame() return self:SaveAndPause() end

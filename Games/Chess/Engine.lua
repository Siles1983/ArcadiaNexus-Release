--[[
    Games/Chess/Engine.lua
    Spiele-Tab: vs. KI. MP nur über HasMultiplayer() + Match-Runtime (6×6, 2 Sitze).
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.Chess_Engine = {}
local E = ArcadiaNexus.Chess_Engine

E._sessionId = nil
E.activeGame = nil
E.activeConfig = nil
E.aiPending = false
E.state = "IDLE"
E.mode = "hotseat"
E.match = nil
E._resultEmitted = false
E._mpSel = nil
E._mpLegal = nil

local _timerGuard = ArcadiaNexus.TimerGuard.New()
E._timerGuard = _timerGuard

-- Der letzte Zug bleibt still, dafür klingt das Ergebnis: im Match wie gegen die KI.
local sounds = ArcadiaNexus.UI.Sounds.New({
    dir      = "Games\\Chess\\assets\\sounds\\",
    settings = function() return ArcadiaNexus.Chess_Settings end,
    cues = {
        move         = { shared = "place",      switch = "soundOnMove" },
        captureEnemy = { file = "che_capture",  switch = "soundOnCaptureEnemy" },
        captureOwn   = { file = "che_lost",     switch = "soundOnCaptureOwn" },
        check        = { shared = "notice",     switch = "soundOnCheck" },
        win          = { shared = "win",        switch = "soundOnWin" },
        loss         = { shared = "lose",       switch = "soundOnLoss" },
        draw         = { shared = "draw",       switch = "soundOnDraw" },
    },
})

-- Rückgaben von MoveSelected und DoAIMove, die die Partie unentschieden beenden
local DRAWN = { stalemate = true, material = true, repetition = true, fifty = true }

local function Logic()
    return ArcadiaNexus.Chess_Logic
end

local function Notify()
    local R = ArcadiaNexus.Chess_Renderer
    local M = ArcadiaNexus.Match
    if M and M.NotifyGameView then
        M.NotifyGameView(E, "CHESS", function()
            if R and R.Render then R:Render() end
        end)
        return
    end
    if R and R.Render then R:Render() end
end

local function MatchOpts(engine)
    return Logic().MatchOpts(engine)
end

local function MyColor()
    local seat = E.match and E.match.seat or 1
    return (seat == 1) and "white" or "black"
end

--- MATCH-Töne (Altfehler aus 1.2.4, behoben 2026-11-15): genau ein Ton pro neuem Zug, wie im Spiel gegen die KI.
--- Erster Blick auf eine Partie (Start, Wiedereinstieg) und bloße Aktualisierungen bleiben stumm.
function E:_MatchMoveSound()
    local node = self.match
    local pub = node and node.GetPublicState and node:GetPublicState()
    if not pub then return end
    local mc = tonumber(pub.mc) or 0
    local captured = #(pub.cw or "") + #(pub.cb or "")
    if self._mpSoundNode ~= node then
        self._mpSoundNode, self._mpSoundMc, self._mpSoundCaptured = node, mc, captured
        return
    end
    if mc <= (self._mpSoundMc or 0) then return end
    local took = captured > (self._mpSoundCaptured or 0)
    self._mpSoundMc, self._mpSoundCaptured = mc, captured
    if Logic().IsFinished(pub) then return end  -- Ende: Ergebnisklang in OnMatchResult
    local st = Logic().BoardStateFromPublic(pub, node.seat or 1)
    local lm = st.lastMove
    local piece = lm and st.board[lm.toR] and st.board[lm.toR][lm.toC]
    if not piece then return end
    if piece.color == MyColor() then
        sounds:Play(took and "captureEnemy" or "move")
    elseif st.inCheck then
        sounds:Play("check")
    else
        sounds:Play(took and "captureOwn" or "move")
    end
end

function E:OnMatchPublic()
    local M = ArcadiaNexus.Match
    if M and M.HandleGamePublic then M.HandleGamePublic(self) end
    self:_MatchMoveSound()
    if self._mpSel then
        local st = self:GetBoardState()
        if not st or st.phase ~= "PLAYING" or st.turn ~= MyColor() then
            self._mpSel = nil
            self._mpLegal = {}
        end
    end
    Notify()
end

function E:OnMatchState(st)
    local M = ArcadiaNexus.Match
    if M and M.HandleGameState then
        M.HandleGameState(self, "CHESS", st, {
            onPlaying = function()
                self._mpSel = nil
                self._mpLegal = {}
            end,
        })
    end
    Notify()
end

function E:OnMatchReject(f)
    local M = ArcadiaNexus.Match
    if M and M.HandleGameReject then M.HandleGameReject(self, "CHESS", f) end
    Notify()
end

function E:OnMatchResult(node, resultId)
    if self._resultEmitted then return true end
    if self.match ~= node or not self._sessionId or node:GetState() ~= "FINISHED" then return end
    local board = self:GetBoardState()
    local result = (board and board.localResult) or "DRAW"
    local score = 0
    if result == "WIN" then score = 150
    elseif result == "DRAW" then score = 50 end
    local payload = {
        gameId = "CHESS",
        resultId = resultId,
        matchHost = node.hostKey,
        difficulty = "normal",
        score = score,
        result = result,
        resigned = board ~= nil and board.resigned == true, -- nicht in stats, sonst landet es in den Bestwerten
        stats = { moveCount = board and board.ownMoves or 0, vsHuman = 1 },
    }
    ArcadiaNexus.Engine:Emit("GAME_RESULT", payload)
    if payload.matchBooked ~= true then return false end
    self._resultEmitted = true
    sounds:Play(result == "WIN" and "win" or result == "LOSS" and "loss" or "draw")
    self:MaybeShowResult(board)
    return true
end

function E:MaybeShowResult(board)
    local R = ArcadiaNexus.Chess_Renderer
    if R and R.OnGameOver then R:OnGameOver(board or self:GetBoardState()) end
end

-- ============================================================
-- Spielstand gegen die KI (Roadmap 1.25, Schritt 5). MATCH wird nie gespeichert.
-- ============================================================
local WIN_SCORE = { easy = 100, normal = 150, hard = 200 }

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

function E:_SaveProgress()
    if self.mode ~= "hotseat" or self.match or not self.activeGame then return end
    local snap = self.activeGame:Snapshot()
    if not snap then return end
    snap.runId = self.activeGame.runId
    ArcadiaNexus.Chess_Settings:SaveSlot(1, snap)
end

--- Fortsetzbar: gültiger Stand, Lauf bekannt, noch kein Beleg.
function E:CanContinueSave(save)
    if not ArcadiaNexus.Chess_Game.ValidateSave(save) then return false end
    local LR = ArcadiaNexus.LocalResults
    return type(save.runId) == "string" and LR:GetSerial("CHESS", save.runId) ~= nil
        and LR:GetReceipt(save.runId) == nil
end

function E:RetryPending()
    local S = ArcadiaNexus.Chess_Settings
    for id, data in pairs(Copy(S:GetPending())) do
        ArcadiaNexus.Engine:Emit("GAME_RESULT", data)
        if data.processed then S:ClearPending(id) end
    end
end

--- Spielende gegen die KI: erst das Ergebnis sichern, dann den Spielstand löschen (wie Roadmap 1.25, Schritt 2).
function E:_Finish(result)
    local game = self.activeGame
    if not game then return end
    local diff = game.difficulty or "easy"
    local data = {
        gameId = "CHESS", difficulty = diff, ruleVersion = 1, runId = game.runId,
        score = result == "WIN" and (WIN_SCORE[diff] or 100) or result == "DRAW" and 50 or 0,
        result = result,
        -- Art des Remis: "stalemate" | "material" | "repetition" | "fifty" (Erfolg CHE_STALEMATE); steht nicht im Beleg.
        drawReason = result == "DRAW" and game.result or nil,
        stats = { moveCount = game.moveCount or 0 },
    }
    local S = ArcadiaNexus.Chess_Settings
    local saved = S:SavePending(data)
    if saved then S:DeleteSlot(1) end
    ArcadiaNexus.Engine:Emit("GAME_RESULT", data)
    if data.processed then
        S:ClearPending(data.runId)
        if not saved then S:DeleteSlot(1) end
    elseif not saved and GH_LogError then
        GH_LogError("Chess", "Ergebnis nicht gesichert, Spielstand bleibt erhalten")
    end
    self.resultData = data
end

--- Verlassen (Tabwechsel, Hub schließen): Partie gegen die KI speichern und Sitzung beenden.
function E:SaveAndPause()
    if self.mode == "hotseat" and not self.match then self:_SaveProgress() end
    self:StopGame()
end

function E:StartGame(config)
    config = config or {}
    self._mpSel = nil
    self._mpLegal = {}
    self.aiPending = false
    local mode = config.mode or "hotseat"
    if mode == "host" or mode == "join" or mode == "rejoin" then
        local M = ArcadiaNexus.Match
        if not M or not M.BeginNetworkedGame then
            self._notice = "nomp"
            Notify()
            return
        end
        M.BeginNetworkedGame(self, "CHESS", config, Notify, MatchOpts, {
            onBefore = function()
                if self.activeGame then
                    self.activeGame = nil
                    self.activeConfig = nil
                end
            end,
        })
        return
    end
    if self.match and not self.match._closed then return false end
    -- Partie gegen die KI: neu (config.overwrite bei vorhandenem Stand) oder fortsetzen (config.resume).
    local S = ArcadiaNexus.Chess_Settings
    self:RetryPending()
    local save = S:LoadSlot(1)
    local instance
    if config.resume then
        if not self:CanContinueSave(save) then return false end
        instance = ArcadiaNexus.Chess_Game:FromSave(save)
        if not instance then return false end
        instance.runId = save.runId
    else
        if save and not config.overwrite then return false end
        local difficulty = config.difficulty or (S and S:Get("difficulty")) or "easy"
        instance = ArcadiaNexus.Chess_Game:New()
        instance:Init({ difficulty = difficulty })
    end
    local previous = E._sessionId
    E._sessionId = ArcadiaNexus.Lifecycle:RestartGame("CHESS", E._sessionId)
    if not E._sessionId then E._sessionId = previous; return false end
    self.mode = mode
    self._resultEmitted = false
    self._notice = nil
    self:StopMatchQuiet()
    instance.runId = instance.runId or ArcadiaNexus.LocalResults:NewRun("CHESS")
    self.activeGame = instance
    self.activeConfig = { difficulty = instance.difficulty }
    self.resultData = nil
    self.state = "PLAYING"
    self.mode = "hotseat"
    self:_SaveProgress()

    ArcadiaNexus.Engine:Emit("CHE_GAME_STARTED", instance:GetBoardState())
    -- Gespeichert mit "KI am Zug": die KI zieht sofort weiter.
    if self.activeGame == instance and instance.turn == "black" then self:ScheduleAIMove() end
    return true
end

function E:SetReady(ready)
    local M = ArcadiaNexus.Match
    if M and M.SetEngineReady then M.SetEngineReady(self, ready) end
    Notify()
end

function E:TryStartMatch()
    local M = ArcadiaNexus.Match
    if M and M.TryEngineStart then M.TryEngineStart(self) end
    Notify()
end

function E:GetBoardState()
    if self.mode ~= "hotseat" and self.match then
        local seat = self.match.seat or 1
        local st = Logic().BoardStateFromPublic(self.match:GetPublicState(), seat)
        -- Eigene Züge für Buchung und Dialog: pub.mc zählt beide Seiten, Weiß beginnt (Audit 1.3.0, G-24).
        st.ownMoves = math.floor((st.moveCount + (seat == 1 and 1 or 0)) / 2)
        -- Entschieden ohne Matt heißt Aufgabe.
        if st.phase == "CHECKMATE" then
            st.resigned = not Logic():IsCheckmate(st.board, st.result == "white_wins" and "black" or "white")
        end
        if self._mpSel then
            st.selected = self._mpSel
            st.legalMoves = self._mpLegal or {}
        end
        return st
    end
    if self.activeGame then
        return self.activeGame:GetBoardState()
    end
    return nil
end

function E:HandleCellClick(r, c)
    if self.mode ~= "hotseat" and self.match then
        if self.state ~= "PLAYING" then return end
        local st = self:GetBoardState()
        if not st or st.phase ~= "PLAYING" then return end
        local myColor = MyColor()
        if st.turn ~= myColor then return end
        local L = Logic()
        local piece = L:GetPieceAt(st.board, r, c)
        if self._mpSel then
            local from = self._mpSel
            if piece and piece.color == myColor and not (from.r == r and from.c == c) then
                self._mpSel = { r = r, c = c }
                self._mpLegal = L:GetLegalMoves(st.board, r, c)
                Notify()
                return
            end
            if from.r == r and from.c == c then
                self._mpSel = nil
                self._mpLegal = {}
                Notify()
                return
            end
            local legal = false
            for _, m in ipairs(self._mpLegal or {}) do
                if m.toR == r and m.toC == c then
                    legal = true
                    break
                end
            end
            if not legal then
                self._mpSel = nil
                self._mpLegal = {}
                Notify()
                return
            end
            self.match:SendIntent("MOVE", { i = L.Cell(from.r, from.c), n = L.Cell(r, c) })
            self._mpSel = nil
            self._mpLegal = {}
            Notify()
            return
        end
        if piece and piece.color == myColor then
            self._mpSel = { r = r, c = c }
            self._mpLegal = L:GetLegalMoves(st.board, r, c)
            Notify()
        end
        return
    end

    if not self.activeGame then return end
    if self.aiPending then return end

    local game = self.activeGame
    local state = game:GetBoardState()
    if state.phase ~= "PLAYING" then return end

    if state.selected then
        local result = game:MoveSelected(r, c)
        local newState = game:GetBoardState()

        if result == "moved" or result == "captured" or result == "check" then
            sounds:Play(result == "captured" and "captureEnemy" or "move")
            self:_SaveProgress()
            ArcadiaNexus.Engine:Emit("CHE_MOVE_MADE", newState, result)
            self:ScheduleAIMove()

        elseif result == "checkmate" or DRAWN[result] then
            sounds:Play(result == "checkmate" and "win" or "draw")
            ArcadiaNexus.Engine:Emit("CHE_MOVE_MADE", newState, result)
            ArcadiaNexus.Engine:Emit("CHE_GAME_OVER", newState)
            self:_Finish(result == "checkmate" and "WIN" or "DRAW")

        elseif result == "selected" then
            ArcadiaNexus.Engine:Emit("CHE_PIECE_SELECTED", newState)

        else
            ArcadiaNexus.Engine:Emit("CHE_PIECE_DESELECTED", newState)
        end
    else
        local result = game:SelectPiece(r, c)
        local newState = game:GetBoardState()
        if result == "selected" then
            ArcadiaNexus.Engine:Emit("CHE_PIECE_SELECTED", newState)
        elseif result == "deselected" then
            ArcadiaNexus.Engine:Emit("CHE_PIECE_DESELECTED", newState)
        end
    end
end

function E:ScheduleAIMove()
    if self.mode ~= "hotseat" then return end
    if not self.activeGame then return end
    if self.aiPending then return end
    self.aiPending = true

    local sid = E._sessionId
    _timerGuard:After(0.4, function()
        if not ArcadiaNexus.GameSession:IsSession(E, sid) then
            E.aiPending = false
            return
        end
        if not self.activeGame then
            self.aiPending = false
            return
        end
        local result = self.activeGame:DoAIMove()
        self.aiPending = false
        local newState = self.activeGame:GetBoardState()

        if result == "checkmate" or DRAWN[result] then
            sounds:Play(result == "checkmate" and "loss" or "draw")
            ArcadiaNexus.Engine:Emit("CHE_AI_MOVE", newState, result)
            ArcadiaNexus.Engine:Emit("CHE_GAME_OVER", newState)
            self:_Finish(result == "checkmate" and "LOSS" or "DRAW")
            return
        end
        self:_SaveProgress()
        if result == "check" then
            sounds:Play("check")
            ArcadiaNexus.Engine:Emit("CHE_AI_MOVE", newState, result)
        elseif result == "captured" then
            sounds:Play("captureOwn")
            ArcadiaNexus.Engine:Emit("CHE_AI_MOVE", newState, result)
        else
            sounds:Play("move")
            ArcadiaNexus.Engine:Emit("CHE_AI_MOVE", newState, result)
        end
    end)
end

function E:HandleResign()
    if self.mode ~= "hotseat" and self.match then
        if self.state ~= "PLAYING" then return end
        self.match:SendIntent("RESIGN", {})
        Notify()
        return
    end
    if not self.activeGame then return end
    self.aiPending = false
    self.activeGame:Resign()
    local state = self.activeGame:GetBoardState()
    ArcadiaNexus.Engine:Emit("CHE_GAME_OVER", state)
    self:_Finish("LOSS")
end

function E:GetView()
    local lobbyPlayers = {}
    local pub
    local seat = 1
    if self.mode ~= "hotseat" and self.match then
        pub = self.match:GetPublicState() or Logic().EmptyPublic()
        seat = self.match.seat or 1
        if self.state == "LOBBY" then
            local seats = self.match.seats or {}
            local ready = self.match.ready or {}
            local seen = {}
            for i = 1, 2 do
                local k = seats[i]
                if k and k ~= "" and not seen[k] then
                    seen[k] = true
                    lobbyPlayers[#lobbyPlayers + 1] = {
                        key = k,
                        name = k:match("^([^-]+)") or k,
                        ready = ready[i] and true or false,
                        self = k == self.match.playerKey,
                    }
                end
            end
        end
    end
    return {
        state = self.state,
        mode = self.mode,
        pub = pub,
        seat = seat,
        mp = self.mode ~= "hotseat",
        isHost = self.match and self.match.isHost,
        matchState = self.match and self.match:GetState(),
        notice = self._notice,
        lobbyPlayers = lobbyPlayers,
    }
end

function E:HideView()
    local M = ArcadiaNexus.Match
    if M and M.HideEngineView then M.HideEngineView(self) end
end

function E:StopMatchQuiet()
    local M = ArcadiaNexus.Match
    if M and M.StopEngineMatch then M.StopEngineMatch(self) end
end

function E:StopGame()
    if E._sessionId then
        ArcadiaNexus.Lifecycle:EndGame("CHESS", E._sessionId)
        E._sessionId = nil
    end
    self:StopMatchQuiet()
    _timerGuard:Cancel()
    self.aiPending = false
    self.activeGame = nil
    self.activeConfig = nil
    self._mpSel = nil
    self._mpLegal = {}
    self.state = "IDLE"
    self.mode = "hotseat"
    ArcadiaNexus.Engine:Emit("CHE_GAME_STOPPED")
    Notify()
end

function E:Pause()
end

function E:Resume()
end

function E:EnterIdleState()
    local rnd = ArcadiaNexus.Chess_Renderer
    if rnd and rnd.EnterIdleState then
        rnd:EnterIdleState()
    end
end

function E:SaveState()
end

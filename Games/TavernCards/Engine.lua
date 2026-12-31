-- ============================================================
--  Tavern Cards – Engine.lua
--  State-Machine, Lifecycle, TimerGuard, GAME_RESULT
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.TC_Engine = {}
local E = ArcadiaNexus.TC_Engine

E._sessionId = nil
E.state = "IDLE"
E.gameState = nil
E.mode = "hotseat"
E.match = nil
E._resultEmitted = false
E._mpChar = nil

local _timerGuard = ArcadiaNexus.TimerGuard.New()
E._timerGuard = _timerGuard

--- Offener Dialog, vor allem „Laufendes Spiel verlassen?“: Das Spiel wartet, Tasten gehen weiter (Audit 1.3.0, N-059).
--- Gegen einen Mitspieler läuft die Partie weiter: Sie darf nicht einseitig stehen bleiben.
function E:DialogOpen()
    return self.mode == "hotseat" and self:QuestionOpen()
end
local function Held() return E:DialogOpen() end
--- Offener Dialog, auch gegen einen Mitspieler: Nur die Anzeige des Ergebnisses wartet, gebucht wird sofort.
function E:QuestionOpen()
    local UI = ArcadiaNexus.UI
    return UI ~= nil and UI.IsInputOverlayOpen ~= nil and UI.IsInputOverlayOpen()
end

-- Eigene Klänge aus _tools/gen_tc_sounds.py, der Rest aus dem gemeinsamen Satz.
local sounds = ArcadiaNexus.UI.Sounds.New({
    dir      = "Games\\TavernCards\\assets\\sounds\\",
    settings = function() return ArcadiaNexus.TC_Settings end,
    cues = {
        play    = { shared = "flip",     switch = "soundOnPlay" },      -- Zahlenkarte ablegen
        draw    = { shared = "card",     switch = "soundOnDraw" },      -- freiwillig ziehen
        shuffle = { file = "tc_shuffle", switch = "soundOnShuffle" },   -- Rundenbeginn, Ablage neu gemischt
        special = { file = "tc_special", switch = "soundOnSpecial" },   -- Sonderkarte
        uno     = { file = "tc_call",    switch = "soundOnLastCall" },  -- „Letzte Runde!“
        penalty = { shared = "invalid",  switch = "soundOnPenalty" },   -- Strafkarten, Anfechten, Erwischt
        win     = { shared = "win",      switch = "soundOnWin" },
        lose    = { shared = "lose",     switch = "soundOnLose" },
    },
})
-- Oft geschieht mehreres im selben Augenblick: letzte Karte und Ergebnis, Ziehen und Mischen, Ablegen und der Ruf eines
-- Gasts. Jeder weitere Klang wartet dann SOUND_STEP Sekunden länger. Verlassen, Lobby, neue Runde und neue Partie
-- brechen Wartendes ab.
local SOUND_STEP = 0.35
local soundGuard = ArcadiaNexus.TimerGuard.New()
local soundAt, soundStep

local function PlaySoundKey(key)
    local now = GetTime()
    if soundAt ~= now then soundAt, soundStep = now, 0 end
    if soundStep == 0 then
        if sounds:Play(key) then soundStep = 1 end      -- was abgeschaltet ist, lässt auch niemanden warten
    else
        soundGuard:After(soundStep * SOUND_STEP, function() sounds:Play(key) end)
        soundStep = soundStep + 1
    end
end
local function DropSounds()
    soundGuard:Cancel()
    soundAt = nil
end

local function MpLogic()
    return ArcadiaNexus.TC_Logic
end

--- Klang einer Aktion (Audit 1.3.0, N-081). Farbwahl, Passen und abgelaufene Frist bleiben stumm.
--- card: ausgespielte Karte; penalty: Es liegen Strafkarten an.
local function ActionSound(kind, card, penalty)
    if kind == "PLAY" then return card and card.type == "NUMBER" and "play" or "special" end
    if kind == "DRAW" then return penalty and "penalty" or "draw" end
    if kind == "UNO" then return "uno" end
    if kind == "ACCEPT" or kind == "CHALLENGE" or kind == "CATCH" then return "penalty" end
end

local function Numbers(text)
    local out = {}
    for token in (tostring(text or "") .. ","):gmatch("([^,]*),") do out[#out + 1] = tonumber(token:match("^%d+")) or 0 end
    return out
end

--- Klang im Mehrspieler: aus dem Vergleich zweier öffentlicher Stände, ohne eigene Nachricht. Der erste Blick auf eine
--- Partie (Start, Wiedereinstieg) und bloße Aktualisierungen bleiben stumm, das Ende klingt in OnMatchResult.
function E:_MatchSound()
    local node = self.match
    local pub = node and node.GetPublicState and node:GetPublicState()
    if not pub or not pub.top or pub.top == "" then return end
    local now = { node = node, matchId = node.matchId, hands = Numbers(pub.hs), calls = Numbers(pub.ev), pile = tonumber(pub.dc) or 0,
        penalty = (tonumber(pub.pd) or 0) > 0, picking = (tonumber(pub.pc) or 0) > 0,
        caller = tonumber(pub.uw) == 1 and tonumber(pub.uwp) or nil }
    local old = self._mpSound
    self._mpSound = now
    if not old or old.node ~= node or old.matchId ~= now.matchId or MpLogic().IsFinished(pub) then return end
    local played, drew, kind = false, false, nil
    for seat, count in ipairs(now.hands) do
        local before = old.hands[seat] or count
        played, drew = played or count < before, drew or count > before
    end
    if played then kind = "PLAY"
    elseif old.picking then kind = nil                      -- Farbe gewählt
    elseif old.caller then
        local seat = old.caller
        if (now.calls[seat] or 0) > (old.calls[seat] or 0) then kind = "UNO"
        elseif (now.hands[seat] or 0) > (old.hands[seat] or 0) then kind = "CATCH" end
    elseif drew then kind = "DRAW" end
    local key = ActionSound(kind, played and MpLogic().UnpackCard(pub.top) or nil, old.penalty)
    if key then PlaySoundKey(key) end
    if now.pile > old.pile then PlaySoundKey("shuffle") end
end

function E:_InvalidateTimers()
    _timerGuard:Cancel()
    E._unoPending = false
    E._unoToken = (E._unoToken or 0) + 1
end

function E:_SetState(newState)
    E.state = newState
    local R = ArcadiaNexus.TC_Renderer
    if R and R.OnStateChanged then R:OnStateChanged(newState) end
end

function E:_NotifyBoard()
    local M = ArcadiaNexus.Match
    if E.mode ~= "hotseat" and M and M.NotifyGameView then
        M.NotifyGameView(E, "TAVERNCARDS", function()
            local R = ArcadiaNexus.TC_Renderer
            if R and R.Render then R:Render() end
        end)
        return
    end
    if E.mode ~= "hotseat" then
        local R = ArcadiaNexus.TC_Renderer
        if R and R.Render then R:Render() end
        return
    end
    local R = ArcadiaNexus.TC_Renderer
    if R and R.UpdateBoard then R:UpdateBoard(E.gameState) end
end

function E:_BuildConfig(config)
    local S = ArcadiaNexus.TC_Settings
    local playerCharacter = (config and config.playerCharacter) or S:Get("playerCharacter")
    if not (config and config.playerCharacter) and S:Get("randomPlayerCharacter") then
        playerCharacter = ArcadiaNexus.TC_Guests:Random()
    end
    return {
        difficulty      = (config and config.difficulty) or S:Get("difficulty"),
        aiCount         = (config and config.aiCount) or S:Get("aiCount"),
        gameMode        = (config and config.gameMode) or S:Get("gameMode"),
        pointTarget     = (config and config.pointTarget) or S:Get("pointTarget"),
        theme           = (config and config.theme) or S:Get("theme"),
        playerCharacter = playerCharacter,
        rules           = S:Get("rules"),
    }
end

local function MatchOpts(engine)
    return MpLogic().MatchOpts(engine)
end

function E:MaybeScheduleUno()
    if not self.match or not self.match.isHost then return end
    local hid = self.match._hostHidden
    if type(hid) ~= "table" or not hid.unoWindow or hid.unoWindow.resolved then
        return
    end
    if self._unoPending then return end
    self._unoPending = true
    local sid = E._sessionId
    local tok = (self._unoToken or 0) + 1
    self._unoToken = tok
    _timerGuard:After(3, function()
        if tok ~= E._unoToken then return end
        E._unoPending = false
        if not ArcadiaNexus.GameSession:IsSession(E, sid) then return end
        if not E.match or not E.match.isHost then return end
        local h = E.match._hostHidden
        if type(h) ~= "table" or not h.unoWindow or h.unoWindow.resolved then return end
        E.match:SendIntent("UNO_EXPIRE", {})
        E:_NotifyBoard()
    end)
end

function E:OnMatchPublic()
    local M = ArcadiaNexus.Match
    if M and M.HandleGamePublic then M.HandleGamePublic(self) end
    if self.match and self.match.isHost then
        local hid = self.match._hostHidden
        if type(hid) == "table" and hid.unoWindow and not hid.unoWindow.resolved then
            self:MaybeScheduleUno()
        else
            self._unoPending = false
            self._unoToken = (self._unoToken or 0) + 1
        end
    end
    self:_MatchSound()
    self:_NotifyBoard()
end

function E:OnMatchState(st)
    DropSounds()
    local M = ArcadiaNexus.Match
    if M and M.HandleGameState then
        M.HandleGameState(self, "TAVERNCARDS", st, {
            onPlaying = function()
                self._unoPending = false
                local R = ArcadiaNexus.TC_Renderer
                local gs = self:GetBoardState()
                if R and R.OnGameStarted then R:OnGameStarted(gs) end
            end,
        })
    end
    self:_NotifyBoard()
end

-- Von Core/Match/API.lua EndGameClient beim Matchende gerufen (M-02): offenen UNO-Ruf verwerfen.
function E:_OnMatchEnded()
    DropSounds()
    self._unoPending = false
end

function E:OnMatchReject(f)
    local M = ArcadiaNexus.Match
    if M and M.HandleGameReject then M.HandleGameReject(self, "TAVERNCARDS", f) end
    self:_NotifyBoard()
end

function E:OnMatchResult(node, resultId)
    if self._resultEmitted then return true end
    if self.match ~= node or not self._sessionId or node:GetState() ~= "FINISHED" then return end
    local board = self:GetBoardState()
    local result = (board and board.result) or "LOSS"
    local payload = {
        gameId = "TAVERNCARDS",
        resultId = resultId,
        matchHost = node.hostKey,
        difficulty = "match",
        score = 0,
        result = result,
        stats = (function() local st=board and board.stats or {}; st.vsHuman=1; return st end)(),
    }
    ArcadiaNexus.Engine:Emit("GAME_RESULT", payload)
    if payload.matchBooked ~= true then return false end
    self._resultEmitted = true
    PlaySoundKey(result == "WIN" and "win" or "lose")
    local R = ArcadiaNexus.TC_Renderer
    if R and R.ShowMatchResult then
        R:ShowMatchResult(result, board)
    end
    return true
end

function E:SetReady(ready)
    local M = ArcadiaNexus.Match
    if M and M.SetEngineReady then M.SetEngineReady(self, ready) end
    self:_NotifyBoard()
end

function E:TryStartMatch()
    local M = ArcadiaNexus.Match
    if M and M.TryEngineStart then M.TryEngineStart(self) end
    self:_NotifyBoard()
end

function E:GetBoardState()
    if self.mode ~= "hotseat" and self.match then
        local priv = self.match.GetPrivateState and self.match:GetPrivateState()
        return MpLogic().BoardStateFromMatch(self.match:GetPublicState(), priv, self.match.seat or 1, self.match.seats)
    end
    return self.gameState
end

function E:GetView()
    local lobbyPlayers = {}
    local pub
    local seat = 1
    if self.mode ~= "hotseat" and self.match then
        pub = self.match:GetPublicState() or MpLogic().EmptyPublic()
        seat = self.match.seat or 1
        if self.state == "LOBBY" then
            local seats = self.match.seats or {}
            local ready = self.match.ready or {}
            local seen = {}
            for i = 1, 4 do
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
    DropSounds()
    local M = ArcadiaNexus.Match
    if M and M.HideEngineView then M.HideEngineView(self) end
end

function E:StopMatchQuiet()
    local M = ArcadiaNexus.Match
    if M and M.StopEngineMatch then M.StopEngineMatch(self) end
end

function E:CanContinueSave(gs)
    if not ArcadiaNexus.TC_Logic:ValidateSave(gs) or gs.phase=="FINISHED" then return false end
    local LR=ArcadiaNexus.LocalResults; local serial=LR:GetSerial("TAVERNCARDS",gs.runId)
    if not serial then return false end
    local j,r=LR:GetJournal(),LR:GetReceipt(gs.runId)
    if not r and not j.issued[gs.runId] and serial<=j.retiredThrough then return false end
    if r and (gs.phase~="RESULT_PENDING" or r.result~=gs.result or r.difficulty~="solo_"..gs.difficulty) then return false end
    if r then
        if r.roundsPlayed~=gs.roundsPlayed or r.gameMode~=gs.gameMode then return false end
        local own=ArcadiaNexus.TC_Logic:PersonalStats(gs,1)
        for _,key in ipairs({"unosCalled","unosMissed","unosCaught","wild4Played"}) do
            if (r.personalStats and r.personalStats[key] or 0)~=(own[key] or 0) then return false end
        end
    end
    return true
end
--- Eine beendete Partie wird nicht mehr gespeichert, ihr Slot ist frei (PLAN_REMASTER_9, A1).
function E:_Save()
    local gs=self.gameState
    if self.mode=="hotseat" and gs and gs.phase~="RESULT_PENDING" and gs.phase~="FINISHED" then ArcadiaNexus.TC_Settings:SaveGame(self.gameState) end
end
function E:StartGame(config)
    config=config or {}; local mode=config.mode or "new"
    if mode=="host" or mode=="join" or mode=="rejoin" then
        local M=ArcadiaNexus.Match
        if not ArcadiaNexus.HasMultiplayer or not ArcadiaNexus.HasMultiplayer() or not M or not M.BeginNetworkedGame then self._notice="nomp"; return false end
        M.BeginNetworkedGame(self,"TAVERNCARDS",config,function() self:_NotifyBoard() end,MatchOpts,{
            onBefore=function() DropSounds(); self:_InvalidateTimers(); self.gameState=nil
                self._mpChar=config.playerCharacter or (ArcadiaNexus.TC_Settings and ArcadiaNexus.TC_Settings:Get("playerCharacter")) end,
        }); return self.match~=nil
    end
    if self.gameState then return false end
    local S,Logic=ArcadiaNexus.TC_Settings,ArcadiaNexus.TC_Logic
    local slot=config.slot or S:GetActiveSlot(); if type(slot)~="number" or slot~=math.floor(slot) or slot<1 or slot>3 then return false end
    S:CleanSlots()
    -- Ein offenes Ergebnis wird vor dem Überschreiben gebucht oder als offen gesichert.
    local old=S:LoadSlot(slot)
    if mode=="new" and config.overwrite and self:CanContinueSave(old) and old.phase=="RESULT_PENDING" then
        self:StartGame({slot=slot,mode="continue"}); self:SaveAndPause()
    end
    local gs
    if mode=="continue" then
        local saved=S:LoadSlot(slot); if not self:CanContinueSave(saved) then return false end
        gs=Logic:AdoptGuests(Logic:CloneGameState(saved))
    else
        if S:LoadSlot(slot) and not config.overwrite then return false end
        local cfg=self:_BuildConfig(config)
        if not Logic:IsDifficulty(cfg.difficulty) or type(cfg.aiCount)~="number" or cfg.aiCount~=math.floor(cfg.aiCount) or cfg.aiCount<1 or cfg.aiCount>3
            or cfg.gameMode~="single" and cfg.gameMode~="multi" then return false end
        cfg.pointTarget=500
        gs=Logic:NewGameState(cfg); Logic:StartRound(gs)
        gs.saveVersion=2; gs.phase="PLAYING"
    end
    if self.match and not self.match._closed then return false end
    local sid=ArcadiaNexus.Lifecycle:ClaimRestart("TAVERNCARDS",self._sessionId)
    if not sid then return false end
    if mode~="continue" then gs.runId=ArcadiaNexus.LocalResults:NewRun("TAVERNCARDS") end
    DropSounds(); self:StopMatchQuiet(); self:_InvalidateTimers(); self.mode="hotseat"; self._resultEmitted=false; self._lastResult=nil
    self.gameState,self.activeSlot=gs,slot; S:SetActiveSlot(slot)
    self._sessionId=sid
    self:_SetState(gs.phase); self:_Save()
    local R=ArcadiaNexus.TC_Renderer; if R and R.OnGameStarted then R:OnGameStarted(gs) end
    self:_NotifyBoard()
    if gs.phase=="RESULT_PENDING" then self:RetryResult()
    elseif gs.phase=="ROUND_END" then if R and R.ShowRoundResult then R:ShowRoundResult(gs,gs.lastRoundWinner,gs.lastRoundPoints) end
    elseif mode=="continue" then self:_Drive()
    else
        self:_SetState("DEALING"); PlaySoundKey("shuffle"); local sid=self._sessionId
        _timerGuard:After(0.5,function() if not ArcadiaNexus.GameSession:IsSession(E,sid) or E.gameState~=gs then return end; E:_SetState("PLAYING"); E:_Drive() end)
    end
    return true
end
function E:ResumeGame(slot) return self:StartGame({mode="continue",slot=slot}) end
function E:SaveAndPause()
    if self.mode~="hotseat" then self:HideView(); return true end
    local gs=self.gameState
    if gs and gs.unoWindow and self._unoDeadline then gs.unoWindow.remainingMs=math.max(0,math.floor((self._unoDeadline-GetTime())*1000)) end
    DropSounds(); self:_InvalidateTimers(); self._unoDeadline=nil; self:_Save()
    if self._sessionId then
        ArcadiaNexus.Lifecycle:PauseGame("TAVERNCARDS",self._sessionId)
        ArcadiaNexus.Lifecycle:EndGame("TAVERNCARDS",self._sessionId); self._sessionId=nil
    end
    self.gameState,self.activeSlot=nil,nil; self:_SetState("IDLE")
    local R=ArcadiaNexus.TC_Renderer; if R and R.OnGameStopped then R:OnGameStopped() end
    return true
end
function E:StopGame()
    if self.mode=="hotseat" then return self:SaveAndPause() end
    DropSounds()
    if self._sessionId then ArcadiaNexus.Lifecycle:EndGame("TAVERNCARDS",self._sessionId); self._sessionId=nil end
    self:StopMatchQuiet(); self:_InvalidateTimers(); self.mode="hotseat"; self.gameState=nil; self:_SetState("IDLE")
    local R=ArcadiaNexus.TC_Renderer; if R and R.OnGameStopped then R:OnGameStopped() end
end
function E:NewRound()
    local gs=self.gameState
    if not gs or gs.phase~="ROUND_END" or gs.gameMode~="multi" then return false end
    DropSounds(); self:_InvalidateTimers(); ArcadiaNexus.TC_Logic:StartRound(gs); gs.phase="PLAYING"; self:_Save(); self:_SetState("DEALING"); PlaySoundKey("shuffle"); self:_NotifyBoard()
    local sid=self._sessionId
    _timerGuard:After(0.4,function() if not ArcadiaNexus.GameSession:IsSession(E,sid) or E.gameState~=gs then return end; E:_SetState("PLAYING"); E:_Drive() end)
    return true
end
function E:_Action(kind,extra,seat)
    if self.mode~="hotseat" and self.match then self.match:SendIntent(kind,extra or {}); self:_NotifyBoard(); return true end
    local gs=self.gameState
    if not gs or self.state~="PLAYING" or not ArcadiaNexus.GameSession:IsSession(self,self._sessionId) then return false end
    if (seat or 1)==1 and self:DialogOpen() then return false end
    local playedCard=kind=="PLAY" and gs.players[seat or 1].hand[extra and extra.i]
    local intent=extra or {}; intent.kind=kind
    local penalty,pile=(gs.pendingDraw or 0)>0,#(gs.drawPile or {})
    if not ArcadiaNexus.TC_Logic.ApplyAction(gs,intent,seat or 1) then return false end
    self:_InvalidateTimers(); self._unoDeadline=nil
    local key=ActionSound(kind,playedCard,penalty); if key then PlaySoundKey(key) end
    if #(gs.drawPile or {})>pile then PlaySoundKey("shuffle") end
    self:_Drive(); return true
end
--- „Letzte Runde!“: Solange eine Rückfrage offen ist, wandert die Frist mit (Audit 1.3.0, N-059).
--- @return function  true, sobald die Frist verschoben wurde
function E:_HoldUno(gs,uw,sid)
    local seen,moved=GetTime(),false
    _timerGuard:EveryAfter(0.1,function()
        if not ArcadiaNexus.GameSession:IsSession(E,sid) or E.gameState~=gs or gs.unoWindow~=uw then return false end
        local now=GetTime()
        if Held() then
            moved=true; self._unoDeadline=self._unoDeadline+now-seen
            local R=ArcadiaNexus.TC_Renderer; if R and R.MoveCallEnd then R:MoveCallEnd(self._unoDeadline) end
        end
        seen=now
    end)
    return function() return moved end
end
function E:_Drive()
    local gs=self.gameState; if not gs or self.state~="PLAYING" then return end
    if gs.roundOver then return self:_EndRound(gs.lastRoundWinner) end
    self:_Save(); self:_NotifyBoard()
    local Logic,AI=ArcadiaNexus.TC_Logic,ArcadiaNexus.TC_AI
    local sid=self._sessionId; local uw=gs.unoWindow
    if uw then
        if gs.players[uw.playerIndex].isAI then return self:_Action("UNO",{},uw.playerIndex) end
        self._unoDeadline=GetTime()+(uw.remainingMs or 3000)/1000
        local shifted=self:_HoldUno(gs,uw,sid)
        local function Expire()
            if not ArcadiaNexus.GameSession:IsSession(E,sid) or E.gameState~=gs or gs.unoWindow~=uw then return end
            if Held() then _timerGuard:After(0.1,Expire); return end
            local rest=shifted() and self._unoDeadline-GetTime() or 0
            if rest>0.05 then _timerGuard:After(rest,Expire); return end
            local catcher=ArcadiaNexus.TC_Rules:NextPlayerIndex(gs,1)
            local caught=AI:ShouldCatchUno(gs); E:_Action(caught and "CATCH" or "UNO_EXPIRE",{},caught and catcher or 1)
        end
        _timerGuard:After((uw.remainingMs or 3000)/1000,Expire); return
    end
    if gs.pendingColorPick then return end
    local seat=gs.currentPlayer; local p=gs.players[seat]
    if p.isAI then
        _timerGuard:AfterHold(AI:GetDelay(gs.difficulty,"think"),Held,function()
            if not ArcadiaNexus.GameSession:IsSession(E,sid) or E.gameState~=gs or gs.currentPlayer~=seat or E.state~="PLAYING" then return end
            if gs.drawnThisTurn then
                for index,c in ipairs(p.hand) do if c.id==gs.drawnThisTurn.id then E:_Action("PLAY",{i=index,c=AI:PickWildColor(p.hand)},seat); return end end
                E:_Action("PASS",{},seat); return
            end
            local action=AI:ChooseAction(gs,seat)
            local kinds={play="PLAY",draw_penalty="DRAW",challenge="CHALLENGE",accept_draw="ACCEPT",draw="DRAW"}
            E:_Action(kinds[action.action] or "DRAW",{i=action.handIndex,c=action.wildColor},seat)
        end)
    end
end
function E:PlayerDraw(fromAI) return self:_Action("DRAW",{},fromAI and self.gameState.currentPlayer or 1) end
function E:PlayerPlayCard(index,color) return self:_Action("PLAY",{i=index,c=color}) end
function E:PlayerPassAfterDraw() return self:_Action("PASS") end
function E:PlayerPickColor(color) return self:_Action("COLOR",{c=color}) end
function E:PlayerCallUno() return self:_Action("UNO") end
function E:PlayerCatchUno() return self:_Action("CATCH") end
function E:PlayerChallengeWild4() return self:_Action("CHALLENGE") end
function E:PlayerAcceptWild4() return self:_Action("ACCEPT") end
function E:_ExecutePlay(seat,index,color) return self:_Action("PLAY",{i=index,c=color},seat) end
function E:RequestForfeit()
    if self.mode~="hotseat" or not self.gameState or self.gameState.phase=="FINISHED" or self.gameState.phase=="RESULT_PENDING" then return false end
    local R=ArcadiaNexus.TC_Renderer; if R and R.ConfirmForfeit then R:ConfirmForfeit(self._sessionId,self.gameState.runId) end; return true
end
function E:ConfirmForfeit(sid,runId)
    local gs=self.gameState
    if not gs or not ArcadiaNexus.GameSession:IsSession(self,sid) or self._sessionId~=sid or gs.runId~=runId or gs.phase=="FINISHED" or gs.phase=="RESULT_PENDING" then return false end
    self:_InvalidateTimers(); gs.forfeited=true; gs.result="LOSS"; gs.phase="RESULT_PENDING"; self:_SetState("RESULT_PENDING"); self:_Save(); return self:RetryResult()
end
function E:_EndRound(winner)
    local gs=self.gameState; local gameWinner=ArcadiaNexus.TC_Logic:CheckGameWinner(gs)
    self:_InvalidateTimers()
    if gs.gameMode=="single" or gameWinner then
        gs.result=(gameWinner or winner)==1 and "WIN" or "LOSS"; gs.phase="RESULT_PENDING"; self:_SetState("RESULT_PENDING"); self:_Save(); return self:RetryResult()
    end
    gs.phase="ROUND_END"; self:_SetState("ROUND_END"); self:_Save()
    local R=ArcadiaNexus.TC_Renderer; if R and R.ShowRoundResult then R:ShowRoundResult(gs,winner,gs.lastRoundPoints) end
end
function E:RetryResult()
    local gs=self.gameState; if not gs or gs.phase~="RESULT_PENDING" then return false end
    local data={gameId="TAVERNCARDS",difficulty="solo_"..gs.difficulty,score=0,result=gs.result,runId=gs.runId,
        stats=ArcadiaNexus.TC_Logic:PersonalStats(gs,1),roundsPlayed=gs.roundsPlayed,gameMode=gs.gameMode,skipHighscores=true}
    ArcadiaNexus.TC_Settings:BookFinished(self.activeSlot,data)
    if not data.processed then self:_Save(); local R=ArcadiaNexus.TC_Renderer; if R and R.ShowResultPending then R:ShowResultPending() end; return false end
    self._lastResult=data; gs.phase="FINISHED"; gs._gameOverFired=true; self:_SetState("FINISHED"); self:_Save()
    PlaySoundKey(gs.result=="WIN" and "win" or "lose")
    local R=ArcadiaNexus.TC_Renderer
    if R and R.ShowGameEnd then R:ShowGameEnd(gs,gs.lastRoundWinner or (gs.result=="WIN" and 1 or 2),gs.lastRoundPoints or 0,gs.result=="WIN" and 1 or 2) end
    return true
end

-- Engine-owned actions, deadlines and terminal receipts; presentation is optional.
local ArcadiaNexus = _G.ArcadiaNexus
local A=_G.ArcadiaNexus
local E={_running=false,AI_DELAY=1.2,AI_MOVE_DELAY=.8,state="IDLE"}
A.LOA_Engine=E
local L=A.LOA_Logic
local guard=A.TimerGuard.New(); E._timerGuard=guard
local function DB() return A.Persistence:GetGameSettings("LOA") end
-- Namen: roll oder das Ergebnis aus L:ApplyMove. Der Wurf hat einen eigenen Klang (_tools/gen_loa_sounds.py), Schlag für
-- Schlag passend zur Rolldauer in Dice.lua; alles andere kommt aus dem gemeinsamen Satz.
local sounds=A.UI.Sounds.New({dir="Games\\LudoOfAzeroth\\assets\\sounds\\",settings=function() return A.LOA_Settings end,cues={
    roll={file="loa_roll",switch="soundOnRoll"},
    moved={shared="place",switch="soundOnMove"},entered={shared="place",switch="soundOnMove"},
    captured={shared="capture",switch="soundOnCapture"},finished={shared="notice",switch="soundOnHome"},
    win={shared="win",switch="soundOnWin"},
}})
local function Present(method,...)
    local R=A.LOA_Renderer
    if R and R[method] then
        local ok,err=pcall(R[method],R,...)
        if not ok and GH_LogError then pcall(GH_LogError,"LudoRenderer",tostring(err)) end
    end
end
local function Emit(event,...) A.Engine:Emit(event,...) end
function E:IsLive(g) return self._running and self.activeGame==g and A.GameSession:IsSession(self,self._sessionId) end
function E:IsAITurn(g) return g and g.current~=g.humanID end
-- Altformat saveState (1.2.x) wird nicht mehr in einen Slot übernommen (Altformate Stufe A).
function E:LoadSlot(slot) return (DB().slots or {})[slot] end
function E:SaveSlot(slot,data)
    if type(slot)~="number" or slot%1~=0 or slot<1 or slot>3 then return false end
    DB().slots=DB().slots or {}; DB().slots[slot]=data and L:Copy(data); return true
end
function E:HasSave() return next(DB().slots or {})~=nil end
function E:ClearSave() if self.slot then self:SaveSlot(self.slot,nil) end end
function E:CanContinue(data)
    local g=L:Deserialize(data)
    -- Nur aktuelle Stände (version 2) sind fortsetzbar; Altstände ohne Lauf-ID nicht mehr (Altformate Stufe A).
    if not g or g.version~=2 then return false end
    local LR=A.LocalResults
    if not LR:GetSerial("LOA",g.runId) or not LR:GetJournal().issued[g.runId]
        or LR:GetReceipt(g.runId) or (DB().pendingResults or {})[g.runId] then return false end
    return true
end
function E:SaveGame()
    if not self._running or not self.activeGame then return end
    local snap=L:Serialize(self.activeGame)
    if snap then snap.timestamp=time and time() or 0; self:SaveSlot(self.slot,snap) end
end
function E:RetryPending()
    for id,data in pairs(DB().pendingResults or {}) do
        local copy=L:Copy(data); Emit("GAME_RESULT",copy)
        if copy.processed then DB().pendingResults[id]=nil end
    end
end
function E:_Arm(g,kind,delay,outcome)
    guard:Cancel()
    local p={kind=kind,remaining=delay,deadline=GetTime()+delay,outcome=outcome}
    g.pending=p; self:SaveGame()
    local sid,action=self._sessionId,g.action
    guard:After(delay,function()
        if not self:IsLive(g) or self._sessionId~=sid or g.action~=action or g.pending~=p then return end
        g.pending=nil; self:_Resolve(g,p)
    end)
end
function E:_Resolve(g,p)
    if p.kind=="ROLL" then
        g.phase=p.outcome; self:SaveGame()
        Present("OnRollResolved",g)
        if g.phase=="roll" then Present("OnRollAgain",g) end
        self:_Drive(g)
    elseif p.kind=="MOVE" then
        if g.motion and g.motion.result=="captured" then sounds:Play("captured") end
        g.phase="TURN_PENDING"; self:_Arm(g,"TURN",.15)
        Present("OnMovementComplete",g)
    elseif p.kind=="TURN" then
        g.motion=nil; L:NextTurn(g); g.action=g.action+1; self:StartTurn(g)
    elseif p.kind=="AI_ROLL" then self:DoRoll(g)
    elseif p.kind=="AI_MOVE" then
        local move=L:AIPickMove(g)
        if move then self:DoMove(g,move.pieceIdx) else g.phase,g.rolled="TURN_PENDING",false; self:_Arm(g,"TURN",1) end
    end
end
function E:_Drive(g)
    if not self:IsLive(g) or g.pending then return end
    if g.phase=="move" and not L:HasAnyMove(g) then
        g.phase,g.rolled="TURN_PENDING",false; self:_Arm(g,"TURN",1); Present("OnNoMove",g); Emit("LOA_NO_MOVE",g)
    elseif self:IsAITurn(g) then
        if g.phase=="roll" then self:_Arm(g,"AI_ROLL",self.AI_DELAY)
        elseif g.phase=="move" then self:_Arm(g,"AI_MOVE",self.AI_MOVE_DELAY) end
    end
end
function E:StartGame(config)
    config=config or {}; local slot=config.slot or 1
    if type(slot)~="number" or slot%1~=0 or slot<1 or slot>3 then return false end
    local g,saved
    if config.resume then
        saved=self:LoadSlot(slot)
        if not self:CanContinue(saved) then Present("OnInvalidSave"); return false end
        g=L:Deserialize(saved)
    else
        local color=config.humanColor or A.LOA_Settings:Get("playerColor")
        local count=config.aiCount or A.LOA_Settings:Get("aiCount")
        if type(color)~="number" or color%1~=0 or color<1 or color>4 or type(count)~="number" or count%1~=0 or count<1 or count>3 then return false end
        g=L:NewGame({humanColor=color,aiCount=count})
        g.version,g.ruleVersion,g.layoutVersion,g.action=2,2,2,0
    end
    self:RetryPending(); self:StopGame()
    local previous=self._sessionId
    self._sessionId=A.Lifecycle:BeginGame("LOA")
    if not self._sessionId then self._sessionId=previous; return false end
    self.slot,self.activeGame,self._running,self.state=slot,g,true,"PLAYING"
    g.runId=g.runId or A.LocalResults:NewRun("LOA")
    local p=g.pending; g.pending=nil
    if p then self:_Arm(g,p.kind,p.remaining,p.outcome) else self:SaveGame() end
    Present("OnGameStarted",g); Emit("LOA_GAME_STARTED",g)
    if self.activeGame~=g or not self._running then return true end
    if not p then self:_Drive(g) end
    return true
end
function E:ResumeGame(slot) return self:StartGame({slot=slot or self.slot or 1,resume=true}) end
function E:StartTurn(g)
    if not self:IsLive(g) then return end
    Present("OnTurnStart",g); Emit("LOA_TURN_CHANGED",g)
    if not self:IsLive(g) then return end
    self:SaveGame(); self:_Drive(g)
end
function E:HandleRollClick()
    local g=self.activeGame
    if g and g.current==g.humanID then return self:DoRoll(g) end
    return false
end
function E:DoRoll(g)
    if not self:IsLive(g) or g.phase~="roll" or g.pending or g.rolled then return false end
    local val=L:RollDice(g); local outcome=g.phase
    g.phase,g.action="ROLLING",g.action+1
    self:_Arm(g,"ROLL",2,outcome)
    sounds:Play("roll"); Present("OnDiceRolled",g,val); Emit("LOA_DICE_ROLLED",g,val)
    return true
end
function E:HandlePieceClick(index)
    local g=self.activeGame
    if g and g.current==g.humanID then return self:DoMove(g,index) end
    return false
end
function E:DoMove(g,index)
    if not self:IsLive(g) or g.phase~="move" or g.pending or not g.rolled then return false end
    local valid=false
    for _,m in ipairs(L:GetValidMoves(g)) do if m.pieceIdx==index then valid=true; break end end
    if not valid then return false end
    local player=g.players[g.current]; local piece=player.pieces[index]
    local motion={player=g.current,piece=index,from=piece.relPos,to=piece.relPos==0 and 1 or piece.relPos+g.dice,captured={}}
    motion.route=L:Route(player.colorIdx,motion.from,motion.to)
    for id,p in ipairs(g.players) do if id~=g.current then for i,pc in ipairs(p.pieces) do
        if pc.relPos>0 and pc.relPos<=40 and motion.to<=40
            and A.LOA_Board:GetGridIndex(p.colorIdx,pc.relPos)==A.LOA_Board:GetGridIndex(player.colorIdx,motion.to) then
            motion.captured[#motion.captured+1]={player=id,piece=i,from=pc.relPos}
        end
    end end end
    local result=L:ApplyMove(g,index)
    motion.result=result
    motion.travel=motion.from==0 and .25 or #motion.route*.11
    motion.duration=motion.travel+(#motion.captured>0 and .25 or 0)
    g.motion,g.action,g.rolled=motion,g.action+1,false
    if result=="win" then self:_Finish(g) else
        g.phase="MOVE_RESOLVING"; self:_Arm(g,"MOVE",motion.duration)
    end
    if self.activeGame~=g then return true end
    -- Schlagen klingt erst bei der Ankunft; gewinnt die KI, bleibt es beim gewöhnlichen Zugklang
    if result=="win" and g.winner~=g.humanID then sounds:Play("moved") elseif result~="captured" then sounds:Play(result) end
    Present("OnPieceMoved",g,g.current,index,result); Emit("LOA_PIECE_MOVED",g,g.current,index,result)
    if self.activeGame~=g then return true end
    if result=="win" then Present("OnGameWon",g,g.winner); Emit("LOA_GAME_WON",g,g.winner) end
    return true
end
function E:_Finish(g)
    if g.resultData then return end
    guard:Cancel(); g.pending=nil; self._running,self.state=false,"GAMEOVER"
    local data={gameId="LOA",ruleVersion=2,runId=g.runId,difficulty="ai_"..g.aiCount,score=0,
        result=g.winner==1 and "WIN" or "LOSS",stats={figuresHome=L:CountHomePieces(g.players[1]),
        humanColor=g.humanColor,startColor=g.players[g.playerOrder[1]].colorIdx,aiCount=g.aiCount}}
    g.resultData=data
    DB().pendingResults=DB().pendingResults or {}; DB().pendingResults[g.runId]=L:Copy(data)
    self:ClearSave()
    local sid=self._sessionId; self._sessionId=nil
    if sid then A.Lifecycle:EndGame("LOA",sid) end
    Emit("GAME_RESULT",data)
    if data.processed then DB().pendingResults[g.runId]=nil end
end
function E:SaveAndPause()
    self:SaveGame()
    if self._sessionId then A.Lifecycle:PauseGame("LOA",self._sessionId) end
    self:StopGame(true)
end
function E:StopGame(skipSave)
    if not skipSave then self:SaveGame() end
    guard:Cancel(); sounds:Stop("roll",100)      -- der Wurf klingt zwei Sekunden lang
    local sid=self._sessionId; self._sessionId=nil
    self._running,self.state=false,"IDLE"
    self.activeGame=nil
    if sid then A.Lifecycle:EndGame("LOA",sid) end
    Present("EnterIdleState"); Emit("LOA_GAME_STOPPED")
end

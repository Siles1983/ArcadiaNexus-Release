-- Goblin Blast: complete owned worlds, fixed gameplay clocks and one twelve-stage run.
-- Endlos-Modus und gemeinsamer Takt; den Ablauf der Kampagne ergänzt CampaignEngine.lua.
local ArcadiaNexus=_G.ArcadiaNexus
ArcadiaNexus.GB_Engine={board=nil,state="IDLE",_sessionId=nil,_generation=0}
local E=ArcadiaNexus.GB_Engine
local GAME_ID="GOBLINBLAST"
local _gameLoop=ArcadiaNexus.GameLoop.Create("ArcadiaNexus_GB_LoopFrame")
-- Eigene Klänge aus _tools/gen_gb_sounds.py, Stufe, Sieg und Niederlage aus dem gemeinsamen Satz.
local sounds=ArcadiaNexus.UI.Sounds.New({
    dir="Games\\GoblinBlast\\assets\\sounds\\",
    settings=function() return ArcadiaNexus.GB_Settings end,
    cues={
        start={file="gb_start",switch="soundOnStart"},
        bomb={file="gb_bomb",switch="soundOnBomb"},
        explosion={file={"gb_blast1","gb_blast2","gb_blast3"},switch="soundOnExplode",gap=.08},   -- Ketten klingen als ein Knall
        powerup={file="gb_powerup",switch="soundOnPowerup"},
        shield={file="gb_shield",switch="soundOnShield"},
        hit={file="gb_hit",switch="soundOnDie"},
        stage={shared="reward",switch="soundOnWin"},   -- Stufe im Endlos-Modus
        win={shared="win",switch="soundOnWin"},
        lost={shared="lose",switch="soundOnLose"},
    },
})
E._sounds=sounds
local TICK_SOUNDS={"explosion","powerup","shield","hit"}
local TICK_GAP,RESULT_GAP=.15,.35     -- s Abstand, wenn mehrere Klänge in denselben Augenblick fallen

--- Klänge dieses Bilds, jeder höchstens einmal: der erste sofort, weitere kurz danach.
local function PlayTick(self)
    local events=self._tickEvents; if not events then return end
    self._tickEvents=nil
    local seen={}; for _,event in ipairs(events) do seen[event.type]=true end
    local played
    for _,name in ipairs(TICK_SOUNDS) do if seen[name] then
        if played then sounds:Follow(name,TICK_GAP) else played=sounds:Play(name) end
    end end
end
--- Ergebnis (stage, win, lost): erst die letzte Explosion, dann der Ausgang.
function E:_PlayResult(name) PlayTick(self); sounds:Follow(name,RESULT_GAP) end

local function Call(method,...)
    local R=ArcadiaNexus.GB_Renderer; if R and R[method] then R[method](R,...) end
end
--- Offener Dialog, vor allem „Laufendes Spiel verlassen?“: Das Spiel wartet, Tasten gehen weiter (Audit 1.3.0, P2).
function E:DialogOpen()
    local UI = ArcadiaNexus.UI
    return UI ~= nil and UI.IsInputOverlayOpen ~= nil and UI.IsInputOverlayOpen()
end

function E:_StartLoop() _gameLoop:Start(function(dt) E:_Tick(dt) end,{stateCheck=function() return E.state=="PLAYING" end}) end
function E:_StopLoop() _gameLoop:Stop() end
function E:_Neutralize()
    self._blocked=self._blocked or {}
    for token in pairs(self._held or {}) do self._blocked[token]=true end
    if self.board then self.board.heldDirs={} end
end
function E:_SaveProgress()
    if self.board and self.board.mode=="campaign" then
        if self.state=="BRIEFING" or self.state=="PLAYING" or self.state=="PAUSED" then
            ArcadiaNexus.GB_Settings:SaveCampaignRun(self.activeSlot,ArcadiaNexus.GB_Logic:SnapshotCampaign(self.board))
        end
        return
    end
    if self.board and (self.state=="PLAYING" or self.state=="LEVELWIN" or self.state=="PAUSED") then
        local phase=self.state=="PAUSED" and self._resumePhase=="LEVELWIN" and "PAUSED_LEVELWIN" or self.state
        ArcadiaNexus.GB_Settings:SaveSlot(self.activeSlot,ArcadiaNexus.GB_Logic:Snapshot(self.board,phase))
    end
end
function E:RetryPending()
    local L,S=ArcadiaNexus.GB_Logic,ArcadiaNexus.GB_Settings
    for id,data in pairs(L:Copy(S:GetPending())) do
        ArcadiaNexus.Engine:Emit("GAME_RESULT",data); if data.processed then S:ClearPending(id) end
    end
end
function E:_Payload(result,closed)
    local b=self.board; local st=b.stats
    return {gameId=GAME_ID,difficulty=b.difficulty,ruleVersion=2,runId=b.runId,score=b.score,result=result,closed=closed,
        levelPerformances=ArcadiaNexus.GB_Logic:Copy(b.levelPerformances),
        stats={walls=st.walls,enemies=st.enemies,powerups=st.powerups,maxChain=st.maxChain,levelReached=b.level,
            clearedLevel=b.clearedLevel,stagesCleared=b.stagesCleared}}
end
--- clearSlot: Spielende; der Spielstand wird erst gelöscht, wenn das Ergebnis gesichert oder gebucht ist
--- (Roadmap 1.25, Schritt 2). Sonst bleibt er erhalten.
function E:_Book(result,closed,clearSlot)
    local S=ArcadiaNexus.GB_Settings; local data=self:_Payload(result,closed)
    local saved=S:SavePending(data)
    if clearSlot and saved then S:DeleteSlot(clearSlot) end
    ArcadiaNexus.Engine:Emit("GAME_RESULT",data)
    if data.processed then S:ClearPending(data.runId); if clearSlot and not saved then S:DeleteSlot(clearSlot) end
    elseif clearSlot and not saved and GH_LogError then GH_LogError("GoblinBlast","Ergebnis nicht gesichert, Spielstand bleibt erhalten") end
    return data
end
function E:_Tick(dt)
    if self.state~="PLAYING" or not self.board then return end
    if self:DialogOpen() then self:_Neutralize(); return end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then self:_Neutralize() end
    local b=self.board; local gen=self._generation
    local events=ArcadiaNexus.GB_Logic:Update(b,dt); self._tickEvents=events
    -- Resolve/freeze/save/book before sounds, sprites, or external callbacks.
    if b.mode=="campaign" then
        if b.state~="RUNNING" then
            Call("OnFrame",b,events) -- das letzte Bild steht, bis der Dialog kommt
            self:_FinishCampaign(b.state=="LEVEL_WON" and "WIN" or "LOSS")
        end
    elseif b.state=="LEVEL_WON" then self:_HandleLevelWin() elseif b.state=="LOST" then self:_HandleGameOver() end
    if self.board~=b or self._generation~=gen or b.terminal and b.mode=="campaign" then return end
    PlayTick(self)
    Call("OnFrame",b,events)
end
function E:StartGame(config,resumeSaved)
    local L,S=ArcadiaNexus.GB_Logic,ArcadiaNexus.GB_Settings
    config=type(config)=="table" and config or {mode=resumeSaved and "continue" or "new"}
    local slot=tonumber(config.slot or S:GetActiveSlot()); local mode=config.mode or "new"
    if not slot or slot%1~=0 or slot<1 or slot>3 or mode~="new" and mode~="continue" then return false end
    local b,phase
    if mode=="continue" then
        local saved=S:LoadSlot(slot); b=L:Restore(saved); phase=type(saved)=="table" and saved.phase or "PLAYING"
        if not b or saved.version and not ArcadiaNexus.LocalResults:GetSerial(GAME_ID,b.runId) then Call("ShowInvalidSave"); return false end
    else
        local diff=config.difficulty or S:Get("difficulty")
        if not L.DIFFS[diff] then return false end
        b=L:NewBoard({difficulty=diff})
    end
    self:RetryPending()
    local receipt=b.runId and ArcadiaNexus.LocalResults:GetReceipt(b.runId)
    if receipt and receipt.closed then Call("ShowInvalidSave"); return false end
    self:_SaveProgress(); self:_StopLoop(); self:_Neutralize(); self._campaignGuard:Cancel(); sounds:Cancel(); self._generation=self._generation+1
    local previous=self._sessionId
    self._sessionId=ArcadiaNexus.Lifecycle:RestartGame(GAME_ID,self._sessionId)
    if not self._sessionId then self._sessionId=previous; return false end
    self.activeSlot=slot; S:SetActiveSlot(slot); b.runId=b.runId or ArcadiaNexus.LocalResults:NewRun(GAME_ID)
    self.board=b; self._resumePhase=b.state=="LEVEL_WON" and "LEVELWIN" or "PLAYING"
    self.state=(phase=="PAUSED" or phase=="PAUSED_LEVELWIN") and "PAUSED" or self._resumePhase
    self:_SaveProgress(); local gen=self._generation
    Call("OnGameStarted",b)
    if self.board~=b or self._generation~=gen then return true end
    if self.state=="PAUSED" then ArcadiaNexus.Lifecycle:PauseGame(GAME_ID,self._sessionId); Call("ShowPause")
    elseif self.state=="LEVELWIN" then Call("ShowLevelWin",b) else self:_StartLoop() end
    if self.board~=b or self._generation~=gen then return true end
    if self.state=="PLAYING" then sounds:Play("start") end
    ArcadiaNexus.Engine:Emit("GB_GAME_STARTED",b); return true
end
function E:_HandleLevelWin()
    local b=self.board
    if not b or self.state~="PLAYING" or b.state~="LEVEL_WON" or b.clearedLevel>=b.level or b.terminal then return false end
    self:_StopLoop(); self:_Neutralize(); b.clearedLevel=b.level; b.stagesCleared=b.stagesCleared+1
    b.levelPerformances[b.stagesCleared]={id=b.stagesCleared,level=b.level,score=b.score-b.stageStartScore,elapsedMs=math.floor(b.levelTime*1000+.5)}
    if b.level==12 then self:_Finish("WIN")
    else
        self.state="LEVELWIN"; self:_SaveProgress(); local gen=self._generation
        b.resultData=self:_Book("STATS",false)
        if self.board~=b or self._generation~=gen or self.state~="LEVELWIN" then return true end
        self:_PlayResult("stage"); Call("ShowLevelWin",b)
    end
    return true
end
function E:ContinueToNextLevel(expected)
    local b=self.board
    if self.state~="LEVELWIN" or not b or expected and expected~=b or b.clearedLevel~=b.level or b.level>=12 then return false end
    self:RetryPending(); if self.board~=b or self.state~="LEVELWIN" then return false end
    local L=ArcadiaNexus.GB_Logic
    local nextBoard=L:NewBoard({difficulty=b.difficulty,level=b.level+1,score=b.score,lives=b.lives,radius=b.player.radius,
        bombsMax=b.player.bombsMax,time=b.time,stats=L:Copy(b.stats),runId=b.runId,clearedLevel=b.clearedLevel,
        stagesCleared=b.stagesCleared,levelPerformances=L:Copy(b.levelPerformances),nextEnemyId=b.nextEnemyId,nextBombId=b.nextBombId})
    self:_Neutralize(); sounds:Cancel(); self.board=nextBoard; self.state="PLAYING"; self._generation=self._generation+1
    self:_SaveProgress(); local gen=self._generation; Call("OnLevelAdvanced",nextBoard)
    if self.board==nextBoard and self._generation==gen and self.state=="PLAYING" then self:_StartLoop() end
    return true
end
function E:_Finish(result)
    local b=self.board; if not b or b.terminal then return end
    b.terminal=true; b.runResult=result; self.state="GAMEOVER"; self:_StopLoop(); self:_Neutralize()
    local slot=self.activeSlot
    if self._sessionId then ArcadiaNexus.Lifecycle:EndGame(GAME_ID,self._sessionId); self._sessionId=nil end
    local gen=self._generation; b.resultData=self:_Book(result,true,slot)
    if self.board~=b or self._generation~=gen then return end
    self:_PlayResult(result=="WIN" and "win" or "lost")
    Call(result=="WIN" and "ShowFinalWin" or "OnGameLost",b,b.resultData.newHighscore==true)
end
function E:_HandleGameOver()
    if not self.board or self.board.terminal then return end
    self.board.state="LOST"; self.board.lives=0; self:_Finish("LOSS")
end
function E:Pause()
    if self.state~="PLAYING" and self.state~="LEVELWIN" then return end
    self._resumePhase=self.state; self:_Neutralize(); self.state="PAUSED"; self:_StopLoop()
    ArcadiaNexus.Lifecycle:PauseGame(GAME_ID,self._sessionId); Call("ShowPause")
end
function E:Resume()
    if self.state~="PAUSED" then return end
    local b,gen=self.board,self._generation
    self:_Neutralize(); self.state=self._resumePhase or "PLAYING"
    ArcadiaNexus.Lifecycle:ResumeGame(GAME_ID,self._sessionId); Call("HidePause")
    if self.board~=b or self._generation~=gen then return end
    if self.state=="PLAYING" then self:_StartLoop() else Call("ShowLevelWin",self.board) end
end
function E:TogglePause() if self.state=="PAUSED" then self:Resume() else self:Pause() end end
local keys={W="up",UP="up",S="down",DOWN="down",A="left",LEFT="left",D="right",RIGHT="right"}
function E:HandleKeyDown(key,token)
    token=token or key; self._held,self._blocked=self._held or {},self._blocked or {}
    if self._held[token] then return end
    self._held[token]=keys[key] or key
    if self._blocked[token] then return end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or self:DialogOpen() then self:_Neutralize(); return end
    if key=="ESCAPE" then self:StopGame(); return elseif key=="P" then self:TogglePause(); return end
    if self.state=="BRIEFING" then if key=="SPACE" then self:EndBriefing() end return end
    if self.state~="PLAYING" then self._blocked[token]=true; return end
    local L=ArcadiaNexus.GB_Logic
    if keys[key] then L:PressDir(self.board,keys[key]) elseif key=="SPACE" then if L:PlaceBomb(self.board) then sounds:Play("bomb") end
    elseif key=="E" and self:IsCampaign() then L:Detonate(self.board) end
end
function E:HandleKeyUp(key,token)
    token=token or key; self._held,self._blocked=self._held or {},self._blocked or {}
    local dir=self._held[token]; self._held[token]=nil; self._blocked[token]=nil
    if not self.board or not keys[key] then return end
    for held,command in pairs(self._held) do if command==dir and not self._blocked[held] then return end end
    ArcadiaNexus.GB_Logic:ReleaseDir(self.board,keys[key])
end
function E:SaveAndPause()
    self._campaignGuard:Cancel(); sounds:Cancel()
    self:_SaveProgress(); self:_StopLoop(); self:_Neutralize()
    if self._sessionId then ArcadiaNexus.Lifecycle:PauseGame(GAME_ID,self._sessionId); ArcadiaNexus.Lifecycle:EndGame(GAME_ID,self._sessionId); self._sessionId=nil end
    self.state="IDLE"; self.board=nil; self._generation=self._generation+1
end
function E:StopGame()
    local mapSlot=self:IsCampaign() and self.activeSlot
    self:SaveAndPause(); local gen=self._generation
    ArcadiaNexus.Engine:Emit("GB_GAME_STOPPED")
    if self._generation==gen and self.state=="IDLE" then
        if mapSlot then Call("ShowMap",mapSlot) else Call("EnterIdleState") end
    end
end

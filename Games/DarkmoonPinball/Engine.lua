-- ============================================================
--  Darkmoon Pinball – Engine.lua
--  Session, GameLoop, Sounds, GAME_RESULT. Kein UI.
--  Custom-WAVs: bumper, flipper, plunger_pull, targets, tilt.
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.DMP_Engine = {}
local E = ArcadiaNexus.DMP_Engine

E._sessionId = nil
E.state = "IDLE"
E.gameState = nil

local GAME_ID = "DARKMOON_PINBALL"

local function SelectedTable()
    local S = ArcadiaNexus.DMP_Settings
    local id = S and S:Get("tableId")
    local Logic = ArcadiaNexus.DMP_Logic
    if Logic and Logic.GetTable and Logic:GetTable(id) then
        return Logic:GetTable(id).id
    end
    return "darkmoon_midway"
end

local function GetHighScore(tableId)
    local SM = ArcadiaNexus.ScoreManager
    if SM then return SM:GetBestScore(GAME_ID, tableId or SelectedTable()) end
    return 0
end

local _gameLoop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_DMP_LoopFrame")
local _timerGuard = ArcadiaNexus.TimerGuard.New()
E._timerGuard = _timerGuard

-- Vorhandene Klänge bleiben, nur Fehlendes ist ergänzt (Siles, 2026-12-30): fünf eigene Dateien und fünf Klänge des
-- WoW-Clients, dazu Rampe, Lock, Kicker, Ballverlust im Multiball und das Ende der Partie.
local own = ArcadiaNexus.UI.Sounds.New({
    dir = "Games\\DarkmoonPinball\\assets\\sound\\",
    settings = function() return ArcadiaNexus.DMP_Settings end,
    cues = {
        bumper      = { file = "bumper",       switch = "soundOnBumper",  gap = 0.08 },
        flipL       = { file = "flipper",      switch = "soundOnFlipper", gap = 0.04 },
        flipR       = { file = "flipper",      switch = "soundOnFlipper", gap = 0.04 },
        plunger     = { file = "plunger_pull", switch = "soundOnPlunger", gap = 0.40 },
        target      = { file = "targets",      switch = "soundOnTarget",  gap = 0.10 },
        tilt        = { file = "tilt",         switch = "soundOnTilt",    gap = 0.20 },
        ramp        = { file = "dmp_ramp",     switch = "soundOnRamp",    gap = 0.30 },
        lock        = { file = "dmp_lock",     switch = "soundOnLock",    gap = 0.30 },
        kicker      = { file = "dmp_kicker",   switch = "soundOnKicker",  gap = 0.12 },
        ballLost    = { file = "dmp_ball",     switch = "soundOnBallLost", gap = 0.20 },
        missionFail = { shared = "invalid",    switch = "soundOnMissionFail" },
        win         = { shared = "win",        switch = "soundOnWin" },
        lose        = { shared = "lose",       switch = "soundOnLose" },
    },
})
local RESULT_GAP = 0.35   -- s nach dem verlorenen Ball

local SND_DRAIN   = 847
local SND_LAUNCH  = 8959
local SND_KICK    = 8959
local SND_SLING   = 1110
local SND_MISSION = 888
local SND_JACKPOT = 8959
local SND_MB      = 8960
local SND_WARN    = 847

local _lastPlay = {}

local function SoundOn(Settings, key)
    return Settings and Settings:Get("soundEnabled") and Settings:Get(key)
end

-- Klänge des WoW-Clients. Derselbe Klang spielt im selben Augenblick nur einmal (etwa Mission geschafft und Belohnung).
local function PlayId(Settings, key, soundId)
    if not SoundOn(Settings, key) then return end
    local now = GetTime()
    if _lastPlay[soundId] == now then return end
    _lastPlay[soundId] = now
    PlaySound(soundId, "SFX")
    own:Touch()
end

-- Diese Meldungen übertönen im selben Augenblick den Auslöser: Rampe, Lock oder Kicker schweigen dann.
local LOUD = {
    mission_start = "soundOnMission", mission_complete = "soundOnMission", powerup = "soundOnMission",
    multiball_start = "soundOnMultiball", jackpot = "soundOnJackpot", super_jackpot = "soundOnJackpot",
}
local QUIET = { ramp_hit = "ramp", lock_hit = "lock", kicker_hit = "kicker" }

--- Ereignisse, die nur klingen und nichts zeigen.
local function PlayQuiet(actions)
    local Settings = ArcadiaNexus.DMP_Settings
    local loud, drain = false, false
    for _, act in ipairs(actions) do
        if LOUD[act.type] and SoundOn(Settings, LOUD[act.type]) then loud = true end
        if act.type == "drain" then drain = true end
    end
    for _, act in ipairs(actions) do
        local t = act.type
        if QUIET[t] then
            if not loud then own:Play(QUIET[t]) end
        elseif t == "mb_drain" or t == "multiball_end" then
            own:Play("ballLost")
        elseif t == "mission_fail" and not drain then   -- mit dem Ball verloren: Der Klang für den Ball genügt
            own:Play("missionFail")
        end
    end
end

local function PresentAction(act, gs, Settings, Renderer)
    local t = act.type
    if t == "bumper_hit" then
        own:Play("bumper")
        if Renderer and Renderer.OnFx then Renderer:OnFx(act, gs) end
    elseif t == "flipper_hit" then
        if Renderer and Renderer.OnFx then Renderer:OnFx(act, gs) end
    elseif t == "sling_hit" then
        PlayId(Settings, "soundOnSling", SND_SLING)
        if Renderer and Renderer.OnFx then Renderer:OnFx(act, gs) end
    elseif t == "target_hit" then
        own:Play("target")
        if Renderer and Renderer.OnFx then Renderer:OnFx(act, gs) end
    elseif t == "drain" then
        PlayId(Settings, "soundOnDrain", SND_DRAIN)
        if Settings and Settings:Get("screenFlash") and Renderer and Renderer.FlashScreen then
            Renderer:FlashScreen(0.8, 0.15, 0.15)
        end
        if Renderer and Renderer.OnFx then Renderer:OnFx(act, gs) end
    elseif t == "ball_save" or t == "shield_save" then
        PlayId(Settings, "soundOnSave", SND_LAUNCH)
        if Renderer and Renderer.OnFx then Renderer:OnFx(act, gs) end
    elseif t == "kickback" or t == "outlane_save" then
        PlayId(Settings, "soundOnKickback", SND_KICK)
        if Settings and Settings:Get("screenFlash") and Renderer and Renderer.FlashScreen then
            Renderer:FlashScreen(0.25, 0.85, 0.4)
        end
        if Renderer and Renderer.OnFx then Renderer:OnFx(act, gs) end
    elseif t == "kickback_armed" or t == "outlane_save_armed" then
        PlayId(Settings, "soundOnLaunch", SND_LAUNCH)
    elseif t == "mission_start" or t == "mission_complete" then
        PlayId(Settings, "soundOnMission", SND_MISSION)
        if Renderer and Renderer.OnFx then Renderer:OnFx(act, gs) end
    elseif t == "multiball_start" then
        PlayId(Settings, "soundOnMultiball", SND_MB)
        if Renderer and Renderer.OnFx then Renderer:OnFx(act, gs) end
    elseif t == "jackpot" or t == "super_jackpot" then
        PlayId(Settings, "soundOnJackpot", SND_JACKPOT)
        if Settings and Settings:Get("screenFlash") and Renderer and Renderer.FlashScreen then
            Renderer:FlashScreen(1, 0.82, 0.25)
        end
        if Renderer and Renderer.OnFx then Renderer:OnFx(act, gs) end
    elseif t == "powerup" then
        PlayId(Settings, "soundOnMission", SND_MISSION)
        if Renderer and Renderer.OnFx then Renderer:OnFx(act, gs) end
    elseif t == "game_over" then
        -- handled after loop
    end
end

function E:_StartLoop()
    _gameLoop:Start(function(dt)
        E:_Tick(dt)
    end, {
        stateCheck = function()
            return E.state == "PLAYING"
        end,
    })
end

function E:_StopLoop()
    _timerGuard:Cancel()
    _gameLoop:Stop()
end

local function Call(method,...)
    local R=ArcadiaNexus.DMP_Renderer; if R and R[method] then R[method](R,...) end
end
function E:_Neutralize()
    self._blocked=self._blocked or {}
    for token in pairs(self._held or {}) do self._blocked[token]=true end
    ArcadiaNexus.DMP_Logic:Neutralize(self.gameState)
end
function E:_CheckDev(gs)
    if gs and (self._devActionSink or not ArcadiaNexus.DMP_TableRegistry.IsPublished(gs.def)) then gs.devRun=true end
end
-- Im Tick nur die billige Prüfung je Frame; der rekursive Tischvergleich höchstens einmal pro Sekunde und nicht mehr,
-- sobald der Lauf als Dev-Lauf gilt. Start, Speichern und Spielende prüfen weiter vollständig (PLAN_AUDIT_2026-11-22, G-41).
local DEV_CHECK_EVERY = 1
function E:_CheckDevTick(gs)
    if not gs or gs.devRun then return end
    if self._devActionSink then gs.devRun=true; return end
    local now = GetTime and GetTime() or 0
    if now < (self._nextDevCheck or 0) then return end
    self._nextDevCheck = now + DEV_CHECK_EVERY
    self:_CheckDev(gs)
end
--- Offener Dialog, vor allem „Laufendes Spiel verlassen?“: Das Spiel wartet, Tasten gehen weiter (Audit 1.3.0, P2).
function E:DialogOpen()
    local UI = ArcadiaNexus.UI
    return UI ~= nil and UI.IsInputOverlayOpen ~= nil and UI.IsInputOverlayOpen()
end

function E:_Tick(dt)
    local gs=self.gameState
    if self.state~="PLAYING" or not gs then return end
    if self:DialogOpen() then self:_Neutralize(); return end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then self:_Neutralize() end
    self:_CheckDevTick(gs)
    local actions=ArcadiaNexus.DMP_Logic:Tick(gs,dt)
    -- Fix/book terminal state before sounds, FX, editor callbacks or view updates.
    if gs.gameOver then self:_HandleGameOver() end
    if self.gameState~=gs then return end
    if gs.justLaunched then gs.justLaunched=false; PlayId(ArcadiaNexus.DMP_Settings,"soundOnLaunch",SND_LAUNCH) end
    PlayQuiet(actions)
    for _,act in ipairs(actions) do
        if act.type~="game_over" then
            PresentAction(act,gs,ArcadiaNexus.DMP_Settings,ArcadiaNexus.DMP_Renderer)
            if self.gameState~=gs then return end
            if self._devActionSink then self._devActionSink(act,gs) end
            if self.gameState~=gs then return end
        end
    end
    -- Ein neuer Highscore zählt als Sieg, jedes andere Ende als Niederlage (Siles, 2026-12-30). Nur der Klang, gebucht wird unverändert.
    if gs.gameOver then own:Follow(gs.resultData.newHighscore and "win" or "lose",RESULT_GAP) end
    Call("UpdateView",gs,math.max(0,math.min(dt or 0,.1)))
end
function E:HandleKey(msg,token)
    local release=({LEFT_UP="LEFT_DOWN",RIGHT_UP="RIGHT_DOWN",LAUNCH_UP="LAUNCH"})[msg]
    local command=release or msg; token=token or command
    self._held,self._blocked=self._held or {},self._blocked or {}
    if release or msg=="RELEASE" then
        local held=self._held[token]; local wasBlocked=self._blocked[token]
        self._held[token],self._blocked[token]=nil,nil
        local gs=self.gameState
        if not gs then return end
        if held=="LAUNCH" and not wasBlocked and self.state=="PLAYING" and not (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) then
            self:_ApplyKey("LAUNCH_UP")
        elseif held=="LAUNCH" then gs.plungerHeld=false; gs.plungerAuto=false end
        -- Aliases/devices have independent ownership of a held flipper.
        if held=="LEFT_DOWN" or held=="RIGHT_DOWN" then
            local down=false
            for t,c in pairs(self._held) do if c==held and not self._blocked[t] then down=true end end
            ArcadiaNexus.DMP_Logic:SetFlipperInput(gs,held=="LEFT_DOWN" and "left" or "right",down and self.state=="PLAYING")
        end
        return
    end
    if self._held[token] then return end
    self._held[token]=command
    if self._blocked[token] then return end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or self:DialogOpen() then self:_Neutralize(); return end
    if msg=="EXIT" then self:StopGame(); return end
    if msg=="PAUSE" then self:_ApplyKey(msg); return end
    if self.state~="PLAYING" then self._blocked[token]=true; return end
    self:_ApplyKey(msg)
end
function E:_ApplyKey(msg)
    local gs = self.gameState
    if msg == "LEFT_DOWN" then
        local Logic = ArcadiaNexus.DMP_Logic
        if Logic and gs then Logic:SetFlipperInput(gs, "left", true) end
        if E.state == "PLAYING" then
            own:Play("flipL")
        end
    elseif msg == "LEFT_UP" then
        local Logic = ArcadiaNexus.DMP_Logic
        if Logic and gs then Logic:SetFlipperInput(gs, "left", false) end
    elseif msg == "RIGHT_DOWN" then
        local Logic = ArcadiaNexus.DMP_Logic
        if Logic and gs then Logic:SetFlipperInput(gs, "right", true) end
        if E.state == "PLAYING" then
            own:Play("flipR")
        end
    elseif msg == "RIGHT_UP" then
        local Logic = ArcadiaNexus.DMP_Logic
        if Logic and gs then Logic:SetFlipperInput(gs, "right", false) end
    elseif msg == "LAUNCH" then
        if E.state == "PLAYING" then
            local Logic = ArcadiaNexus.DMP_Logic
            if Logic and gs then Logic:SetPlungerInput(gs, true) end
            if gs and gs.phase == "ready" then
                own:Play("plunger")
            end
        end
    elseif msg == "LAUNCH_UP" then
        if E.state == "PLAYING" then
            local Logic = ArcadiaNexus.DMP_Logic
            if Logic and gs then Logic:SetPlungerInput(gs, false) end
            if gs and gs.justLaunched then
                gs.justLaunched = false
                PlayId(ArcadiaNexus.DMP_Settings, "soundOnLaunch", SND_LAUNCH)
            end
        end
    elseif msg == "NUDGE_LEFT" or msg == "NUDGE_RIGHT" or msg == "NUDGE_UP" then
        if E.state == "PLAYING" and gs then
            local Logic = ArcadiaNexus.DMP_Logic
            local dir = (msg == "NUDGE_LEFT" and "left") or (msg == "NUDGE_RIGHT" and "right") or "up"
            local wasTilted = gs.tilted
            local warn0 = gs.tiltWarn or 0
            if Logic then Logic:QueueNudge(gs, dir) end
            if gs.tilted and not wasTilted then
                own:Play("tilt")
                local Renderer = ArcadiaNexus.DMP_Renderer
                if Renderer and Renderer.OnTilt then Renderer:OnTilt(gs) end
            elseif (gs.tiltWarn or 0) > warn0 then
                PlayId(ArcadiaNexus.DMP_Settings, "soundOnTilt", SND_WARN)
                local Renderer = ArcadiaNexus.DMP_Renderer
                local Settings = ArcadiaNexus.DMP_Settings
                if Settings and Settings:Get("screenFlash") and Renderer and Renderer.FlashScreen then
                    Renderer:FlashScreen(1, 0.45, 0.1)
                end
            end
        end
    elseif msg == "PAUSE" then
        if E.state == "PLAYING" then
            self:Pause()
        elseif E.state == "PAUSED" then
            self:Resume()
        end
    end
end


function E:_Save()
    local gs=self.gameState; self:_CheckDev(gs)
    if self.state=="PLAYING" or self.state=="PAUSED" then
        local snapshot=ArcadiaNexus.DMP_Logic:Snapshot(gs,self.state)
        if snapshot then ArcadiaNexus.DMP_Settings:SaveSlot(self.activeSlot,snapshot) end
    end
end
function E:RetryPending()
    local L,S=ArcadiaNexus.DMP_Logic,ArcadiaNexus.DMP_Settings
    for id,data in pairs(L:Copy(S:GetPending())) do
        ArcadiaNexus.Engine:Emit("GAME_RESULT",data)
        if data.processed then S:ClearPending(id) end
    end
end
function E:StartGame(config)
    config=type(config)=="table" and config or {}
    local L,S,TR=ArcadiaNexus.DMP_Logic,ArcadiaNexus.DMP_Settings,ArcadiaNexus.DMP_TableRegistry
    local slot=tonumber(config.slot or S:GetActiveSlot()); local mode=config.mode or "new"
    if not slot or slot%1~=0 or slot<1 or slot>S.MAX_SLOTS or mode~="new" and mode~="continue" then return false end
    local tableId=config.tableId or S:Get("tableId")
    local gs,restorePhase
    if mode=="continue" then
        local saved=S:LoadSlot(slot); restorePhase=type(saved)=="table" and saved.engineState
        gs=L:Restore(S:LoadSlot(slot))
        if not gs or not ArcadiaNexus.LocalResults:GetSerial(GAME_ID,gs.runId) then Call("ShowInvalidSave"); return false end
    else
        if not TR._byId[tableId] then return false end
        gs=L:NewState(tableId)
    end
    self:RetryPending()
    if gs.runId and ArcadiaNexus.LocalResults:GetReceipt(gs.runId) then Call("ShowInvalidSave"); return false end
    self:_Save(); self:_StopLoop(); self:_Neutralize()
    local previous=self._sessionId
    self._sessionId=ArcadiaNexus.Lifecycle:RestartGame(GAME_ID,self._sessionId)
    if not self._sessionId then self._sessionId=previous; return false end
    self.activeSlot=slot; S:SetActiveSlot(slot)
    self.gameState=gs; self.state=restorePhase or "PLAYING"
    self:_CheckDev(gs)
    if not gs.devRun then gs.runId=gs.runId or ArcadiaNexus.LocalResults:NewRun(GAME_ID) end
    gs.highScore=GetHighScore(gs.tableId); _lastPlay={}; own:Cancel()
    self:_Save(); Call("OnGameStarted",gs)
    if self.gameState~=gs then return true end
    if self.state=="PAUSED" then ArcadiaNexus.Lifecycle:PauseGame(GAME_ID,self._sessionId); Call("ShowPause") else self:_StartLoop() end
    return true
end
function E:SaveAndPause()
    self:_Save(); self:_StopLoop(); self:_Neutralize(); own:Cancel()
    if self._sessionId then
        ArcadiaNexus.Lifecycle:PauseGame(GAME_ID,self._sessionId)
        ArcadiaNexus.Lifecycle:EndGame(GAME_ID,self._sessionId); self._sessionId=nil
    end
    self.state="IDLE"; self.gameState=nil
end
function E:StopGame() self:SaveAndPause(); Call("EnterIdleState") end
function E:Pause()
    if self.state~="PLAYING" then return end
    self:_Neutralize(); self.state="PAUSED"; self:_StopLoop()
    ArcadiaNexus.Lifecycle:PauseGame(GAME_ID,self._sessionId); Call("ShowPause")
end
function E:Resume()
    if self.state~="PAUSED" then return end
    self:_Neutralize(); self.state="PLAYING"
    ArcadiaNexus.Lifecycle:ResumeGame(GAME_ID,self._sessionId); Call("HidePause"); self:_StartLoop()
end
function E:_HandleGameOver()
    local gs=self.gameState; if not gs or gs.terminal then return end
    gs.gameOver,gs.terminal=true,true; gs.phase="over"
    self.state="GAMEOVER"; self:_StopLoop(); self:_Neutralize(); self:_CheckDev(gs)
    -- Session bleibt bis SaveAndPause/StopGame, damit der Ergebnisdialog beim Verlassen schließt.
    local L,S=ArcadiaNexus.DMP_Logic,ArcadiaNexus.DMP_Settings
    if not gs.devRun then
        local slot=self.activeSlot
        local data={gameId=GAME_ID,difficulty=gs.tableId,ruleVersion=2,runId=gs.runId,score=gs.score,result="LOSS",stats={
            maxCombo=gs.maxCombo,bumperHits=gs.bumperHits,ballSaves=gs.saves,kickbacks=gs.kickbacks,tilts=gs.tilts,
            multiballs=gs.multiballs,jackpots=gs.jackpots,missionsDone=gs.missionsDone,
            distinctMissions=L:DistinctMissions(gs),extraBalls=gs.extraBalls,elapsed=math.floor(gs.elapsed+.5)}}
        -- Erst das Ergebnis sichern, dann den Spielstand löschen (Roadmap 1.25, Schritt 2).
        local saved=S:SavePending(data)
        if saved then S:DeleteSlot(slot) end
        ArcadiaNexus.Engine:Emit("GAME_RESULT",data)
        if data.processed then S:ClearPending(gs.runId); if not saved then S:DeleteSlot(slot) end
        elseif not saved and GH_LogError then GH_LogError("DarkmoonPinball","Ergebnis nicht gesichert, Spielstand bleibt erhalten") end
        gs.resultData=data; gs.highScore=GetHighScore(gs.tableId)
    else gs.resultData={awardedXP=0,awardedGold=0,newHighscore=false} end
    if self.gameState~=gs then return end
    Call("ShowGameOver",gs)
end

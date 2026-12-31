-- ============================================================
--  ArgusOrbitDefense – Engine.lua
--  Spielfluss, State-Machine, OnUpdate-Loop, Sound, Pause/Resume.
--
--  State-Machine: IDLE → PLAYING → PAUSED → PLAYING
--                                          ↘ GAMEOVER
--                                          ↘ WAVE_CLEAR  (Level-Modus)
--
--  Regeln:
--  - GameLoop (Core/GameLoop) für OnUpdate-Loop
--  - OnHide → SaveAndPause (kein Spiel läuft im Hintergrund)
--  - GAME_RESULT-Event bei Win/Loss (uppercase)
--  - Spielregeln NUR in Logic.lua, UI NUR in Renderer.lua
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AOD_Engine = {}
local E = ArcadiaNexus.AOD_Engine

E._sessionId = nil

E.state     = "IDLE"
E.gameState = nil

local _gameLoop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_AOD_LoopFrame")
local _soundGuard = ArcadiaNexus.TimerGuard.New()

E._wasThrusting      = false
E._hunterWasThrusting = {}
E._engineSoundOn     = false

-- ── Klänge ────────────────────────────────────────────────────
-- Eigene aus _tools/gen_aod_sounds.py, Welle, Sieg und Niederlage aus dem gemeinsamen Satz.
local sounds = ArcadiaNexus.UI.Sounds.New({
    dir      = "Games\\ArgusOrbitDefense\\Assets\\sounds\\",
    settings = function() return ArcadiaNexus.AOD_Settings end,
    cues = {
        shot      = { file = "aod_shot",      switch = "soundOnShoot" },
        weapon    = { file = "aod_powerup",   switch = "soundOnShoot" },         -- Schnellfeuer, Streuschuss: hängen am Schuss
        explosion = { file = "aod_explosion", switch = "soundOnExplode" },
        lifeLost  = { file = "aod_explosion", switch = "soundOnLifeLost" },      -- auch: Auftrag gescheitert
        warn      = { file = "aod_warn",      switch = "soundOnWarn" },
        bomb      = { file = "aod_bomb",      switch = "soundOnPowerUpBomb" },
        life      = { file = "aod_powerup",   switch = "soundOnPowerUpLife" },   -- auch: geborgene Kristalle
        shield    = { file = "aod_shield",    switch = "soundOnPowerUpShield" },
        engine    = { file = "aod_engine",    switch = "soundOnEngine" },
        wave      = { shared = "reward",      switch = "soundOnWaveClear" },
        win       = { shared = "win",         switch = "soundOnWin" },
        lose      = { shared = "lose",        switch = "soundOnLose" },
    },
})
local POWERUP_SOUNDS = { BOMB = "bomb", LIFE = "life", SHIELD = "shield" }

-- Das Ergebnis klingt kurz nach der letzten Explosion, nicht gleichzeitig. Eigener Wächter: EngineStop leert _soundGuard.
local RESULT_DELAY = 0.35
local _resultGuard = ArcadiaNexus.TimerGuard.New()
local function PlayResult(name)
    _resultGuard:Cancel()
    _resultGuard:After(RESULT_DELAY, function() sounds:Play(name) end)
end

-- ── Triebwerk ─────────────────────────────────────────────────
-- Ein langes Stück, das sich mit weicher Blende wiederholt und beim Loslassen ausklingt.
local ENGINE_LENGTH, ENGINE_OVERLAP, ENGINE_FADE = 2.0, 0.12, 150   -- s, s, ms; Länge und Blende wie in _tools/gen_aod_sounds.py

local function EngineStop()
    _soundGuard:Cancel()
    sounds:Stop("engine", ENGINE_FADE)
    E._engineSoundOn = false
end

local function EngineStart()
    E._engineSoundOn = true
    sounds:Play("engine")
    _soundGuard:EveryTicker(ENGINE_LENGTH - ENGINE_OVERLAP, function()
        if E.state == "PLAYING" then sounds:Play("engine") else EngineStop() end
    end)
end

function E:_Book(result)
    local gs=self.gameState; if not gs then return end
    local S=ArcadiaNexus.AOD_Settings
    local data={gameId="ARGUSORBDEFENSE",difficulty=gs.gameMode.."_"..gs.difficulty,
        aiDifficulty=gs.difficulty,gameMode=gs.gameMode,ruleVersion=2,runId=gs.runId,
        score=gs.score,result=result or "STATS",closed=result=="WIN" or result=="LOSS",
        stats={meteorsKilled=gs.meteorsKilled,huntersKilled=gs.huntersKilled,
            clearedWave=gs.clearedWave,clearedLevel=gs.clearedLevel,stagesCleared=gs.stagesCleared,
            hardLevelsCleared=gs.hardLevelsCleared,bombLevelsCleared=gs.bombLevelsCleared}}
    -- Spielende: Spielstand erst löschen, wenn das Ergebnis gesichert oder gebucht ist (Roadmap 1.25, Schritt 2).
    local slot=self.activeSlot
    local saved=S:SavePending(data)
    if data.closed and saved then S:ClearProgress(slot) end
    ArcadiaNexus.Engine:Emit("GAME_RESULT",data)
    if data.processed then S:ClearPending(gs.runId); if data.closed and not saved then S:ClearProgress(slot) end
    elseif data.closed and not saved and GH_LogError then GH_LogError("ArgusOrbitDefense","Ergebnis nicht gesichert, Spielstand bleibt erhalten") end
    if self.gameState==gs then self.resultData=data end
end
local STATS_BOOK_EVERY = 3 -- Sekunden zwischen zwei Zwischenbuchungen (E-AU5)

--- Haben sich die gebuchten Zähler seit dem letzten Beleg geändert (oder gibt es noch keinen)?
function E:_StatsChanged(gs)
    local old=ArcadiaNexus.LocalResults:GetReceipt(gs.runId)
    local st=old and old.personalStats
    return not old or gs.meteorsKilled~=(st and st.meteorsKilled) or gs.huntersKilled~=(st and st.huntersKilled)
end
function E:RetryPending()
    local S=ArcadiaNexus.AOD_Settings
    for id,data in pairs(ArcadiaNexus.AOD_Logic:Copy(S:GetPending())) do
        ArcadiaNexus.Engine:Emit("GAME_RESULT",data)
        if data.processed then S:ClearPending(id) end
    end
end

-- ── Loop-Frame ────────────────────────────────────────────────
function E:_StartLoop()
    _gameLoop:Start(function(dt) E:_Tick(dt) end, {
        stateCheck = function() return E.state == "PLAYING" end,
    })
end

function E:_StopLoop()
    EngineStop()
    _gameLoop:Stop()
end

--- Offener Dialog, vor allem „Laufendes Spiel verlassen?“: Das Spiel wartet, Tasten gehen weiter (Audit 1.3.0, P2).
function E:DialogOpen()
    local UI = ArcadiaNexus.UI
    return UI ~= nil and UI.IsInputOverlayOpen ~= nil and UI.IsInputOverlayOpen()
end

-- ── Tick ──────────────────────────────────────────────────────
function E:_Tick(dt)
    local Logic    = ArcadiaNexus.AOD_Logic
    local Renderer = ArcadiaNexus.AOD_Renderer
    local gs       = self.gameState
    if self.state~="PLAYING" or not Logic or not Renderer or not gs then return end

    if self:DialogOpen() then
        self:_NeutralizeInput()
        if E._engineSoundOn then EngineStop() end
        return
    end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then self:_NeutralizeInput() end
    local actions = Logic:Tick(gs, dt)
    local sid=self._sessionId
    local stageClear=false
    for _,act in ipairs(actions) do if act.type=="wave_clear" then stageClear=true end end
    -- Freeze before callbacks and synchronous progression events.
    if gs.gameOver or gs.win then self.state="GAMEOVER"; self:_StopLoop(); self:_NeutralizeInput()
    elseif stageClear and gs.gameMode=="levels" then self.state="WAVE_CLEAR"; self:_StopLoop(); self:_NeutralizeInput() end
    -- Endergebnis und Stufenwechsel sofort; Zwischenstände (STATS) höchstens alle 3 s, auch nach einer Ablehnung.
    -- Vorher buchte jeder Abschuss eine ganze Transaktion, bei Ablehnung in jedem Frame (PLAN_AUDIT_2026-11-22, G-14, E-AU5).
    if gs.gameOver or gs.win or stageClear then
        self:_Book(gs.win and "WIN" or gs.gameOver and "LOSS" or "STATS")
    elseif self:_StatsChanged(gs) then
        local now = GetTime and GetTime() or 0
        if now >= (self._nextStatsBook or 0) then
            self._nextStatsBook = now + STATS_BOOK_EVERY
            self:_Book("STATS")
        end
    end
    if self.gameState~=gs or self._sessionId~=sid then return end

    -- Triebwerk: klingt, solange der Spieler oder ein Gegner Schub gibt
    -- "thrusting" = echter Schub (keyThrust), nicht nur Rotation
    local anyThrusting = false
    local ship = gs.ship
    if ship and ship.alive and ship.thrusting then
        anyThrusting = true
    end
    if not anyThrusting then
        for _, h in ipairs(gs.hunters) do
            if h.thrusting then anyThrusting = true; break end
        end
    end
    if anyThrusting and self.state=="PLAYING" then
        if not E._engineSoundOn then EngineStart() end
    elseif E._engineSoundOn then EngineStop() end

    -- Renderer immer aktualisieren (bevor Overlays erscheinen)
    Renderer:UpdatePhysics(gs)
    if self.gameState~=gs or self._sessionId~=sid then return end
    Renderer:UpdateHUD(gs)
    if self.gameState~=gs or self._sessionId~=sid then return end

    -- Nachgelagerte Auswertung der Actions
    local doGameOver = false
    local doWaveClear = false
    local doWin = false

    for _, act in ipairs(actions) do
        if self.gameState~=gs or self._sessionId~=sid then return end
        if act.type == "shoot" then
            sounds:Play("shot")
            Renderer:OnShoot(gs)

        elseif act.type == "meteor_destroyed" then
            sounds:Play("explosion")
            Renderer:OnMeteorDestroyed(act.meteor, act.bomb)

        elseif act.type == "hunter_destroyed" then
            sounds:Play("explosion")
            Renderer:OnHunterDestroyed(act.hunter, act.bomb)

        elseif act.type == "bomb_explode" then
            local Settings = ArcadiaNexus.AOD_Settings
            if Settings and Settings:Get("screenFlash") then
                Renderer:FlashScreen(1, 0.95, 0.6, 0.4)
            end
            Renderer:OnBombExplode(act.x, act.y, act.radius)

        elseif act.type == "powerup_collected" then
            sounds:Play(POWERUP_SOUNDS[act.puType] or "weapon")
            Renderer:OnPowerUpCollected(act.puType, gs)

        elseif act.type == "powerup_activated" then
            Renderer:UpdatePowerUpBar(gs)

        elseif act.type == "powerup_expired" then
            Renderer:OnPowerUpExpired(act.puType, gs)

        elseif act.type == "ship_died" then
            sounds:Play("lifeLost")
            local Settings = ArcadiaNexus.AOD_Settings
            if Settings and Settings:Get("screenFlash") then
                Renderer:FlashScreen(1, 0.1, 0.1, 0.3)
            end
            Renderer:OnShipDied(gs)

        elseif act.type == "ship_respawned" then
            Renderer:OnShipRespawned(gs)

        elseif act.type == "blast" then
            sounds:Play("explosion")
            Renderer:OnBlast(act.x, act.y, act.radius)

        elseif act.type == "boss_warn" then
            sounds:Play("warn")

        elseif act.type == "foe_hit" or act.type == "boss_hit" or act.type == "blocked" then
            Renderer:OnSpark(act.type, act.x, act.y)

        elseif act.type == "shard" then
            sounds:Play("life")
            Renderer:OnSpark(act.type, act.x, act.y)

        elseif act.type == "mine_destroyed" or act.type == "target_hurt" or act.type == "convoy_lost" or act.type == "boss_destroyed" then
            sounds:Play("explosion")
            Renderer:OnSpark(act.type, act.x, act.y)

        elseif act.type == "mission_failed" then
            sounds:Play("lifeLost")
            if ArcadiaNexus.AOD_Settings:Get("screenFlash") then Renderer:FlashScreen(1, 0.1, 0.1, 0.3) end
            Renderer:OnMissionFailed(act.kind, gs)

        elseif act.type == "life_gained" then
            Renderer:UpdateHUD(gs)

        elseif act.type == "stat_meteor" then
            -- Monotone run totals are committed by LocalResults.

        elseif act.type == "stat_hunter" then
            -- Monotone run totals are committed by LocalResults.

        elseif act.type == "wave_started" then
            Renderer:ShowWaveBanner(self.gameState)

        elseif act.type == "wave_clear" then
            -- Endless: Loop läuft weiter, Logic steuert den Wave-Wechsel selbst
            -- Level-Modus: Engine übernimmt (WAVE_CLEAR-State, Overlay)
            if self.gameState and self.gameState.gameMode == "levels" then
                doWaveClear = true
            else
                -- Endless: Fortschritt sofort auswerten und kurz im HUD anzeigen.
                -- Stage progress was committed before presentation.
                local Settings = ArcadiaNexus.AOD_Settings
                if Settings and Settings:Get("screenFlash") then
                    Renderer:FlashScreen(0.3, 0.6, 1, 0.2)
                end
                Renderer:UpdateHUD(self.gameState)
            end

        elseif act.type == "game_over" then
            doGameOver = true

        elseif act.type == "game_win" then
            doWin = true
        end
    end

    if doWin then
        self:_HandleWin()
    elseif doGameOver then
        self:_HandleGameOver()
    elseif doWaveClear then
        self:_HandleWaveClear()
    end
end

-- ── Key-Input ─────────────────────────────────────────────────
function E:HandleKey(action, pressed)
    local gs = self.gameState
    if action~="PAUSE" and self.state~="PLAYING" then return end
    if action == "ROTATE_LEFT"  then if gs then gs.keyLeft   = pressed end
    elseif action == "ROTATE_RIGHT" then if gs then gs.keyRight  = pressed end
    elseif action == "THRUST"       then if gs then gs.keyThrust = pressed end
    elseif action == "FIRE"         then if gs then gs.keyFire   = pressed end
    elseif action == "PAUSE" and pressed then
        if E.state == "PLAYING" then
            self:Pause()
        elseif E.state == "PAUSED" then
            self:Resume()
        end
    end
end

-- ── StartGame ────────────────────────────────────────────────
function E:StartGame(difficulty,gameMode,resumeSaved)
    local L,R,S=ArcadiaNexus.AOD_Logic,ArcadiaNexus.AOD_Renderer,ArcadiaNexus.AOD_Settings
    if not L or not R or not S then return end
    local config=type(difficulty)=="table" and difficulty or {difficulty=difficulty,gameMode=gameMode,mode=resumeSaved and "continue" or "new"}
    local slot=tonumber(config.slot or S:GetActiveSlot())
    if not slot or slot%1~=0 or slot<1 or slot>S.MAX_SLOTS then return end
    local saved=config.mode=="continue" and S:LoadProgress(slot) or nil
    if config.mode=="continue" and not saved then return end
    if saved and saved.version and saved.version~=2 and saved.version~=L.SAVE_VERSION then return end
    local diff=saved and (saved.difficulty or saved.diff) or config.difficulty or S:Get("difficulty")
    local mode=saved and (saved.gameMode or saved.mode) or config.gameMode or S:Get("gameMode")
    if not L.DIFFICULTY_DEFS[diff] or mode~="levels" and mode~="endless" then return end
    local gs=L:NewState(diff,mode,saved)
    if not gs then return end
    if type(gs.level)~="number" or gs.level%1~=0 or gs.level<1 or gs.level>30
        or type(gs.lives)~="number" or gs.lives%1~=0 or gs.lives<1 or gs.lives>L.MAX_LIVES then return end
    if saved and saved.version then
        local receipt=ArcadiaNexus.LocalResults:GetReceipt(gs.runId)
        if not ArcadiaNexus.LocalResults:GetSerial("ARGUSORBDEFENSE",gs.runId) or receipt and receipt.closed then return end
    end
    self:RetryPending()
    if saved and saved.version then
        local receipt=ArcadiaNexus.LocalResults:GetReceipt(gs.runId)
        if receipt and receipt.closed then return end
    end
    if self.gameState and self.state~="IDLE" and self.state~="GAMEOVER" then S:SaveProgress(self.gameState,self.activeSlot,self.state) end
    local sid=ArcadiaNexus.Lifecycle:ClaimRestart("ARGUSORBDEFENSE",self._sessionId)
    if not sid then return false end
    self:_StopLoop(); self:_NeutralizeInput(); _resultGuard:Cancel()
    self._sessionId=sid
    self.activeSlot=slot; S:SetActiveSlot(slot)
    if not saved or not saved.version then
        gs.runId=ArcadiaNexus.LocalResults:NewRun("ARGUSORBDEFENSE")
        L:SpawnWave(gs)
    end
    self.gameState=gs; self.state=saved and saved.version and saved.phase or "PLAYING"
    if config.mode~="continue" then S:ClearProgress(slot) end
    R:OnGameStarted(gs); R:UpdatePhysics(gs)
    if self.state=="WAVE_CLEAR" then R:ShowWaveClear(gs)
    elseif self.state=="PAUSED" then R:ShowPause()
    else self:_StartLoop() end
end

-- ── StopGame ─────────────────────────────────────────────────
function E:StopGame()
    _resultGuard:Cancel()
    if self.gameState and self.state~="IDLE" and self.state~="GAMEOVER" then self:SaveAndPause() end
    if E._sessionId then
        ArcadiaNexus.Lifecycle:EndGame("ARGUSORBDEFENSE", E._sessionId)
        E._sessionId = nil
    end
    self:_StopLoop()
    self:_NeutralizeInput()
    E.state               = "IDLE"
    E._wasThrusting       = false
    E._hunterWasThrusting = {}
    EngineStop()
    self.gameState = nil
    local R = ArcadiaNexus.AOD_Renderer
    if R then R:EnterIdleState() end
end

-- ── Pause / Resume ───────────────────────────────────────────
function E:Pause()
    if E.state ~= "PLAYING" then return end
    E.state = "PAUSED"
    self:_StopLoop()
    self:_NeutralizeInput()
    local R = ArcadiaNexus.AOD_Renderer
    if R then R:ShowPause() end
end

function E:Resume()
    if E.state ~= "PAUSED" then return end
    self:_NeutralizeInput()
    E.state = "PLAYING"
    local R = ArcadiaNexus.AOD_Renderer
    if R then R:HidePause() end
    self:_StartLoop()
end

-- ── SaveAndPause (OnHide-Handler) ────────────────────────────
function E:SaveAndPause()
    _resultGuard:Cancel()
    if E._sessionId then
        ArcadiaNexus.Lifecycle:PauseGame("ARGUSORBDEFENSE", E._sessionId)
    end
    local gs       = self.gameState
    local Settings = ArcadiaNexus.AOD_Settings
    -- Gedrosselte Zwischenstände vor dem Speichern nachbuchen, damit nach Pause/Schließen nichts liegen bleibt (G-14).
    if gs and (self.state=="PLAYING" or self.state=="PAUSED") and self:_StatsChanged(gs) then
        self._nextStatsBook = nil
        self:_Book("STATS")
    end
    if gs and Settings and (self.state=="PLAYING" or self.state=="PAUSED" or self.state=="WAVE_CLEAR") then
        Settings:SaveProgress(gs,self.activeSlot,self.state)
    end
    self:_StopLoop()
    self:_NeutralizeInput()
    if E._sessionId then
        ArcadiaNexus.Lifecycle:EndGame("ARGUSORBDEFENSE", E._sessionId)
        E._sessionId = nil
    end
    E.state = "IDLE"
    self.gameState = nil
end

-- ── Wave Clear (Level-Modus) ─────────────────────────────────
function E:_HandleWaveClear()
    self:_StopLoop()
    E.state = "WAVE_CLEAR"
    local gs       = self.gameState
    local Settings = ArcadiaNexus.AOD_Settings
    local Renderer = ArcadiaNexus.AOD_Renderer
    if not gs then return end

    PlayResult("wave")
    local flash = Settings and Settings:Get("screenFlash")
    if flash and Renderer then
        Renderer:FlashScreen(0.4, 0.6, 1, 0.25)  -- blauer Flash
    end

    if Renderer then Renderer:ShowWaveClear(gs) end
end

-- ── Nächstes Level (Level-Modus, aufgerufen vom Renderer) ────
function E:ContinueToNextLevel(expectedStageId)
    local Logic    = ArcadiaNexus.AOD_Logic
    local Renderer = ArcadiaNexus.AOD_Renderer
    local gs       = self.gameState
    if self.state~="WAVE_CLEAR" or not Logic or not Renderer or not gs or not gs.allClear or gs.gameMode~="levels" or gs.level>=30 then return end
    if expectedStageId and expectedStageId~=gs.stageId then return end
    self:_NeutralizeInput()
    -- Nach jedem dritten Level steht zuerst eine Verbesserung an (Stände aus 1.3.0 holen fehlende nach).
    local offer=Logic:MakeOffer(gs)
    if offer and #offer>0 then Renderer:ShowUpgradeChoice(gs); return end
    gs.offer=nil

    gs.level    = gs.level + 1
    gs.allClear = false
    gs.wave     = gs.level

    -- Aktive Power-Ups beim Level-Wechsel behalten
    E.state = "PLAYING"
    Logic:SpawnWave(gs)
    Renderer:OnLevelAdvanced(gs)
    self:_StartLoop()
end

--- Gewählte Karte: wirkt sofort, dann folgt die nächste Wahl oder das nächste Level.
function E:PickUpgrade(id,expectedStageId)
    local gs=self.gameState
    if self.state~="WAVE_CLEAR" or not gs or expectedStageId and expectedStageId~=gs.stageId then return end
    if ArcadiaNexus.AOD_Logic:PickUpgrade(gs,id) then self:ContinueToNextLevel(gs.stageId) end
end

-- ── Win (Level-Modus: alle 30 Level) ────────────────────────
function E:_HandleWin()
    self:_StopLoop()
    E.state = "GAMEOVER"
    local gs       = self.gameState
    local Settings = ArcadiaNexus.AOD_Settings
    local Renderer = ArcadiaNexus.AOD_Renderer
    if not gs then return end

    PlayResult("win")
    if Renderer then Renderer:ShowVictory(gs) end
end

-- ── Game Over ────────────────────────────────────────────────
function E:_HandleGameOver()
    self:_StopLoop()
    E.state = "GAMEOVER"
    local gs       = self.gameState
    local Settings = ArcadiaNexus.AOD_Settings
    local Renderer = ArcadiaNexus.AOD_Renderer
    if not gs then return end

    PlayResult("lose")
    if Renderer then Renderer:ShowGameOver(gs) end
end

-- ── Hilfsfunktion: alle Tastatur-Flags löschen ───────────────
function E:_ClearKeys()
    local gs = self.gameState
    if gs then
        gs.keyLeft   = false
        gs.keyRight  = false
        gs.keyThrust = false
        gs.keyFire   = false
    end
end

function E:_NeutralizeInput()
    self:_ClearKeys()
    local R=ArcadiaNexus.AOD_Renderer
    if R and R.NeutralizeInput then R:NeutralizeInput() end
end


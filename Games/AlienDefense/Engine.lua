-- ============================================================
--  AlienDefense – Engine.lua
--  Spielfluss, State-Machine, OnUpdate-Loop, Pause/Resume.
--
--  State-Machine: IDLE → PLAYING → PAUSED → PLAYING
--                                         ↘ GAMEOVER
--
--  Regeln:
--  - GameLoop (Core/GameLoop) für OnUpdate-Loop
--  - OnHide → SaveAndPause (kein Spiel läuft im Hintergrund)
--  - GAME_RESULT-Event bei Win/Loss (uppercase)
--  - Spielregeln NUR in Logic/Waves/Base/Foes.lua, UI NUR in Renderer/Hud.lua
--  - Zwischen den Wellen: TRANSITION, dort ist die Werkstatt offen
--  - Eigene Klänge via PlaySoundFile; Win bleibt SOUNDKIT-ID
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AD_Engine = {}
local E = ArcadiaNexus.AD_Engine

E._sessionId = nil

E.state     = "IDLE"
E.gameState = nil

local _gameLoop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_AD_LoopFrame")

-- ── Eigene Klänge (_tools/gen_ad_sounds.py) ───────────────────
-- Kein StopSound: Samples dürfen überlappen, Retrigger wird gedrosselt.
local SND_PATH          = "Interface\\AddOns\\ArcadiaNexus\\Games\\AlienDefense\\assets\\sound\\"
local SND_PLAYER_SHOOT  = SND_PATH .. "ad_shot.ogg"
local SND_ALIEN_SHOOT   = SND_PATH .. "ad_alien_shot.ogg"
local SND_ENEMY_DEFEAT  = SND_PATH .. "ad_explosion.ogg"
local SND_PLAYER_DEFEAT = SND_PATH .. "ad_hit.ogg"
local SND_POWER_UP      = SND_PATH .. "ad_crate.ogg"
local SND_WIN           = 8959  -- UI_ACHIEVEMENT_TOAST_SPARK

local SND_GAP = {
    soundOnShoot      = 0.22, -- SINGLE 0.25 s → jedes Feuer, max. ~2 Stimmen
    soundOnAlienShoot = 0.18, -- Dual-Salve im selben Tick = 1 Stimme
    soundOnAlienDeath = 0.16, -- Laser-Mehrfachkill im selben Tick = 1 Stimme
    soundOnPlayerHit  = 0.45,
    soundOnWeaponDrop = 0.40,
    soundOnLose       = 0.45,
}

-- Aktion der Logik → Einstellung, Klang
local ACTION_SOUNDS = {
    player_shoot     = { "soundOnShoot", SND_PLAYER_SHOOT },
    alien_shoot      = { "soundOnAlienShoot", SND_ALIEN_SHOOT },
    alien_killed     = { "soundOnAlienDeath", SND_ENEMY_DEFEAT },
    boss_killed      = { "soundOnAlienDeath", SND_ENEMY_DEFEAT },
    rocket_blast     = { "soundOnAlienDeath", SND_ENEMY_DEFEAT },
    player_hit       = { "soundOnPlayerHit", SND_PLAYER_DEFEAT },
    building_hit     = { "soundOnPlayerHit", SND_PLAYER_DEFEAT },
    weapon_collected = { "soundOnWeaponDrop", SND_POWER_UP },
}

local _lastPlay = {}

local function Now()
    if GetTime then return GetTime() end
    return 0
end

local function PlayADFile(Settings, key, path)
    if not Settings or not Settings:Get(key) then return end
    local t = Now()
    local last = _lastPlay[key]
    local gap = SND_GAP[key] or 0.20
    if last and (t - last) < gap then return end
    _lastPlay[key] = t
    PlaySoundFile(path, "Master")
end

-- ── Loop-Frame ────────────────────────────────────────────────
function E:_StartLoop()
    _gameLoop:Start(function(dt) E:_Tick(dt) end, {
        stateCheck = function() return E.state == "PLAYING" end,
    })
end

function E:_StopLoop()
    _gameLoop:Stop()
end

--- Offener Dialog, vor allem „Laufendes Spiel verlassen?“: Das Spiel wartet, Tasten gehen weiter (Audit 1.3.0, P2).
function E:DialogOpen()
    local UI = ArcadiaNexus.UI
    return UI ~= nil and UI.IsInputOverlayOpen ~= nil and UI.IsInputOverlayOpen()
end

-- ── Tick ──────────────────────────────────────────────────────
function E:_Tick(dt)
    local Logic    = ArcadiaNexus.AD_Logic
    local Renderer = ArcadiaNexus.AD_Renderer
    local Settings = ArcadiaNexus.AD_Settings
    local gs       = self.gameState
    if self.state ~= "PLAYING" or not Logic or not Renderer or not gs then return end
    if self:DialogOpen() then self:_NeutralizeInput(); return end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then self:_NeutralizeInput() end

    local actions = Logic:Tick(gs, dt)
    local sid = self._sessionId

    -- flags (wie BlockBreaker — Renderer läuft immer durch)
    local doGameOver  = false
    local doWaveWin   = false

    for _,act in ipairs(actions) do
        if act.type=="game_over" then doGameOver=true
        elseif act.type=="wave_cleared" then doWaveWin=true end
    end
    -- Result gates and persistence precede every presentation callback. A hit
    -- effect may hide the renderer or a result listener may start a new run.
    if doGameOver then self:_HandleGameOver(true)
    elseif doWaveWin then self:_HandleWaveWin(true) end
    if self.gameState~=gs or self._sessionId~=sid then return end

    for _, act in ipairs(actions) do
        if self.gameState~=gs or self._sessionId~=sid then return end
        local sound = ACTION_SOUNDS[act.type]
        if sound then PlayADFile(Settings, sound[1], sound[2]) end
        if Settings:Get("screenFlash") then
            if act.type == "player_hit" then Renderer:FlashScreen(1, 0.55, 0.1, 0.25)
            elseif act.type == "building_hit" then Renderer:FlashScreen(1, 0.1, 0.1, act.lost and 0.6 or 0.3) end
        end
        Renderer:OnAction(act, gs)
    end
    if self.gameState~=gs or self._sessionId~=sid then return end

    Renderer:UpdatePhysics(gs, dt)
    Renderer:UpdateHUD(gs)
    if doGameOver then self:_PresentGameOver(gs)
    elseif doWaveWin then Renderer:ShowWaveWin(gs) end
end

-- Commit deltas at saves, wave boundaries and terminal results. The receipt
-- owns the monotonic counters; repeated payloads are harmless.
function E:_Book(gs, result)
    if self._booking then return false end
    local data = {gameId="ALIENDEFENSE", difficulty=gs.difficulty, runId=gs.runId,
        ruleVersion=2, score=gs.score, result=result or gs.runResult or "STATS",
        closed=gs.gameOver or gs.runClosed or false,
        stats={clearedWave=gs.clearedWave or 0, wavesCleared=gs.totalWavesCleared or 0, enemiesKilled=gs.totalKillsAllWaves or 0}}
    local S = ArcadiaNexus.AD_Settings
    -- Spielende: Spielstand erst löschen, wenn das Ergebnis gesichert oder gebucht ist (Roadmap 1.25, Schritt 2).
    local terminal, slot = (gs.gameOver or gs.runClosed) and true or false, self.activeSlot
    local saved = S:SavePending(data)
    if terminal and saved then S:ClearProgress(slot) end
    self._booking = true
    ArcadiaNexus.Engine:Emit("GAME_RESULT", data)
    self._booking = nil
    if data.processed then
        S:ClearPending(gs.runId)
        if terminal and not saved then S:ClearProgress(slot) end
    elseif terminal and not saved and GH_LogError then
        GH_LogError("AlienDefense", "Ergebnis nicht gesichert, Spielstand bleibt erhalten")
    end
    gs.resultData=data
    return data.processed == true
end

function E:RetryPending()
    local S=ArcadiaNexus.AD_Settings
    for id,data in pairs(S:GetPending()) do
        ArcadiaNexus.Engine:Emit("GAME_RESULT", data)
        if data.processed then S:ClearPending(id) end
    end
end

function E:_Save()
    local gs, S = self.gameState, ArcadiaNexus.AD_Settings
    if not gs then return end
    local slot = self.activeSlot
    -- Spielende: das Löschen übernimmt _Book, sobald das Ergebnis gesichert ist.
    if not gs.gameOver and not gs.runClosed then S:SaveProgress(gs, self.activeSlot) end
    self:_Book(gs)
    if self.gameState == gs and self.activeSlot == slot and not gs.gameOver and not gs.runClosed then
        S:SaveProgress(gs, slot)
    end
end

-- ── StartGame ──────────────────────────────────────────────────
function E:StartGame(difficulty, resumeSaved)
    local Logic    = ArcadiaNexus.AD_Logic
    local Renderer = ArcadiaNexus.AD_Renderer
    local Settings = ArcadiaNexus.AD_Settings
    if not Logic or not Renderer then return end

    local config = difficulty
    if type(difficulty) ~= "table" then
        config = {
            slot       = Settings and Settings:GetActiveSlot() or 1,
            mode       = resumeSaved and "continue" or "new",
            difficulty = difficulty,
        }
    end
    local slot = tonumber(config.slot or (Settings and Settings:GetActiveSlot()) or 1)
    if not slot or slot ~= math.floor(slot) or slot < 1 or slot > Settings.MAX_SLOTS then return false end
    local mode = config.mode or "continue"
    if mode~="new" and mode~="continue" then return false end
    self:RetryPending()

    local diff = config.difficulty or (Settings and Settings:Get("difficulty")) or "easy"

    local savedProgress = nil
    if mode == "continue" and Settings then
        savedProgress = Settings:LoadProgress(slot)
        if savedProgress then diff = savedProgress.diff or diff end
    end

    local gs
    if savedProgress then
        -- Restore nimmt nur Stände der heutigen Regeln; ältere wertet CloseOldRuns.
        gs = Logic:Restore(savedProgress)
        if not gs or not ArcadiaNexus.LocalResults:GetSerial("ALIENDEFENSE",gs.runId) then return false end
        local receipt=ArcadiaNexus.LocalResults:GetReceipt(gs.runId)
        if receipt and (receipt.closed or receipt.score>gs.score
            or receipt.enemiesKilled>gs.totalKillsAllWaves or receipt.clearedWave>gs.clearedWave
            or receipt.wavesCleared>gs.totalWavesCleared
            or receipt.result~="STATS" and receipt.result~=gs.runResult) then return false end
    else
        gs = Logic:NewState(diff)
        Logic:StartWave(gs)
    end
    local SM = ArcadiaNexus.ScoreManager
    if SM then gs.highScore = SM:GetBestScore("ALIENDEFENSE", gs.difficulty) end
    local sid = ArcadiaNexus.Lifecycle:ClaimRestart("ALIENDEFENSE", E._sessionId)
    if not sid then return false end
    if mode == "new" and Settings then Settings:ResetSlot(slot) end
    if not savedProgress then
        gs.runId = ArcadiaNexus.LocalResults:NewRun("ALIENDEFENSE")
    end
    if Settings then Settings:SetActiveSlot(slot) end
    self.activeSlot = slot
    self:_StopLoop()
    self.gameState = gs
    E._sessionId = sid
    E.state = gs.waveWon and "TRANSITION" or "PLAYING"
    self:_NeutralizeInput()
    self:_Save()
    if self.gameState ~= gs then return false end
    Renderer:OnGameStarted(gs)
    if gs.waveWon then Renderer:ShowWaveWin(gs) else self:_StartLoop() end
    return true
end

-- ── StopGame ──────────────────────────────────────────────────
function E:StopGame()
    if E._sessionId then
        ArcadiaNexus.Lifecycle:EndGame("ALIENDEFENSE", E._sessionId)
        E._sessionId = nil
    end
    self:_StopLoop()
    local gs = self.gameState
    if gs and gs.waveWon and gs.wave == 30 and not gs.endlessChosen then gs.runClosed = true end
    self:_Save()
    if self.gameState~=gs then return end
    E.state = "IDLE"
    self.gameState = nil
    local R = ArcadiaNexus.AD_Renderer
    if R then R:EnterIdleState() end
end

-- ── Pause / Resume ────────────────────────────────────────────
function E:_NeutralizeInput()
    if self.gameState then ArcadiaNexus.AD_Logic:Neutralize(self.gameState) end
    local R=ArcadiaNexus.AD_Renderer
    if R and R.NeutralizeInput then R:NeutralizeInput() end
end

-- Pause meldet sich beim Lifecycle und speichert (guide_11: „Pause/Beenden speichert den Lauf“; PLAN_AUDIT_2026-11-22, G-01).
function E:Pause()
    if E.state ~= "PLAYING" then return end
    local gs = self.gameState
    E.state = "PAUSED"
    self:_StopLoop()
    self:_NeutralizeInput()
    if E._sessionId then ArcadiaNexus.Lifecycle:PauseGame("ALIENDEFENSE", E._sessionId) end
    self:_Save()
    if self.gameState ~= gs or E.state ~= "PAUSED" then return end
    local R = ArcadiaNexus.AD_Renderer
    if R then R:ShowPause() end
end

function E:Resume()
    if E.state ~= "PAUSED" then return end
    local R = ArcadiaNexus.AD_Renderer
    if R and ArcadiaNexus.UI.IsResultDialogVisible(R._fieldFrame) then return end
    self:_NeutralizeInput()
    if E._sessionId then ArcadiaNexus.Lifecycle:ResumeGame("ALIENDEFENSE", E._sessionId) end
    E.state = "PLAYING"
    if R then R:HidePause() end
    self:_StartLoop()
end

function E:TogglePause()
    local R = ArcadiaNexus.AD_Renderer
    if R and ArcadiaNexus.UI.IsResultDialogVisible(R._fieldFrame) then return end
    if E.state == "PLAYING" then self:Pause()
    elseif E.state == "PAUSED" then self:Resume() end
end

-- ── SaveAndPause (OnHide-Handler) ─────────────────────────────
function E:SaveAndPause()
    local gs, sid = self.gameState, E._sessionId
    if E._sessionId then
        ArcadiaNexus.Lifecycle:PauseGame("ALIENDEFENSE", E._sessionId)
    end
    self:_NeutralizeInput()
    self:_StopLoop()
    self:_Save()
    if self.gameState~=gs or self._sessionId~=sid then return end
    if E._sessionId then
        ArcadiaNexus.Lifecycle:EndGame("ALIENDEFENSE", E._sessionId)
        E._sessionId = nil
    end
    E.state = "IDLE"
    self.gameState = nil
end

-- ── Welle gewonnen ────────────────────────────────────────────
function E:_HandleWaveWin(deferPresentation)
    local gs = self.gameState
    if self.state ~= "PLAYING" or not gs or not gs.waveWon or gs.handledWaveId == gs.waveId then return false end
    gs.handledWaveId = gs.waveId -- before synchronous result callbacks
    self.state = "TRANSITION"
    self:_StopLoop()
    self:_NeutralizeInput()
    if gs.wave == 30 and not gs.runResult then gs.runResult = "WIN" end
    self:_Save()
    if self.gameState ~= gs or self.state ~= "TRANSITION" then return true end
    if ArcadiaNexus.AD_Settings:Get("soundOnWin") then PlaySound(SND_WIN, "Master") end
    gs.highScore = math.max(gs.highScore or 0, gs.score)
    if not deferPresentation then ArcadiaNexus.AD_Renderer:ShowWaveWin(gs) end
    return true
end

function E:ContinueToNextWave(expectedWaveId)
    local gs, Logic, Renderer = self.gameState, ArcadiaNexus.AD_Logic, ArcadiaNexus.AD_Renderer
    if self.state ~= "TRANSITION" or not gs or not gs.waveWon
        or expectedWaveId and expectedWaveId ~= gs.waveId then return false end
    self:_Save()
    if self.gameState ~= gs or self.state ~= "TRANSITION" then return false end
    if not gs.resultData or not gs.resultData.processed then
        Renderer:ShowWaveWin(gs) -- keep a retryable transition visible
        return false
    end
    if not Logic:AdvanceWave(gs, gs.endlessChosen) then return false end
    self.state = "PLAYING"
    Renderer:OnWaveAdvanced(gs)
    self:_Save()
    self:_StartLoop()
    return true
end

function E:_HandleGameOver(deferPresentation)
    local gs = self.gameState
    if self.state ~= "PLAYING" or not gs or not gs.gameOver or gs.runClosed then return false end
    gs.runClosed = true
    gs.runResult = gs.runResult or "LOSS"
    self.state = "GAMEOVER"
    self:_StopLoop()
    ArcadiaNexus.AD_Logic:Neutralize(gs)
    self:_Save()
    if self.gameState ~= gs or self.state ~= "GAMEOVER" then return true end
    if gs.invaded then PlayADFile(ArcadiaNexus.AD_Settings, "soundOnLose", SND_PLAYER_DEFEAT) end
    gs.highScore = math.max(gs.highScore or 0, gs.score)
    if not deferPresentation then self:_PresentGameOver(gs) end
    return true
end

function E:_PresentGameOver(gs)
    if self.gameState~=gs or self.state~="GAMEOVER" then return end
    local Renderer = ArcadiaNexus.AD_Renderer
    -- Die Trümmer der letzten Gebäude ausrollen lassen, dann erst der Dialog. Gebucht ist schon.
    if gs.invaded then
        local sid, left = self._sessionId, 1.2
        _gameLoop:Start(function(dt)
            if self.gameState ~= gs or self._sessionId ~= sid then self:_StopLoop(); return end
            left = left - dt
            Renderer:UpdatePhysics(gs, dt) -- FX only; frozen final gameplay
            if left <= 0 then self:_StopLoop(); Renderer:ShowGameOver(gs) end
        end, {stateCheck=function() return self.state=="GAMEOVER" end})
    else Renderer:ShowGameOver(gs) end
end

-- ── Rakete und Kuppel (Tasten W und S) ────────────────────────
function E:Rocket()
    local gs = self.gameState
    if self.state ~= "PLAYING" or not gs or not ArcadiaNexus.AD_Logic:FireRocket(gs) then return false end
    PlayADFile(ArcadiaNexus.AD_Settings, "soundOnShoot", SND_PLAYER_SHOOT)
    return true
end

function E:Dome()
    local gs = self.gameState
    if self.state ~= "PLAYING" or not gs or not ArcadiaNexus.AD_Logic:StartDome(gs) then return false end
    PlayADFile(ArcadiaNexus.AD_Settings, "soundOnWeaponDrop", SND_POWER_UP)
    return true
end

-- ── Werkstatt ─────────────────────────────────────────────────
--- Nach dem Sieg in Welle 30 öffnet die Werkstatt erst, wenn der Endlos-Modus gewählt ist.
function E:ChooseEndless(waveId)
    local gs = self.gameState
    if self.state ~= "TRANSITION" or not gs or gs.waveId ~= waveId then return false end
    gs.endlessChosen = true
    self:_Save()
    if self.gameState ~= gs or self.state ~= "TRANSITION" then return false end
    ArcadiaNexus.AD_Renderer:ShowWaveWin(gs)
    return true
end

function E:Buy(item, index, waveId)
    local gs = self.gameState
    if self.state ~= "TRANSITION" or not gs or gs.waveId ~= waveId or not ArcadiaNexus.AD_Logic:Buy(gs, item, index) then return false end
    ArcadiaNexus.AD_Settings:SaveProgress(gs, self.activeSlot)
    PlayADFile(ArcadiaNexus.AD_Settings, "soundOnWeaponDrop", SND_POWER_UP)
    ArcadiaNexus.AD_Renderer:RefreshShop(gs)
    return true
end

-- ── Durchgänge aus 1.3.0 ──────────────────────────────────────
--- Wertet und beendet alle laufenden Durchgänge nach alten Regeln (GDD §9). Wiederholbar: Der Platz wird erst frei, wenn das
--- Ergebnis gesichert oder gebucht ist. Rückgabe: Liste { slot, wave, score, result }.
function E:CloseOldRuns()
    local S, LR, out = ArcadiaNexus.AD_Settings, ArcadiaNexus.LocalResults, {}
    if self._sessionId or self._closing then return out end
    self._closing = true
    for slot = 1, S.MAX_SLOTS do
        local data = S:LegacyResult(slot)
        if data then
            LR:BookFinished(S:GetDB(), "saves", slot, data)
            out[#out + 1] = { slot = slot, wave = data.stats.clearedWave, score = data.score, result = data.result }
        end
    end
    self._closing = nil
    return out
end

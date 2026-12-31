local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Kegfall
    Games/Kegfall/Engine.lua
    Ablauf (docs/GDD/Kegfall/01_GDD.md §10 und §17): Besprechung (BRIEFING) → PLAYING ⇄ PAUSED → GAMEOVER (gebucht) → Karte.
    Endlos-Modus: nach einem geschafften Level CLEARED, dann die Besprechung des nächsten; ein Lauf wird erst am Ende gebucht.
    Jeder Versuch der Kampagne ist ein eigener Lauf mit eigener runId und wird genau einmal gebucht. Fortschritt und Sterne stehen im
    Speicherplatz und hängen nicht an der Buchung.
]]

ArcadiaNexus.KF_Engine = { board = nil, state = "IDLE", _sessionId = nil, _generation = 0, _held = {}, _blocked = {} }
local E = ArcadiaNexus.KF_Engine
local GAME_ID = "KEGFALL"
local BRIEFING_TIME = 3
local CLEARED_TIME = 1.4      -- Endlos-Modus: Pause zwischen zwei Leveln
local DIALOG_POLL = 0.2       -- so oft wird nachgesehen, ob ein Dialog noch offen ist
local RESULT_DELAY = 0.8      -- das letzte Bild bleibt kurz stehen

local loop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_KF_LoopFrame")
local guard = ArcadiaNexus.TimerGuard.New()

-- Eigene Klänge aus _tools/gen_kf_sounds.py; offener Ausgang, geschafftes Level und Niederlage aus dem gemeinsamen Satz.
local sounds = ArcadiaNexus.UI.Sounds.New({
    dir      = "Games\\Kegfall\\assets\\sounds\\",
    settings = function() return ArcadiaNexus.KF_Settings end,
    cues = {
        start   = { file = "kf_start",   switch = "soundOnStart" },
        jump    = { file = "kf_jump",    switch = "soundOnJump" },
        lever   = { file = "kf_lever",   switch = "soundOnGear" },
        valve   = { file = "kf_valve",   switch = "soundOnGear" },
        wall    = { file = "kf_wall",    switch = "soundOnGear" },
        hops    = { file = "kf_hops",    switch = "soundOnScore" },
        load    = { file = "kf_load",    switch = "soundOnScore" },
        jumped  = { file = "kf_jumped",  switch = "soundOnScore" },
        smashed = { file = "kf_smashed", switch = "soundOnScore", gap = 0.1 },     -- zwei Fässer prallen zusammen: ein Klang
        hit     = { file = "kf_hit",     switch = "soundOnHit" },
        open    = { shared = "notice",   switch = "soundOnOpen" },
        cleared = { shared = "reward",   switch = "soundOnWin" },      -- Level im Endlos-Modus
        won     = { shared = "win",      switch = "soundOnWin" },
        lost    = { shared = "lose",     switch = "soundOnLose" },
    },
})
-- Ereignisse eines Bilds: das erste klingt sofort, weitere kurz danach, was der Spieler wissen muss mit mehr Abstand.
local TICK_ORDER = { "hit", "lever", "valve", "jump", "wall", "load", "smashed", "hops", "jumped" }
local TICK_GAP, RESULT_GAP = 0.15, 0.35      -- s

local function PlayEvents(b, events)
    local seen, played = {}, nil
    for _, event in ipairs(events) do seen[event.type] = true end
    for _, name in ipairs(TICK_ORDER) do
        if seen[name] then
            if played then sounds:Follow(name, TICK_GAP) else played = sounds:Play(name) end
        end
    end
    if seen.open then sounds:Follow("open", RESULT_GAP) end
    if seen.won then sounds:Follow(b.run and "cleared" or "won", RESULT_GAP) end
    if seen.lost then sounds:Follow("lost", RESULT_GAP) end
end

local function Call(method, ...)
    local R = ArcadiaNexus.KF_Renderer
    if R and R[method] then R[method](R, ...) end
end

function E:_StartLoop()
    loop:Start(function(dt) E:_Tick(dt) end, { stateCheck = function() return E.state == "PLAYING" end })
end

--- Offener Dialog, vor allem „Laufendes Spiel verlassen?“: Das Spiel wartet, Tasten gehen weiter (Audit 1.3.0, P2).
function E:DialogOpen()
    local UI = ArcadiaNexus.UI
    return UI ~= nil and UI.IsInputOverlayOpen ~= nil and UI.IsInputOverlayOpen()
end

--- Timer, der bei offenem Dialog wartet.
local function AfterDialog(seconds, fn)
    guard:After(seconds, function()
        if E:DialogOpen() then AfterDialog(DIALOG_POLL, fn) else fn() end
    end)
end

--- Gehaltene Tasten gelten erst nach erneutem Druck wieder (Pause, Treffer, Tippen im Chat).
function E:_Neutralize()
    for token in pairs(self._held) do self._blocked[token] = true end
    if self.board then ArcadiaNexus.KF_Logic:Neutralize(self.board) end
end

function E:_SaveProgress()
    if self.board and (self.state == "BRIEFING" or self.state == "PLAYING" or self.state == "PAUSED") then
        ArcadiaNexus.KF_Settings[self.board.run and "SaveEndless" or "SaveRun"](ArcadiaNexus.KF_Settings, self.activeSlot, ArcadiaNexus.KF_Logic:Snapshot(self.board))
    end
end

function E:RetryPending()
    local S = ArcadiaNexus.KF_Settings
    for id, data in pairs(ArcadiaNexus.KF_Logic:Copy(S:GetPending())) do
        ArcadiaNexus.Engine:Emit("GAME_RESULT", data)
        if data.processed then S:ClearPending(id) end
    end
end

-- ============================================================
-- Beginnen
-- ============================================================
function E:NewCampaign(slot, difficulty)
    local S = ArcadiaNexus.KF_Settings
    if not S:NewCampaign(slot, difficulty) then return false end
    S:SetActiveSlot(slot)
    return true
end

function E:_Begin(slot, board, paused)
    self:RetryPending()
    self:_SaveProgress(); loop:Stop(); self:_Neutralize(); guard:Cancel(); sounds:Cancel()
    local previous = self._sessionId
    self._sessionId = ArcadiaNexus.Lifecycle:RestartGame(GAME_ID, previous)
    if not self._sessionId then self._sessionId = previous; return false end
    self._generation = self._generation + 1
    self.activeSlot = slot; ArcadiaNexus.KF_Settings:SetActiveSlot(slot)
    self.board, self.state = board, paused and "PAUSED" or "BRIEFING"
    self:_SaveProgress()
    local gen = self._generation
    Call("OnGameStarted", board)
    if self._generation ~= gen then return true end
    if paused then
        ArcadiaNexus.Lifecycle:PauseGame(GAME_ID, self._sessionId)
        Call("ShowPause")
    else self:_Brief(board) end
    return true
end

function E:_Brief(board)
    local gen = self._generation
    Call("ShowBriefing", board)
    AfterDialog(BRIEFING_TIME, function()
        if E._generation == gen and E.board == board and E.state == "BRIEFING" then E:EndBriefing() end
    end)
end

--- Level frisch beginnen. Nur freigeschaltete Level dieses Platzes.
function E:StartLevel(slot, level)
    local S = ArcadiaNexus.KF_Settings
    local campaign, def = S:GetCampaign(slot), ArcadiaNexus.KF_Levels:GetCampaignLevel(level)
    if not campaign or not def or not S:IsLevelUnlocked(slot, level) then return false end
    return self:_Begin(slot, ArcadiaNexus.KF_Logic:NewBoard({ def = def, level = level, difficulty = campaign.difficulty,
        runId = ArcadiaNexus.LocalResults:NewRun(GAME_ID) }), false)
end

--- Unterbrochenes Level pausiert fortsetzen. Ist der Stand nicht mehr gültig, wird nur er verworfen.
function E:Continue(slot)
    local S = ArcadiaNexus.KF_Settings
    local campaign = S:GetCampaign(slot)
    local run = campaign and campaign.run
    if not run then return false end
    local board = ArcadiaNexus.KF_Logic:Restore(run, ArcadiaNexus.KF_Levels:GetCampaignLevel(run.level))
    if not board or board.difficulty ~= campaign.difficulty or not ArcadiaNexus.LocalResults:CanBook(GAME_ID, board.runId) then
        S:SaveRun(slot, nil)
        return false
    end
    return self:_Begin(slot, board, true)
end

-- ============================================================
-- Endlos-Modus
-- ============================================================
--- Neuer Lauf. Ein unterbrochener Lauf im selben Platz wird vorher abgerechnet.
function E:StartEndless(slot, difficulty)
    local S, L = ArcadiaNexus.KF_Settings, ArcadiaNexus.KF_Logic
    if not L.DIFFS[difficulty] then return false end
    if self.state ~= "IDLE" then self:SaveAndPause() end
    self:_SettleEndless(slot)
    local run = L:NewRun(math.random(1, 2147483645), S:UnlockedHalls(slot))
    return self:_Begin(slot, L:EndlessBoard(run, difficulty, ArcadiaNexus.LocalResults:NewRun(GAME_ID)), false)
end

function E:ContinueEndless(slot)
    local S = ArcadiaNexus.KF_Settings
    local save = S:GetEndless(slot)
    if not save then return false end
    local board = ArcadiaNexus.KF_Logic:RestoreEndless(save)
    if not board or not ArcadiaNexus.LocalResults:CanBook(GAME_ID, board.runId) then
        S:SaveEndless(slot, nil)
        return false
    end
    return self:_Begin(slot, board, true)
end

--- Unterbrochenen Lauf beenden und buchen, ohne ihn noch einmal zu öffnen.
function E:_SettleEndless(slot)
    local S = ArcadiaNexus.KF_Settings
    local save = S:GetEndless(slot)
    local board = save and ArcadiaNexus.KF_Logic:RestoreEndless(save)
    if board and ArcadiaNexus.LocalResults:CanBook(GAME_ID, board.runId) then
        board.cause = "QUIT"
        self:_Book(self:_EndlessPayload(board), function() S:SaveEndless(slot, nil) end)
    end
    S:SaveEndless(slot, nil)
end

--- Level geschafft: Das nächste ist sofort gesichert, gezeigt wird es nach einem Augenblick.
function E:_NextEndless()
    local b, L = self.board, ArcadiaNexus.KF_Logic
    self.state = "CLEARED"
    loop:Stop(); self:_Neutralize()
    local nextBoard, gen = L:NextEndless(b), self._generation
    ArcadiaNexus.KF_Settings:SaveEndless(self.activeSlot, L:Snapshot(nextBoard))
    Call("OnEndlessCleared", b)
    guard:Cancel()
    AfterDialog(CLEARED_TIME, function()
        if E._generation ~= gen or E.state ~= "CLEARED" then return end
        E.board, E.state = nextBoard, "BRIEFING"
        Call("OnGameStarted", nextBoard)
        if E._generation == gen then E:_Brief(nextBoard) end
    end)
end

--- Einheitlicher Einstieg aller Spiele: { mode = "new" | "continue", slot, difficulty }. Das Fenster geht über die Karte.
function E:StartGame(opts)
    opts = opts or {}
    local S = ArcadiaNexus.KF_Settings
    local slot = opts.slot or S:GetActiveSlot()
    if opts.mode == "continue" then return self:Continue(slot) end
    return self:NewCampaign(slot, opts.difficulty or S:Get("difficulty")) and self:StartLevel(slot, 1)
end

function E:EndBriefing()
    if self.state ~= "BRIEFING" then return false end
    guard:Cancel()
    self.state = "PLAYING"
    -- Schon gehaltene Richtungen gelten sofort; die Leertaste springt nicht, sie hat gerade die Besprechung beendet.
    for token, what in pairs(self._held) do
        if not self._blocked[token] and what ~= "use" then ArcadiaNexus.KF_Logic:Press(self.board, what) end
    end
    local gen = self._generation
    Call("OnBriefingEnd", self.board)
    if self._generation == gen and self.state == "PLAYING" then self:_StartLoop(); sounds:Play("start") end
    return true
end

-- ============================================================
-- Takt und Ende
-- ============================================================
function E:_Tick(dt)
    local b = self.board
    if self.state ~= "PLAYING" or not b then return end
    if self:DialogOpen() then self:_Neutralize(); return end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then self:_Neutralize() end
    local events = ArcadiaNexus.KF_Logic:Update(b, dt)
    for _, event in ipairs(events) do
        if event.type == "hit" then self:_Neutralize() end
    end
    PlayEvents(b, events)
    Call("OnFrame", b, events, dt)
    if self.board == b and self.state == "PLAYING" and b.state ~= "RUNNING" then
        if b.run and b.state == "LEVEL_WON" then self:_NextEndless(); return end
        self:_Finish(b.state == "LEVEL_WON" and "WIN" or "LOSS")
    end
end

function E:_Payload(result)
    local b, S = self.board, ArcadiaNexus.KF_Settings
    local stars = ArcadiaNexus.KF_Logic:Stars(b)
    local totalStars, totalPoints = S:CampaignTotals(self.activeSlot, b.level, stars, result == "WIN" and b.score or 0)
    return { gameId = GAME_ID, mode = "campaign", difficulty = b.difficulty, ruleVersion = 1, runId = b.runId, score = b.score, result = result,
        closed = true, cause = result == "LOSS" and b.cause or nil,
        stats = { hall = b.def.hall, level = b.level, stars = stars, timeMs = math.floor(b.levelTime * 1000 + 0.5), hits = b.hits,
            valves = b.stats.valves, hops = b.stats.hops, loaded = b.stats.loaded, jumped = b.stats.jumped, smashed = b.stats.smashed, totalStars = totalStars, totalPoints = totalPoints } }
end

--- Ein Endlos-Lauf mit mindestens einem geschafften Level zählt als Sieg.
function E:_EndlessPayload(b)
    local t = ArcadiaNexus.KF_Logic:RunTotals(b)
    return { gameId = GAME_ID, mode = "endless", difficulty = b.difficulty, ruleVersion = 1, runId = b.runId, score = t.score,
        result = t.cleared > 0 and "WIN" or "LOSS", closed = true, cause = b.cause,
        stats = { cleared = t.cleared, timeMs = t.timeMs, hits = t.hits, valves = t.valves, hops = t.hops, loaded = t.loaded, jumped = t.jumped, smashed = t.smashed } }
end

--- Erst Ergebnis sichern, dann Fortschritt schreiben (write), dann buchen.
function E:_Book(data, write)
    local S = ArcadiaNexus.KF_Settings
    local saved = S:SavePending(data)
    write()
    if self._sessionId then ArcadiaNexus.Lifecycle:EndGame(GAME_ID, self._sessionId); self._sessionId = nil end
    ArcadiaNexus.Engine:Emit("GAME_RESULT", data)
    if data.processed then S:ClearPending(data.runId)
    elseif not saved then GH_LogError("Kegfall", "Ergebnis nicht gesichert") end
end

function E:_Finish(result)
    local b, S = self.board, ArcadiaNexus.KF_Settings
    if not b or b.runResult then return end
    b.runResult, self.state = result, "GAMEOVER"
    loop:Stop(); self:_Neutralize()
    local gen, slot = self._generation, self.activeSlot
    local data
    if b.run then
        data = self:_EndlessPayload(b)
        b.oldBest = ArcadiaNexus.ScoreManager:GetBestScore(GAME_ID, b.difficulty) or 0
        self:_Book(data, function() S:SaveEndless(slot, nil) end)
    else
        data = self:_Payload(result)
        self:_Book(data, function() b.record = S:FinishLevel(slot, b.level, result == "WIN" and data.stats or nil, data.score) end)
    end
    b.resultData = data
    if self._generation ~= gen then return end
    guard:Cancel()
    guard:After(RESULT_DELAY, function()
        if E._generation == gen and E.state == "GAMEOVER" then Call("ShowResult", b) end
    end)
end

function E:RetryLevel(board)
    if self.board ~= board or self.state ~= "GAMEOVER" then return false end
    if board.run then return self:StartEndless(self.activeSlot, board.difficulty) end
    return self:StartLevel(self.activeSlot, board.level)
end
function E:NextLevel(board)
    if self.board ~= board or self.state ~= "GAMEOVER" or board.run or board.runResult ~= "WIN" then return false end
    return self:StartLevel(self.activeSlot, board.level + 1)
end

-- ============================================================
-- Pause und Verlassen
-- ============================================================
function E:Pause()
    if self.state ~= "PLAYING" then return end
    self:_Neutralize(); self.state = "PAUSED"; loop:Stop()
    ArcadiaNexus.Lifecycle:PauseGame(GAME_ID, self._sessionId)
    Call("ShowPause")
end
function E:Resume()
    if self.state ~= "PAUSED" then return end
    local gen = self._generation
    self:_Neutralize(); self.state = "PLAYING"
    ArcadiaNexus.Lifecycle:ResumeGame(GAME_ID, self._sessionId)
    Call("HidePause")
    if self._generation == gen and self.state == "PLAYING" then self:_StartLoop() end
end
function E:TogglePause() if self.state == "PAUSED" then self:Resume() else self:Pause() end end

function E:SaveAndPause()
    guard:Cancel(); sounds:Cancel()
    self:_SaveProgress(); loop:Stop(); self:_Neutralize()
    if self._sessionId then
        ArcadiaNexus.Lifecycle:PauseGame(GAME_ID, self._sessionId)
        ArcadiaNexus.Lifecycle:EndGame(GAME_ID, self._sessionId)
        self._sessionId = nil
    end
    self.state, self.board = "IDLE", nil
    self._held, self._blocked = {}, {}      -- das Tastaturfenster verschwindet, Loslassen käme nicht mehr an
    self._generation = self._generation + 1
end

--- Zurück zur Karte, aus dem Endlos-Modus ins Speichermenü; was läuft, bleibt im Speicherplatz.
function E:StopGame()
    local slot, endless = self.state ~= "IDLE" and self.activeSlot, self.board and self.board.run
    self:SaveAndPause()
    if slot and endless then Call("EnterSlotMenu")
    elseif slot then Call("ShowMap", slot) else Call("EnterIdleState") end
end

-- ============================================================
-- Eingabe
-- ============================================================
local KEYS = { W = "up", UP = "up", S = "down", DOWN = "down", A = "left", LEFT = "left", D = "right", RIGHT = "right", E = "use" }

--- token trennt Tastatur und Gamepad: Zwei Quellen dürfen dieselbe Richtung halten.
function E:HandleKeyDown(key, token)
    token = token or key
    if self._held[token] then return end
    self._held[token] = KEYS[key] or key
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() or self:DialogOpen() then self:_Neutralize(); return end
    if self._blocked[token] then return end
    if key == "ESCAPE" then self:StopGame()
    elseif key == "P" then self:TogglePause()
    elseif self.state == "BRIEFING" then
        if key == "SPACE" then self:EndBriefing() end
    elseif self.state ~= "PLAYING" then self._blocked[token] = true
    elseif KEYS[key] then ArcadiaNexus.KF_Logic:Press(self.board, KEYS[key])
    elseif key == "SPACE" then ArcadiaNexus.KF_Logic:Jump(self.board) end
end

function E:HandleKeyUp(key, token)
    token = token or key
    local what = self._held[token]
    self._held[token], self._blocked[token] = nil, nil
    if not self.board or not KEYS[key] then return end
    for held, other in pairs(self._held) do if other == what and not self._blocked[held] then return end end
    ArcadiaNexus.KF_Logic:Release(self.board, KEYS[key])
end

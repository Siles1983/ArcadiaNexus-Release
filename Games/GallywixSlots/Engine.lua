local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Engine.lua
-- Ablauf von „Gallywix - Fistful of Fortune“ (docs/GDD/GallywixSlots/02_Umsetzungsvertrag.md §4–§6): ein offenes
-- Konto (Slot) je Sitzung, Befehle mit Zustandsprüfung, Spielstand nach jeder Änderung, Zwischenstand je Runde
-- (STATS) und Abschluss je Partie (V4). Kein UI: Der Renderer bekommt GWS_* und liest nur die Ansicht.
-- Zufall: nur der Seed beim Partiebeginn kommt aus math.random, alles Weitere zieht GWS_Logic mit GWS_Rng.

local A = _G.ArcadiaNexus
local GAME_ID = "GALLYWIXSLOTS"
local E = { state = "IDLE", activeSlot = nil }
A.GWS_Engine = E

local function Lg() return A.GWS_Logic end
local function S() return A.GWS_Settings end
local function LogError(msg) if GH_LogError then GH_LogError("GallywixSlots", msg) end end

-- Klänge des WoW-Clients, in Retail und WoW Forever bestätigt: Sie bleiben (Siles, 2026-12-30). Schlag und Ausfall spielt die
-- Engine beim Befehl, alles Übrige der Renderer zur Darstellung (Walzen, Münzen, Jackpot, Bonus).
local function Kit(name, fallback) return (SOUNDKIT and SOUNDKIT[name]) or fallback end
E.SOUNDS = {
    ReelLoop  = Kit("UI_BONUS_LOOT_ROLL_LOOP", 31580),
    ReelStop  = Kit("IG_BACKPACK_COIN_SELECT", 864),
    Strike    = Kit("IG_ABILITY_ICON_DROP", 838),
    Bust      = Kit("UI_GARRISON_MISSION_COMPLETE_MISSION_FAIL_STINGER", 43503),
    Win       = Kit("LOOT_WINDOW_COIN_SOUND", 120),
    BigWin    = Kit("UI_SCENARIO_STAGE_END", 31757),
    Jackpot   = Kit("UI_LEGENDARY_LOOT_TOAST", 63971),
    Bonus     = Kit("UI_BONUS_EVENT_SYSTEM_VIGNETTES", 45142),
    Explosion = Kit("UI_GARRISON_MISSION_COMPLETE_ENCOUNTER_FAIL", 43501),
    Vault     = Kit("IG_BACKPACK_COIN_SELECT", 864),
    Clock     = Kit("ALARM_CLOCK_WARNING_3", 12889),
    Bankrupt  = Kit("IG_QUEST_CANCEL", 879),
}
-- Einzelschalter je Tongruppe (GDD §14, Schritt 5); Hauptschalter soundEnabled gilt immer zusätzlich.
E.SOUND_GROUP = {
    ReelLoop = "soundReels", ReelStop = "soundReels",
    Strike = "soundStrike", Bust = "soundStrike", Explosion = "soundStrike",
    Win = "soundWin", BigWin = "soundWin", Jackpot = "soundWin",
    Bonus = "soundBonus", Vault = "soundBonus", Clock = "soundBonus", Bankrupt = "soundBonus",
}

-- Eigene Klänge für das, was bisher stumm war: Hebel, Einsatz, Ergebnis der Partie.
E.own = A.UI.Sounds.New({
    dir = "Games\\GallywixSlots\\assets\\sounds\\", settings = S,
    cues = {
        Lever = { file = "gws_lever", switch = "soundLever" },
        Bet   = { shared = "chip",    switch = "soundBet" },
        WIN   = { shared = "win",     switch = "soundResult" },
        LOSS  = { shared = "lose",    switch = "soundResult" },
        DRAW  = { shared = "draw",    switch = "soundResult" },
    },
})

--- Ton des Clients abspielen; Rückgabe: Handle (für StopCue) bzw. true, false wenn stumm.
function E:PlayCue(key)
    local id = E.SOUNDS[key]
    if not id or not S():Get("soundEnabled") then return false end
    local group = E.SOUND_GROUP[key]
    if group and not S():Get(group) then return false end
    local _, handle = PlaySound(id, "SFX")
    self.own:Touch()
    return handle or true
end

function E:StopCue(handle)
    if type(handle) == "number" and StopSound then StopSound(handle) end
end

-- ============================================================
-- Sitzung und Spielstand
-- ============================================================
function E:IsOpen() return self.state ~= "IDLE" and self.slot ~= nil end

function E:_EndSession(paused)
    if self._sessionId then
        if paused then A.Lifecycle:PauseGame(GAME_ID, self._sessionId) end
        A.Lifecycle:EndGame(GAME_ID, self._sessionId)
        self._sessionId = nil
    end
end

--- Spielstand des offenen Kontos schreiben. Rückgabe: true = gespeichert.
function E:_Snapshot()
    if not self.slot or not self.activeSlot then return true end
    local ok = S():SaveSlot(self.activeSlot, self.slot)
    if not ok then LogError("Spielstand nicht gespeichert (Slot " .. tostring(self.activeSlot) .. ")") end
    return ok
end

--- Darf die gespeicherte Partie weiterlaufen? Lauf vom Journal ausgegeben, nicht ausgesondert und höchstens
--- Zwischenstände gebucht (ein Abschlussbeleg heißt: Partie ist schon zu Ende gebucht).
function E:CanContinuePartie(p)
    if type(p) ~= "table" or type(p.runId) ~= "string" then return false end
    local LR = A.LocalResults
    local serial = LR:GetSerial(GAME_ID, p.runId)
    if not serial then return false end
    local j = LR:GetJournal()
    local receipt = j.receipts[p.runId]
    if receipt then return receipt.result == "STATS" and not receipt.closed end
    return serial > j.retiredThrough or j.issued[p.runId] ~= nil
end

--- Zustand eines Slots für das Slot-Menü: nil (frei) | "ok" | "corrupt".
function E:SlotState(n)
    local save = S():LoadSlot(n)
    if save == nil then return nil end
    return Lg().ValidateSave(save) == true and "ok" or "corrupt"
end

--- Offene Ergebnisse nachbuchen (V4). Startet nie ein Spiel.
function E:RetryPending()
    local St = S()
    for id, data in pairs(St.Copy(St:GetPending())) do
        A.Engine:Emit("GAME_RESULT", data)
        if data.processed then St:ClearPending(id) end
    end
end

--- Konto öffnen. config = { slot = 1..3, mode = "new" | "continue" }. "new" legt ein frisches Konto an (eine laufende
--- Partie des alten Kontos zählt wie ein Abbruch). Rückgabe: true | false, Grund ("running" | "slot" | "corrupt" |
--- "session" | "save").
function E:StartGame(config)
    if self:IsOpen() then return false, "running" end
    self.own:Cancel()
    if self._layoutEditing then return false, "layout" end    -- Layout-Editor des Dev-Addons ist offen (02 §10)
    config = type(config) == "table" and config or {}
    local n = config.slot or 1
    if type(n) ~= "number" or n < 1 or n > S().MAX_SLOTS then return false, "slot" end
    self:RetryPending()
    local L = Lg()
    local slot
    local save = S():LoadSlot(n)
    if config.mode == "new" or save == nil then
        slot = L.NewSlot()
    else
        if L.ValidateSave(save) ~= true then return false, "corrupt" end
        slot = S().Copy(save)
        slot.runId, slot.timestamp = nil, nil
        -- Eine Partie, deren Abschluss schon gebucht ist (Absturz zwischen Buchung und Speichern), wird geschlossen.
        if slot.partie and not self:CanContinuePartie(slot.partie) then
            slot.stats.partien = slot.stats.partien + 1
            slot.partie = nil
        end
    end
    local sid = A.Lifecycle:ClaimRestart(GAME_ID, self._sessionId)
    if not sid then return false, "session" end
    self.slot, self.activeSlot, self._sessionId = slot, n, sid
    self._busy, self._pendingData, self._lastResult = false, nil, nil
    self.state = "PLAYING"
    if not self:_Snapshot() then
        self:_EndSession(false)
        self.slot, self.activeSlot, self.state = nil, nil, "IDLE"
        return false, "save"
    end
    A.Engine:Emit("GWS_STARTED", self:GetView())
    A.LocalResults:Prune()
    return true
end

-- ============================================================
-- Ansicht
-- ============================================================
function E:GetView()
    if not self.slot then return nil end
    local v = Lg().View(self.slot)
    v.slotIndex, v.engineState = self.activeSlot, self.state
    v.stats = S().Copy(self.slot.stats)
    v.defaultBet = Lg().DefaultBet(self.slot)
    return v
end

function E:Phase()
    local p = self.slot and self.slot.partie
    return p and p.phase or (self.slot and Lg().Status(self.slot)) or "IDLE"
end

-- ============================================================
-- Befehle
-- ============================================================
--- Gemeinsamer Befehlsweg: Zustand prüfen, Logik, Buchungen, Speichern, Ereignis an den Renderer.
function E:_Cmd(event, fn, ...)
    if self.state ~= "PLAYING" or not self.slot or self._busy then return false end
    self._busy = true
    local ok = fn(self.slot, ...)
    if not ok then
        self._busy = false
        return false
    end
    -- Rundenende: Ansicht der abgeschlossenen Runde mitgeben (Raster, Auszahlung), weil die Partie danach schon in der
    -- nächsten Runde steht oder geschlossen ist. Der Renderer zeigt damit die Darstellung zum Befehl.
    local p = self.slot.partie
    local roundView = p and p.phase == "ROUND_DONE" and self:GetView() or nil
    local finished = self:_AfterCommand()
    self:_Snapshot()
    self._busy = false
    A.Engine:Emit("GWS_VIEW", self:GetView(), event, roundView)
    if finished then A.Engine:Emit("GWS_PARTIE_DONE", self:GetView(), self._lastResult) end
    return true
end

--- Nach jedem Befehl: Runde fertig → Zwischenstand buchen, weiter; Partie fertig → Abschluss (V4).
--- Rückgabe: true, wenn die Partie in diesem Schritt abgeschlossen wurde.
function E:_AfterCommand()
    local p = self.slot.partie
    if not p or p.phase ~= "ROUND_DONE" then return false end
    self:_BookStats()
    Lg().ContinueRound(self.slot)
    if p.phase == "PARTIE_DONE" then return self:_Finish() end
    return false
end

function E:_BookStats()
    local p = self.slot.partie
    if p.devTouched then return end
    local data = Lg().ResultData(self.slot, "STATS")
    if not data then return end
    A.Engine:Emit("GAME_RESULT", data)
    if data.processed then p.bookedRound = p.round end
end

--- Partieende (V4): Abschluss sichern, Partie aus dem Konto nehmen, buchen. Scheitert beides, bleibt die Partie
--- stehen und RetryResult bucht nach.
function E:_Finish()
    local St, L, slot = S(), Lg(), self.slot
    local p = slot.partie
    if p.devTouched then
        L.ClosePartie(slot)
        self._lastResult = { dev = true }
        return true
    end
    local data = L.ResultData(slot, "FINAL")
    local saved = St:SavePending(data)
    if saved then L.ClosePartie(slot); self:_Snapshot() end
    A.Engine:Emit("GAME_RESULT", data)
    if data.processed then
        St:ClearPending(data.runId)
        if not saved then L.ClosePartie(slot) end
    elseif not saved then
        LogError("Abschluss weder gebucht noch gesichert, Partie bleibt offen: " .. tostring(data.runId))
        self._pendingData = data
        self.state = "RESULT_PENDING"
        A.Engine:Emit("GWS_RESULT_FAILED", self:GetView())
        return false
    end
    self._lastResult = data
    return true
end

function E:RetryResult()
    if self.state ~= "RESULT_PENDING" or not self._pendingData then return false end
    local St, L, slot = S(), Lg(), self.slot
    local data = St.Copy(self._pendingData)
    local saved = St:SavePending(data)
    A.Engine:Emit("GAME_RESULT", data)
    if not data.processed and not saved then
        A.Engine:Emit("GWS_RESULT_FAILED", self:GetView())
        return false
    end
    if data.processed then St:ClearPending(data.runId) end
    if slot.partie and slot.partie.phase == "PARTIE_DONE" then L.ClosePartie(slot) end
    self:_Snapshot()
    self._pendingData, self._lastResult = nil, data
    self.state = "PLAYING"
    A.Engine:Emit("GWS_VIEW", self:GetView(), "retry")
    A.Engine:Emit("GWS_PARTIE_DONE", self:GetView(), data)
    return true
end

function E:GetLastResult() return self._lastResult end

local function NewSeed() return math.random(1, A.GWS_Rng.MOD - 1) end

--- Einsatz wählen (nur ohne laufende Partie).
function E:SetBet(bet)
    local ok = self:_Cmd("bet", function(slot) return Lg().SetBet(slot, bet) end)
    if ok then self.own:Play("Bet") end
    return ok
end

--- Hebel: erste Runde beginnt die Partie (E-GS18), sonst nächste bezahlte Runde. Bei einer Niete in der Vorschau
--- (keine Auszahlung, kein Bonus) beendet er die Runde und zieht neu. Schlägt nie und sichert nie einen Gewinn oder
--- Bonus (E-GS12, präzisiert 2026-12-12).
function E:Pull()
    if not self.slot then return false end
    local ok
    if self.slot.partie then
        if self.slot.partie.phase == "PREVIEW" then
            if not Lg().IsBlank(self.slot) or not self:Secure() then return false end
            if not (self.slot.partie and self.slot.partie.phase == "ROUND_READY") then return true end
        end
        ok = self:_Cmd("pull", function(slot)
            if not Lg().Pull(slot) then return nil end
            self:_DevApplyGrid(slot)
            return true
        end)
    else
        local bet = Lg().DefaultBet(self.slot)
        if not bet then return false end
        ok = self:_Cmd("pull", function(slot)
            if not Lg().Begin(slot, bet, NewSeed(), A.LocalResults:NewRun(GAME_ID)) then return nil end
            self:_DevApplyGrid(slot)
            return true
        end)
    end
    if ok then self.own:Play("Lever") end
    return ok
end

--- Sichern ohne Bonus und Ausfall schließen die Runde gleich ab (kein „Weiter“, Siles 2026-12-12).
local function CloseIfNoBonus(slot)
    local p = slot.partie
    if p.phase == "SECURED" and #p.queue == 0 then Lg().NextBonus(slot) end
    if p.phase == "BUST" then Lg().FinishRound(slot) end
end

--- Animation fertig oder übersprungen. token = view.seq der Ansicht, die die Animation gestartet hat.
function E:Reveal(token)
    local p = self.slot and self.slot.partie
    if not p or (token ~= nil and token ~= p.seq) then return false end
    return self:_Cmd("reveal", function(slot)
        if not Lg().Reveal(slot) then return nil end
        CloseIfNoBonus(slot)
        return true
    end)
end

function E:Strike()
    local p = self.slot and self.slot.partie
    if p and p.phase == "PREVIEW" and self._devStrike then
        -- Dev: Ausgang des nächsten Schlags (nur gesetzt über E:DevStrike, Partie ist dann [DEV])
        p.cur.L = self._devStrike == "ok" and 3 or p.cur.k
        self._devStrike = nil
    end
    local bust
    local ok = self:_Cmd("strike", function(slot)
        if not Lg().Strike(slot) then return nil end
        bust = slot.partie.phase == "BUST"
        if not bust then self:_DevApplyGrid(slot) end
        CloseIfNoBonus(slot)
        return true
    end)
    if ok then self:PlayCue(bust and "Bust" or "Strike") end
    return ok
end

function E:Secure()
    return self:_Cmd("secure", function(slot)
        if not Lg().Secure(slot) then return nil end
        CloseIfNoBonus(slot)
        return true
    end)
end

function E:NextBonus() return self:_Cmd("bonus", Lg().NextBonus) end
function E:PickVault(door) return self:_Cmd("vault", function(slot) return Lg().PickVault(slot, door) end) end
function E:StartFreeSpin() return self:_Cmd("free", Lg().StartFreeSpin) end
function E:FinishRound() return self:_Cmd("finish", Lg().FinishRound) end

--- Weiter nach der Darstellung: führt den nächsten logischen Schritt aus, der keine Entscheidung ist
--- (Ausfall abschließen, nächster Bonus, Freidrehung). Rückgabe: true, wenn etwas geschah.
function E:Advance()
    local p = self.slot and self.slot.partie
    if not p then return false end
    if p.phase == "BUST" then return self:FinishRound() end
    if p.phase == "SECURED" or p.phase == "BONUS_DYNAMITE" then return self:NextBonus() end
    if p.phase == "BONUS_FREE" then
        local e = p.queue[p.qi]
        if e.done then return self:NextBonus() end
        return self:StartFreeSpin()
    end
    if p.phase == "BONUS_VAULT" and p.queue[p.qi].done then return self:NextBonus() end
    return false
end

function E:CanAbort() return self.state == "PLAYING" and self.slot ~= nil and Lg().CanAbort(self.slot) end

--- Partie zwischen zwei Runden abbrechen (nach Rückfrage im Renderer). Fehlt der letzte Zwischenstand, wird er
--- vorher nachgebucht (T-1). Keine Abschlussbuchung, keine XP.
function E:Abort()
    if not self:CanAbort() then return false end
    local p = self.slot.partie
    if not p.devTouched and p.bookedRound < p.round then
        local data = Lg().ResultData(self.slot, "STATS")
        A.Engine:Emit("GAME_RESULT", data)
    end
    return self:_Cmd("abort", Lg().Abort)
end

--- Konto zurücksetzen (Kapital 1 000, Slotstatistik leer); nur ohne laufende Partie.
function E:ResetSlot()
    return self:_Cmd("reset", Lg().ResetSlot)
end

-- ============================================================
-- Entwickler (nur DevMode; Bedienung im Dev-Addon, Dev/GallywixSlotsDebug.lua). Jeder Eingriff macht die Partie zur
-- Dev-Partie (devTouched): keine Zwischenstände, kein Abschluss, Marke „[DEV]“ (E-GS15).
-- ============================================================
function E:_DevReady()
    return A.IsDevMode and A.IsDevMode() and self.state == "PLAYING" and self.slot ~= nil
end

--- Raster für den nächsten Zug (Hebel oder erfolgreicher Schlag) festlegen. grid = 9 Symbole 1…11.
function E:DevNextGrid(grid)
    if not self:_DevReady() or type(grid) ~= "table" then return false end
    for i = 1, 9 do
        local s = grid[i]
        if type(s) ~= "number" or s < 1 or s > #A.GWS_Data.SYMBOLS or s % 1 ~= 0 then return false end
    end
    local copy = {}
    for i = 1, 9 do copy[i] = grid[i] end
    self._devGrid = copy
    return true
end

--- Ausgang des nächsten Schlags: "ok" oder "bust". Ein Ausfall geht nach den Regeln erst ab Stufe 1 (Limit ≥ 1).
function E:DevStrike(outcome)
    if not self:_DevReady() or (outcome ~= "ok" and outcome ~= "bust") then return false end
    local p = self.slot.partie
    if not p or p.phase ~= "PREVIEW" then return false end
    if outcome == "bust" and p.cur.k < 1 then return false end
    if outcome == "ok" and p.cur.k >= A.GWS_Data.MAX_STRIKES then return false end
    p.devTouched = true
    self._devStrike = outcome
    return true
end

function E:_DevApplyGrid(slot)
    local g = self._devGrid
    if not g then return end
    self._devGrid = nil
    slot.partie.cur.grid = g
    slot.partie.devTouched = true
end

-- ============================================================
-- Verlassen
-- ============================================================
--- Speichern, Sitzung pausieren und beenden. Die Partie bleibt im Slot und läuft beim nächsten Öffnen exakt weiter.
function E:SaveAndPause()
    if not self.slot then
        self:_EndSession(false)
        self.state, self.activeSlot = "IDLE", nil
        return true
    end
    local ok = self:_Snapshot()
    if not ok then return false end
    self:_EndSession(self.slot.partie ~= nil)
    self.own:Cancel()
    self.slot, self.activeSlot, self._pendingData, self._lastResult, self._busy = nil, nil, nil, nil, false
    self._devGrid, self._devStrike = nil, nil
    self.state = "IDLE"
    A.Engine:Emit("GWS_STOPPED")
    return true
end
function E:StopGame() return self:SaveAndPause() end

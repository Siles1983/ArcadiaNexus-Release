-- ArcadiaNexus – Games/Starweaver/Engine.lua
-- Zustandsmaschine von Starweaver (PLAN_STARWEAVER Schritt 3: Brett, Ziehen, Ablegen; Schritt 4: Karte, Sterne).
--   IDLE → OpenMap(slot) → MAP (ohne Sitzung) → SelectLevel → PLAYING → (gelöst) SOLVED → Next/Replay/BackToMap
--   IDLE → StartGame{slot, mode = "new"|"continue"} → PLAYING (Chaos, oder Kampagne direkt)
--   Verlassen jederzeit über SaveAndPause: der Stand liegt im Slot (lifecycle.leave = SaveAndPause).
-- Regeln in Logic.lua; die Engine hält Slot (_save: Fortschritt, Bestwerte) und laufendes Rätsel (_run) und
-- speichert nach jedem Zug. Noch keine Buchung (Schritt 5).

local ArcadiaNexus = _G.ArcadiaNexus
local A = ArcadiaNexus
local GAME_ID = "STARWEAVER"

local E = { state = "IDLE", _sessionId = nil, _run = nil, activeSlot = nil, _drag = nil }
A.SW_Engine = E

local _timerGuard = A.TimerGuard.New()
E._timerGuard = _timerGuard

local function S() return A.SW_Settings end
-- Eigener Klang aus _tools/gen_sw_sounds.py, der Rest aus dem gemeinsamen Satz. Der lösende Zug bleibt still, zu hören
-- ist nur „gelöst“.
local sounds = A.UI.Sounds.New({
    dir      = "Games\\Starweaver\\assets\\sounds\\",
    settings = S,
    cues = {
        drop    = { file = { "sw_drop1", "sw_drop2", "sw_drop3" }, switch = "soundOnDrop" },
        blocked = { shared = "invalid", switch = "soundOnBlocked" },
        solved  = { shared = "win",     switch = "soundOnSolved" },
    },
})
local function R() return A.SW_Renderer end
local function Logic() return A.SW_Logic end
local function CFG() return A.SW_Config end

-- ============================================================
-- Brett aufbauen
-- ============================================================
local function NewSeed()
    local t = math.floor((GetTime and GetTime() or 0) * 1000)
    return (GetServerTime() * 1009 + t) % 2147483646 + 1
end

--- Brett für Kampagnenlevel oder Chaos-Seed: { n, edges, pos, target, par, lb, constellation, seed }.
local function BuildBoard(mode, difficulty, level, seed)
    if mode == "CAMPAIGN" then
        local lv = A.SW_Levels.Get(level)
        if not lv then return nil end
        return { n = lv.n, edges = lv.edges, pos = lv.start, target = lv.target, par = lv.par, lb = lv.lb,
            constellation = lv.constellation }
    end
    -- Chaos: in seltenen Fällen findet der Generator zu einem Seed nichts; dann der nächste Seed.
    for k = 0, 4 do
        local lv = Logic().ChaosLevel(seed + k, difficulty)
        if lv then
            return { n = lv.n, edges = lv.edges, pos = lv.start, target = lv.target, lb = lv.lb, seed = seed + k }
        end
    end
    return nil
end

local function Flat(pos)
    local out = {}
    for i = 1, #pos do out[2 * i - 1], out[2 * i] = pos[i][1], pos[i][2] end
    return out
end

local function Points(flat)
    local out = {}
    for i = 1, #flat, 2 do out[#out + 1] = { flat[i], flat[i + 1] } end
    return out
end

local function CPOpts() return { levelCount = A.SW_Levels.COUNT, maxStars = 3 } end
E.CPOpts = CPOpts

--- Neuer Slot-Datensatz: Kampagne bei Level 1, keine Sterne, kein laufendes Rätsel. saveId unterscheidet ihn von
--- einem früheren Slot an derselben Stelle (offene Ergebnisse schreiben nur in „ihren“ Slot).
local function NewSave()
    return { saveVersion = CFG().SAVE_VERSION,
        saveId = tostring(GetServerTime()) .. ":" .. tostring(math.random(1, 2147483646)),
        campaign = A.CampaignProgress.Normalize({}, CPOpts()), best = {} }
end
E.NewSave = NewSave

--- Slot-Datensatz: Fortschritt aus save, laufendes Rätsel nur, solange es nicht gelöst ist.
local function Record(save, run)
    local record = { saveVersion = CFG().SAVE_VERSION, saveId = save.saveId, campaign = save.campaign,
        best = save.best, timestamp = GetServerTime() }
    if run and not run.solved then
        record.run = { mode = run.mode, n = run.n, moves = run.moves, pos = Flat(run.pos), runId = run.runId,
            levelsVersion = A.SW_Levels.VERSION, devTouched = run.devTouched or nil }
        record.runId = run.runId
        if run.mode == "CAMPAIGN" then record.run.level = run.level
        else record.run.seed, record.run.difficulty = run.seed, run.difficulty end
    end
    return record
end

function E:_SaveRecord() return Record(self._save, self._run) end

function E:_Persist()
    return S():SaveSlot(self.activeSlot, self:_SaveRecord())
end

function E:GetRun() return self._run end
function E:GetSave() return self._save end

function E:CanContinueSave(save)
    return S():ValidateSave(save)
end

--- Neues Rätsel: Kampagne → Level `level`, Chaos → neuer Seed in Stufe `difficulty`.
local function NewRun(mode, difficulty, level, seed)
    local board = BuildBoard(mode, difficulty, level, seed)
    if not board then return nil end
    board.mode, board.difficulty, board.level, board.moves, board.solved = mode, difficulty, level, 0, false
    board.runId = A.LocalResults:NewRun(GAME_ID)   -- jeder Versuch ist ein eigener Lauf (E-SW3)
    return board
end

--- Gespeichertes Rätsel fortsetzen; nil, wenn es nicht mehr zum Level passt (dann wird nur das Rätsel verworfen).
local function ResumeRun(r)
    if r.levelsVersion ~= A.SW_Levels.VERSION and r.mode == "CAMPAIGN" then return nil end
    local board = BuildBoard(r.mode, r.difficulty, r.level, r.seed)
    if not board or board.n ~= r.n or (r.mode == "CHAOS" and board.seed ~= r.seed) then return nil end
    board.pos = Points(r.pos)
    board.mode, board.difficulty, board.level, board.moves, board.solved = r.mode, r.difficulty, r.level, r.moves, false
    board.runId, board.devTouched = r.runId, r.devTouched == true or nil
    return board
end

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end

-- ============================================================
-- Start, Karte, Weiter, Verlassen
-- ============================================================
--- Übernimmt run: Sitzung (neu oder ersetzt), Slot schreiben, Renderer melden. false ohne Nebenwirkung.
function E:_Begin(run, slot, save)
    local sid = A.Lifecycle:ClaimRestart(GAME_ID, self._sessionId)
    if not sid then return false end
    self._sessionId, self._run, self.activeSlot, self._save = sid, run, slot, save
    -- Erst die Sitzung, dann der Slot: scheitert das Speichern, bleibt keine Sitzung zurück. Bei „Weiter“ ist das
    -- gelöste Rätsel davor schon gespeichert, es geht also nichts verloren.
    if not self:_Persist() then
        A.Lifecycle:EndGame(GAME_ID, sid)
        self._sessionId, self._run, self.activeSlot, self._save, self._drag = nil, nil, nil, nil, nil
        self.state = "IDLE"
        local r = R()
        if r and r.EnterIdleState then r:EnterIdleState() end
        return false
    end
    _timerGuard:Cancel()
    self._drag = nil
    self.state = "PLAYING"
    local r = R()
    if r and r.OnGameStarted then r:OnGameStarted(run) end
    return true
end

--- Slot laden (Kopie) oder neu anlegen. Rückgabe save oder nil.
local function LoadOrNew(slot, action, overwrite)
    local stored = S():LoadSlot(slot)
    if action == "new" then
        if stored and not overwrite then return nil end
        return NewSave()
    end
    if not S():ValidateSave(stored) then return nil end
    local save = Copy(stored)
    A.CampaignProgress.Normalize(save.campaign, CPOpts())
    return save
end

local function ValidSlot(slot)
    return type(slot) == "number" and slot >= 1 and slot <= S().MAX_SLOTS and slot == math.floor(slot)
end

--- Spiel starten (Rätsel sofort, mit Sitzung).
--- config: { slot = 1..3, mode = "new"|"continue", overwrite, gameMode?, difficulty?, level?, discard? }
---   Kampagne: laufendes Kampagnenrätsel desselben Levels fortsetzen, sonst Level `level` (Standard: aktuelles
---   Level des Slots, muss freigeschaltet sein). Chaos: laufendes Chaos-Rätsel fortsetzen, sonst neues Rätsel.
---   Liegt ein anderes laufendes Rätsel im Slot, braucht es discard = true (Rückfrage im Renderer, E-SW1);
---   sonst Rückgabe false, "confirm".
function E:StartGame(config)
    config = type(config) == "table" and config or {}
    if self._run or self._layoutEditing then return false end   -- Layout-Editor des Dev-Addons ist offen
    local slot, action = config.slot or 1, config.mode or "new"
    if not ValidSlot(slot) or (action ~= "new" and action ~= "continue") then return false end
    if self.state ~= "MAP" then self:FlushPending() end
    local save = (self.state == "MAP" and self.activeSlot == slot and self._save and Copy(self._save))
        or LoadOrNew(slot, action, config.overwrite)
    if not save then return false end
    local mode = S():NormalizeMode(config.gameMode or S():Get("mode"))
    local paused, run = save.run, nil
    if mode == "CAMPAIGN" then
        local level = config.level or (paused and paused.mode == "CAMPAIGN" and paused.level)
            or save.campaign.currentLevel
        if type(level) ~= "number" or level ~= math.floor(level) or level < 1 or level > A.SW_Levels.COUNT
            or not A.CampaignProgress.IsLevelUnlocked(save.campaign, level, CPOpts()) then
            return false
        end
        if paused and paused.mode == "CAMPAIGN" and paused.level == level then
            run = ResumeRun(paused)
        elseif paused and not config.discard then
            return false, "confirm"
        end
        run = run or NewRun("CAMPAIGN", nil, level)
    else
        if paused and paused.mode == "CHAOS" then
            run = ResumeRun(paused)
        elseif paused and not config.discard then
            return false, "confirm"
        end
        run = run or NewRun("CHAOS", S():NormalizeDifficulty(config.difficulty or S():Get("difficulty")), nil, NewSeed())
    end
    if not run then return false end
    save.run = nil
    return self:_Begin(run, slot, save)
end

--- Kampagnenkarte des Slots öffnen (ohne Sitzung). action "new" legt den Slot neu an (überschreibt).
function E:OpenMap(slot, action, focus)
    if self._run or self._layoutEditing or not ValidSlot(slot) then return false end
    self:FlushPending()
    local save = LoadOrNew(slot, action or "continue", true)
    if not save then return false end
    if action == "new" and not S():SaveSlot(slot, Record(save, nil)) then return false end
    self.state, self.activeSlot, self._save = "MAP", slot, save
    local r = R()
    if r and r.ShowMap then r:ShowMap(save, focus or save.campaign.currentLevel) end
    return true
end

--- Level auf der Karte gewählt. discard = true verwirft ein anderes laufendes Rätsel (nach Rückfrage).
function E:SelectLevel(level, discard)
    if self.state ~= "MAP" then return false end
    return self:StartGame({ slot = self.activeSlot, mode = "continue", gameMode = "CAMPAIGN", level = level,
        discard = discard })
end

--- Karte schließen (zurück ins Idle bzw. zum Slot-Menü).
function E:CloseMap()
    if self.state ~= "MAP" then return false end
    self.state, self.activeSlot, self._save = "IDLE", nil, nil
    return true
end

--- Nach einem Dev-Sprung bleibt ein noch gesperrtes Level ein Dev-Rätsel (bucht nicht, schreibt keinen Fortschritt).
local function DevCarry(save, run, level)
    if not run.devTouched then return nil end
    return not A.CampaignProgress.IsLevelUnlocked(save.campaign, level, CPOpts()) or nil
end

--- Nach dem Lösen: Kampagne → nächstes Level (nach Level 100: Karte), Chaos → neues Rätsel derselben Stufe.
function E:Next()
    local run = self._run
    if self.state ~= "SOLVED" or not run then return false end
    if run.mode == "CAMPAIGN" then
        if run.level >= A.SW_Levels.COUNT then return self:BackToMap() end
        local nextRun = NewRun("CAMPAIGN", nil, run.level + 1)
        if not nextRun then return false end
        nextRun.devTouched = DevCarry(self._save, run, nextRun.level)
        return self:_Begin(nextRun, self.activeSlot, self._save)
    end
    local nextRun = NewRun("CHAOS", run.difficulty, nil, NewSeed())
    if not nextRun then return false end
    return self:_Begin(nextRun, self.activeSlot, self._save)
end

--- Gelöstes Kampagnenlevel nochmal spielen (S-9: bester Wert zählt).
function E:Replay()
    local run = self._run
    if self.state ~= "SOLVED" or not run or run.mode ~= "CAMPAIGN" then return false end
    local again = NewRun("CAMPAIGN", nil, run.level)
    if not again then return false end
    again.devTouched = DevCarry(self._save, run, again.level)
    return self:_Begin(again, self.activeSlot, self._save)
end

--- Zur Karte: laufendes Rätsel speichern, Sitzung beenden, Karte des Slots zeigen.
function E:BackToMap()
    local slot, run = self.activeSlot, self._run
    if not slot then return false end
    local focus = run and run.level
    if not self:SaveAndPause() then return false end
    return self:OpenMap(slot, "continue", focus)
end

--- Speichert den Stand im Slot und beendet die Sitzung. false, wenn das Speichern scheitert (Tab bleibt stehen).
function E:SaveAndPause()
    if self.state == "MAP" then
        self:CloseMap()
        local r = R()
        if r and r.EnterIdleState then r:EnterIdleState() end
        return true
    end
    local run = self._run
    if not run then return true end
    self:CancelDrag()
    if self._sessionId then A.Lifecycle:PauseGame(GAME_ID, self._sessionId) end
    if not self:_Persist() then return false end
    _timerGuard:Cancel()
    if self._sessionId then
        A.Lifecycle:EndGame(GAME_ID, self._sessionId)
        self._sessionId = nil
    end
    self._run, self.activeSlot, self._save, self._drag = nil, nil, nil, nil
    self.state = "IDLE"
    local r = R()
    if r and r.EnterIdleState then r:EnterIdleState() end
    return true
end

--- Abbruch und Verlassen speichern ebenfalls: bei Starweaver geht beim Beenden nichts verloren.
function E:StopGame() return self:SaveAndPause() end

-- ============================================================
-- Ziehen und Ablegen (GDD 4/6)
-- ============================================================
function E:BeginDrag(v)
    local run = self._run
    if self.state ~= "PLAYING" or not run or self._drag or not run.pos[v] then return false end
    self._drag = { v = v, from = { run.pos[v][1], run.pos[v][2] } }
    return true
end

--- Knoten folgt der Maus (Feldeinheiten, auf das Feld begrenzt). Gibt die neue Lage zurück.
function E:DragTo(x, y)
    local d, run = self._drag, self._run
    if not d or not run then return nil end
    local cx, cy = Logic().Clamp(x, y)
    run.pos[d.v] = { cx, cy }
    return cx, cy
end

--- Abbruch ohne Zug: Knoten zurück an die Ausgangsstelle.
function E:CancelDrag()
    local d, run = self._drag, self._run
    if not d then return end
    if run then run.pos[d.v] = { d.from[1], d.from[2] } end
    self._drag = nil
end

--- Ablegen an (x, y). Rückgabe "moved" | "same" | "blocked" (Logic.Drop) und true, wenn das Rätsel jetzt gelöst ist.
function E:EndDrag(x, y)
    local d, run = self._drag, self._run
    if not d or not run then return nil end
    self._drag = nil
    local cx, cy = Logic().Clamp(x, y)
    local result = Logic().Drop(run.pos, d.v, cx, cy, d.from)
    local solved = false
    if result == "moved" then
        run.moves = run.moves + 1
        if Logic().IsSolved(run.pos, run.edges) then
            solved = true
            run.solved = true
            self.state = "SOLVED"
        end
        if solved then self:_Solve(run) else self:_Persist() end
    end
    if solved then sounds:Play("solved")
    elseif result == "blocked" then sounds:Play("blocked")
    elseif result == "moved" then sounds:Play("drop") end
    local r = R()
    if r and r.OnDropped then r:OnDropped(d.v, result, solved) end
    return result, solved
end

function E:IsDragging() return self._drag ~= nil end

-- ============================================================
-- Dev-Einstiege (Schritt 8): Bedienung im Dev-Addon (Dev/StarweaverDebug.lua), Schranke und Buchungsschutz hier.
-- Ein so gestartetes oder gelöstes Rätsel ist devTouched: keine Buchung, kein Fortschritt (auch nach dem Fortsetzen).
-- ============================================================
--- Kampagnenlevel `level` sofort starten, auch gesperrt (aus der Karte oder einem laufenden Rätsel desselben Slots).
function E:DevJump(level)
    if not (A.IsDevMode and A.IsDevMode()) then return false end
    if type(level) ~= "number" or level ~= math.floor(level) or level < 1 or level > A.SW_Levels.COUNT then return false end
    local slot = self.activeSlot
    if not slot or not self._save or (self.state ~= "MAP" and self.state ~= "PLAYING" and self.state ~= "SOLVED") then
        return false
    end
    self:CancelDrag()
    local run = NewRun("CAMPAIGN", nil, level)
    if not run then return false end
    run.devTouched = true
    local save = Copy(self._save)
    save.run = nil
    return self:_Begin(run, slot, save)
end

--- Laufendes Rätsel sofort lösen (Sterne auf die Ziellage); Sternbild-Level zeigen danach den Reveal.
function E:DevSolve()
    if not (A.IsDevMode and A.IsDevMode()) then return false end
    local run = self._run
    if self.state ~= "PLAYING" or not run or not run.target then return false end
    self:CancelDrag()
    run.pos = Logic().CopyPositions(run.target)
    run.devTouched, run.solved, self.state = true, true, "SOLVED"
    self:_Solve(run)
    sounds:Play("solved")
    local r = R()
    if r and r.OnDevSolved then r:OnDevSolved(run) end
    return true
end

-- ============================================================
-- Buchung (Schritt 5, Results.lua): erst Ergebnis sichern (offenes Ergebnis), dann das gelöste Rätsel aus dem Slot
-- nehmen, dann buchen. Kampagnenfortschritt schreibt E.ApplyBooking innerhalb der Buchung.
-- ============================================================
local function CountStars(campaign, pred)
    local n = 0
    for level, stars in pairs(campaign.stars) do if pred(level, stars) then n = n + 1 end end
    return n
end

--- Ergebnisdaten für GAME_RESULT und die Anzeige. Kampagne: Fortschritt auf einer Kopie vorausberechnet.
function E:_BuildResult(run)
    local save = self._save
    local data = { gameId = GAME_ID, runId = run.runId, ruleVersion = 1, result = "WIN", score = 0, moves = run.moves }
    local stats = { solved = 1, totalStars = 0, clearedLevel = 0, perfectLevels = 0, constellations = 0,
        threeStars = 0, threeStarSolves = 0, chaosMedium = 0, chaosHard = 0 }
    local shown
    if run.mode == "CAMPAIGN" then
        local CP = A.CampaignProgress
        local after = Copy(save.campaign)
        local stars = Logic().Stars(run.moves, run.par)
        local wasCleared = CP.GetStars(after, run.level) > 0
        local best, improved = CP.RecordLevel(after, run.level, stars, CPOpts())
        local prevMoves = save.best[run.level]
        stats.totalStars, stats.clearedLevel = CP.TotalStars(after), after.clearedLevel
        stats.perfectLevels = CountStars(after, function(_, n) return n >= 3 end)
        stats.constellations = CountStars(after, function(level, n) return level % 10 == 0 and n > 0 end)
        stats.threeStars = (stars == 3 and improved) and 1 or 0
        stats.threeStarSolves = stars == 3 and 1 or 0        -- auch Wiederholungen, für die Tages-Challenge
        data.difficulty = "campaign"
        data.sw = { mode = "CAMPAIGN", slot = self.activeSlot, saveId = save.saveId, level = run.level, par = run.par,
            stars = stars, rewarded = improved }
        shown = { stars = stars, bestStars = best, improved = improved, firstClear = not wasCleared,
            newBestMoves = prevMoves ~= nil and run.moves < prevMoves, after = after }
    else
        data.difficulty = run.difficulty:lower()
        stats.chaosMedium = run.difficulty ~= "EASY" and 1 or 0
        stats.chaosHard = run.difficulty == "HARD" and 1 or 0
        data.sw = { mode = "CHAOS", tier = run.difficulty, seed = run.seed, n = run.n, rewarded = true }
        shown = {}
    end
    data.stats = stats
    return data, shown
end

--- Gelöst: Ergebnis sichern, Slot ohne Rätsel schreiben, buchen. Ergebnis für die Anzeige in run.result.
function E:_Solve(run)
    if run.devTouched then
        -- Dev-Eingriff (Schritt 8): keine Buchung, kein Fortschritt, keine Bestwerte; Slot ohne das Rätsel.
        self:_Persist()
        run.result = { dev = true, processed = true }
        return
    end
    local data, shown = self:_BuildResult(run)
    if not S():SavePending(data) then GH_LogError("Starweaver", "Ergebnis konnte nicht gesichert werden") end
    self:_Persist()
    A.Engine:Emit("GAME_RESULT", data)
    shown.processed = data.processed == true
    shown.xp, shown.gold = data.awardedXP, data.awardedGold
    if data.processed then
        S():ClearPending(data.runId)
        local stored = S():LoadSlot(self.activeSlot)
        if S():ValidateSave(stored) then self._save = Copy(stored) end
    elseif run.mode == "CAMPAIGN" then
        -- Buchung steht aus: Anzeige und laufender Slot zeigen den Fortschritt schon; die Nachbuchung schreibt ihn
        -- (RecordLevel nimmt nur Verbesserungen, Bestwert nur kleiner) und bucht Belohnungen.
        self._save.campaign = shown.after
        local best = self._save.best[run.level]
        if not best or run.moves < best then self._save.best[run.level] = run.moves end
        self:_Persist()
    end
    shown.after = nil
    run.result = shown
    run.resultData = data
end

--- Offene Ergebnisse nachbuchen (beim Öffnen eines Slots oder Start). Gebuchte verschwinden aus der Liste.
function E:FlushPending()
    local list = S():GetPending()
    for id, data in pairs(list) do
        if type(data) == "table" then
            data.processed = nil
            A.Engine:Emit("GAME_RESULT", data)
            if data.processed then list[id] = nil end
        end
    end
end

--- Schreibschritte einer Buchung (Results.lua apply, nur bei der ersten Buchung eines Laufs). Kampagne: Sterne
--- (nur Verbesserung), Freischaltung und Bestwert in den Slot des Ergebnisses – nur, wenn es noch derselbe Slot ist.
function E.ApplyBooking(work)
    local sw = work.sw
    if sw.mode ~= "CAMPAIGN" then return end
    local Settings = A.SW_Settings
    local stored = Settings:LoadSlot(sw.slot)
    if not Settings:ValidateSave(stored) or stored.saveId ~= sw.saveId then return end
    A.CampaignProgress.RecordLevel(stored.campaign, sw.level, sw.stars, CPOpts())
    local best = stored.best[sw.level]
    if not best or work.moves < best then stored.best[sw.level] = work.moves end
    if stored.run and stored.run.runId == work.runId then stored.run, stored.runId = nil, nil end
    Settings:SaveSlot(sw.slot, stored)
end

function E:GetStars()
    local run = self._run
    if not run or not run.par then return nil end
    return Logic().Stars(run.moves, run.par)
end

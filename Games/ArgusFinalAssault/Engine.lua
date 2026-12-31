local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Engine (Phase 1b, technischer Prototyp)
    Games/ArgusFinalAssault/Engine.lua

    Umsetzungsvertrag §5, §6, §9. Ein GameLoop treibt Simulation und Darstellung:
        Frame-dt (ungeklemmt, maxDt = 2) → AFA_Stepper → n feste Schritte AFA_Sim.Step(eingabewort) → Ereignisse →
        Klang (AFA_Sound) und Renderer:Draw(sim, alpha).

    Zustände: IDLE → PLAYING ⇄ PAUSED (→ COUNTDOWN → PLAYING) → RESULT → IDLE (StopGame).
    Pausegründe: "user" (Esc/Start/Knopf), "combat" (UnitAffectingCombat im Takt, O-15), "focus" (Texteingabe),
    "overlay" (Dialog offen), "gap" (Frame > 1 s). Fortsetzen nur durch den Spieler, danach 0,5 s Countdown ohne
    Simulation; gehaltene Eingaben aus der Pause gelten erst nach erneutem Drücken. Geht das Fortsetzen gerade nicht,
    gilt der aktuelle Grund, gemeldet mit AFA_RESUME_BLOCKED(grund) (Audit 1.3.0, N-031).

    Eingabe: Tastatur/Gamepad über E:KeyDown/KeyUp(aktion), Maus über E:MouseMove/MouseButton (WE). Ein Eingabewort
    je Schritt; die Lichtwelle ist eine Flanke, die bis zum nächsten Schritt erhalten bleibt (geht nie verloren).
    Zuletzt aktive Bewegungsquelle gewinnt (Maus folgt dem Zeiger, Tasten/Steuerkreuz übernehmen bei Druck).

    Buchung (Phase 4.3, Umsetzungsvertrag §10.3–§10.5): Nur ein Levelstart aus einem Slot bekommt einen runId
    (LocalResults:NewRun). Am Levelende: Ergebnis bauen → SavePending → GAME_RESULT (Results.lua) → bei Erfolg
    ClearPending. Scheitert die Buchung, bleibt das Ergebnis offen und wird mit E:RetryPending nachgebucht (Slot-Menü,
    Levelstart). Abbruch, Neustart, Reload im Level: kein Ergebnis. Testlevel ohne Slot und Dev-Szenen (devTouched)
    buchen nie.
    Dev-Einstieg E:DevStartScenario (Benchmark-Szenen, Musterbetrachter) nur im DevMode, immer devTouched.
    Phase 4.4: Ein Slot startet ein Level der Kapitelkarte (config.level, Index oder ID; Standard currentLevel).
    Nicht gebaute Level (kein Data.Levels-Eintrag) starten nicht ("unbuilt"). Das Testlevel T01 startet im Spiel nur
    noch über E:DevStartTest (/anafa test im Dev-Addon, E-P4-5); seit Phase 6.0 jedes gebaute Level ab Sekunde t.
]]

local A = _G.ArcadiaNexus
local GAME_ID = "ARGUSASSAULT"
local E = { state = "IDLE" }
A.AFA_Engine = E

E.TEST_LEVEL = "T01"
E.COUNTDOWN = 0.5
E.CURSOR_OFFSET = 24
E.PERF_FRAMES = 600            -- Ringpuffer der Messwerte (10 s bei 60 fps)

local loop = A.GameLoop.Create("ArcadiaNexus_AFA_LoopFrame")

local MOVE = { UP = true, DOWN = true, LEFT = true, RIGHT = true }

E.held = { UP = false, DOWN = false, LEFT = false, RIGHT = false, FIRE = false, FOCUS = false }
E.mouse = { x = 0, y = 0, inField = false, left = false, right = false }
E.source = "key"               -- "key" | "mouse" | "stick"
E.stick = { x = 0, y = 0 }     -- Vektor des Analogsticks nach der Totzone (K-1, GamepadInput), Betrag ≤ 1
E.input = { mx = 0, my = 0, followX = nil, followY = nil, fire = false, focus = false, matrix = false }
E._comp = {}

local function Settings() return A.AFA_Settings end
local function Renderer() return A.AFA_Renderer end
local function Bus() return A.Engine end
local function Clock() return debugprofilestop and debugprofilestop() or 0 end

-- ── Messwerte (Performancekonzept §5) ───────────────────────────
function E:_ResetPerf()
    local p = self.perf or {}
    p.n, p.head = 0, 0
    p.sim, p.draw, p.steps, p.bullets = p.sim or {}, p.draw or {}, p.steps or {}, p.bullets or {}
    self.perf = p
end

local function Record(p, simMs, drawMs, steps, bullets)
    local h = p.head % E.PERF_FRAMES + 1
    p.head = h
    if p.n < E.PERF_FRAMES then p.n = p.n + 1 end
    p.sim[h], p.draw[h], p.steps[h], p.bullets[h] = simMs, drawMs, steps, bullets
end

-- ── Eingabe ─────────────────────────────────────────────────────
function E:NeutralizeInput()
    for k in pairs(self.held) do self.held[k] = false end
    self.mouse.left, self.mouse.right = false, false
    self._matrixQueued = false
    self._fireToggle = false
    self.stick.x, self.stick.y = 0, 0
    local i = self.input
    i.mx, i.my, i.followX, i.followY, i.fire, i.focus, i.matrix = 0, 0, nil, nil, false, false, false
end

local function Active(self) return self.state == "PLAYING" or self.state == "COUNTDOWN" end

--- Aktion gedrückt. Rückgabe: true = vom Spiel verwendet (nicht weiterreichen).
function E:KeyDown(action)
    if not self.sim then return false end
    if action == "PAUSE" then
        if self.state == "PAUSED" then self:Resume(); return true end
        if Active(self) then self:Pause("user"); return true end
        return false                                -- Ergebnis: Esc geht an WoW
    end
    if not Active(self) then return self.state == "PAUSED" or self.state == "RESULT" end
    if MOVE[action] then
        self.held[action] = true
        self.source = "key"
    elseif action == "FIRE" then
        if not self.held.FIRE and Settings():Get("fireMode") == "toggle" then self._fireToggle = not self._fireToggle end
        self.held.FIRE = true
    elseif action == "FOCUS" then
        self.held.FOCUS = true
    elseif action == "ABILITY" then
        self._matrixQueued = true
    else
        return false
    end
    return true
end

function E:KeyUp(action)
    if self.held[action] ~= nil then self.held[action] = false; return true end
    return action == "ABILITY" or action == "PAUSE"
end

--- Analogstick (K-1): Vektor nach der Totzone, Betrag ≤ 1; (0, 0) = losgelassen. Auslenkung macht den Stick zur
--- aktiven Quelle (Maussteuerung aus); gehaltene Richtungstasten haben trotzdem Vorrang (_BuildInput).
function E:StickMove(x, y)
    local s = self.stick
    s.x, s.y = tonumber(x) or 0, tonumber(y) or 0
    if (s.x ~= 0 or s.y ~= 0) and Active(self) then self.source = "stick" end
    return true
end

--- Zeiger in Welteinheiten; inField = Zeiger über dem Feld. Bewegung im Feld macht die Maus zur aktiven Quelle.
function E:MouseMove(x, y, inField)
    local m = self.mouse
    if inField and (x ~= m.x or y ~= m.y) and Active(self) then self.source = "mouse" end
    m.x, m.y, m.inField = x, y, inField and true or false
end

function E:MouseButton(button, down)
    if not self.sim then return false end
    local m = self.mouse
    if button == "LeftButton" then
        if down and not m.left and Active(self) and Settings():Get("fireMode") == "toggle" then
            self._fireToggle = not self._fireToggle
        end
        m.left = down and Active(self)
    elseif button == "RightButton" then
        m.right = down and Active(self)
    elseif button == "MiddleButton" then
        if down and Active(self) then self._matrixQueued = true end
    else
        return false
    end
    return true
end

--- Eingabewort für den nächsten Schritt (wiederverwendete Tabelle, keine Allokation).
function E:_BuildInput()
    local h, m, i = self.held, self.mouse, self.input
    i.mx = (h.RIGHT and 1 or 0) - (h.LEFT and 1 or 0)
    i.my = (h.UP and 1 or 0) - (h.DOWN and 1 or 0)
    -- Ohne gehaltene Richtungstaste steuert der Analogstick (K-1); Player.Move begrenzt den Betrag auf 1.
    if i.mx == 0 and i.my == 0 then i.mx, i.my = self.stick.x, self.stick.y end
    if self.source == "mouse" and m.inField then
        i.followX = m.x
        i.followY = m.y + (Settings():Get("cursorOffset") and E.CURSOR_OFFSET or 0)
    else
        i.followX, i.followY = nil, nil
    end
    local mode = Settings():Get("fireMode")
    if mode == "auto" then
        i.fire = true
    elseif mode == "toggle" then
        i.fire = self._fireToggle and true or false
    else
        i.fire = h.FIRE or m.left
    end
    i.focus = h.FOCUS or m.right
    i.matrix = self._matrixQueued and true or false
    return i
end

-- ── Pause und Kampf ─────────────────────────────────────────────
function E:Pause(reason)
    if not Active(self) then return false end
    self.state = "PAUSED"
    self.pauseReason = reason or "user"
    if self.stepper then self.stepper:Reset(false) end
    self:NeutralizeInput()
    if A.AFA_Sound then A.AFA_Sound:StopVoices() end
    Bus():Emit("AFA_PAUSED", self.pauseReason)
    return true
end

function E:Resume()
    if self.state ~= "PAUSED" then return false end
    local reason = self:_AutoPauseReason()
    if reason then
        self.pauseReason = reason
        Bus():Emit("AFA_RESUME_BLOCKED", reason)
        return false
    end
    self.state = "COUNTDOWN"
    self.countdown = E.COUNTDOWN
    self.pauseReason = nil
    self:NeutralizeInput()
    Bus():Emit("AFA_RESUMED")
    return true
end

--- Grund für eine automatische Pause oder nil (im Takt, keine Ereignisse, kein RegisterEvent).
function E:_AutoPauseReason()
    if Settings():Get("pauseOnCombat") and UnitAffectingCombat
        and UnitAffectingCombat("player") then
        return "combat"
    end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return "focus" end
    local UI = A.UI
    if UI and UI.IsInputOverlayOpen and UI.IsInputOverlayOpen() then return "overlay" end
    return nil
end

-- ── Start und Ende ──────────────────────────────────────────────
--- cats (nur Editor, 11.6–11.9): { Paths?, Patterns?, Bullets?, Enemies?, Bosses? } = Katalog-Entwürfe statt der
--- Spieldaten; eigene Datensicht, kein Cache. Ohne Entwurf gilt der zwischengespeicherte Spielstand.
function E:_Compile(diff, cats)
    if cats and (cats.Paths or cats.Patterns or cats.Bullets or cats.Enemies or cats.Bosses) then
        local view = setmetatable({ Paths = cats.Paths, Patterns = cats.Patterns, Bullets = cats.Bullets,
                                    Enemies = cats.Enemies, Bosses = cats.Bosses },
                                  { __index = A.AFA_Data })
        return A.AFA_Sim.Compile(view, diff)
    end
    local comp = self._comp[diff]
    if not comp then
        comp = A.AFA_Sim.Compile(A.AFA_Data, diff)
        self._comp[diff] = comp
    end
    return comp
end

local function NewSeed()
    local t = GetTime and GetTime() or 0
    return math.floor(t * 1000) % 2147483646 + 1
end

--- Level gebaut (Daten vorhanden) und im Slot freigeschaltet? Nur lesen; Karte und Ergebnisdialog fragen hier.
function E:LevelPlayable(save, index)
    local Pg = A.AFA_Progression
    if type(index) ~= "number" or not Settings():ValidateSave(save) then return false end
    local level = A.AFA_Data.Levels[Pg.LevelId(index)]
    return level ~= nil and level.index == index and Pg.IsUnlocked(save, index)
end

--- config: { slot?, difficulty?, level?, seed?, loadout? } oder eine Schwierigkeit als Text.
--- Mit slot: Schwierigkeit und Ausbau kommen aus dem Spielstand (O-07), ein beschädigter Slot startet nicht;
--- level = Index oder ID (Standard: currentLevel des Slots), gesperrt → "locked", nicht gebaut → "unbuilt".
--- Ohne slot (Tests, Dev-Einstiege): Schwierigkeit aus config (Standard normal), Testlevel T01.
function E:StartGame(config)
    if self.sim then return false end
    if type(config) == "string" then config = { difficulty = string.lower(config) } end
    config = type(config) == "table" and config or {}
    local diff, loadout, save = config.difficulty or "normal", config.loadout, nil
    if config.slot ~= nil then
        self:RetryPending()                         -- offene Ergebnisse zuerst, damit der Slot aktuell ist
        save = Settings():LoadSlot(config.slot)
        if not Settings():ValidateSave(save) then return false, "invalid" end
        diff, loadout = save.difficulty, Settings():BuildLoadout(save)
    end
    if not A.AFA_Data.Difficulty[diff] then return false end
    local levelId = config.level
    if save and levelId == nil then levelId = save.campaign.currentLevel end
    if type(levelId) == "number" then levelId = A.AFA_Progression.LevelId(levelId) end
    levelId = levelId or E.TEST_LEVEL
    if not A.AFA_Data.Levels[levelId] and not config.levelData then return false, save and "unbuilt" or nil end
    if save and not A.AFA_Progression.IsUnlocked(save, A.AFA_Data.Levels[levelId].index or 0) then
        return false, "locked"
    end
    local sid = A.Lifecycle:ClaimRestart(GAME_ID, self._sessionId)
    if not sid then return false end
    self._sessionId = sid
    self.config = { difficulty = diff, level = levelId, seed = config.seed or NewSeed(), loadout = loadout,
                    slot = save and config.slot or nil, devTest = config.devTest,
                    devSkip = config.devTest and config.devSkip or nil,
                    devOpts = config.devTest and config.devOpts or nil }
    self.activeSlot = self.config.slot
    self.campaignId = save and save.campaignId or nil
    self.hasty = save ~= nil and config.hasty == true       -- Besprechung sofort weggedrückt (Erfolg AFA_TEA)
    local dv = self.config.devOpts or (config.devScenario and config.devScenario.catalogs)
    local cats = dv and { Paths = dv.paths, Patterns = dv.patterns, Bullets = dv.bullets, Enemies = dv.enemies,
                          Bosses = dv.bosses } or nil
    self.sim = A.AFA_Sim.New(self:_Compile(diff, cats), levelId,
        { seed = self.config.seed, loadout = loadout, levelData = config.levelData })
    local devOpts = self.config.devOpts
    self.devSpeed = devOpts and devOpts.speed ~= 1 and devOpts.speed or nil       -- Editor-Testlauf (11.4)
    if devOpts and devOpts.invuln then self.sim.player.devGod = true end
    self.stepper = self.stepper or A.AFA_Stepper.New({ dt = A.AFA_Data.Rules.dt })
    self.stepper:Reset(true)
    self._evRead = self.sim.evHead
    self.alpha = 0
    self.devScenario = config.devScenario
    -- Dev-Szene oder Dev-Slot (E-P4-4): nie gebucht; die lokale Dev-Slot-Buchung folgt mit Schritt 4.7.
    self.devTouched = (config.devScenario ~= nil or config.devTest == true or (save and save.dev == true)) or nil
    -- Ein Levelversuch = ein runId (§10.3); nur aus einem Slot und ohne Dev-Eingriff.
    self.runId = (save and not self.devTouched) and A.LocalResults:NewRun(GAME_ID) or nil
    if self.runId then Settings():MarkTried(self.config.slot, self.sim.level.index, self.runId) end
    self.booking = nil
    self.lastResult = nil
    self.source = "key"
    self:NeutralizeInput()
    self:_ResetPerf()
    if A.AFA_Sound then
        A.AFA_Sound:Reset(self.sim)
        A.AFA_Sound:StartChapterMusic(self.sim.level.chapter or 1)
    end
    self.state = "PLAYING"
    self.pauseReason = nil
    loop:Start(function(dt) E:_Tick(dt) end, {
        maxDt = 2,                                  -- Klemmung macht der Stepper (§5.1)
        stateCheck = function() return Active(E) end,
    })
    Bus():Emit("AFA_GAME_STARTED", self.config)
    return true
end

function E:_Summary()
    local st = self.sim
    local s, p = st.score, st.player
    return { result = st.result, score = s.score, kills = s.kills, grazes = s.grazes, hits = p.hitsTaken,
             time = st.time, difficulty = self.config.difficulty, level = self.config.level,
             reserveKills = s.reserveKills, reserveScore = s.reserveScore,
             lost = self.stepper.lost, slowdown = self.stepper:SlowdownRatio(), devTouched = self.devTouched,
             slot = self.activeSlot, campaignId = self.campaignId, lbEligible = self:_LbEligible() }
end

--- Bestenlistenfähig trotz Verlangsamung? lost ≤ max(lbLostAbs, lbLostRatio × simTime) (§5.5).
function E:_LbEligible()
    local R = A.AFA_Data.Rules
    return self.stepper.lost <= math.max(R.lbLostAbs, R.lbLostRatio * self.sim.time)
end

--- Ergebnisdaten für GAME_RESULT (§10.3). Kriterien und Sterne aus dem Versuch; gebucht wird erst in Results.lua.
function E:_BuildResult()
    local st, cfg, Pg = self.sim, self.config, A.AFA_Progression
    local s, p, level = st.score, st.player, st.level
    local win = st.result == "win"
    local missionOk = win and st.missionOk == true
    local result = win and "WIN" or "LOSS"
    -- Punkte aus Nachschub zählen nicht für den Stern (Remaster, Schritt 1)
    local criteria = Pg.Criteria(A.AFA_Data, level, cfg.difficulty, result, s.score - s.reserveScore, missionOk)
    return {
        gameId = GAME_ID, runId = self.runId, ruleVersion = 1, result = result, difficulty = cfg.difficulty,
        score = s.score, slot = self.activeSlot, campaignId = self.campaignId, level = level.index,
        playTime = math.floor(st.time), lbEligible = self:_LbEligible(),
        lost = math.floor(self.stepper.lost * 10 + 0.5) / 10, skipHighscores = true,
        stats = {
            kills = s.kills, grazes = s.grazes, hits = p.hitsTaken, noHit = p.hitsTaken == 0 and 1 or 0,
            missionDone = missionOk and 1 or 0,
            bossKill = (win and (level.bosses or 0) > 0) and 1 or 0,   -- Bosslevel gewonnen = Boss besiegt
            noMatrix = (win and st.stats.matrixUses == 0) and 1 or 0,  -- gewonnen ohne Matrix-Fähigkeit (4.6)
            argunitDrops = s.drops, stars = Pg.CountCriteria(criteria), levelIndex = level.index,
            reserveScore = s.reserveScore, reserveKills = s.reserveKills,
            hasty = (not win and self.hasty) and 1 or 0,               -- Besprechung weggedrückt und verloren (E2)
        },
        variants = A.AFA_Progression.LoadoutVariants(cfg.loadout),     -- Waffenvarianten an Bord (E2)
    }, criteria
end

--- Reihenfolge am Levelende (§10.4): sichern → melden → bei Erfolg offenes Ergebnis löschen.
--- Rückgabe für den Dialog: { processed, pending, gain, xp, gold, criteria, lbEligible, lost, stars, threshold }.
function E:_Book()
    local data, criteria = self:_BuildResult()
    local S = Settings()
    local stored = S:SavePending(data)
    if not stored then GH_LogError("ArgusFinalAssault", "Ergebnis konnte nicht gesichert werden") end
    Bus():Emit("GAME_RESULT", data)
    if data.processed then S:ClearPending(data.runId) end
    return { processed = data.processed == true, pending = stored and not data.processed, gain = data.afaGain,
             xp = data.awardedXP or 0, gold = data.awardedGold or 0, criteria = criteria,
             lbEligible = data.lbEligible, lost = data.lost, stars = data.stats.stars,
             threshold = A.AFA_Progression.StarThreshold(A.AFA_Data, self.sim.level, self.config.difficulty) }
end

--- Offene Ergebnisse nachbuchen (Slot-Menü, Levelstart; ohne Spielstart). Rückgabe: Anzahl gebuchter.
function E:RetryPending()
    if self.state == "PLAYING" or self.state == "PAUSED" or self.state == "COUNTDOWN" then return 0 end
    local list, n = Settings():GetPending(), 0
    for id, data in pairs(list) do
        if type(data) == "table" then
            data.processed = nil
            Bus():Emit("GAME_RESULT", data)
            if data.processed then list[id], n = nil, n + 1 end
        else
            list[id] = nil
        end
    end
    return n
end

function E:_Finish()
    loop:Stop()
    self.state = "RESULT"
    self:NeutralizeInput()
    self.lastResult = self:_Summary()
    if self.runId and not self.devTouched then self.booking = self:_Book() end
    self.lastResult.booking = self.booking
    self.runId = nil                                    -- genau ein GAME_RESULT je Versuch
    if A.AFA_Sound then A.AFA_Sound:StopMusic() end     -- vor dem Dialog (der Abspann startet eigene Musik)
    Bus():Emit("AFA_RESULT", self.lastResult)
end

function E:StopGame()
    loop:Stop()
    self.sim, self.config, self.devScenario, self.devTouched = nil, nil, nil, nil
    self.activeSlot, self.campaignId, self.runId, self.booking = nil, nil, nil, nil
    self.devSpeed = nil
    self.state, self.pauseReason = "IDLE", nil
    self:NeutralizeInput()
    if A.AFA_Sound then A.AFA_Sound:StopVoices(); A.AFA_Sound:StopMusic() end
    if self._sessionId then
        A.Lifecycle:EndGame(GAME_ID, self._sessionId)
        self._sessionId = nil
    end
    Bus():Emit("AFA_GAME_STOPPED")
    return true
end
E.SaveAndPause = E.StopGame             -- O-08: kein Speichern mitten im Level

--- Gleiches Level und gleiche Schwierigkeit neu (neuer Seed, neuer runId; der alte Versuch verfällt ohne Buchung).
function E:Restart()
    local cfg = self.config
    if not cfg or self.devScenario then return false end
    self:StopGame()
    if cfg.slot then return self:StartGame({ slot = cfg.slot, level = cfg.level }) end
    if cfg.devTest then return self:DevStartTest(cfg.difficulty, cfg.level, cfg.devSkip, cfg.devOpts) end
    return self:StartGame({ difficulty = cfg.difficulty, level = cfg.level, loadout = cfg.loadout, devTest = cfg.devTest })
end

-- ── Takt ────────────────────────────────────────────────────────
function E:_Events()
    local st = self.sim
    local head, from = st.evHead, self._evRead + 1
    if head - from >= A.AFA_Sim.EVENT_RING then from = head - A.AFA_Sim.EVENT_RING + 1 end
    local R, Snd = Renderer(), A.AFA_Sound
    for h = from, head do
        local code, a, b, x, y, s = A.AFA_Sim.ReadEvent(st, h)
        if code then
            if Snd then Snd:OnEvent(code, a, b, st, s) end
            if R and R.OnSimEvent then R:OnSimEvent(code, a, b, x, y, s) end
        end
    end
    self._evRead = head
end

function E:_Tick(dt)
    local st = self.sim
    if not st then return end
    if self.state == "COUNTDOWN" then
        self.countdown = self.countdown - (dt > 0.25 and 0.25 or dt)
        if self.countdown <= 0 then
            self.state = "PLAYING"
            self.stepper:Reset(false)
        end
        local R = Renderer()
        if R and R.Draw then R:Draw(st, 1) end
        return
    end
    local reason = self:_AutoPauseReason()
    if reason then self:Pause(reason); return end
    local steps, alpha, event = self.stepper:Frame(self.devSpeed and dt * self.devSpeed or dt)
    if event == "gap" then self:Pause("gap"); return end
    local Sim, pre = A.AFA_Sim, self.devScenario and self.devScenario.preStep
    local measure = self.measure
    local t0 = measure and Clock() or 0
    local fired = false
    for _ = 1, steps do
        if pre then pre(st) end
        local input = self:_BuildInput()
        fired = fired or (input.fire and not st.player.dead)
        local result = Sim.Step(st, input)
        if input.matrix then self._matrixQueued = false end
        if result then break end
    end
    local t1 = measure and Clock() or 0
    self.alpha = alpha
    self:_Events()
    if self.sim ~= st then return end              -- Rückruf hat das Spiel beendet
    if A.AFA_Sound then A.AFA_Sound:Frame(st, fired) end
    local R = Renderer()
    if R and R.Draw then R:Draw(st, st.result and 1 or alpha) end
    if measure then Record(self.perf, t1 - t0, Clock() - t1, steps, st.bullets.n) end
    if st.result and self.sim == st then self:_Finish() end
end

-- ── Entwicklereinstieg (nur DevMode, nie gewertet) ──────────────
local function Tbl(v) return type(v) == "table" and v or nil end

--- opts: { levelData, preStep = function(st) vor jedem Schritt, setup = function(st) nach dem Start, difficulty?,
---         loadout?, seed?, label?, patterns?, bullets?, paths?, enemies?, bosses? (Katalog-Entwürfe des Editors,
---         11.7–11.9) }
function E:DevStartScenario(opts)
    if not (A.IsDevMode and A.IsDevMode()) then return false end
    if type(opts) ~= "table" or type(opts.levelData) ~= "table" then return false end
    if self.sim then self:StopGame() end
    local ok = self:StartGame({ difficulty = opts.difficulty or "normal", level = opts.levelData.id,
        levelData = opts.levelData, loadout = opts.loadout, seed = opts.seed or 4711,
        devScenario = { preStep = opts.preStep, label = opts.label or "dev",
                        catalogs = { paths = Tbl(opts.paths), patterns = Tbl(opts.patterns), bullets = Tbl(opts.bullets),
                                     enemies = Tbl(opts.enemies), bosses = Tbl(opts.bosses) } } })
    if ok and opts.setup then opts.setup(self.sim) end
    return ok
end

--- Bossphase überspringen (4K.6, Dev-Addon /anafa phase): nur im DevMode und in einem Lauf, der ohnehin nie bucht
--- (devTouched: Dev-Szene, Testlevel, Dev-Slot). n = Nummer der gespielten Phase auf dieser Schwierigkeit (1…N).
--- Rückgabe: true oder false, Grund ("devmode" | "untouched" | "noboss" | "phase").
function E:DevBossPhase(n)
    if not (A.IsDevMode and A.IsDevMode()) then return false, "devmode" end
    local st = self.sim
    if not (st and self.devTouched) then return false, "untouched" end
    local b = st.boss
    if not (b and b.kind == "boss" and b.state == "fight") then return false, "noboss" end
    local idx = 0
    for i, ph in ipairs(b.def.phases) do
        if not (ph.skip and ph.skip[st.comp.diff]) then
            idx = idx + 1
            if idx == n then
                if A.AFA_Boss.DevPhase(st, i) then return true end
                return false, "phase"
            end
        end
    end
    return false, "phase"
end

--- LP einer Bosskomponente setzen (11.9, Boss-Editor: LP-Schieber): Anteil frac (0 < frac ≤ 1) der vollen LP, mindestens
--- 1 LP; die Phasenwechsel (hpBelow) greifen im nächsten Schritt wie im Spiel. Nur im DevMode und in devTouched-Läufen.
--- Rückgabe: true oder false, Grund ("devmode" | "untouched" | "noboss" | "part").
function E:DevBossHp(part, frac)
    if not (A.IsDevMode and A.IsDevMode()) then return false, "devmode" end
    local st = self.sim
    if not (st and self.devTouched) then return false, "untouched" end
    local b = st.boss
    if not (b and b.kind == "boss" and b.state == "fight") then return false, "noboss" end
    local c = b.parts[part]
    local e = c and c.e
    if not (e and e.alive and e.gen == c.gen and type(frac) == "number") then return false, "part" end
    frac = math.max(0, math.min(1, frac))
    e.hp = math.max(1, math.floor(e.maxHp * frac + 0.5))
    return true
end

--- Power-up über dem Schiff fallen lassen (3.6, Dev-Addon /anafa powerup): nur im DevMode und in einem Lauf, der
--- ohnehin nie bucht (devTouched). Rückgabe: true oder false, Grund ("devmode" | "untouched" | "nolevel" | "kind" | "pool").
function E:DevPowerup(kind)
    if not (A.IsDevMode and A.IsDevMode()) then return false, "devmode" end
    local st = self.sim
    if not st or not (self.state == "PLAYING" or self.state == "PAUSED" or self.state == "COUNTDOWN") then
        return false, "nolevel"
    end
    if not self.devTouched then return false, "untouched" end
    if not st.pu.PU.kinds[kind] then return false, "kind" end
    local p = st.player
    if not A.AFA_PowerUps.Drop(st.pu, kind, p.x, math.min(p.y + 120, 520)) then return false, "pool" end
    return true
end

--- Vorlauf bis t (Phase 6.0, E-6-2): die Simulation läuft ohne Zeichnen und ohne Eingabe mit unverwundbarem
--- Spieler bis t; danach endet die Unverwundbarkeit (kurze Schonzeit wie nach einem Treffer). Ereignisse des
--- Vorlaufs werden nicht abgespielt. Rückgabe: erreichte Simulationszeit (früher, wenn das Level vorher endet).
E.SKIP_INPUT = { mx = 0, my = 0, fire = false, focus = false, matrix = false }
function E:_DevSkipTo(t)
    local st, Sim, R = self.sim, A.AFA_Sim, A.AFA_Data.Rules
    local p = st.player
    p.iframes = 1e9
    local steps = math.floor(t / R.dt + 0.5)
    for _ = 1, steps do
        if Sim.Step(st, E.SKIP_INPUT) or st.result then break end
    end
    p.iframes = R.iframes
    self._evRead = st.evHead
    self.stepper:Reset(true)
    return st.time
end

--- Testflug (E-P4-5, Phase 6.0): Testlevel T01 oder ein gebautes Level, optional ab Sekunde t. devTouched, ohne Slot,
--- bucht nie; Neustart beginnt wieder bei t. Rückgabe: true, erreichte Zeit | false, Grund ("devmode" | "level" | "start").
--- opts (Editor, Phase 5, 11.4): { levelData = Entwurf (statt Katalog), loadout = Ausbau, invuln = true (Spieler
--- unverwundbar, ohne Streifer), speed = 0.5 | 1 | 2, preview = true (bei t anhalten, siehe DevPreview),
--- paths = Pfadkatalog-Entwurf (11.6, statt Data.Paths, nur für diesen Lauf), patterns/bullets = Muster- und
--- Projektilkatalog-Entwurf (11.7, ebenso), enemies = Gegnerkatalog-Entwurf (11.8, ebenso), bosses = Bosskatalog-Entwurf
--- (11.9, ebenso) }.
function E:DevStartTest(difficulty, levelId, t, opts)
    if not (A.IsDevMode and A.IsDevMode()) then return false, "devmode" end
    opts = opts or {}
    local levelData = type(opts.levelData) == "table" and opts.levelData or nil
    levelId = levelData and levelData.id or levelId or E.TEST_LEVEL
    if not (levelData or A.AFA_Data.Levels[levelId]) then return false, "level" end
    if self.sim then self:StopGame() end
    local devOpts = { levelData = levelData, loadout = opts.loadout, invuln = opts.invuln and true or nil,
                      speed = (opts.speed == 0.5 or opts.speed == 2) and opts.speed or 1,
                      paths = Tbl(opts.paths), patterns = Tbl(opts.patterns), bullets = Tbl(opts.bullets),
                      enemies = Tbl(opts.enemies), bosses = Tbl(opts.bosses) }
    if not self:StartGame({ difficulty = difficulty or "normal", level = levelId, devTest = true,
                            devSkip = (t or 0) > 0 and t or nil, levelData = levelData, loadout = opts.loadout,
                            devOpts = devOpts }) then
        return false, "start"
    end
    local reached = 0
    if self.config.devSkip then reached = self:_DevSkipTo(self.config.devSkip) end
    if opts.preview then return true, reached, self:_DevHold() end
    if self.sim and self.sim.result then self:_Finish() end
    return true, reached
end

--- Editor-Vorschau (Phase 5, 11.4, E-11-7): Level (Entwurf) bis t vorlaufen lassen und dort anhalten. Zustand
--- "PREVIEW": kein Takt, keine Eingabe, einmal gezeichnet; der Editor liest die Simulation über DevView und startet
--- von hier den Testlauf. Verlassen wie jedes Spiel (StopGame, ohne Rückfrage, bucht nie). paths = Pfad-Entwurf (11.6),
--- cats = { patterns, bullets, enemies, bosses } Muster-, Projektil- (11.7), Gegner- (11.8) und Boss-Entwurf (11.9).
function E:DevPreview(difficulty, levelData, t, loadout, paths, cats)
    return self:DevStartTest(difficulty, nil, t, { levelData = levelData, loadout = loadout, preview = true,
                                                   paths = paths, patterns = cats and cats.patterns,
                                                   bullets = cats and cats.bullets, enemies = cats and cats.enemies,
                                                   bosses = cats and cats.bosses })
end

function E:_DevHold()
    local st = self.sim
    if not st then return false end
    loop:Stop()
    self.state = "PREVIEW"
    self:NeutralizeInput()
    if A.AFA_Input then A.AFA_Input:SetActive(false) end
    if A.AFA_Sound then A.AFA_Sound:StopMusic() end
    local R = Renderer()
    if R and R.Draw then R:Draw(st, 1) end
    Bus():Emit("AFA_PREVIEW", st.time)
    return true
end

--- Dev-Slot (Phase 4.7, E-P4-4): Slot dauerhaft markieren. Nur im DevMode, nicht während eines Levels; die Marke
--- lässt sich nicht entfernen (nur durch Löschen des Slots), damit Dev-Fortschritt nie in einen gewerteten Slot gelangt.
--- Ein Dev-Slot startet immer mit devTouched: kein runId, keine Buchung, auch ohne DevMode.
local function DevSlot(self, slot, needDev)
    if not (A.IsDevMode and A.IsDevMode()) then return nil, "devmode" end
    if self.sim then return nil, "running" end
    local S = Settings()
    local save = S:LoadSlot(slot)
    if not S:ValidateSave(save) then return nil, "slot" end
    if needDev and not save.dev then return nil, "notdev" end
    return save
end

function E:DevMarkSlot(slot)
    local save, why = DevSlot(self, slot, false)
    if not save then return false, why end
    save.dev = true
    return Settings():SaveSlot(slot, save) and true or false, "save"
end

--- Level 1…n eines Dev-Slots als abgeschlossen werten (Freischaltungen nachziehen).
function E:DevUnlock(slot, n)
    local save, why = DevSlot(self, slot, true)
    if not save then return false, why end
    local ok, err = A.AFA_Progression.DevUnlock(A.AFA_Data, save, n)
    if not ok then return false, err end
    return Settings():SaveSlot(slot, save) and true or false, "save"
end

--- Argunit eines Dev-Slots setzen (argunitEarned bleibt: nichts davon ist verdient).
function E:DevSetArgunit(slot, n)
    local save, why = DevSlot(self, slot, true)
    if not save then return false, why end
    if type(n) ~= "number" or n ~= math.floor(n) or n < 0 or n > 999999 then return false, "range" end
    save.argunit = n
    return Settings():SaveSlot(slot, save) and true or false, "save"
end

--- Messzähler an/aus (Performancekonzept §5: ohne Dev-Werkzeug keine Messaufrufe im Takt). Nur im DevMode;
--- ausschalten geht immer. Der Zustand gilt über Partien hinweg, bis das Werkzeug ihn zurücknimmt.
function E:DevSetMeasure(on)
    if on and not (A.IsDevMode and A.IsDevMode()) then return false end
    self.measure = on and true or nil
    if on then self:_ResetPerf() end
    return true
end

--- Darstellungsproben für Messungen (Phase 3.7, Dev-Addon): "glow" = Blizzard-Textur statt AFA-FX-07 (PR-07),
--- "noAdd" = additive Texturen als BLEND (PR-12), "level" = Effektstufe für einen Messlauf, ohne die Einstellung zu
--- ändern. Nur Optik, die Simulation bleibt unberührt. Setzen nur im DevMode, zurücksetzen (nil) immer.
function E:DevRenderProbe(key, value)
    if value ~= nil and not (A.IsDevMode and A.IsDevMode()) then return false end
    if key == "glow" then
        A.AFA_Fx.devGlow = type(value) == "string" and { path = value } or nil
    elseif key == "noAdd" then
        A.AFA_SpritePool.devNoAdd = value and true or nil
    elseif key == "level" then
        if value ~= nil and not A.AFA_Renderer.CFG.fx.levels[value] then return false end
        A.AFA_Fx.devLevel = value
    else
        return false
    end
    return true
end


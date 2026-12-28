local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/Engine.lua
-- Ablauf von „Arbeit, Arbeit!“ (docs/GDD/Arbeit, Arbeit!/02_Umsetzungsvertrag.md §4–§5): eine Schmiede, Abrechnung der
-- Zeit im 0,5-s-Takt (TimerGuard, nie pro Frame), Abwesenheit beim Öffnen, Schichten als Ergebnisse (V4).
-- Kein UI: Der Renderer bekommt Ereignisse WW_* und liest Sichten (GetView, Quote).

local A = _G.ArcadiaNexus
local GAME_ID = "WORKWORK"
local E = { state = "IDLE", activeSlot = 1 }   -- eine Schmiede (save.slots = 1)
A.WW_Engine = E

E.TICK = 0.5
E.SAVE_EVERY = 30
E.DRAW_SECONDS = 300      -- „Fleißige Schicht“ (E-WW21)
E.DRAW_STRIKES = 150

-- SoundKits aus dem Client (E-WW30). Namen statt Zahlen, wo der Client sie kennt; Rückfall auf die Zahl.
local function Kit(name, fallback) return (SOUNDKIT and SOUNDKIT[name]) or fallback end
E.SOUNDS = {
    Strike    = Kit("IG_ABILITY_ICON_DROP", 838),
    Coin      = Kit("LOOT_WINDOW_COIN_SOUND", 120),
    Milestone = Kit("UI_ACHIEVEMENT_TOAST_SPARK", 0),
    Stage     = Kit("UI_GARRISON_MISSION_COMPLETE", 0),
    Courier   = Kit("READY_CHECK", 8960),
    Rush      = Kit("UI_SCENARIO_STAGE_END", 0),
    Invalid   = 847,
}
-- Eigene Klänge der Tür (_tools/gen_ww_sounds.py); der Renderer spielt sie zur Bewegung.
local SOUND_DIR = "Interface\\AddOns\\ArcadiaNexus\\Games\\WorkWork\\assets\\sound\\"
E.SOUND_FILES = { DoorOpen = SOUND_DIR .. "ww_door_open.ogg", DoorClose = SOUND_DIR .. "ww_door_close.ogg" }
local SWITCH = { Strike = "soundStrike", Coin = "soundBuy", Invalid = "soundBuy", Milestone = "soundMilestone",
    Stage = "soundMilestone", Courier = "soundCourier", Rush = "soundCourier",
    DoorOpen = "soundCourier", DoorClose = "soundCourier" }
E.SOUND_GAP = { Strike = 0.11, Coin = 0.4, Milestone = 0.5, Invalid = 0.3 }
local lastSound = {}

--- Ton mit Schaltern und Drosselung. Rückgabe: true, wenn gespielt.
function E:PlayCue(key)
    local S = A.WW_Settings
    local id, file = E.SOUNDS[key], E.SOUND_FILES[key]
    if not file and (not id or id == 0) or not S:Get("soundEnabled") or not S:Get(SWITCH[key]) then return false end
    local now = GetTime()
    local gap = E.SOUND_GAP[key]
    if gap and lastSound[key] and now - lastSound[key] < gap then return false end
    lastSound[key] = now
    if file then PlaySoundFile(file, "SFX") else PlaySound(id, "SFX") end
    return true
end

local function Lg() return A.WW_Logic end
local function D() return A.WW_Data end
local function ServerNow() return GetServerTime and GetServerTime() or 0 end
local function LogError(msg) if GH_LogError then GH_LogError("WorkWork", msg) end end

-- ── Schicht ──────────────────────────────────────────────────
-- sessions: Öffnungen der Schmiede in dieser Schicht. Jede bringt einen vollen Schlag-Eimer mit; die Ergebnisprüfung
-- rechnet mit genau diesem Modell (Audit A-07).
local SHIFT_KEYS = { "seconds", "actions", "strikes", "workpieces", "rush", "buys", "milestones", "records", "earned",
    "sessions" }
local SHIFT_COUNTS = { actions = true, strikes = true, workpieces = true, rush = true, buys = true, milestones = true,
    records = true, sessions = true }

local function NewShift(runId)
    local s = { runId = runId }
    for _, k in ipairs(SHIFT_KEYS) do s[k] = 0 end
    s.sessions = 1
    return s
end

--- Gespeicherte Schicht weiterführen? (Zahlen gültig, runId noch buchbar: kein Beleg, nicht ausgesondert)
function E:ValidShift(shift)
    if type(shift) ~= "table" or type(shift.runId) ~= "string" then return false end
    for _, k in ipairs(SHIFT_KEYS) do
        local v = shift[k]
        if type(v) ~= "number" or v ~= v or v < 0 or v == math.huge then return false end
        if SHIFT_COUNTS[k] and v ~= math.floor(v) then return false end
    end
    if shift.sessions < 1 or shift.seconds > D().SHIFT_MAX_SECONDS then return false end
    return A.LocalResults:CanBook(GAME_ID, shift.runId)
end

--- Schmiede offen (Sitzung läuft)? Nach einem gescheiterten Speichern bleibt `forge` im Speicher, ist aber nicht offen.
function E:IsOpen() return self.state == "PLAYING" and self.forge ~= nil end

--- Ergebnis einer Schicht nach E-WW21.
function E.ShiftOutcome(shift)
    if shift.records >= 1 then return "WIN" end
    if shift.seconds >= E.DRAW_SECONDS and shift.strikes >= E.DRAW_STRIKES then return "DRAW" end
    return "STATS"   -- Core-Konvention: zählt als gespielt, 0 XP (wie AlienDefense/BlockBreaker)
end

function E.ShiftCounts(shift)
    return shift.seconds >= D().SHIFT_MIN_SECONDS and shift.actions >= D().SHIFT_MIN_ACTIONS
end

function E:_ResultData(shift, forge)
    local maxLevel = 0
    for i = 1, #forge.levels do if forge.levels[i] > maxLevel then maxLevel = forge.levels[i] end end
    return {
        gameId = GAME_ID, runId = shift.runId, ruleVersion = D().RULE_VERSION, difficulty = "normal",
        result = E.ShiftOutcome(shift), score = 0, skipHighscores = true,
        stats = {
            seconds = math.floor(shift.seconds), actions = shift.actions, sessions = shift.sessions,
            strikes = shift.strikes, workpieces = shift.workpieces, rush = shift.rush,
            buys = shift.buys, milestones = shift.milestones, records = shift.records, earned = shift.earned,
            lifetime = forge.lifetime, bestRate = forge.bestRate, stage = forge.stage, rank = forge.rank,
            stars = forge.stars, maxLevel = maxLevel,
        },
    }
end

-- ── Spielstand ───────────────────────────────────────────────
--- Spielstand schreiben. Die Zeitmarke geht mit jedem Stand mit, damit ein wiederhergestellter Zwischenstand bereits
--- verdiente Online-Zeit nie als Abwesenheit zählt (Audit A-06). runId steht zusätzlich oben im Slot: Dort schützt die
--- Journal-Bereinigung offene Läufe (LocalResults:Prune, Audit A-02).
function E:_Save()
    if not self.forge then return true end
    self.forge.lastSeen = math.max(self.forge.lastSeen or 0, ServerNow())
    local save = Lg():Snapshot(self.forge)
    save.shift = A.WW_Settings.Copy(self.shift)
    save.runId = self.shift and self.shift.runId or nil
    self._lastSaveT = GetTime()
    return A.WW_Settings:SaveSlot(1, save)
end

function E:HasSave()
    return Lg():ValidateSave(A.WW_Settings:LoadSave())
end

--- Gespeicherter Stand vorhanden, aber unbrauchbar?
function E:IsSaveCorrupt()
    if A.WW_Settings:IsContainerBroken() then return true end
    local save = A.WW_Settings:LoadSave()
    return save ~= nil and not Lg():ValidateSave(save)
end

function E:_EndSession(paused)
    if self._sessionId then
        if paused then A.Lifecycle:PauseGame(GAME_ID, self._sessionId) end
        A.Lifecycle:EndGame(GAME_ID, self._sessionId)
        self._sessionId = nil
    end
end

--- Lehnt der eigene Vertrag den Bericht ab? Das bleibt bei jeder Wiederholung so. Alles andere (Fehler beim Buchen,
--- gesperrte Buchung, Bericht einer neueren Version) kann später noch gelingen und bleibt offen.
local function IsRejected(data)
    if data.processed or (tonumber(data.ruleVersion) or 0) > D().RULE_VERSION then return false end
    local C = A.LocalResults:GetContract(GAME_ID)
    return not (C.difficulty(data) and C.validate(data, A.LocalResults:GetReceipt(data.runId)))
end

--- Gesicherten Bericht nach dem Buchungsversuch abschließen: gebucht → erledigt; endgültig abgelehnt → nach `broken`,
--- statt ihn bei jedem Öffnen zu wiederholen (Audit 1.3.0, N-053). Rückgabe: true = erledigt, false = bleibt offen.
local function Settle(data)
    local S = A.WW_Settings
    if IsRejected(data) then
        data.rejected = true
        S:KeepBroken("pending", { id = data.runId, data = data })
        LogError("Schichtbericht unplausibel, ausgesondert: " .. tostring(data.runId))
    elseif not data.processed then
        return false
    end
    S:ClearPending(data.runId)
    return true
end

--- Offene Schichtberichte nachbuchen (V4). Startet nie ein Spiel.
function E:RetryPending()
    local S = A.WW_Settings
    for _, data in pairs(S.Copy(S:GetPending())) do   -- GetPending sondert unlesbare Einträge aus
        A.Engine:Emit("GAME_RESULT", data)
        Settle(data)
    end
end

local function NewSeed()
    local t = GetServerTime and GetServerTime() or 0
    return (t % 1000003) * 2003 + math.random(1, 2000000)
end

--- Spielstand und Schicht lesen. Rückgabe: forge, shift, nil | nil, nil, "corrupt" | nil (kein Stand). Beschädigtes wird nie still verworfen:
--- Ein unbrauchbarer Stand meldet "corrupt" (Neubeginn nur nach Rückfrage), eine unbrauchbare Schicht in einer gültigen
--- Schmiede wandert nach `broken` (Audit A-04). Eine schon gebuchte Schicht ist kein Schaden.
function E:_LoadForge()
    local S, L = A.WW_Settings, Lg()
    if S:IsContainerBroken() then return nil, nil, "corrupt" end
    local save = S:LoadSave()
    if save == nil then return nil end
    local forge = L:Restore(save)
    if not forge then return nil, nil, "corrupt" end
    local shift
    if save.shift ~= nil then
        if self:ValidShift(save.shift) then
            shift = S.Copy(save.shift)
        elseif not (type(save.shift) == "table" and type(save.shift.runId) == "string"
                and A.LocalResults:GetReceipt(save.shift.runId)) then
            S:KeepBroken("shift", save.shift)
            LogError("Schicht im Spielstand unbrauchbar, neu begonnen")
        end
    end
    return forge, shift
end

--- Neubeginn: Die alte Schmiede wird verworfen. Ihre Schicht wird vorher gebucht (wenn sie zählt), ein beschädigter
--- Stand nach `broken` gesichert.
function E:_DiscardForOverwrite()
    local S, L = A.WW_Settings, Lg()
    if self._unsaved and self.forge then
        if self.shift and E.ShiftCounts(self.shift) then self:_BookShift(S.Copy(self.shift), self.forge, false) end
        return
    end
    local save = S:LoadSave()
    if save == nil then return end
    if L:ValidateSave(save) then
        if self:ValidShift(save.shift) and E.ShiftCounts(save.shift) then
            self:_BookShift(S.Copy(save.shift), L:Restore(save), false)
        end
    else
        S:KeepBroken("save", save)
    end
end

--- Schmiede öffnen. config = { overwrite = bool (neue Schmiede statt der gespeicherten), seed }.
--- Rückgabe: true | false, Grund ("running" | "corrupt" | "session" | "save").
--- Ist das letzte Speichern gescheitert (`_unsaved`), geht es mit dem Stand im Speicher weiter (Audit A-03).
function E:StartGame(config)
    if self:IsOpen() then return false, "running" end
    config = type(config) == "table" and config or {}
    local S, L = A.WW_Settings, Lg()
    self:RetryPending()
    local forge, shift, isNew
    if config.overwrite then
        self:_DiscardForOverwrite()
    elseif self._unsaved and self.forge then
        forge, shift = self.forge, self.shift
    else
        local why
        forge, shift, why = self:_LoadForge()
        if why then return false, why end
    end
    if not forge then forge, isNew = L:New(config.seed or NewSeed()), true end
    local sid = A.Lifecycle:ClaimRestart(GAME_ID, self._sessionId)
    if not sid then return false, "session" end
    if shift then shift.sessions = shift.sessions + 1 else shift = NewShift(A.LocalResults:NewRun(GAME_ID)) end
    self.forge, self.shift, self._sessionId = forge, shift, sid
    self._unsaved, self._closeBlocked = nil, nil
    self._record = S:GetRecord(#D().STATIONS)
    forge._rt = nil
    L.RT(forge)
    self._t0, self._lastT = GetTime(), 0
    self.state = "PLAYING"
    local away, reached = { gained = 0, seconds = 0, counted = 0 }, nil
    if isNew then
        forge.lastSeen = ServerNow()
    else
        local gained, seconds, counted, ms = L:ApplyOffline(forge, ServerNow())
        away = { gained = gained, seconds = seconds, counted = counted, eff = L:OfflineEff(forge), cap = L:OfflineCap(forge) }
        reached = self:_CountMilestones(ms)   -- zählt vor dem Speichern, gemeldet wird erst der offenen Schmiede
    end
    if not self:_Save() then
        -- Erstspeicherung gescheitert: nicht als spielbar melden, Stand im Speicher behalten (Audit A-04).
        self:_EndSession(false)
        self.state, self._unsaved = "IDLE", true
        LogError("Spielstand beim Öffnen nicht gespeichert")
        return false, "save"
    end
    self._rushOn = false
    self._guard = self._guard or A.TimerGuard.New()
    self._guard:Cancel()
    self._guard:EveryTicker(E.TICK, function() E:_Tick() end)
    A.Engine:Emit("WW_STARTED", self:GetView(), away, isNew == true)
    self:_AnnounceMilestones(reached)   -- Aufstieg während der Abwesenheit (Audit 1.3.0, N-054)
    A.LocalResults:Prune()
    return true
end

-- ── Takt ─────────────────────────────────────────────────────
function E:_Now()
    return GetTime() - (self._t0 or GetTime())
end

--- Zeit bis jetzt abrechnen (Ertrag, Schichtzeit, Meilensteine).
function E:_Advance()
    local forge = self.forge
    if not forge then return end
    local t = self:_Now()
    local dt = math.max(0, math.min(t - (self._lastT or 0), D().SESSION_MAX_STEP))
    self._lastT = t
    local gained, ms = Lg():Advance(forge, t)
    self.shift.earned = self.shift.earned + gained
    -- Die Schichtzeit endet bei der 20-min-Grenze; eine Schicht, die dort noch nicht zählt, wartet auf ihre Aktionen.
    self.shift.seconds = math.min(D().SHIFT_MAX_SECONDS, self.shift.seconds + dt)
    self:_Milestones(ms)
end

function E:_Tick()
    if self.state ~= "PLAYING" or not self.forge then return end
    self:_Advance()
    local L = Lg()
    local ev = L:CourierTick(self.forge, self:_Now())
    if ev == "arrive" then
        self:PlayCue("Courier")
        A.Engine:Emit("WW_COURIER", "arrive", self:GetView())
    elseif ev == "leave" then
        A.Engine:Emit("WW_COURIER", "leave", self:GetView())
    end
    local rush = L:IsRush(self.forge)
    if self._rushOn and not rush then A.Engine:Emit("WW_RUSH", false, self:GetView()) end
    self._rushOn = rush
    if self.shift.seconds >= D().SHIFT_MAX_SECONDS then self:_CloseShift(true) end
    if GetTime() - (self._lastSaveT or 0) >= E.SAVE_EVERY then self:_Save() end
    A.Engine:Emit("WW_TICK", self:GetView())
end

-- ── Meilensteine und Rekord ──────────────────────────────────
--- Meilensteine zählen und den Rekord aller Schmieden anheben (E-WW21). Rückgabe: Liste { key, isRecord } für die Meldung.
function E:_CountMilestones(list)
    local reached = {}
    if type(list) ~= "table" or #list == 0 then return reached end
    local rec = self._record or A.WW_Settings:GetRecord(#D().STATIONS)
    self._record = rec
    for _, key in ipairs(list) do
        local isRecord = false
        local i, lvl = key:match("^s(%d+):(%d+)$")
        if i then
            i, lvl = tonumber(i), tonumber(lvl)
            if lvl > (rec.levels[i] or 0) then rec.levels[i], isRecord = lvl, true end
        else
            local kind, n = key:match("^(%a+):(%d+)$")
            n = tonumber(n)
            local field = ({ stage = "stage", rank = "rank", star = "stars" })[kind]
            if field and n and n > (rec[field] or 0) then rec[field], isRecord = n, true end
        end
        self.shift.milestones = self.shift.milestones + 1
        if isRecord then self.shift.records = self.shift.records + 1 end
        reached[#reached + 1] = { key = key, isRecord = isRecord }
    end
    return reached
end

--- Ton und Ereignis je Meilenstein.
function E:_AnnounceMilestones(reached)
    for _, m in ipairs(reached or {}) do
        if m.key:match("^stage:") then self:PlayCue("Stage") else self:PlayCue("Milestone") end
        A.Engine:Emit("WW_MILESTONE", m.key, m.isRecord, self:GetView())
    end
end

function E:_Milestones(list) self:_AnnounceMilestones(self:_CountMilestones(list)) end

-- ── Aktionen ─────────────────────────────────────────────────
local function Act(self)
    self.shift.actions = self.shift.actions + 1
end

--- Hammerschlag. Rückgabe: Lohn (0 = über der Schlaggrenze oder nicht offen).
function E:Strike()
    if self.state ~= "PLAYING" or not self.forge then return 0 end
    local gained, piece, ms = Lg():Strike(self.forge, self:_Now())
    if gained <= 0 then return 0 end
    Act(self)
    local sh = self.shift
    sh.strikes = sh.strikes + 1
    sh.earned = sh.earned + gained + (piece or 0)
    if piece then sh.workpieces = sh.workpieces + 1; self:PlayCue("Coin") end
    self:PlayCue("Strike")
    A.Engine:Emit("WW_STRIKE", gained, piece, self.forge.totals.workpieces)
    self:_Milestones(ms)
    return gained
end

--- Station i kaufen mit der eingestellten Menge (oder `amount`). Rückgabe: true | false, Grund.
function E:BuyStation(i, amount)
    if self.state ~= "PLAYING" or not self.forge then return false, "closed" end
    self:_Advance()
    local L = Lg()
    local n, ok = L:ResolveAmount(self.forge, i, amount or A.WW_Settings:Get("buyAmount"))
    if not ok then self:PlayCue("Invalid"); return false, "cost" end
    local done, ms = L:BuyStation(self.forge, i, n)
    if not done then self:PlayCue("Invalid"); return false, ms end
    Act(self)
    self.shift.buys = self.shift.buys + n
    self:PlayCue("Coin")
    A.Engine:Emit("WW_BOUGHT", "station", i, n, self:GetView())
    self:_Milestones(ms)
    self:_Save()
    return true
end

function E:BuyTool(id)
    if self.state ~= "PLAYING" or not self.forge then return false, "closed" end
    self:_Advance()
    local done, why = Lg():BuyTool(self.forge, id)
    if not done then self:PlayCue("Invalid"); return false, why end
    Act(self)
    self.shift.buys = self.shift.buys + 1
    self:PlayCue("Coin")
    A.Engine:Emit("WW_BOUGHT", "tool", id, 1, self:GetView())
    self:_Save()
    return true
end

function E:Renovate()
    if self.state ~= "PLAYING" or not self.forge then return false, "closed" end
    self:_Advance()
    local done, ms = Lg():Renovate(self.forge)
    if not done then self:PlayCue("Invalid"); return false, ms end
    Act(self)
    self.shift.buys = self.shift.buys + 1
    A.Engine:Emit("WW_BOUGHT", "stage", self.forge.stage, 1, self:GetView())
    self:_Milestones(ms)
    self:_Save()
    return true
end

--- Eilauftrag annehmen (Kurier wartet). Rückgabe: true | false.
function E:AcceptRush()
    if self.state ~= "PLAYING" or not self.forge then return false end
    self:_Advance()
    local untilT = Lg():AcceptRush(self.forge, self:_Now())
    if not untilT then return false end
    Act(self)
    self.shift.rush = self.shift.rush + 1
    self._rushOn = true
    self:PlayCue("Rush")
    A.Engine:Emit("WW_RUSH", true, self:GetView())
    return true
end

--- Menge ×1 → ×10 → Max weiterschalten.
function E:CycleAmount()
    local S = A.WW_Settings
    local cur, list = S:Get("buyAmount"), S.AMOUNTS
    for k, v in ipairs(list) do
        if v == cur then S:Set("buyAmount", list[k % #list + 1]); break end
    end
    A.Engine:Emit("WW_AMOUNT", S:Get("buyAmount"))
    return S:Get("buyAmount")
end

-- ── Schicht schließen und buchen (V4) ────────────────────────
--- Schicht einer verworfenen Schmiede verbuchen (Neubeginn). Rückgabe: data (gebucht oder gesichert).
function E:_BookShift(shift, forge, announce)
    local S = A.WW_Settings
    local data = self:_ResultData(shift, forge)
    local saved = S:SavePending(data)
    A.Engine:Emit("GAME_RESULT", data)
    if not Settle(data) and not saved then
        LogError("Schichtbericht weder gebucht noch gesichert: " .. tostring(data.runId))
    end
    if announce then A.Engine:Emit("WW_SHIFT", data) end
    return data
end

--- Laufende Schicht schließen. continueSession: Sitzung läuft weiter (20-min-Grenze).
--- Zählt die Schicht nicht, läuft sie weiter. Nur eine Schicht ganz ohne Aktion verfällt an der 20-min-Grenze leer;
--- mit 1–9 Aktionen bleibt sie samt Rekordansprüchen stehen, bis sie zählt (Audit A-18).
--- Die alte Schicht wird erst ersetzt, wenn ihr Bericht gesichert oder gebucht ist (Audit A-03). Gelingt beides nicht,
--- bleibt sie im Spielstand und die Sitzung versucht es nicht erneut (`_closeBlocked`); der nächste Start versucht es wieder.
function E:_CloseShift(continueSession)
    local sh = self.shift
    if not sh then return nil end
    if not E.ShiftCounts(sh) then
        if continueSession and sh.seconds >= D().SHIFT_MAX_SECONDS and sh.actions == 0 then
            self.shift = NewShift(sh.runId)
            self:_Save()
        end
        return nil
    end
    if self._closeBlocked then return nil end
    local S = A.WW_Settings
    local data = self:_ResultData(sh, self.forge)
    if S:SavePending(data) then
        -- Gesichert: neue Schicht in den Spielstand, dann buchen. Scheitert die Buchung, holt RetryPending sie nach.
        self.shift = NewShift(A.LocalResults:NewRun(GAME_ID))
        self:_Save()
        A.Engine:Emit("GAME_RESULT", data)
        Settle(data)
    else
        A.Engine:Emit("GAME_RESULT", data)
        if not Settle(data) then
            self._closeBlocked = true
            LogError("Schichtbericht weder gesichert noch gebucht, Schicht bleibt offen: " .. tostring(data.runId))
            return nil
        end
        self.shift = NewShift(A.LocalResults:NewRun(GAME_ID))
        self:_Save()
    end
    A.Engine:Emit("WW_SHIFT", data)
    return data
end

-- ── Neubeginn ────────────────────────────────────────────────
--- Schmiede neu beginnen (nach Rückfrage im Renderer). Die laufende Schicht wird vorher verbucht, wenn sie zählt; die
--- neue Schmiede bekommt immer eine frische Schicht (Audit A-05). Rückgabe: true | false, "booking" (Bericht der alten
--- Schicht weder gesichert noch gebucht: dann bleibt alles, wie es ist).
function E:ResetForge(seed)
    if not self:IsOpen() then return false end
    self:_Advance()
    local old = self.shift
    self:_CloseShift(false)
    if self.shift == old then
        if E.ShiftCounts(old) then return false, "booking" end
        self.shift = NewShift(A.LocalResults:NewRun(GAME_ID))
    end
    local forge = Lg():New(seed or NewSeed())
    forge.lastSeen = ServerNow()
    Lg().RT(forge)
    self.forge = forge
    self._t0, self._lastT = GetTime(), 0
    self._rushOn = false
    self:_Save()
    A.Engine:Emit("WW_RESET", self:GetView())
    return true
end

-- ── Sichten für den Renderer ─────────────────────────────────
function E:GetView()
    local f = self.forge
    if not f then return nil end
    local L = Lg()
    local rt = L.RT(f)
    local t = rt.t
    local levels, rates = {}, {}
    for i = 1, #f.levels do levels[i], rates[i] = f.levels[i], L:StationRate(f, i) end
    local rate = L:Rate(f)
    local click = L:ClickValue(f)
    local repNeed, repKind, repN = L:NextReputation(f)
    return {
        marks = f.marks, lifetime = f.lifetime, rate = rate, currentRate = L:CurrentRate(f), click = click,
        stage = f.stage, levels = levels, rates = rates, rank = f.rank, stars = f.stars, wp = f.wp, wpNeed = L:WorkpieceNeed(f),
        rush = L:IsRush(f), rushLeft = math.max(0, rt.rushUntil - t),
        courier = L:CourierWaiting(f), courierLeft = rt.courierUntil and math.max(0, rt.courierUntil - t) or 0,
        goal = L:NextGoal(f), repNeed = repNeed, repKind = repKind, repN = repN,
        stageMult = L:StageMult(f), rankMult = L:RankMult(f), totals = A.WW_Settings.Copy(f.totals),
        amount = A.WW_Settings:Get("buyAmount"), shift = A.WW_Settings.Copy(self.shift),
    }
end

--- Angebot für eine Ladenzeile: Menge, Preis, bezahlbar, Zuwachs/s, nächste Verdopplung.
function E:Quote(i, amount)
    local f = self.forge
    if not f then return nil end
    local L = Lg()
    local n, ok = L:ResolveAmount(f, i, amount or A.WW_Settings:Get("buyAmount"))
    return { n = n, cost = L:StationCost(f, i, n), affordable = ok, gain = L:StationGain(f, i, n), level = f.levels[i], unlocked = L.StationUnlocked(f, i),
        nextDouble = L.NextMilestoneLevel(f.levels[i]), rate = L:StationRate(f, i) }
end

-- ── Verlassen ────────────────────────────────────────────────
--- Zeit abrechnen, Schicht prüfen, lastSeen setzen, speichern, Sitzung beenden. Gilt für alle Wege hinaus (E-WW28).
--- Scheitert das Speichern, bleibt der Stand im Speicher (`_unsaved`): Der nächste Aufruf oder Start versucht es erneut,
--- statt erspielten Fortschritt zu verwerfen (Audit A-03). Rückgabe: true = gespeichert.
function E:SaveAndPause()
    if not self.forge then
        self:_EndSession(false)
        self.state = "IDLE"
        return true
    end
    if self._guard then self._guard:Cancel() end
    if self.state == "PLAYING" then
        self:_Advance()
        self:_CloseShift(false)
    end
    local ok = self:_Save()
    self:_EndSession(true)
    self.state = "IDLE"
    if ok then
        self.forge, self.shift, self._record, self._unsaved = nil, nil, nil, nil
    else
        self._unsaved = true
        LogError("Spielstand beim Verlassen nicht gespeichert, bleibt im Speicher")
    end
    A.Engine:Emit("WW_STOPPED")
    return ok == true
end
function E:StopGame() return self:SaveAndPause() end

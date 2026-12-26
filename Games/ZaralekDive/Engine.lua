local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/ZaralekDive/Engine.lua
-- Ablauf: IDLE → READY (wartet auf den ersten Druck) → FLYING → RESULT. Jeder Flug ergibt genau ein Ergebnis, auch wenn
-- das Fenster mitten im Flug geschlossen wird. Kein Spielstand. Das Ergebnis wird erst gesichert, dann gebucht.

local A = ArcadiaNexus
local GAME_ID = "ZARALEKDIVE"
local E = { state = "IDLE", held = false, startZone = 1, waiting = false }
A.ZD_Engine = E

E.MAX_STEPS_PER_FRAME = 6
E.RESTART_LOCK = 0.5          -- s nach dem Absturz, damit ein hektischer Druck nicht sofort neu startet
local OWN = "Interface\\AddOns\\ArcadiaNexus\\Games\\ZaralekDive\\assets\\sound\\"
-- Zahl = SoundKit, Liste = Dateien im Wechsel (Siles, 2026-12-16). crash = GO_ExplodingStoneImpact (sechs Varianten).
-- flap läuft als Datei: SoundKit 433 ist kaum hörbar (Lautstärke 0,53, zufällig bis 0,5 weniger). wind ist ein eigener,
-- leiser Klang (_tools/gen_zd_sounds.py): der Wind des Drachenreitens ist als Datei zu laut und als SoundKit zu träge.
E.SOUNDS = {
    flap = { 547638, 547633, 547645, 547631, 547635 },     -- mDragonWhelpWingFlap A–E
    wind = { OWN .. "zd_wind.ogg" },
    mult2 = { OWN .. "zd_mult2.ogg" }, mult5 = { OWN .. "zd_mult5.ogg" },      -- Punktestufe erreicht
    crystal = 1221, crash = 168471,
}
E.FLAP_EVERY = 0.42           -- s, ein Flügelschlag der Animation (Renderer DRAGON.beat)
E.MULT_AGAIN = 2              -- s, so lange bleibt dieselbe Stufe stumm, wenn der Schwung um ihre Grenze pendelt
E.WIND_VY = 150               -- px/s Sinken: ab hier rauscht der Fahrtwind, bis es nicht mehr abwärts geht
E.WIND_FADE = 350             -- ms
E.WIND_AGAIN = 1              -- s, frühestens dann neu anspielen, falls die Datei im Sturzflug zu Ende geht

local loop = A.GameLoop.Create("ArcadiaNexus_ZD_Loop")

local function Lg() return A.ZD_Logic end
local function R() return A.ZD_Renderer end

local function SoundOn()
    local S = A.ZD_Settings
    return S:Get("soundEnabled") and S:Get("soundOnFlight")
end

local turn = {}                -- zuletzt gespielte Datei je Ton

--- Gibt das Handle zurück. false = derselbe Ton darf sich überlappen, sonst verschluckt WoW schnelle Wiederholungen.
local function Sound(key)
    if not SoundOn() then return nil end
    local sound, handle = E.SOUNDS[key], nil
    if type(sound) == "table" then
        turn[key] = (turn[key] or 0) % #sound + 1
        handle = select(2, PlaySoundFile(sound[turn[key]], "SFX"))
    else
        handle = select(2, PlaySound(sound, "SFX", false))
    end
    return handle
end

function E:_StopWind()
    if self.windHandle then StopSound(self.windHandle, E.WIND_FADE) end
    self.wind, self.windHandle = false, nil
end

function E:_MultSound(run, mult)
    local last = self.multAt[mult]
    if not last or run.t - last >= E.MULT_AGAIN then Sound("mult" .. mult) end
    self.multAt[mult] = run.t
end

--- Flügelschläge, solange der Drache steigt; Fahrtwind, solange er steil sinkt.
function E:_FlightSounds(run, dt)
    self.flapLeft = math.max(0, self.flapLeft - dt)
    if self.held and self.flapLeft == 0 and not run.dead then
        Sound("flap")
        self.flapLeft = E.FLAP_EVERY
    end
    if self.wind and (run.dead or run.vy <= 0 or not SoundOn()) then
        self:_StopWind()
    elseif not self.wind and not run.dead and run.vy >= E.WIND_VY and SoundOn() then
        self.wind, self.windHandle, self.windAt = true, Sound("wind"), run.t
    elseif self.windHandle and run.t >= self.windAt + E.WIND_AGAIN and not C_Sound.IsPlaying(self.windHandle) then
        self.windHandle, self.windAt = Sound("wind"), run.t
    end
end

local function NewSeed()
    local t = GetServerTime and GetServerTime() or 0
    return (t % 1000003) * 2003 + math.random(1, 2000000)
end

--- Bestwert und weiteste Strecke aus der Bestenliste.
function E:GetBest()
    return A.ScoreManager:GetBestScore(GAME_ID, "normal") or 0
end

--- Erste Zone der nächsten Flüge (Dev-Addon). Flüge ab Zone 2 werden nie gewertet (devTouched).
function E:SetStartZone(zone)
    if self.state ~= "IDLE" or type(zone) ~= "number" or zone < 1 or zone > Lg().ZONES or zone ~= math.floor(zone) then
        return false
    end
    self.startZone = zone
    return true
end

--- Offene Ergebnisse nachbuchen. Startet nie ein Spiel.
function E:RetryPending()
    local S = A.ZD_Settings
    for id, data in pairs(S.Copy(S:GetPending())) do
        A.Engine:Emit("GAME_RESULT", data)
        if data.processed then S:ClearPending(id) end
    end
end

--- Neuer Flug, wartet auf den ersten Druck. config.seed = feste Höhle (Tests).
function E:StartGame(config)
    if self.state == "FLYING" then return false end
    self:RetryPending()
    local sid = A.Lifecycle:ClaimRestart(GAME_ID, self._sessionId)
    if not sid then return false end
    loop:Stop()
    self._sessionId = sid
    self.run = Lg().NewRun(type(config) == "table" and tonumber(config.seed) or NewSeed(),
        (self.startZone - 1) * Lg().ZONE_M)
    self.run.devTouched = self.startZone > 1
    self.state, self.acc, self.runId, self.result = "READY", 0, nil, nil
    self.flapLeft, self.multAt, self.waiting = 0, {}, false
    if R() then R():OnRunStarted(self.run) end
    loop:Start(function(dt) E:_Tick(dt) end, {
        stateCheck = function() return E.state == "READY" or E.state == "FLYING" end,
        maxDt = 0.1,
    })
    return true
end

--- Offener Dialog, vor allem „Laufendes Spiel verlassen?“: Das Spiel wartet, Tasten gehen weiter (Audit 1.3.0, P2).
function E:DialogOpen()
    local UI = A.UI
    return UI ~= nil and UI.IsInputOverlayOpen ~= nil and UI.IsInputOverlayOpen()
end

--- Taste, Maus oder Gamepad gedrückt: steigen; im Wartezustand losfliegen, nach einem Absturz gleich der nächste Flug.
--- Nach einer Rückfrage im Flug (waiting) geht es erst mit dem nächsten Druck weiter.
function E:Press()
    if self.held or self.state ~= "RESULT" and self:DialogOpen() then return end
    self.held = true
    if self.waiting then
        self.waiting = false
        if R() then R():OnFlying() end
    end
    if self.state == "RESULT" and GetTime() >= self.lockUntil then self:StartGame() end
    if self.state == "READY" then
        if not self.run.devTouched then self.runId = A.LocalResults:NewRun(GAME_ID) end
        self.state = "FLYING"
        if R() then R():OnFlying() end
    end
end

function E:Release() self.held = false end

function E:_Tick(dt)
    local run, L = self.run, Lg()
    if not run then return end
    if self.state == "FLYING" then
        if self:DialogOpen() and not self.waiting then
            self.waiting, self.held = true, false
            self:_StopWind()
            if R() then R():OnWaiting() end
        end
        if self.waiting then return end
        self.acc = self.acc + dt
        local steps = 0
        while self.acc >= L.DT and steps < E.MAX_STEPS_PER_FRAME and not run.dead do
            L.Step(run, self.held)
            self.acc, steps = self.acc - L.DT, steps + 1
        end
        if steps == E.MAX_STEPS_PER_FRAME then self.acc = math.min(self.acc, L.DT) end
        self:_FlightSounds(run, dt)
        for _, e in ipairs(run.events) do
            if e.kind == "mult" then self:_MultSound(run, e.value)
            elseif E.SOUNDS[e.kind] then Sound(e.kind) end
            if R() then R():OnEvent(e) end
        end
        run.events = {}
    end
    if R() then R():Tick(run, run.dead and 1 or self.acc / L.DT, dt) end
    if run.dead then self:_Finish() end
end

--- Ergebnis sichern und buchen; genau einmal je Flug. Dev-Flüge (Startzone) zählen nicht.
function E:_Book()
    local runId = self.runId
    self.runId = nil
    if not runId or self.run.devTouched then return nil end
    local S, data = A.ZD_Settings, Lg().ResultData(self.run, runId)
    local saved = S:SavePending(data)
    A.Engine:Emit("GAME_RESULT", data)
    if data.processed then S:ClearPending(runId)
    elseif not saved then GH_LogError("ZaralekDive", "Ergebnis weder gebucht noch gesichert") end
    return data
end

function E:_Finish()
    loop:Stop()
    self.state, self.lockUntil = "RESULT", GetTime() + E.RESTART_LOCK
    self.result = self:_Book()
    -- Kurze Flüge prüfen sonst keine Erfolge (Results.lua, rewarded); nur ein echter Absturz zählt, kein Schließen.
    if self.result and self.result.stats.meters <= Lg().EARLY_M then          -- ganze Meter wie in der Anzeige
        A.AchievementManager:Trigger("ZD_EARLY", { gameId = GAME_ID, zdEarlyCrash = true })
    end
    if R() then R():OnFinished(self.run, self.result) end
end

--- Zurück zum Startbild. Ein laufender Flug endet hier, seine Punkte zählen.
function E:StopGame()
    loop:Stop()
    self:_StopWind()
    if self.state == "FLYING" then
        self.state = "RESULT"
        self:_Book()
    end
    if self._sessionId then
        A.Lifecycle:EndGame(GAME_ID, self._sessionId)
        self._sessionId = nil
    end
    self.run, self.runId, self.result, self.state, self.held, self.waiting = nil, nil, nil, "IDLE", false, false
    return true
end

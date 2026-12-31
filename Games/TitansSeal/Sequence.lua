local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Sequence.lua
-- Animationssteuerung von Titan's Seal (docs/GDD/TitansSeal/04_Renderer_Vertrag.md §6, §8).
-- Ein GameLoop für Abläufe (ArcadiaNexus_TS_SeqLoop), einer für die Umgebung (ArcadiaNexus_TS_AmbientLoop), einer für
-- Dauereffekte (ArcadiaNexus_TS_FxLoop, Flipbook an gesperrten Runen, Schritt 7).
-- Jede Animation ist eine Liste von Spuren { t0, dur, fn(p) }; die Pose ist eine reine Funktion der verstrichenen
-- Zeit t, damit Abbruch, Fertigstellen und Wiederholung deterministisch sind. Jeder Tick prüft Generation,
-- Sichtbarkeit und Sitzung; sonst endet der Ablauf ohne Seiteneffekt. Abläufe spielen keine Sounds (die Engine
-- spielt sie sofort beim Ereignis, nie verspätet).

local Seq = { gen = 0, t = 0 }
ArcadiaNexus.TS_Sequence = Seq

local function CFG() return ArcadiaNexus.TS_Renderer.CFG end

-- ============================================================
-- Reine Pose-Funktionen
-- ============================================================
function Seq.Clamp01(p)
    if p < 0 then return 0 elseif p > 1 then return 1 end
    return p
end

function Seq.EaseOutCubic(p)
    p = Seq.Clamp01(p)
    local q = 1 - p
    return 1 - q * q * q
end

function Seq.EaseInOutCubic(p)
    p = Seq.Clamp01(p)
    if p < 0.5 then return 4 * p * p * p end
    local q = -2 * p + 2
    return 1 - q * q * q / 2
end

--- Fortschritt einer Spur zur Zeit t (0 vor dem Start, 1 nach dem Ende).
function Seq.Progress(t, t0, dur)
    if dur <= 0 then return t >= t0 and 1 or 0 end
    return Seq.Clamp01((t - t0) / dur)
end

--- Bolzenradius (G) beim Lösen (04 §6.3): ease-out cubic bis Ziel + Überschwinger in 75 % der Zeit,
--- dann zurück auf das Ziel. p = 1 liefert exakt r1.
function Seq.BoltRadius(p, r0, r1, overshoot)
    p = Seq.Clamp01(p)
    if p < 0.75 then return r0 + (r1 + overshoot - r0) * Seq.EaseOutCubic(p / 0.75) end
    return r1 + overshoot * (1 - Seq.EaseInOutCubic((p - 0.75) / 0.25))
end

--- Rune setzen (04 §6.2): Alpha 0→1, Größe 1,25→1,0.
function Seq.PlacePose(p)
    p = Seq.Clamp01(p)
    return p, 1.25 - 0.25 * p
end

--- Umgebung in Ruhe (04 §6.1): Kern-Glanz und Adern pulsieren phasenversetzt.
function Seq.AmbientPose(t)
    local C = CFG()
    local core = C.core_pulse_min + (C.core_pulse_max - C.core_pulse_min) * (0.5 + 0.5 * math.sin(2 * math.pi * t / C.core_pulse_period))
    local veins = C.veins_alpha_min + (C.veins_alpha_max - C.veins_alpha_min) * (0.5 + 0.5 * math.sin(2 * math.pi * t / 5 + math.pi / 2))
    return core, veins
end

function Seq.EaseInOutSine(p)
    p = Seq.Clamp01(p)
    return (1 - math.cos(math.pi * p)) / 2
end

--- Zeitplan der Ringdrehung (04 §6.4 S1–S3): Anlauf quadratisch auf ω_max, Volllauf, linearer Auslauf.
--- Der Auslauf d ∈ [spin_settle_min, spin_settle_max] wird so gewählt, dass der Gesamtwinkel ganze Umdrehungen
--- ergibt (spin_land_full_turn); gibt es keine, gilt spin_settle_min. Liefert { up, hold, settle, omega, total }.
function Seq.SpinPlan()
    local C = CFG()
    local omega = C.spin_max_turns * 2 * math.pi
    local base = omega * (C.spin_up / 3 + C.spin_hold)   -- Winkel aus Anlauf und Volllauf
    local settle = C.spin_settle_min
    if C.spin_land_full_turn then
        local k = math.ceil((base + omega * C.spin_settle_min / 2) / (2 * math.pi) - 1e-9)
        local d = (2 * math.pi * k - base) * 2 / omega
        if d >= C.spin_settle_min - 1e-9 and d <= C.spin_settle_max + 1e-9 then settle = d end
    end
    return { up = C.spin_up, hold = C.spin_hold, settle = settle, omega = omega,
        total = base + omega * settle / 2 }
end

--- Drehwinkel θ (Betrag, Bogenmaß) zur Zeit t seit Anlauf; reine Funktion von t.
function Seq.SpinAngle(plan, t)
    local up, hold, settle, w = plan.up, plan.hold, plan.settle, plan.omega
    if t <= 0 then return 0 end
    if t < up then return w * t * t * t / (3 * up * up) end
    local a1 = w * up / 3
    if t < up + hold then return a1 + w * (t - up) end
    local a2 = a1 + w * hold
    local u = math.min(t - up - hold, settle)
    return a2 + w * u - w * u * u / (2 * settle)
end

--- Glanz an und aus (Auswertung): 0 → 1 → 0, Sinusbogen.
function Seq.GlowPulse(p)
    p = Seq.Clamp01(p)
    return math.sin(math.pi * p)
end

--- Funke (star4): schnell hell, dann ausklingend; Flugweite 0…1 (ease-out), Größe 1 → 0,5.
function Seq.SparkPose(p)
    p = Seq.Clamp01(p)
    local alpha = p < 0.2 and p / 0.2 or 1 - (p - 0.2) / 0.8
    return alpha, Seq.EaseOutCubic(p), 1 - 0.5 * p
end

--- Raster eines Flipbook-Atlas aus seiner Größe: die Teilung rows × cols = frames, deren Frames am ehesten
--- quadratisch sind. Liefert rows, cols.
function Seq.FlipbookGrid(w, h, frames)
    local bestR, bestC, bestErr = 1, frames, math.huge
    for cols = 1, frames do
        if frames % cols == 0 then
            local rows = frames / cols
            local err = math.abs(math.log((w / cols) / (h / rows)))
            if err < bestErr - 1e-9 then bestR, bestC, bestErr = rows, cols, err end
        end
    end
    return bestR, bestC
end

--- Texturkoordinaten des Frames idx (0-basiert, zeilenweise von links oben) innerhalb des Atlas-Ausschnitts.
--- info = { leftTexCoord, rightTexCoord, topTexCoord, bottomTexCoord }. Liefert l, r, t, b.
function Seq.FlipbookCoords(info, rows, cols, idx)
    idx = idx % (rows * cols)
    local col, row = idx % cols, math.floor(idx / cols)
    local l, r, t, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
    local fw, fh = (r - l) / cols, (b - t) / rows
    return l + col * fw, l + (col + 1) * fw, t + row * fh, t + (row + 1) * fh
end

function Seq.AmbientRest()
    local C = CFG()
    return (C.core_pulse_min + C.core_pulse_max) / 2, (C.veins_alpha_min + C.veins_alpha_max) / 2
end

-- ============================================================
-- Ablauf
-- ============================================================
function Seq:Init(frame)
    if self.loop then return end
    self.frame = frame
    self.loop = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_TS_SeqLoop", frame)
    self.ambient = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_TS_AmbientLoop", frame)
    self.fx = ArcadiaNexus.GameLoop.Create("ArcadiaNexus_TS_FxLoop", frame)
end

local function Apply(run, t)
    for _, tr in ipairs(run.tracks) do tr[3](Seq.Progress(t, tr[1], tr[2])) end
end

--- Löst fällige Auslöser aus. Beim Fertigstellen (Überspringen) nur die mit cue[3] = true („auch beim Sprung“),
--- damit ein übersprungener Anlauf-Sound nicht nachträglich kommt.
local function FireCues(run, t, finishing)
    for _, cue in ipairs(run.cues) do
        if not cue.fired and (finishing and cue[3] or (not finishing and cue[1] <= t + 1e-9)) then
            cue.fired = true
            cue[2]()
        end
    end
end

--- Startet einen Ablauf. Ein laufender Ablauf wird vorher fertiggestellt (Endpose, onDone).
--- opts: kind ("place"/"eval"/"win"/"loss"), busy (sperrt Eingaben), isValid() (zusätzliche Prüfung je Tick),
--- cues ({ { t, fn, onFinish } }: einmalige Auslöser wie Sounds aus einem gültigen Tick; onFinish = true löst
--- einen noch offenen Auslöser auch beim Fertigstellen aus),
--- onEnd() (jedes Ende, auch ein Abbruch: laufende Klänge beenden), onDone() (nur nach der Endpose).
function Seq:Run(tracks, opts)
    self:Finish()
    opts = opts or {}
    local total = 0
    for _, tr in ipairs(tracks) do total = math.max(total, tr[1] + tr[2]) end
    self.gen = self.gen + 1
    local gen = self.gen
    local cues = opts.cues or {}
    for _, cue in ipairs(cues) do total = math.max(total, cue[1]) end
    local run = { tracks = tracks, total = total, kind = opts.kind, busy = opts.busy, onDone = opts.onDone, onEnd = opts.onEnd,
        isValid = opts.isValid, cues = cues, gen = gen }
    self.run, self.t = run, 0
    Apply(run, 0)
    FireCues(run, 0)
    if self.run ~= run then return run end
    self.loop:Start(function(dt)
        if self.gen ~= gen or self.run ~= run then return end
        if not (self.frame and self.frame:IsShown()) or (run.isValid and not run.isValid()) then
            self:Cancel()
            return
        end
        self.t = self.t + dt
        FireCues(run, self.t)
        if self.run ~= run then return end
        if self.t >= run.total then self:Finish() else Apply(run, self.t) end
    end)
    return run
end

--- Springt auf die Endpose des laufenden Ablaufs und meldet ihn fertig. Idempotent.
function Seq:Finish()
    local run = self.run
    if not run then return end
    self.run = nil
    self.loop:Stop()
    if run.onEnd then run.onEnd() end
    Apply(run, run.total)
    FireCues(run, run.total, true)
    if run.onDone then run.onDone() end
end

--- Bricht ab ohne Endpose und ohne onDone (Hide, Stop, neue Runde, Idle).
function Seq:Cancel()
    local run = self.run
    self.gen = self.gen + 1
    self.run = nil
    if self.loop then self.loop:Stop() end
    if run and run.onEnd then run.onEnd() end
end

--- Setzt die aktuelle Pose erneut (nach einem Neuzeichnen der Ansicht, z. B. Auswahlwechsel während eines Ablaufs).
function Seq:Reapply()
    if self.run then Apply(self.run, self.t) end
end

function Seq:IsBusy() return self.run ~= nil and self.run.busy == true end
function Seq:Kind() return self.run and self.run.kind end

--- Umgebungsloop; apply(coreAlpha, veinsAlpha). Ohne Bewegung (reduziert/aus) gilt der Mittelwert.
function Seq:StartAmbient(apply, animated)
    self:StopAmbient()
    if not animated then apply(Seq.AmbientRest()); return end
    local t = 0
    apply(Seq.AmbientPose(0))
    self.ambient:Start(function(dt)
        if not (self.frame and self.frame:IsShown()) then self:StopAmbient(); return end
        t = t + dt
        apply(Seq.AmbientPose(t))
    end)
    self.ambientOn = true
end

function Seq:StopAmbient()
    if self.ambient then self.ambient:Stop() end
    self.ambientOn = false
end

--- Dauerschleife für Effekte unabhängig von Abläufen (Flipbook an gesperrten Runen); apply(t).
--- Läuft sie schon, bleibt sie (der Takt springt nicht). Endet bei verborgenem Frame.
function Seq:StartFx(apply)
    if self.fxOn then return end
    local t = 0
    apply(0)
    self.fx:Start(function(dt)
        if not (self.frame and self.frame:IsShown()) then self:StopFx(); return end
        t = t + dt
        apply(t)
    end)
    self.fxOn = true
end

function Seq:StopFx()
    if self.fx then self.fx:Stop() end
    self.fxOn = false
end

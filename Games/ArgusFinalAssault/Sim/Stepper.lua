local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – fester Zeitschritt mit Interpolation (Phase 1a)
    Games/ArgusFinalAssault/Sim/Stepper.lua

    Umsetzungsvertrag §5.1 (korrigiert nach Auftrag 02 §4.3). Reine Logik ohne WoW-API: die Engine gibt die
    UNGEKLEMMTE Frame-Dauer (rawDt) herein und erhält die Zahl der Simulationsschritte und den Interpolationsfaktor.

        - rawDt > longGap (Ladebildschirm, Fenster im Hintergrund, Ruckler > 1 s): Rückgabe event = "gap",
          keine Schritte, Rückstand verworfen; die Engine pausiert (kein automatisches Fortsetzen).
        - sonst: d = min(rawDt, maxFrame); Rückstand acc += d; höchstens maxSteps Schritte.
        - Was nach maxSteps noch ≥ dt übrig ist, wird verworfen (keine Ansammlung von Rückständen) und als
          verlorene Zeit gezählt, ebenso der weggeklemmte Teil rawDt − d. Die Simulation läuft dann langsamer als
          die Echtzeit („Verlangsamung“); der Anteil entscheidet über die Bestenlistenberechtigung (§5.5).
        - alpha = acc / dt liegt garantiert in [0, 1): gezeichnet wird zwischen dem vorletzten und dem letzten
          Simulationszustand, nie darüber hinaus (keine Extrapolation).
        - Reset() (Pause, Fortsetzen, Levelstart): Rückstand 0; der Renderer setzt prev = cur.
]]

local Stepper = {}
ArcadiaNexus.AFA_Stepper = Stepper

local S = {}
S.__index = S

function Stepper.New(opts)
    opts = opts or {}
    local self = setmetatable({
        dt = opts.dt or (1 / 60),
        maxSteps = opts.maxSteps or 4,
        maxFrame = opts.maxFrame or 0.25,
        longGap = opts.longGap or 1.0,
    }, S)
    self:Reset(true)
    return self
end

--- full = true setzt auch die Zähler (Levelstart); sonst nur den Rückstand (Pause/Fortsetzen).
function S:Reset(full)
    self.acc = 0
    if full then
        self.realTime, self.simTime, self.lost, self.gaps, self.cappedFrames = 0, 0, 0, 0, 0
    end
end

--- Rückgabe: steps, alpha, event (nil | "gap").
function S:Frame(rawDt)
    rawDt = tonumber(rawDt) or 0
    if rawDt < 0 then rawDt = 0 end
    if rawDt > self.longGap then
        self.acc = 0
        self.gaps = self.gaps + 1
        return 0, 1, "gap"
    end
    local dt = self.dt
    local d = rawDt
    if d > self.maxFrame then
        self.lost = self.lost + (d - self.maxFrame)
        d = self.maxFrame
    end
    self.realTime = self.realTime + rawDt
    local acc = self.acc + d
    -- kleiner Zuschlag gegen Rundungsfehler (60 × 1/60 soll 60 Schritte ergeben, nicht 59)
    local steps = math.floor(acc / dt + 1e-9)
    if steps > self.maxSteps then
        steps = self.maxSteps
        self.cappedFrames = self.cappedFrames + 1
    end
    acc = acc - steps * dt
    if acc >= dt - 1e-12 then
        local whole = math.floor(acc / dt + 1e-9) * dt
        self.lost = self.lost + whole
        acc = acc - whole
    end
    if acc < 0 then acc = 0 end
    self.acc = acc
    self.simTime = self.simTime + steps * dt
    local alpha = acc / dt
    if alpha >= 1 then alpha = 0.999999 end
    return steps, alpha, nil
end

--- Anteil verlorener Zeit an der Echtzeit (0 … 1).
function S:SlowdownRatio()
    if self.realTime <= 0 then return 0 end
    return self.lost / self.realTime
end

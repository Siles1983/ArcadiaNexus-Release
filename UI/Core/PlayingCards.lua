local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – UI/Core/PlayingCards.lua
-- Gemeinsame Spielkarten (PLAN_REMASTER_8 §2): Bildpfade, Rückseiten, Pool, Fächer, Gleiten und Umdrehen.
-- Nur Anzeige: Der Baustein kennt keine Spiele und keine Regeln. Karten sind Tabellen { suit = "herz", rank = "10" };
-- Bilder 256 × 368 px, Seitenverhältnis 0,70 (64 × 92, 56 × 80, 40 × 57).
--
--   local pool = PC.NewPool("Spiel.Karten")
--   local f = pool:Acquire(); PC.SetFace(f, card) / PC.SetBack(f, "neutral")
--   PC.Put(f, parent, x, y, w, h)                      sofort hinlegen (Ecke oben links, y nach unten)
--   PC.Glide(f, x, y, w, h, dauer, onDone)             von der jetzigen Lage dorthin; ersetzt ein laufendes Gleiten
--   PC.Flip(f, dauer, swap, onDone)                    schmal werden, swap() wechselt das Bild, breit werden
--   PC.Finish(f)                                       offene Bewegung sofort ans Ziel (swap und onDone laufen noch)
--   PC.Stop(f)                                         offene Bewegung verwerfen, ohne swap und onDone
-- Eigene Frames eines Spiels (Knöpfe, Ziehen) werden mit PC.Attach(frame) zur Karte.

local UI = ArcadiaNexus.UI
local SHARED = "Interface\\AddOns\\ArcadiaNexus\\Shared\\"

local PC = {}
UI.PlayingCards = PC

PC.BACK_PREFIX = SHARED .. "CardBacks\\card_back_"
PC.THEMES = { "neutral", "alliance", "horde" }

local BACKS = {}
for _, key in ipairs(PC.THEMES) do BACKS[key] = PC.BACK_PREFIX .. key end
-- Ränge in den Dateinamen: Bube heißt dort b, die übrigen Bilder und Zahlen wie der Rang.
local RANK_FILE = { J = "b", Q = "q", K = "k", A = "a" }

function PC.FacePath(card)
    return SHARED .. "Cards\\" .. card.suit .. "\\" .. card.suit .. "_" .. (RANK_FILE[card.rank] or card.rank)
end

function PC.BackPath(theme)
    return BACKS[theme] or BACKS.neutral
end

--- Abstand von Karte zu Karte: `step`, solange `count` Karten in `maxW` passen, sonst enger.
function PC.FanStep(count, cardW, step, maxW)
    if count < 2 then return step end
    return math.min(step, (maxW - cardW) / (count - 1))
end

--- Linke Kante der Karte `index` in einem Fächer, der mittig in einem Bereich ab `x` mit der Breite `maxW` liegt.
function PC.FanX(index, count, x, maxW, cardW, step)
    local s = PC.FanStep(count, cardW, step, maxW)
    return x + (maxW - cardW - (count - 1) * s) / 2 + (index - 1) * s
end

--- Macht einen Frame zur Karte: `frame._tex` zeigt das Bild und wird beim Umdrehen schmal.
function PC.Attach(frame)
    if not frame._tex then
        frame._tex = frame:CreateTexture(nil, "ARTWORK")
        frame._tex:SetPoint("CENTER", frame, "CENTER", 0, 0)
    end
    return frame
end

function PC.SetFace(frame, card) frame._tex:SetTexture(PC.FacePath(card)) end
function PC.SetBack(frame, theme) frame._tex:SetTexture(PC.BackPath(theme)) end

local function Draw(f)
    f:SetSize(f._w, f._h)
    f._tex:SetSize(math.max(1, f._w * (f._narrow or 1)), f._h)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", f._on, "TOPLEFT", f._x, -f._y)
end

local function Move(f, u)
    local g = f._glide
    local k = u * (2 - u)                       -- schnell los, sanft ankommen
    f._x, f._y = g.x0 + (g.x - g.x0) * k, g.y0 + (g.y - g.y0) * k
    f._w, f._h = g.w0 + (g.w - g.w0) * k, g.h0 + (g.h - g.h0) * k
end

local function EndGlide(f)
    local g = f._glide
    f._x, f._y, f._w, f._h, f._glide = g.x, g.y, g.w, g.h, nil
    Draw(f)
    if g.onDone then g.onDone(f) end
end

local function EndFlip(f)
    local p = f._flip
    f._flip, f._narrow = nil, nil
    if p.swap then p.swap(f) end
    Draw(f)
    if p.onDone then p.onDone(f) end
end

local function Tick(dt, f)
    local g, p = f._glide, f._flip
    if g then
        g.t = g.t + dt
        if g.t < g.dur then Move(f, g.t / g.dur) end
    end
    if p then
        p.t = p.t + dt
        local u = p.t / p.dur
        if u >= 0.5 and p.swap then
            local swap = p.swap
            p.swap = nil; swap(f)
        end
        f._narrow = math.abs(math.cos(math.min(1, u) * math.pi))
    end
    Draw(f)
    if g and f._glide == g and g.t >= g.dur then EndGlide(f) end
    if p and f._flip == p and p.t >= p.dur then EndFlip(f) end
    if not f._glide and not f._flip then return false end
end

local function Run(f) ArcadiaNexus.GameLoop.Animate(f, Tick) end

--- Verwirft offene Bewegungen; die Karte bleibt liegen, wo sie gerade ist.
function PC.Stop(f)
    f._glide, f._flip, f._narrow = nil, nil, nil
    ArcadiaNexus.GameLoop.StopAnimation(f)
    if f._on then Draw(f) end
end

--- Setzt offene Bewegungen sofort ans Ziel.
function PC.Finish(f)
    ArcadiaNexus.GameLoop.StopAnimation(f)
    if f._glide then EndGlide(f) end
    if f._flip then EndFlip(f) end
end

function PC.IsMoving(f) return f._glide ~= nil or f._flip ~= nil end

function PC.Put(f, parent, x, y, w, h)
    PC.Stop(f)
    if f:GetParent() ~= parent then f:SetParent(parent) end
    f._on, f._x, f._y, f._w, f._h = parent, x, y, w, h
    Draw(f)
end

--- Die Karte muss schon liegen (PC.Put). Ein laufendes Umdrehen geht dabei weiter.
function PC.Glide(f, x, y, w, h, dur, onDone)
    f._glide = { x0 = f._x, y0 = f._y, w0 = f._w, h0 = f._h, x = x, y = y, w = w, h = h, t = 0, dur = dur, onDone = onDone }
    Run(f)
end

--- swap(frame) wechselt das Bild, wenn die Karte auf der Kante steht. Ein laufendes Umdrehen wird vorher beendet.
function PC.Flip(f, dur, swap, onDone)
    if f._flip then EndFlip(f) end
    f._flip = { t = 0, dur = dur, swap = swap, onDone = onDone }
    Run(f)
end

function PC.NewPool(name)
    return UI.FramePool.New({
        name = name,
        create = function(poolParent)
            local f = PC.Attach(CreateFrame("Frame", nil, poolParent))
            f._home = poolParent
            f:Hide()
            return f
        end,
        onRelease = function(f)
            f._on = nil
            PC.Stop(f)
            f:Hide(); f:ClearAllPoints(); f:SetAlpha(1)
            f._card = nil
            f._tex:SetTexture(nil); f._tex:SetVertexColor(1, 1, 1, 1)
            f:SetParent(f._home)
        end,
    })
end

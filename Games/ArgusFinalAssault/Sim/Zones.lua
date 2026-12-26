local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Warnzonen (Phase 6.5, E-6-4)
    Games/ArgusFinalAssault/Sim/Zones.lua

    Eine Warnzone ist eine Fläche (Kreis r oder Rechteck w × h, Mittelpunkt x, y), die nach einer Vorwarnung genau
    einmal einschlägt. Vorwarnung ≥ Reaktionsfenster der Schwierigkeit (Aufrufer: max(telegraph, f.react)).
    Einschlag: liegt die Spieler-Hitbox (R.hitboxR) in der Fläche, zählt ein Treffer nach den bestehenden Regeln
    (Pl.TakeHit: Schild zuerst, nie während Unverwundbarkeit). Danach bleibt die Zone `linger` s nur zur Anzeige.
    Kein Streifer, keine Deckung durch Hindernisse. Phasenwechsel und Bossende räumen offene Zonen (Druckring, wie
    Projektile); die Lichtwelle räumt sie nicht.
    Nutzer: Hulgraths Hammerschläge (6.5); Mörser als Zeitachsen-Gefahr hazard (8.1, E-8-1, mit Herkunft source).
]]

local Zn = {}
ArcadiaNexus.AFA_Zones = Zn

Zn.LINGER = 0.35                     -- Anzeige nach dem Einschlag (s), ohne Wirkung

local function Make() return {} end
local function Reset(z)
    z.x, z.y, z.r, z.w, z.h = 0, 0, 0, 0, 0
    z.rect = false
    z.t, z.warn, z.damage = 0, 0, 1
    z.struck, z.hit = false, false
    z.seq = 0
    z.source = false
end

function Zn.NewPool(capacity)
    return ArcadiaNexus.AFA_Pool.New(capacity, Make, Reset)
end

--- Zone anlegen. o = { x, y, r } (Kreis) oder { x, y, w, h } (Rechteck), warn (s, > 0), damage (Standard 1),
--- source (Herkunft des Treffers, z. B. "mortar", 8.1; Standard false).
--- Rückgabe: Zone oder nil (Pool voll).
function Zn.Spawn(pool, o)
    local z = pool:Acquire()
    if not z then return nil end
    z.x, z.y = o.x, o.y
    if o.w then
        z.rect, z.w, z.h = true, o.w, o.h or o.w
    else
        z.r = o.r or 0
    end
    z.warn = o.warn > 0 and o.warn or 0.01
    z.damage = o.damage or 1
    z.source = o.source or false
    pool.seq = (pool.seq or 0) + 1
    z.seq = pool.seq
    return z
end

--- Liegt der Punkt (px, py) mit Radius hr in der Zone?
function Zn.Contains(z, px, py, hr)
    local dx, dy = px - z.x, py - z.y
    if z.rect then
        return math.abs(dx) <= z.w / 2 + hr and math.abs(dy) <= z.h / 2 + hr
    end
    local rr = z.r + hr
    return dx * dx + dy * dy <= rr * rr
end

--- Einen Schritt. onStrike(z, inside) beim Einschlag (genau einmal je Zone).
function Zn.Step(pool, dt, px, py, hr, onStrike)
    local i = pool.n
    while i >= 1 do
        local z = pool.active[i]
        z.t = z.t + dt
        if not z.struck and z.t >= z.warn - 1e-9 then
            z.struck = true
            z.hit = Zn.Contains(z, px, py, hr)
            onStrike(z, z.hit)
        end
        if z.struck and z.t >= z.warn + Zn.LINGER then pool:ReleaseAt(i) end
        i = i - 1
    end
end

--- Alle Zonen räumen (Druckring). Rückgabe: Anzahl.
function Zn.Clear(pool)
    local n = pool.n
    for i = n, 1, -1 do pool:ReleaseAt(i) end
    return n
end

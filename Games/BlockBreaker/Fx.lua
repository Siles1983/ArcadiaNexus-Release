-- BlockBreaker – FX-Hilfen ohne UI.
-- Trail-Länge, Shard-/Popup-TTL. Renderer zeichnet.

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BB_Fx = {}
local Fx = ArcadiaNexus.BB_Fx

Fx.TRAIL_MAX       = 8
Fx.TRAIL_MAX_FAST  = 10
Fx.TRAIL_MAX_SLOW  = 4
Fx.TRAIL_MAX_EXTRA = 5
Fx.SHARD_TTL       = 0.32
Fx.POP_TTL         = 0.55
Fx.COMBO_FLASH_TTL = 0.85
Fx.PADDLE_SQUASH   = 0.12
Fx.EDGE_FLASH_TTL  = 0.28
Fx.ENDGAME_BLOCKS  = 5
Fx.CLEAR_BURST     = 16

Fx.SPRITE_TTL      = 0.38
Fx.LAMP            = { 1.00, 0.80, 0.42 }     -- Licht der Grubenlampe: Ballspur, Bandentreffer, Abschluss

-- Kristallfarben der Reihen von oben, danach von vorn (rot, orange, gelb, grün, blau, violett)
Fx.ROW_RGB = {
    { 0.98, 0.32, 0.33 },
    { 1.00, 0.61, 0.21 },
    { 1.00, 0.86, 0.26 },
    { 0.38, 0.81, 0.33 },
    { 0.28, 0.65, 0.97 },
    { 0.61, 0.42, 0.91 },
}

Fx.PU_RGB = {
    lives     = { 1.00, 0.35, 0.40 },
    score250  = { 1.00, 0.82, 0.25 },
    score500  = { 1.00, 0.70, 0.15 },
    big       = { 0.35, 0.80, 1.00 },
    bullet    = { 0.70, 0.85, 1.00 },
    fast      = { 1.00, 0.50, 0.15 },
    slow      = { 0.40, 0.90, 0.40 },
    small     = { 1.00, 0.25, 0.25 },
    strength  = { 1.00, 0.85, 0.10 },
}

function Fx.PURGB(puType)
    local c = Fx.PU_RGB[puType] or Fx.LAMP
    return c[1], c[2], c[3]
end

function Fx.RowRGB(row)
    local c = Fx.ROW_RGB[(row - 1) % #Fx.ROW_RGB + 1]
    return c[1], c[2], c[3]
end

function Fx.TrailMax(gs, isExtra)
    if isExtra then return Fx.TRAIL_MAX_EXTRA end
    if gs and gs.fastTimer and gs.fastTimer > 0 then return Fx.TRAIL_MAX_FAST end
    if gs and gs.slowTimer and gs.slowTimer > 0 then return Fx.TRAIL_MAX_SLOW end
    return Fx.TRAIL_MAX
end

function Fx.PushTrail(trail, x, y, maxN)
    trail = trail or {}
    maxN = maxN or Fx.TRAIL_MAX
    trail[#trail + 1] = { x = x, y = y }
    while #trail > maxN do
        table.remove(trail, 1)
    end
    return trail
end

function Fx.TickList(list, dt)
    if not list then return end
    local w = 1
    for i = 1, #list do
        local e = list[i]
        e.t = (e.t or 0) - dt
        if e.vx then e.x = (e.x or 0) + e.vx * dt end
        if e.vy then e.y = (e.y or 0) + e.vy * dt end
        if e.t > 0 then
            list[w] = e
            w = w + 1
        end
    end
    for i = w, #list do
        list[i] = nil
    end
end

function Fx.Popup(x, y, text, r, g, b)
    return {
        x = x, y = y, text = text,
        r = r or 1, g = g or 0.85, b = b or 0.4,
        t = Fx.POP_TTL, vy = -48,
    }
end

function Fx.Shard(x, y, r, g, b)
    local ang = math.random() * math.pi * 2
    local spd = 70 + math.random() * 110
    return {
        x = x, y = y,
        vx = math.cos(ang) * spd,
        vy = math.sin(ang) * spd,
        r = r, g = g, b = b,
        t = Fx.SHARD_TTL,
        size = 9 + math.random(6),
        rot = ang, spin = (math.random() - 0.5) * 14,
    }
end

--- t läuft ab; solange t über SPRITE_TTL liegt, wartet das Bild noch (Welle einer Sprengung).
function Fx.Sprite(art, x, y, size, r, g, b, wait)
    return { art = art, x = x, y = y, size = size, r = r, g = g, b = b, t = Fx.SPRITE_TTL + (wait or 0) }
end

-- ArcadiaNexus – Games/Starweaver/Config.lua
-- Einzige Quelle für Zahlen und Pfade von Starweaver (GDD docs/GDD/Starweaver/Starweaver_GDD.md, PLAN_STARWEAVER).
-- Logic, Engine und Renderer lesen nur von hier. Layoutwerte passt später der Layout-Editor im Dev-Addon an.

local ArcadiaNexus = _G.ArcadiaNexus

local CFG = {}
ArcadiaNexus.SW_Config = CFG

CFG.GAME_ID = "STARWEAVER"
-- Modi (GDD 2): Kampagne (100 feste Level) und Chaos (Zufallslevel).
CFG.MODES = { "CAMPAIGN", "CHAOS" }
-- Schwierigkeit nur im Chaos-Modus (GDD 7.3). Intern easy/normal/hard wie im übrigen Addon (Bestenlisten,
-- Challenges); angezeigt als Leicht/Mittel/Schwer (GDD: Easy/Medium/Hard).
CFG.DIFFICULTIES = { "EASY", "NORMAL", "HARD" }
CFG.SAVE_VERSION = 3       -- Spielstandformat: 3 = Kampagnenfortschritt + ein laufendes Rätsel (Schritt 4)

-- ============================================================
-- Spielregeln in Feldeinheiten (0..1000, Spielfeld quadratisch). Gleiche Werte wie die Python-Referenz
-- _tools/starweaver_core.py; die Tests vergleichen beide (PLAN_STARWEAVER Schritt 2).
-- ============================================================
CFG.geo = {
    FIELD      = 1000,
    NODE_R     = 52,    -- Knotenradius (48-px-Knoten bei 460-px-Feld)
    MARGIN     = 56,    -- Knotenmitte bleibt so weit vom Rand weg (Clamp)
    NODE_GAP   = 104,   -- Mindestabstand zweier Knotenmitten; näher = Überlappung, Rücksprung (GDD 4.2)
    NODE_CLEAR = 30,    -- Knoten näher als das an einer fremden Linie = Konflikt (GDD 4.1, 14 px)
    TARGET_GAP = 150,   -- Mindestabstand im Zielzustand (Lesbarkeit)
    MOVE_MIN   = 13,    -- kürzester Weg, der als Zug zählt (GDD 4.3, 6 px)
}
-- Pflichtzüge (Untergrenze) je Knotenzahl und Chaos-Stufen {Knoten min, max, Kanten min, max} (GDD 3.4, Bericht).
CFG.LB_MIN = { [6] = 2, [7] = 2, [8] = 2, [9] = 2, [10] = 3, [11] = 3, [12] = 3, [13] = 3, [14] = 4, [15] = 4,
    [16] = 5, [17] = 5, [18] = 5, [19] = 6, [20] = 6 }
CFG.CHAOS = { EASY = { 6, 8, 8, 10 }, NORMAL = { 10, 13, 13, 16 }, HARD = { 16, 20, 20, 26 } }
-- Sterne (GDD 3.3): ★★★ ≤ ⌈Par·1,2⌉, ★★ ≤ ⌈Par·1,6⌉ – als Zehntel, damit ganzzahlig gerechnet wird.
CFG.STARS = { three = 12, two = 16 }

-- ============================================================
-- Layout (Pixel im Design-Canvas; Offsets CENTER → CENTER zum Elternrahmen)
-- ============================================================
CFG.layout = {
    design_w     = 600,
    design_h     = 498,
    -- Fenster = Öffnung des Rahmens. Darin links das quadratische Feld, rechts gemalte Tafel und Sternenweberin.
    win_w        = 560,
    win_h        = 436,
    win_ofs_x    = 0,
    win_ofs_y    = -5,
    border_w     = 620,
    border_h     = 514,
    border_ofs_x = 0,
    border_ofs_y = 5,
    head_y       = 235,     -- Mitte der Kopfzeile, ab Mitte der Leinwand
    -- Die Lagen ab hier gelten ab Mitte des Fensters.
    field_w      = 420,
    field_h      = 420,
    field_ofs_x  = -64,
    field_ofs_y  = 0,
    hud_w        = 108,     -- Schrift auf der Tafel, die im Himmelsbild gemalt ist
    hud_h        = 90,
    hud_ofs_x    = 216,
    hud_ofs_y    = 150,
    weaver_w     = 130,
    weaver_h     = 130,
    weaver_ofs_x = 214,
    weaver_ofs_y = -46,     -- Füße stehen auf der Steinstufe
    logo_w       = 320,
    logo_h       = 320,
    dd_w         = 120,
    btn_w        = 144,
    btn_h        = 32,
    -- Brett: Stern (Bild samt Schein; der Stern selbst passt zu geo.NODE_R), Fadenbild 16 px hoch mit 4 px Faden darin.
    node_px      = 44,
    line_w       = 16,
    line_tile    = 128,     -- so viele px lang ist eine Wiederholung des Fadenbilds
    glow_w       = 16,
    glow_alpha   = 0.35,
    solve_fade   = 0.4,     -- Linien werden in dieser Zeit gold (GDD 8)
    solve_hold   = 0.4,     -- danach bleibt das gelöste Rätsel so lange stehen, erst dann kommt der Dialog
}

-- Bewegung (docs/GDD/Starweaver/01_GDD.md §6)
CFG.fx = {
    drag_scale   = 1.1,     -- gezogener Stern
    pulse        = 0.15,    -- alle Sterne einmal beim Lösen
    flicker_hz   = 1.5,     -- kreuzende Fäden: ruhig, je Faden versetzt (kein schnelles Blinken)
    flicker_min  = 0.7,
    spark_px     = 16,      -- Funkenspur des gezogenen Sterns
    spark_every  = 0.08,
    spark_life   = 0.4,
    ring         = 8,       -- Funken beim Ablegen
    ring_px      = 14,
    ring_from    = 14,      -- Radius in px
    ring_to      = 32,
    ring_life    = 0.25,
    shake_px     = 2,       -- Rücksprung
    shake_time   = 0.3,
    startle_time = 1.2,
    breath       = 0.015,
    breath_time  = 3.4,
}

-- Sternbild-Reveal (GDD 8, Sekunden ab dem Lösen): Linien gold, Sterne gleiten auf die echten Koordinaten,
-- Zusatzlinien (E-SW11) blenden aus, Figurlinien werden weiß-blau, Name (Kopfzeile), Figur, Sternenstaub, Lore,
-- dann das Ergebnis. Ein Klick oder eine Taste überspringt (Siles, 2026-12-23).
CFG.reveal = {
    gold        = 0.4,   -- Linien → Gold
    glideFrom   = 0.4,   -- Sterne gleiten ab …
    glideTo     = 1.0,   -- … bis
    nameAt      = 0.6,
    loreAt      = 0.8,
    figureAt    = 0.8,
    figureFade  = 0.6,
    figureAlpha = 0.8,
    shimmerAt   = 0.8,
    shimmerLen  = 1.6,
    resultAt    = 5.0,
    fade        = 0.3,   -- Einblenden von Name und Lore
}

-- Gamepad/Tastatur (GDD 6.2, Schritt 7): aufgenommener Stern bewegt sich mit diesem Tempo (Feldeinheiten je Sekunde),
-- nach `fastAfter` Sekunden Halten schneller. Auswahl springt zum nächsten Stern in Richtung (Querabweichung zählt
-- `cross`-fach, wie die Strahl-Navigation der Fokus-Steuerung).
CFG.pad = { speed = 280, fastSpeed = 650, fastAfter = 0.45, cross = 2.5 }

-- Linienfarben (GDD 7.2)
CFG.colors = {
    free    = { 0.30, 0.60, 1.00 },
    bad     = { 1.00, 0.20, 0.20 },
    solved  = { 1.00, 0.82, 0.00 },
    figure  = { 0.70, 0.85, 1.00 },
}

-- Platzhalter-Sounds (eingebaute SoundKits), ersetzbar.
CFG.sounds = {
    drop    = 856,
    blocked = 847,
    solved  = 888,
}

-- Gemalte Bilder (docs/GDD/Starweaver/bau_effekte.py).
local MEDIA = "Interface\\AddOns\\ArcadiaNexus\\Games\\Starweaver\\assets\\"
CFG.media = {
    bg     = MEDIA .. "sw_sky",
    border = MEDIA .. "sw_frame",
    logo   = MEDIA .. "logo\\logo_starweaver",
    node   = {
        default  = MEDIA .. "sw_star",
        hover    = MEDIA .. "sw_star_hover",
        dragging = MEDIA .. "sw_star_drag",
        solved   = MEDIA .. "sw_star_solved",
    },
    thread = { smooth = MEDIA .. "sw_thread", frayed = MEDIA .. "sw_thread_frayed", glow = MEDIA .. "sw_thread_glow" },
    weaver = { muse = MEDIA .. "sw_weaver_muse", glow = MEDIA .. "sw_weaver_glow", startle = MEDIA .. "sw_weaver_startle" },
    spark    = MEDIA .. "sw_fx_spark",
    stardust = MEDIA .. "sw_fx_stardust",
    -- Gemalte Figuren zu den Sternbildern (Catalog.lua). Jedes Bild deckt genau das Feld ab. Ohne Eintrag erscheint keine Figur.
    figures  = {
        CASSIOPEIA = MEDIA .. "sw_const_cassiopeia",
        GREATBEAR  = MEDIA .. "sw_const_greatbear",
        TURALYON   = MEDIA .. "sw_const_turalyon",
        ORION      = MEDIA .. "sw_const_orion",
        STAFF      = MEDIA .. "sw_const_staff",
        CYGNUS     = MEDIA .. "sw_const_cygnus",
        TOME       = MEDIA .. "sw_const_tome",
        SCORPIUS   = MEDIA .. "sw_const_scorpius",
        SEER       = MEDIA .. "sw_const_seer",
        YSERA      = MEDIA .. "sw_const_ysera",
    },
}

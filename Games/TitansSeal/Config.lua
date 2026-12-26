local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Config.lua
-- Renderer-CFG von Titan's Seal (docs/GDD/TitansSeal/04_Renderer_Vertrag.md §10), erreichbar als
-- ArcadiaNexus.TS_Renderer.CFG. Alle Werte justierbar ohne Logikänderung. Einheiten: D = Canvas-Einheiten
-- (Versätze relativ zum Eltern-CENTER, positiv = rechts/oben), G = Pixel des 1024²-Tor-Canvas (04 §1/§2).
-- Augenanker aus docs/GDD/TitansSeal/assets/asset_manifest.json (sceneAnchors, W 1440×1008 → D).

local R = ArcadiaNexus.TS_Renderer or {}
ArcadiaNexus.TS_Renderer = R

local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\TitansSeal\\assets\\"
local SCENE = ASSETS .. "scene\\"

-- W-Punkt der Szenen-Arbeitsfläche (1440×1008) → D relativ zur Szenenmitte (04 §1).
local function W2D(x, y, sceneW)
    local w = sceneW / 1440
    return (x - 720) * w, (504 - y) * w
end
local EYE_L_X, EYE_L_Y = W2D(142, 300, 600)
local EYE_R_X, EYE_R_Y = W2D(1298, 300, 600)

R.CFG = {
    -- Viewport
    design_w = 600, design_h = 580,
    -- Szene (Clip, zoombar ab Schritt 4)
    scene_w = 600, scene_h = 420, scene_ofs_x = 0, scene_ofs_y = 20,
    -- Trio
    bg_w = 600, bg_h = 420, bg_ofs_x = 0, bg_ofs_y = 0, bg_alpha = 1,
    border_w = 711, border_h = 498, border_ofs_x = 0, border_ofs_y = 0, border_alpha = 1,
    logo_w = 300, logo_h = 300, logo_ofs_x = 0, logo_ofs_y = 0, logo_alpha = 1,
    -- Adern/Augen (Pulsieren ab Schritt 4; statisch Mittelwert)
    veins_alpha_min = 0.15, veins_alpha_max = 0.3, veins_alpha_open = 1,
    eye_size = 40, eye_l_x = -238, eye_l_y = EYE_L_Y, eye_r_x = EYE_R_X, eye_r_y = EYE_R_Y, eye_alpha_open = 1,
    -- Tor
    gate_size = 360, gate_ofs_x = 0, gate_ofs_y = 20, gate_alpha = 1,
    -- Geometrie (G)
    r_frame_out = 500, r_frame_in = 432, r_ring_out = 440, r_ring_in = 340, r_rune = 390, r_plate = 344,
    r_core = 96, r_inner = 360,
    -- Fassungen/Runen (G)
    socket_size = 88, socket_tex = 128, rune_size = 64, rune_rotate_with_ring = false,
    rune_tint = { 1, 1, 1 }, rune_desaturate = true, ghost_alpha = 0.4, select_pulse = 1.2,
    mark_size = 40,          -- G, Formmarke unten rechts an der Fassung
    -- Zustandsfarben (Vertex-Farben für die weißen Formen aus ts_socket_states/ts_marks)
    color_green = { 0.25, 0.85, 0.35 }, color_yellow = { 1.00, 0.80, 0.15 }, color_red = { 0.90, 0.22, 0.20 },
    color_select = { 1, 1, 1 }, color_reveal = { 1, 1, 1 },
    -- Bolzen (G)
    bolt_size = 256, bolt_r_locked = 350, bolt_r_open = 414, bolt_overshoot = 4, bolt_time = 0.28,
    -- Platte/Kern
    plate_slide = 368, plate_time = 0.9, core_size = 256, core_glow_size = 512,
    core_pulse_min = 0.55, core_pulse_max = 0.8, core_pulse_period = 3.2, core_flash = 0.2,
    core_flash_scale = 1.3,  -- Kern skaliert in S4 auf diesen Faktor und blendet aus
    inner_glow_size = 720,   -- G, Kammer-Glanz (ts_core_glow, ADD) über der ganzen Kammer, blendet in S5 ein
    -- Rotation, Zoom, Auswertung, Effekte, Reduziert (04 §6.4–6.5, Schritt 5)
    spin_up = 1.2, spin_hold = 0.35, spin_max_turns = 3, spin_settle_min = 0.35, spin_settle_max = 0.9,
    spin_land_full_turn = true, spin_dir = -1,
    zoom_scale = 1.8, zoom_time = 1.1, hold_time = 0.3, hud_fade = 0.2,
    eval_stagger = 0.1, eval_mark = 0.18, place_time = 0.12,
    ambient_enabled = true, sparks_enabled = true, spark_size = 24, flash_alpha = 0.5,
    reduced_fade = 0.3, reduced_hold = 0.6, loss_hold = 0.5, loss_wait = 0.3, reveal_time = 0.4,
    flash_time = 0.4,        -- Aufblinken leerer Fassungen bei unvollständiger Eingabe
    -- Client-Effekte (Schritt 7; Pfade/Atlanten geprüft in wow-ui-textures/wow-ui-source, 06 Schritt 7)
    glow_size = 176,         -- G, Fassungsglanz GenericGlow64 (ADD, getönt)
    glow_place_alpha = 0.7, glow_place_time = 0.2,   -- Setzen: weißer Glanz klingt ab (04 §6.2)
    glow_eval_alpha = 0.9, glow_eval_time = 0.3,     -- Auswertung: Farbglanz an und aus (04 §6.3)
    spark_time = 0.35, spark_travel = 26,            -- Funken (star4, ADD): Lebensdauer, Flugweite D; spark_size in D (Auswertung bleibt ≤ 0,9 s, 04 §6.3)
    spark_ring_count = 8,    -- Funken am Ringumfang im Volllauf S2 (Pool 12)
    inner_ring_size = 600,   -- G, innerer Ring heartofazeroth-animation-ring (ADD: schwarzer Grund verschwindet)
    inner_ring_alpha = 0.85, inner_ring_fade = 1.0, inner_ring_color = { 0.75, 0.9, 1 },
    inner_ring_scale_from = 1.6,  -- fliegt beim Anlauf von dieser Größe auf 1 ein (wie Blizzard: nur Skalieren)
    inner_ring_speed = 0,    -- Faktor zur Ringdrehung; 0 = keine Drehung (Ausschnitt 511×476, Mitte nicht im
                             -- Zentrum: gedreht eiert er; Blizzard dreht ihn nie). Sonst ganzzahlig.
    lock_fx_enabled = true,  -- Flipbook UF-Essence-Flipbook-FX-Circ an gesperrten Runen (nicht bei reduzierter Bewegung)
    lock_fx_size = 150, lock_fx_alpha = 0.9, lock_fx_fps = 24, lock_fx_frames = 30, lock_fx_blend = "BLEND",
    lock_fx_color = { 1, 1, 1 },
    lock_fx_rows = nil, lock_fx_cols = nil,          -- leer = aus der Atlasgröße (quadratische Frames)
    lock_fx_offset = 5,      -- Frameversatz je Position, damit die Ringe nicht im Gleichtakt laufen
    -- Runenauswahl
    palette_w = 512, palette_h = 64, palette_ofs_x = 0, palette_ofs_y = -184, palette_btn = 44, palette_gap = 10,
    palette_alpha = 1, palette_rune = 34,
    -- Knöpfe
    buttons_ofs_y = -236, button_w = 110, button_h = 28, button_gap = 10,
    -- HUD
    hud_score_w = 140, hud_score_h = 28, hud_score_x = -215, hud_score_y = 210, hud_score_alpha = 0.75,
    hud_best_w = 140, hud_best_h = 28, hud_best_x = 215, hud_best_y = 210, hud_best_alpha = 0.75,
    -- Protokoll
    log_w = 140, log_h = 280, log_ofs_x = 230, log_ofs_y = 40, log_head = 36, log_row_h = 22, log_rune = 16,
    log_alpha = 1, log_fade = 0.2, log_rows = 10,
    -- Sounds: Setzen/Prüfen/Verriegelung/Niederlage spielt die Engine beim Ereignis; Ring und Tor spielt die
    -- Öffnungssequenz über TS_Engine:PlayCue (Schalter soundOnWin). Werte hier zur Übersicht.
    snd_place = 166308, snd_submit = 115358, snd_bolt = 115314, snd_spin = 146819, snd_open = 116233, snd_lose = 847,
    -- Auswertung: "position" (Grün/Gelb/Rot je Position, Auftrag) oder "greenCount" (nur Grün je Position, Gelb
    -- als Anzahl; Ingame-Probe E-TS25)
    feedback_mode = "position",
    -- Medien (05 §5)
    media = {
        bg = ASSETS .. "background\\ts_bg", border = ASSETS .. "border\\ts_border", logo = ASSETS .. "logo\\ts_logo",
        veins = SCENE .. "ts_veins", eye_glow = SCENE .. "ts_eye_glow", gate_frame = SCENE .. "ts_gate_frame",
        ring = SCENE .. "ts_ring", plate_half = SCENE .. "ts_plate_half", inner = SCENE .. "ts_inner",
        core = SCENE .. "ts_core", core_glow = SCENE .. "ts_core_glow", bolt = SCENE .. "ts_bolt",
        socket = SCENE .. "ts_socket", socket_states = SCENE .. "ts_socket_states", marks = SCENE .. "ts_marks",
        palette = SCENE .. "ts_palette", log = SCENE .. "ts_log",
        mask = "Interface\\CharacterFrame\\TempPortraitAlphaMask",
        flash = "Interface\\Buttons\\WHITE8X8",  -- Blitz S4 (03 Ressourcentabelle: im Client belegt)
        glow = "Interface\\GLUES\\Models\\UI_Draenei\\GenericGlow64",  -- Fassungsglanz (03, wie AlienDefense)
        spark = "Interface\\Cooldown\\star4",                          -- Funken (03, wie AlienDefense)
        inner_ring_atlas = "heartofazeroth-animation-ring",  -- Blizzard_AzeriteEssenceUI.xml, dort alphaMode ADD
        lock_fx_atlas = "UF-Essence-Flipbook-FX-Circ",       -- 30 Frames (Siles); Raster aus GetAtlasInfo
    },
}

-- Zellen der Streifen ts_socket_states (Ränder) und ts_marks (Formmarken), je 4 Zellen nebeneinander (05 TS-14/15).
-- Logik-Marke (TS_Logic: GREEN 2, YELLOW 1, RED 0) → Zelle 0/1/2; Zelle 3 = Auswahlrahmen bzw. „Enthüllt“.
R.MARK_CELL = { [2] = 0, [1] = 1, [0] = 2 }
R.CELL_SELECT, R.CELL_REVEAL = 3, 3

--- Setzt eine Zelle (0…3) eines 4-zelligen Streifens als Texturausschnitt.
function R.SetCell(tex, file, cell)
    tex:SetTexture(file)
    tex:SetTexCoord(cell / 4, (cell + 1) / 4, 0, 1)
end

--- Zustandsfarbe zur Logik-Marke.
function R.MarkColor(mark)
    local CFG = R.CFG
    if mark == 2 then return CFG.color_green elseif mark == 1 then return CFG.color_yellow end
    return CFG.color_red
end

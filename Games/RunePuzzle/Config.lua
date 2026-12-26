local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/RunePuzzle/Config.lua
-- Renderer-CFG von Rune Puzzle (docs/GDD/RunePuzzle/02_Umsetzungsvertrag.md §6, 01_GDD.md §5), erreichbar als
-- ArcadiaNexus.RP_Renderer.CFG. Einheiten: Canvas-Einheiten (Ursprung Canvas-Mitte, y nach oben). Alle Werte lassen
-- sich ohne Logikänderung anpassen.

local R = ArcadiaNexus.RP_Renderer or {}
ArcadiaNexus.RP_Renderer = R

local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\RunePuzzle\\assets\\"

local function RGB(r, g, b) return { r / 255, g / 255, b / 255 } end

R.CFG = {
    -- Viewport: Mitte; die Steuerleiste hebt die Fläche selbst um 28 px (E-RP26)
    design_w = 760, design_h = 500, design_ofs_y = 0,
    -- Trio und Tafel
    bg_w = 760, bg_h = 500, bg_alpha = 1,
    border_w = 424, border_h = 424, border_ofs_x = -2, border_ofs_y = 0, border_alpha = 1,
    -- Rahmen um das ganze Spielfenster (RP-10, E-RP26): ragt 10/8 px über den Hintergrund, Band 16 px, endet innen
    -- 2 px vor HUD und Ablage (x ±372).
    outer_w = 780, outer_h = 516, outer_ofs_x = 0, outer_ofs_y = 0, outer_alpha = 1,
    board_w = 384, board_h = 384, board_ofs_x = -2, board_ofs_y = 0,
    logo_w = 300, logo_h = 300, logo_ofs_x = -2, logo_ofs_y = 0, logo_alpha = 1,
    cell = 46, board_pad = 8,
    -- Ablage (rechte Spalte, drei Plätze untereinander)
    tray_x = 297, tray_y = { 156, 0, -156 }, tray_size = 150, tray_cell = 26, tray_cell_max = 130,
    tray_select_color = { 1, 0.82, 0.25 }, tray_dim_alpha = 0.35,
    -- HUD (linke Spalte)
    hud_x = -297,
    hud_score_w = 150, hud_score_h = 54, hud_score_y = 178,
    hud_best_w = 150, hud_best_h = 40, hud_best_y = 118,
    hud_combo_w = 150, hud_combo_h = 96, hud_combo_y = 30,
    hud_alpha = 0.8,
    -- Kachelebenen
    tile_rim_alpha = 1, glow_alpha = 0.55,
    -- Vorschau
    preview_alpha = 0.55, preview_invalid_alpha = 0.45, line_alpha = 0.35, preview_pulse = 0.12,
    drag_scale = 1.0, drag_alpha = 0.9, drag_lift = 0, click_tolerance = 6,
    -- Zeiten in Sekunden (Auftrag §11, GDD §5.4)
    t_select = 0.12, t_place = 0.10, t_invalid = 0.18, t_clear = 0.30, t_multi = 0.40, t_offer = 0.15,
    t_points = 0.35, t_combo = 0.30, t_gameover = 0.50, t_highscore = 0.60, t_result_delay = 0.5,
    reduced_factor = 0.5,
    -- Effekte
    spark_max = 64, spark_size = 18, spark_travel = 34, sparks_per_cell = 2, float_rise = 28,
    shake = 3,
    -- Farben: 12 Familienfarben (03 §1.2), Zustände
    colors = {
        RGB(199, 214, 242), -- 1 MONO   Mondsilber
        RGB(64, 199, 189),  -- 2 LINE2  Türkis
        RGB(77, 148, 242),  -- 3 LINE3  Azur
        RGB(122, 107, 242), -- 4 LINE4  Indigo
        RGB(184, 102, 235), -- 5 LINE5  Violett
        RGB(245, 199, 77),  -- 6 SQ2    Gold
        RGB(242, 140, 56),  -- 7 SQ3    Bernstein
        RGB(82, 204, 102),  -- 8 LSMALL Smaragd
        RGB(158, 209, 71),  -- 9 LBIG   Moosgold
        RGB(230, 77, 82),   -- 10 T     Rubin
        RGB(235, 102, 168), -- 11 S     Rose
        RGB(204, 133, 92),  -- 12 Z     Kupfer
    },
    color_invalid = { 0.9, 0.25, 0.22 }, color_clear = { 0.35, 0.95, 0.9 }, color_valid = { 0.55, 1, 0.85 },
    color_score = { 1, 0.86, 0.35 }, color_combo = { 0.55, 0.95, 1 }, color_bonus = { 1, 0.95, 0.6 },
    color_text = { 0.95, 0.85, 0.4 }, color_muted = { 0.65, 0.6, 0.5 },
    -- Assets: CODEX-Lieferung nach RP-AV 1.0, eingebaut und freigegeben 2026-12-09 (E-RP19/E-RP25). false verlangt in
    -- _tools/check_runepuzzle_assets.py die freigegebenen SHA-256 aus docs/GDD/RunePuzzle/assets/asset_manifest.json.
    placeholder_assets = false,
    media = {
        logo   = ASSETS .. "rp_logo",
        bg     = ASSETS .. "rp_bg",
        frame  = ASSETS .. "rp_frame",
        outer  = ASSETS .. "rp_border",
        board  = ASSETS .. "rp_board",
        socket = ASSETS .. "rp_socket",
        tile   = ASSETS .. "rp_tile",
        rim    = ASSETS .. "rp_tile_rim",
        glow   = ASSETS .. "rp_glow",
        slot   = ASSETS .. "rp_slot",
        spark  = "Interface\\Cooldown\\star4",   -- Funken (03 §5, in Titan's Seal ingame abgenommen)
    },
}

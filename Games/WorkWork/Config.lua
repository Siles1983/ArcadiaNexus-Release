local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/Config.lua
-- Renderer-CFG von „Arbeit, Arbeit!“ (Aufteilung 09_KONZEPT_Raumbilder.md §3–§5, sonst 02 §6/§7), erreichbar als WW_Renderer.CFG.
-- Einheiten: Anzeigepunkte mit Ursprung oben links (wie im Asset-Vertrag), y nach unten. Szenenwerte sind relativ zur
-- Szene (oben links bei scene_x/scene_y), Ladenwerte relativ zum Auftragsbrett.

local R = ArcadiaNexus.WW_Renderer or {}
ArcadiaNexus.WW_Renderer = R

local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\WorkWork\\assets\\"

R.CFG = {
    design_w = 760, design_h = 500, design_ofs_y = 0,
    -- Rahmen: 784 × 524 mittig (ragt 12 px über die Fläche), überall deckend außer den zwei Öffnungen (x0, y0, x1, y1).
    -- Zwischen ihnen steht der Pfosten über der Fuge von Szene und Brett; über ihnen liegt die gemalte Kopfzeile.
    frame_w = 784, frame_h = 524,
    open_scene = { 14, 58, 500, 486 }, open_board = { 514, 58, 746, 486 },
    -- HUD-Leiste (03 §3.1)
    hud_x = 12, hud_y = 12, hud_w = 736, hud_h = 44,
    -- Szene (Raumbild 984 × 864 = 2×)
    scene_x = 12, scene_y = 56, scene_w = 492, scene_h = 432,
    -- Auftragsbrett (WW-21, Runtime 476 × 864 = 2×)
    board_x = 510, board_y = 56, board_w = 238, board_h = 432,

    -- Stationen: Fußpunkt (Mitte der Unterkante) in Szenenkoordinaten, Kasten 112 × 112. Drei stehen hinten vor der
    -- Wand (Wandfuß y 196), drei gestaffelt davor; bau_vorschau.py prüft, dass sich nichts verdeckt.
    -- Das Bild hat den Fuß bei y 248 von 256 → im Kasten 3,5 px über der Unterkante.
    station_size = 112, station_foot_pad = 3.5,
    stations = { { 62, 210 }, { 56, 396 }, { 426, 318 }, { 174, 210 }, { 430, 424 }, { 410, 210 } },
    station_files = { "forge", "grind", "bench", "smelt", "rack", "steam" },
    -- Peon WW-18: 4 Zellen 256 × 256, Anzeige 128 × 128, Fuß (172, 400); Hammerkopf der Schlagzelle (234, 100) → Anzeige
    peon_size = 128, peon_foot = { 172, 400 }, peon_foot_pad = 4, peon_cells = 4,
    strike_point = { 226, 322 },
    -- Tür in der Rückwand: 2 Zellen (zu, auf), Kasten 104 × 104, Unterkante bei y 200
    door_size = 104, door_foot = { 290, 200 }, door_cells = 2,
    -- Kurier WW-19: 2 Zellen, Anzeige 112 × 112; geht von der Tür (Fuß, Größe) zum Warteplatz
    courier_size = 112, courier_foot = { 310, 286 }, courier_foot_pad = 3.5, courier_cells = 2,
    courier_door = { 290, 199 }, courier_door_scale = 0.86, courier_bob = 3, courier_steps = 3,
    -- Klickfläche des Ambosses (im Raumbild), Kiste, Esse-Glut
    anvil_rect = { 186, 300, 306, 395 },
    crate_point = { 318, 405 },
    forge_glow = { 62, 150 }, forge_glow_size = 70,
    -- Laden (im Brett)
    shop_title_y = 14, shop_tabs_y = 34, shop_tab_w = 104, shop_tab_h = 22,
    shop_amount_y = 60, shop_amount_w = 44, shop_amount_h = 18,
    shop_rows_y = 84, shop_row_h = 50, shop_rows = 6, shop_pad_x = 12, shop_row_w = 214,
    shop_icon = 44, shop_tool_icon = 34,
    shop_footer_y = 390, shop_footer_h = 28,
    -- Zeiten (Sekunden)
    t_strike_raise = 0.06, t_strike_hit = 0.12, t_cheer = 0.9, t_spark = 0.35, t_float = 0.8, t_piece = 0.6,
    t_coin = 0.55, t_banner = 2.2, t_toast = 3.0, t_flash = 0.45, t_speech = 2.4,
    t_door = 0.25, t_walk = 0.7, t_door_close = 0.25, t_door_reduced = 0.6,
    float_rise = 30, float_merge = 0.25, float_max_rate = 6,
    -- Grenzen der Pools (02 §7)
    max_sparks = 24, max_sparks_reduced = 6, max_floats = 10, max_pieces = 6, max_coins = 12, max_coins_reduced = 3,
    sparks_per_strike = 4, coins_per_buy = 6,
    spark_size = 16, spark_travel = 36, coin_size = 18,
    -- Farben
    c_gold = { 1, 0.84, 0.35 }, c_text = { 0.96, 0.9, 0.75 }, c_dark = { 0.24, 0.15, 0.08 }, c_muted = { 0.45, 0.36, 0.26 },
    c_spark = { 1, 0.72, 0.3 }, c_rush = { 1, 0.55, 0.15 }, c_good = { 0.35, 0.75, 0.25 }, c_bad = { 0.75, 0.22, 0.15 },
    c_select = { 1, 0.85, 0.3 },
    -- Werkstücke: Gegenstandssymbole aus dem Client (E-WW31), wechseln je Werkstück
    piece_icons = { "INV_Sword_04", "INV_Shield_05", "INV_Helmet_01", "INV_Hammer_14", "INV_Ingot_09", "INV_Sword_04",
        "INV_Shield_06", "INV_Helmet_02", "INV_Misc_Gear_01", "INV_Misc_Gem_Diamond_01" },
    coin_icon = "Interface\\Icons\\INV_Misc_Coin_17",
    -- Assets: CODEX-Lieferung nach WW-AV 1.0 (Branch codex/work-work-assets), eingebaut 2026-12-10.
    placeholder_assets = false,
    media = {
        logo_de = ASSETS .. "ww_logo_de",
        logo_en = ASSETS .. "ww_logo_en",
        bg      = { ASSETS .. "ww_room_1", ASSETS .. "ww_room_2", ASSETS .. "ww_room_3" },
        door    = { ASSETS .. "ww_door_1", ASSETS .. "ww_door_2", ASSETS .. "ww_door_3" },
        peon    = ASSETS .. "ww_peon",
        courier = ASSETS .. "ww_courier",
        frame   = ASSETS .. "ww_window",
        board   = ASSETS .. "ww_board",
        spark   = "Interface\\Cooldown\\star4",
        white   = "Interface\\Buttons\\WHITE8X8",
    },
}

--- Pfad des Stationsbilds (Bildstufe 1 unter Stufe 50, sonst 2; E-WW14).
function R.StationTexture(i, tier)
    return ASSETS .. "ww_st_" .. R.CFG.station_files[i] .. "_" .. (tier >= 2 and 2 or 1)
end

--- Logo der Arcadia-Sprache (E-WW3): einmal beim Laden aus ActiveLocale.
function R.LogoPath()
    return ArcadiaNexus.ActiveLocale == "deDE" and R.CFG.media.logo_de or R.CFG.media.logo_en
end

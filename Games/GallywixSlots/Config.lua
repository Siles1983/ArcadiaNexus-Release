local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Config.lua
-- Renderer-CFG von „Gallywix - Fistful of Fortune“, erreichbar als ArcadiaNexus.GWS_Renderer.CFG.
-- Alle Rechtecke { x, y, b, h } in Spiel-px ab der Ecke oben links der Öffnung (560 × 436), y nach unten
-- (docs/GDD/GallywixSlots/10_Ueberarbeitung.md §3). Leinwand 600 × 498, Rahmen 620 × 514, keine Skalierung.
-- Bilder nach §8 (GWS-AV 2.0): doppelte Anzeigegröße, Schild, Anzeige und Druckfläche sind Teil des Gehäuses.

local R = ArcadiaNexus.GWS_Renderer or {}
ArcadiaNexus.GWS_Renderer = R

local ASSETS = "Interface\\AddOns\\ArcadiaNexus\\Games\\GallywixSlots\\assets\\"

local function RGB(r, g, b) return { r / 255, g / 255, b / 255 } end

R.CFG = {
    design_w = 600, design_h = 498, design_ofs_y = 0,
    placeholder_assets = false,
    field = { 20, 36, 560, 436 },           -- Öffnung auf der Leinwand
    frame_w = 620, frame_h = 514,           -- Rahmen, mittig auf der Leinwand
    -- Kopfzeile im Rahmen: Mitte unter der Oberkante der Leinwand, Spaltenmitten ab der Öffnung
    head_y = -14, head_cols = { 74, 211, 348, 485 }, head_size = 15,

    media = {
        logo = ASSETS .. "gws_logo", bg = ASSETS .. "gws_bg", frame = ASSETS .. "gws_frame",
        cabinet = ASSETS .. "gws_cabinet", reel_strip = ASSETS .. "gws_reel_strip", reel_glass = ASSETS .. "gws_reel_glass",
        win_frame = ASSETS .. "gws_win_frame", lever = ASSETS .. "gws_lever", lever_base = ASSETS .. "gws_lever_base",
        glove = ASSETS .. "gws_glove", button_secure = ASSETS .. "gws_button_secure", lamp = ASSETS .. "gws_lamp",
        gear = ASSETS .. "gws_gear_l", gauge = ASSETS .. "gws_gauge",
        gauge_needle = ASSETS .. "gws_gauge_needle", cell_bonus = ASSETS .. "gws_cell_bonus",
        damage_1 = ASSETS .. "gws_damage_1", damage_2 = ASSETS .. "gws_damage_2", damage_3 = ASSETS .. "gws_damage_3",
        bust_glass = ASSETS .. "gws_bust_glass", bust_x = ASSETS .. "gws_bust_x",
        vault_door = ASSETS .. "gws_vault_door", bubble = ASSETS .. "gws_bubble",
        -- Gallywix, vier Stimmungen in gleicher Lage
        host_idle = ASSETS .. "gws_host_idle", host_cheer = ASSETS .. "gws_host_cheer",
        host_rage = ASSETS .. "gws_host_rage", host_laugh = ASSETS .. "gws_host_laugh",
        -- Effekte (Ebene 8)
        fx_smoke = ASSETS .. "gws_fx_smoke", fx_spark = ASSETS .. "gws_fx_spark", fx_coin = ASSETS .. "gws_fx_coin",
        fx_explosion = ASSETS .. "gws_fx_explosion", fx_glow = ASSETS .. "gws_fx_glow", fx_beam = ASSETS .. "gws_fx_beam",
        fx_rays = ASSETS .. "gws_fx_rays",
    },
    -- Symbole 1–11 in der Reihenfolge von GWS_Data.SYMBOLS (Kupfer … Dynamit, GWS-07…17)
    sym_files = { "copper", "silver", "gold", "rocket", "bomb", "gem", "chest", "gallywix", "clock", "vault", "dynamite" },
    sym_prefix = ASSETS .. "gws_sym_",
    bonus_from = 9,                         -- ab hier Bonussymbole: dunkles Feld hinter dem Symbol

    -- Ebenen als Abstand über der FrameLevel der Leinwand. Der Tresor (bonus) liegt hinter dem Gehäuse im Walzenfenster,
    -- der Rahmen über allem, was in Bewegung über die Öffnung hinausragt.
    level = { bg = 0, gears = 1, reels = 2, win = 3, glass = 4, bonus = 5, cabinet = 6, parts = 7, side = 7, damage = 8, fx = 10,
              host = 11, frame = 20, dialog = 26 },

    -- Leerlauf: großes Logo in der Öffnung
    logo_w = 340, logo_h = 340, logo_ofs_x = 0, logo_ofs_y = 0, logo_alpha = 1,

    -- Gehäuse und Walzen
    cabinet = { 152, 2, 284, 432 },
    reels = { 182, 76, 224, 216 }, reel_w = 72, reel_gap = 4, cell = 72, sym = 64, bust_x = 52,
    -- Schild: drei Drucklampen, darunter die Faktoren
    shield = { 166, 8, 202, 56 },
    stage_lamps = { { 190, 12 }, { 256, 12 }, { 322, 12 } }, stage_lamp = 28,
    factor_y = 48, factor_size = 13, factor_pop = 0.5, factor_pop_time = 0.45,
    -- Linienlampen am Anfang ihrer Linie: Reihen oben, Mitte, unten, dann Diagonale ab links oben und ab links unten
    line_lamps = { { 160, 103 }, { 160, 175 }, { 160, 247 }, { 160, 67 }, { 160, 283 } }, line_lamp = 18,
    gauge = { 374, 6, 60, 60 },
    gauge_angles = { -98, -38, 22, 82 },    -- Zeiger je Stufe k = 0…3, Grad im Uhrzeigersinn von oben
    -- Anzeige: groß der Betrag, darunter Anleitung oder Bonus (Mitten ab Oberkante)
    display = { 176, 304, 236, 50 }, display_pad = 8, display_big = 17, display_small = 14, display_sub = 11,
    display_y = 18, display_sub_y = 36,
    secure = { 200, 362, 188, 40 },
    -- Rechte Spalte
    lever = { 478, 16, 52, 208 }, lever_base = { 462, 176, 84, 84 }, lever_label = { 504, 270 },
    glove = { 440, 276, 118, 104 }, glove_label = { 499, 390 },
    glove_crop = { 14 / 256, 240 / 256 },   -- Zelle 256 × 256 auf das Seitenverhältnis 118 × 104
    glove_glow = 136,
    -- Zahnräder halb hinter dem Gehäuserand
    gear_l = { 418, 70, 60, 60 }, gear_s = { 424, 134, 40, 40 },
    -- Tresor im Walzenfenster: fünf Türen, Nummern von links oben nach rechts unten
    vault_door = { 68, 84 }, vault_doors = { { 186, 92 }, { 260, 92 }, { 334, 92 }, { 223, 188 }, { 297, 188 } },
    vault_shade = { 24 / 255, 28 / 255, 38 / 255, 0.9 }, vault_fade = 0.3,
    -- Linke Spalte: Sprechblase, Gallywix, Einsatz-Chips, Kontoknopf
    bubble = { 6, 6, 142, 84 }, bubble_text = { 15, 10, 124, 54 },
    host = { 4, 94, 146, 204 },
    chips = { 26, 304, 98, 92 }, chip = 44, bet_label = { 75, 334 }, bet_chip = { 53, 352 },
    side_buttons = { 8, 404, 136, 24 },
    chip_colors = { [25] = "green", [50] = "red", [100] = "blue", [200] = "blue" },

    -- Farben (Vertex-Farbe auf weißen/grauen Assets)
    win_color = RGB(255, 220, 114),
    line_lamp_color = RGB(255, 230, 151),
    stage_lamp_colors = { RGB(234, 217, 118), RGB(234, 217, 118), RGB(255, 139, 98) },
    glow_color = RGB(255, 200, 90),
    display_color = RGB(255, 210, 90), display_sub_color = RGB(232, 216, 178),
    label_on = RGB(255, 214, 110), label_off = RGB(140, 134, 122),
    -- Faktor im Schild: aus, erreicht, als nächster möglich (glimmt zwischen den beiden Deckkräften)
    factor_off = RGB(128, 140, 124), factor_on = RGB(255, 222, 110), factor_next = RGB(255, 200, 90),
    factor_glimmer = { 0.5, 0.95 }, factor_glimmer_time = 1.6,

    -- Walzenlauf (Sekunden, Zellen/s); fastReels halbiert die Zeiten (fast_factor)
    spin = { spin = 0.7, gap = 0.32, speed = 16, land_min = 0.14, land_max = 0.32 },
    respin = { spin = 0.3, gap = 0.18, speed = 16, land_min = 0.12, land_max = 0.26 },
    free_spin = { spin = 0.45, gap = 0.22, speed = 16, land_min = 0.12, land_max = 0.28 },
    fast_factor = 0.5,
    -- Atlas: 1 oben, 2 halb, 3 unten, 4 zurückfedernd; danach wieder 1 (kein Rückweg über 3/2, sonst Zittern)
    lever_frames = { 2, 3, 3, 4 }, lever_frame_time = 0.07, lever_sound = 0.25,   -- s: so lange klingt der Hebel allein
    punch = { windup = 0.08, hit = 0.18, back = 0.34 },      -- Boxhandschuh: Ausholen, Treffer, zurück
    -- Automat: Ruck zur Seite beim Treffer (px je Stufe, Ausfall), Zittern in Schüben ab Stufe 2 (px)
    jolt = { 5, 8, 11 }, jolt_bust = 14, jolt_time = 0.45,
    tremble = { 0, 0.6, 1.1 }, tremble_period = 1.8,
    line_step = 0.32,          -- Abstand der Linien beim Aufblinken
    count_time = 0.8, count_time_big = 1.6,
    auto_free_delay = 1.2,     -- GDD §5.3: Freidrehung startet von selbst nach 1,2 s (autoFreeSpins)
    jackpot_time = 3.2,
    -- Münzregen nach Gewinn / Einsatz: < 1, 1–5, 5–20, > 20 (GDD §11)
    coin_tiers = { { 1, 8 }, { 5, 20 }, { 20, 40 }, { math.huge, 60 } },
    big_ratio = 5,
    gear_speed = 2.4,          -- Bogenmaß/s beim Walzenlauf
    beam_h = 22,
    -- Reichweiten der Effekte
    rays = 436, coin_spread = 32, coin_spread_jackpot = 48, coin_size = { 20, 13 },     -- Größe, Streuung
    spark_size = { 13, 17 }, spark_speed = { 50, 115 },
    boom_bust = 164, boom_cell = 122, smoke_gauge = 74, smoke_bust = 106, smoke_step = 66,
    line_text = { 20, 24 },    -- Faktortext rechts oben neben dem Linienende
    spark_color = RGB(255, 196, 92),
    jackpot_color = RGB(255, 214, 90),
    bust_color = RGB(255, 40, 30),
    display_dim = 0.8,         -- Vorschau „Möglich: X“ gedimmt
    factor_color = RGB(255, 236, 160),

    -- Gallywix: Stimmung (Sekunden), Hüpfer beim Wechsel, ruhiges Atmen; Lachen als Ton (Client-Datei)
    host_mood_time = 2.6, host_rage_time = 1.1, host_hop = 9, host_hop_time = 0.34,
    host_breath = 0.012, host_breath_time = 3.4,
    host_laugh_file = 541902,
}

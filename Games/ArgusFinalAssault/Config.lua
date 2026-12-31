local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Darstellungs-CFG
    Games/ArgusFinalAssault/Config.lua – erreichbar als ArcadiaNexus.AFA_Renderer.CFG; nur der Renderer liest.

    Feld 480 × 540 WE (Umsetzungsvertrag §4), Anzeige px = WE × k mit k = field_h / 540. Die Hub-Skalierung wirkt auf
    den ganzen Frame-Baum; Simulation und Hitbox bleiben unberührt. Größen kommen seit Phase 3 aus der Medientabelle
    (Render/Media.lua); Die Platzhalter sind seit Phase 3.7b gelöscht (E-P3-6).
]]

local R = ArcadiaNexus.AFA_Renderer or {}
ArcadiaNexus.AFA_Renderer = R

local LOGO = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\logo\\afa_logo"   -- AFA-UI-01 (3.2)

R.CFG = {
    design_w = 600, design_h = 498,
    field_h = 470,                       -- k ≈ 0,870 (Remaster §4)
    -- Fenster (Remaster §4): Rahmen 620 × 514 mittig auf der Leinwand; Teile [x, y, b, h] in px ab der linken oberen
    -- Rahmenecke. Das Feld liegt genau in der Öffnung des gemalten Rahmens, Schmuck sitzt nur in den Ecken.
    window = {
        asset = "afa_frame", gold = { 0.78, 0.58, 0.24, 1 },
        w = 620, h = 514,
        field = { 101, 30, 418, 470 }, head = { 101, 4, 418, 21 }, left = { 10, 36, 83, 450 }, right = { 527, 36, 83, 450 },
    },
    -- Werft (Remaster §6): gleiches Maß und gleiche Lage wie das Fenster, Teile [x, y, b, h] ab seiner linken oberen
    -- Ecke; Angaben in card, tile, variant und slotX ab der Ecke der Karte bzw. der Ausrüstungstafel
    yard = {
        cap = 0.45, head = { 14, 4, 592, 23 }, ship = { 22, 40, 216 }, info = { 24, 268, 212, 88 },
        card = { x = 246, y = 38, dx = 180, dy = 80, w = 174, h = 74, icon = { 6, 10, 48 }, textX = 58,
                 pip = 14, pipDx = 14, pipX = 56, pipY = 26, buy = { 56, 48, 110, 20 } },
        loadout = { 24, 364, 576, 96 }, slotX = { 10, 198, 386 },
        tile = { y = 23, size = 36, icon = 30, dx = 40 }, variant = { y = 65, w = 90, h = 22, dx = 92 },
        back = { 155, 467, 150, 28 }, next = { 315, 467, 150, 28 },
    },

    -- Besprechung (04_EXARCH.md §3): Teile [x, y, b, h] wie yard; lineY = Zeilen der Auftragstafel ab ihrer Oberkante
    brief = {
        head = { 14, 10, 592, 42 }, emblem = 38, portrait = { 24, 62, 190, 330 }, name = { 24, 398, 190, 30 },
        text = { 230, 62, 366, 238 }, orders = { 230, 306, 366, 122 }, lineY = { 10, 47, 84 }, valueX = 66,
        buttonY = 442, exarch = { 184, 324 },
    },
    -- Funk (04_EXARCH.md §4): Porträt in der linken Spalte, Warnband im Feld. warnings: Text der Zeitachse → Name im
    -- Band. Zeiten in s; remarkGap = Mindestabstand der Bemerkungen; lines = Sätze je Anlass (rm_<Anlass>_<n>)
    radio = {
        faces = "afa_exarch_faces",      -- Zellen calm, stern, worried, proud
        portrait = { 9, 344, 66, 66 }, band = { 26, 64 }, hintY = -36, remarkY = -12,
        warnTime = 3, hintTime = 2.5, remarkTime = 3, remarkGap = 20, proudTime = 4, lowHull = 1, blink = 3,
        warnings = { afa_l03_vanguard = "lv_4", afa_l04_warning = "lv_4", afa_l08_warning = "lv_8",
                     afa_l12_warning = "lv_12", afa_l16_warning = "lv_16", afa_l19_warning = "afa_l19_commanders",
                     afa_l20_warning = "lv_20" },
        lines = { hull = 3, boss = 3, reserve = 3, mission = 2 },
    },

    media = {
        logo   = LOGO,                   -- auch Registry-Logo (Hub)
        white  = "Interface\\Buttons\\WHITE8X8",   -- Linien (Schildstrahl), Balken
    },

    bg_color = { 0.035, 0.04, 0.09, 1 },
    hit_flash = { 0.9, 0.15, 0.15 }, hit_flash_time = 0.25,

    -- Gegnerprojektile: Farbe je Sprite (Fel-Grün nur für Gefahr, hier nicht verwendet)
    bullet_colors = {
        orb_s = { 1.0, 0.35, 0.55 }, orb_m = { 1.0, 0.55, 0.25 }, orb_l = { 1.0, 0.3, 0.3 },
        ring_m = { 0.85, 0.45, 1.0 }, rice = { 0.95, 0.4, 1.0 }, arrow = { 1.0, 0.8, 0.3 },
        star = { 1.0, 0.95, 0.5 }, shard = { 0.6, 0.75, 1.0 },
    },
    -- Garothis und Vorhut (3.4, AFA-BO-1A…1D): Geschütze drehen ±60° (E-P3-7) mit aimRate je s geglättet; ihre Zelle
    -- (Pivot 64, 64) liegt 16 px = 8 WE über dem Komponenten-Pivot (64, 80) (B3-11). Schaden ab Phase damageFrom.
    boss = { hull = "afa_b1_hull", cannon = "afa_b1_cannon", core = "afa_b1_core", damage = "afa_b1_damage",
             aimLimit = math.rad(60), aimRate = 6, cannonPivot = { 0, 8 }, damageFrom = 3, fadeOut = 0.6 },
    -- Hulgrath (6.5, AFA-BO-2A…2E): Arme drehen um das Schultergelenk (Bildmitte 40 WE darunter), heben beim
    -- Hammerschlag während der Vorwarnung nach außen (lift, ≤ 40°, Katalog), schlagen zur Mitte (slam) und kehren
    -- zurück. Pylonen-Zelle 20 WE unter dem Kristall (Komponentenposition). Kuppel additiv, flackert bei ≤ 1 Pylon.
    boss2 = { chassis = "afa_b2_chassis", arm = "afa_b2_arm", pylon = "afa_b2_pylon", shield = "afa_b2_shield",
              core = "afa_b2_core", armCenter = { 0, -40 }, lift = math.rad(38), slam = math.rad(18),
              slamTime = 0.12, back = 0.5, pylonCellDy = -20, shieldAlpha = 0.65, flickerHz = 9,
              regenAlpha = { 0.2, 0.8 } },
    -- Xal'ithar (7.4, AFA-BO-3A…3D): Runenring dreht langsam (ringSpin rad/s) unter dem Körper; ringSize so, dass
    -- sein Band (r 210…235 von 512 px) auf der Kristallbahn r 130 WE liegt (B7-11). Kristalle radial nach außen,
    -- „geladen“ chargeLead s vor ihrem Angriff; zerbrochene bleiben bis zum Phasenende sichtbar (brokenAlpha).
    -- Teleport: Marke FX-08 violett am Ziel (wächst von tpStart auf tpSize), Boss blendet in der Blinkphase aus.
    boss3 = { body = "afa_b3_body", ring = "afa_b3_ring", crystal = "afa_b3_crystal", eye = "afa_b3_eye",
              ringSize = 300, ringSpin = 0.18, ringAlpha = 0.95, chargeLead = 0.8, brokenAlpha = 0.6,
              tpAsset = "afa_fx_vortex", tpSize = 150, tpStart = 0.35, tpTint = { 0.7, 0.4, 1.0 }, tpSpin = 2.0,
              tpAlpha = { 0.4, 0.9 } },
    -- Ar'gorok (8.4, AFA-BO-4A…4F): Festung statisch, Komponenten an ihren Datenpositionen; die Kanone folgt dem
    -- Winkel ihres Lasers (sonst geglättet zurück auf 0, aimRate 1/s); beschädigter Rumpf ab def.wreck.from und in der Sequenz.
    boss4 = { fortress = "afa_b4_fortress", wreck = "afa_b4_wreck", mortar = "afa_b4_mortar", gate = "afa_b4_gate",
              cannon = "afa_b4_cannon", core = "afa_b4_core", aimRate = 4 },
    -- Ewige Verdammnis (9.4, AFA-BO-5A…5H): Bugabschnitt statisch, Komponenten an ihren Manifest-Versätzen; Panzerplatte
    -- „beschädigt“ unter 50 % LP; Lanze am Anker dreht mit dem Winkel ihres Lasers (eine je Laser, Schwer in P4 zwei),
    -- sonst geglättet zurück auf 0; brennender Rumpf ab def.wreck.from. Kuppel über dem Reaktor aus dem Spielerschild
    -- AFA-PL-06 (Ladeumfang game, kein eigenes Asset; E-9-6 „wie Hulgrath“), fel-grün additiv, flackert bei einem
    -- Generator.
    boss5 = { hull = "afa_b5_hull", burning = "afa_b5_burning", armor = "afa_b5_armor", battery = "afa_b5_battery",
              shieldgen = "afa_b5_shieldgen", hangar = "afa_b5_hangar", reactor = "afa_b5_reactor", lance = "afa_b5_lance",
              dome = "afa_shield", domeSize = 150, domeTint = { 0.45, 1.0, 0.35 }, domeAlpha = 0.6, flickerHz = 9,
              aimRate = 4 },
    -- Gegnerlaser (8.4, AFA-EN-P2): sichtbare Kernbreite der Zellen 56 px = 28 WE → Maßstab = Laserbreite / visible;
    -- Breitenpuls; Vorwarnung als dünne FX-05-Linie entlang der Startbahn (Farbe wie Warnzonen: Bernstein, im letzten
    -- Viertel Rot), im Feld abgeschnitten
    laser = { asset = "afa_laser_enemy", visible = 28, pulse = 0.08, pulseHz = 9, alpha = 0.95,
              warnAsset = "afa_fx_warning", warnWidth = 5, warnAlpha = { 0.35, 0.85 }, warnHz = 4 },
    -- Asteroiden (3.4, AFA-ENV-OB1): Hitbox = 0,8 × Sichtradius, sichtbarer Radius der Zelle 60 px = 30 WE;
    -- feste Drehung je Hindernis (turn × seq) plus langsames Kreiseln (spin rad/s); Trefferblitz additiv
    obstacles = { hitRatio = 0.8, cellRadius = 30, turn = 2.39, spin = 0.25, flash = 0.08, flashAlpha = 0.7,
                  wallSparkEvery = 0.15 },                       -- Mauer (8.2): Funkentakt (s)
    -- Schildstrahl des Unterstützungsschiffs (Linie, 4K.6)
    beam_color = { 0.4, 0.9, 1.0, 0.75 }, beam_width = 3,        -- px
    -- Effekte (3.5, Render/Fx.lua). Effektstufe nur auf Partikel, Glow, Explosionsgröße, Wackeln (Vertrag §8.5).
    -- Größen in WE; Explosion klein = Radius × perRadius, begrenzt auf 24–80 (Katalog FX-01), groß 80–300 (FX-02).
    fx = {
        cap = 192,
        levels = {
            high   = { particles = 1.0, glow = true,  explosion = 1.0,  shake = 1.0 },
            medium = { particles = 0.5, glow = true,  explosion = 0.85, shake = 0.6 },
            low    = { particles = 0,   glow = false, explosion = 0.7,  shake = 0 },
        },
        explosionS = { asset = "afa_fx_explosion_s", frames = 16, fps = 24, perRadius = 4, min = 24, max = 80 },
        explosionL = { asset = "afa_fx_explosion_l", frames = 8, fps = 16, part = 120, boss = 280 },
        sparks = { asset = "afa_fx_sparks", size = 16, below = 0.4,             -- Trefferseite unten (Spieler schießt hoch)
                   color = { 1.0, 0.82, 0.4 }, sealed = { 0.6, 0.85, 1.0 } },  -- versiegelt: kalt, kein Schaden
        particles = { asset = "afa_fx_particles", kill = 6, part = 12, obstacle = 8, wave = 10, debrisFrom = 16,
                      life = { 0.35, 0.7 }, speed = { 40, 120 }, size = { 3, 10 },
                      additive = { ember = true, light_shard = true } },        -- Trümmer und Rauch normal
        lightwave = { asset = "afa_fx_lightwave", size = 600, time = 0.6 },
        shock = { asset = "afa_fx_shockwave", time = 0.5, color = { 0.7, 0.9, 1.0 }, boss = 520, mine = 90,
                  clear = 300, teleport = 260, eye = 160 },                -- teleport/eye: Xal'ithar (7.4)
        glow = { asset = "afa_fx_glow", color = { 0.55, 1.0, 0.45 }, scale = 1.5, alpha = 0.6, time = 0.25 },
        warn = { color = { 1.0, 0.25, 0.2 }, ringFrom = 2.6, ringTo = 1.2, glow = 2.2 },
        shieldRing = { color = { 0.4, 0.9, 1.0, 0.6 }, scale = 2.4 * 1.15 },
        auto = { fps = 45, window = 3, gap = 0.25 },                         -- autoEffects (B3-17, 3.7b)
        shake = { time = 0.3, hit = 4, part = 6, phase = 5, boss = 10, zone = 5 },  -- WE
        dying = { every = 0.22, radius = 14 },                                 -- Folgeexplosionen am Boss
        shotGlow = { cells = { orb_m = "orb_m_glow", orb_l = "orb_m_glow" }, scale = 1.0, alpha = 0.55,
                     flash = 0.1, flashScale = 1.2 },                           -- Glow-Unterlage, Erscheinungsblitz
    },
    -- Boss-Balken im Kopfband (Remaster §4, nie über dem Feld): bossbar_w = Füllbreite im Fenster des Rahmens AFA-UI-09
    -- bar_frame_boss ([20, 10, 472, 16] von 512 × 36 Atlas-px), bossbar_frame_h = Rahmenhöhe; Marker links, Phasen rechts
    bossbar_w = 264, bossbar_frame_h = 20, bossbar_x = 32,
    bossbar_bg = { 0.04, 0.04, 0.08, 0.9 }, bossbar_fill = { 1.0, 0.45, 0.2, 1 },
    bossbar_sealed = { 0.45, 0.5, 0.6, 1 }, bossbar_pip = 10, bossbar_marker = 14,
    bossbar_gap = 4,                                                    -- Paarbalken (9.3): Abstand der Hälften
    -- Phase 3.6: HUD aus AFA-UI-09/-11/-20 (Remaster, Paket C). Rechtecke in Bild-px [x, y, b, h],
    -- Anzeigegrößen in px. Zahlen bleiben Schrift.
    hud = {
        atlas = "afa_hud_atlas", icons = "afa_pickups", tile = "afa_yard_tile",
        emblems = "afa_chapter_emblems", atlasW = 512, atlasH = 128,
        bossWin = { 20, 10, 472, 16, w = 512, h = 36 },       -- Fenster im Rahmen bar_frame_boss
        bossFill = { 2, 110, 508, 12 },                        -- Inhalt von bar_fill_boss im Atlas
        matrix = "afa_hud_matrix", matrixW = 32, matrixH = 200,  -- senkrechte Säule, füllt sich von unten
        matrixWin = { 10, 14, 44, 372, w = 64, h = 400 },      -- Fenster der Fassung, gleiche Lage in der Zelle „fill“
        matrixPulse = 5,                                       -- Puls bei voller Säule (rad/s)
        slot = { 0.14, 0.105, 0.25, 1 },                       -- Grund der Säule
        pip = 17, pipGap = 0, pipMax = 8, pipRow = 4,          -- zwei Reihen zu vier
        dot = 16, dotGap = 1, dotRow = 4, dotMax = 20,         -- Wellenpunkte (Zellen wave_*)
        icon = 28, iconSlot = 34, iconGap = 2, iconRow = 2, iconStep = 46, blinkFrom = 2, blinkRate = 2,  -- Power-up-Leiste: Sekunden, Blinken/s
        timed = { "rapid", "multi", "damage", "invuln" },      -- Zeit-Power-ups (p.temp) = Zellen von AFA-PU-01
        emblem = 64,                                           -- Kapitelemblem im Briefing
    },
    -- Phase 3.2: Rahmen, Menühintergrund, Hintergründe (Umsetzungsvertrag §8.3, Assetvertrag §4.2/§5.3)
    menu_bg = { asset = "afa_menu_bg", shade = 1 },              -- Idle/Slots, Seitenverhältnis des Felds
    backdrops = {                                                -- je Kapitel; Tempo in WE/s (Katalog ENV-xA/xB)
        [1] = { far = "afa_bg_c1_far", mid = "afa_bg_c1_mid", props = "afa_props_c1", farSpeed = 6, midSpeed = 22,
                propLayer = { period = 9, life = 120, size = 128, depth = { 0.3, 0.8 }, dark = { 0.4, 0.8 },
                              margin = 30 } },
        -- Kapitel II Krokuun (Phase 6.1, AFA-ENV-2A/2B/2C): gleiche Laufwerte wie Kapitel I (Katalog), kein Einzelstück
        [2] = { far = "afa_bg_c2_far", mid = "afa_bg_c2_mid", props = "afa_props_c2", farSpeed = 6, midSpeed = 22,
                propLayer = { period = 9, life = 120, size = 128, depth = { 0.3, 0.8 }, dark = { 0.4, 0.8 },
                              margin = 30 } },
        -- Kapitel III Eredath (Phase 7.0, AFA-ENV-3A/3B/3C): gleiche Laufwerte (Katalog 4–10 / 15–30 WE/s)
        [3] = { far = "afa_bg_c3_far", mid = "afa_bg_c3_mid", props = "afa_props_c3", farSpeed = 6, midSpeed = 22,
                propLayer = { period = 9, life = 120, size = 128, depth = { 0.3, 0.8 }, dark = { 0.4, 0.8 },
                              margin = 30 } },
        -- Kapitel IV Antoranische Ödnis (Phase 8.0, AFA-ENV-4A/4B/4C): gleiche Laufwerte; Deko etwas
        -- seltener, damit sie nicht mit den Mauerabschnitten aus L14 verwechselt wird
        [4] = { far = "afa_bg_c4_far", mid = "afa_bg_c4_mid", props = "afa_props_c4", farSpeed = 6, midSpeed = 22,
                propLayer = { period = 11, life = 120, size = 128, depth = { 0.3, 0.8 }, dark = { 0.4, 0.8 },
                              margin = 30 } },
        -- Kapitel V Der letzte Angriff (Phase 9.0, AFA-ENV-5A/5B/5C): gleiche Laufwerte wie Kapitel I–III
        [5] = { far = "afa_bg_c5_far", mid = "afa_bg_c5_mid", props = "afa_props_c5", farSpeed = 6, midSpeed = 22,
                propLayer = { period = 9, life = 120, size = 128, depth = { 0.3, 0.8 }, dark = { 0.4, 0.8 },
                              margin = 30 } },
    },
    -- Hintergrund je Level (9.0, E-9-2): level.backdrop ersetzt die ferne Ebene; der Rumpf (AFA-ENV-5D, L18/L20) zieht
    -- mit dem Bodentempo (30 WE/s = Grundtempo), mittlere Ebene und Deko bleiben aus dem Kapitel
    backdropVariants = {
        hull = { far = "afa_bg_c5_hull", farSpeed = 30 },
    },
    setpieces = {                                                -- Einzelstück je Level (AFA-ENV-1D)
        L01 = { asset = "afa_setpiece_argus", x = 330, y0 = 760, speed = 2.6, size = 380, shade = 0.9 },
    },
    blink_hz = 10,
    -- Phase 3.3: Schiff, Gegner, Projektile, Pickups (Render/Actors.lua). Größen aus dem Asset (E-P3-2), Ankerpunkte
    -- in WE relativ zum Schiffs-Pivot (+y oben), umgerechnet aus dem Katalog (Pixel im 128er-Canvas, Pivot (64, 68)):
    -- Düsen (52|76, 116) → (∓6, −24); Sockel (40|88, 70) → (∓12, −1); Bug (64, 24) → (0, 22).
    ship = {
        asset = "afa_vindikaar", damage = "afa_vindikaar_damage",
        damageAt = { light = 0.5, heavy = 0.25 },   -- Katalog AFA-PL-12; schwer spätestens beim letzten Punkt
        blinkAlpha = 0.35, flash = 0.7,                             -- Unverwundbarkeit, Trefferblitz (additive Kopie)
        engine = { asset = "afa_vindikaar_engine", fps = 14, nozzles = { { -6, -24 }, { 6, -24 } },
                   oy = -13, alpha = 0.9 },                         -- Zell-Pivot (32, 6): Mitte 13 WE unter der Düse
        modules = { side = { asset = "afa_mod_side", at = { 12, -1 } },
                    spread = { asset = "afa_mod_spread", at = { 0, 22 } },
                    light = { asset = "afa_mod_light", at = { 0, 22 } } },
        shield = { asset = "afa_shield", alpha = 0.45, pulse = 0.12, pulseHz = 0.8, hitTime = 0.25, fadeTime = 0.35,
                   color = { 1, 1, 1 }, bastion = { 1.0, 0.82, 0.35 } },
        core = { asset = "afa_matrix_core", scale = { 0.5, 1 }, charging = { 0.3, 0.7 }, full = { 0.6, 1 },
                 pulseHz = 1.5 },
        hitbox = { asset = "afa_hitbox_marker", corePx = 6, texPx = 32 },   -- weißer Kern Ø 6 von 32 px
    },
    player_shots = { asset = "afa_bullets_player", alpha = 0.85, lvl5From = 5,
                     cells = { bolt = "main_bolt", side = "side_bolt", spread = "spread_pellet" },
                     bolt_lvl5 = "main_bolt_lvl5", homing = "homing_shard" },
    enemy_shots = { asset = "afa_bullets_enemy" },
    beam = { asset = "afa_beam_player", alpha = 0.85, texScale = 64 / 48, originY = 12, pulse = 0.06, pulseHz = 6,
             pulseShow = 0.08 },                                    -- sichtbarer Kern ≤ 48 von 64 px
    -- Werft: Module AFA-PL-13…15 (256 px) auf den Modulplätzen von AFA-PL-11 (512 px), Pixel gleich Pixel
    hangar_modules = { src = 512, scale = 1,
        assets = { side = "afa_yard_mod_side", spread = "afa_yard_mod_spread", light = "afa_yard_mod_light" },
        parts = { { id = "side", at = { 160, 280 } }, { id = "side", at = { 352, 280 }, mirror = true },
                  { id = "spread", at = { 256, 96 } }, { id = "light", at = { 256, 96 }, sub = 2 } } },
    enemy_flash = { time = 0.08, alpha = 0.8 },
    -- Bodenziele (6.3): Drehturm AFA-EN-05T im Pivot der Plattform, Zellmitte 4 WE über der Drehachse (Pivot 32/40 px);
    -- Wrack nach dem Abschuss scrollt mit dem Boden, abgedunkelt (Assetvertrag EN-09: 40 %)
    ground = { turret = "afa_en_turret", turretCenter = 0, wreckShade = 0.6 },
    -- Portalwirbel (6.4, AFA-FX-08, additiv): Größe in WE (Vertrag 40–200), Drehung rad/s, Puls, Öffnen in s
    -- Warnzonen (6.5, AFA-FX-05): Kachel in WE, UV-Lauf je s, Puls (Anteil, Hz), Alpha Anfang→Ende, Einschlagblitz
    zone = { asset = "afa_fx_warning", tile = 32, scroll = 0.6, pulse = 0.35, pulseHz = 2, alpha = { 0.45, 0.85 },
             strikeAlpha = 0.9 },
    portal = { asset = "afa_fx_vortex", size = 104, spin = 1.6, pulse = 0.08, pulseHz = 1.5, open = 0.45, alpha = 0.8,
               tint = { 0.45, 1.0, 0.25 } },                        -- FX-08 ist grau, damit Violett und Grün rein bleiben
    -- Anomalie (7.2, E-7-2): FX-08 verkleinert und violett getönt; wächst während der Vorwarnung (start → 1), pulsiert
    -- schneller, bleibt bis zum Ende des Musters und blendet in fade s aus
    anomaly = { asset = "afa_fx_vortex", size = 64, start = 0.4, tint = { 0.72, 0.42, 1.0 }, spin = -2.4, pulse = 0.12,
                pulseHz = 3, alpha = { 0.5, 0.9 }, fade = 0.3 },
    -- Positionswechsel (7.3, E-7-4): Zielmarke FX-10 am Ziel, zieht sich während warn von start auf 1 zusammen und
    -- dreht sich; der Gegner blendet in der Blinkphase aus (Deckkraft = fade aus der Simulation, mindestens minAlpha)
    relocate = { asset = "afa_fx_mark", size = 56, start = 1.8, tint = { 0.55, 1.0, 0.45 }, spin = 1.8,
                 alpha = { 0.35, 0.95 }, minAlpha = 0 },
    -- Einflug von unten (9.1, E-9-1): Randmarke FX-10 am unteren Rand über der Eintrittsstelle, zieht sich während der
    -- Vorwarnung von start auf volle Größe zusammen (Farbe wie Warnzonen: Bernstein)
    below = { asset = "afa_fx_mark", size = 44, start = 1.8, y = 12, tint = { 1.0, 0.6, 0.15 }, spin = 1.8,
              alpha = { 0.35, 0.95 } },
    mine = { arm = 1.0, blink = 0.5, blinkHz = 8 },                -- scharf ab 1 s vor der Detonation, Blinken 0,5 s
    -- Hangartor (9.2, E-9-3, AFA-BO-5E): Zelle closed/open aus dem Zyklus; hint s vor dem Öffnen blendet die Zelle open
    -- bis hintAlpha über die geschlossene (Vorwarnung); Wrack = Zelle destroyed, abgedunkelt wie Bodenwracks
    site = { asset = "afa_b5_hangar", hint = 1.0, hintAlpha = 0.6, wreckShade = 0.75 },
    pickups = { asset = "afa_pickups", pulse = 0.08, pulseHz = 2,
                cells = { rapid = "rapid", multi = "multi", damage = "damage", shield = "shield_regen",
                          repair = "repair", invuln = "invuln", charge = "matrix_charge", pulse = "light_pulse" } },
}

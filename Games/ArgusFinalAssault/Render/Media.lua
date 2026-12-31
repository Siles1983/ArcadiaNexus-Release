local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Medientabelle (Phase 3.1, E-P3-3). ERZEUGT von _tools/gen_afa_media.py aus dem
    Assetmanifest – nicht von Hand ändern; Suite afa_media vergleicht.
    Games/ArgusFinalAssault/Render/Media.lua

    assets[name] = { id, name, path, scope, bytes, w, h, ox, oy, cells }
      w/h   = Texturgröße in WE (Assetvertrag §3: 1 WE = 2 Runtime-Pixel)
      ox/oy = Versatz vom Pivot (Ankerpunkt laut Katalog) zur Texturmitte in WE, +y oben
      cells = Atlaszellen: cells[name] = { l, r, t, b, w = , h = , ox = , oy = } (UV für SetTexCoord)
      scope = Ladeumfang: game, menu, hangar, brief, map, bigfx, boss1…5, c1…5, c5hull
]]

local M = {}
ArcadiaNexus.AFA_Media = M

M.assets = {
    afa_frame = {
        id = "AFA-UI-02", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\border\\afa_frame",
        scope = "game", bytes = 5098880,
        w = 620, h = 514, ox = 0, oy = 0,
    },
    afa_b1_cannon = {
        id = "AFA-BO-1B", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss1\\afa_b1_cannon",
        scope = "boss1", bytes = 131072,
        w = 128, h = 64, ox = 32, oy = 8,
        cells = {
            intact = { 0, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            destroyed = { 0.5, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_b1_core = {
        id = "AFA-BO-1C", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss1\\afa_b1_core",
        scope = "boss1", bytes = 262144,
        w = 256, h = 64, ox = 96, oy = 0,
        cells = {
            sealed = { 0, 0.25, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            open = { 0.25, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            overload = { 0.5, 0.75, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            destroyed = { 0.75, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_b1_damage = {
        id = "AFA-BO-1D", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss1\\afa_b1_damage",
        scope = "boss1", bytes = 2097152,
        w = 512, h = 256, ox = 0, oy = 0,
    },
    afa_b1_hull = {
        id = "AFA-BO-1A", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss1\\afa_b1_hull",
        scope = "boss1", bytes = 2097152,
        w = 512, h = 256, ox = 0, oy = 0,
    },
    afa_b2_arm = {
        id = "AFA-BO-2B", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss2\\afa_b2_arm",
        scope = "boss2", bytes = 262144,
        w = 128, h = 128, ox = 0, oy = -40,
    },
    afa_b2_chassis = {
        id = "AFA-BO-2A", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss2\\afa_b2_chassis",
        scope = "boss2", bytes = 2097152,
        w = 512, h = 256, ox = 0, oy = 0,
    },
    afa_b2_core = {
        id = "AFA-BO-2E", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss2\\afa_b2_core",
        scope = "boss2", bytes = 262144,
        w = 256, h = 64, ox = 96, oy = 0,
        cells = {
            sealed = { 0, 0.25, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            open = { 0.25, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            overload = { 0.5, 0.75, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            destroyed = { 0.75, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_b2_pylon = {
        id = "AFA-BO-2C", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss2\\afa_b2_pylon",
        scope = "boss2", bytes = 262144,
        w = 256, h = 64, ox = 96, oy = 16,
        cells = {
            active = { 0, 0.25, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            overload = { 0.25, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            destroyed = { 0.5, 0.75, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_b2_shield = {
        id = "AFA-BO-2D", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss2\\afa_b2_shield",
        scope = "boss2", bytes = 1048576,
        w = 256, h = 256, ox = 0, oy = 0,
    },
    afa_b3_body = {
        id = "AFA-BO-3A", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss3\\afa_b3_body",
        scope = "boss3", bytes = 1048576,
        w = 256, h = 256, ox = 0, oy = 0,
    },
    afa_b3_crystal = {
        id = "AFA-BO-3B", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss3\\afa_b3_crystal",
        scope = "boss3", bytes = 262144,
        w = 256, h = 64, ox = 96, oy = 0,
        cells = {
            charged = { 0, 0.25, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            idle = { 0.25, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            broken = { 0.5, 0.75, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_b3_eye = {
        id = "AFA-BO-3D", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss3\\afa_b3_eye",
        scope = "boss3", bytes = 262144,
        w = 256, h = 64, ox = 96, oy = 0,
        cells = {
            closed = { 0, 0.25, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            open = { 0.25, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            charged = { 0.5, 0.75, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            destroyed = { 0.75, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_b3_ring = {
        id = "AFA-BO-3C", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss3\\afa_b3_ring",
        scope = "boss3", bytes = 1048576,
        w = 256, h = 256, ox = 0, oy = 0,
    },
    afa_b4_cannon = {
        id = "AFA-BO-4D", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss4\\afa_b4_cannon",
        scope = "boss4", bytes = 262144,
        w = 128, h = 128, ox = 0, oy = -14,
    },
    afa_b4_core = {
        id = "AFA-BO-4E", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss4\\afa_b4_core",
        scope = "boss4", bytes = 262144,
        w = 256, h = 64, ox = 96, oy = 0,
        cells = {
            sealed = { 0, 0.25, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            open = { 0.25, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            overload = { 0.5, 0.75, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            destroyed = { 0.75, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_b4_fortress = {
        id = "AFA-BO-4A", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss4\\afa_b4_fortress",
        scope = "boss4", bytes = 2097152,
        w = 512, h = 256, ox = 0, oy = 0,
    },
    afa_b4_gate = {
        id = "AFA-BO-4C", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss4\\afa_b4_gate",
        scope = "boss4", bytes = 524288,
        w = 128, h = 256, ox = 0, oy = -96,
        cells = {
            closed = { 0, 1, 0, 0.25, w = 128, h = 64, ox = 0, oy = 0 },
            open = { 0, 1, 0.25, 0.5, w = 128, h = 64, ox = 0, oy = 0 },
            destroyed = { 0, 1, 0.5, 0.75, w = 128, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_b4_mortar = {
        id = "AFA-BO-4B", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss4\\afa_b4_mortar",
        scope = "boss4", bytes = 131072,
        w = 128, h = 64, ox = 32, oy = 0,
        cells = {
            intact = { 0, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            destroyed = { 0.5, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_b4_wreck = {
        id = "AFA-BO-4F", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss4\\afa_b4_wreck",
        scope = "boss4", bytes = 2097152,
        w = 512, h = 256, ox = 0, oy = 0,
    },
    afa_b5_armor = {
        id = "AFA-BO-5B", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss5\\afa_b5_armor",
        scope = "boss5", bytes = 1048576,
        w = 512, h = 128, ox = 192, oy = 0,
        cells = {
            intact = { 0, 0.25, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
            damaged = { 0.25, 0.5, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
            destroyed = { 0.5, 0.75, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
        },
    },
    afa_b5_battery = {
        id = "AFA-BO-5C", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss5\\afa_b5_battery",
        scope = "boss5", bytes = 131072,
        w = 128, h = 64, ox = 32, oy = 0,
        cells = {
            intact = { 0, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            destroyed = { 0.5, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_b5_burning = {
        id = "AFA-BO-5H", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss5\\afa_b5_burning",
        scope = "boss5", bytes = 2097152,
        w = 512, h = 256, ox = 0, oy = 0,
    },
    afa_b5_hangar = {
        id = "AFA-BO-5E", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss5\\afa_b5_hangar",
        scope = "boss5", bytes = 524288,
        w = 128, h = 256, ox = 0, oy = -96,
        cells = {
            closed = { 0, 1, 0, 0.25, w = 128, h = 64, ox = 0, oy = 0 },
            open = { 0, 1, 0.25, 0.5, w = 128, h = 64, ox = 0, oy = 0 },
            destroyed = { 0, 1, 0.5, 0.75, w = 128, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_b5_hull = {
        id = "AFA-BO-5A", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss5\\afa_b5_hull",
        scope = "boss5", bytes = 2097152,
        w = 512, h = 256, ox = 0, oy = 0,
    },
    afa_b5_lance = {
        id = "AFA-BO-5G", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss5\\afa_b5_lance",
        scope = "boss5", bytes = 131072,
        w = 64, h = 128, ox = 0, oy = -48,
    },
    afa_b5_reactor = {
        id = "AFA-BO-5F", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss5\\afa_b5_reactor",
        scope = "boss5", bytes = 1048576,
        w = 512, h = 128, ox = 192, oy = 0,
        cells = {
            sealed = { 0, 0.25, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
            open = { 0.25, 0.5, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
            overload = { 0.5, 0.75, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
            destroyed = { 0.75, 1, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
        },
    },
    afa_b5_shieldgen = {
        id = "AFA-BO-5D", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\boss5\\afa_b5_shieldgen",
        scope = "boss5", bytes = 131072,
        w = 128, h = 64, ox = 32, oy = 0,
        cells = {
            active = { 0, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            destroyed = { 0.5, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_en_bomber = {
        id = "AFA-EN-04", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\enemies\\afa_en_bomber",
        scope = "game", bytes = 131072,
        w = 128, h = 64, ox = 32, oy = 0,
        cells = {
            normal = { 0, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            damaged = { 0.5, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_en_construct = {
        id = "AFA-EN-08", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\enemies\\afa_en_construct",
        scope = "game", bytes = 131072,
        w = 128, h = 64, ox = 32, oy = 0,
        cells = {
            normal = { 0, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            damaged = { 0.5, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_en_drone = {
        id = "AFA-EN-06", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\enemies\\afa_en_drone",
        scope = "game", bytes = 4096,
        w = 16, h = 16, ox = 0, oy = 0,
    },
    afa_en_elite = {
        id = "AFA-EN-11", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\enemies\\afa_en_elite",
        scope = "game", bytes = 131072,
        w = 128, h = 64, ox = 32, oy = 0,
        cells = {
            normal = { 0, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            damaged = { 0.5, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_en_fighter = {
        id = "AFA-EN-01", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\enemies\\afa_en_fighter",
        scope = "game", bytes = 16384,
        w = 32, h = 32, ox = 0, oy = 0,
    },
    afa_en_heavy = {
        id = "AFA-EN-02", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\enemies\\afa_en_heavy",
        scope = "game", bytes = 131072,
        w = 128, h = 64, ox = 32, oy = 0,
        cells = {
            normal = { 0, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            damaged = { 0.5, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_en_interceptor = {
        id = "AFA-EN-03", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\enemies\\afa_en_interceptor",
        scope = "game", bytes = 16384,
        w = 32, h = 32, ox = 0, oy = 0,
    },
    afa_en_mine = {
        id = "AFA-EN-07", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\enemies\\afa_en_mine",
        scope = "game", bytes = 32768,
        w = 64, h = 32, ox = 16, oy = 0,
        cells = {
            idle = { 0, 0.5, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
            armed = { 0.5, 1, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
        },
    },
    afa_en_platform = {
        id = "AFA-EN-09", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\enemies\\afa_en_platform",
        scope = "game", bytes = 65536,
        w = 64, h = 64, ox = 0, oy = 0,
    },
    afa_en_support = {
        id = "AFA-EN-10", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\enemies\\afa_en_support",
        scope = "game", bytes = 131072,
        w = 128, h = 64, ox = 32, oy = 0,
        cells = {
            normal = { 0, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            damaged = { 0.5, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_en_turret = {
        id = "AFA-EN-05T", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\enemies\\afa_en_turret",
        scope = "game", bytes = 32768,
        w = 64, h = 32, ox = 16, oy = 0,
        cells = {
            intact = { 0, 0.5, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
            destroyed = { 0.5, 1, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
        },
    },
    afa_bg_c1_far = {
        id = "AFA-ENV-1A", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_bg_c1_far",
        scope = "c1", bytes = 1048576,
        w = 256, h = 256, ox = 0, oy = 0,
    },
    afa_bg_c1_mid = {
        id = "AFA-ENV-1B", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_bg_c1_mid",
        scope = "c1", bytes = 2097152,
        w = 256, h = 512, ox = 0, oy = 0,
    },
    afa_bg_c2_far = {
        id = "AFA-ENV-2A", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_bg_c2_far",
        scope = "c2", bytes = 2097152,
        w = 256, h = 512, ox = 0, oy = 0,
    },
    afa_bg_c2_mid = {
        id = "AFA-ENV-2B", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_bg_c2_mid",
        scope = "c2", bytes = 2097152,
        w = 256, h = 512, ox = 0, oy = 0,
    },
    afa_bg_c3_far = {
        id = "AFA-ENV-3A", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_bg_c3_far",
        scope = "c3", bytes = 2097152,
        w = 256, h = 512, ox = 0, oy = 0,
    },
    afa_bg_c3_mid = {
        id = "AFA-ENV-3B", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_bg_c3_mid",
        scope = "c3", bytes = 2097152,
        w = 256, h = 512, ox = 0, oy = 0,
    },
    afa_bg_c4_far = {
        id = "AFA-ENV-4A", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_bg_c4_far",
        scope = "c4", bytes = 2097152,
        w = 256, h = 512, ox = 0, oy = 0,
    },
    afa_bg_c4_mid = {
        id = "AFA-ENV-4B", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_bg_c4_mid",
        scope = "c4", bytes = 2097152,
        w = 256, h = 512, ox = 0, oy = 0,
    },
    afa_bg_c5_far = {
        id = "AFA-ENV-5A", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_bg_c5_far",
        scope = "c5", bytes = 1048576,
        w = 256, h = 256, ox = 0, oy = 0,
    },
    afa_bg_c5_hull = {
        id = "AFA-ENV-5D", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_bg_c5_hull",
        scope = "c5hull", bytes = 2097152,
        w = 256, h = 512, ox = 0, oy = 0,
    },
    afa_bg_c5_mid = {
        id = "AFA-ENV-5B", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_bg_c5_mid",
        scope = "c5", bytes = 2097152,
        w = 256, h = 512, ox = 0, oy = 0,
    },
    afa_obstacle_asteroids = {
        id = "AFA-ENV-OB1", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_obstacle_asteroids",
        scope = "c1", bytes = 524288,
        w = 256, h = 128, ox = 96, oy = -32,
        cells = {
            a1 = { 0, 0.25, 0, 0.5, w = 64, h = 64, ox = 0, oy = 0 },
            a2 = { 0.25, 0.5, 0, 0.5, w = 64, h = 64, ox = 0, oy = 0 },
            a3 = { 0.5, 0.75, 0, 0.5, w = 64, h = 64, ox = 0, oy = 0 },
            a4 = { 0.75, 1, 0, 0.5, w = 64, h = 64, ox = 0, oy = 0 },
            a1_dmg = { 0, 0.25, 0.5, 1, w = 64, h = 64, ox = 0, oy = 0 },
            a2_dmg = { 0.25, 0.5, 0.5, 1, w = 64, h = 64, ox = 0, oy = 0 },
            a3_dmg = { 0.5, 0.75, 0.5, 1, w = 64, h = 64, ox = 0, oy = 0 },
            a4_dmg = { 0.75, 1, 0.5, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_obstacle_ruins = {
        id = "AFA-ENV-OB2", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_obstacle_ruins",
        scope = "c3", bytes = 524288,
        w = 256, h = 128, ox = 64, oy = 0,
        cells = {
            ruin_1 = { 0, 0.5, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
            ruin_2 = { 0.5, 1, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
        },
    },
    afa_obstacle_wall = {
        id = "AFA-ENV-OB3", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_obstacle_wall",
        scope = "c4", bytes = 262144,
        w = 128, h = 128, ox = 0, oy = -32,
        cells = {
            wall = { 0, 1, 0, 0.5, w = 128, h = 64, ox = 0, oy = 0 },
            wall_dmg = { 0, 1, 0.5, 1, w = 128, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_props_c1 = {
        id = "AFA-ENV-1C", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_props_c1",
        scope = "c1", bytes = 1048576,
        w = 256, h = 256, ox = 64, oy = -64,
        cells = {
            prop_1 = { 0, 0.5, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            prop_2 = { 0.5, 1, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            prop_3 = { 0, 0.5, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
            prop_4 = { 0.5, 1, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
        },
    },
    afa_props_c2 = {
        id = "AFA-ENV-2C", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_props_c2",
        scope = "c2", bytes = 1048576,
        w = 256, h = 256, ox = 64, oy = -64,
        cells = {
            prop_1 = { 0, 0.5, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            prop_2 = { 0.5, 1, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            prop_3 = { 0, 0.5, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
            prop_4 = { 0.5, 1, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
        },
    },
    afa_props_c3 = {
        id = "AFA-ENV-3C", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_props_c3",
        scope = "c3", bytes = 1048576,
        w = 256, h = 256, ox = 64, oy = -64,
        cells = {
            prop_1 = { 0, 0.5, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            prop_2 = { 0.5, 1, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            prop_3 = { 0, 0.5, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
            prop_4 = { 0.5, 1, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
        },
    },
    afa_props_c4 = {
        id = "AFA-ENV-4C", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_props_c4",
        scope = "c4", bytes = 1048576,
        w = 256, h = 256, ox = 64, oy = -64,
        cells = {
            prop_1 = { 0, 0.5, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            prop_2 = { 0.5, 1, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            prop_3 = { 0, 0.5, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
            prop_4 = { 0.5, 1, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
        },
    },
    afa_props_c5 = {
        id = "AFA-ENV-5C", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_props_c5",
        scope = "c5", bytes = 1048576,
        w = 256, h = 256, ox = 64, oy = -64,
        cells = {
            prop_1 = { 0, 0.5, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            prop_2 = { 0.5, 1, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            prop_3 = { 0, 0.5, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
            prop_4 = { 0.5, 1, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
        },
    },
    afa_setpiece_argus = {
        id = "AFA-ENV-1D", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\env\\afa_setpiece_argus",
        scope = "c1", bytes = 1048576,
        w = 256, h = 256, ox = 0, oy = 0,
    },
    afa_fx_explosion_l = {
        id = "AFA-FX-02", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\fx\\afa_fx_explosion_l",
        scope = "bigfx", bytes = 2097152,
        w = 512, h = 256, ox = 192, oy = -64,
        cells = {
            f1 = { 0, 0.25, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            f2 = { 0.25, 0.5, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            f3 = { 0.5, 0.75, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            f4 = { 0.75, 1, 0, 0.5, w = 128, h = 128, ox = 0, oy = 0 },
            f5 = { 0, 0.25, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
            f6 = { 0.25, 0.5, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
            f7 = { 0.5, 0.75, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
            f8 = { 0.75, 1, 0.5, 1, w = 128, h = 128, ox = 0, oy = 0 },
        },
    },
    afa_fx_explosion_s = {
        id = "AFA-FX-01", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\fx\\afa_fx_explosion_s",
        scope = "game", bytes = 1048576,
        w = 256, h = 256, ox = 96, oy = -96,
        cells = {
            f1 = { 0, 0.25, 0, 0.25, w = 64, h = 64, ox = 0, oy = 0 },
            f2 = { 0.25, 0.5, 0, 0.25, w = 64, h = 64, ox = 0, oy = 0 },
            f3 = { 0.5, 0.75, 0, 0.25, w = 64, h = 64, ox = 0, oy = 0 },
            f4 = { 0.75, 1, 0, 0.25, w = 64, h = 64, ox = 0, oy = 0 },
            f5 = { 0, 0.25, 0.25, 0.5, w = 64, h = 64, ox = 0, oy = 0 },
            f6 = { 0.25, 0.5, 0.25, 0.5, w = 64, h = 64, ox = 0, oy = 0 },
            f7 = { 0.5, 0.75, 0.25, 0.5, w = 64, h = 64, ox = 0, oy = 0 },
            f8 = { 0.75, 1, 0.25, 0.5, w = 64, h = 64, ox = 0, oy = 0 },
            f9 = { 0, 0.25, 0.5, 0.75, w = 64, h = 64, ox = 0, oy = 0 },
            f10 = { 0.25, 0.5, 0.5, 0.75, w = 64, h = 64, ox = 0, oy = 0 },
            f11 = { 0.5, 0.75, 0.5, 0.75, w = 64, h = 64, ox = 0, oy = 0 },
            f12 = { 0.75, 1, 0.5, 0.75, w = 64, h = 64, ox = 0, oy = 0 },
            f13 = { 0, 0.25, 0.75, 1, w = 64, h = 64, ox = 0, oy = 0 },
            f14 = { 0.25, 0.5, 0.75, 1, w = 64, h = 64, ox = 0, oy = 0 },
            f15 = { 0.5, 0.75, 0.75, 1, w = 64, h = 64, ox = 0, oy = 0 },
            f16 = { 0.75, 1, 0.75, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_fx_glow = {
        id = "AFA-FX-07", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\fx\\afa_fx_glow",
        scope = "game", bytes = 65536,
        w = 64, h = 64, ox = 0, oy = 0,
    },
    afa_fx_lightwave = {
        id = "AFA-FX-04", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\fx\\afa_fx_lightwave",
        scope = "game", bytes = 1048576,
        w = 256, h = 256, ox = 0, oy = 0,
    },
    afa_fx_mark = {
        id = "AFA-FX-10", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\fx\\afa_fx_mark",
        scope = "game", bytes = 65536,
        w = 64, h = 64, ox = 0, oy = 0,
    },
    afa_fx_particles = {
        id = "AFA-FX-06", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\fx\\afa_fx_particles",
        scope = "game", bytes = 65536,
        w = 64, h = 64, ox = 16, oy = -16,
        cells = {
            ember = { 0, 0.5, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            light_shard = { 0.5, 1, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            debris = { 0, 0.5, 0.5, 1, w = 32, h = 32, ox = 0, oy = 0 },
            smoke = { 0.5, 1, 0.5, 1, w = 32, h = 32, ox = 0, oy = 0 },
        },
    },
    afa_fx_shockwave = {
        id = "AFA-FX-09", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\fx\\afa_fx_shockwave",
        scope = "game", bytes = 262144,
        w = 128, h = 128, ox = 0, oy = 0,
    },
    afa_fx_sparks = {
        id = "AFA-FX-03", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\fx\\afa_fx_sparks",
        scope = "game", bytes = 65536,
        w = 128, h = 32, ox = 48, oy = 0,
        cells = {
            f1 = { 0, 0.25, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
            f2 = { 0.25, 0.5, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
            f3 = { 0.5, 0.75, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
            f4 = { 0.75, 1, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
        },
    },
    afa_fx_vortex = {
        id = "AFA-FX-08", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\fx\\afa_fx_vortex",
        scope = "game", bytes = 262144,
        w = 128, h = 128, ox = 0, oy = 0,
    },
    afa_fx_warning = {
        id = "AFA-FX-05", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\fx\\afa_fx_warning",
        scope = "game", bytes = 65536,
        w = 64, h = 64, ox = 0, oy = 0,
    },
    afa_logo = {
        id = "AFA-UI-01", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\logo\\afa_logo",
        scope = "menu", bytes = 1048576,
        w = 256, h = 256, ox = 0, oy = 0,
    },
    afa_map_c1 = {
        id = "AFA-UI-05-1", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\map\\afa_map_c1",
        scope = "map", bytes = 4928000,
        w = 700, h = 440, ox = 0, oy = 0,
    },
    afa_map_c2 = {
        id = "AFA-UI-05-2", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\map\\afa_map_c2",
        scope = "map", bytes = 4928000,
        w = 700, h = 440, ox = 0, oy = 0,
    },
    afa_map_c3 = {
        id = "AFA-UI-05-3", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\map\\afa_map_c3",
        scope = "map", bytes = 4928000,
        w = 700, h = 440, ox = 0, oy = 0,
    },
    afa_map_c4 = {
        id = "AFA-UI-05-4", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\map\\afa_map_c4",
        scope = "map", bytes = 4928000,
        w = 700, h = 440, ox = 0, oy = 0,
    },
    afa_map_c5 = {
        id = "AFA-UI-05-5", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\map\\afa_map_c5",
        scope = "map", bytes = 4928000,
        w = 700, h = 440, ox = 0, oy = 0,
    },
    afa_pickups = {
        id = "AFA-PU-01", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\pickups\\afa_pickups",
        scope = "game", bytes = 262144,
        w = 256, h = 64, ox = 112, oy = -16,
        cells = {
            rapid = { 0, 0.125, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            multi = { 0.125, 0.25, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            damage = { 0.25, 0.375, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            shield_regen = { 0.375, 0.5, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            repair = { 0.5, 0.625, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            invuln = { 0.625, 0.75, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            matrix_charge = { 0.75, 0.875, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            light_pulse = { 0.875, 1, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            argunit_f1 = { 0, 0.125, 0.5, 1, w = 32, h = 32, ox = 0, oy = 0 },
            argunit_f2 = { 0.125, 0.25, 0.5, 1, w = 32, h = 32, ox = 0, oy = 0 },
            argunit_f3 = { 0.25, 0.375, 0.5, 1, w = 32, h = 32, ox = 0, oy = 0 },
            argunit_f4 = { 0.375, 0.5, 0.5, 1, w = 32, h = 32, ox = 0, oy = 0 },
        },
    },
    afa_beam_player = {
        id = "AFA-PL-09", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_beam_player",
        scope = "game", bytes = 65536,
        w = 32, h = 128, ox = 0, oy = -64,
        cells = {
            cap_start = { 0, 1, 0.75, 1, w = 32, h = 32, ox = 0, oy = 16 },
            middle_tile = { 0, 1, 0.25, 0.75, w = 32, h = 64, ox = 0, oy = 0 },
            cap_end = { 0, 1, 0, 0.25, w = 32, h = 32, ox = 0, oy = 16 },
        },
    },
    afa_bullets_player = {
        id = "AFA-PL-08", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_bullets_player",
        scope = "game", bytes = 131072,
        w = 128, h = 64, ox = 64, oy = -32,
        cells = {
            main_bolt = { 0, 0.0625, 0, 0.375, w = 8, h = 24, ox = 0, oy = 0 },
            side_bolt = { 0.0625, 0.125, 0, 0.25, w = 8, h = 16, ox = 0, oy = 0 },
            spread_pellet = { 0.125, 0.1875, 0, 0.125, w = 8, h = 8, ox = 0, oy = 0 },
            homing_shard = { 0.1875, 0.25, 0, 0.25, w = 8, h = 16, ox = 0, oy = 0 },
            naaru_spark = { 0.25, 0.375, 0, 0.25, w = 16, h = 16, ox = 0, oy = 0 },
            main_bolt_lvl5 = { 0.375, 0.5, 0, 0.5, w = 16, h = 32, ox = 0, oy = 0 },
        },
    },
    afa_hitbox_marker = {
        id = "AFA-PL-10", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_hitbox_marker",
        scope = "game", bytes = 4096,
        w = 16, h = 16, ox = 0, oy = 0,
    },
    afa_matrix_core = {
        id = "AFA-PL-07", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_matrix_core",
        scope = "game", bytes = 65536,
        w = 64, h = 64, ox = 0, oy = 0,
    },
    afa_mod_light = {
        id = "AFA-PL-05", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_mod_light",
        scope = "game", bytes = 16384,
        w = 32, h = 32, ox = 0, oy = 2,
    },
    afa_mod_side = {
        id = "AFA-PL-03", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_mod_side",
        scope = "game", bytes = 16384,
        w = 32, h = 32, ox = 0, oy = 4,
    },
    afa_mod_spread = {
        id = "AFA-PL-04", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_mod_spread",
        scope = "game", bytes = 16384,
        w = 32, h = 32, ox = 0, oy = 6,
    },
    afa_shield = {
        id = "AFA-PL-06", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_shield",
        scope = "game", bytes = 131072,
        w = 128, h = 64, ox = 32, oy = 0,
        cells = {
            active = { 0, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            hit = { 0.5, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_vindikaar = {
        id = "AFA-PL-01", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_vindikaar",
        scope = "game", bytes = 65536,
        w = 64, h = 64, ox = 0, oy = 2,
    },
    afa_vindikaar_damage = {
        id = "AFA-PL-12", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_vindikaar_damage",
        scope = "game", bytes = 131072,
        w = 128, h = 64, ox = 32, oy = 2,
        cells = {
            light = { 0, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            heavy = { 0.5, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_vindikaar_engine = {
        id = "AFA-PL-02", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_vindikaar_engine",
        scope = "game", bytes = 65536,
        w = 128, h = 32, ox = 48, oy = -13,
        cells = {
            f1 = { 0, 0.25, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
            f2 = { 0.25, 0.5, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
            f3 = { 0.5, 0.75, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
            f4 = { 0.75, 1, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
        },
    },
    afa_vindikaar_hangar = {
        id = "AFA-PL-11", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_vindikaar_hangar",
        scope = "hangar", bytes = 1048576,
        w = 256, h = 256, ox = 0, oy = 0,
    },
    afa_yard_mod_light = {
        id = "AFA-PL-15", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_yard_mod_light",
        scope = "hangar", bytes = 262144,
        w = 128, h = 128, ox = 0, oy = 8,
    },
    afa_yard_mod_side = {
        id = "AFA-PL-13", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_yard_mod_side",
        scope = "hangar", bytes = 262144,
        w = 128, h = 128, ox = 0, oy = 16,
    },
    afa_yard_mod_spread = {
        id = "AFA-PL-14", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\afa_yard_mod_spread",
        scope = "hangar", bytes = 262144,
        w = 128, h = 128, ox = 0, oy = 24,
    },
    afa_bullets_enemy = {
        id = "AFA-EN-P1", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\projectiles\\afa_bullets_enemy",
        scope = "game", bytes = 262144,
        w = 128, h = 128, ox = 64, oy = -64,
        cells = {
            orb_s = { 0, 0.0625, 0, 0.0625, w = 8, h = 8, ox = 0, oy = 0 },
            orb_m = { 0.0625, 0.1875, 0, 0.125, w = 16, h = 16, ox = 0, oy = 0 },
            orb_l = { 0.1875, 0.4375, 0, 0.25, w = 32, h = 32, ox = 0, oy = 0 },
            ring_m = { 0.4375, 0.5625, 0, 0.125, w = 16, h = 16, ox = 0, oy = 0 },
            rice = { 0.5625, 0.625, 0, 0.125, w = 8, h = 16, ox = 0, oy = 0 },
            arrow = { 0.625, 0.6875, 0, 0.125, w = 8, h = 16, ox = 0, oy = 0 },
            star = { 0.6875, 0.8125, 0, 0.125, w = 16, h = 16, ox = 0, oy = 0 },
            shard = { 0.8125, 0.875, 0, 0.125, w = 8, h = 16, ox = 0, oy = 0 },
            orb_m_glow = { 0, 0.25, 0.25, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            spawn_flash = { 0.25, 0.5, 0.25, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
        },
    },
    afa_laser_enemy = {
        id = "AFA-EN-P2", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\projectiles\\afa_laser_enemy",
        scope = "game", bytes = 65536,
        w = 32, h = 128, ox = 0, oy = -64,
        cells = {
            cap_start = { 0, 1, 0, 0.25, w = 32, h = 32, ox = 0, oy = -16 },
            middle_tile = { 0, 1, 0.25, 0.75, w = 32, h = 64, ox = 0, oy = 0 },
            cap_end = { 0, 1, 0.75, 1, w = 32, h = 32, ox = 0, oy = 16 },
        },
    },
    afa_brief_bg = {
        id = "AFA-UI-17", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_brief_bg",
        scope = "brief", bytes = 5098880,
        w = 620, h = 514, ox = 0, oy = 0,
    },
    afa_chapter_emblems = {
        id = "AFA-UI-11", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_chapter_emblems",
        scope = "game", bytes = 327680,
        w = 320, h = 64, ox = 128, oy = 0,
        cells = {
            chapter_1 = { 0, 0.2, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            chapter_2 = { 0.2, 0.4, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            chapter_3 = { 0.4, 0.6, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            chapter_4 = { 0.6, 0.8, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            chapter_5 = { 0.8, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_exarch = {
        id = "AFA-UI-18", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_exarch",
        scope = "brief", bytes = 953856,
        w = 184, h = 324, ox = 0, oy = 0,
    },
    afa_exarch_faces = {
        id = "AFA-UI-19", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_exarch_faces",
        scope = "game", bytes = 1048576,
        w = 512, h = 128, ox = 192, oy = 0,
        cells = {
            calm = { 0, 0.25, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
            stern = { 0.25, 0.5, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
            worried = { 0.5, 0.75, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
            proud = { 0.75, 1, 0, 1, w = 128, h = 128, ox = 0, oy = 0 },
        },
    },
    afa_hud_atlas = {
        id = "AFA-UI-09", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_hud_atlas",
        scope = "game", bytes = 262144,
        w = 256, h = 64, ox = 128, oy = -32,
        cells = {
            hull_pip_full = { 0, 0.125, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            hull_pip_empty = { 0.125, 0.25, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            shield_pip_full = { 0.25, 0.375, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            shield_pip_empty = { 0.375, 0.5, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            wave_full = { 0.5, 0.625, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            wave_empty = { 0.625, 0.75, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            boss_marker = { 0.75, 0.875, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            phase_pip = { 0.875, 1, 0, 0.5, w = 32, h = 32, ox = 0, oy = 0 },
            bar_frame_boss = { 0, 1, 0.5, 0.78125, w = 256, h = 18, ox = 128, oy = 0 },
            bar_fill_boss = { 0, 1, 0.84375, 0.96875, w = 256, h = 8, ox = 128, oy = 0 },
        },
    },
    afa_hud_matrix = {
        id = "AFA-UI-20", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_hud_matrix",
        scope = "game", bytes = 204800,
        w = 64, h = 200, ox = 16, oy = 0,
        cells = {
            frame = { 0, 0.5, 0, 1, w = 32, h = 200, ox = 0, oy = 0 },
            fill = { 0.5, 1, 0, 1, w = 32, h = 200, ox = 0, oy = 0 },
        },
    },
    afa_icons_abilities = {
        id = "AFA-UI-07", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_icons_abilities",
        scope = "hangar", bytes = 262144,
        w = 256, h = 64, ox = 96, oy = 0,
        cells = {
            lightwave = { 0, 0.25, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            naaru = { 0.25, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            bastion = { 0.5, 0.75, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            argunit = { 0.75, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_icons_upgrades = {
        id = "AFA-UI-06", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_icons_upgrades",
        scope = "hangar", bytes = 524288,
        w = 512, h = 64, ox = 224, oy = 0,
        cells = {
            main_gun = { 0, 0.125, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            side_guns = { 0.125, 0.25, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            spread_gun = { 0.25, 0.375, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            light_cannon = { 0.375, 0.5, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            shield_gen = { 0.5, 0.625, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            hull = { 0.625, 0.75, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            engine = { 0.75, 0.875, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
            matrix_core = { 0.875, 1, 0, 1, w = 64, h = 64, ox = 0, oy = 0 },
        },
    },
    afa_menu_bg = {
        id = "AFA-UI-03", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_menu_bg",
        scope = "menu", bytes = 3143360,
        w = 418, h = 470, ox = 0, oy = 0,
    },
    afa_yard_bg = {
        id = "AFA-UI-04", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_yard_bg",
        scope = "hangar", bytes = 5098880,
        w = 620, h = 514, ox = 0, oy = 0,
    },
    afa_yard_btn = {
        id = "AFA-UI-13", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_yard_btn",
        scope = "hangar", bytes = 140800,
        w = 220, h = 40, ox = 0, oy = 0,
        cells = {
            left = { 0, 0.109091, 0, 1, w = 24, h = 40, ox = 0, oy = 0 },
            mid = { 0.109091, 0.890909, 0, 1, w = 172, h = 40, ox = 0, oy = 0 },
            right = { 0.890909, 1, 0, 1, w = 24, h = 40, ox = 0, oy = 0 },
        },
    },
    afa_yard_card = {
        id = "AFA-UI-16", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_yard_card",
        scope = "hangar", bytes = 824064,
        w = 348, h = 148, ox = 0, oy = 0,
    },
    afa_yard_pip = {
        id = "AFA-UI-15", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_yard_pip",
        scope = "hangar", bytes = 32768,
        w = 64, h = 32, ox = 16, oy = 0,
        cells = {
            full = { 0, 0.5, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
            empty = { 0.5, 1, 0, 1, w = 32, h = 32, ox = 0, oy = 0 },
        },
    },
    afa_yard_tile = {
        id = "AFA-UI-14", path = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\afa_yard_tile",
        scope = "game", bytes = 165888,
        w = 144, h = 72, ox = 36, oy = 0,
        cells = {
            idle = { 0, 0.5, 0, 1, w = 72, h = 72, ox = 0, oy = 0 },
            chosen = { 0.5, 1, 0, 1, w = 72, h = 72, ox = 0, oy = 0 },
        },
    },
}

--- Asset oder Fehler (Tippfehler im Renderer sollen sofort auffallen).
function M.Get(name)
    local a = M.assets[name]
    if not a then error("AFA_Media: unbekanntes Asset " .. tostring(name), 2) end
    return a
end

--- Asset zur Asset-ID (Daten nennen IDs, z. B. Gegner „AFA-EN-01“) oder nil, wenn nicht eingebaut.
local byId = {}
for name, a in pairs(M.assets) do a.name = name; byId[a.id] = a end
function M.ById(id) return byId[id] end

--- Zelle eines Atlas oder Fehler.
function M.Cell(name, cell)
    local c = M.Get(name).cells
    c = c and c[cell]
    if not c then error("AFA_Media: unbekannte Zelle " .. tostring(name) .. "." .. tostring(cell), 2) end
    return c
end

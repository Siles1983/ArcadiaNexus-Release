local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Nachschub und Warteschleife (Remaster, Schritt 1)
    Games/ArgusFinalAssault/Data/Reserve.lua

    Konzept: docs/GDD/ArgusFinalAssault/Remaster/01_GDD.md §3. Alle Zahlen sind Startwerte [B]. Ablauf: Sim/Reserve.lua.
    Ein Level schaltet mit reserve = false den Nachschub und mit waveHold = false die Warteschleife ab.

    chapters[Kapitel] = Liste von Gruppen, Gruppe = Liste von Einflügen:
        { enemy, path, count, interval, delay, mirror, formation, from, to }
        from/to = Stufen 1–3, in denen der Einflug dabei ist (Standard 1 bis 3), delay = s nach dem Start der Gruppe.
    Nur Gegner, die der Spieler aus Kapitel I kennt und die keine Mission zählt (keine Minen, Bodenziele, Tanker).
    Nie von unten: Das trifft den Spieler ohne Ansage im Rücken.
]]

local Data = ArcadiaNexus.AFA_Data

local WEDGE = { { -40, 0 }, { 0, 20 }, { 40, 0 } }
local WIDE = { { -90, 0 }, { 90, 0 } }
local LINE = { { -120, 0 }, { -60, 0 }, { 0, 0 }, { 60, 0 }, { 120, 0 } }

Data.Reserve = {
    minGap = 4,             -- s bis zum nächsten festen Ereignis, sonst kein Nachschub mehr
    bossGap = 8,            -- dasselbe vor einem Boss
    bossLead = 4,           -- Einblendung oder Räumen so kurz vor dem Boss gehört zum Boss
    quiet = 0.3,            -- s, die das Feld (fast) leer sein muss
    left = 1, leftHp = 100, -- höchstens so viele Gegner übrig, jeder mit höchstens so vielen LP (Typwert)
    beatenPerStage = 2,     -- vollständig abgeschossene Gruppen je Stufe
    stages = 3,
    scoreShare = 0.15,      -- Punkte aus Nachschub höchstens dieser Anteil der Höchstpunktzahl des Levels
    holdMax = 10,           -- Warteschleife: s je Welle höchstens
    holdHp = 60,            -- Warteschleife ab so vielen verbliebenen LP im Feld

    chapters = {
        [1] = {
            {
                { enemy = "en01", path = "pth_dive_l", count = 4, interval = 0.6 },
                { enemy = "en01", path = "pth_dive_l", count = 4, interval = 0.6, mirror = true, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 1, from = 3 },
            },
            {
                { enemy = "en06", path = "pth_waypoints_zig", count = 8, interval = 0.25 },
                { enemy = "en03", path = "pth_chase", count = 2, interval = 1, delay = 1, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 1.5, from = 3 },
            },
            {
                { enemy = "en01", path = "pth_straight_down", formation = WEDGE },
                { enemy = "en03", path = "pth_side_l", count = 2, interval = 0.8, delay = 1, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", formation = WIDE, delay = 1.5, from = 3 },
            },
            {
                { enemy = "en01", path = "pth_side_l", count = 4, interval = 0.6 },
                { enemy = "en03", path = "pth_side_l", count = 3, interval = 0.8, mirror = true, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 1.5, from = 3 },
            },
            {
                { enemy = "en01", path = "pth_straight_down", formation = LINE },
                { enemy = "en03", path = "pth_chase", count = 2, interval = 1, delay = 1, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 1.5, from = 3 },
            },
        },
        [2] = {
            {
                { enemy = "en01", path = "pth_side_cross", count = 5, interval = 0.5 },
                { enemy = "en03", path = "pth_chase", count = 2, interval = 1, delay = 1, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 1.5, from = 3 },
            },
            {
                { enemy = "en06", path = "pth_waypoints_zig", count = 10, interval = 0.25 },
                { enemy = "en03", path = "pth_side_l", count = 2, interval = 0.8, delay = 1, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", formation = WIDE, delay = 1.5, from = 3 },
            },
            {
                { enemy = "en01", path = "pth_dive_l", count = 4, interval = 0.6 },
                { enemy = "en01", path = "pth_straight_down", formation = WEDGE, delay = 1 },
                { enemy = "en03", path = "pth_chase", count = 3, interval = 0.9, delay = 1.5, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 2, from = 3 },
            },
            {
                { enemy = "en03", path = "pth_side_l", count = 2, interval = 0.8 },
                { enemy = "en01", path = "pth_side_l", count = 4, interval = 0.6, mirror = true },
                { enemy = "en03", path = "pth_side_l", count = 2, interval = 0.8, delay = 2, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", formation = WIDE, delay = 1.5, from = 3 },
            },
            {
                { enemy = "en01", path = "pth_straight_down", formation = LINE },
                { enemy = "en06", path = "pth_waypoints_zig", count = 8, interval = 0.25, delay = 0.5, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 1.5, from = 3 },
            },
        },
        [3] = {
            {
                { enemy = "en03", path = "pth_chase", count = 3, interval = 0.9 },
                { enemy = "en01", path = "pth_dive_l", count = 4, interval = 0.6, delay = 0.5, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 1.5, from = 3 },
            },
            {
                { enemy = "en01", path = "pth_side_cross", count = 5, interval = 0.5 },
                { enemy = "en03", path = "pth_side_l", count = 3, interval = 0.8, delay = 0.5, mirror = true, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", formation = WIDE, delay = 1.5, from = 3 },
            },
            {
                { enemy = "en06", path = "pth_waypoints_zig", count = 12, interval = 0.25 },
                { enemy = "en01", path = "pth_straight_down", formation = WEDGE, delay = 1.5, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 2, from = 3 },
            },
            {
                { enemy = "en01", path = "pth_dive_l", count = 4, interval = 0.6 },
                { enemy = "en01", path = "pth_dive_l", count = 4, interval = 0.6, mirror = true },
                { enemy = "en03", path = "pth_chase", count = 2, interval = 1, delay = 1.5, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 2, from = 3 },
            },
            {
                { enemy = "en02", path = "pth_enter_hover_exit" },
                { enemy = "en01", path = "pth_side_l", count = 3, interval = 0.6, delay = 0.5 },
                { enemy = "en03", path = "pth_side_l", count = 3, interval = 0.8, delay = 1, mirror = true, from = 2 },
                { enemy = "en06", path = "pth_waypoints_zig", count = 8, interval = 0.25, delay = 2, from = 3 },
            },
        },
        [4] = {
            {
                { enemy = "en02", path = "pth_enter_hover_exit" },
                { enemy = "en01", path = "pth_dive_l", count = 4, interval = 0.6, delay = 0.5 },
                { enemy = "en03", path = "pth_chase", count = 2, interval = 1, delay = 1.5, from = 2 },
                { enemy = "en02", path = "pth_side_l", delay = 2.5, from = 3 },
            },
            {
                { enemy = "en03", path = "pth_side_l", count = 3, interval = 0.8 },
                { enemy = "en03", path = "pth_side_l", count = 3, interval = 0.8, mirror = true, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 1.5, from = 3 },
            },
            {
                { enemy = "en06", path = "pth_waypoints_zig", count = 12, interval = 0.25 },
                { enemy = "en01", path = "pth_side_cross", count = 5, interval = 0.5, delay = 1, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", formation = WIDE, delay = 2, from = 3 },
            },
            {
                { enemy = "en01", path = "pth_straight_down", formation = LINE },
                { enemy = "en03", path = "pth_chase", count = 3, interval = 0.9, delay = 1, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 2, from = 3 },
            },
            {
                { enemy = "en01", path = "pth_side_l", count = 4, interval = 0.6 },
                { enemy = "en01", path = "pth_side_l", count = 4, interval = 0.6, mirror = true },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 1, from = 2 },
                { enemy = "en03", path = "pth_chase", count = 2, interval = 1, delay = 2, from = 3 },
            },
        },
        [5] = {
            {
                { enemy = "en03", path = "pth_side_l", count = 3, interval = 0.8 },
                { enemy = "en01", path = "pth_side_l", count = 4, interval = 0.6, mirror = true },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 1, from = 2 },
                { enemy = "en02", path = "pth_side_l", delay = 2.5, from = 3 },
            },
            {
                { enemy = "en01", path = "pth_side_cross", count = 6, interval = 0.5 },
                { enemy = "en03", path = "pth_chase", count = 2, interval = 1, delay = 1.5, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 2, from = 3 },
            },
            {
                { enemy = "en06", path = "pth_waypoints_zig", count = 12, interval = 0.25 },
                { enemy = "en03", path = "pth_chase", count = 3, interval = 0.9, delay = 1, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", formation = WIDE, delay = 2, from = 3 },
            },
            {
                { enemy = "en02", path = "pth_enter_hover_exit", formation = WIDE },
                { enemy = "en01", path = "pth_straight_down", formation = WEDGE, delay = 1 },
                { enemy = "en03", path = "pth_side_l", count = 3, interval = 0.8, delay = 1.5, from = 2 },
                { enemy = "en06", path = "pth_waypoints_zig", count = 8, interval = 0.25, delay = 2, from = 3 },
            },
            {
                { enemy = "en01", path = "pth_dive_l", count = 5, interval = 0.5 },
                { enemy = "en01", path = "pth_dive_l", count = 5, interval = 0.5, mirror = true },
                { enemy = "en03", path = "pth_side_l", count = 3, interval = 0.8, delay = 1.5, from = 2 },
                { enemy = "en02", path = "pth_enter_hover_exit", delay = 2, from = 3 },
            },
        },
    },
}

--[[
    ArcadiaNexus – UI/Core/ProfileThemes.lua
    Themes des Arcadia-Profils (docs/GDD/Arcadia Profile/01_GDD.md §7 und §8): Farben und gemalte Rahmen.

    Gewählt wird beim Anpassen (Stats_Customize.lua), gespeichert in ProfileLookStore.theme, gezeichnet in Stats_UI.lua.
    Ein weiteres Theme braucht hier einen Eintrag, seinen Namen in UI/Core/Language.lua und seine Bilder.

    UI.ProfileThemes:Register{
        id, order, labelKey (UI-Schlüssel)
        colors = nur Abweichungen von „classic“ (Felder siehe dort)
        art    = { box, hero, avatar } Bildpfade; ohne art gilt der Rahmen des WoW-Clients in den Farben des Themes
    }
    Bilder: box 1024 × 512 (Mitte durchsichtig), hero 1024 × 128 (genutzt oben 1024 × 89), avatar 128 × 128 (rundes Loch).

    API: PT:GetAll(), PT:Get() → gewähltes Theme, unbekannt oder keins: „classic“
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI = ArcadiaNexus.UI
local PT = {}
UI.ProfileThemes = PT

PT.HERO_V = 89 / 128   -- so viel der Höhe des Kopfbilds ist bemalt

local CLASSIC = "classic"
local all, byId = {}, {}

function PT:Register(theme)
    assert(theme.id and not byId[theme.id], "Theme ohne id oder doppelt")
    local base = byId[CLASSIC]
    if base then setmetatable(theme.colors, { __index = base.colors }) end
    byId[theme.id] = theme
    all[#all + 1] = theme
    table.sort(all, function(a, b) return a.order < b.order end)
end

function PT:GetAll() return all end

function PT:Get()
    return byId[ArcadiaNexus.ProfileLookStore.Get().theme] or byId[CLASSIC]
end

PT:Register({
    id = CLASSIC, order = 10, labelKey = "stats_theme_classic",
    colors = {
        frame    = { 0.90, 0.75, 0.30, 1 },     -- Rahmen von Kopf, Avatar, Boxen, Verlauf und Postfach
        back     = { 0.05, 0.05, 0.08, 0.85 },  -- Grund von Kopf und Boxen
        inner    = { 0.42, 0.34, 0.18, 0.85 },  -- Rahmen von Leisten, Zeilen und Bildern in den Boxen
        divider  = { 0.35, 0.28, 0.18, 0.70 },
        title    = { 1.00, 0.843, 0.00 },       -- Überschrift einer Box
        header   = { 1.00, 0.82, 0.00 },        -- Zwischenüberschrift, aktiver Titel
        label    = { 0.85, 0.78, 0.60 },
        hover    = { 1.00, 0.95, 0.55 },
        xp       = { 0.00, 0.70, 0.10 },        -- EXP-Leiste im Kopf
        xpText   = { 1.00, 0.82, 0.00 },
        progress = { 0.10, 0.60, 1.00 },        -- Leiste „Nächster Titel“
    },
})

-- Kupfer und Glut auf dunklem Grau.
PT:Register({
    id = "ironforge", order = 20, labelKey = "stats_theme_ironforge",
    colors = {
        frame    = { 0.80, 0.47, 0.24, 1 },
        back     = { 0.08, 0.07, 0.07, 0.90 },
        inner    = { 0.52, 0.34, 0.22, 0.90 },
        divider  = { 0.58, 0.34, 0.18, 0.75 },
        title    = { 1.00, 0.67, 0.32 },
        header   = { 1.00, 0.67, 0.32 },
        label    = { 0.84, 0.79, 0.74 },
        hover    = { 1.00, 0.90, 0.70 },
        xp       = { 0.78, 0.34, 0.06 },
        xpText   = { 1.00, 0.95, 0.86 },
        progress = { 0.78, 0.34, 0.06 },
    },
    art = {
        box    = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_ironforge_box",
        hero   = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_ironforge_hero",
        avatar = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_ironforge_avatar",
    },
})

-- Moosgrün und helles Gold auf dunklem Grün.
PT:Register({
    id = "emerald", order = 30, labelKey = "stats_theme_emerald",
    colors = {
        frame    = { 0.55, 0.66, 0.30, 1 },
        back     = { 0.05, 0.09, 0.06, 0.90 },
        inner    = { 0.36, 0.44, 0.24, 0.90 },
        divider  = { 0.44, 0.50, 0.26, 0.75 },
        title    = { 0.93, 0.84, 0.51 },
        header   = { 0.93, 0.84, 0.51 },
        label    = { 0.80, 0.84, 0.74 },
        hover    = { 1.00, 0.97, 0.78 },
        xp       = { 0.23, 0.54, 0.24 },
        xpText   = { 1.00, 1.00, 0.90 },
        progress = { 0.23, 0.54, 0.24 },
    },
    art = {
        box    = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_emerald_box",
        hero   = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_emerald_hero",
        avatar = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_emerald_avatar",
    },
})

-- Violetter Lack und Altgold auf Nachtviolett.
PT:Register({
    id = "darkmoon", order = 40, labelKey = "stats_theme_darkmoon",
    colors = {
        frame    = { 0.62, 0.44, 0.80, 1 },
        back     = { 0.08, 0.055, 0.11, 0.90 },
        inner    = { 0.44, 0.33, 0.53, 0.90 },
        divider  = { 0.54, 0.41, 0.59, 0.75 },
        title    = { 1.00, 0.84, 0.44 },
        header   = { 1.00, 0.84, 0.44 },
        label    = { 0.84, 0.80, 0.89 },
        hover    = { 1.00, 0.95, 0.78 },
        xp       = { 0.48, 0.29, 0.70 },
        xpText   = { 1.00, 0.97, 0.90 },
        progress = { 0.48, 0.29, 0.70 },
    },
    art = {
        box    = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_darkmoon_box",
        hero   = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_darkmoon_hero",
        avatar = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_darkmoon_avatar",
    },
})

-- Eisblau und Froststahl auf Nachtblau.
PT:Register({
    id = "icecrown", order = 50, labelKey = "stats_theme_icecrown",
    colors = {
        frame    = { 0.45, 0.68, 0.86, 1 },
        back     = { 0.05, 0.07, 0.10, 0.90 },
        inner    = { 0.33, 0.44, 0.55, 0.90 },
        divider  = { 0.38, 0.51, 0.63, 0.75 },
        title    = { 0.75, 0.89, 0.98 },
        header   = { 0.75, 0.89, 0.98 },
        label    = { 0.78, 0.82, 0.87 },
        hover    = { 0.94, 0.99, 1.00 },
        xp       = { 0.20, 0.48, 0.70 },
        xpText   = { 0.96, 0.99, 1.00 },
        progress = { 0.20, 0.48, 0.70 },
    },
    art = {
        box    = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_icecrown_box",
        hero   = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_icecrown_hero",
        avatar = "Interface/AddOns/ArcadiaNexus/UI/Assets/Profile/an_profile_icecrown_avatar",
    },
})

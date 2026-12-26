local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – Games/ShellGame/Catalog.lua
    Kugel- und Becherkatalog an einer Stelle (PLAN_ARCHITEKTUR_PAKET9 Schritt 5, U-10). Bis 1.2.7 standen beide
    Listen doppelt in Games/ShellGame/Renderer.lua und UI/GameSettings/ShellGame_SettingsPanel.lua.

    ArcadiaNexus.SHG_Catalog.BALLS         – { { key, label_key, path }, … } in Anzeigereihenfolge, "random" ohne path
    ArcadiaNexus.SHG_Catalog.BALL_PATHS    – key → Texturpfad
    ArcadiaNexus.SHG_Catalog.BALL_KEYS     – auswählbare Farben ohne "random"
    ArcadiaNexus.SHG_Catalog.THEME_GROUPS  – { { id, themes = { { key, nr, file, coords }, … } }, … }
    ArcadiaNexus.SHG_Catalog.ALL_THEMES / THEME_MAP
]]

local C = {}
ArcadiaNexus.SHG_Catalog = C

local ADDON_PATH = "Interface\\AddOns\\ArcadiaNexus\\Games\\ShellGame\\Assets\\"

C.BALLS = {
    { key = "random",  label_key = "ball_random",  path = nil },
    { key = "blue",    label_key = "ball_blue",    path = ADDON_PATH .. "gcs_ball_blue" },
    { key = "green",   label_key = "ball_green",   path = ADDON_PATH .. "gcs_ball_green" },
    { key = "red",     label_key = "ball_red",     path = ADDON_PATH .. "gcs_ball_red" },
    { key = "violett", label_key = "ball_violett", path = ADDON_PATH .. "gcs_ball_violett" },
    { key = "yellow",  label_key = "ball_yellow",  path = ADDON_PATH .. "gcs_ball_yellow" },
}
C.BALL_PATHS, C.BALL_KEYS = {}, {}
for _, e in ipairs(C.BALLS) do
    if e.path then
        C.BALL_PATHS[e.key] = e.path
        C.BALL_KEYS[#C.BALL_KEYS + 1] = e.key
    end
end

local SLOT_COORDS = {
    { 0.0, 0.5, 0.0, 0.5 }, { 0.5, 1.0, 0.0, 0.5 },
    { 0.0, 0.5, 0.5, 1.0 }, { 0.5, 1.0, 0.5, 1.0 },
}

local function MakeThemes(prefix, faction, atlasCount)
    local themes, n = {}, 1
    for atlas = 1, atlasCount do
        local file = ADDON_PATH .. faction .. "\\2x2_" .. prefix .. "_atlas_0" .. atlas
        for slot = 1, 4 do
            themes[#themes + 1] = {
                key    = faction:lower():sub(1, 3) .. "_" .. string.format("%02d", n),
                nr     = n,
                file   = file,
                coords = SLOT_COORDS[slot],
            }
            n = n + 1
        end
    end
    return themes
end

C.THEME_GROUPS = {
    { id = "alliance", themes = MakeThemes("alliance", "Alliance", 3) },
    { id = "horde",    themes = MakeThemes("horde",    "Horde",    3) },
    { id = "neutral",  themes = MakeThemes("neutral",  "Neutral",  1) },
}
C.ALL_THEMES, C.THEME_MAP = {}, {}
for _, grp in ipairs(C.THEME_GROUPS) do
    for _, t in ipairs(grp.themes) do
        C.ALL_THEMES[#C.ALL_THEMES + 1] = t
        C.THEME_MAP[t.key] = t
    end
end
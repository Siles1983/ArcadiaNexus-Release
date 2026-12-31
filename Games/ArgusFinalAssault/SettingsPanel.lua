local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Settings-Panel (Phase 4.7)
    Games/ArgusFinalAssault/SettingsPanel.lua

    GDD §14, Umsetzungsvertrag §10.1: Klang (Soundeffekte mit fünf Gruppen, Soundmenge, Musik E-10-7), Steuerung (Schussauslösung, Hitbox, Zeiger-
    Versatz), Darstellung (Effektstufe, automatische Absenkung, Bildschirmwackeln),
    Ablauf (bei Kampfbeginn pausieren, Briefings bei Wiederholung überspringen) und Spielanleitung.
    Schreibt nur über AFA_Settings:Set; „Zurücksetzen“ über AFA_Settings:Reset (GS.HandleReset frischt alles auf).
]]

local GS = ArcadiaNexus.GameSettings
local UI = ArcadiaNexus.UI
local GAME_ID = "ARGUSASSAULT"
local ROW = 28

--- Checkbox an einen Schlüssel binden (Standardwert aus AFA_Settings.DEFAULTS).
local function Check(host, content, settings, key, label, y)
    local cb = UI.CreateCheckbox(content, label, 0, y)
    cb:SetChecked(settings:Get(key) and true or false)
    cb:SetScript("OnClick", function(self) settings:Set(key, self:GetChecked() and true or false) end)
    GS.TrackCheckbox(host, cb, settings, key)
    return cb
end

--- Dropdown an einen Auswahlschlüssel binden; options = { { key, labelKey }, … }.
local function Choice(host, content, settings, L, key, label, options, w, y, tip)
    local list = {}
    for i, o in ipairs(options) do list[i] = { key = o[1], label = L[o[2]] or o[1] } end
    local getCurrent = function() return settings:Get(key) end
    local dd = UI.CreateSimpleDropdown(content, 0, y, w, label, list, getCurrent,
        function(v) settings:Set(key, v) end, tip)
    GS.TrackDropdown(host, dd, getCurrent)
    return dd
end

local function BuildArgusSettingsPanel(parent)
    local S = ArcadiaNexus.AFA_Settings
    if not S then return end
    local L = ArcadiaNexus.GetLocaleTable(GAME_ID)

    GS.Build(parent, {
        settings = S,
        locale   = L,
        layout   = "noTheme",
        sound    = {
            masterKey = "sound", masterLabel = L.opt_sound, columns = 2,
            items = {
                { key = "soundShots",    label = L.snd_shots },
                { key = "soundBlasts",   label = L.snd_blasts },
                { key = "soundShip",     label = L.snd_ship },
                { key = "soundWarnings", label = L.snd_warnings },
                { key = "soundRadio",    label = L.snd_radio },
            },
        },
        guide    = {
            sections = {
                GS.GuideSection(nil, L, { "guide_goal", "guide_move", "guide_fire", "guide_matrix", "guide_stars",
                    "guide_reserve", "guide_hangar", "guide_exarch", "guide_pause" }),
            },
        },
        extraBoxes = {
            {
                title = L.box_controls, height = 128,
                build = function(content, w, settings)
                    Choice(parent, content, settings, L, "fireMode", L.opt_fire,
                        { { "auto", "fire_auto" }, { "hold", "fire_hold" }, { "toggle", "fire_toggle" } },
                        w - 24, 0, { title = L.opt_fire, text = L.opt_fire_tip })
                    Check(parent, content, settings, "showHitbox", L.opt_hitbox, 44)
                    Check(parent, content, settings, "cursorOffset", L.opt_cursor, 44 + ROW)
                end,
            },
            {
                title = L.box_display, height = 128,
                build = function(content, w, settings)
                    Choice(parent, content, settings, L, "effects", L.opt_effects,
                        { { "high", "eff_high" }, { "medium", "eff_medium" }, { "low", "eff_low" } },
                        w - 24, 0, { title = L.opt_effects, text = L.opt_effects_tip })
                    Check(parent, content, settings, "autoEffects", L.opt_auto_effects, 44)
                    Check(parent, content, settings, "shake", L.opt_shake, 44 + ROW)
                end,
            },
            {
                title = L.box_flow, height = 128 + 2 * ROW,
                build = function(content, w, settings)
                    Choice(parent, content, settings, L, "soundAmount", L.opt_sound_amount,
                        { { "all", "snd_all" }, { "important", "snd_important" } },
                        w - 24, 0, { title = L.opt_sound_amount, text = L.opt_sound_amount_tip })
                    Check(parent, content, settings, "pauseOnCombat", L.opt_combat_pause, 44)
                    Check(parent, content, settings, "skipBriefings", L.opt_skip_briefings, 44 + ROW)
                    Check(parent, content, settings, "music", L.opt_music, 44 + 2 * ROW)
                    Check(parent, content, settings, "exarchRemarks", L.opt_exarch, 44 + 3 * ROW)
                end,
            },
        },
    })
    parent:HookScript("OnShow", function() GS.RefreshPanel(parent) end)
    GS.RefreshPanel(parent)
end

ArcadiaNexus.SettingsPanel           = ArcadiaNexus.SettingsPanel or {}
ArcadiaNexus.SettingsPanel._builders = ArcadiaNexus.SettingsPanel._builders or {}
ArcadiaNexus.SettingsPanel._builders[GAME_ID] = BuildArgusSettingsPanel

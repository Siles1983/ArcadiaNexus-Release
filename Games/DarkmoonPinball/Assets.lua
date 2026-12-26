-- Darkmoon Pinball – Assets.lua: Bilder nach Art und Zustand. Von Hand gepflegt (docs/GDD/DarkmoonPinball/01_GDD.md, DP5).
-- Der Tisch-Editor liest Arten und Zustände ebenfalls über Get; sie bleiben darum stabil.
local ArcadiaNexus = _G.ArcadiaNexus
local ROOT = "Interface\\AddOns\\ArcadiaNexus\\Games\\DarkmoonPinball\\assets\\"
local NEW = ROOT .. "dmp_"

ArcadiaNexus.DMP_Assets = {
    ROOT = ROOT,
    ball      = { base = NEW .. "ball", highlight = NEW .. "ball_highlight" },
    bumper    = { idle = NEW .. "bumper_idle", hit_01 = NEW .. "bumper_hit_01", hit_02 = NEW .. "bumper_hit_02",
                  lit = NEW .. "bumper_lit" },
    target    = { idle = NEW .. "target_idle", active = NEW .. "target_active", hit = NEW .. "target_hit" },
    light     = { off = NEW .. "light_off", on = NEW .. "light_on", flash = NEW .. "light_flash" },
    flipper   = { base = NEW .. "flipper", base_right = NEW .. "flipper_right",
                  activeGlow = NEW .. "flipper_glow", activeGlow_right = NEW .. "flipper_glow_right" },
    kickback  = { idle = NEW .. "kickback_idle", armed = NEW .. "kickback_armed", fire = NEW .. "kickback_fire" },
    lane      = { off = NEW .. "lane_off", lit = NEW .. "lane_lit", completed = NEW .. "lane_completed" },
    slingshot = { base = NEW .. "slingshot" },
    arrow     = { base = NEW .. "arrow" },
    post      = { base = NEW .. "post" },
    plunger   = { spring = NEW .. "plunger_spring", knob = NEW .. "plunger_knob" },
    -- Deko aus dem Tisch-Editor (def.decorations)
    decor     = { arrow = NEW .. "arrow", post = NEW .. "post", eye = ROOT .. "sprites\\eye_sclera",
                  lamp = NEW .. "light_on", skull = NEW .. "bumper_idle" },
    playfield = { midway = ROOT .. "playfield\\midway_bg", carousel = ROOT .. "playfield\\carousel_bg" },
    fx        = { ring = ROOT .. "fx\\ring", glow = ROOT .. "fx\\glow" },
    eye       = { sclera = ROOT .. "sprites\\eye_sclera", pupil = ROOT .. "sprites\\eye_pupil", lid = ROOT .. "sprites\\eye_lid" },
    barker    = { call = NEW .. "barker_call", cheer = NEW .. "barker_cheer", despair = NEW .. "barker_despair" },
    window    = { tent = NEW .. "tent", frame = NEW .. "frame", logo = ROOT .. "logo\\logo_dp" },
}

function ArcadiaNexus.DMP_Assets.Get(kind, state)
    local pack = ArcadiaNexus.DMP_Assets[kind]
    if type(pack) ~= "table" then return nil end
    return pack[state] or pack.idle or pack.base or pack.off or pack.midway
end

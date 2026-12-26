--[[
    ArcadiaNexus
    Games/ArcadiaPairs/SymbolResolver.lua

    Bilder der Karten: Vorderseite, Rückseite nach Einstellung oder Fraktion, Motiv zu einem Namen aus Logic.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AP_SymbolResolver = {}
local SR = ArcadiaNexus.AP_SymbolResolver

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArcadiaPairs\\assets\\"
SR.FRONT = ASSET .. "ap_card_front"

local BACKS = {
    NEUTRAL  = ASSET .. "ap_back_neutral",
    ALLIANCE = ASSET .. "ap_back_lion",
    HORDE    = ASSET .. "ap_back_orc",
}

--- Bild eines Motivs aus Logic.
function SR:GetMotif(name)
    return ASSET .. name
end

local function DetectFaction()
    local faction = UnitFactionGroup("player")
    if faction == "Alliance" then return "ALLIANCE" end
    if faction == "Horde"    then return "HORDE"    end
    return "NEUTRAL"
end

--- Bild der Rückseite nach cardBackMode: AUTO (Fraktion), ALLIANCE, HORDE oder NEUTRAL.
function SR:GetCardBack(settings)
    local mode = settings and settings.cardBackMode or "AUTO"
    if mode == "AUTO" then mode = DetectFaction() end
    return BACKS[mode] or BACKS.NEUTRAL
end

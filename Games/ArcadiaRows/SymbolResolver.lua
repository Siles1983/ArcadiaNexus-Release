--[[
    Gaming Hub
    Games/ArcadiaRows/SymbolResolver.lua
    Version: 2.0.0 (gemalte Münzen)

    Öffentliche API:
      ArcadiaNexus.AR_SymbolResolver:Resolve(localSeat)
      → { player1 = { path }, player2 = { path } }   (player1 = Sitz 1, player2 = Sitz 2)

    "Gold & Dunkeleisen": Sitz 1 Gold, Sitz 2 Dunkeleisen.
    "Allianz & Horde": Der eigene Sitz bekommt die eigene Münze, der Gegner die andere.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AR_SymbolResolver = {}

local Resolver = ArcadiaNexus.AR_SymbolResolver

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArcadiaRows\\assets\\"
local STANDARD = {
    player1 = { path = ASSET .. "ar_coin_gold" },
    player2 = { path = ASSET .. "ar_coin_iron" },
}
local LION, ORC = { path = ASSET .. "ar_coin_lion" }, { path = ASSET .. "ar_coin_orc" }
local LION_FIRST = { player1 = LION, player2 = ORC }
local ORC_FIRST = { player1 = ORC, player2 = LION }

local function OwnFaction(S)
    local manual = S:Get("player1Symbol")
    if not S:Get("symbolAutoDetect") and (manual == "ALLIANCE" or manual == "HORDE") then return manual end
    return UnitFactionGroup("player") == "Horde" and "HORDE" or "ALLIANCE"
end

function Resolver:Resolve(localSeat)
    local S = ArcadiaNexus.AR_Settings
    if S:Get("symbolMode") ~= "FACTION" then return STANDARD end
    local ownLion, firstSeat = OwnFaction(S) == "ALLIANCE", localSeat ~= 2
    return ownLion == firstSeat and LION_FIRST or ORC_FIRST
end

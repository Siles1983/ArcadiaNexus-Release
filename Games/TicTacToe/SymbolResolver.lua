--[[
    Gaming Hub
    Games/TicTacToe/SymbolResolver.lua
    Version: 3.0.0 (gemalte Steine)

    Öffentliche API:
      ArcadiaNexus.TicTacToeSymbolResolver:Resolve(localSeat)
      → { player1 = { path }, player2 = { path } }   (player1 = Sitz 1, player2 = Sitz 2)

    "Klingen & Schilde": Sitz 1 Schwerter, Sitz 2 Schild.
    "Allianz & Horde": Der eigene Sitz bekommt den eigenen Stein, der Gegner den anderen.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.TicTacToeSymbolResolver = {}

local Resolver = ArcadiaNexus.TicTacToeSymbolResolver

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\TicTacToe\\assets\\"
local STANDARD = {
    player1 = { path = ASSET .. "ttt_stone_swords" },
    player2 = { path = ASSET .. "ttt_stone_shield" },
}
local LION, ORC = { path = ASSET .. "ttt_stone_lion" }, { path = ASSET .. "ttt_stone_orc" }
local LION_FIRST = { player1 = LION, player2 = ORC }
local ORC_FIRST = { player1 = ORC, player2 = LION }

local function OwnFaction(S)
    local manual = S:Get("player1Symbol")
    if not S:Get("symbolAutoDetect") and (manual == "ALLIANCE" or manual == "HORDE") then return manual end
    return UnitFactionGroup("player") == "Horde" and "HORDE" or "ALLIANCE"
end

function Resolver:Resolve(localSeat)
    local S = ArcadiaNexus.TicTacToeSettings
    if S:Get("symbolMode") ~= "FACTION" then return STANDARD end
    local ownLion, firstSeat = OwnFaction(S) == "ALLIANCE", localSeat ~= 2
    return ownLion == firstSeat and LION_FIRST or ORC_FIRST
end

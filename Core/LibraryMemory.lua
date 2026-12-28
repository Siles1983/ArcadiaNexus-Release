--[[
    ArcadiaNexus – Core/LibraryMemory.lua
    Gedächtnis der Bibliothek (PLAN_BIBLIOTHEK_FEINSCHLIFF, Schritt 6): füllt RecentGamesStore („Zuletzt gespielt“,
    je Profil), LastPlayedStore (Zeitpunkt des letzten Starts, je Profil) und KnownGamesStore („Neu“, accountweit).

        Login              → KnownGamesStore.Sync und LastPlayedStore.Sync mit allen registrierten Spielen
        GAME_SESSION_BEGIN → Spiel nach vorn, gilt als gespielt (Spielstart, Fortsetzen, Mehrspieler-Partie)

    Dev-Spiele werden nicht vermerkt.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local LM = {}
ArcadiaNexus.LibraryMemory = LM

function LM:OnSessionBegin(gameId)
    local info = ArcadiaNexus.GameRegistry.GetById(gameId)
    if not info or info.devOnly then return end
    ArcadiaNexus.RecentGamesStore.Note(gameId)
    ArcadiaNexus.LastPlayedStore.Note(gameId)
    ArcadiaNexus.KnownGamesStore.MarkPlayed(gameId)
end

function LM:Init()
    local GR = ArcadiaNexus.GameRegistry
    local games = {}
    GR.Iterate(GR.FILTER_HUB_MANAGE, function(info)
        games[#games + 1] = { id = info.id, addedIn = info.addedIn }
    end)
    ArcadiaNexus.KnownGamesStore.Sync(games, ArcadiaNexus.Persistence.freshInstall == true)
    ArcadiaNexus.LastPlayedStore.Sync(games)
    if self._subscribed then return end
    self._subscribed = true
    ArcadiaNexus.EventBus:On("GAME_SESSION_BEGIN", function(gameId) LM:OnSessionBegin(gameId) end)
end

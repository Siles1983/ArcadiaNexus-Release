local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – UI/Core/GameSlash.lua
    Slash-Befehle aus RegisterGame{ slash = { "/name", ... } } (PLAN_ARCHITEKTUR_PAKET9 Schritt 3, G-53).
    Bis 1.2.7 schrieben AzerothJewels, BarrelBrawl, BubbleShooter und GoblinBlast eigene SlashCmdList-Einträge
    und riefen UI._ActivateGameFn direkt. Der Schlüssel bleibt "ARCADIA" .. ID (SLASH_ARCADIAGOBLINBLAST1 …).

    API: ArcadiaNexus.UI.OpenGame(gameId) – Hub zeigen, Reiter Spiele mit diesem Spiel als Ziel.
    Das Ziel geht mit durch Tabs.SetActive (Rückfragen bei laufender Partie und Netzpartie); ohne Ziel plante der Reiter
    „Spiele“ seine Startseite, die das Spiel danach verdeckte (Audit 1.3.0, N-094).
]]

local UI = ArcadiaNexus.UI
local registered = {}

function UI.OpenGame(gameId)
    local main = UI.Hub and UI.Hub.GetMainFrame and UI.Hub.GetMainFrame()
    if main and not main:IsShown() and UI.Shell and UI.Shell.Toggle then UI.Shell.Toggle() end
    UI.Tabs.SetActive("GAMES", gameId)
end

local function SlashKey(gameId)
    local key = tostring(gameId):upper():gsub("[^%w]", "")
    return "ARCADIA" .. key
end

local function RegisterSlash(info)
    if not info or registered[info.id] or type(info.slash) ~= "table" or not SlashCmdList then return end
    local key, gameId = SlashKey(info.id), info.id
    for i, cmd in ipairs(info.slash) do _G["SLASH_" .. key .. i] = cmd end
    SlashCmdList[key] = function() UI.OpenGame(gameId) end
    registered[gameId] = true
end

--- Registriert die Befehle aller bekannten Spiele; neue Spiele (z. B. aus dem Dev-Addon) über HUB_REGISTRY_CHANGED.
function UI.RegisterGameSlashCommands()
    local GR = ArcadiaNexus.GameRegistry
    for _, info in ipairs(GR and GR.GetAll and GR.GetAll() or {}) do RegisterSlash(info) end
end

UI.RegisterGameSlashCommands()
local E = ArcadiaNexus.Engine
if E and E.On then E:On("HUB_REGISTRY_CHANGED", UI.RegisterGameSlashCommands) end
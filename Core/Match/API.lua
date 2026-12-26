--[[
    ArcadiaNexus – Core/Match/API.lua
    Öffentliche Fassade. Games fragen nur HasMultiplayer() / Match.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.Match = {
    _ready = true,
    Protocol = ArcadiaNexus.MatchProtocol,
    Transport = ArcadiaNexus.MatchTransport,
    Runtime = ArcadiaNexus.MatchRuntime,
    Browser = ArcadiaNexus.MatchBrowser,
}

function ArcadiaNexus.Match.Init()
    local P = ArcadiaNexus.MatchProtocol
    if ArcadiaNexus.MatchTransport and ArcadiaNexus.MatchTransport.StartWow then
        ArcadiaNexus.MatchTransport.StartWow()
    end
    if ArcadiaNexus.MatchBrowser and ArcadiaNexus.MatchBrowser.Start then
        ArcadiaNexus.MatchBrowser.Start()
    end
    if GH_LogInfo then
        GH_LogInfo("Match", "Runtime bereit (proto " ..
            tostring(P and P.MATCH_PROTO) .. ", prefix " ..
            tostring(P and P.PREFIX) .. ")")
    end
    if hooksecurefunc then
        hooksecurefunc("ReloadUI", function()
            ArcadiaNexus.Match.OnUnload()
        end)
        if C_UI and C_UI.Reload then
            hooksecurefunc(C_UI, "Reload", function()
                ArcadiaNexus.Match.OnUnload()
            end)
        end
    end
end

-- Älter als das (Sekunden seit dem Ausloggen oder Neuladen) ist ein Ticket wertlos (Audit 1.3.0, N-012).
local TICKET_MAX_AGE = 600
local entered = false

local function ServerNow()
    return GetServerTime and GetServerTime() or 0
end

--- Wiedereinstieg nur nach Login oder /reload: Das ist immer der erste Aufruf, seit der Lua-Zustand besteht.
--- Jeder weitere ist ein Ladebildschirm. Die Flags des Ereignisses sind nach manchen Reloads beide false.
function ArcadiaNexus.Match.OnEnteringWorld()
    if ArcadiaNexus.MatchTransport and ArcadiaNexus.MatchTransport.StartWow then
        ArcadiaNexus.MatchTransport.StartWow()
    end
    local first = not entered
    entered = true
    if not first or not ArcadiaNexus.Match.GetTicket() then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function()
            if ArcadiaNexus.Match.TryResume then ArcadiaNexus.Match.TryResume() end
        end)
    elseif ArcadiaNexus.Match.TryResume then
        ArcadiaNexus.Match.TryResume()
    end
end

function ArcadiaNexus.Match.IsAvailable()
    return ArcadiaNexus.Match._ready == true
end

local liveNodes = setmetatable({}, { __mode = "k" })
ArcadiaNexus.Match._unloading = false

function ArcadiaNexus.Match.TrackNode(node)
    if not node then return end
    liveNodes[node] = true
end

function ArcadiaNexus.Match.UntrackNode(node)
    liveNodes[node] = nil
end

--- true, wenn außer `except` noch ein nicht abgebauter Knoten lebt. Der WoW-Transport hat nur einen Empfänger;
--- Dev-Werkzeuge (/anlive) dürfen ihn dann nicht übernehmen (Audit D-02).
function ArcadiaNexus.Match.HasOtherNode(except)
    for node in pairs(liveNodes) do
        if node ~= except and not node._closed then return true end
    end
    return false
end

function ArcadiaNexus.Match.IsUnloading()
    return ArcadiaNexus.Match._unloading == true
end

function ArcadiaNexus.Match.SaveTicket(node)
    if not node or node.isHost then return end
    if not node.matchId or not node.hostKey or not node.gameId then return end
    local st = node.GetState and node:GetState()
    if st ~= "LOBBY" and st ~= "PLAYING" and st ~= "FINISHED" then return end
    ArcadiaNexus.MatchStore.SetTicket({
        matchId = node.matchId,
        hostKey = node.hostKey,
        gameId = node.gameId,
        playerKey = node.playerKey,
        savedAt = ServerNow(),
    })
end

function ArcadiaNexus.Match.ClearTicket()
    ArcadiaNexus.MatchStore.ClearTicket()
end

function ArcadiaNexus.Match.ClearTicketFor(node)
    local t = ArcadiaNexus.MatchStore.GetTicket()
    if not t or not node then return end
    if t.matchId == node.matchId and t.playerKey == node.playerKey and t.hostKey == node.hostKey then
        ArcadiaNexus.MatchStore.ClearTicket()
    end
end

function ArcadiaNexus.Match.GetTicket()
    local t = ArcadiaNexus.MatchStore.GetTicket()
    if type(t) ~= "table" or not t.matchId or not t.hostKey or not t.gameId then
        return nil
    end
    return t
end

function ArcadiaNexus.Match.OnUnload()
    local M = ArcadiaNexus.Match
    M._unloading = true
    local nodes = {}
    for node in pairs(liveNodes) do nodes[#nodes + 1] = node end
    for i = 1, #nodes do
        local node = nodes[i]
        if node and node.GetState then
            local st = node:GetState()
            if st ~= "IDLE" and st ~= "ABORTED" then
                if node.isHost then
                    node:Abort("host-reload")
                else
                    M.SaveTicket(node)
                end
            end
        end
    end
end

function ArcadiaNexus.Match.TryResume()
    if not ArcadiaNexus.HasMultiplayer or not ArcadiaNexus.HasMultiplayer() then return end
    local t = ArcadiaNexus.Match.GetTicket()
    if not t then return end
    local MT = ArcadiaNexus.Match.Transport
    local me = MT and MT.LocalPlayerKey and MT.LocalPlayerKey()
    local age = ServerNow() - (tonumber(t.savedAt) or 0)
    if not me or t.playerKey ~= me or age < 0 or age > TICKET_MAX_AGE then
        ArcadiaNexus.Match.ClearTicket()
        return
    end
    local GR = ArcadiaNexus.GameRegistry
    local eng = GR and GR.GetEngine and GR.GetEngine(t.gameId)
    if not eng or not eng.StartGame then
        ArcadiaNexus.Match.ClearTicket()
        return
    end
    if eng.mode and eng.mode ~= "hotseat" and eng.state and eng.state ~= "IDLE" then
        return
    end
    eng:StartGame({
        mode = "rejoin",
        joinTarget = t.hostKey,
        matchId = t.matchId,
    })
end

-- Public game helpers: transport/browser details stay in Core/Match.
function ArcadiaNexus.Match.CreateGameClient(opts)
    if not ArcadiaNexus.HasMultiplayer() then return nil end
    local M, config = ArcadiaNexus.Match, {}
    for k, v in pairs(opts) do config[k] = v end
    config.playerKey = M.Transport.LocalPlayerKey()
    if not config.playerKey then return nil end
    config.transport = M.Transport.StartWow()
    return M.Runtime.Create(config)
end

function ArcadiaNexus.Match.UpdateGamePresence(node)
    local B = ArcadiaNexus.Match.Browser
    if not B or not node then return end
    if node.isHost and node:GetState() == "LOBBY" then
        B.AdvertiseFromNode(node)
    elseif node.matchId then
        if node.isHost then B.StopAdvertise() end
        B.Remove(node.matchId)
    end
end

function ArcadiaNexus.Match.CloseGameClient(node)
    if not node then return end
    local M = ArcadiaNexus.Match
    if M.IsUnloading() and not node.isHost then
        M.SaveTicket(node)
        node:Dispose()
        return
    end
    if node.isHost then node:Abort("ui-stop") else node:Leave() end
    ArcadiaNexus.Match.UpdateGamePresence(node)
    node:Dispose()
end

-- Shared cleanup for remote abort and rejected setup. The caller owns the view.
function ArcadiaNexus.Match.EndGameClient(engine, gameId)
    engine.state = "IDLE"
    if engine._timerGuard then engine._timerGuard:Cancel() end
    if engine._InvalidateTimers then engine:_InvalidateTimers() end
    -- Spieleigene Aufräumarbeit beim Matchende deklariert das Spiel selbst (PLAN_AUDIT_2026-11-22, M-02).
    if engine._OnMatchEnded then engine:_OnMatchEnded() end
    if engine._sessionId then
        ArcadiaNexus.Lifecycle:EndGame(gameId, engine._sessionId)
        engine._sessionId = nil
    end
    if engine.match then
        ArcadiaNexus.Match.UpdateGamePresence(engine.match)
        engine.match:Dispose()
        engine.match = nil
    end
end

-- K-02 (PLAN_ARCHITEKTUR_PAKET9 Schritt 2): Core ruft MatchShell (UI) nicht mehr auf. Die Spielansicht geht als
-- Ereignis MATCH_GAME_VIEW hinaus – direkt über den EventBus, nicht über den Buchungspuffer von Engine:Emit,
-- damit die Reihenfolge wie bisher synchron bleibt. Den Umhänge-Zustand meldet MatchShell über SetBoardProbe.
function ArcadiaNexus.Match.PresentGameView(gameId, view)
    local bus = ArcadiaNexus.EventBus
    if bus then bus:Emit("MATCH_GAME_VIEW", gameId, view) end
end

local boardProbe = nil
--- @param fn function|nil  → true, solange die UI ein Spielbrett umhängt
function ArcadiaNexus.Match.SetBoardProbe(fn)
    boardProbe = type(fn) == "function" and fn or nil
end

function ArcadiaNexus.Match.IsPresentingBoard()
    return boardProbe ~= nil and boardProbe() == true
end

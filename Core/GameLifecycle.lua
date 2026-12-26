--[[
    ArcadiaNexus – Core/GameLifecycle.lua
    Lifecycle-Contract – delegiert an GameSession (Session-Ownership).

    API:
      sessionId = Lifecycle:BeginGame(gameId)
      sessionId = Lifecycle:RestartGame(gameId, previousSessionId)
      ok        = Lifecycle:EndGame(gameId, sessionId)
      ok        = Lifecycle:PauseGame(gameId, sessionId)
      ok        = Lifecycle:ResumeGame(gameId, sessionId)
      gameId    = Lifecycle:GetActiveGame()
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.Lifecycle = {}

local LC = ArcadiaNexus.Lifecycle

LC._startCount = 0
LC._stopCount  = 0
LC._pauseCount = 0

local function GS()
    return ArcadiaNexus.GameSession
end

function LC:BeginGame(gameId)
    local sessionId = GS():Begin(gameId)
    if sessionId then
        self._startCount = self._startCount + 1
    end
    return sessionId
end

--- Eigene laufende Session sauber ersetzen, ohne spielabhängige StopGame-
--- Nebenwirkungen (Save-Loeschung, Ergebnisverbuchung, UI-Reset) auszuloesen.
--- Eine fremde aktive Session wird in Begin() über StopActiveGame beendet.
function LC:ClaimRestart(gameId, previousSessionId)
    local sid = self:RestartGame(gameId, previousSessionId)
    if type(sid) ~= "number" then return nil end
    local cur = GS():GetCurrent()
    if not cur or cur.gameId ~= gameId or cur.sessionId ~= sid then return nil end
    return sid
end

function LC:RestartGame(gameId, previousSessionId)
    local gs = GS()
    local GR = ArcadiaNexus.GameRegistry
    if GR and GR.HasPendingCleanup and GR.HasPendingCleanup() then
        return nil
    end
    local cur = gs:GetCurrent()
    if previousSessionId and gs:ResumeSaveBlocked(previousSessionId) then
        return nil
    end
    if cur and cur.gameId == gameId and gs:ResumeSaveBlocked(cur.sessionId) then
        return nil
    end
    if previousSessionId and gs:IsCurrent(gameId, previousSessionId) then
        self:EndGame(gameId, previousSessionId)
    end
    return self:BeginGame(gameId)
end

function LC:EndGame(gameId, sessionId)
    if GS():End(gameId, sessionId) then
        self._stopCount = self._stopCount + 1
        return true
    end
    return false
end

function LC:PauseGame(gameId, sessionId)
    if GS():Pause(gameId, sessionId) then
        self._pauseCount = self._pauseCount + 1
        return true
    end
    return false
end

function LC:ResumeGame(gameId, sessionId)
    return GS():Resume(gameId, sessionId)
end


function LC:GetActiveGame()
    return GS():GetActiveGameId()
end


function LC:AssertNoActiveGame(context)
    if GS():GetCurrent() then
        local cur = GS():GetCurrent()
        if GH_LogWarn then
            GH_LogWarn("Lifecycle",
                (context or "?") .. ": Session " .. tostring(cur.sessionId) ..
                " (" .. tostring(cur.gameId) .. ", " .. tostring(cur.status) ..
                ") noch aktiv!")
        end
    end
end

function LC:GetStats()
    local cur = GS():GetCurrent()
    return {
        activeGame    = cur and cur.gameId or nil,
        activeSession = cur and cur.sessionId or nil,
        status        = cur and cur.status or nil,
        starts        = self._startCount,
        stops         = self._stopCount,
        pauses        = self._pauseCount,
        uptime        = cur and cur.startTime and (GetTime() - cur.startTime) or 0,
    }
end

--[[
    ArcadiaNexus – Core/ResultTransaction.lua

    Gemeinsamer Event-Puffer für alle Buchungen (Phase 2.2). Ersetzt die drei früheren Kopien
    in LocalResults, GameResultProcessor und AchievementManager.

    Solange eine Buchung offen ist, hält Engine:Emit Meldungen zurück. Belohnungsrelevante
    Folgen laufen trotzdem sofort innerhalb der Buchung, damit sie mit ihr stehen oder fallen:
      ACHIEVEMENT_XP     → XP wird direkt gebucht, die Meldung entfällt
      ARCADE_LEVEL_UP    → Level-Achievements prüfen
      CHALLENGE_COMPLETE → Daily-/Weekly-Streak-Achievements prüfen
      STREAK_UPDATED     → Login-Streak-Achievement prüfen
    GAME_RESULT wird nie gepuffert (Ergebnis-Verarbeitung ist selbst gegen Wiederbetreten geschützt).

    Buchungen dürfen verschachtelt sein (z. B. eine isolierte Achievement-Gruppe innerhalb einer
    Solo-Buchung). Nur das Schließen der äußersten Buchung gibt die Meldungen heraus.

    API:
      token  = RT:Begin()
      bool   = RT:IsOpen()
      mark   = RT:Mark()             -- Anzahl gepufferter Meldungen
      RT:Truncate(mark)              -- Meldungen nach mark verwerfen
      events = RT:Close(token, keep) -- keep=false verwirft die Meldungen dieser Buchung;
                                     -- liefert die Liste nur beim Schließen der äußersten Buchung
      RT:Publish(events)             -- Meldungen über den EventBus senden (+ Gold-Toast)
      bool   = RT:Buffer(event, ...) -- nur von Engine:Emit aufgerufen
]]

local ArcadiaNexus = _G.ArcadiaNexus
local RT = {}
ArcadiaNexus.ResultTransaction = RT

RT._depth = 0
RT._events = {}

function RT:IsOpen()
    return self._depth > 0
end

function RT:Mark()
    return #self._events
end

function RT:Truncate(mark)
    mark = mark or 0
    for i = #self._events, mark + 1, -1 do
        self._events[i] = nil
    end
end

function RT:Begin()
    self._depth = self._depth + 1
    return { depth = self._depth, mark = #self._events }
end

function RT:Close(token, keep)
    if type(token) ~= "table" then return nil end
    if token.depth ~= self._depth then
        -- Eine innere Buchung wurde nicht geschlossen. Auf die Ebene dieses Tokens zurückfallen.
        GH_LogError("ResultTransaction", "Verschachtelung uneinheitlich: erwartet " .. tostring(token.depth)
            .. ", offen " .. tostring(self._depth))
        self._depth = token.depth
    end
    if not keep then self:Truncate(token.mark) end
    self._depth = self._depth - 1
    if self._depth > 0 then return nil end
    local events = self._events
    self._events = {}
    return events
end

function RT:Publish(events)
    if type(events) ~= "table" then return end
    local bus = ArcadiaNexus.EventBus
    for i = 1, #events do
        local item = events[i]
        local ok, err = pcall(bus.Emit, bus, item.event, unpack(item.args, 1, item.args.n))
        if not ok then GH_LogError("ResultTransaction", "Meldung " .. tostring(item.event) .. ": " .. tostring(err)) end
        -- Der Gold-Toast hängt an GOLD_UPDATED (UI/Core/GoldToast.lua) und kommt damit erst hier, nach dem Commit (K-02).
    end
end

function RT:Buffer(event, ...)
    if self._depth == 0 or event == "GAME_RESULT" then return false end
    local args = { n = select("#", ...), ... }
    if event == "ACHIEVEMENT_XP" then
        local reward = args[1]
        local XPM = ArcadiaNexus.XPManager
        if reward and reward.amount and reward.amount > 0 and XPM and XPM.AddXP then
            XPM:AddXP(reward.amount)
        end
        return true
    end
    local AM = ArcadiaNexus.AchievementManager
    if AM then
        if event == "ARCADE_LEVEL_UP" and AM._CheckLevelGroups then
            AM:_CheckLevelGroups()
        elseif event == "CHALLENGE_COMPLETE" and AM._CheckById then
            AM:_CheckById("GLOBAL_DAILY_STREAK")
            AM:_CheckById("GLOBAL_WEEKLY_STREAK")
            AM:_CheckById("GLOBAL_CHALLENGES")
        elseif event == "GOLD_UPDATED" and AM._CheckById then
            AM:_CheckById("GLOBAL_TAVERNGOLD")
        elseif event == "STREAK_UPDATED" and AM._CheckById then
            AM:_CheckById("GLOBAL_LOGIN_STREAK")
        end
    end
    self._events[#self._events + 1] = { event = event, args = args }
    return true
end

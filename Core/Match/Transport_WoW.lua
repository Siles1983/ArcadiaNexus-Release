--[[
    ArcadiaNexus – Core/Match/Transport_WoW.lua
    C_ChatInfo: PARTY/RAID/INSTANCE_CHAT = Broadcast, WHISPER = Unicast.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.MatchTransport = ArcadiaNexus.MatchTransport or {}
local MT = ArcadiaNexus.MatchTransport

local PREFIX
local MAX_LEN = 255
local TOKENS_MAX = 10
local QUEUE_MAX = 128
local QUEUE_TTL = 30
local PEER_TTL = 120
local LOCK_QUIET = 120 -- so lange ohne neue Ablehnung, dann gilt eine Kanalsperre als neue Sperre

local function Proto()
    return ArcadiaNexus.MatchProtocol
end

local function ResultCode(r)
    if r == nil or r == true then return 0 end
    if r == false then return 9 end
    return r
end

local function IsSuccess(r)
    r = ResultCode(r)
    local E = Enum and Enum.SendAddonMessageResult
    if E and E.Success ~= nil then
        return r == E.Success
    end
    return r == 0
end

local function IsNotInGroup(r)
    r = ResultCode(r)
    local E = Enum and Enum.SendAddonMessageResult
    if E and E.NotInGroup ~= nil then
        return r == E.NotInGroup
    end
    return r == 5
end

--- Kanalsperre des Clients (etwa in Instanzen): Es geht gerade gar keine Addon-Nachricht hinaus (Audit M-07).
local function IsLockdown(r)
    r = ResultCode(r)
    local E = Enum and Enum.SendAddonMessageResult
    if E then return E.AddOnMessageLockdown ~= nil and r == E.AddOnMessageLockdown end
    return r == 11
end

local function IsRetryable(r)
    local E = Enum and Enum.SendAddonMessageResult
    if not E then return r == 3 or r == 8 or r == 11 end
    return (E.AddonMessageThrottle ~= nil and r == E.AddonMessageThrottle)
        or (E.ChannelThrottle ~= nil and r == E.ChannelThrottle)
        or (E.AddOnMessageLockdown ~= nil and r == E.AddOnMessageLockdown)
end

-- Empfänger geschützt aufrufen; der Fehler landet im Arcadia-Log statt den Empfangspfad abzubrechen (M-04).
local function Deliver(fn, kind, fromKey, message, ch)
    local ok, err = pcall(fn, fromKey, message, ch)
    if not ok and GH_LogError then
        local t = (message or ""):match("^AN1|([^|]+)") or "?"
        GH_LogError("MatchWow", "rx " .. kind .. " " .. t .. " from=" .. tostring(fromKey) .. ": " .. tostring(err))
    end
end

--- true bei Trial- und Veteranen-Accounts: Sie dürfen seit Patch 12.1.7 keine Addon-Nachrichten senden, empfangen
--- aber weiter. Ein eigener Fehlercode beim Senden ist nicht dokumentiert, darum zählt der Account-Typ.
function MT.IsAccountRestricted()
    return (IsTrialAccount and IsTrialAccount() == true)
        or (IsVeteranTrialAccount and IsVeteranTrialAccount() == true)
        or false
end

--- true auf WoW Forever (Projekt-ID 18, WOW_PROJECT_CAMELOT).
function MT.IsForever()
    return WOW_PROJECT_ID ~= nil and WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18)
end

--- Schlüssel auf Forever: "Vorname Nachname", wie im Absender von CHAT_MSG_ADDON und als Ziel beim Flüstern.
--- Einen Realm gibt es dort nicht; UnitFullName liefert an seiner Stelle den Nachnamen.
local function ForeverKey(unit)
    local name, surname
    if UnitFullName then name, surname = UnitFullName(unit) end
    name = name or (UnitName and UnitName(unit))
    if not name or name == "" then return nil end
    if not surname or surname == "" then return name end
    return name .. " " .. surname
end

function MT.LocalPlayerKey()
    if MT.IsForever() then return ForeverKey("player") end
    local name, realm
    if UnitFullName then
        name, realm = UnitFullName("player")
    end
    name = name or (UnitName and UnitName("player"))
    if not name or name == "" then return nil end
    realm = realm or (GetNormalizedRealmName and GetNormalizedRealmName()) or ""
    realm = tostring(realm):gsub("%s+", "")
    if realm == "" then return name end
    return name .. "-" .. realm
end

function MT.NormalizeSender(sender)
    if not sender or sender == "" then return nil end
    if MT.IsForever() then
        return sender:match("^([^%-]+)") -- ein angehängter Realm gehört dort nicht zum Schlüssel
    end
    if string.find(sender, "-", 1, true) then
        return sender
    end
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or ""
    realm = tostring(realm):gsub("%s+", "")
    if realm == "" then return sender end
    return sender .. "-" .. realm
end

function MT.GroupSize()
    if IsInRaid and IsInRaid() then
        return GetNumGroupMembers and GetNumGroupMembers() or 0
    end
    if IsInGroup and IsInGroup() then
        return (GetNumSubgroupMembers and GetNumSubgroupMembers() or 0) + 1
    end
    return 1
end

function MT.GroupMemberKeys()
    local me = MT.LocalPlayerKey()
    local keys, seen = {}, {}
    local function add(unit)
        if not unit or not UnitExists or not UnitExists(unit) then return end
        if UnitIsUnit and UnitIsUnit(unit, "player") then return end
        local key
        if MT.IsForever() then
            key = ForeverKey(unit)
            if not key then return end
        else
            local name, realm = UnitFullName(unit)
            if not name then return end
            realm = realm or (GetNormalizedRealmName and GetNormalizedRealmName()) or ""
            realm = tostring(realm):gsub("%s+", "")
            key = (realm ~= "") and (name .. "-" .. realm) or name
        end
        if key ~= me and not seen[key] then
            seen[key] = true
            keys[#keys + 1] = key
        end
    end
    if IsInRaid and IsInRaid() then
        local n = GetNumGroupMembers and GetNumGroupMembers() or 0
        for i = 1, n do add("raid" .. i) end
    elseif IsInGroup and IsInGroup() then
        local n = GetNumSubgroupMembers and GetNumSubgroupMembers() or 4
        for i = 1, n do add("party" .. i) end
    end
    return keys
end

function MT.BroadcastChatType()
    if IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    end
    if IsInRaid and IsInRaid() then
        return "RAID"
    end
    if IsInGroup and IsInGroup() then
        return "PARTY"
    end
    return nil
end

local singleton

function MT.CreateWow()
    if singleton then return singleton end

    local P = Proto()
    PREFIX = (P and P.PREFIX) or "ANMATCH"
    MAX_LEN = (P and P.MAX_PAYLOAD) or 255

    local handler
    local handlerKey
    local handlerOwner
    local subs = {}
    local peers = {}
    local queue = {}
    local tokens = TOKENS_MAX
    local lastRegen = GetTime and GetTime() or 0
    local pumping = false
    local lockedAt

    local T = {
        name = "wow",
        _sent = 0,
        _dropped = 0,
        _delivered = 0,
    }

    local function Regen()
        local now = GetTime and GetTime() or lastRegen
        local add = math.floor(now - lastRegen)
        if add > 0 then
            tokens = math.min(TOKENS_MAX, tokens + add)
            lastRegen = lastRegen + add
        end
    end

    local function RawSend(chatType, payload, target)
        if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then
            return 9
        end
        local result = select(-1, C_ChatInfo.SendAddonMessage(PREFIX, payload, chatType, target))
        return ResultCode(result)
    end

    -- Je Sperre ein Hinweis (die Oberfläche schreibt ihn in den Chat) und ein Logeintrag, nicht je Nachricht.
    local function NoteLockdown()
        local now = (GetTime and GetTime()) or 0
        local fresh = not lockedAt or now - lockedAt > LOCK_QUIET
        lockedAt = now
        if not fresh then return end
        if GH_LogInfo then GH_LogInfo("MatchWow", "channel lockdown, queue=" .. tostring(#queue)) end
        local bus = ArcadiaNexus.EventBus
        if bus and bus.Emit then bus:Emit("MATCH_CHANNEL_LOCKED") end
    end

    local function Flush()
        Regen()
        while #queue > 0 and tokens > 0 do
            local item = queue[1]
            local expired = ((GetTime and GetTime()) or 0) - item.at > QUEUE_TTL
            local r = not expired and RawSend(item.chatType, item.payload, item.target)
            if expired then
                table.remove(queue, 1)
                T._dropped = T._dropped + 1
                if GH_LogInfo then GH_LogInfo("MatchWow", "expired " .. tostring(item.kind)) end
            elseif IsSuccess(r) then
                lockedAt = nil
                table.remove(queue, 1)
                tokens = tokens - 1
                T._sent = T._sent + 1
            elseif IsNotInGroup(r) and item.chatType ~= "WHISPER" then
                table.remove(queue, 1)
                T._dropped = T._dropped + 1
                if GH_LogWarn then
                    GH_LogWarn("MatchWow", "Broadcast ohne Gruppe")
                end
            elseif IsRetryable(r) then
                -- Throttle / Lockdown: später erneut
                if IsLockdown(r) then NoteLockdown() end
                break
            else
                table.remove(queue, 1)
                T._dropped = T._dropped + 1
                if GH_LogWarn then GH_LogWarn("MatchWow", "send failed: " .. tostring(r)) end
            end
        end
        if #queue > 0 and C_Timer and C_Timer.After and not pumping then
            pumping = true
            C_Timer.After(0.25, function()
                pumping = false
                Flush()
            end)
        end
    end

    -- Abschlusspakete einer beendeten Partie: Sie müssen auch dann noch ankommen, wenn der Host sofort geht.
    local function IsTerminalPayload(item)
        local kind = item.kind
        return kind == "SNAPSHOT" or kind == "RESULT"
            or kind == "PRIVATE" or kind == "PRIVATEPART"
    end

    --- Liegt das Ergebnis dieser Partie noch in der Warteschlange?
    local function ResultPending(matchId)
        for i = 1, #queue do
            if queue[i].kind == "RESULT" and queue[i].matchId == matchId then return true end
        end
        return false
    end

    local function Enqueue(chatType, payload, target)
        if type(payload) ~= "string" or payload == "" then return end
        if #payload > MAX_LEN then
            T._dropped = T._dropped + 1
            if GH_LogWarn then
                local t = payload:match("^AN1|([^|]+)") or "?"
                GH_LogWarn("MatchWow", "drop " .. t .. " n=" .. tostring(#payload) .. " >" .. tostring(MAX_LEN))
            end
            return
        end
        local msg = P.Decode(payload)
        if not msg then return end
        local kind, fields = msg.type, msg.fields
        local revision = tonumber(fields.rev or fields.stateRevision) or 0
        local replaceable = kind == "SNAPSHOT" or kind == "PRIVATE" or kind == "PRIVATEPART" or kind == "ANNOUNCE"
        -- Wartet das Ergebnis noch, stellt sich der Abbruch dahinter an, statt es zu verdrängen (Audit 1.3.0, N-013).
        local afterResult = kind == "ABORT" and ResultPending(fields.matchId)
        for i = #queue, 1, -1 do
            local prior = queue[i]
            if prior.matchId == fields.matchId and prior.chatType == chatType and prior.target == target then
                local private = (kind == "PRIVATE" or kind == "PRIVATEPART")
                    and (prior.kind == "PRIVATE" or prior.kind == "PRIVATEPART")
                if replaceable and (prior.kind == kind or private) and prior.revision > revision then
                    return -- an older producer must not reinsert stale state
                end
                local replace = replaceable and ((prior.kind == kind and prior.part == fields.part)
                    or (private and revision > prior.revision))
                if (kind == "ABORT" and not (afterResult and IsTerminalPayload(prior))) or (replace and revision >= prior.revision) then
                    table.remove(queue, i)
                end
            end
        end
        if #queue >= QUEUE_MAX then
            table.remove(queue, 1)
            T._dropped = T._dropped + 1
            if GH_LogWarn then GH_LogWarn("MatchWow", "queue limit reached") end
        end
        local item = { chatType = chatType, payload = payload, target = target,
            kind = kind, matchId = fields.matchId, revision = revision, part = fields.part,
            at = (GetTime and GetTime()) or 0 }
        if (kind == "ABORT" and not afterResult) or kind == "LEAVE" then table.insert(queue, 1, item)
        else queue[#queue + 1] = item end
        Flush()
    end

    function T:Register(playerKey, fn, owner)
        handlerKey = playerKey
        handler = fn
        handlerOwner = owner
        if playerKey then
            peers[playerKey] = nil
        end
    end

    function T:Subscribe(fn)
        if type(fn) == "function" then
            for i = 1, #subs do if subs[i] == fn then return end end
            subs[#subs + 1] = fn
        end
    end

    function T:Unregister(playerKey, owner)
        if playerKey and handlerKey ~= playerKey then return false end
        if owner and handlerOwner ~= owner then return false end
        handler = nil
        handlerKey = nil
        handlerOwner = nil
        return true
    end

    function T:DiscardMatch(matchId)
        for i = #queue, 1, -1 do
            local item = queue[i]
            if item.matchId == matchId and item.kind ~= "ABORT" and item.kind ~= "LEAVE"
                and not (item.kind == "ANNOUNCE" and item.payload:find("st=GONE", 1, true)) then
                table.remove(queue, i)
            end
        end
    end

    -- Revanche oder Verlassen nach dem Ende: bereits erzeugte Abschlusspakete dieser Match-ID
    -- bleiben samt Abbruch in der bestehenden Queue. Flush übergibt sie an die WoW-API.
    function T:RetainTerminal(matchId)
        if not matchId then return end
        for i = #queue, 1, -1 do
            local item = queue[i]
            if item.matchId == matchId and not IsTerminalPayload(item) and item.kind ~= "ABORT" then
                table.remove(queue, i)
            end
        end
        Flush()
    end

    function T:GetQueueSize() return #queue end

    -- Bekannte Gegenstellen für Broadcasts ohne Gruppe, mit Zeitpunkt der letzten Unicast-Nachricht (M-05).
    function T:NotePeer(key)
        if key and key ~= handlerKey then
            peers[key] = (GetTime and GetTime()) or 0
        end
    end

    function T:Broadcast(fromKey, payload)
        local chatType = MT.BroadcastChatType()
        if chatType then
            Enqueue(chatType, payload, nil)
            return
        end
        -- Ohne Gruppe (PLAN_AUDIT_2026-11-22, M-05): ANNOUNCE gilt nur auf dem Gruppenkanal, der Browser verwirft es
        -- als Whisper – also gar nicht senden. Andere Nachrichten nur an Gegenstellen der letzten PEER_TTL Sekunden;
        -- ältere Einträge fallen heraus, damit die Liste nicht ewig wächst.
        if (payload or ""):match("^AN1|([^|]+)") == "ANNOUNCE" then return end
        local now = (GetTime and GetTime()) or 0
        for key, seen in pairs(peers) do
            if now - seen > PEER_TTL then
                peers[key] = nil
            else
                Enqueue("WHISPER", payload, key)
            end
        end
    end

    function T:PeerCount()
        local n = 0
        for _ in pairs(peers) do n = n + 1 end
        return n
    end

    function T:Unicast(fromKey, toKey, payload)
        if not toKey or toKey == "" then return end
        self:NotePeer(toKey)
        Enqueue("WHISPER", payload, toKey)
    end

    function T:Inject()
        -- nur Loopback
    end

    local frame = CreateFrame("Frame")
    frame:RegisterEvent("CHAT_MSG_ADDON")
    frame:SetScript("OnEvent", function(_, event, prefix, message, channel, sender)
        if event ~= "CHAT_MSG_ADDON" then return end
        if prefix ~= PREFIX then return end
        if channel ~= "WHISPER" and channel ~= "PARTY" and channel ~= "RAID"
            and channel ~= "INSTANCE_CHAT" then return end
        local fromKey = MT.NormalizeSender(sender)
        if not fromKey then return end
        local ch = (channel == "WHISPER") and "UNICAST" or "BROADCAST"
        T._delivered = T._delivered + 1
        if GH_LogInfo then
            local t = (message or ""):match("^AN1|([^|]+)") or "?"
            if t ~= "ANNOUNCE" then
                GH_LogInfo("MatchWow", "rx " .. t .. " ch=" .. tostring(channel)
                    .. " n=" .. tostring(message and #message) .. " from=" .. tostring(fromKey))
            end
        end
        -- Jeder Empfänger läuft geschützt: Ein Fehler in einem Handler darf weder die Mithörer noch spätere
        -- Nachrichten blockieren (PLAN_AUDIT_2026-11-22, M-04).
        if handler and not (handlerKey and fromKey == handlerKey) then
            Deliver(handler, "handler", fromKey, message, ch)
        end
        for i = 1, #subs do
            Deliver(subs[i], "sub", fromKey, message, ch)
        end
    end)

    T._frame = frame
    singleton = T
    return T
end

local prefixReady, prefixFailLogged = false, false

--- Ohne angemeldeten Prefix kommt keine Nachricht an. StartWow läuft oft: Ein Fehlschlag wird jedes Mal neu versucht,
--- aber nur einmal gemeldet (Audit M-07). Ältere Clients geben true/false zurück, manche nichts.
local function RegisterPrefix(prefix)
    if prefixReady or not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then return end
    local r = ResultCode(C_ChatInfo.RegisterAddonMessagePrefix(prefix))
    local E = Enum and Enum.RegisterAddonMessagePrefixResult
    if r == ((E and E.Success) or 0) or r == ((E and E.DuplicatePrefix) or 1) then
        prefixReady = true
        return
    end
    if prefixFailLogged then return end
    prefixFailLogged = true
    if GH_LogError then
        GH_LogError("MatchWow", "prefix " .. tostring(prefix) .. " not registered: " .. tostring(r))
    end
end

function MT.StartWow()
    local P = Proto()
    RegisterPrefix((P and P.PREFIX) or "ANMATCH")
    return MT.CreateWow()
end

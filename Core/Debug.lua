--[[
    ArcadiaNexus – Core/Debug.lua
    Zentrales Logging-System und DevMode-Schranke

    Verwendung:
        GH_LogInfo("XPManager", "Initialisiert")
        GH_LogWarn("Engine", "StopGame ohne laufendes Spiel")
        GH_LogError("Bootstrap", "ChallengeManager Init fehlgeschlagen: " .. err)
        GH_LogDebug("Snake", "Tick: pos=(" .. x .. "," .. y .. ")")  -- Chat nur im DevMode

    DevMode (PLAN_DEVMODE Schritt 1/2): Arcadia hat keinen eigenen Schalter mehr. DevMode ist an, wenn ein
    Dev-Addon über RegisterDevProvider angemeldet ist und dessen Schalter (isEnabled) an ist. Schalter,
    Reiter „Entwickler“ und die Log-Befehle (/anlogs …) liegen im Dev-Addon (ArcadiaNexusEditors).
    Warnungen und Fehler stehen immer im Chat; Info/Debug gibt im DevMode der Provider aus (onLog).
]]

-- ============================================================
-- LOG HISTORY (Ring-Buffer)
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
local LOG_MAX = 100
local _logBuffer = {}
local _logIndex  = 0

local function _StoreLog(level, source, msg)
    _logIndex = _logIndex + 1
    if _logIndex > LOG_MAX then
        table.remove(_logBuffer, 1)
        _logIndex = LOG_MAX
    end
    _logBuffer[_logIndex] = {
        time   = date("%H:%M:%S"),
        level  = level,
        source = source or "",
        msg    = tostring(msg),
    }
end

-- ============================================================
-- DEV-PROVIDER
-- ============================================================

-- info = { id = string, isEnabled = function() → boolean (optional, fehlt = an),
--          onLog = function(level, source, msg) (optional, Chat-Ausgabe von INFO/DEBUG im DevMode),
--          onKey = function(gameId, key) → boolean (optional, Dev-Tasten der Spiele, siehe ArcadiaNexus.DevKey),
--          failBooking = function(gameId) → boolean (optional, Testhilfe, siehe ArcadiaNexus.DevFailBooking) }
local _provider = nil

function ArcadiaNexus.RegisterDevProvider(info)
    if type(info) ~= "table" or type(info.id) ~= "string" or info.id == "" then return false end
    if info.isEnabled ~= nil and type(info.isEnabled) ~= "function" then return false end
    if info.onLog ~= nil and type(info.onLog) ~= "function" then return false end
    if info.onKey ~= nil and type(info.onKey) ~= "function" then return false end
    if info.failBooking ~= nil and type(info.failBooking) ~= "function" then return false end
    if _provider then
        GH_LogWarn("Debug", "Dev-Provider bereits angemeldet: " .. tostring(_provider.id))
        return false
    end
    _provider = { id = info.id, isEnabled = info.isEnabled, onLog = info.onLog, onKey = info.onKey,
        failBooking = info.failBooking }
    return true
end

function ArcadiaNexus.HasDevProvider()
    return _provider ~= nil
end

local function _IsDevMode()
    if not _provider then return false end
    if not _provider.isEnabled then return true end
    local ok, on = pcall(_provider.isEnabled)
    return ok and on == true
end

-- Öffentliche API — nutzbar von allen Modulen
function ArcadiaNexus.IsDevMode()
    return _IsDevMode()
end

-- Dev-Taste eines Spiels (PLAN_DEVMODE Schritt 7, E-D4). Das Spiel fragt in seinem Tastatur-Handler, bevor es über
-- das Weiterreichen entscheidet: true = das Dev-Addon hat die Taste übernommen (nicht weiterreichen).
-- Ohne Dev-Addon oder ohne DevMode sofort false; die Taste behandelt das Spiel dann wie jede andere.
function ArcadiaNexus.DevKey(gameId, key)
    if not (_provider and _provider.onKey) or not _IsDevMode() then return false end
    local ok, used = pcall(_provider.onKey, gameId, key)
    return ok and used == true
end

-- Testhilfe (PLAN_AUDIT_2026-11-22, 1.4): true = diese Buchung soll absichtlich scheitern. Gefragt wird nur von
-- LocalResults innerhalb der Buchung, damit der echte Fehlerweg läuft (Sicherungspunkt zurück, kein processed).
-- Ohne Dev-Addon, ohne DevMode oder bei einem Fehler im Provider immer false.
function ArcadiaNexus.DevFailBooking(gameId)
    if not (_provider and _provider.failBooking) or not _IsDevMode() then return false end
    local ok, fail = pcall(_provider.failBooking, gameId)
    return ok and fail == true
end

-- Gemeinsame Schranke für direkt aufrufbare Entwicklerbefehle.
function ArcadiaNexus.RequireDevMode()
    if _IsDevMode() then return true end
    print("|cffffaa00[Arcadia]|r " .. ((GetLocale and GetLocale() == "deDE")
        and "Dieser Befehl erfordert aktiven DevMode." or "This command requires DevMode to be active."))
    return false
end

local PREFIX_WARN  = "|cffffaa00[GH WARN]|r "
local PREFIX_ERROR = "|cffff4444[GH ERROR]|r "

local function _Format(prefix, source, msg)
    if source and source ~= "" then
        return prefix .. "|cffcccccc" .. tostring(source) .. ":|r " .. tostring(msg)
    end
    return prefix .. tostring(msg)
end

local function _ParseArgs(source, msg)
    if msg == nil then
        return "", source
    end
    return source, msg
end

local function _DevChat(level, source, msg)
    if _provider and _provider.onLog and _IsDevMode() then
        pcall(_provider.onLog, level, source, tostring(msg))
    end
end

-- ============================================================
-- ÖFFENTLICHE API
-- ============================================================

--- Normaler Lifecycle-Log. Im DevMode über den Provider im Chat, sonst nur gespeichert.
function GH_LogInfo(source, msg)
    source, msg = _ParseArgs(source, msg)
    _StoreLog("INFO", source, msg)
    _DevChat("INFO", source, msg)
end

--- Warnung bei behebbaren Anomalien. Immer sichtbar.
function GH_LogWarn(source, msg)
    source, msg = _ParseArgs(source, msg)
    _StoreLog("WARN", source, msg)
    print(_Format(PREFIX_WARN, source, msg))
end

--- Fehler bei kritischen Failures. Immer sichtbar.
function GH_LogError(source, msg)
    source, msg = _ParseArgs(source, msg)
    _StoreLog("ERROR", source, msg)
    print(_Format(PREFIX_ERROR, source, msg))
end

-- Wiederholte Fehler derselben Stelle: nur das 1., 10., 100. … Mal melden, sonst füllt ein Fehler je Bild den Chat.
local _errorCounts, _errorKinds = {}, 0

--- Meldet einen selbst abgefangenen Fehler, gedrosselt (Audit 1.3.0, U-17).
function ArcadiaNexus.ReportError(source, err)
    local msg = tostring(err)
    local key = tostring(source) .. "\n" .. msg
    if _errorCounts[key] == nil then
        if _errorKinds >= 200 then _errorCounts, _errorKinds = {}, 0 end
        _errorKinds = _errorKinds + 1
    end
    local n = (_errorCounts[key] or 0) + 1
    _errorCounts[key] = n
    local step = n
    while step % 10 == 0 do step = step / 10 end
    if step ~= 1 then return end
    GH_LogError(source, n > 1 and (msg .. " (" .. n .. "x)") or msg)
end

local function _Checked(source, ok, ...)
    if not ok then ArcadiaNexus.ReportError(source, (...)) end
    return ok, ...
end

--- Wie pcall(fn, ...), ein Fehler wird aber gemeldet statt verschluckt (Audit 1.3.0, U-17). Für Aufrufe, deren Scheitern
--- den Rest nicht aufhalten soll. Bloßes pcall nur, wo ein Fehler erwartet ist oder selbst gemeldet wird.
--- @param source string  Quelle für das Log, z. B. "TabsController onSelect"
function ArcadiaNexus.SafeCall(source, fn, ...)
    return _Checked(source, pcall(fn, ...))
end

--- Detail-Log. Im DevMode über den Provider im Chat, sonst nur gespeichert.
function GH_LogDebug(source, msg)
    source, msg = _ParseArgs(source, msg)
    _StoreLog("DEBUG", source, msg)
    _DevChat("DEBUG", source, msg)
end

-- ============================================================
-- LOG QUERY API (für UI oder andere Module)
-- ============================================================

--- Gibt die letzten N Log-Einträge zurück (neueste zuletzt).
--- Optional filterbar nach level ("INFO", "WARN", "ERROR", "DEBUG").
function GH_GetLogs(count, levelFilter)
    count = count or LOG_MAX
    local result = {}
    local start = math.max(1, _logIndex - count + 1)
    for i = start, _logIndex do
        local entry = _logBuffer[i]
        if entry then
            if not levelFilter or entry.level == levelFilter then
                result[#result + 1] = entry
            end
        end
    end
    return result
end

function GH_ClearLogs()
    _logBuffer = {}
    _logIndex  = 0
end

function GH_GetLogCount()
    return _logIndex
end

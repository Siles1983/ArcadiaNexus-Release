--[[
    ArcadiaNexus – Core/DayClock.lua
    Die eine Tagesquelle (PLAN_AUDIT_2026-11-22, K-01; Entscheidung Siles 2026-11-27: Realm-Mitternacht).

    Dailies-Reset, Auslosung der Dailies, Spiel des Tages, Wochenstart und Login-Streak zählen denselben Tag:
    das Datum des Realm-Kalenders (C_DateAndTime.GetCurrentCalendarTime). Der Versatz Realm-Zeit zu GetServerTime()
    wird daraus auf 15 Minuten gerundet bestimmt; ohne Kalender-API gilt UTC.

    Einheit ist die Julianische Tagesnummer (JDN, ganzzahlig). So rechneten Dailies-Serie und Streak schon vorher;
    gespeicherte Werte (daily.date YYYYMMDD, weekly.weekStart, lastFirstGameDay) bleiben gültig.

    API:
      DC.Offset()            → Sekunden Realm-Zeit minus Serverzeit (Vielfaches von 900)
      DC.DayOf(timestamp)    → JDN des Realm-Tags zu einem GetServerTime()-Zeitstempel
      DC.Today()             → JDN des heutigen Realm-Tags
      DC.DateInt(jdn)        → YYYYMMDD
      DC.JDN(y, m, d)        → JDN eines Datums
      DC.WeekStart(jdn)      → JDN des Montags dieser Woche
      DC.SeedOf(jdn)         → Zahl für Auslosungen (Sekunden seit 1970 bis Mitternacht dieses Datums, ohne Versatz)
      DC.SecondsUntil(jdn)   → Sekunden bis Realm-Mitternacht des Tages jdn
]]

local ArcadiaNexus = _G.ArcadiaNexus
local DC = {}
ArcadiaNexus.DayClock = DC

local UNIX_EPOCH_JDN = 2440588 -- 1970-01-01
local DAY = 86400
local ROUND = 900

function DC.JDN(year, month, day)
    local a = math.floor((14 - month) / 12)
    local y = year + 4800 - a
    local m = month + 12 * a - 3
    return day + math.floor((153 * m + 2) / 5) + 365 * y
        + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) - 32045
end

function DC.DateInt(jdn)
    if type(jdn) ~= "number" then return nil end
    local a = jdn + 32044
    local b = math.floor((4 * a + 3) / 146097)
    local c = a - math.floor(146097 * b / 4)
    local d = math.floor((4 * c + 3) / 1461)
    local e = c - math.floor(1461 * d / 4)
    local m = math.floor((5 * e + 2) / 153)
    local day = e - math.floor((153 * m + 2) / 5) + 1
    local month = m + 3 - 12 * math.floor(m / 10)
    local year = 100 * b + d - 4800 + math.floor(m / 10)
    return year * 10000 + month * 100 + day
end

local function Now()
    return (GetServerTime and GetServerTime()) or (time and time()) or 0
end

function DC.Offset()
    local api = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime
    local t = api and api()
    if type(t) ~= "table" or not t.year or not t.month or not t.monthDay then return 0 end
    local realm = (DC.JDN(t.year, t.month, t.monthDay) - UNIX_EPOCH_JDN) * DAY
        + (t.hour or 0) * 3600 + (t.minute or 0) * 60
    return math.floor((realm - Now()) / ROUND + 0.5) * ROUND
end

function DC.DayOf(timestamp)
    if type(timestamp) ~= "number" or timestamp <= 0 then return nil end
    return math.floor((timestamp + DC.Offset()) / DAY) + UNIX_EPOCH_JDN
end

function DC.Today()
    return DC.DayOf(Now())
end

function DC.WeekStart(jdn)
    return jdn - (jdn % 7) -- JDN 0 war ein Montag
end

function DC.SeedOf(jdn)
    return (jdn - UNIX_EPOCH_JDN) * DAY
end

function DC.SecondsUntil(jdn)
    return (jdn - UNIX_EPOCH_JDN) * DAY - DC.Offset() - Now()
end

--[[
    ArcadiaNexus – Core/Format.lua

    Shared formatting for HUD labels (no UI dependencies).

    Öffentliche API:
      ArcadiaNexus.Format.SecondsMMSS(seconds, padMinutes)
      ArcadiaNexus.Format.SecondsWithUrgency(seconds, thresholds)
      ArcadiaNexus.Format.Score(number)
      ArcadiaNexus.Format.Compact(number)         -- „12,3 Mio.“ / „12.3M“
      ArcadiaNexus.Format.Date(timestamp, opts)   -- opts: { year4 = true, time = true }
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.Format = {}
local F = ArcadiaNexus.Format

local URGENCY_COLORS = {
    normal = { 1.00, 1.00, 1.00 },
    warn   = { 1.00, 0.85, 0.20 },
    crit   = { 1.00, 0.30, 0.20 },
}

--- Datum (optional mit Uhrzeit) im Format der aktiven Sprache:
--- deDE "27.11.26", sonst "11/27/26"; year4 = vierstelliges Jahr, time = " 14:05" anhängen.
--- @param timestamp number  Unix-Zeit; ungültig oder <= 0 → ""
--- @param opts table|nil
function F.Date(timestamp, opts)
    if type(timestamp) ~= "number" or timestamp <= 0 or type(date) ~= "function" then return "" end
    local year = (opts and opts.year4) and "%Y" or "%y"
    local fmt = ArcadiaNexus.ActiveLocale == "deDE" and ("%d.%m." .. year) or ("%m/%d/" .. year)
    if opts and opts.time then fmt = fmt .. " %H:%M" end
    return date(fmt, timestamp)
end
--- @param seconds number
--- @param padMinutes boolean|nil  default true → "02:05"; false → "2:05"
function F.SecondsMMSS(seconds, padMinutes)
    if padMinutes == nil then padMinutes = true end
    seconds = math.max(0, math.floor(seconds or 0))
    local m = math.floor(seconds / 60)
    local s = seconds % 60
    if padMinutes then
        return string.format("%02d:%02d", m, s)
    end
    return string.format("%d:%02d", m, s)
end

--- Countdown urgency by remaining seconds (lower = more urgent).
--- thresholds: { warn = 60, crit = 30, padMinutes = true|false }
--- @return formatted, level ("normal"|"warn"|"crit"), r, g, b
function F.SecondsWithUrgency(seconds, thresholds)
    thresholds = thresholds or {}
    local warn = thresholds.warn or 60
    local crit = thresholds.crit or 30
    seconds = math.max(0, math.floor(seconds or 0))

    local level = "normal"
    if seconds <= crit then
        level = "crit"
    elseif seconds <= warn then
        level = "warn"
    end

    local text = F.SecondsMMSS(seconds, thresholds.padMinutes)
    local rgb  = URGENCY_COLORS[level]
    return text, level, rgb[1], rgb[2], rgb[3]
end

function F.Score(number)
    number = number or 0
    if BreakUpLargeNumbers then
        return BreakUpLargeNumbers(number)
    end
    return tostring(number)
end

-- Große Zahlen kurz: unter 10 000 ganz ("9.999"), darüber mit Kürzel und drei gültigen Stellen
-- ("12,3 Tsd." / "12.3K", "4,56 Mio." / "4.56M", Mrd./B, Bio./T, Brd./Qa, Trd./Qi), jenseits davon wissenschaftlich
-- ("1,23e21"). Nur Anzeige; Rangfolgen rechnen mit dem vollen Wert.
local COMPACT_DE = { "Tsd.", "Mio.", "Mrd.", "Bio.", "Brd.", "Trd." }
local COMPACT_EN = { "K", "M", "B", "T", "Qa", "Qi" }
function F.Compact(number)
    number = tonumber(number) or 0
    if number ~= number then return "0" end
    local sign = number < 0 and "-" or ""
    number = math.abs(number)
    local de = ArcadiaNexus.ActiveLocale == "deDE"
    if number < 10000 then return sign .. F.Score(math.floor(number)) end
    if number == math.huge then return sign .. "∞" end
    -- Stellenzahl an der echten Schwelle: 999 999,99 bleibt „999 Tsd.“, erst 1 000 000 wird „1,00 Mio.“ (abgeschnitten, nie gerundet).
    local e = math.floor(math.log10(number))
    if 10 ^ (e + 1) <= number then e = e + 1 elseif 10 ^ e > number then e = e - 1 end
    local group = math.floor(e / 3)
    local suffixes = de and COMPACT_DE or COMPACT_EN
    local digits, tail
    if group <= #suffixes then
        local v = number / 10 ^ (group * 3)
        local decimals = v >= 100 and 0 or (v >= 10 and 1 or 2)
        v = math.floor(v * 10 ^ decimals + 1e-9) / 10 ^ decimals
        digits = string.format("%." .. decimals .. "f", v)
        tail = (de and " " or "") .. suffixes[group]
    else
        local m = math.floor(number / 10 ^ e * 100 + 1e-9) / 100
        digits, tail = string.format("%.2f", m), "e" .. e
    end
    if de then digits = digits:gsub("%.", ",") end
    return sign .. digits .. tail
end

-- Stored integer milliseconds; display tenths, rank using the full value.
function F.Milliseconds(ms)
    local tenths=math.floor(math.max(0,ms or 0)/100)
    return F.SecondsMMSS(math.floor(tenths/10)).."."..tostring(tenths%10)
end

-- Exact half units, with client-local decimal separator (no rounding).
function F.HalfUnits(units)
    local sign=units<0 and "-" or ""
    units=math.abs(units)
    local base=F.Score(math.floor(units/2))
    local sep=GetLocale and GetLocale()=="deDE" and "," or "."
    return sign..base..(units%2==1 and sep.."5" or "")
end

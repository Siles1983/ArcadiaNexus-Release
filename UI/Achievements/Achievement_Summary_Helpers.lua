--[[
    ArcadiaNexus – Achievement_Summary_Helpers
    UI/Achievement_Summary_Helpers.lua

    Datenaggregation für die Achievement-Zusammenfassung.
    Kein State, keine Frames — reine Berechnungsfunktionen.

    API (auf ArcadiaNexus.AchSumH):
        AchSumH.GetRecentUnlocks(maxCount)
            → { { tierId, tierName, groupTitle, groupIcon, timestamp }, ... }
               neueste zuerst, maximal maxCount Einträge
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AchSumH = {}
local SH = ArcadiaNexus.AchSumH

-- ============================================================
-- Interne Hilfsfunktion: AchievementData liefern
-- ============================================================
local function GetAD()
    return ArcadiaNexus.AchievementData or {}
end

local function GetUnlocked()
    return (ArcadiaNexus.AchievementStore and ArcadiaNexus.AchievementStore.GetUnlocked()) or {}
end

-- ============================================================
-- Letzte N freigeschaltete Tiers
-- ============================================================
function SH.GetRecentUnlocks(maxCount)
    local ul = GetUnlocked()
    local ad = GetAD()

    -- Reverse-Map: tierId → { group, tier }
    local tierMap = {}
    for _, group in ipairs(ad) do
        for _, tier in ipairs(group.tiers or {}) do
            tierMap[tier.id] = { group = group, tier = tier }
        end
    end

    -- Alle freigeschalteten mit Timestamp sammeln
    local entries = {}
    for tierId, ts in pairs(ul) do
        local info = tierMap[tierId]
        if info then
            local L = ArcadiaNexus.GetLocaleTable("UI")
            local locale = ArcadiaNexus.ActiveLocale or "deDE"
            local groupTitle = (locale == "deDE" and info.group.title_de)
                               or info.group.title_en or "???"
            entries[#entries + 1] = {
                tierId     = tierId,
                tierName   = info.tier.tierName,
                tierXP     = info.tier.xp or 0,
                groupTitle = groupTitle,
                groupIcon  = info.group.icon,
                gameId     = info.group.retired and "HELDENTATEN" or info.group.gameId,
                retired    = info.group.retired,
                timestamp  = type(ts)=="number" and ts or 0,
            }
        end
    end

    -- Nach Timestamp absteigend sortieren (neueste zuerst)
    table.sort(entries, function(a, b) return a.timestamp > b.timestamp end)

    -- Auf maxCount begrenzen
    local result = {}
    for i = 1, math.min(maxCount or 5, #entries) do
        result[i] = entries[i]
    end
    return result
end

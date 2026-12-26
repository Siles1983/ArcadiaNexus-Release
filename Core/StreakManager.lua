--[[
    ArcadiaNexus – StreakManager
    Core/StreakManager.lua
    Verwaltet Login-Streaks und Meilenstein-Belohnungen.
    Login-Streaks werden beim Login, der Tagesbonus in der Ergebnis-Pipeline verarbeitet.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local SM = {}
ArcadiaNexus.StreakManager = SM

-- Serielle Nummer (JDN) des Realm-Kalendertags zu einem GetServerTime()-Zeitstempel. Bis 1.2.7 galt hier die Ortszeit
-- des PCs; jetzt dieselbe Tagesgrenze wie Dailies und Spiel des Tages (Core/DayClock.lua, PLAN_AUDIT_2026-11-22 K-01).
-- Die Einheit (JDN) ist unverändert, gespeicherte Werte wie lastFirstGameDay bleiben gültig.
local function GetCalendarDay(timestamp)
    return ArcadiaNexus.DayClock.DayOf(timestamp)
end

-- Ältere Speicherstände können den Bonus-Anspruch noch am Streak tragen.
-- Der Anspruch gehört zur Gold-Bilanz und gilt pro Kalendertag.
local function MigrateBonusClaim()
    local db = ArcadiaNexus.StatsStore.GetStreak()
    local gold = ArcadiaNexus.TavernGoldStore.Get()
    if db.claimedToday then
        local today = GetCalendarDay(GetServerTime())
        local claimedDay = GetCalendarDay(db.lastLogin) or today
        if today and claimedDay == today then
            gold.lastFirstGameDay = today
        end
    end
    db.claimedToday = nil
    return db
end

-- ============================================================
-- MEILENSTEINE
-- ============================================================
local MILESTONES = {
    { days=3,  xp=50, gold=0   },
    { days=7,  xp=0,  gold=20  },
    { days=14, xp=0,  gold=50  },
    { days=30, xp=0,  gold=100 },
}

-- ============================================================
-- INIT
-- ============================================================
function SM:Init()
    MigrateBonusClaim()
end

function SM:Refresh()
    local db = MigrateBonusClaim()
    ArcadiaNexus.Engine:Emit("STREAK_UPDATED", db)
end

function SM:HandleGameResult(data)
    if not data or data.recordPlayed == false then return end
    local today = GetCalendarDay(GetServerTime())
    if not today then return end
    local gold = ArcadiaNexus.TavernGoldStore.Get()
    if gold.lastFirstGameDay == today then return end
    local TG = ArcadiaNexus.TavernGold
    if not TG then return end
    gold.lastFirstGameDay = today
    TG:Add(2, "first_game")
end

-- ============================================================
-- LOGIN-HANDLER — wird von Bootstrap:OnPlayerLogin() aufgerufen
-- ============================================================
function SM:OnLogin()
    local db = MigrateBonusClaim()

    local now        = GetServerTime()
    local currentDay = GetCalendarDay(now)
    local lastDay    = GetCalendarDay(db.lastLogin)
    local dayDiff    = lastDay and currentDay and (currentDay - lastDay) or nil

    if dayDiff == 0 then
        -- Gleicher Kalendertag – nichts tun (Streak bleibt)
    elseif dayDiff == 1 then
        -- Direkt folgender Kalendertag: Streak fortführen
        db.current       = (db.current or 0) + 1
        SM:_CheckMilestone()
    else
        -- Erster Login, übersprungener Tag oder ungültige/future Daten:
        -- eine neue Streak mit dem heutigen Tag beginnen.
        db.current      = 1
    end

    db.lastLogin = now

    if (db.current or 0) > (db.best or 0) then
        db.best = db.current
    end

    ArcadiaNexus.Engine:Emit("STREAK_UPDATED", db)
end

-- ============================================================
-- MEILENSTEIN-CHECK
-- ============================================================
function SM:_CheckMilestone()
    local streak = ArcadiaNexus.StatsStore.GetStreak().current or 0
    for _, m in ipairs(MILESTONES) do
        if streak == m.days then
            if m.xp > 0 then
                ArcadiaNexus.Engine:Emit("ACHIEVEMENT_XP", { amount = m.xp })
            end
            if m.gold > 0 then
                local TG = ArcadiaNexus.TavernGold
                if TG then TG:Add(m.gold, "streak_milestone") end
            end
        end
    end
end

-- ============================================================
-- PUBLIC GETTER
-- ============================================================
function SM:GetCurrent()
    return ArcadiaNexus.StatsStore.GetStreak().current or 0
end

function SM:GetBest()
    return ArcadiaNexus.StatsStore.GetStreak().best or 0
end

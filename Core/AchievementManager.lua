--[[
    Gaming Hub
    Core/AchievementManager.lua
    Version: 1.0.0

    Verantwortlichkeiten:
      - Prüft Achievement-Conditions (via GameResultProcessor)
      - Verwaltet Bronze/Silber/Gold-Stufen pro Achievement-Gruppe
      - Schreibt ausschließlich über AchievementStore
      - Emittiert ACHIEVEMENT_UNLOCKED (für UI-Toast)
      - Emittiert ACHIEVEMENT_XP (XPManager hört darauf)
      - Ausfall einer fremden Gruppe darf eine Buchung nicht abbrechen.
        Gemeinsame Gruppen (ALLGEMEIN, LEVEL_TITEL) werden einzeln gesichert
        und bei Fehler nachgeholt. Eigene Spielgruppen bleiben strikt.

    Öffentliche API:
      AM:GetUnlocked()        → { [achId] = timestamp }
      AM:GetProgress()        → { [groupId] = { tier, current, target } }
      AM:IsUnlocked(achId)    → bool
      AM:GetStats()           → { total, unlocked, xpEarned }
      Zählung für Übersichten (Stufen, Heldentaten nie im Gesamt):
      AM:GetGameCounts(id)    → unlocked, total  (dieselben Gruppen wie die Seite `id`)
      AM:GetCategoryCounts(k) → unlocked, total  (`group.category or group.gameId == k`)
      AM:GetOverallCounts()   → unlocked, total
      AM:GetFeatCount()       → erreichte Heldentaten-Stufen
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AchievementManager = {}
local AM = ArcadiaNexus.AchievementManager

-- ============================================================
-- Init
-- ============================================================

function AM:Init()
    ArcadiaNexus.AchievementStore.Get()
    AM:_MigrateRetired()
    ArcadiaNexus.Engine:On("STREAK_UPDATED", function()
        AM:_CheckById("GLOBAL_LOGIN_STREAK")
    end)
    ArcadiaNexus.Engine:On("CHALLENGE_COMPLETE", function(ch)
        if ch then
            AM:_CheckById("GLOBAL_DAILY_STREAK")
            AM:_CheckById("GLOBAL_WEEKLY_STREAK")
            AM:_CheckById("GLOBAL_CHALLENGES")
        end
    end)
    ArcadiaNexus.Engine:On("TROPHY_REVEALED", function()
        AM:_CheckById("GLOBAL_TROPHIES")
    end)
    ArcadiaNexus.Engine:On("GOLD_UPDATED", function()
        AM:_CheckById("GLOBAL_TAVERNGOLD")
    end)
    ArcadiaNexus.Engine:On("ARCADE_LEVEL_UP", function()
        AM:_CheckLevelGroups()
    end)
    ArcadiaNexus.Engine:On("ACHIEVEMENTS_REGISTERED", function(groups)
        AM:_MigrateRetired(groups)
        AM:_CheckRetroactive(groups)
    end)
    AM:_CheckRetroactive()
    AM:ResumePending()
end

-- Alles, was eine gemeinsame Gruppe ändern kann: Fortschritt und Freischaltung, XP/Level, Gold. Bedingungen lesen nur;
-- Verlauf und Anzeige hängen an Meldungen, die ResultTransaction bis nach dem Abschluss zurückhält (Audit 1.3.0, N-008).
local SNAP_KEYS = { "achievements", "profile", "tavernGold" }
-- Vorgemerkte Gruppen überleben das Zurückspielen eines Sicherungspunkts.
local SNAP_SKIP = { achievements = "pendingGroups" }

function AM:_IsShared(group)
    local gameId = group and group.gameId
    return gameId == "ALLGEMEIN" or gameId == "LEVEL_TITEL"
end


function AM:_Find(groupId)
    for _, group in ipairs(ArcadiaNexus.AchievementData or {}) do
        if group.id == groupId then return group end
    end
end

--- Stufe nach id samt Gruppe und Index; nil, wenn unbekannt (z. B. Verlauf mit entferntem Spiel).
function AM:FindTier(tierId)
    if type(tierId) ~= "string" then return nil end
    for _, group in ipairs(ArcadiaNexus.AchievementData or {}) do
        for idx, tier in ipairs(group.tiers or {}) do
            if tier.id == tierId then return tier, group, idx end
        end
    end
    return nil
end

--- Gibt es diese Achievement-Gruppe (Import prüft Fortschritt nur für bekannte Gruppen)?
function AM:HasGroup(groupId)
    return self:_Find(groupId) ~= nil
end

function AM:_Pending()
    local ach = ArcadiaNexus.AchievementStore.Get()
    if type(ach.pendingGroups) ~= "table" then ach.pendingGroups = {} end
    return ach.pendingGroups
end

function AM:_Remember(groupId)
    if groupId then self:_Pending()[groupId] = true end
end

function AM:_Forget(groupId)
    local ach = ArcadiaNexus.StageStore.PeekAchievements()
    if ach and type(ach.pendingGroups) == "table" then
        ach.pendingGroups[groupId] = nil
    end
end

--- Alle Stufen erreicht? Liest nur; ohne gültigen Fortschritt false (dann läuft die normale Prüfung).
function AM:_IsFinished(group)
    local ach = ArcadiaNexus.StageStore.PeekAchievements()
    local prog = ach and type(ach.progress) == "table" and ach.progress[group.id]
    return type(prog) == "table" and type(prog.tier) == "number" and prog.tier >= #(group.tiers or {})
end

function AM:_Snapshot()
    return {
        events = ArcadiaNexus.ResultTransaction:Mark(),
        data = ArcadiaNexus.StageStore.Snapshot(SNAP_KEYS),
    }
end

function AM:_Restore(snap)
    if type(snap) ~= "table" then return end
    ArcadiaNexus.StageStore.Restore(snap.data, SNAP_KEYS, SNAP_SKIP)
    ArcadiaNexus.ResultTransaction:Truncate(snap.events)
end

--- Gemeinsame Gruppe: Bedingung, Fortschritt, Stufen, XP, Gold und Meldungen
--- gelten zusammen. Ein Fehler stellt denselben Tabellenstand wieder her.
--- Meldungen puffert Core/ResultTransaction.lua; innerhalb einer laufenden Buchung
--- gibt erst deren Abschluss sie heraus.
function AM:_RunIsolated(group, data)
    if self:_IsFinished(group) then
        self:_Forget(group.id)
        return true
    end
    local RT = ArcadiaNexus.ResultTransaction
    local snap = self:_Snapshot()
    local tx = RT:Begin()
    self._isolating = (self._isolating or 0) + 1
    local ok, err = pcall(function() AM:_CheckGroup(group, data) end)
    self._isolating = self._isolating - 1
    if not ok then
        RT:Close(tx, false) -- verwirft die Meldungen dieser Gruppe
        self:_Restore(snap)
        self:_Remember(group.id)
        GH_LogError("AchievementManager", tostring(group.id) .. ": " .. tostring(err))
        return false
    end
    local events = RT:Close(tx, true)
    self:_Forget(group.id)
    RT:Publish(events)
    return true
end

function AM:_RunGroup(group, data)
    if not group or group.retired then return end
    if self:_IsShared(group) then return self:_RunIsolated(group, data) end
    self:_CheckGroup(group, data)
end

--- Gemerkte gemeinsame Gruppen nach einem Neustart. Die Kennung bleibt,
--- bis Freischaltung und Belohnungen gemeinsam durchgelaufen sind.
function AM:ResumePending()
    local ach = ArcadiaNexus.StageStore.PeekAchievements()
    if not ach or type(ach.pendingGroups) ~= "table" then return end
    local ids = {}
    for id in pairs(ach.pendingGroups) do ids[#ids + 1] = id end
    table.sort(ids)
    for i = 1, #ids do
        local group = self:_Find(ids[i])
        if group and self:_IsShared(group) and not group.retired then
            self:_RunIsolated(group, {})
        end
    end
end

function AM:_CheckById(groupId)
    for _, group in ipairs(ArcadiaNexus.AchievementData or {}) do
        if group.id == groupId then
            AM:_RunGroup(group, {})
            return
        end
    end
end

function AM:_CheckLevelGroups()
    for _, group in ipairs(ArcadiaNexus.AchievementData or {}) do
        if group.gameId == "LEVEL_TITEL" then AM:_RunGroup(group, {}) end
    end
end

-- ============================================================
-- GAME_RESULT (via GameResultProcessor)
-- ============================================================

function AM:HandleGameResult(data)
    AM:_Check(data)
end

--- Zwischenstand eines Fortschrittsspiels (STATS): nur die Gruppen dieses Spiels mit onProgress = true.
--- Kein Sieg, keine spielübergreifenden Zähler.
function AM:HandleProgress(data)
    if type(data) ~= "table" or not data.gameId then return end
    for _, group in ipairs(ArcadiaNexus.AchievementData or {}) do
        if group.onProgress == true and group.gameId == data.gameId then AM:_RunGroup(group, data) end
    end
end

--- Eine einzelne Gruppe mit einem Spielereignis prüfen (z. B. ein überstandener Fehlalarm).
function AM:Trigger(groupId, data)
    local group = self:_Find(groupId)
    if group then AM:_RunGroup(group, data or {}) end
end

-- ============================================================
-- Rückwirkende Prüfung beim Addon-Load
-- Nur für Achievements die aus ScoreManager-Daten berechenbar sind
-- ============================================================

function AM:_CheckRetroactive(groups)
    local SM = ArcadiaNexus.ScoreManager
    if not SM then return end

    -- Simuliere ein synthetisches "summary"-Event für spielübergreifende Checks
    local allData = SM:GetAllGames()
    if not allData then return end

    local totals = SM:GetOverallTotals(allData)

    local XPM = ArcadiaNexus.XPManager
    local profile = XPM and XPM:GetProfile()

    local retroData = {
        _retroactive = true,
        totalWins    = totals.wins,
        totalGames   = totals.games,
        totalLosses  = totals.losses,
        level        = profile and profile.level or 0,
        allGames     = allData,
    }

    AM:_Check(retroData, groups)
end

-- ============================================================
-- Haupt-Prüflogik
-- ============================================================

function AM:_Check(data, groups)
    local achData = groups or ArcadiaNexus.AchievementData
    if not achData then return end
    local retro = type(data) == "table" and data._retroactive == true
    local gameId = (not retro and type(data) == "table") and data.gameId or nil
    if gameId == "" then gameId = nil end

    for _, group in ipairs(achData) do
        if retro or not gameId or group.gameId == gameId or group.gameId == "ALLGEMEIN" then
            AM:_RunGroup(group, data)
        end
    end
end

function AM:_CheckGroup(group, data)
    if group.retired then return end
    local groupId  = group.id
    local tiers    = group.tiers  -- { { id, target, xp }, ... } Bronze/Silber/Gold

    if not tiers or #tiers == 0 then return end

    -- Aktuellen Fortschrittsstand aus DB lesen
    local prog = ArcadiaNexus.AchievementStore.EnsureGroup(groupId)

    -- Alle bereits freigeschalteten Tiers überspringen
    local nextTierIdx = prog.tier + 1
    if nextTierIdx > #tiers then return end  -- Alle Tiers bereits erreicht

    -- Aktuellen Wert via condition ermitteln. Innerhalb einer Buchung (auch einer isolierten Gruppe beim Nachholen)
    -- muss ein Fehler den Sicherungspunkt erreichen; außerhalb wird er gemeldet und die Gruppe übergangen.
    local ok, value = pcall(group.condition, data, ArcadiaNexus.AchievementStore.ConditionDB())
    if not ok then
        if ArcadiaNexus.ResultTransaction:IsOpen() then error(value) end
        ArcadiaNexus.ReportError("Achievement " .. tostring(groupId), value)
        return
    end
    if type(value) ~= "number" then return end

    -- Fortschritt aktualisieren (nur wenn value > current, für kumulative)
    if value > prog.current then
        prog.current = value
    end

    -- Alle erreichbaren Tiers freischalten (ein Event kann mehrere Stufen triggern)
    for i = nextTierIdx, #tiers do
        local tier = tiers[i]
        if prog.current >= tier.target then
            -- Nur freischalten wenn noch nicht in unlocked
            if not ArcadiaNexus.AchievementStore.IsUnlocked(tier.id) then
                prog.tier = i
                AM:_Unlock(tier, group, i)
            else
                prog.tier = i
            end
        else
            break  -- Nächste Stufe noch nicht erreicht
        end
    end
end

-- ============================================================
-- Achievement freischalten
-- ============================================================

function AM:_Unlock(tier, group, tierIdx)
    if group.retired then return end
    ArcadiaNexus.AchievementStore.Unlock(tier.id)

    -- XP via Event an XPManager (keine direkte Kopplung)
    local xp = tier.xp or 20
    ArcadiaNexus.Engine:Emit("ACHIEVEMENT_XP", { amount = xp })

    -- Tavern Gold für Achievement (5-50 Gold basierend auf XP-Wert)
    local TG = ArcadiaNexus.TavernGold
    if TG and TG.GoldFromXP and tier.xp then
        local goldReward = TG:GoldFromXP(tier.xp)
        if goldReward > 0 then
            if ArcadiaNexus.ResultTransaction:IsOpen() then
                TG:Add(goldReward, "achievement")
            else
                local ok, err = pcall(function() TG:Add(goldReward, "achievement") end)
                if not ok then ArcadiaNexus.ReportError("AchievementManager Gold", err) end
            end
        end
    end

    -- Toast-Event für UI
    ArcadiaNexus.Engine:Emit("ACHIEVEMENT_UNLOCKED", {
        tierId   = tier.id,
        groupId  = group.id,
        gameId   = group.gameId,
        category = group.category,
        tierIdx  = tierIdx,
        tierName = tier.tierName,
        title_de = group.title_de,
        title_en = group.title_en,
        desc_de  = tier.desc_de or group.desc_de,
        desc_en  = tier.desc_en or group.desc_en,
        icon     = group.icon,
        xp       = xp,
    })
end

-- ============================================================
-- Öffentliche API
-- ============================================================

function AM:GetUnlocked()
    return ArcadiaNexus.AchievementStore.GetUnlocked()
end

function AM:GetProgress()
    return ArcadiaNexus.AchievementStore.GetProgress()
end

function AM:IsUnlocked(achId)
    return ArcadiaNexus.AchievementStore.IsUnlocked(achId)
end

function AM:GetStats()
    local achData  = ArcadiaNexus.AchievementData or {}
    local unlocked = ArcadiaNexus.AchievementStore.GetUnlocked()

    local totalTiers   = 0
    local unlockedCnt  = 0
    local xpEarned     = 0
    local feats        = 0

    for _, group in ipairs(achData) do
        for _, tier in ipairs(group.tiers or {}) do
            if not group.retired then totalTiers = totalTiers + 1 end
            if unlocked[tier.id] then
                if group.retired then feats=feats+1 else unlockedCnt = unlockedCnt + 1 end
                xpEarned    = xpEarned + (tier.xp or 20)
            end
        end
    end

    return {
        total     = totalTiers,
        unlocked  = unlockedCnt,
        xpEarned  = xpEarned,
        feats     = feats,
        allUnlocked = unlockedCnt+feats,
    }
end

-- ============================================================
-- Zählung für Übersichten (Zusammenfassung, Vorschau der Seitenleiste)
-- Gezählt werden Stufen. Heldentaten (retired) zählen nie zum Gesamt.
-- ============================================================

local function CountTiers(unlocked, accept)
    local done, total = 0, 0
    for _, group in ipairs(ArcadiaNexus.AchievementData or {}) do
        if not group.retired and accept(group) then
            for _, tier in ipairs(group.tiers or {}) do
                total = total + 1
                if unlocked[tier.id] then done = done + 1 end
            end
        end
    end
    return done, total
end

--- Zählt die Gruppen, die die Erfolgsseite `id` zeigt (Zuordnung wie `GetDisplayGroups`).
--- Für "HELDENTATEN" sind beide Werte die Zahl der erreichten Heldentaten-Stufen.
function AM:GetGameCounts(id)
    local unlocked = self:GetUnlocked()
    local done, total = 0, 0
    for _, group in ipairs(self:GetDisplayGroups(id)) do
        for _, tier in ipairs(group.tiers or {}) do
            total = total + 1
            if unlocked[tier.id] then done = done + 1 end
        end
    end
    return done, total
end

function AM:GetCategoryCounts(categoryKey)
    if not categoryKey then return 0, 0 end
    return CountTiers(self:GetUnlocked(), function(group)
        return (group.category or group.gameId) == categoryKey
    end)
end

function AM:GetOverallCounts()
    return CountTiers(self:GetUnlocked(), function() return true end)
end

function AM:GetFeatCount()
    local unlocked, feats = self:GetUnlocked(), 0
    for _, group in ipairs(ArcadiaNexus.AchievementData or {}) do
        if group.retired then
            for _, tier in ipairs(group.tiers or {}) do
                if unlocked[tier.id] then feats = feats + 1 end
            end
        end
    end
    return feats
end

-- Idempotent classification migration; IDs/timestamps and earned rewards stay put.
function AM:_MigrateRetired(groups)
    local ach=ArcadiaNexus.AchievementStore.Get()
    for _,group in ipairs(groups or ArcadiaNexus.AchievementData or {}) do
        if group.retired then
            if group.retiredProgressSource and not ach.progress[group.id] then
                local source=ach.progress[group.retiredProgressSource]
                if type(source)=="table" then
                    local frozen={}; for k,v in pairs(source) do frozen[k]=v end
                    ach.progress[group.id]=frozen
                end
            end
            local progress=ach.progress[group.id]
            if type(progress)=="table" then progress.retiredVersion=group.retiredVersion or 1 end
            ach.archiveVersion=math.max(ach.archiveVersion or 0,group.retiredVersion or 1)
        end
    end
end

function AM:GetDisplayGroups(target)
    local groups,unlocked={},self:GetUnlocked()
    local data=ArcadiaNexus.AchievementData or {}
    if target=="HELDENTATEN" then
        for _,group in ipairs(data) do if group.retired then
            local display={}; for key,value in pairs(group) do display[key]=value end
            display.tiers={}
            for _,tier in ipairs(group.tiers or {}) do
                if unlocked[tier.id]~=nil then display.tiers[#display.tiers+1]=tier end
            end
            if #display.tiers>0 then groups[#groups+1]=display end
        end end
        return groups
    end
    for _,group in ipairs(data) do
        if not group.retired and group.gameId==target then groups[#groups+1]=group end
    end
    if #groups==0 then
        for _,group in ipairs(data) do
            if not group.retired and (group.category or group.gameId)==target then groups[#groups+1]=group end
        end
    end
    return groups
end

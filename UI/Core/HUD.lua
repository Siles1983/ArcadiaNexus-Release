--[[
    NEXUS GAMING HUB
    Modul: HUD
    Verantwortlich für: UpdateBadge, Engine-Event-Listener
                        (XP_UPDATED, ARCADE_LEVEL_UP)

    Abhängigkeiten:
        UI/ArcadiaNexus_UI.lua   (F via ArcadiaNexus.UI.GetF())
        Core/Engine.lua       (ArcadiaNexus.Engine:On)

    Exportiert:
        ArcadiaNexus.UI.UpdateBadge
]]

local ArcadiaNexus = _G.ArcadiaNexus
local function F() return ArcadiaNexus.UI.GetF() end

local _L = nil
local function L(key)
    if not _L then _L = ArcadiaNexus.GetLocaleTable("UI") end
    return _L[key]
end

local function Profile()
    local PS = ArcadiaNexus.ProfileStore
    return PS and PS.Get() or {}
end

local function DisplayTitle(prof, level)
    local XPM = ArcadiaNexus.XPManager
    local active = prof and prof.activeTitle
    if active and active ~= "" then
        if XPM and XPM.GetLocalizedTitleForKey then
            return XPM:GetLocalizedTitleForKey(active)
        end
        return active
    end
    if XPM and XPM.GetLocalizedTitle then
        return XPM:GetLocalizedTitle(level or 1)
    end
    return (XPM and XPM.GetTitle) and XPM:GetTitle(level or 1) or "Arcade Initiate"
end

-- Level-up-Meldung im Titelfeld: Solange sie steht, schreibt UpdateBadge den Titel nicht neu (PLAN_AUDIT_2026-11-22, U-03).
-- Vorher überschrieb UpdateBadge sie sofort im selben Handler, beim nächsten XP_UPDATED und im 2-s-Takt (MainFrame).
local LEVEL_UP_SHOW = 3.0
local levelUpUntil, levelUpToken = 0, 0

local function UpdateBadge()
    if not F().badgeFS then return end

    local profile = Profile()
    local xp    = profile.xp         or 0
    local xpReq = profile.xpRequired or 93
    local level = profile.level      or 1

    if F().badgeBar then
        local XPM = ArcadiaNexus.XPManager
        local maxLevel = XPM and XPM.IsMaxLevel and XPM:IsMaxLevel()
        if maxLevel or xpReq == 0 then
            F().badgeBar:SetValue(1)
            F().badgeFS:SetText(L("stats_max_level"))
        else
            local ratio = math.min(1, xp / xpReq)
            F().badgeBar:SetAnimatedValue(ratio)
            local pct = math.floor(ratio * 100)
            F().badgeFS:SetText(xp .. " / " .. xpReq .. " XP  " .. pct .. "%")
        end
        F().badgeBar:SetStatusBarColor(0.00, 0.70, 0.10, 1)
    end

    if F().titleFS and GetTime() >= levelUpUntil then
        local prof = Profile()
        local displayTitle = DisplayTitle(prof, level)
        local visible = (prof.titleVisible ~= false)
        if visible then
            F().titleFS:SetText(displayTitle)
            F().titleFS:SetTextColor(1.00, 0.82, 0.00)
            F().titleFS:Show()
        else
            F().titleFS:SetText("")
            F().titleFS:Hide()
        end
    end

    if F().gotdBox then
        local CS = ArcadiaNexus.ClientSettingsStore
        local showBox = CS and CS.GetFlag("showGotd", true) ~= false
        if not showBox then
            F().gotdBox:Hide()
            return
        end
    end

    if F().streakFS then
        local SM = ArcadiaNexus.StreakManager
        local cur = SM and SM:GetCurrent() or 0
        if cur == 0 then
            local SS = ArcadiaNexus.StatsStore
            local streak = SS and SS.GetStreak()
            cur = (streak and streak.current) or 0
        end
        F().streakFS:SetText((L("stats_streak") or "Login-Streak:") .. "  |TInterface\\Icons\\Spell_Fire_SealOfFire:14:14:0:0|t "
            .. cur .. " " .. (L("stats_days") or "Tage"))
    end

    if F().gotdFS then
        local CM = ArcadiaNexus.ChallengeManager
        local gotdId, gotdLabel = nil, nil
        if CM and CM.GetGameOfDay then
            gotdId = CM:GetGameOfDay()
            if gotdId then
                local GR = ArcadiaNexus.GameRegistry
                gotdLabel = GR and GR.GetLabel(gotdId) or gotdId
                F().gotdFS:SetText("GOTD: " .. gotdLabel)
            else
                F().gotdFS:SetText("GOTD")
            end
        else
            F().gotdFS:SetText("")
        end
        if F().gotdBtn then
            F().gotdBtn._gameId = gotdId
            if gotdId then F().gotdBtn:Enable() else F().gotdBtn:Disable() end
        end
        if F().gotdBox then
            F().gotdBox:Show()
        end
    end
end

ArcadiaNexus.Engine:On("XP_UPDATED", function()
    UpdateBadge()
end)

ArcadiaNexus.Engine:On("ARCADE_LEVEL_UP", function(data)
    if F().levelGlow and F().levelGlowAG then
        F().levelGlow:SetAlpha(1)
        F().levelGlowAG:Stop()
        F().levelGlowAG:Play()
    end
    if SOUNDKIT and SOUNDKIT.READY_CHECK then
        PlaySound(SOUNDKIT.READY_CHECK, "Master")
    end
    if F().titleFS then
        local newLevel = data and data.level or 1
        F().titleFS:SetText(string.format(
            (L("HEADER_LEVEL_UP") or "Arcade Level %d erreicht!"), newLevel))
        F().titleFS:SetTextColor(0.20, 1.00, 0.20)
        F().titleFS:Show()
        levelUpToken = levelUpToken + 1
        local token = levelUpToken
        levelUpUntil = GetTime() + LEVEL_UP_SHOW
        C_Timer.After(LEVEL_UP_SHOW, function()
            -- Ein späterer Aufstieg verlängert die Anzeige; nur der letzte Timer stellt den Titel wieder her.
            if token ~= levelUpToken then return end
            levelUpUntil = 0
            UpdateBadge()
        end)
    end
    UpdateBadge()
end)

ArcadiaNexus.UI.UpdateBadge    = UpdateBadge

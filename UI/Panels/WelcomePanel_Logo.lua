--[[
    ArcadiaNexus
    UI/WelcomePanel_Logo.lua

    Modulares Logo mit Stern-Sparkle und Arcane-Pulse Animation.
    Ersetzt den Willkommen-Titel im WelcomePanel.

    Assets (223×142, alle in UI/Assets/Logo/):
        an01.tga  – Logo (Basis)
        an02.tga  – Stern 1
        an03.tga  – Stern 2
        an04.tga  – Stern 3
        an05.tga  – Stern 4

    Exportiert:
        UI.WelcomeLogo:Create(parent, w, h) → Rahmen mit Logo, Puls und Funkeln (auch Raster und „Was gibt's Neues?“)
        UI.WelcomeLogo:Build(parent)        → Logo der Startseite, gibt seine Höhe zurück (142)
]]

local ArcadiaNexus = _G.ArcadiaNexus

-- ============================================================
-- EINSTELLUNGEN
-- ============================================================

local LOGO_W = 223
local LOGO_H = 142

-- Stern-Fade
local FADE_MIN = 1.0
local FADE_MAX = 2.0
local WAIT_MIN = 0.5
local WAIT_MAX = 1.5

-- Arcane Pulse (magisches Glühen)
local PULSE_SPEED     = 4.0
local PULSE_ALPHA_MIN = 0.92
local PULSE_ALPHA_MAX = 1.0

local ASSET_PATH = "Interface/AddOns/ArcadiaNexus/UI/Assets/Logo/"

-- ============================================================
-- MODUL
-- ============================================================

local WL = {}
ArcadiaNexus.UI.WelcomeLogo = WL

local function Between(a, b) return a + math.random() * (b - a) end

-- Ein Stern: ein- und ausblenden, zufällige Pause, von vorn. Rückgabe: Start(first), Stop().
local function CreateStar(frame, texturePath)
    local star = frame:CreateTexture(nil, "OVERLAY")
    star:SetAllPoints(frame)
    star:SetTexture(texturePath)
    star:SetAlpha(0)

    local ag = star:CreateAnimationGroup()
    local fadeIn = ag:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)
    fadeIn:SetOrder(1)
    local fadeOut = ag:CreateAnimation("Alpha")
    fadeOut:SetFromAlpha(1)
    fadeOut:SetToAlpha(0)
    fadeOut:SetOrder(2)

    -- Beim Start versetzt, damit die Sterne nicht gleichzeitig funkeln
    local function Start(first)
        local duration = Between(FADE_MIN, FADE_MAX)
        fadeIn:SetStartDelay(first and Between(0, 3) or Between(WAIT_MIN, WAIT_MAX))
        fadeIn:SetDuration(duration)
        fadeOut:SetDuration(duration)
        ag:Play()
    end
    ag:SetScript("OnFinished", function() Start(false) end)
    return { Start = Start, Stop = function() ag:Stop() end }
end

-- ============================================================
-- BAUSTEIN
-- ============================================================

--- Logo mit Puls und Funkeln in beliebiger Größe; Lage setzt der Aufrufer. Bewegt sich nur, solange es zu sehen ist.
function WL:Create(parent, w, h)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(w, h)

    local logo = frame:CreateTexture(nil, "ARTWORK")
    logo:SetAllPoints(frame)
    logo:SetTexture(ASSET_PATH .. "an01.tga")

    local pulse = logo:CreateAnimationGroup()
    pulse:SetLooping("REPEAT")
    for order, fade in ipairs({ { PULSE_ALPHA_MAX, PULSE_ALPHA_MIN }, { PULSE_ALPHA_MIN, PULSE_ALPHA_MAX } }) do
        local a = pulse:CreateAnimation("Alpha")
        a:SetFromAlpha(fade[1])
        a:SetToAlpha(fade[2])
        a:SetDuration(PULSE_SPEED * 0.5)
        a:SetSmoothing("IN_OUT")
        a:SetOrder(order)
    end

    local stars = {}
    for i = 2, 5 do stars[#stars + 1] = CreateStar(frame, ASSET_PATH .. "an0" .. i .. ".tga") end

    local function Stop()
        pulse:Stop()
        for _, star in ipairs(stars) do star.Stop() end
    end
    local function Start()
        Stop()
        pulse:Play()
        for _, star in ipairs(stars) do star.Start(true) end
    end
    frame:SetScript("OnShow", Start)
    frame:SetScript("OnHide", Stop)
    if frame:IsVisible() then Start() end
    return frame
end

--- Logo der Startseite, oben mittig. Rückgabe: seine Höhe.
function WL:Build(parent)
    self:Create(parent, LOGO_W, LOGO_H):SetPoint("TOP", parent, "TOP", 0, -6)
    return LOGO_H
end

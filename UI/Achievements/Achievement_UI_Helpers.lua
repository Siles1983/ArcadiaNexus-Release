--[[
    ArcadiaNexus – Achievement_UI_Helpers
    UI/Achievement_UI_Helpers.lua

    Wiederverwendbare Render-Bausteine für das Achievement-Panel.
    Kein State, keine Abhängigkeit zu _sc/_sf/_panel.

    API (auf ArcadiaNexus.AchUI_H):
        H.TIER_COLOR          – Farb-Tabelle Bronze/Silber/Gold
        H.TIER_ICON           – Blizzard-Münztexturen pro Tier
        H.TierIconMarkup(name, size)
        H.ROW_H               – Standard-Zeilenhöhe (collapsed)
        H.ROW_H_EXPANDED      – Zeilenhöhe aufgeklappt (Basis + Tiers)
        H.PAD
        H.ICON_FRAME_SZ
        H.SHIELD_SPACE
        H.loc(de, en)
        H.ApplyAchievementIcon(texture, icon)
        H.SetParchment(row, anyUnlocked, allUnlocked)
        H.BuildShield(row, tier, isUnlocked, isPartial)
        H.BuildTitleBar(row, group, textX, textW, anyUnlocked, allUnlocked)
        H.BuildProgressBar(row, group, textX, textW, progress)
        H.BuildTierShields(container, group, unlocked, progress, row)  – Wappenreihe (aufgeklappt)
        H.ReleaseTierShields(container)
        H.TierShieldInfo(group, tier, unlocked, progress)              – Tooltip-Daten eines Wappens
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.AchUI_H = {}
local H = ArcadiaNexus.AchUI_H

-- Hide secret conditions in rows, expanded tiers and tooltips until unlocked.
-- Return a presentation copy; registry definitions remain available to toasts.
function H.DisplayGroup(group, unlocked)
    if not group.hidden then return group end
    for _,tier in ipairs(group.tiers or {}) do
        if unlocked[tier.id] then return group end
    end
    local display={}
    for key,value in pairs(group) do display[key]=value end
    local text=ArcadiaNexus.LocaleText or function() return nil end
    local title=text("UI","ach_secret_title") or "?"
    local desc=text("UI","ach_secret_desc") or ""
    display.title_de,display.title_en=title,title
    display.desc_de,display.desc_en=desc,desc
    display.secret=true -- noch verdeckt: weder Balken noch Tooltip zeigen den Fortschritt, er verriete das Ziel
    display.icon="Interface\\Icons\\INV_Misc_QuestionMark"
    display.tiers={}
    for i,tier in ipairs(group.tiers or {}) do
        local copy={}; for key,value in pairs(tier) do copy[key]=value end
        copy.desc_de,copy.desc_en=display.desc_de,display.desc_en
        display.tiers[i]=copy
    end
    return display
end

-- ============================================================
-- Konstanten (einmal definiert, überall referenzierbar)
-- ============================================================
H.TIER_COLOR = {
    Bronze = { 0.80, 0.50, 0.20 },
    Silber = { 0.78, 0.78, 0.82 },
    Silver = { 0.78, 0.78, 0.82 },
    Gold   = { 1.00, 0.82, 0.00 },
}

H.TIER_ICON = {
    Bronze = "Interface\\MoneyFrame\\UI-CopperIcon",
    Silber = "Interface\\MoneyFrame\\UI-SilverIcon",
    Silver = "Interface\\MoneyFrame\\UI-SilverIcon",
    Gold   = "Interface\\MoneyFrame\\UI-GoldIcon",
}

function H.TierIconMarkup(tierName, size)
    local path = H.TIER_ICON[tierName]
    if not path then return "" end
    local iconSize = size or 14
    return string.format("|T%s:%d:%d|t", path, iconSize, iconSize)
end

H.ROW_H          = 84   -- Blizzard ACHIEVEMENTBUTTON_COLLAPSEDHEIGHT
H.PAD            = 8
H.ICON_FRAME_SZ  = 60
H.SHIELD_SPACE   = 76    -- Platz für Shield rechts (inkl. Puffer)
H.PROGRESS_H     = 8
-- Wappenreihe (PLAN_ERFOLGE_WAPPEN Schritt 3, Blizzard MiniAchievementTemplate)
H.TIER_SHIELD_SZ   = 42  -- ACHIEVEMENTUI_PROGRESSIVEWIDTH
H.TIER_SHIELD_GAP  = 4   -- Blizzard: nächstes Wappen TOPRIGHT +4
H.TIER_ROW_TOP     = 56  -- Oberkante der Reihe unter Titel und Beschreibung
H.TIER_ROW_EXTRA   = 50  -- ACHIEVEMENTUI_PROGRESSIVEHEIGHT: so viel wächst die Zeile beim Aufklappen
H.TIER_COIN_SZ     = 14  -- Münze oben links als Stufenkennung (E-EW2)
H.TIER_LOCKED_ALPHA = 0.45

local TEX_PROG_BORDER = "Interface\\AchievementFrame\\UI-Achievement-Progressive-IconBorder"
local TEX_PROG_SHIELD = "Interface\\AchievementFrame\\UI-Achievement-Progressive-Shield"
local TEX_PROG_SHIELD_NOPOINTS = "Interface\\AchievementFrame\\UI-Achievement-Progressive-Shield-NoPoints"

-- ============================================================
-- Lokalisierung
-- ============================================================
function H.loc(de, en)
    return (ArcadiaNexus.ActiveLocale == "deDE") and de or en
end

-- Only the display label is translated; tierName and achievement IDs stay canonical.
function H.TierLabel(name)
    local keys = { Bronze = "ach_tier_bronze", Silber = "ach_tier_silver", Silver = "ach_tier_silver", Gold = "ach_tier_gold" }
    local key = keys[name]
    return key and ArcadiaNexus.GetLocaleTable("UI")[key] or name
end

function H.ApplyAchievementIcon(texture, icon)
    local AI = ArcadiaNexus.AchievementIcons
    if AI and AI.ApplyToTexture then
        AI:ApplyToTexture(texture, icon)
        return
    end
    if not texture or not texture.SetTexture then return end
    local path = type(icon) == "string" and icon:gsub("\\", "/") or nil
    local ok = texture:SetTexture(path or 134400)
    if (ok == nil or ok == false) and not texture:GetTexture() then
        texture:SetTexture(134400)
    end
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    texture:Show()
end

-- ============================================================
-- Blizzard-Farben: completed=rot(0.7,0.15,0.05), gesperrt=grau(0.5,0.5,0.5)
-- ============================================================
function H.SetParchment(row, anyUnlocked, allUnlocked)
    if not row._achBg then
        row._achBg = row:CreateTexture(nil, "BACKGROUND", nil, 0)
        row._achBg:SetAllPoints(row)
        row._achGlow = row:CreateTexture(nil, "BACKGROUND", nil, 1)
        row._achGlow:SetAllPoints(row)
        row._achGlow:SetBlendMode("ADD")
        row._achBorder = CreateFrame("Frame", nil, row, "BackdropTemplate")
        row._achBorder:SetAllPoints(row)
        row._achBorder:SetBackdrop({
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileEdge = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        row._achBorder:SetBackdropColor(0, 0, 0, 0)
        row._achBorder:SetFrameLevel(row:GetFrameLevel() + 2)
    end

    if anyUnlocked then
        row._achBg:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal")
        row._achBg:SetAlpha(allUnlocked and 0.9 or 0.55)
    else
        row._achBg:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Parchment-Horizontal-Desaturated")
        row._achBg:SetAlpha(0.5)
    end
    row._achBg:Show()

    if allUnlocked then
        row._achGlow:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Parchment-Highlight")
        row._achGlow:SetAlpha(0.25)
        row._achGlow:Show()
    else
        row._achGlow:Hide()
    end

    if anyUnlocked then
        row._achBorder:SetBackdropBorderColor(0.7, 0.15, 0.05, 0.9)
    else
        row._achBorder:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.6)
    end
    row._achBorder:Show()
end

-- ============================================================
-- TitleBar-Hintergrund (goldener Balken hinter dem Titel)
-- Blizzard: UI-Achievement-Borders, TexCoords 0,1, 0.66015625,0.73828125
-- ============================================================
function H.BuildTitleBar(row, textX, textW, anyUnlocked, allUnlocked)
    local titleBarH = 20
    if not row._achTitleBar then
        row._achTitleBar = row:CreateTexture(nil, "ARTWORK", nil, 1)
        row._achTitleBar:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Borders")
        row._achTitleBar:SetTexCoord(0, 0.9765625, 0.66015625, 0.73828125)
        row._achTitleBar:SetPoint("TOPLEFT",  row, "TOPLEFT",  2,               -4)
        row._achTitleBar:SetPoint("TOPRIGHT", row, "TOPRIGHT", -(H.SHIELD_SPACE - 4), -4)
        row._achTitleBar:SetHeight(titleBarH)
    end
    local bar = row._achTitleBar
    if allUnlocked then
        bar:SetAlpha(0.85)
        bar:SetDesaturated(false)
    elseif anyUnlocked then
        bar:SetAlpha(0.55)
        bar:SetDesaturated(false)
    else
        bar:SetAlpha(0.30)
        bar:SetDesaturated(true)
    end
    bar:Show()
end

-- ============================================================
-- Shield rechts
-- Blizzard-XML: Shield Button TOPRIGHT x=-6 y=0, Size 64x64
-- Icon-Texture TOPRIGHT x=0 y=-6 auf Shield, TexCoords completed=(0,0.5,0,0.5)
-- DateCompleted: TOP relativePoint=BOTTOM x=-2 y=6 auf Shield, Size 100x14, CENTER
-- Gibt shieldFrame zurück (für externen Datum-Anchor falls nötig)
-- ============================================================
function H.BuildShield(row, tier, isUnlocked, isPartial, dateStr)
    local SHIELD_W = 64
    local SHIELD_H = 64

    if not row._achShieldFrame then
        local shieldFrame = CreateFrame("Frame", nil, row)
        shieldFrame:SetSize(SHIELD_W, SHIELD_H)
        shieldFrame:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, 0)

        local shieldTex = shieldFrame:CreateTexture(nil, "BACKGROUND", nil, 0)
        shieldTex:SetSize(66, SHIELD_H)
        shieldTex:SetPoint("TOPRIGHT", shieldFrame, "TOPRIGHT", 0, -6)
        shieldTex:SetTexture("Interface\\AchievementFrame\\UI-Achievement-Shields")

        local pts = shieldFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        pts:SetSize(42, 16)
        pts:SetPoint("TOPRIGHT", shieldFrame, "TOPRIGHT", -13, -26)
        pts:SetJustifyH("CENTER")

        local dateLbl = shieldFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        dateLbl:SetSize(100, 14)
        dateLbl:SetPoint("TOP", shieldFrame, "BOTTOM", -2, 6)
        dateLbl:SetJustifyH("CENTER")
        dateLbl:SetTextColor(1.00, 0.82, 0.00)

        row._achShieldFrame = shieldFrame
        row._achShieldTex   = shieldTex
        row._achShieldPts   = pts
        row._achShieldDate  = dateLbl
    end

    local shieldFrame = row._achShieldFrame
    local shieldTex   = row._achShieldTex
    local pts         = row._achShieldPts
    local dateLbl     = row._achShieldDate

    if isUnlocked or isPartial then
        shieldTex:SetTexCoord(0, 0.5, 0, 0.5)
        shieldTex:SetDesaturated(false)
        shieldTex:SetAlpha(1)
    else
        shieldTex:SetTexCoord(0.5, 1, 0, 0.5)
        shieldTex:SetDesaturated(true)
        shieldTex:SetAlpha(0.6)
    end

    pts:SetText(tostring(tier.xp or 0))
    pts:SetTextColor(
        (isUnlocked or isPartial) and 1.0 or 0.5,
        (isUnlocked or isPartial) and 1.0 or 0.5,
        (isUnlocked or isPartial) and 1.0 or 0.5
    )

    if dateStr and dateStr ~= "" then
        dateLbl:SetText(dateStr)
    else
        dateLbl:SetText("")
    end
    shieldFrame:Show()

    return shieldFrame
end

-- ============================================================
-- ProgressBar (zentriert unter Titel+Desc, links ausgerichtet)
-- ============================================================
function H.BuildProgressBar(row, textX, textW, nextTier, current)
    if not nextTier then
        if row._achProgressFrame then row._achProgressFrame:Hide() end
        return
    end

    local tc      = H.TIER_COLOR[nextTier.tierName] or { 0.7, 0.7, 0.7 }
    local target  = nextTier.target or 1
    local pct     = math.min(1.0, current / math.max(target, 1))
    local BAR_W   = math.min(math.floor(textW * 0.6), 200)

    if not row._achProgressFrame then
        local container = CreateFrame("Frame", nil, row)
        local barBg = container:CreateTexture(nil, "ARTWORK", nil, 1)
        barBg:SetTexture("Interface\\Buttons\\WHITE8X8")
        local barFill = container:CreateTexture(nil, "ARTWORK", nil, 2)
        barFill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        local barBorder = CreateFrame("Frame", nil, container, "BackdropTemplate")
        barBorder:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        local progLbl = container:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        progLbl:SetTextColor(0.68, 0.62, 0.50)

        row._achProgressFrame  = container
        row._achProgressBg     = barBg
        row._achProgressFill   = barFill
        row._achProgressBorder = barBorder
        row._achProgressLbl    = progLbl
    end

    local container = row._achProgressFrame
    container:SetSize(BAR_W + 100, H.PROGRESS_H + 4)
    container:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", textX, 20)

    row._achProgressBg:SetSize(BAR_W, H.PROGRESS_H)
    row._achProgressBg:SetPoint("LEFT", container, "LEFT", 0, 0)
    row._achProgressBg:SetVertexColor(0.12, 0.10, 0.06, 0.80)

    if pct > 0 then
        row._achProgressFill:SetSize(math.max(2, BAR_W * pct), H.PROGRESS_H)
        row._achProgressFill:SetPoint("LEFT", row._achProgressBg, "LEFT", 0, 0)
        row._achProgressFill:SetVertexColor(tc[1] * 0.85, tc[2] * 0.85, tc[3] * 0.85, 0.95)
        row._achProgressFill:Show()
    else
        row._achProgressFill:Hide()
    end

    row._achProgressBorder:SetPoint("TOPLEFT",     row._achProgressBg, "TOPLEFT",    -1,  1)
    row._achProgressBorder:SetPoint("BOTTOMRIGHT", row._achProgressBg, "BOTTOMRIGHT", 1, -1)
    row._achProgressBorder:SetBackdropBorderColor(tc[1] * 0.6, tc[2] * 0.6, tc[3] * 0.6, 0.7)
    row._achProgressBorder:SetFrameLevel(row:GetFrameLevel() + 3)

    row._achProgressLbl:SetPoint("LEFT", row._achProgressBg, "RIGHT", 6, 0)
    -- Kurzform wie im Tooltip der Wappen: „Klingende Münze“ rechnet mit Nachkommastellen und Zielen bis 1e15 (N-022)
    local Fmt = ArcadiaNexus.Format
    row._achProgressLbl:SetText(
        Fmt.Compact(math.min(current, target)) .. "/" .. Fmt.Compact(target) ..
        "  |cff" ..
        string.format("%02x%02x%02x",
            math.floor(tc[1] * 255),
            math.floor(tc[2] * 255),
            math.floor(tc[3] * 255)) ..
        H.TierIconMarkup(nextTier.tierName, 14) .. " " .. H.TierLabel(nextTier.tierName) .. "|r"
    )
    container:Show()
end

-- ============================================================
-- Aufgeklappter Bereich: Wappen nebeneinander (PLAN_ERFOLGE_WAPPEN Schritt 3)
-- Vorlage Blizzard MiniAchievementTemplate (42×42): Symbol, Progressive-Rand, Schild mit Punkten.
-- Zusätzlich die Münze oben links (E-EW2); nicht erreichte Stufen entsättigt und blass (E-EW3).
-- ============================================================

local _shieldPool = nil

local function ShieldTooltip(self)
    local d = self._achShieldData
    if not d then return end
    if d.row and d.row._achHl then d.row._achHl:Show() end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddDoubleLine(d.name, d.date or "", 1, 0.82, 0, 0.5, 0.5, 0.5)
    if d.desc and d.desc ~= "" then GameTooltip:AddLine(d.desc, 1, 1, 1, true) end
    if d.progress then GameTooltip:AddLine(d.progress, 0.6, 0.6, 0.6) end
    GameTooltip:Show()
end

local function ShieldLeave(self)
    GameTooltip:Hide()
    local d = self._achShieldData
    if d and d.row and d.row._achHl then d.row._achHl:Hide() end
end

local function CreateShield(poolParent)
    local S = H.TIER_SHIELD_SZ
    -- Button mit OnClick: Ziel für den Gamepad-Fokus (Hover zeigt den Tooltip); der Klick tut nichts
    -- und klappt die Zeile nicht zu.
    local f = CreateFrame("Button", nil, poolParent)
    f:SetSize(S, S)
    f:SetScript("OnClick", function() end)
    f:SetScript("OnEnter", ShieldTooltip)
    f:SetScript("OnLeave", ShieldLeave)

    f._icon = f:CreateTexture(nil, "BACKGROUND")
    f._icon:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
    f._icon:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)

    f._border = f:CreateTexture(nil, "BORDER")
    f._border:SetAllPoints(f)
    f._border:SetTexture(TEX_PROG_BORDER)
    f._border:SetTexCoord(0, 0.65625, 0, 0.65625)

    f._shield = f:CreateTexture(nil, "ARTWORK")
    f._shield:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -12)
    f._shield:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 16, -16)
    f._shield:SetTexCoord(0, 0.75, 0, 0.75)

    f._points = f:CreateFontString(nil, "OVERLAY", "GameFontWhiteSmall")
    f._points:SetSize(18, 18)
    f._points:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 3)
    f._points:SetJustifyV("BOTTOM")

    f._coin = f:CreateTexture(nil, "OVERLAY", nil, 2)
    f._coin:SetSize(H.TIER_COIN_SZ, H.TIER_COIN_SZ)
    f._coin:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    return f
end

local function GetShieldPool()
    if not _shieldPool then
        local poolParentRef
        _shieldPool = ArcadiaNexus.UI.FramePool.New({
            name = "Achievement.TierShields",
            create = function(poolParent)
                poolParentRef = poolParent
                return CreateShield(poolParent)
            end,
            onRelease = function(f)
                f:Hide()
                f:ClearAllPoints()
                f._achShieldData = nil
                if poolParentRef then f:SetParent(poolParentRef) end
            end,
        })
    end
    return _shieldPool
end

H.GetShieldPool = GetShieldPool

--- Gibt die Wappen eines Containers an den Pool zurück.
function H.ReleaseTierShields(container)
    local list = container and container._achShields
    if not list then return end
    local pool = GetShieldPool()
    for i = #list, 1, -1 do
        pool:Release(list[i])
        list[i] = nil
    end
end

--- Text des Tooltips eines Wappens (E-EW4). Getrennt, damit Tests ihn prüfen können.
function H.TierShieldInfo(group, tier, unlocked, progress)
    local L = ArcadiaNexus.GetLocaleTable("UI")
    local ts = unlocked[tier.id]
    local isUL = ts ~= nil
    local info = {
        name = (H.loc(group.title_de, group.title_en) or "?") .. " – " .. H.TierLabel(tier.tierName),
        desc = H.loc(tier.desc_de, tier.desc_en) or "",
        unlocked = isUL,
    }
    if isUL then
        if type(ts) == "number" and ts > 0 then info.date = ArcadiaNexus.Format.Date(ts) end
    elseif not group.secret then
        local prog = progress[group.id]
        local current, target = (prog and prog.current) or 0, tier.target or 1
        -- Nie %d: Ziele über 2^31 (z. B. 1e11 Marken) lösen im Client „integer overflow“ aus. Compact zeigt
        -- unter 10 000 die volle Zahl, darüber die Kurzform.
        local Fmt = ArcadiaNexus.Format
        info.progress = string.format(L.ach_shield_progress, Fmt.Compact(math.min(current, target)), Fmt.Compact(target))
    end
    return info
end

--- Baut die Wappenreihe in `container` (zentriert, eine Reihe; nie mehr als 3 Stufen).
function H.BuildTierShields(container, group, unlocked, progress, row)
    H.ReleaseTierShields(container)
    container._achShields = container._achShields or {}
    local tiers = group.tiers or {}
    local n = #tiers
    local S, gap = H.TIER_SHIELD_SZ, H.TIER_SHIELD_GAP
    local rowW = n * S + math.max(n - 1, 0) * gap
    local pool = GetShieldPool()

    for i, tier in ipairs(tiers) do
        local f = pool:Acquire({})
        -- Sofort eintragen: Scheitert der Aufbau danach, gibt ReleaseTierShields auch dieses Wappen frei.
        container._achShields[i] = f
        f:SetParent(container)
        f:SetFrameLevel(container:GetFrameLevel() + 2)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", container, "TOP", -rowW / 2 + (i - 1) * (S + gap), 0)

        local info = H.TierShieldInfo(group, tier, unlocked, progress)
        info.row = row
        f._achShieldData = info
        local isUL = info.unlocked

        H.ApplyAchievementIcon(f._icon, group.icon)
        f._icon:SetDesaturated(not isUL)
        f._border:SetDesaturated(not isUL)
        local xp = tier.xp or 0
        f._shield:SetTexture(xp > 0 and TEX_PROG_SHIELD or TEX_PROG_SHIELD_NOPOINTS)
        f._shield:SetDesaturated(not isUL)
        f._points:SetText(xp > 0 and tostring(xp) or "")
        if isUL then f._points:SetTextColor(1, 1, 1) else f._points:SetTextColor(0.5, 0.5, 0.5) end
        f._coin:SetTexture(H.TIER_ICON[tier.tierName] or "Interface\\Icons\\INV_Misc_QuestionMark")
        f._coin:SetDesaturated(not isUL)
        f:SetAlpha(isUL and 1 or H.TIER_LOCKED_ALPHA)
        f:Show()
    end
end

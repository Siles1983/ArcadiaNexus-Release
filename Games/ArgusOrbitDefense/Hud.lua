-- ============================================================
--  ArgusOrbitDefense – Hud.lua
--  Teil des Renderers: Kopfzeile, unteres Band und die Auswahl der Verbesserungen (GDD §4 und §8).
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
local R = ArcadiaNexus.AOD_Renderer

local WHITE = "Interface\\Buttons\\WHITE8X8"
local SHIP  = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusOrbitDefense\\Assets\\aod_ship"
local ICONS = "Interface\\Icons\\"

local function Loc() return ArcadiaNexus.GetLocaleTable("ARGUSORBDEFENSE") or {} end

R.UPGRADE_ICONS = {
    RATE   = ICONS .. "Ability_Hunter_RunningShot",
    RANGE  = ICONS .. "Ability_Hunter_SniperShot",
    PIERCE = ICONS .. "Ability_PierceDamage",
    TWIN   = ICONS .. "Ability_DualWield",
    SHIELD = ICONS .. "Spell_Holy_PowerWordShield",
    START  = ICONS .. "Spell_Holy_DevineShield",
    MAGNET = ICONS .. "Spell_Nature_EyeOfTheStorm",
    BOMB   = ICONS .. "Spell_Holy_HolyNova",
    LUCK   = ICONS .. "INV_Misc_Dice_01",
    HULL   = ICONS .. "Trade_Engineering",
}

local function Text(parent, font, point, x, y, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY", font)
    fs:SetPoint(point, parent, point, x, y)
    fs:SetTextColor(r, g, b, 1)
    return fs
end

local function Tip(frame, get)
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", function()
        local title, text = get()
        if not title or not GameTooltip then return end
        GameTooltip:SetOwner(frame, "ANCHOR_TOP")
        GameTooltip:SetText(title)
        GameTooltip:AddLine(text or "", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- Die dunklen Felder dafür sind im Rahmen gemalt.
local function Strip(parent, x, y, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    return f
end

-- ── Aufbau ───────────────────────────────────────────────────
function R:_CreateHUD()
    local panel = self._panel
    if not panel then return end

    -- Kopfzeile: Level | Auftrag mit Balken | Punkte
    local head = Strip(panel, 37, -5, 546, 34)
    self._waveBox, self._scoreBox = head, head
    self._waveFS = Text(head, "GameFontNormal", "LEFT", 10, 0, 0.85, 0.78, 1)
    self._scoreFS = Text(head, "GameFontNormalLarge", "RIGHT", -10, 0, 1, 0.84, 0.35)
    self._missionFS = Text(head, "GameFontNormal", "CENTER", 0, 0, 1, 0.84, 0.35)
    local bar = CreateFrame("Frame", nil, head)
    bar:SetSize(170, 5)
    bar:SetPoint("BOTTOM", head, "BOTTOM", 0, 5)
    local back = bar:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(bar)
    back:SetColorTexture(0.2, 0.16, 0.32, 1)
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("LEFT", bar, "LEFT", 0, 0)
    fill:SetColorTexture(0.79, 0.65, 1, 1)
    fill:SetSize(1, 5)
    self._missionBar, self._missionFill = bar, fill

    -- Unteres Band: Leben | Schild, Schnellfeuer, Streuschuss | Verbesserungen
    local band = Strip(panel, 37, -483, 546, 27)
    self._livesBand = band
    local lives = CreateFrame("Frame", nil, band)
    lives:SetSize(112, 25)
    lives:SetPoint("LEFT", band, "LEFT", 6, 0)
    self._livesBox, self._livesTex = lives, {}
    for i = 1, 5 do
        local t = lives:CreateTexture(nil, "ARTWORK")
        t:SetSize(22, 22)
        t:SetPoint("LEFT", lives, "LEFT", (i - 1) * 21, 0)
        t:SetTexture(SHIP)
        self._livesTex[i] = t
    end
    Tip(lives, function() local L = Loc(); return L.lbl_lives, L.tip_lives end)

    local function Power(x, key)
        local f = CreateFrame("Frame", nil, band)
        f:SetSize(72, 25)
        f:SetPoint("LEFT", band, "LEFT", x, 0)
        local icon = f:CreateTexture(nil, "ARTWORK")
        icon:SetSize(23, 23)
        icon:SetPoint("LEFT", f, "LEFT", 0, 0)
        icon:SetTexture(self.POWER_ICONS[key:upper()])
        local fs = Text(f, "GameFontNormalSmall", "LEFT", 26, 0, 1, 1, 1)
        Tip(f, function() local L = Loc(); return L["pu_" .. key], L["tip_" .. key] end)
        return f, fs
    end
    self._shieldHUD, self._shieldFS = Power(140, "shield")
    self._rapidHUD, self._rapidFS   = Power(214, "rapid")
    self._spreadHUD, self._spreadFS = Power(288, "spread")

    self._upgradeSlots = {}
    for i = 1, 9 do
        local f = CreateFrame("Frame", nil, band)
        f:SetSize(17, 17)
        f:SetPoint("RIGHT", band, "RIGHT", -6 - (9 - i) * 19, 0)
        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(f)
        bg:SetColorTexture(0.2, 0.16, 0.32, 1)
        f._icon = f:CreateTexture(nil, "ARTWORK")
        f._icon:SetAllPoints(f)
        f._icon:Hide()
        Tip(f, function()
            local L = Loc()
            if not f._id then return L.up_empty, L.up_empty_tip end
            return L["up_" .. f._id], L["up_" .. f._id .. "_tip"]
        end)
        self._upgradeSlots[i] = f
    end
    head:Hide(); band:Hide()
end

-- ── Auftrag in Worten ────────────────────────────────────────
--- Text und Füllstand (0 bis 1) der Kopfzeile. Ohne Balken: nil.
function R:MissionText(gs)
    local L, Logic, m = Loc(), ArcadiaNexus.AOD_Logic, gs.mission
    local kind = m and m.kind or "clear"
    if kind == "protect" then
        return string.format(L.hud_protect, math.max(1, m.wave), #Logic.LEVELS[gs.level].waves), m.crystal.hp / Logic.CRYSTAL_HP
    elseif kind == "collect" then return string.format(L.hud_collect, m.got, m.need), m.got / m.need
    elseif kind == "survive" then return string.format(L.hud_survive, math.ceil(m.time)), m.time / m.total
    elseif kind == "convoy" then
        local last = m.ships[#m.ships]
        return string.format(L.hud_convoy, #m.ships + m.arrived, Logic.CONVOY_SHIPS), last and math.max(0, math.min(1, last.x / gs.fieldW)) or 1
    elseif kind == "boss" and gs.boss then return L["boss_" .. gs.boss.id], gs.boss.total / gs.boss.max end
    return string.format(L.hud_clear, #gs.meteors + #gs.hunters), nil
end

-- ── Anzeige ──────────────────────────────────────────────────
function R:_ShowHUD(on)
    for _, f in ipairs({ self._waveBox, self._livesBand }) do if on then f:Show() else f:Hide() end end
end

function R:UpdateHUD(gs)
    if not gs or not self._waveFS then return end
    local L = Loc()
    self._scoreFS:SetText(ArcadiaNexus.Format.Score(gs.score or 0))
    if gs.gameMode == "levels" then self._waveFS:SetText(string.format(L.hud_level, gs.level or 1))
    else self._waveFS:SetText(string.format(L.overlay_wave, gs.wave or 1)) end

    local text, part = self:MissionText(gs)
    self._missionFS:SetText(text or "")
    self._missionFS:ClearAllPoints()
    self._missionFS:SetPoint("CENTER", self._waveBox, "CENTER", 0, part and 4 or 0)
    if part then
        self._missionFill:SetWidth(math.max(1, 170 * part))
        self._missionBar:Show()
    else self._missionBar:Hide() end

    for i, t in ipairs(self._livesTex) do t:SetAlpha(i <= (gs.lives or 0) and 1 or 0.15) end
    for _, p in ipairs({ { self._shieldHUD, self._shieldFS, gs.shieldTimer }, { self._rapidHUD, self._rapidFS, gs.rapidTimer },
        { self._spreadHUD, self._spreadFS, gs.spreadTimer } }) do
        local on = p[3] and p[3] > 0
        p[2]:SetText(on and string.format("%.1f s", p[3]) or "–")
        p[1]:SetAlpha(on and 1 or 0.4)
    end

    local n = 0
    for _, def in ipairs(ArcadiaNexus.AOD_Logic.UPGRADES) do
        for _ = 1, gs.upgrades and gs.upgrades[def.id] or 0 do
            n = n + 1
            local slot = self._upgradeSlots[n]
            if slot and slot._id ~= def.id then
                slot._id = def.id
                slot._icon:SetTexture(self.UPGRADE_ICONS[def.id])
                slot._icon:Show()
            end
        end
    end
    for i = n + 1, #self._upgradeSlots do
        local slot = self._upgradeSlots[i]
        if slot._id then slot._id = nil; slot._icon:Hide() end
    end
end

-- ── Verbesserung wählen ──────────────────────────────────────
local CARD_W, CARD_H = 156, 200

function R:_CreateUpgradeCards()
    local stage = self._stage
    local ov = CreateFrame("Frame", nil, stage, "BackdropTemplate")
    ov:SetAllPoints(stage)
    ov:SetFrameStrata("DIALOG")
    ov:SetFrameLevel(stage:GetFrameLevel() + 60)
    ov:SetBackdrop({ bgFile = WHITE })
    ov:SetBackdropColor(0.03, 0.02, 0.07, 0.88)
    ov:EnableMouse(true)
    ov._title = Text(ov, "GameFontNormalHuge", "TOP", 0, -52, 1, 0.84, 0.35)
    ov._sub = Text(ov, "GameFontHighlight", "TOP", 0, -84, 1, 1, 1)
    ov._cards = {}
    for i = 1, 3 do
        local card = CreateFrame("Button", nil, ov, "BackdropTemplate")
        card:SetSize(CARD_W, CARD_H)
        card:SetPoint("CENTER", ov, "CENTER", (i - 2) * (CARD_W + 16), -16)
        card:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
        card:SetBackdropColor(0.14, 0.11, 0.24, 1)
        card:SetBackdropBorderColor(0.55, 0.45, 0.8, 1)
        card._icon = card:CreateTexture(nil, "ARTWORK")
        card._icon:SetSize(48, 48)
        card._icon:SetPoint("TOP", card, "TOP", 0, -18)
        card._name = Text(card, "GameFontNormal", "TOP", 0, -76, 1, 0.84, 0.35)
        card._name:SetWidth(CARD_W - 16)
        card._tip = Text(card, "GameFontHighlightSmall", "TOP", 0, -100, 1, 1, 1)
        card._tip:SetWidth(CARD_W - 20)
        card._step = Text(card, "GameFontNormalSmall", "BOTTOM", 0, 12, 0.7, 0.65, 0.85)
        card:SetScript("OnEnter", function() card:SetBackdropBorderColor(1, 0.84, 0.35, 1) end)
        card:SetScript("OnLeave", function() card:SetBackdropBorderColor(0.55, 0.45, 0.8, 1) end)
        card:SetScript("OnClick", function()
            if card._id then ArcadiaNexus.AOD_Engine:PickUpgrade(card._id, ov._stageId) end
        end)
        ov._cards[i] = card
    end
    ov._padStart = ov._cards[1]
    ov:Hide()
    self._upgradeOv = ov
end

function R:ShowUpgradeChoice(gs)
    local UI, L, Logic = ArcadiaNexus.UI, Loc(), ArcadiaNexus.AOD_Logic
    if not self._upgradeOv then self:_CreateUpgradeCards() end
    local ov = self._upgradeOv
    UI.HideResultDialog(self._stage)
    ov._stageId = gs.stageId
    ov._title:SetText(L.up_title)
    local due = Logic:PicksDue(gs)
    ov._sub:SetText(due > 1 and string.format(L.up_sub_more, due) or L.up_sub)
    local max = {}
    for _, def in ipairs(Logic.UPGRADES) do max[def.id] = def.max end
    for i, card in ipairs(ov._cards) do
        local id = gs.offer and gs.offer[i]
        card._id = id
        if id then
            card._icon:SetTexture(self.UPGRADE_ICONS[id])
            card._name:SetText(L["up_" .. id])
            card._tip:SetText(L["up_" .. id .. "_tip"])
            card._step:SetText(max[id] and string.format(L.up_step, Logic:Upgrade(gs, id) + 1, max[id]) or L.up_always)
            card:Show()
        else card:Hide() end
    end
    self:UpdateHUD(gs)
    ov:Show()
    if UI.PushInputOverlay then UI.PushInputOverlay(ov) end
end

function R:HideUpgradeChoice()
    local UI = ArcadiaNexus.UI
    if not self._upgradeOv then return end
    self._upgradeOv:Hide()
    if UI.PopInputOverlay then UI.PopInputOverlay(self._upgradeOv) end
end

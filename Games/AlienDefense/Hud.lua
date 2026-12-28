-- ============================================================
--  AlienDefense – Hud.lua
--  Teil des Renderers: Kopfzeile, unteres Band und die Werkstatt zwischen den Wellen (GDD §4 und §8).
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
local R = ArcadiaNexus.AD_Renderer

local WHITE = "Interface\\Buttons\\WHITE8X8"
local PATH  = "Interface\\AddOns\\ArcadiaNexus\\Games\\AlienDefense\\assets\\"
local GOLD  = { 1, 0.84, 0.35 }
local function IconPath(name) return PATH .. "ad_icon_" .. name end
-- Symbol je Angebot der Werkstatt und je Waffe
local ITEM_ICONS   = { REPAIR = "repair", REBUILD = "repair", GUN = "gun", ROOF = "roof", RATE = "rate", ROCKET = "rocket", DOME = "dome" }
local WEAPON_ICONS = { SINGLE = "single", DOUBLE = "double", LASER = "laser" }

local function Loc() return ArcadiaNexus.GetLocaleTable("ALIENDEFENSE") end

local function Text(parent, font, point, x, y, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY", font)
    fs:SetPoint(point, parent, point, x, y)
    fs:SetTextColor(r or 1, g or 1, b or 1, 1)
    return fs
end

local function Icon(parent, size, path, x)
    local tex = parent:CreateTexture(nil, "ARTWORK")
    tex:SetSize(size, size)
    tex:SetPoint("LEFT", parent, "LEFT", x, 0)
    tex:SetTexture(path)
    return tex
end

local function Strip(parent, x, y, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    return f
end

local function Tip(frame, title, text)
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", function()
        if not GameTooltip then return end
        GameTooltip:SetOwner(frame, "ANCHOR_TOP")
        GameTooltip:SetText(Loc()[title])
        if text then GameTooltip:AddLine(Loc()[text], 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- ── Kopfzeile und Band ───────────────────────────────────────
function R:_CreateHUD()
    local head = Strip(self._panel, 30, -5, 560, 34)     -- die dunklen Felder sind im Rahmen gemalt
    self._headBox = head
    self._waveFS    = Text(head, "GameFontNormal", "LEFT", 10, 0, 0.85, 0.78, 1)
    self._missionFS = Text(head, "GameFontNormal", "CENTER", 0, 0, GOLD[1], GOLD[2], GOLD[3])
    self._scoreFS   = Text(head, "GameFontNormalLarge", "RIGHT", -10, 0, GOLD[1], GOLD[2], GOLD[3])
    local bar = CreateFrame("Frame", nil, head)
    bar:SetSize(180, 6)
    bar:SetPoint("BOTTOM", head, "BOTTOM", 0, 3)
    local back = bar:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(bar)
    back:SetTexture(WHITE)
    back:SetVertexColor(0.25, 0.1, 0.1, 1)
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("LEFT", bar, "LEFT", 0, 0)
    fill:SetTexture(WHITE)
    fill:SetVertexColor(0.95, 0.35, 0.25, 1)
    fill:SetSize(1, 6)
    self._bossBar, self._bossFill = bar, fill

    local band = Strip(self._panel, 30, -483, 560, 27)
    self._bandBox = band
    local function Cell(x, w, icon, title, tip)     -- Rückgabe: Rahmen, Text, Symbol
        local f = CreateFrame("Frame", nil, band)
        f:SetSize(w, 25)
        f:SetPoint("LEFT", band, "LEFT", x, 0)
        local tex = Icon(f, 24, IconPath(icon), 0)
        Tip(f, title, tip)
        return f, Text(f, "GameFontNormal", "LEFT", 30, 0), tex
    end
    self._scrapBox, self._scrapFS = Cell(10, 100, "scrap", "hud_scrap", "hud_scrap_tip")
    self._rocketBox, self._rocketFS = Cell(120, 100, "rocket", "shop_ROCKET", "shop_ROCKET_tip")
    self._domeBox, self._domeFS = Cell(234, 130, "dome", "shop_DOME", "shop_DOME_tip")
    self._weaponBox, self._weaponFS, self._weaponIcon = Cell(378, 180, "single", "hud_weapon", "hud_weapon_tip")
    self:_ShowHUD(false)
end

function R:_ShowHUD(on)
    for _, f in ipairs({ self._headBox, self._bandBox }) do if on then f:Show() else f:Hide() end end
end

function R:UpdateHUD(gs)
    if not gs or not self._waveFS then return end
    local L, Logic = Loc(), ArcadiaNexus.AD_Logic
    local wave = gs.wave > Logic.WAVE_COUNT and string.format(L.hud_endless, gs.wave) or string.format(L.hud_wave, gs.wave, Logic.WAVE_COUNT)
    self._waveFS:SetText(wave .. " · " .. L["diff_" .. gs.difficulty])
    self._scoreFS:SetText(ArcadiaNexus.Format.Score(gs.score))

    local boss, left = gs.boss, #gs.aliens
    for _, squad in ipairs(gs.squads) do left = left + (squad.foes and #squad.foes or 0) end
    self._missionFS:SetText(boss and L["boss_" .. boss.id] or string.format(L.hud_left, left))
    self._missionFS:ClearAllPoints()
    self._missionFS:SetPoint("CENTER", self._headBox, "CENTER", 0, boss and 5 or 0)
    if boss then
        self._bossFill:SetWidth(math.max(1, 180 * boss.hp / boss.max))
        self._bossBar:Show()
    else self._bossBar:Hide() end

    self._scrapFS:SetText(tostring(gs.scrap))
    self._rocketFS:SetText(gs.up.ROCKET > 0 and "W: " .. gs.rockets or "–")
    self._rocketBox:SetAlpha(gs.rockets > 0 and 1 or 0.4)
    local dome, ready = "–", false
    if gs.up.DOME > 0 then
        if gs.domeT > 0 then dome, ready = string.format("S: %.1f s", gs.domeT), true
        elseif not Logic:Stands(gs, "POWER") then dome = L.hud_no_power
        elseif gs.domeLoad > 0 then dome = string.format("S: %d s", math.ceil(gs.domeLoad))
        else dome, ready = "S: " .. L.hud_ready, true end
    end
    self._domeFS:SetText(dome)
    self._domeBox:SetAlpha(ready and 1 or 0.4)
    if self._weaponShown ~= gs.activeWeapon then
        self._weaponIcon:SetTexture(IconPath(WEAPON_ICONS[gs.activeWeapon] or "single"))
        self._weaponShown = gs.activeWeapon
    end
    local weapon = L["weapon_" .. gs.activeWeapon]
    self._weaponFS:SetText(gs.weaponTimer > 0 and string.format("%s: %d s", weapon, math.ceil(gs.weaponTimer)) or weapon)
end

-- ══════════════════════════════════════════════════════════════
--  WERKSTATT
-- ══════════════════════════════════════════════════════════════

local FOE_ORDER = { "S", "D", "B", "P", "H" }

local function Picture(parent, layer, name, x, y, w, h)
    local tex = parent:CreateTexture(nil, layer)
    tex:SetSize(w, h)
    tex:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    tex:SetTexture(name)
    return tex
end

-- Knopfbild ad_shop_btn: 116 px breit, die Enden bleiben, nur die Mitte wird gestreckt
local BTN_W, BTN_H, BTN_CAP = 116, 26, 24
local function Plate(btn, layer, w)
    local list, k = {}, BTN_CAP / BTN_W
    for i, part in ipairs({ { 0, BTN_CAP, 0, k }, { BTN_CAP, w - 2 * BTN_CAP, k, 1 - k }, { w - BTN_CAP, BTN_CAP, 1 - k, 1 } }) do
        list[i] = Picture(btn, layer, PATH .. "ad_shop_btn", part[1], 0, part[2], BTN_H)
        list[i]:SetTexCoord(part[3], part[4], 0, 1)
    end
    return list
end

--- Angebotsknopf: Symbol, Name, rechts der Preis. Die Beschreibung steht unten in der Hinweiszeile (Maus und Gamepad-Fokus).
function R:_ShopButton(ov, x, y, w, item, index)
    local btn = CreateFrame("Button", nil, ov)
    btn:SetSize(w, BTN_H)
    btn:SetPoint("TOPLEFT", ov, "TOPLEFT", x, y)
    btn._item, btn._index = item, index
    btn._plate, btn._glow = Plate(btn, "BACKGROUND", w), Plate(btn, "BORDER", w)
    for _, tex in ipairs(btn._glow) do
        tex:SetBlendMode("ADD")
        tex:SetVertexColor(1, 0.9, 0.6, 0.55)
        tex:Hide()
    end
    btn._icon  = Icon(btn, 20, IconPath(ITEM_ICONS[item]), 5)
    btn._name  = Text(btn, "GameFontHighlightSmall", "LEFT", 28, 0)
    btn._price = Text(btn, "GameFontNormalSmall", "RIGHT", -8, 0)
    local function Glow(on) for _, tex in ipairs(btn._glow) do tex:SetShown(on) end end
    btn:SetScript("OnEnter", function()
        Glow(true)
        ov._hint:SetText(Loc()["shop_" .. btn._item .. "_tip"])
    end)
    btn:SetScript("OnLeave", function()
        Glow(false)
        ov._hint:SetText(Loc().shop_hint)
    end)
    btn:SetScript("OnClick", function() ArcadiaNexus.AD_Engine:Buy(btn._item, btn._index, ov._waveId) end)
    ov._offers[#ov._offers + 1] = btn
    return btn
end

--- Nicht kaufbar: Knopf und Symbol grau und dunkel
local function Dim(btn, off)
    local v = off and 0.55 or 1
    for _, tex in ipairs({ btn._plate[1], btn._plate[2], btn._plate[3], btn._icon }) do
        tex:SetDesaturated(off)
        tex:SetVertexColor(v, v, v, 1)
    end
    v = off and 0.5 or 1
    btn._name:SetTextColor(v, v, v, 1)
end

function R:_CreateShop()
    local Logic, UI, L = ArcadiaNexus.AD_Logic, ArcadiaNexus.UI, Loc()
    local ov = CreateFrame("Frame", nil, self._stage)
    ov:SetAllPoints(self._stage)
    ov:SetFrameStrata("DIALOG")
    ov:SetFrameLevel(self._stage:GetFrameLevel() + 60)
    Picture(ov, "BACKGROUND", PATH .. "ad_shop_bg", 0, 0, Logic.FIELD_W, Logic.FIELD_H)     -- samt der drei Tafeln für Schrift
    ov:EnableMouse(true)
    ov._offers, ov._cols, ov._kinds = {}, {}, {}
    ov._title  = Text(ov, "GameFontNormalLarge", "TOPLEFT", 34, -13, GOLD[1], GOLD[2], GOLD[3])
    ov._scrap  = Text(ov, "GameFontNormalLarge", "TOPRIGHT", -34, -14, GOLD[1], GOLD[2], GOLD[3])
    ov._gain   = Text(ov, "GameFontHighlightSmall", "TOPLEFT", 34, -35)
    local scrap = ov:CreateTexture(nil, "ARTWORK")
    scrap:SetSize(24, 24)
    scrap:SetPoint("RIGHT", ov._scrap, "LEFT", -6, 0)
    scrap:SetTexture(IconPath("scrap"))
    ov._scrapIcon = scrap

    -- Vorschau der nächsten Welle
    local line = Strip(ov, 34, -58, 492, 32)
    ov._next = Text(line, "GameFontNormalSmall", "LEFT", 0, 0, 0.85, 0.78, 1)
    ov._next:SetJustifyH("LEFT")
    for _, kind in ipairs(FOE_ORDER) do
        local f = Strip(line, 0, 0, 96, 32)
        Tip(f, "foe_" .. kind)
        local def, art = Logic.FOES[kind], self.FOE_ART[kind]
        local tex = Icon(f, 24, art[1], 0)
        tex:SetSize(def.w * 0.8, def.h * 0.8)
        tex:SetVertexColor(art[2], art[3], art[4], 1)
        f._fs = Text(f, "GameFontHighlightSmall", "LEFT", 36, 0)
        f._fs:SetJustifyH("LEFT")
        ov._kinds[kind] = f
    end

    -- Je Gebäude eine Spalte, an derselben Stelle wie im Feld
    for i, id in ipairs(Logic.BUILDINGS) do
        local x, col = Logic:BuildingX(i) - Logic.BUILDING_W / 2, {}
        Picture(ov, "BORDER", PATH .. "ad_shop_card", x - 10, -96, 124, 192)
        local head = Strip(ov, x, -104, Logic.BUILDING_W, 92)
        Tip(head, "b_" .. id, "b_" .. id .. "_tip")
        col.id, col.art = id, Picture(head, "ARTWORK", self.BUILDING_ART[id][1][1], 0, 0, Logic.BUILDING_W, 60)
        col.name = Text(head, "GameFontNormalSmall", "TOP", 0, -65)
        col.name:SetText(L["b_" .. id])
        col.state = Text(head, "GameFontHighlightSmall", "TOP", 0, -79)
        col.fix = self:_ShopButton(ov, x - 6, -198, BTN_W, "REPAIR", i)
        self:_ShopButton(ov, x - 6, -226, BTN_W, "GUN", i)
        self:_ShopButton(ov, x - 6, -254, BTN_W, "ROOF", i)
        ov._cols[i] = col
    end

    for i, item in ipairs({ "RATE", "ROCKET", "DOME" }) do self:_ShopButton(ov, 22 + (i - 1) * 176, -298, 164, item) end

    ov._hint = ov:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ov._hint:SetPoint("CENTER", ov, "TOP", 0, -355)
    ov._hint:SetWidth(416)
    local go = UI.CreateArcadiaButton(ov, L.btn_next_wave, 170, 32)
    go:SetPoint("BOTTOM", ov, "BOTTOM", 95, 16)
    -- Auf dem Gamepad ist Feuern dieselbe Taste wie Anklicken: Wer am Wellenende noch schießt, soll die Werkstatt nicht überspringen.
    go:SetScript("OnClick", function()
        if GetTime() - ov._openedAt >= 0.8 then ArcadiaNexus.AD_Engine:ContinueToNextWave(ov._waveId) end
    end)
    local exit = UI.CreateArcadiaButton(ov, L.btn_exit, 170, 32)
    exit:SetPoint("BOTTOM", ov, "BOTTOM", -95, 16)
    exit:SetScript("OnClick", function()
        local E = ArcadiaNexus.AD_Engine
        if E.gameState and E.gameState.waveId == ov._waveId then E:StopGame() end
    end)
    ov._go, ov._exit, ov._padStart = go, exit, go
    ov:Hide()
    self._shop = ov
end

function R:RefreshShop(gs)
    local ov, L, Logic = self._shop, Loc(), ArcadiaNexus.AD_Logic
    if not ov then return end
    ov._waveId = gs.waveId
    ov._title:SetText(string.format(L.shop_title, gs.wave))
    ov._scrap:SetText(tostring(gs.scrap))
    local gain = string.format(L.shop_gain, gs.lastScrap or 0, ArcadiaNexus.Format.Score(gs.lastBonus or 0))
    if gs.lastRepair then gain = gain .. " · " .. string.format(L.shop_repaired, L["b_" .. Logic.BUILDINGS[gs.lastRepair]]) end
    ov._gain:SetText(gain)

    local def = Logic:WaveDef(gs.wave + 1)
    local times = def.boss and 1 or Logic.ASSAULTS
    ov._next:SetText(string.format(L.shop_next, gs.wave + 1) .. (def.boss and ": " .. L["boss_" .. def.boss] or ""))
    local shown = {}
    for _, kind in ipairs(FOE_ORDER) do
        if def[kind] then shown[#shown + 1] = kind else ov._kinds[kind]:Hide() end
    end
    -- Die Gegner teilen sich den Platz rechts neben dem Text; wird es eng, bleibt der Name dem Tooltip
    local from = ov._next:GetStringWidth() + 18
    local step = math.min(130, (492 - from) / math.max(1, #shown))
    for i, kind in ipairs(shown) do
        local f = ov._kinds[kind]
        f:ClearAllPoints()
        f:SetPoint("LEFT", f:GetParent(), "LEFT", from + (i - 1) * step, 0)
        f:SetWidth(step - 2)
        f._fs:SetText(def[kind] * times .. " ×" .. (step >= 104 and "\n" .. L["foe_" .. kind] or ""))
        f:Show()
    end

    local max = Logic:MaxHp(gs)
    for i, col in ipairs(ov._cols) do
        local b = gs.buildings[i]
        local state = b.hp > 0 and string.format(L.shop_hp, b.hp, max) or L.shop_ruin
        col.state:SetText(state)
        col.art:SetTexture(self.BUILDING_ART[col.id][b.hp > 0 and 1 or 2][1])
        col.state:SetTextColor(1, b.hp >= max and 1 or 0.7, b.hp >= max and 1 or 0.3, 1)
        col.fix._item = b.hp > 0 and "REPAIR" or "REBUILD"
    end
    for _, btn in ipairs(ov._offers) do
        local item, b = btn._item, gs.buildings[btn._index or 0]
        local price = Logic:Price(gs, item, btn._index)
        local name = L["shop_" .. item]
        if gs.up[item] and #Logic.SHOP[item].cost > 1 then name = string.format("%s %d/%d", name, gs.up[item], #Logic.SHOP[item].cost) end
        btn._name:SetText(name)
        local owned = b and b.mount == item or gs.up[item] and gs.up[item] > 0 and not price
        btn._price:SetText(price and tostring(price) or owned and L.shop_owned or "–")
        local can = price and price <= gs.scrap
        btn._price:SetTextColor(can and GOLD[1] or 0.9, can and GOLD[2] or owned and 0.9 or 0.35, can and GOLD[3] or owned and 0.9 or 0.3, 1)
        Dim(btn, not (can or owned))
    end
    self:UpdateHUD(gs)
end

function R:ShowShop(gs)
    local UI = ArcadiaNexus.UI
    if not self._shop then self:_CreateShop() end
    UI.HideResultDialog(self._stage)
    self:RefreshShop(gs)
    self._shop._hint:SetText(Loc().shop_hint)
    if not self._shop:IsShown() then
        self._shop._openedAt = GetTime()
        self._shop:Show()
        if UI.PushInputOverlay then UI.PushInputOverlay(self._shop) end
    end
end

function R:HideShop()
    local UI = ArcadiaNexus.UI
    if not self._shop then return end
    self._shop:Hide()
    if UI.PopInputOverlay then UI.PopInputOverlay(self._shop) end
end

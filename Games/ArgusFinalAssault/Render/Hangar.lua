local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Hangar (Phase 4.5)
    Games/ArgusFinalAssault/Render/Hangar.lua

    GDD §5.7, Umsetzungsvertrag §3.1 (Hangar.lua). Erreichbar von der Kapitelkarte (Knopf „Hangar“) und nach jedem
    Level (Ergebnisdialog). Links die Vindikaar (AFA-PL-11) auf dem Hangarbild (AFA-UI-04), rechts acht Systemkarten
    (Icon AFA-UI-06, Stufe, nächste Wirkung, Kosten oder Sperrgrund), darunter die Ausrüstung: Sekundärslot 1/2 mit
    Variante (Icons AFA-UI-07, ab Stufe 3) und Matrix-Fähigkeit. Phase 3.3: ausgerüstete Module auf dem Schiff.

    Regeln liegen in AFA_Progression (SystemState, Buy, SetVariant, Equip, SetAbility). Jede Änderung lädt den Slot
    frisch, wendet die Regel an und schreibt ihn mit AFA_Settings:SaveSlot zurück (Slot-Speicher, keine Buchung).
    Kauf nur mit Bestätigung, nie während eines Levels (keine Simulation aktiv).
]]

local A = _G.ArcadiaNexus
local R = A.AFA_Renderer
local GAME_ID = "ARGUSASSAULT"
local UI_ART = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\ui\\"
local PLAYER_ART = "Interface\\AddOns\\ArcadiaNexus\\Games\\ArgusFinalAssault\\assets\\player\\"

R.HANGAR_MEDIA = {
    bg = UI_ART .. "afa_hangar_bg",
    icons = UI_ART .. "afa_icons_upgrades",          -- 8 Zellen 128 px in Data.Upgrades.order
    variants = UI_ART .. "afa_icons_variants",       -- Zeile 1 Varianten, Zeile 2 Fähigkeiten
    ship = PLAYER_ART .. "afa_vindikaar_hangar",
}
local VARIANT_CELL = { parallel = 0, homing = 1, wide = 2, focused = 3, pierce = 4, pulse = 5 }
local ABILITY_CELL = { lightwave = 0, naaru = 1, bastion = 2 }
local PANEL_W, PANEL_H = 700, 440
local CARD_W, CARD_H, CARD_GAP = 186, 56, 6
local SHIP_PX = 280

local function Loc() return A.GetLocaleTable(GAME_ID) end
local function Engine() return A.AFA_Engine end

local function Text(parent, template, point, rel, relPoint, x, y)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormal")
    fs:SetPoint(point, rel, relPoint, x or 0, y or 0)
    return fs
end

--- Wirkung eines Systems auf Stufe lv als Text (nur Anzeige; Werte aus Data.Upgrades).
function R:SystemEffect(id, lv)
    local L, U = Loc(), A.AFA_Data.Upgrades
    local s = U[id]
    if lv < 1 and id ~= "shield" then return L.fx_none end
    if id == "main" then return string.format(L.fx_main, s.damage[lv], s.rate[lv], s.bolts[lv]) end
    if id == "side" then return string.format(L.fx_side, s.bolts[lv], s.damage[lv]) end
    if id == "spread" then return string.format(L.fx_spread, s.bolts[lv], s.arc[lv]) end
    if id == "light" then return string.format(L.fx_light, s.dps[lv], s.on[lv], s.cool[lv]) end
    if id == "shield" then return string.format(L.fx_shield, s.capacity[lv], s.regenBonus * lv) end
    if id == "hull" then return string.format(L.fx_hull, s.perLevel * lv) end
    if id == "engine" then return string.format(L.fx_engine, math.floor(s.perLevel * lv * 100 + 0.5)) end
    if id == "matrix" then
        local txt = string.format(L.fx_matrix, math.floor(s.chargeBonus * lv * 100 + 0.5))
        return lv >= s.twoChargesFrom and txt .. L.fx_matrix_two or txt
    end
    return ""
end

--- Kostenzeile einer Karte (Kosten, Maximum, Sperrgrund).
function R:SystemCostText(st)
    local L = Loc()
    if st.reason == "max" then return "|cff909090" .. L.hangar_max .. "|r" end
    if st.reason == "locked" then return "|cff909090" .. string.format(L.hangar_locked, st.unlockAfter) .. "|r" end
    if st.reason == "argunit" then return "|cffff6060" .. string.format(L.hangar_cost, st.nextCost) .. "|r" end
    return "|cffffd040" .. string.format(L.hangar_cost, st.nextCost) .. "|r"
end

local function Cell(tex, index, cols, row, rows)
    tex:SetTexCoord(index / cols, (index + 1) / cols, row / rows, (row + 1) / rows)
end

function R:_EnsureHangar()
    if self._hangar then return self._hangar end
    local UI, L, U, M = A.UI, Loc(), A.AFA_Data.Upgrades, R.HANGAR_MEDIA
    local p = CreateFrame("Frame", nil, self._canvas)
    p:SetSize(PANEL_W, PANEL_H)
    p:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    p:SetFrameLevel((self._canvas:GetFrameLevel() or 1) + 40)
    p:EnableMouse(true)
    p:Hide()
    local h = { panel = p, cards = {} }
    local bg = p:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(p)
    bg:SetTexture(M.bg)
    local ship = p:CreateTexture(nil, "ARTWORK")
    ship:SetSize(SHIP_PX, SHIP_PX)
    ship:SetPoint("CENTER", p, "LEFT", 160, 10)
    ship:SetTexture(M.ship)
    -- Module auf dem Hangarbild (3.3): dieselben Sprites wie im Spiel (AFA-PL-03…05), vergrößert auf die Sockel/den
    -- Bug von AFA-PL-11; sichtbar wie im Spiel, wenn das System in einem offenen Slot liegt und Stufe ≥ 1 hat
    local HM, Media = R.CFG.hangar_modules, A.AFA_Media
    local f = SHIP_PX / HM.src
    h.modules = {}
    for _, m in ipairs(HM.parts) do
        local a = Media.Get(HM.assets[m.id])
        local t = p:CreateTexture(nil, "ARTWORK", nil, m.sub or 1)
        local px = a.w * 2 * HM.scale * f                         -- Sprite-Pixel × Maßstab × Anzeige
        t:SetSize(px, px)
        -- Pivot auf den Ankerpunkt: Mitte = Anker + Versatz Pivot → Mitte (Media, WE = Pixel / 2)
        t:SetPoint("CENTER", ship, "CENTER", (m.at[1] - HM.src / 2 + (m.mirror and -a.ox or a.ox) * 2 * HM.scale) * f,
            (HM.src / 2 - m.at[2] + a.oy * 2 * HM.scale) * f)
        if m.mirror then t:SetTexCoord(1, 0, 0, 1) end
        t._path = a.path
        t:Hide()
        h.modules[#h.modules + 1] = { tex = t, id = m.id }
    end
    h.title = Text(p, "GameFontNormalLarge", "TOPLEFT", p, "TOPLEFT", 16, -12)
    h.title:SetText(L.hangar_title)
    h.argunit = Text(p, "GameFontHighlight", "TOPRIGHT", p, "TOPRIGHT", -16, -14)

    for i, id in ipairs(U.order) do
        local c = CreateFrame("Button", nil, p)
        c:SetSize(CARD_W, CARD_H)
        c:SetPoint("TOPLEFT", p, "TOPLEFT", 310 + ((i - 1) % 2) * (CARD_W + CARD_GAP),
            -44 - math.floor((i - 1) / 2) * (CARD_H + CARD_GAP))
        local back = c:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints(c)
        back:SetColorTexture(0.03, 0.03, 0.08, 0.78)
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetSize(44, 44)
        c.icon:SetPoint("LEFT", c, "LEFT", 6, 0)
        c.icon:SetTexture(M.icons)
        Cell(c.icon, i - 1, 8, 0, 1)
        c.name = Text(c, "GameFontNormalSmall", "TOPLEFT", c, "TOPLEFT", 56, -6)
        c.name:SetText(L["sys_" .. id])
        c.level = Text(c, "GameFontHighlightSmall", "TOPRIGHT", c, "TOPRIGHT", -6, -6)
        c.effect = Text(c, "GameFontDisableSmall", "TOPLEFT", c.name, "BOTTOMLEFT", 0, -3)
        c.effect:SetWidth(CARD_W - 62)
        c.cost = Text(c, "GameFontHighlightSmall", "BOTTOMRIGHT", c, "BOTTOMRIGHT", -6, 6)
        c.id = id
        c:RegisterForClicks("LeftButtonUp")
        c:SetScript("OnClick", function() R:AskBuy(id) end)
        c:SetScript("OnEnter", function(btn)
            if btn._tipTitle and UI.ShowFrameTooltip then UI.ShowFrameTooltip(btn, btn._tipTitle, btn._tipText) end
        end)
        c:SetScript("OnLeave", function() if UI.HideFrameTooltip then UI.HideFrameTooltip() end end)
        h.cards[i] = c
    end

    -- Ausrüstung: Sekundärslots mit Variante, Matrix-Fähigkeit
    local y0 = -44 - 4 * (CARD_H + CARD_GAP) - 6
    h.loadTitle = Text(p, "GameFontNormal", "TOPLEFT", p, "TOPLEFT", 310, y0)
    h.loadTitle:SetText(L.hangar_loadout)
    h.slots = {}
    for i, key in ipairs({ "slot1", "slot2" }) do
        local row = {}
        row.label = Text(p, "GameFontHighlightSmall", "TOPLEFT", p, "TOPLEFT", 310, y0 - 22 - (i - 1) * 28)
        row.label:SetText(string.format(L.hangar_slot, i))
        row.button = UI.CreateArcadiaButton(p, "", 150, 24)
        row.button:SetPoint("TOPLEFT", p, "TOPLEFT", 370, y0 - 16 - (i - 1) * 28)
        row.button:SetScript("OnClick", function() R:CycleSlot(key) end)
        row.variant = UI.CreateArcadiaButton(p, "", 130, 24)
        row.variant:SetPoint("TOPLEFT", p, "TOPLEFT", 526, y0 - 16 - (i - 1) * 28)
        row.variant:SetScript("OnClick", function() R:CycleVariant(key) end)
        row.icon = p:CreateTexture(nil, "OVERLAY")
        row.icon:SetSize(24, 24)
        row.icon:SetPoint("TOPLEFT", p, "TOPLEFT", 660, y0 - 16 - (i - 1) * 28)
        row.icon:SetTexture(M.variants)
        h.slots[key] = row
    end
    h.abilityLabel = Text(p, "GameFontHighlightSmall", "TOPLEFT", p, "TOPLEFT", 310, y0 - 78)
    h.abilityLabel:SetText(L.hangar_ability)
    h.ability = UI.CreateArcadiaButton(p, "", 150, 24)
    h.ability:SetPoint("TOPLEFT", p, "TOPLEFT", 370, y0 - 72)
    h.ability:SetScript("OnClick", function() R:CycleAbility() end)
    h.abilityIcon = p:CreateTexture(nil, "OVERLAY")
    h.abilityIcon:SetSize(24, 24)
    h.abilityIcon:SetPoint("TOPLEFT", p, "TOPLEFT", 526, y0 - 72)
    h.abilityIcon:SetTexture(M.variants)

    h.back = UI.CreateArcadiaButton(p, L.hangar_back, 120, 26)
    h.back:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 16, 12)
    h.back:SetScript("OnClick", function() R:LeaveHangar() end)
    self._hangar = h
    return h
end

--- Hangar des Slots zeigen. focus = Level, auf dessen Kartenseite „Karte“ zurückführt.
function R:ShowHangar(slot, focus)
    local E, S = Engine(), A.AFA_Settings
    if E.sim then return false end
    local save = S:LoadSlot(slot)
    if not S:ValidateSave(save) then self:ShowSlots(); return false end
    self:_HideMenus()
    A.AFA_Input:SetActive(false)
    if self._hud then self._hud:Hide() end
    self._hangarSlot, self._hangarFocus = slot, focus
    self.state = "HANGAR"
    self:_EnsureHangar().panel:Show()
    self:RefreshHangar()
    self:_RefreshButtons()
    return true
end

function R:LeaveHangar()
    if self.state ~= "HANGAR" then return false end
    return self:ShowMap(self._hangarSlot, self._hangarFocus)
end

--- Gültiger Spielstand des offenen Hangars oder nil.
function R:_HangarSave()
    if self.state ~= "HANGAR" or Engine().sim then return nil end
    local save = A.AFA_Settings:LoadSlot(self._hangarSlot)
    return A.AFA_Settings:ValidateSave(save) and save or nil
end

--- Änderung anwenden und speichern (fn(save) → ok). Rückgabe ok.
function R:_HangarChange(fn)
    local save = self:_HangarSave()
    if not save then return false end
    local ok = fn(save)
    if ok then
        if not A.AFA_Settings:SaveSlot(self._hangarSlot, save) then return false end
        self:RefreshHangar()
    end
    return ok and true or false
end

function R:RefreshHangar()
    local h, save = self._hangar, self:_HangarSave()
    if not (h and save) then return end
    local L, D, Pg, U = Loc(), A.AFA_Data, A.AFA_Progression, A.AFA_Data.Upgrades
    h.argunit:SetText(string.format(L.hangar_argunit, save.argunit))
    for _, c in ipairs(h.cards) do
        local st = Pg.SystemState(D, save, c.id)
        c.level:SetText(string.format(L.hangar_level, st.level, st.max))
        local nextLv = math.min(st.max, st.level + 1)
        c.effect:SetText(st.reason == "max" and self:SystemEffect(c.id, st.level) or self:SystemEffect(c.id, nextLv))
        c.cost:SetText(self:SystemCostText(st))
        c.icon:SetVertexColor(st.locked and 0.4 or 1, st.locked and 0.4 or 1, st.locked and 0.4 or 1, 1)
        c._buyable = st.reason == nil
        c._tipTitle = L["sys_" .. c.id]
        local tip = { string.format(L.hangar_tip_now, self:SystemEffect(c.id, st.level)) }
        if st.reason ~= "max" then
            tip[#tip + 1] = string.format(L.hangar_tip_next, self:SystemEffect(c.id, st.level + 1))
            tip[#tip + 1] = self:SystemCostText(st)
        end
        if U[c.id].variants then
            tip[#tip + 1] = string.format(L.hangar_tip_variants, U.variantFrom)
        end
        c._tipText = table.concat(tip, "\n")
    end
    for i, key in ipairs({ "slot1", "slot2" }) do
        local row, id = h.slots[key], save.loadout[key]
        if not save.unlocks[key] then
            row.button:SetLabel(string.format(L.hangar_slot_locked, U.slotAfter[i]))
            row.button:Disable()
            row.variant:SetLabel("")
            row.variant:Disable()
            row.icon:Hide()
        else
            row.button:Enable()
            row.button:SetLabel(id and L["sys_" .. id] or L.hangar_empty)
            local variantOk = id ~= nil and save.upgrades[id] >= U.variantFrom
            row.variant:SetLabel(id and (variantOk and L["var_" .. save.variants[id]]
                or string.format(L.hangar_variant_from, U.variantFrom)) or "")
            if variantOk then row.variant:Enable() else row.variant:Disable() end
            if id then
                Cell(row.icon, VARIANT_CELL[save.variants[id]], 8, 0, 2)
                row.icon:Show()
            else
                row.icon:Hide()
            end
        end
    end
    self:_RefreshHangarModules(save)
    local ab = save.loadout.ability
    h.ability:SetLabel(L["ab_" .. ab])
    Cell(h.abilityIcon, ABILITY_CELL[ab], 8, 1, 2)
end

--- Ausgerüstete Sekundärsysteme wie im Spiel (AFA_Settings:BuildLoadout): offener Slot und Stufe ≥ 1.
function R:HangarEquipped(save)
    local eq, lo = {}, save.loadout
    for _, key in ipairs({ "slot1", "slot2" }) do
        local id = lo[key]
        if id and save.unlocks[key] and (save.upgrades[id] or 0) > 0 then eq[id] = true end
    end
    return eq
end

--- Modul-Overlays auf dem Hangarbild setzen bzw. lösen (Datei nur, solange sichtbar).
function R:_RefreshHangarModules(save)
    local h = self._hangar
    local eq = self:HangarEquipped(save)
    for _, m in ipairs(h.modules or {}) do
        local t = m.tex
        if eq[m.id] then
            t:SetTexture(t._path)
            t:Show()
        else
            t:SetTexture(nil)
            t:Hide()
        end
    end
end

--- Kauf mit Bestätigung (GDD §5.7: Stufen sind nicht rückbaubar).
function R:AskBuy(id)
    local save = self:_HangarSave()
    if not save then return false end
    local L, D, Pg, UI = Loc(), A.AFA_Data, A.AFA_Progression, A.UI
    local st = Pg.SystemState(D, save, id)
    if not st or st.reason then return false end
    local slot = self._hangarSlot
    UI.ShowChoicePopup({ parent = self._canvas, title = L.hangar_buy_title,
        body = string.format(L.hangar_buy_body, L["sys_" .. id], st.level + 1, st.nextCost), buttons = {
            { label = L.hangar_buy, onClick = function()
                UI.HideChoicePopup(R._canvas)
                if R._hangarSlot ~= slot then return end
                R:Buy(id)
            end },
            { label = L.btn_cancel, onClick = function() UI.HideChoicePopup(R._canvas) end },
        } })
    return true
end

--- Kauf ohne Rückfrage (nach der Bestätigung; Tests).
function R:Buy(id)
    local full = false
    local ok = self:_HangarChange(function(save)
        local bought = A.AFA_Progression.Buy(A.AFA_Data, save, id)
        full = bought and not save.dev and A.AFA_Progression.FullyUpgraded(A.AFA_Data, save)   -- Dev-Slot zählt nie
        return bought
    end)
    -- Erfolg „Vollendete Vindikaar“ sofort (Phase 4.6); ein Kauf ist keine Buchung, daher kein Bestenlisten-Eintrag.
    local AM = A.AchievementManager
    if ok and full and AM then AM:Trigger("AFA_FULL_UPGRADE", { gameId = "ARGUSASSAULT", afaFullUpgrade = true }) end
    return ok
end

--- Sekundärslot durchschalten: leer → jedes ausgebaute Sekundärsystem → leer (Tausch über Progression.Equip).
function R:CycleSlot(key)
    return self:_HangarChange(function(save)
        local U, cur = A.AFA_Data.Upgrades, save.loadout[key]
        local options = { false }
        for _, id in ipairs(U.secondaries) do
            if save.upgrades[id] >= 1 then options[#options + 1] = id end
        end
        local at = 1
        for i, v in ipairs(options) do if v == (cur or false) then at = i end end
        local nextId = options[at % #options + 1]
        return A.AFA_Progression.Equip(A.AFA_Data, save, key, nextId or nil)
    end)
end

function R:CycleVariant(key)
    return self:_HangarChange(function(save)
        local id = save.loadout[key]
        local vs = id and A.AFA_Data.Upgrades[id].variants
        if not vs then return false end
        local at = 1
        for i, v in ipairs(vs) do if v == save.variants[id] then at = i end end
        return A.AFA_Progression.SetVariant(A.AFA_Data, save, id, vs[at % #vs + 1])
    end)
end

function R:CycleAbility()
    return self:_HangarChange(function(save)
        local order, Pg = A.AFA_Data.Upgrades.abilityOrder, A.AFA_Progression
        local at = 1
        for i, v in ipairs(order) do if v == save.loadout.ability then at = i end end
        for step = 1, #order - 1 do
            local cand = order[(at - 1 + step) % #order + 1]
            if Pg.SetAbility(A.AFA_Data, save, cand) then return true end
        end
        return false
    end)
end

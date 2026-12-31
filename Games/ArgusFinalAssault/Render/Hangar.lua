local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Werft der Vindikaar (Phase 4.5, neu gebaut im Remaster, Schritt 3)
    Games/ArgusFinalAssault/Render/Hangar.lua

    GDD §5.7, Remaster §6. Erreichbar von der Kapitelkarte (Knopf „Werft“) und nach jedem Level (Ergebnisdialog).
    Maß und Lage wie das Spielfenster (620 × 514), Maße in CFG.yard. Links das Schiff mit den ausgerüsteten Modulen,
    darunter die Tafel mit der Wirkung des Elements unter der Maus; rechts acht Karten (Symbol, Stufe als Kristalle,
    Knopf mit Preis oder Sperrgrund); unten die Ausrüstung: je Steckplatz drei Module und zwei Varianten, dazu die
    drei Matrix-Fähigkeiten. Alles liegt offen da, das Gewählte leuchtet; ein Klick auf das gewählte Modul nimmt es ab.

    Regeln liegen in AFA_Progression (SystemState, Buy, SetVariant, Equip, SetAbility). Jede Änderung lädt den Slot
    frisch, wendet die Regel an und schreibt ihn mit AFA_Settings:SaveSlot zurück (Slot-Speicher, keine Buchung).
    Kauf nur mit Bestätigung, nie während eines Levels (keine Simulation aktiv).

    Gemalte Teile (Paket B): Die Rückwand afa_yard_bg enthält Kopf-, Hinweis- und Ausrüstungstafel; Karten, Knöpfe,
    Kacheln und Kristalle zeichnet Render/Plates.lua.
]]

local A = _G.ArcadiaNexus
local R = A.AFA_Renderer
local GAME_ID = "ARGUSASSAULT"
-- Zellen von afa_icons_upgrades je System
local ICON = { main = "main_gun", side = "side_guns", spread = "spread_gun", light = "light_cannon", shield = "shield_gen",
               hull = "hull", engine = "engine", matrix = "matrix_core" }
local SLOTS = { "slot1", "slot2" }
local FLASH_TIME = 0.6                               -- Aufblitzen nach dem Kauf (s)

local function Loc() return A.GetLocaleTable(GAME_ID) end
local function Engine() return A.AFA_Engine end

local Plates = R.Plates
local Text, Area = Plates.Text, Plates.Area

--- Klickfläche der Werft. info() → Überschrift, Text für die Tafel. Bleibt immer aktiv, auch wenn ein Klick nichts
--- bewirkt: Nur so erreichen Maus und Gamepad die Erklärung, warum etwas gesperrt ist.
local function YardButton(paint, parent, box, look, info, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(box[3], box[4])
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", box[1], -box[2])
    paint(b, look, box[3], box[4])
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints(b)
    hover:SetColorTexture(1, 0.9, 0.6, 0.10)
    b.info = info
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(btn) R:_HangarInfo(btn) end)
    b:SetScript("OnLeave", function(btn)
        if R._hangar and R._hangar.hovered == btn then R:_HangarInfo(nil) end
    end)
    return b
end

local function LabelButton(...)
    local b = YardButton(Plates.Button, ...)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    b:SetLook(b.look)
    return b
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

--- Aufschrift des Kartenknopfs: Preis, Maximum oder Sperrgrund. Zweiter Wert: Aussehen.
function R:SystemCostText(st)
    local L = Loc()
    if st.reason == "max" then return L.hangar_max, "idle" end
    if st.reason == "locked" then return string.format(L.hangar_locked, st.unlockAfter), "off" end
    local txt = string.format(L.hangar_upgrade, st.nextCost)
    if st.reason == "argunit" then return "|cffff6060" .. txt .. "|r", "off" end
    return txt, "normal"
end

local function Icon(parent, size, x, y, sheet, cell)
    local t = Plates.Art(parent, sheet, cell, "ARTWORK")
    t:SetSize(size, size)
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    return t
end

--- Erklärung einer Karte für die Tafel: jetzt, danach und was dem Kauf im Weg steht.
local function CardInfo(id)
    local save = R:_HangarSave()
    if not save then return "", "" end
    local L, U = Loc(), A.AFA_Data.Upgrades
    local st = A.AFA_Progression.SystemState(A.AFA_Data, save, id)
    local lines = { string.format(L.hangar_tip_now, R:SystemEffect(id, st.level)) }
    if st.reason ~= "max" then
        lines[2] = string.format(L.hangar_tip_next, R:SystemEffect(id, st.level + 1))
        if st.reason == "argunit" then
            lines[3] = "|cffff6060" .. string.format(L.hangar_missing, st.nextCost - save.argunit) .. "|r"
        elseif U[id].variants and st.level < U.variantFrom then
            lines[3] = string.format(L.hangar_tip_variants, U.variantFrom)
        end
    end
    return L["sys_" .. id] .. "  " .. string.format(L.hangar_level, st.level, st.max), table.concat(lines, "\n")
end

local function SlotTitle(i) return string.format(Loc().hangar_slot, i) end

local function ModuleInfo(i, id)
    local save = R:_HangarSave()
    if not save then return "", "" end
    local L, U, key = Loc(), A.AFA_Data.Upgrades, SLOTS[i]
    local title = SlotTitle(i) .. ": " .. L["sys_" .. id]
    if not save.unlocks[key] then return title, string.format(L.hangar_free_after, U.slotAfter[i]) end
    if save.upgrades[id] < 1 then return title, L.hangar_need_module end
    return title, R:SystemEffect(id, save.upgrades[id]) .. "\n"
        .. (save.loadout[key] == id and L.hangar_take_off or L.hangar_put_on)
end

local function VariantInfo(i, n)
    local save = R:_HangarSave()
    local id = save and save.loadout[SLOTS[i]]
    if not id then return "", "" end
    local L, U = Loc(), A.AFA_Data.Upgrades
    local v = U[id].variants[n]
    local text = L["var_tip_" .. v]
    if save.upgrades[id] < U.variantFrom then
        text = text .. "\n" .. string.format(L.hangar_variant_from, U.variantFrom)
    end
    return L["sys_" .. id] .. ": " .. L["var_" .. v], text
end

local function AbilityInfo(ab)
    local save = R:_HangarSave()
    if not save then return "", "" end
    local L, U = Loc(), A.AFA_Data.Upgrades
    local text = L["ab_tip_" .. ab]
    if ab ~= "lightwave" and not save.unlocks[ab] then
        text = text .. "\n" .. string.format(L.hangar_free_after, U.abilities[ab].unlockAfter)
    end
    return L["ab_" .. ab], text
end

--- Tafel unter dem Schiff füllen; btn = Element unter Maus oder Gamepad-Fokus, nil = Hinweis.
function R:_HangarInfo(btn)
    local h, L = self._hangar, Loc()
    if not h then return end
    h.hovered = btn
    local title, text = L.hangar_info_title, L.hangar_info
    if btn then title, text = btn.info() end
    h.infoTitle:SetText(title)
    h.infoText:SetText(text)
end

local function CreateShip(h, p)
    local Y = R.CFG.yard
    local px = Y.ship[3]
    local ship = Plates.Art(p, "afa_vindikaar_hangar", nil, "ARTWORK")
    ship:SetSize(px, px)
    ship:SetPoint("TOPLEFT", p, "TOPLEFT", Y.ship[1], -Y.ship[2])
    -- Module auf dem Schiff (3.3): große Fassungen der Spielsprites (AFA-PL-13…15) auf den Modulplätzen von AFA-PL-11;
    -- sichtbar wie im Spiel, wenn das System in einem offenen Slot liegt und Stufe ≥ 1 hat
    local HM, Media = R.CFG.hangar_modules, A.AFA_Media
    local f = px / HM.src
    h.modules = {}
    for _, m in ipairs(HM.parts) do
        local a = Media.Get(HM.assets[m.id])
        local size = a.w * 2 * HM.scale * f                       -- Sprite-Pixel × Maßstab × Anzeige
        -- Pivot auf den Ankerpunkt: Mitte = Anker + Versatz Pivot → Mitte (Media, WE = Pixel / 2)
        local x = (m.at[1] - HM.src / 2 + (m.mirror and -a.ox or a.ox) * 2 * HM.scale) * f
        local y = (HM.src / 2 - m.at[2] + a.oy * 2 * HM.scale) * f
        local function part(sub)
            local t = p:CreateTexture(nil, "ARTWORK", nil, sub)
            t:SetSize(size, size)
            t:SetPoint("CENTER", ship, "CENTER", x, y)
            if m.mirror then t:SetTexCoord(1, 0, 0, 1) end
            t._path = a.path
            t:Hide()
            return t
        end
        local entry = { tex = part(m.sub or 1), flash = part(4), id = m.id }
        entry.flash:SetBlendMode("ADD")
        h.modules[#h.modules + 1] = entry
    end
    h.shipFlash = p:CreateTexture(nil, "ARTWORK", nil, 3)
    h.shipFlash:SetTexture(Media.Get("afa_vindikaar_hangar").path)
    h.shipFlash:SetAllPoints(ship)
    h.shipFlash:SetBlendMode("ADD")
    h.shipFlash:Hide()
end

local function CreateCard(p, i, id)
    local L, U, Y = Loc(), A.AFA_Data.Upgrades, R.CFG.yard
    local C = Y.card
    local c = YardButton(Plates.Card, p, { C.x + ((i - 1) % 2) * C.dx, C.y + math.floor((i - 1) / 2) * C.dy, C.w, C.h },
        "card", function() return CardInfo(id) end, function() R:AskBuy(id) end)
    c.id = id
    c.icon = Icon(c, C.icon[3], C.icon[1], C.icon[2], "afa_icons_upgrades", ICON[id])
    c.name = Text(c, "GameFontNormalSmall", "TOPLEFT", C.textX, -9)
    c.name:SetText(L["sys_" .. id])
    c.pips = {}
    for n = 1, U[id].max do                                       -- Stufe als Kristalle
        c.pips[n] = Plates.Pip(Area(c, { C.pipX + (n - 1) * C.pipDx, C.pipY, C.pip, C.pip }), "off")
    end
    c.buy = Plates.Button(Area(c, C.buy), "normal", C.buy[3], C.buy[4])
    c.buy.label = Text(c.buy, "GameFontHighlightSmall", "CENTER")
    c.flash = c:CreateTexture(nil, "OVERLAY")
    c.flash:SetPoint("TOPLEFT", c, "TOPLEFT", 3, -3)
    c.flash:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -3, 3)
    c.flash:SetColorTexture(0.8, 0.6, 1, 1)
    c.flash:SetBlendMode("ADD")
    c.flash:Hide()
    return c
end

local function CreateLoadout(h, p)
    local L, U, Y = Loc(), A.AFA_Data.Upgrades, R.CFG.yard
    local host, T = Area(p, Y.loadout), Y.tile
    local function caption(x)
        local fs = Text(host, "GameFontNormalSmall", "TOPLEFT", x, -7)
        return fs
    end
    local function tile(x, n, sheet, cell, info, onClick)
        local b = YardButton(Plates.Tile, host, { x + (n - 1) * T.dx, T.y, T.size, T.size }, "idle", info, onClick)
        b.icon = Icon(b, T.icon, (T.size - T.icon) / 2, (T.size - T.icon) / 2, sheet, cell)
        return b
    end
    h.slots = {}
    for i, key in ipairs(SLOTS) do
        local x = Y.slotX[i]
        local row = { title = caption(x), modules = {}, variants = {} }
        for n, id in ipairs(U.secondaries) do
            row.modules[id] = tile(x, n, "afa_icons_upgrades", ICON[id], function() return ModuleInfo(i, id) end,
                function() R:ToggleModule(key, id) end)
        end
        for n = 1, 2 do
            row.variants[n] = LabelButton(host, { x + (n - 1) * Y.variant.dx, Y.variant.y, Y.variant.w, Y.variant.h },
                "idle", function() return VariantInfo(i, n) end, function() R:ChooseVariant(key, n) end)
        end
        row.empty = Text(host, "GameFontDisableSmall", "TOPLEFT", x, -(Y.variant.y + 5))
        row.empty:SetText(L.hangar_empty)
        h.slots[key] = row
    end
    local x = Y.slotX[3]
    h.abilityTitle = caption(x)
    h.abilityTitle:SetText(L.hangar_ability)
    h.abilities = {}
    for n, ab in ipairs(U.abilityOrder) do
        h.abilities[ab] = tile(x, n, "afa_icons_abilities", ab, function() return AbilityInfo(ab) end,
            function() R:ChooseAbility(ab) end)
    end
    h.abilityName = Text(host, "GameFontHighlightSmall", "TOPLEFT", x, -(Y.variant.y + 5))
end

function R:_EnsureHangar()
    if self._hangar then return self._hangar end
    local L, U, Y, W = Loc(), A.AFA_Data.Upgrades, R.CFG.yard, R.CFG.window
    local p = CreateFrame("Frame", nil, self._canvas)
    p:SetSize(W.w, W.h)
    p:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    p:SetFrameLevel((self._canvas:GetFrameLevel() or 1) + 40)
    p:EnableMouse(true)
    p:Hide()
    local h = { panel = p, cards = {}, hovered = nil }
    self._hangar = h
    Plates.Art(p, "afa_yard_bg"):SetAllPoints(p)
    CreateShip(h, p)

    local head = Area(p, Y.head)
    h.title = Text(head, "GameFontNormal", "LEFT", 12, 0)
    h.title:SetText(L.hangar_title)
    h.argunit = Text(head, "GameFontHighlight", "RIGHT", -12, 0)
    local ore = Icon(head, 18, 0, 0, "afa_icons_abilities", "argunit")
    ore:ClearAllPoints()
    ore:SetPoint("RIGHT", h.argunit, "LEFT", -4, 0)
    local info = Area(p, Y.info)
    h.infoTitle = Text(info, "GameFontNormalSmall", "TOPLEFT", 8, -7, Y.info[3] - 14)
    h.infoTitle:SetJustifyH("LEFT")
    h.infoText = Text(info, "GameFontHighlightSmall", "TOPLEFT", 8, -21, Y.info[3] - 14)
    h.infoText:SetJustifyH("LEFT")

    for i, id in ipairs(U.order) do h.cards[i] = CreateCard(p, i, id) end
    CreateLoadout(h, p)

    h.back = LabelButton(p, Y.back, "normal", function() return L.hangar_back, L.hangar_back_tip end,
        function() R:LeaveHangar() end)
    h.back.label:SetText(L.hangar_back)
    h.next = LabelButton(p, Y.next, "normal", function()
        local n = R:HangarNextLevel()
        return L.hangar_next, n and string.format(L.tip_title, n, L["lv_" .. n] or "") or ""
    end, function() R:StartNextLevel() end)
    h.next.label:SetText(L.hangar_next)
    return h
end

--- Werft des Slots zeigen. focus = Level, auf dessen Kartenseite „Karte“ zurückführt.
function R:ShowHangar(slot, focus)
    local E, S = Engine(), A.AFA_Settings
    if E.sim then return false end
    local save = S:LoadSlot(slot)
    if not S:ValidateSave(save) then self:ShowSlots(); return false end
    self:_HideMenus()
    A.AFA_Input:SetActive(false)
    self:_ShowWindow(false)
    self._hangarSlot, self._hangarFocus = slot, focus
    self.state = "HANGAR"
    self:_EndBuyFlash()
    self:_EnsureHangar().panel:Show()
    self:_HangarInfo(nil)
    self:RefreshHangar()
    self:_RefreshButtons()
    return true
end

function R:LeaveHangar()
    if self.state ~= "HANGAR" then return false end
    return self:ShowMap(self._hangarSlot, self._hangarFocus)
end

--- Nächstes Level des Feldzugs oder nil (Feldzug geschafft).
function R:HangarNextLevel()
    local save = self:_HangarSave()
    local n = save and save.campaign.clearedLevel + 1
    if n and n <= A.AFA_Data.Rules.levelCount and Engine():LevelPlayable(save, n) then return n end
    return nil
end

--- Aus der Werft direkt ins Briefing des nächsten Levels.
function R:StartNextLevel()
    local n = self:HangarNextLevel()
    if not n then return false end
    return self:BeginLevel(self._hangarSlot, n)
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

local function Dim(tex, on)
    local v = on and 1 or 0.4
    tex:SetVertexColor(v, v, v, 1)
end

local function RefreshSlot(row, i, save)
    local L, U, key = Loc(), A.AFA_Data.Upgrades, SLOTS[i]
    local open, id = save.unlocks[key] and true or false, save.loadout[key]
    row.title:SetText(open and SlotTitle(i) or SlotTitle(i) .. " – " .. string.format(L.hangar_locked, U.slotAfter[i]))
    for sys, b in pairs(row.modules) do
        local usable = open and save.upgrades[sys] >= 1
        b:SetLook(not usable and "off" or (id == sys and "chosen" or "idle"))
        Dim(b.icon, usable)
    end
    local ready = id ~= nil and save.upgrades[id] >= U.variantFrom
    for n, b in ipairs(row.variants) do
        b:SetShown(id ~= nil)
        if id then
            local v = U[id].variants[n]
            b.label:SetText(L["var_" .. v])
            b:SetLook(save.variants[id] == v and (ready and "chosen" or "idle") or (ready and "idle" or "off"))
        end
    end
    row.empty:SetShown(open and id == nil)
end

function R:RefreshHangar()
    local h, save = self._hangar, self:_HangarSave()
    if not (h and save) then return end
    local L, D, Pg = Loc(), A.AFA_Data, A.AFA_Progression
    h.argunit:SetText(string.format(L.hangar_argunit, save.argunit))
    for _, c in ipairs(h.cards) do
        local st = Pg.SystemState(D, save, c.id)
        for n, pip in ipairs(c.pips) do pip:SetLook(n <= st.level and "chosen" or "off") end
        local txt, look = self:SystemCostText(st)
        c.buy.label:SetText(txt)
        c.buy:SetLook(look)
        Dim(c.icon, not st.locked)
        c._buyable = st.reason == nil
    end
    for i, key in ipairs(SLOTS) do RefreshSlot(h.slots[key], i, save) end
    self:_RefreshHangarModules(save)
    for ab, b in pairs(h.abilities) do
        local open = ab == "lightwave" or save.unlocks[ab] == true
        b:SetLook(not open and "off" or (save.loadout.ability == ab and "chosen" or "idle"))
        Dim(b.icon, open)
    end
    h.abilityName:SetText(L["ab_" .. save.loadout.ability])
    h.next:SetShown(self:HangarNextLevel() ~= nil)
    if h.hovered then self:_HangarInfo(h.hovered) end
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

--- Aufblitzen beenden (Ablauf vorbei, neuer Kauf, Werft neu geöffnet).
function R:_EndBuyFlash()
    local h = self._hangar
    if not h then return end
    A.GameLoop.StopAnimation(h.panel)
    h.shipFlash:Hide()
    for _, m in ipairs(h.modules) do m.flash:Hide(); m.flash:SetTexture(nil) end
    for _, c in ipairs(h.cards) do c.flash:Hide() end
end

--- Nach dem Kauf blitzt die Karte auf, dazu das neue Modul am Schiff (sonst das ganze Schiff).
function R:_BuyFlash(id)
    local h = self._hangar
    self:_EndBuyFlash()
    local lit = {}
    for _, m in ipairs(h.modules) do
        if m.id == id and m.tex:IsShown() then
            m.flash:SetTexture(m.flash._path)
            lit[#lit + 1] = m.flash
        end
    end
    if #lit == 0 then lit[1] = h.shipFlash end
    local card
    for _, c in ipairs(h.cards) do if c.id == id then card = c.flash end end
    local left = FLASH_TIME
    local function draw()
        local a = left / FLASH_TIME
        for _, t in ipairs(lit) do t:SetAlpha(0.8 * a) end
        card:SetAlpha(0.45 * a)
    end
    draw()
    for _, t in ipairs(lit) do t:Show() end
    card:Show()
    A.GameLoop.Animate(h.panel, function(dt)
        left = left - dt
        if left <= 0 then R:_EndBuyFlash(); return false end
        draw()
    end)
end

--- Kauf mit Bestätigung (GDD §5.7: Stufen sind nicht rückbaubar).
function R:AskBuy(id)
    local save = self:_HangarSave()
    if not save then return false end
    local L, D, Pg, UI = Loc(), A.AFA_Data, A.AFA_Progression, A.UI
    local st = Pg.SystemState(D, save, id)
    if not st or st.reason then
        if st and st.reason ~= "max" then A.AFA_Sound:Play("invalid") end
        return false
    end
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
    if ok then
        self:_BuyFlash(id)
        A.AFA_Sound:Play("buy")
    end
    -- Erfolg „Vollendete Vindikaar“ sofort (Phase 4.6); ein Kauf ist keine Buchung, daher kein Bestenlisten-Eintrag.
    local AM = A.AchievementManager
    if ok and full and AM then AM:Trigger("AFA_FULL_UPGRADE", { gameId = "ARGUSASSAULT", afaFullUpgrade = true }) end
    return ok
end

--- Änderung an der Ausrüstung, mit Einrasten.
function R:_Fit(fn)
    local ok = self:_HangarChange(fn)
    if ok then A.AFA_Sound:Play("equip") end
    return ok
end

--- Modul in den Steckplatz setzen; ein Klick auf das eingesetzte nimmt es ab (Tausch über Progression.Equip).
function R:ToggleModule(key, id)
    return self:_Fit(function(save)
        local take = save.loadout[key] == id
        return A.AFA_Progression.Equip(A.AFA_Data, save, key, not take and id or nil)
    end)
end

--- Variante n (1 oder 2) des Moduls im Steckplatz wählen.
function R:ChooseVariant(key, n)
    return self:_Fit(function(save)
        local id = save.loadout[key]
        local vs = id and A.AFA_Data.Upgrades[id].variants
        if not (vs and vs[n]) or save.variants[id] == vs[n] then return false end
        return A.AFA_Progression.SetVariant(A.AFA_Data, save, id, vs[n])
    end)
end

function R:ChooseAbility(ab)
    return self:_Fit(function(save)
        if save.loadout.ability == ab then return false end
        return A.AFA_Progression.SetAbility(A.AFA_Data, save, ab)
    end)
end

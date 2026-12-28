local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/WorkWork/Renderer.lua
-- Anzeige und Bedienung von „Arbeit, Arbeit!“ (02 §6–§8, WW-AV 1.0 §3): Szene mit Raumbild, Stationen, Grumm und Flitz;
-- HUD (Marken, Ertrag, nächstes Ziel, Ruf); Auftragsbrett mit Stationen/Werkzeugen/Renovieren; Maus, Tastatur, Gamepad.
-- Der Renderer zeigt nur Sichten der Engine (keine Regel, keine Buchung). Effekte laufen über WW_Fx und berühren nie den
-- Spielzustand. Aufgefrischt wird über Ereignisse und den 0,5-s-Takt der Engine, nie pro Frame.

local R = ArcadiaNexus.WW_Renderer
local CFG = R.CFG

local GAME_ID = "WORKWORK"
local NST = 6

R.state = "IDLE"
R.tab = "stations"      -- "stations" | "tools"
R.row = 1               -- Cursor im Laden (Stationen 1–6, 7 = Renovieren; Werkzeuge 1…n)

-- Framelevel relativ zur Zeichenfläche (WW-AV 1.0 §3.3, E-WW34)
R.LAYER = { bg = 1, stations = 2, chars = 3, front = 4, frame = 5, light = 6, fx = 7, hud = 8, ui = 9, idle = 10,
    toast = 11, dialog = 12 }

local function Loc() return ArcadiaNexus.GetLocaleTable(GAME_ID) end
local function Engine() return ArcadiaNexus.WW_Engine end
local function Data() return ArcadiaNexus.WW_Data end
local function Fx() return ArcadiaNexus.WW_Fx end
local function Settings() return ArcadiaNexus.WW_Settings end

-- ============================================================
-- Zahlen und Zeiten
-- ============================================================
--- Zahl für die Anzeige: kleine Werte mit einer Nachkommastelle, große kurz (Format.Compact).
function R.Num(v)
    v = tonumber(v) or 0
    if v < 100 and v ~= math.floor(v) then
        local s = string.format("%.1f", math.floor(v * 10) / 10)
        if ArcadiaNexus.ActiveLocale == "deDE" then s = s:gsub("%.", ",") end
        return s
    end
    return ArcadiaNexus.Format.Compact(v)
end

function R.Dur(sec)
    local L = Loc()
    sec = math.floor(math.max(0, sec or 0))
    if sec < 60 then return string.format(L.dur_s, sec) end
    if sec < 3600 then return string.format(L.dur_m, math.floor(sec / 60)) end
    return string.format(L.dur_hm, math.floor(sec / 3600), math.floor((sec % 3600) / 60))
end

function R.Mult(v)
    local s = (v == math.floor(v)) and tostring(v) or string.format("%.2f", v):gsub("0+$", "")
    if ArcadiaNexus.ActiveLocale == "deDE" then s = s:gsub("%.", ",") end
    return s
end

function R.StationName(i) return Loc()["st_" .. CFG.station_files[i]] end
function R.StageName(n) return Loc()["stage_" .. n] end
function R.RankName(n) return Loc()["rank_" .. n] end

-- ============================================================
-- Hilfen für den Aufbau (Koordinaten oben links, y nach unten)
-- ============================================================
local function At(obj, parent, x, y, point)
    obj:ClearAllPoints()
    obj:SetPoint(point or "TOPLEFT", parent, "TOPLEFT", x, -y)
end

local function Layer(parent, level)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f:SetFrameLevel(parent:GetFrameLevel() + level)
    f:EnableMouse(false)
    return f
end

local function Text(parent, font, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    if size then
        local path, _, flags = fs:GetFont()
        if path then fs:SetFont(path, size, flags) end
    end
    color = color or CFG.c_text
    fs:SetTextColor(color[1], color[2], color[3])
    fs:SetJustifyH(justify or "LEFT")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.9)
    return fs
end

local function Solid(parent, layer, r, g, b, a, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    t:SetColorTexture(r, g, b, a or 1)
    return t
end

local function Bar(parent, w, h)
    local bg = Solid(parent, "ARTWORK", 0.12, 0.08, 0.05, 0.85)
    bg:SetSize(w, h)
    local fill = Solid(parent, "ARTWORK", 0.95, 0.72, 0.25, 1, 1)
    fill:SetPoint("TOPLEFT", bg, "TOPLEFT", 0, 0)
    fill:SetSize(1, h)
    return { bg = bg, fill = fill, w = w, Set = function(self, p)
        p = math.max(0, math.min(1, p or 0))
        if p <= 0 then self.fill:Hide() else self.fill:Show(); self.fill:SetWidth(math.max(1, self.w * p)) end
    end }
end

local function Tooltip(frame, fn)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        fn(GameTooltip, self)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- ============================================================
-- Aufbau
-- ============================================================
function R:Init()
    self:CreateMainFrame()
    if not self.frame then return end
    local canvas = self._canvas
    self._guard = ArcadiaNexus.TimerGuard.New()
    self._toastGuard = ArcadiaNexus.TimerGuard.New()
    self._speechGuard = ArcadiaNexus.TimerGuard.New()
    self._layers = {}
    -- Deckende Fläche hinter allem: Durch Szene, Fuge und Kopfzeile scheint nie die Spielwelt (09 §5).
    local base = Solid(canvas, "BACKGROUND", 0.08, 0.05, 0.03, 1, -8)
    At(base, canvas, 2, 2)
    base:SetSize(CFG.design_w - 4, CFG.design_h - 4)
    self._base = base
    for name, lvl in pairs(R.LAYER) do self._layers[name] = Layer(canvas, lvl) end

    self:_CreateScene()
    self:_CreateFrame()
    -- Zahlen liegen mit den Partikeln auf +7 unter dem HUD (WW-AV 1.0 §3.3, Audit A-13).
    Fx():Init(self._scene, CFG, canvas:GetFrameLevel() + R.LAYER.fx, canvas:GetFrameLevel() + R.LAYER.fx)
    self:_CreateHud()
    self:_CreateShop()
    self:_CreateInteractive()
    self:_CreateIdle()
    self:_CreateToast()
    self._dialogHost = self._layers.dialog
    self:_CreateControls()
    self:EnterIdleState()

    self.frame:SetScript("OnHide", function()
        R:_StopEffects()
        ArcadiaNexus.GameSession:HandleRendererHide(GAME_ID, Engine(), function(E)
            if E.forge then return E:SaveAndPause() end
        end)
    end)

    local Bus = ArcadiaNexus.Engine
    Bus:On("WW_STARTED", function(view, away, isNew) R:OnStarted(view, away, isNew) end)
    Bus:On("WW_TICK", function(view) R:OnTick(view) end)
    Bus:On("WW_STRIKE", function(gained, piece, total) R:OnStrike(gained, piece, total) end)
    Bus:On("WW_BOUGHT", function(kind, id, n, view) R:OnBought(kind, id, n, view) end)
    Bus:On("WW_MILESTONE", function(key, isRecord, view) R:OnMilestone(key, isRecord, view) end)
    Bus:On("WW_COURIER", function(ev, view) R:OnCourier(ev, view) end)
    Bus:On("WW_RUSH", function(on, view) R:OnRush(on, view) end)
    Bus:On("WW_SHIFT", function(data) R:OnShift(data) end)
    Bus:On("WW_RESET", function(view) R:OnStarted(view, nil, true) end)
    Bus:On("WW_STOPPED", function() R:EnterIdleState() end)
    Bus:On("WW_AMOUNT", function() R:Refresh() end)
end

function R:CreateMainFrame()
    if self.frame then return end
    local UI = ArcadiaNexus.UI
    local panel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not panel then return end
    local viewport = UI.CreateGameViewport(panel, {
        outerName = "ArcadiaNexus_WW_Container", designW = CFG.design_w, designH = CFG.design_h,
        offsetY = CFG.design_ofs_y,
    })
    viewport.outer:Hide()
    self.frame, self._canvas = viewport.outer, viewport.canvas
    ArcadiaNexus._wwContainer = viewport.outer
    -- Tastatur (02 §8): nur bei eigener Sitzung, ohne Chatfokus und ohne offenen Dialog; sonst geht jede Taste weiter.
    local f = viewport.outer
    f:EnableKeyboard(true)
    UI.SetKeyPropagation(f, true)   -- gleich beim Kampfwächter anmelden (N-041)
    local function OnKey(frame, key, down)
        local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        local E = Engine()
        local owns = E._sessionId and ArcadiaNexus.GameSession:IsSession(E, E._sessionId)
        if not R:IsPadKey(key) or not owns or (focus and focus ~= frame)
            or (UI.IsInputOverlayOpen and UI.IsInputOverlayOpen()) then
            UI.SetKeyPropagation(frame, true)
            return
        end
        UI.SetKeyPropagation(frame, not R:PadInput(key, down))
    end
    f:SetScript("OnKeyDown", function(frame, key) OnKey(frame, key, true) end)
    f:SetScript("OnKeyUp", function(frame, key) OnKey(frame, key, false) end)
end

-- Szene: Raumbild (Ebene 1), Stationen (2), Figuren (3), Licht (6). Alles im Szenenrahmen 492 × 432.
function R:_CreateScene()
    local L = self._layers
    local function SceneFrame(layer)
        local f = CreateFrame("Frame", nil, L[layer])
        f:SetSize(CFG.scene_w, CFG.scene_h)
        At(f, self._canvas, CFG.scene_x, CFG.scene_y)
        f:SetFrameLevel(L[layer]:GetFrameLevel())
        return f
    end
    local scene = SceneFrame("bg")
    self._scene = scene
    local bg = scene:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(scene)
    bg:SetTexture(CFG.media.bg[1])
    self._bg = bg
    -- Tür vor der Rückwand, unter Stationen und Figuren
    local door = scene:CreateTexture(nil, "ARTWORK")
    door:SetSize(CFG.door_size, CFG.door_size)
    At(door, scene, CFG.door_foot[1] - CFG.door_size / 2, CFG.door_foot[2] - CFG.door_size)
    self._door = door

    local st = SceneFrame("stations")
    self._stations = {}
    for i = 1, NST do
        local t = st:CreateTexture(nil, "ARTWORK")
        local foot = CFG.stations[i]
        t:SetSize(CFG.station_size, CFG.station_size)
        At(t, st, foot[1] - CFG.station_size / 2, foot[2] + CFG.station_foot_pad - CFG.station_size)
        t:Hide()
        self._stations[i] = t
    end

    local ch = SceneFrame("chars")
    local peon = ch:CreateTexture(nil, "ARTWORK")
    peon:SetTexture(CFG.media.peon)
    peon:SetSize(CFG.peon_size, CFG.peon_size)
    At(peon, ch, CFG.peon_foot[1] - CFG.peon_size / 2, CFG.peon_foot[2] + CFG.peon_foot_pad - CFG.peon_size)
    self._peon = peon
    self:SetPeonCell(1)
    local courier = ch:CreateTexture(nil, "ARTWORK")
    courier:SetTexture(CFG.media.courier)
    courier:Hide()
    self._courier, self._figures = courier, ch
    self:SetCourierCell(1)
    self:_PlaceCourier(1)

    -- Sprechblase über Grumm (Figurenebene, keine Maus)
    local bubble = CreateFrame("Frame", nil, ch)
    bubble:SetSize(150, 26)
    bubble:SetFrameLevel(ch:GetFrameLevel() + 1)
    At(bubble, ch, CFG.peon_foot[1] - 75, CFG.peon_foot[2] - CFG.peon_size - 24)
    local bb = Solid(bubble, "BACKGROUND", 0.98, 0.93, 0.8, 0.92)
    bb:SetAllPoints(bubble)
    bubble.text = Text(bubble, "GameFontNormal", 12, CFG.c_dark, "CENTER")
    bubble.text:SetPoint("CENTER")
    bubble:Hide()
    self._bubble = bubble

    local light = SceneFrame("light")
    local glow = light:CreateTexture(nil, "ARTWORK")
    glow:SetTexture(CFG.media.spark)
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 0.55, 0.15)
    glow:SetSize(CFG.forge_glow_size, CFG.forge_glow_size)
    At(glow, light, CFG.forge_glow[1], CFG.forge_glow[2], "CENTER")
    glow:SetAlpha(0)
    self._forgeGlow = glow
    local tint = light:CreateTexture(nil, "OVERLAY")
    tint:SetAllPoints(light)
    tint:SetColorTexture(1, 0.45, 0.1, 1)
    tint:SetBlendMode("ADD")
    tint:SetAlpha(0)
    self._rushTint = tint
    local flash = light:CreateTexture(nil, "OVERLAY", nil, 2)
    flash:SetAllPoints(light)
    flash:SetColorTexture(1, 0.97, 0.88, 1)
    flash:SetAlpha(0)
    self._flash = flash
    self._light = light
end

-- Rahmen (Ebene 5) mit Kopfzeile und Pfosten, darunter das Auftragsbrett WW-21.
function R:_CreateFrame()
    local host = self._layers.frame
    local frame = host:CreateTexture(nil, "ARTWORK")
    frame:SetTexture(CFG.media.frame)
    frame:SetSize(CFG.frame_w, CFG.frame_h)
    frame:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    self._frameTex = frame
    local board = host:CreateTexture(nil, "BACKGROUND")
    board:SetTexture(CFG.media.board)
    board:SetSize(CFG.board_w, CFG.board_h)
    At(board, self._canvas, CFG.board_x, CFG.board_y)
    self._boardTex = board
end

-- HUD (Ebene 8): Marken und Ertrag, nächstes Ziel, Ruf; Eilauftrag-Banner oben in der Szene.
function R:_CreateHud()
    local host = CreateFrame("Frame", nil, self._layers.hud)
    host:SetSize(CFG.hud_w, CFG.hud_h)
    At(host, self._canvas, CFG.hud_x, CFG.hud_y)
    host:SetFrameLevel(self._layers.hud:GetFrameLevel())
    self._hud = host   -- steht auf der gemalten Kopfzeile des Rahmens

    local coin = host:CreateTexture(nil, "ARTWORK")
    coin:SetTexture(CFG.coin_icon)
    coin:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    coin:SetSize(30, 30)
    At(coin, host, 8, 7)
    self._marks = Text(host, "GameFontNormalHuge", 20, CFG.c_gold)
    At(self._marks, host, 44, 5)
    self._rate = Text(host, "GameFontNormal", 12, CFG.c_text)
    At(self._rate, host, 44, 27)

    local goalLabel = Text(host, "GameFontNormalSmall", 11, CFG.c_gold)
    At(goalLabel, host, 236, 4)
    self._goalText = Text(host, "GameFontHighlightSmall", 11, CFG.c_text)
    self._goalText:SetWidth(272)
    self._goalText:SetWordWrap(false)
    At(self._goalText, host, 236, 17)
    self._goalBar = Bar(host, 272, 7)
    At(self._goalBar.bg, host, 236, 32)
    self._goalLabel = goalLabel

    local repLabel = Text(host, "GameFontNormalSmall", 11, CFG.c_gold)
    At(repLabel, host, 528, 4)
    self._repText = Text(host, "GameFontHighlightSmall", 11, CFG.c_text)
    self._repText:SetWidth(200)
    self._repText:SetWordWrap(false)
    At(self._repText, host, 528, 17)
    self._repBar = Bar(host, 200, 7)
    At(self._repBar.bg, host, 528, 32)
    self._repLabel = repLabel

    -- Tooltip-Flächen: Kinder des HUD (mit ihm verborgen), aber auf Höhe der Bedienebene
    local uiLevel = self._layers.ui:GetFrameLevel()
    local function Zone(x, w, fn)
        local z = CreateFrame("Frame", nil, host)
        z:SetSize(w, CFG.hud_h)
        At(z, host, x, 0)
        z:SetFrameLevel(uiLevel)
        z:EnableMouse(true)
        z._wwPlay = true
        Tooltip(z, fn)
        return z
    end
    Zone(0, 228, function(tt) R:_RateTooltip(tt) end)
    Zone(228, 290, function(tt) R:_GoalTooltip(tt) end)
    Zone(520, 216, function(tt) R:_RepTooltip(tt) end)

    local banner = CreateFrame("Frame", nil, self._layers.hud)
    banner:SetSize(260, 30)
    banner:SetFrameLevel(self._layers.hud:GetFrameLevel() + 1)
    At(banner, self._canvas, CFG.scene_x + CFG.scene_w / 2 - 130, CFG.scene_y + 8)
    local bbg = Solid(banner, "BACKGROUND", 0.35, 0.12, 0.02, 0.85)
    bbg:SetAllPoints(banner)
    banner.text = Text(banner, "GameFontNormalLarge", 15, { 1, 0.8, 0.35 }, "CENTER")
    banner.text:SetPoint("CENTER")
    banner:Hide()
    self._rushBanner = banner
end

-- Auftragsbrett (Bedienebene 9 über dem Brett): Titel, Reiter, Menge, 6 Zeilen, Fußzeile.
function R:_CreateShop()
    local L = Loc()
    local ui = self._layers.ui
    local shop = CreateFrame("Frame", nil, ui)
    shop:SetSize(CFG.board_w, CFG.board_h)
    At(shop, self._canvas, CFG.board_x, CFG.board_y)
    shop:SetFrameLevel(ui:GetFrameLevel())
    shop:EnableMouseWheel(true)
    shop:SetScript("OnMouseWheel", function(_, delta) R:MoveRow(delta > 0 and -1 or 1) end)
    self._shop = shop

    local title = Text(shop, "GameFontNormalLarge", 15, CFG.c_gold, "CENTER")
    title:SetText(L.shop_title)
    title:SetPoint("CENTER", shop, "TOP", 0, -CFG.shop_title_y)

    local function SmallButton(w, h, label, onClick)
        local b = CreateFrame("Button", nil, shop)
        b:SetSize(w, h)
        b.bg = Solid(b, "BACKGROUND", 0.32, 0.2, 0.1, 0.92)
        b.bg:SetAllPoints(b)
        b.hl = Solid(b, "BORDER", 1, 0.85, 0.4, 0.18)
        b.hl:SetAllPoints(b)
        b.hl:Hide()
        b.text = Text(b, "GameFontNormalSmall", 11, CFG.c_text, "CENTER")
        b.text:SetPoint("CENTER")
        b.text:SetText(label)
        b:SetScript("OnClick", onClick)
        b._wwPlay = true
        b.SetActive = function(self, on)
            if on then self.bg:SetColorTexture(0.62, 0.4, 0.13, 0.95) else self.bg:SetColorTexture(0.32, 0.2, 0.1, 0.92) end
            local c = on and CFG.c_gold or CFG.c_text
            self.text:SetTextColor(c[1], c[2], c[3])
        end
        b:HookScript("OnEnter", function(self) self.hl:Show() end)
        b:HookScript("OnLeave", function(self) self.hl:Hide() end)
        return b
    end

    local tabX = (CFG.board_w - 2 * CFG.shop_tab_w - 6) / 2
    self._tabStations = SmallButton(CFG.shop_tab_w, CFG.shop_tab_h, L.tab_stations, function() R:SetTab("stations") end)
    At(self._tabStations, shop, tabX, CFG.shop_tabs_y)
    self._tabTools = SmallButton(CFG.shop_tab_w, CFG.shop_tab_h, L.tab_tools, function() R:SetTab("tools") end)
    At(self._tabTools, shop, tabX + CFG.shop_tab_w + 6, CFG.shop_tabs_y)

    self._amountBtns = {}
    local ax = (CFG.board_w - 3 * CFG.shop_amount_w - 8) / 2
    for k, a in ipairs(Settings().AMOUNTS) do
        local b = SmallButton(CFG.shop_amount_w, CFG.shop_amount_h, L["amount_" .. a], function()
            Settings():Set("buyAmount", a)
            R:Refresh()
        end)
        b.amount = a
        At(b, shop, ax + (k - 1) * (CFG.shop_amount_w + 4), CFG.shop_amount_y)
        Tooltip(b, function(tt)
            tt:AddLine(L.amount_tt, 1, 0.82, 0)
            tt:AddLine(L.amount_tt_body, 1, 1, 1, true)
        end)
        b:HookScript("OnEnter", function(self) self.hl:Show() end)
        b:HookScript("OnLeave", function(self) self.hl:Hide() end)
        self._amountBtns[k] = b
    end

    self._rows = {}
    for k = 1, CFG.shop_rows do
        local row = CreateFrame("Button", nil, shop)
        row:SetSize(CFG.shop_row_w, CFG.shop_row_h - 4)
        At(row, shop, CFG.shop_pad_x, CFG.shop_rows_y + (k - 1) * CFG.shop_row_h)
        row.bg = Solid(row, "BACKGROUND", 0.3, 0.19, 0.08, 0.16)
        row.bg:SetAllPoints(row)
        row.sel = Solid(row, "BORDER", 1, 0.8, 0.3, 0.28)
        row.sel:SetAllPoints(row)
        row.sel:Hide()
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(CFG.shop_icon, CFG.shop_icon)
        row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.name = Text(row, "GameFontNormal", 12, CFG.c_dark)
        row.name:SetPoint("TOPLEFT", row, "TOPLEFT", CFG.shop_icon + 4, -3)
        row.name:SetWidth(CFG.shop_row_w - CFG.shop_icon - 6)
        row.name:SetWordWrap(false)
        row.name:SetShadowOffset(0, 0)
        row.sub = Text(row, "GameFontNormalSmall", 10, CFG.c_muted)
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1)
        row.sub:SetWidth(CFG.shop_row_w - CFG.shop_icon - 6)
        row.sub:SetWordWrap(false)
        row.sub:SetShadowOffset(0, 0)
        row.price = Text(row, "GameFontNormal", 12, CFG.c_dark, "RIGHT")
        row.price:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -3, 3)
        row.price:SetShadowOffset(0, 0)
        row.gain = Text(row, "GameFontNormalSmall", 10, CFG.c_good)
        row.gain:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", CFG.shop_icon + 4, 3)
        row.gain:SetShadowOffset(0, 0)
        row.index = k
        row._wwPlay = true
        row:SetScript("OnClick", function(self) R:ClickRow(self.index) end)
        row:SetScript("OnEnter", function(self)
            R:SelectRow(self.index)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            R:_RowTooltip(GameTooltip, self.index)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        self._rows[k] = row
    end

    local foot = CreateFrame("Button", nil, shop)
    foot:SetSize(CFG.shop_row_w, CFG.shop_footer_h)
    At(foot, shop, CFG.shop_pad_x, CFG.shop_footer_y)
    foot.bg = Solid(foot, "BACKGROUND", 0.45, 0.16, 0.08, 0.9)
    foot.bg:SetAllPoints(foot)
    foot.sel = Solid(foot, "BORDER", 1, 0.8, 0.3, 0.3)
    foot.sel:SetAllPoints(foot)
    foot.sel:Hide()
    foot.text = Text(foot, "GameFontNormal", 12, CFG.c_text, "CENTER")
    foot.text:SetPoint("CENTER", foot, "CENTER", 0, 5)
    foot.price = Text(foot, "GameFontNormalSmall", 10, CFG.c_gold, "CENTER")
    foot.price:SetPoint("CENTER", foot, "CENTER", 0, -7)
    foot._wwPlay = true
    foot:SetScript("OnClick", function() R:ClickFooter() end)
    foot:SetScript("OnEnter", function(self)
        if R.tab == "stations" then
            R:SelectRow(CFG.shop_rows + 1)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            R:_RenovateTooltip(GameTooltip)
            GameTooltip:Show()
        end
    end)
    foot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self._footer = foot
end

-- Bedienebene in der Szene: Amboss, Kurier, Stationen (Klickflächen ohne eigene Grafik).
function R:_CreateInteractive()
    local L = Loc()
    local ui = self._layers.ui
    local function Area(x0, y0, x1, y1)
        local b = CreateFrame("Button", nil, ui)
        b:SetSize(x1 - x0, y1 - y0)
        At(b, self._canvas, CFG.scene_x + x0, CFG.scene_y + y0)
        b:SetFrameLevel(ui:GetFrameLevel())
        b._wwPlay = true
        return b
    end
    local a = CFG.anvil_rect
    local anvil = Area(a[1], a[2], a[3], a[4])
    anvil:RegisterForClicks("LeftButtonDown")
    anvil:SetScript("OnClick", function() Engine():Strike() end)
    Tooltip(anvil, function(tt)
        tt:AddLine(L.anvil_tt, 1, 0.82, 0)
        tt:AddLine(L.anvil_tt_body, 1, 1, 1, true)
    end)
    self._anvilBtn = anvil

    local courier = Area(0, 0, 1, 1)   -- Lage und Größe: _PlaceCourier
    courier:SetScript("OnClick", function() Engine():AcceptRush() end)
    Tooltip(courier, function(tt)
        tt:AddLine(L.courier_tt, 1, 0.82, 0)
        local forge = Engine().forge
        local secs = forge and ArcadiaNexus.WW_Logic:RushSeconds(forge) or Data().RUSH_SECONDS
        tt:AddLine(string.format(L.courier_tt_body, secs), 1, 1, 1, true)
    end)
    courier:Hide()
    self._courierBtn = courier
    self:_PlaceCourier(1)

    self._stationBtns = {}
    for i = 1, NST do
        local foot, s = CFG.stations[i], CFG.station_size
        local b = Area(foot[1] - s / 2 + 12, foot[2] - s + 16, foot[1] + s / 2 - 12, foot[2])
        b:SetScript("OnClick", function() R:SetTab("stations"); R:SelectRow(i) end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            R:_StationTooltip(GameTooltip, i)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide()
        self._stationBtns[i] = b
    end
end

-- Leerlauf (Ebene 10): Logo der Sprache über der abgedunkelten Szene. „Schmiede betreten“ steht nur in der Leiste.
function R:_CreateIdle()
    local UI = ArcadiaNexus.UI
    local idle = CreateFrame("Frame", nil, self._layers.idle)
    idle:SetAllPoints(self._canvas)
    idle:SetFrameLevel(self._layers.idle:GetFrameLevel())
    local dim = Solid(idle, "BACKGROUND", 0, 0, 0, 0.55)
    dim:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", 12, -12)
    dim:SetPoint("BOTTOMRIGHT", self._canvas, "BOTTOMRIGHT", -12, 12)
    self._logoTex = UI.CreateGameLogo(idle, R.LogoPath(), { w = 300, h = 300, x = 0, y = 30, alpha = 1 })
    self._logoTex:Show()
    self._idle = idle
end

-- Hinweise oben in der Szene (Ebene 11): Meilensteine, Ruf, Schichtbericht; nacheinander, höchstens 4 in der Schlange.
function R:_CreateToast()
    local f = CreateFrame("Frame", nil, self._layers.toast)
    f:SetSize(330, 28)
    f:SetFrameLevel(self._layers.toast:GetFrameLevel())
    At(f, self._canvas, CFG.scene_x + CFG.scene_w / 2 - 165, CFG.scene_y + 44)
    local bg = Solid(f, "BACKGROUND", 0.12, 0.07, 0.03, 0.88)
    bg:SetAllPoints(f)
    f.text = Text(f, "GameFontNormal", 13, CFG.c_gold, "CENTER")
    f.text:SetPoint("CENTER")
    f:Hide()
    self._toast = f
    self._toastQueue = {}
end

function R:_CreateControls()
    local L, UI = Loc(), ArcadiaNexus.UI
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    self._mainBtn = UI.CreateArcadiaButton(bar.frame, L.btn_enter, 160, 32)
    self._mainBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    self._mainBtn:SetScript("OnClick", function()
        if Engine():IsOpen() then Engine():SaveAndPause() else R:EnterForge() end
    end)
    self._resetBtn = UI.CreateArcadiaButton(bar.frame, L.btn_reset, 144, 32)
    self._resetBtn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[3], bar.y.button)
    self._resetBtn:SetScript("OnClick", function() R:RequestReset() end)
    self:RefreshControls()
end

function R:RefreshControls()
    if not self._mainBtn then return end
    local E, L = Engine(), Loc()
    local open = E:IsOpen()
    self._mainBtn:SetLabel(open and L.btn_pause or L.btn_enter)
    if open then self._resetBtn:Enable() else self._resetBtn:Disable() end
end

-- ============================================================
-- Figuren
-- ============================================================
function R:SetPeonCell(cell)
    local n = CFG.peon_cells
    self._peon:SetTexCoord((cell - 1) / n, cell / n, 0, 1)
    self._peonCell = cell
end

function R:SetCourierCell(cell, mirrored)
    local n = CFG.courier_cells
    local x0, x1 = (cell - 1) / n, cell / n
    if mirrored then x0, x1 = x1, x0 end
    self._courier:SetTexCoord(x0, x1, 0, 1)
end

-- ── Kurier und Tür (09 §4) ───────────────────────────────────
-- Reine Anzeige: Wann er kommt, wie lange er bleibt und ob der Auftrag gilt, entscheidet allein die Engine.

--- Tür auf oder zu; mit Klang nur, wenn sie sich wirklich bewegt und niemand abbricht.
function R:SetDoor(open)
    open = open == true
    local cell, n = open and 2 or 1, CFG.door_cells
    self._door:SetTexCoord((cell - 1) / n, cell / n, 0, 1)
    if self._doorOpen ~= nil and self._doorOpen ~= open and not self._quiet then
        Engine():PlayCue(open and "DoorOpen" or "DoorClose")
    end
    self._doorOpen = open
end

--- Kurier samt Klickfläche auf seinen Weg stellen: p 0 = in der Tür, 1 = am Warteplatz.
function R:_PlaceCourier(p)
    local from, to = CFG.courier_door, CFG.courier_foot
    local scale = CFG.courier_door_scale + (1 - CFG.courier_door_scale) * p
    local size = CFG.courier_size * scale
    local x, y = from[1] + (to[1] - from[1]) * p, from[2] + (to[2] - from[2]) * p
    local bob = CFG.courier_bob * math.abs(math.sin(math.pi * CFG.courier_steps * p))
    self._courierP = p
    self._courier:SetSize(size, size)
    At(self._courier, self._figures, x - size / 2, y - bob + CFG.courier_foot_pad * scale - size)
    local b = self._courierBtn
    if b then
        b:SetSize(size - 40 * scale, size - 10 * scale)
        At(b, self._canvas, CFG.scene_x + x - size / 2 + 20 * scale, CFG.scene_y + y - size + 10 * scale)
    end
end

--- Weg des Kuriers: Tür auf, hindurch, Tür zu. Ein laufender Weg wird ersetzt, der neue beginnt an der jetzigen Stelle.
function R:MoveCourier(arrive)
    local fx = Fx()
    local old = self._courierMove
    if old then old.dead = true end
    local start = arrive and 0 or (self._courier:IsShown() and self._courierP or 0)
    if arrive and old and self._courier:IsShown() then start = self._courierP end
    local goal = arrive and 1 or 0
    local reduced = fx.reduced
    local walk = reduced and 0 or CFG.t_walk * math.abs(goal - start)
    local total = reduced and CFG.t_door_reduced or CFG.t_door + walk + CFG.t_door_close
    self:SetCourierCell(1, not arrive)
    self:SetDoor(true)
    if reduced then
        self:_PlaceCourier(1)
        self._courier:SetAlpha(1)
        self._courier:SetShown(arrive)
    else
        self:_PlaceCourier(start)
        if arrive and start == 0 then self._courier:SetAlpha(0) end
        self._courier:Show()
    end
    self._courierMove = fx:Timeline(total, function(t)
        if reduced then return end
        local p = walk > 0 and math.max(0, math.min(1, (t - CFG.t_door) / walk)) or 1
        R:_PlaceCourier(start + (goal - start) * p)
        if arrive then
            R._courier:SetAlpha(start > 0 and 1 or math.min(1, t / CFG.t_door))
        else   -- in der Tür verschwindet er im Dunkeln
            R._courier:SetAlpha(math.max(0, 1 - math.max(0, t - CFG.t_door - walk) / (CFG.t_door_close * 0.6)))
        end
        if t >= CFG.t_door + walk + (arrive and 0 or CFG.t_door_close * 0.6) and R._doorOpen then R:SetDoor(false) end
    end, function()
        R._courierMove = nil
        R:SetDoor(false)
        R._courier:SetAlpha(1)
        R:_PlaceCourier(1)
        R._courier:SetShown(arrive)
        R:SetCourierCell(arrive and 2 or 1)
    end)
end

--- Kurier ohne Bewegung zeigen oder wegnehmen (Betreten, Verlassen).
function R:ResetCourier(waiting)
    local quiet = self._quiet
    self._quiet = true
    if self._courierMove then self._courierMove.dead = true; self._courierMove = nil end
    self:SetDoor(false)
    self:_PlaceCourier(1)
    self:SetCourierCell(waiting and 2 or 1)
    self._courier:SetAlpha(1)
    self._courier:SetShown(waiting == true)
    self._quiet = quiet
end

function R:Say(text, force)
    if not text or not Settings():Get("speech") then return end
    local now = GetTime()
    if not force and self._lastSpeech and now - self._lastSpeech < 15 then return end
    self._lastSpeech = now
    self._bubble.text:SetText(text)
    self._bubble:SetWidth(math.max(80, self._bubble.text:GetStringWidth() + 20))
    self._bubble:Show()
    self._speechGuard:Cancel()
    self._speechGuard:After(CFG.t_speech, function() R._bubble:Hide() end)
end

function R:Cheer()
    self._cheerUntil = GetTime() + CFG.t_cheer
    self:SetPeonCell(4)
    self._guard:After(CFG.t_cheer, function()
        if R._cheerUntil and GetTime() >= R._cheerUntil - 0.01 then R:SetPeonCell(1) end
    end)
end

-- ============================================================
-- Ansicht auffrischen
-- ============================================================
function R:ApplyStage(stage)
    self._bg:SetTexture(CFG.media.bg[stage] or CFG.media.bg[1])
    self._door:SetTexture(CFG.media.door[stage] or CFG.media.door[1])
    self._stage = stage
end

--- Station zeigen: Bildstufe 1 oder 2, ungebaut blass.
function R:ShowStation(i, tier, built)
    local t = self._stations[i]
    if t._tier ~= tier then t:SetTexture(R.StationTexture(i, tier)); t._tier = tier end
    t:SetDesaturated(not built)
    t:SetAlpha(built and 1 or 0.35)
    t:Show()
end

function R:UpdateStations(view)
    local D = Data()
    self._lastLevels = view.levels
    for i = 1, NST do
        local t, b = self._stations[i], self._stationBtns[i]
        local unlocked = view.stage >= D.STATIONS[i].stage
        local lvl = view.levels[i]
        if not unlocked then
            t:Hide(); b:Hide()
        else
            self:ShowStation(i, lvl >= D.TIER_LEVELS[2] and 2 or 1, lvl > 0)
            b:Show()
        end
    end
end

function R:UpdateHud(view)
    local L = Loc()
    self._marks:SetText(R.Num(view.marks))
    local rateText = string.format(L.per_second, R.Num(view.currentRate))
    if view.rush then
        self._rate:SetText("|cffffa040" .. rateText .. "  ×3|r")
    else
        self._rate:SetText(L.hud_rate .. ": " .. rateText)
    end
    local g = view.goal
    self._goalLabel:SetText(L.hud_goal)
    local text
    if g.kind == "station" then
        local name = R.StationName(g.station)
        text = g.level <= 1 and string.format(L.goal_build, name) or string.format(L.goal_station, name, g.level)
    elseif g.kind == "stage" then
        text = string.format(L.goal_stage, R.StageName(g.level))
    elseif g.kind == "rank" then
        text = string.format(L.goal_rank, R.RankName(g.level))
    else
        text = string.format(L.goal_star, g.level)
    end
    if g.missing and g.missing > 0 then text = text .. " · " .. string.format(L.goal_missing, R.Num(g.missing)) end
    self._goalText:SetText(text)
    local have = (g.kind == "rank" or g.kind == "star") and view.lifetime or view.marks
    self._goalBar:Set(g.cost > 0 and have / g.cost or 1)

    self._repLabel:SetText(L.hud_rep)
    local rep = R.RankName(view.rank)
    if view.stars > 0 then rep = string.format(L.rep_star, rep, view.stars) end
    self._repText:SetText(rep)
    local D = Data()
    local from = view.repKind == "rank" and (D.RANKS[view.rank + 1] or 0)
        or (view.stars > 0 and D.STAR_BASE * D.STAR_STEP ^ (view.stars - 1) or D.RANKS[#D.RANKS])
    local span = view.repNeed - from
    self._repBar:Set(span > 0 and (view.lifetime - from) / span or 1)

    if view.rush then
        self._rushBanner.text:SetText(string.format(L.hud_rush, math.ceil(view.rushLeft)))
        self._rushBanner:Show()
    else
        self._rushBanner:Hide()
    end
end

function R:UpdateShop(view)
    local L, D = Loc(), Data()
    local E = Engine()
    for _, b in ipairs(self._amountBtns) do b:SetActive(b.amount == view.amount); b:SetShown(self.tab == "stations") end
    self._tabStations:SetActive(self.tab == "stations")
    self._tabTools:SetActive(self.tab == "tools")
    local foot = self._footer
    if self.tab == "stations" then
        for i = 1, NST do
            local row = self._rows[i]
            local unlocked = view.stage >= D.STATIONS[i].stage
            local lvl = view.levels[i]
            row.icon:SetTexture(R.StationTexture(i, lvl >= D.TIER_LEVELS[2] and 2 or 1))
            row.icon:SetTexCoord(0, 1, 0, 1)
            row.icon:SetDesaturated(not unlocked)
            row.name:SetText(R.StationName(i))
            row:Show()
            if not unlocked then
                row.sub:SetText(D.STATIONS[i].stage == 2 and L.row_locked_2 or L.row_locked_3)
                row.price:SetText("")
                row.gain:SetText("")
                row.name:SetTextColor(CFG.c_muted[1], CFG.c_muted[2], CFG.c_muted[3])
                row:SetAlpha(0.7)
            else
                local q = E:Quote(i)
                local sub = lvl > 0 and string.format(L.row_level, lvl) or L.row_build
                if lvl > 0 then sub = sub .. " · " .. string.format(L.row_next, q.nextDouble - lvl) end
                row.sub:SetText(sub)
                local price = R.Num(q.cost)
                if q.n > 1 then price = string.format(L.row_buy_n, q.n) .. "  " .. price end
                row.price:SetText(price)
                local c = q.affordable and CFG.c_dark or CFG.c_bad
                row.price:SetTextColor(c[1], c[2], c[3])
                row.gain:SetText(string.format(L.row_gain, R.Num(q.gain)))
                row.name:SetTextColor(CFG.c_dark[1], CFG.c_dark[2], CFG.c_dark[3])
                row:SetAlpha(q.affordable and 1 or 0.8)
            end
        end
        local cost = ArcadiaNexus.WW_Logic:RenovateCost(E.forge)
        if cost then
            foot.text:SetText(string.format(L.renovate_row, R.StageName(view.stage + 1)))
            foot.price:SetText(R.Num(cost))
            local ok = view.marks >= cost
            local c = ok and CFG.c_gold or { 0.85, 0.55, 0.45 }
            foot.price:SetTextColor(c[1], c[2], c[3])
            foot:SetAlpha(ok and 1 or 0.75)
        else
            foot.text:SetText(L.renovate_done)
            foot.price:SetText("")
            foot:SetAlpha(0.6)
        end
        foot:Show()
    else
        local list = ArcadiaNexus.WW_Logic:AvailableTools(E.forge)
        self._tools = list
        if self.row > math.max(1, #list) then self.row = math.max(1, #list) end
        local page = math.floor((self.row - 1) / CFG.shop_rows)
        local pages = math.max(1, math.ceil(#list / CFG.shop_rows))
        for k = 1, CFG.shop_rows do
            local row, t = self._rows[k], list[page * CFG.shop_rows + k]
            if t then
                row.icon:SetTexture(t.icon)
                row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.icon:SetDesaturated(false)
                row.name:SetText(L["tool_" .. t.id])
                row.name:SetTextColor(CFG.c_dark[1], CFG.c_dark[2], CFG.c_dark[3])
                row.sub:SetText(R.ToolEffect(t))
                row.gain:SetText("")
                row.price:SetText(R.Num(t.cost))
                local ok = view.marks >= t.cost
                local c = ok and CFG.c_dark or CFG.c_bad
                row.price:SetTextColor(c[1], c[2], c[3])
                row:SetAlpha(ok and 1 or 0.8)
                row:Show()
            else
                row:Hide()
            end
        end
        if #list == 0 then
            foot.text:SetText(L.tools_empty)
            foot.price:SetText("")
        else
            foot.text:SetText(string.format(L.tools_page, page + 1, pages))
            foot.price:SetText("")
        end
        foot:SetAlpha(1)
        foot:Show()
    end
    self:_ShowSelection()
end

function R:_ShowSelection()
    local sel = self.state == "PLAYING"
    for k, row in ipairs(self._rows) do
        local on = false
        if sel then
            if self.tab == "stations" then on = (self.row == k)
            else on = ((self.row - 1) % CFG.shop_rows + 1 == k) end
        end
        row.sel:SetShown(on)
    end
    self._footer.sel:SetShown(sel and self.tab == "stations" and self.row == CFG.shop_rows + 1)
end

function R:Refresh(view)
    view = view or Engine():GetView()
    if not view or self.state ~= "PLAYING" then return end
    self:UpdateHud(view)
    self:UpdateShop(view)
end

--- Wirkung eines Werkzeugs als Text (aus den Datenfeldern, keine Regel).
function R.ToolEffect(t)
    local L = Loc()
    local parts = {}
    if t.clickMult then parts[#parts + 1] = string.format(L.eff_clickMult, R.Mult(t.clickMult)) end
    if t.clickShare then parts[#parts + 1] = string.format(L.eff_clickShare, R.Mult(t.clickShare * 100)) end
    if t.station then parts[#parts + 1] = string.format(L.eff_station, R.StationName(t.station)) end
    if t.courierStay then parts[#parts + 1] = string.format(L.eff_courierStay, t.courierStay) end
    if t.workpiece then parts[#parts + 1] = string.format(L.eff_workpiece, t.workpiece) end
    if t.rushSeconds then parts[#parts + 1] = string.format(L.eff_rushSeconds, t.rushSeconds) end
    if t.offlineEff then parts[#parts + 1] = string.format(L.eff_offlineEff, math.floor(t.offlineEff * 100 + 0.5)) end
    if t.offlineCap then parts[#parts + 1] = string.format(L.eff_offlineCap, math.floor(t.offlineCap / 3600)) end
    return table.concat(parts, ", ")
end

-- ============================================================
-- Tooltips
-- ============================================================
function R:_RateTooltip(tt)
    local L, view = Loc(), Engine():GetView()
    tt:AddLine(L.hud_tt_marks, 1, 0.82, 0)
    tt:AddLine(L.hud_tt_marks_body, 1, 1, 1, true)
    if not view then return end
    tt:AddLine(" ")
    tt:AddLine(L.hud_tt_rate, 1, 0.82, 0)
    for i = 1, NST do
        if view.levels[i] > 0 then
            tt:AddLine(string.format(L.hud_tt_rate_line, R.StationName(i), R.Num(view.rates[i])), 1, 1, 1)
        end
    end
    tt:AddLine(string.format(L.hud_tt_stage, R.StageName(view.stage), R.Mult(view.stageMult)), 0.8, 0.8, 0.8)
    tt:AddLine(string.format(L.hud_tt_rank, R.RankName(view.rank), R.Mult(math.floor(view.rankMult * 100) / 100)),
        0.8, 0.8, 0.8)
    if view.rush then tt:AddLine(L.hud_tt_rush, 1, 0.6, 0.25) end
    tt:AddLine(string.format(L.hud_tt_click, R.Num(view.click)), 0.8, 0.8, 0.8)
    tt:AddLine(string.format(L.hud_tt_workpiece, view.wp, view.wpNeed), 0.8, 0.8, 0.8)
    tt:AddLine(" ")
    tt:AddLine(string.format(L.hud_tt_shift, R.Dur(view.shift.seconds), view.shift.actions), 1, 0.82, 0)
    tt:AddLine(L.hud_tt_shift_note, 0.8, 0.8, 0.8, true)
end

function R:_GoalTooltip(tt)
    local view = Engine():GetView()
    tt:AddLine(Loc().hud_goal, 1, 0.82, 0)
    if view then tt:AddLine(self._goalText:GetText() or "", 1, 1, 1, true) end
end

function R:_RepTooltip(tt)
    local L, view = Loc(), Engine():GetView()
    tt:AddLine(L.hud_rep, 1, 0.82, 0)
    if not view then return end
    tt:AddLine(self._repText:GetText() or "", 1, 1, 1)
    tt:AddLine(string.format(L.hud_tt_rank, R.RankName(view.rank), R.Mult(math.floor(view.rankMult * 100) / 100)),
        0.8, 0.8, 0.8)
    local nextName = view.repKind == "rank" and R.RankName(view.repN) or string.format(L.goal_star, view.repN)
    tt:AddLine(nextName .. ": " .. R.Num(view.repNeed) .. " " .. L.currency_short, 0.8, 0.8, 0.8)
end

function R:_StationTooltip(tt, i)
    local L, view = Loc(), Engine():GetView()
    tt:AddLine(R.StationName(i), 1, 0.82, 0)
    if not view then return end
    tt:AddLine(string.format(L.row_level, view.levels[i]) .. " · " .. string.format(L.per_second, R.Num(view.rates[i])),
        1, 1, 1)
    local q = Engine():Quote(i)
    if q and view.levels[i] > 0 then
        tt:AddLine(string.format(L.row_next, q.nextDouble - view.levels[i]), 0.8, 0.8, 0.8)
    end
end

function R:_RowTooltip(tt, k)
    local L = Loc()
    if self.tab == "stations" then
        self:_StationTooltip(tt, k)
        local q = Engine():Quote(k)
        if q and q.unlocked then
            tt:AddLine(" ")
            tt:AddLine(L.btn_buy .. " " .. string.format(L.row_buy_n, q.n) .. ": " .. R.Num(q.cost) .. " " ..
                L.currency_short, q.affordable and 0.4 or 1, q.affordable and 1 or 0.4, 0.4)
            tt:AddLine(string.format(L.row_gain, R.Num(q.gain)), 0.4, 1, 0.4)
        end
    else
        local page = math.floor((self.row - 1) / CFG.shop_rows)
        local t = self._tools and self._tools[page * CFG.shop_rows + k]
        if not t then return end
        tt:AddLine(L["tool_" .. t.id], 1, 0.82, 0)
        tt:AddLine(R.ToolEffect(t), 1, 1, 1, true)
        tt:AddLine(R.Num(t.cost) .. " " .. L.currency_short, 0.8, 0.8, 0.8)
    end
end

function R:_RenovateTooltip(tt)
    local L = Loc()
    local view = Engine():GetView()
    if not view then return end
    local D = Data()
    local nextStage = D.STAGES[view.stage + 1]
    if not nextStage then tt:AddLine(L.renovate_done, 1, 0.82, 0); return end
    tt:AddLine(string.format(L.renovate_row, R.StageName(view.stage + 1)), 1, 0.82, 0)
    tt:AddLine(string.format(L.renovate_tt, R.Mult(nextStage.mult)), 1, 1, 1, true)
    tt:AddLine(R.Num(nextStage.cost) .. " " .. L.currency_short, 0.8, 0.8, 0.8)
end

-- ============================================================
-- Laden bedienen
-- ============================================================
function R:SetTab(tab)
    if tab ~= "stations" and tab ~= "tools" then return end
    if self.tab ~= tab then self.tab, self.row = tab, 1 end
    self:Refresh()
end

function R:RowCount()
    if self.tab == "stations" then return CFG.shop_rows + 1 end
    return math.max(1, #(self._tools or {}))
end

function R:SelectRow(k)
    if self.tab == "tools" then
        local page = math.floor((self.row - 1) / CFG.shop_rows)
        if k <= CFG.shop_rows then k = page * CFG.shop_rows + k end
    end
    self.row = math.max(1, math.min(self:RowCount(), k))
    self:_ShowSelection()
end

function R:MoveRow(dir)
    if self.state ~= "PLAYING" then return end
    local n = self:RowCount()
    local old = self.row
    self.row = (self.row - 1 + dir) % n + 1
    if self.tab == "tools" and math.floor((old - 1) / CFG.shop_rows) ~= math.floor((self.row - 1) / CFG.shop_rows) then
        self:Refresh()
    else
        self:_ShowSelection()
    end
end

function R:ClickRow(k)
    if self.state ~= "PLAYING" then return end
    self:SelectRow(k)
    self:BuySelected()
end

function R:ClickFooter()
    if self.state ~= "PLAYING" then return end
    if self.tab == "stations" then
        self.row = CFG.shop_rows + 1
        self:BuySelected()
    else
        local n = #(self._tools or {})
        if n > CFG.shop_rows then
            local page = math.floor((self.row - 1) / CFG.shop_rows) + 1
            local pages = math.ceil(n / CFG.shop_rows)
            self.row = (page % pages) * CFG.shop_rows + 1
            self:Refresh()
        end
    end
end

function R:BuySelected()
    local E = Engine()
    if self.tab == "stations" then
        if self.row == CFG.shop_rows + 1 then return E:Renovate() end
        return E:BuyStation(self.row)
    end
    local t = self._tools and self._tools[self.row]
    if t then return E:BuyTool(t.id) end
    return false
end

-- ============================================================
-- Tastatur und Gamepad (01 §5)
-- ============================================================
-- Enter bleibt beim Chat (W-1).
local PAD_KEYS = { SPACE = true, R = true, UP = true, DOWN = true, LEFT = true, RIGHT = true, TAB = true, E = true,
    M = true, U = true, ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true, ["5"] = true, ["6"] = true }

function R:IsPadKey(key) return PAD_KEYS[key] == true end

function R:PadInput(key, down)
    if not self:IsPadKey(key) then return false end
    if self.state ~= "PLAYING" or Engine().state ~= "PLAYING" then return false end
    if not down then return true end
    local E = Engine()
    if key == "SPACE" then E:Strike()
    elseif key == "R" then E:AcceptRush()
    elseif key == "UP" then self:MoveRow(-1)
    elseif key == "DOWN" then self:MoveRow(1)
    elseif key == "LEFT" or key == "RIGHT" or key == "TAB" then
        self:SetTab(self.tab == "stations" and "tools" or "stations")
    elseif key == "E" then self:BuySelected()
    elseif key == "M" then E:CycleAmount()
    elseif key == "U" then E:Renovate()
    else
        local i = tonumber(key)
        if i then E:BuyStation(i) end
    end
    return true
end

-- ============================================================
-- Ablauf
-- ============================================================
function R:EnterForge()
    local E, L, UI = Engine(), Loc(), ArcadiaNexus.UI
    if E:IsOpen() then return end
    local ok, why = E:StartGame()
    if ok then return self:RefreshControls() end
    if why == "corrupt" then
        UI.ShowChoicePopup({
            parent = self._dialogHost, title = L.corrupt_title, body = L.corrupt_body,
            buttons = {
                { label = L.btn_reset, onClick = function()
                    UI.HideChoicePopup(R._dialogHost)
                    Engine():StartGame({ overwrite = true })
                    R:RefreshControls()
                end },
                { label = L.btn_cancel, onClick = function() UI.HideChoicePopup(R._dialogHost) end },
            },
        })
    elseif why ~= "running" then
        UI.ShowChoicePopup({ parent = self._dialogHost, title = L.start_failed,
            buttons = { { label = L.btn_ok, onClick = function() UI.HideChoicePopup(R._dialogHost) end } } })
    end
end

function R:RequestReset()
    local E, L, UI = Engine(), Loc(), ArcadiaNexus.UI
    if not E:IsOpen() then return end
    UI.ShowChoicePopup({
        parent = self._dialogHost, title = L.reset_title, body = L.reset_body,
        owner = { gameId = GAME_ID, sessionId = E._sessionId },
        buttons = {
            { label = L.btn_reset, onClick = function()
                UI.HideChoicePopup(R._dialogHost)
                if not Engine():ResetForge() then R:Toast(L.reset_blocked) end
            end },
            { label = L.btn_cancel, onClick = function() UI.HideChoicePopup(R._dialogHost) end },
        },
    })
end

function R:_StopEffects()
    if self._guard then self._guard:Cancel() end
    if self._toastGuard then self._toastGuard:Cancel() end
    if self._speechGuard then self._speechGuard:Cancel() end
    self._quiet = true
    Fx():CancelAll()
    self._quiet = false
    if self._forgeGlow then ArcadiaNexus.GameLoop.StopAnimation(self._light) end
    if self._flash then self._flash:SetAlpha(0) end
    if self._toast then self._toast:Hide() end
    if self._bubble then self._bubble:Hide() end
    self._toastQueue, self._toastBusy = {}, false
    self._floatSum, self._floatPending, self._lastFloat = 0, false, nil
    if self._peon then self:SetPeonCell(1) end
end

function R:_ApplyOptions()
    local S = Settings()
    Fx():SetOptions(S:Get("reducedMotion"), S:Get("particles"))
end

function R:EnterIdleState()
    self:_StopEffects()
    self.state = "IDLE"
    local UI = ArcadiaNexus.UI
    UI.HideChoicePopup(self._dialogHost)
    local save = Settings():LoadSave()
    self:ApplyStage(type(save) == "table" and type(save.stage) == "number" and Data().STAGES[save.stage] and save.stage or 1)
    for i = 1, NST do self._stations[i]:Hide(); self._stationBtns[i]:Hide() end
    self:ResetCourier(false); self._courierBtn:Hide()
    self._rushTint:SetAlpha(0)
    self._rushBanner:Hide()
    self._forgeGlow:SetAlpha(0)
    self._hud:Hide()
    self._shop:Hide()
    self._anvilBtn:Hide()
    self._idle:Show()
    self:RefreshControls()
    local note = self._shiftNote
    self._shiftNote = nil
    if note then self:Toast(note.text, note.gold) end
end

function R:OnStarted(view, away, isNew)
    local note = self._shiftNote   -- Neubeginn: Der Bericht der alten Schicht kam eben und geht sonst mit den Effekten unter (N-054)
    self._shiftNote = nil
    self:_StopEffects()
    self:_ApplyOptions()
    self.state = "PLAYING"
    self._idle:Hide()
    self._hud:Show()
    self._shop:Show()
    self._anvilBtn:Show()
    if isNew and not away then self.tab, self.row = "stations", 1 end
    self._lastLevels, self._rushOn = view.levels, view.rush
    self:ApplyStage(view.stage)
    self:UpdateStations(view)
    self:ResetCourier(view.courier); self._courierBtn:SetShown(view.courier == true)
    self:Refresh(view)
    self:_StartGlow()
    self:RefreshControls()
    if away and away.seconds >= 60 and away.gained > 0 then self:ShowWelcome(away) end
    if note then self:Toast(note.text, note.gold) end
    if isNew then self:Say(Loc().speech_1, true) end
end

function R:ShowWelcome(away)
    local L, UI = Loc(), ArcadiaNexus.UI
    local body = string.format(L.welcome_body, R.Dur(away.seconds), R.Dur(away.counted),
        math.floor((away.eff or 0.5) * 100 + 0.5), R.Num(away.gained) .. " " .. L.currency_short)
    if away.seconds > away.counted then body = body .. "\n" .. string.format(L.welcome_capped, math.floor(away.cap / 3600)) end
    UI.ShowChoicePopup({ parent = self._dialogHost, title = L.welcome_title, body = body, height = 190,
        buttons = { { label = L.btn_ok, onClick = function() UI.HideChoicePopup(R._dialogHost) end } } })
end

--- Glut der Esse: ruhiges Pulsieren (bei reduzierter Bewegung fest), nur sichtbar, wenn die Esse gebaut ist.
function R:_StartGlow()
    local t = 0
    ArcadiaNexus.GameLoop.Animate(self._light, function(dt)
        if R.state ~= "PLAYING" then R._forgeGlow:SetAlpha(0); return false end
        t = t + dt
        local view = R._lastLevels
        local on = view and view[1] and view[1] > 0
        local a = on and (Fx().reduced and 0.35 or (0.3 + 0.15 * math.sin(t * 2.4))) or 0
        R._forgeGlow:SetAlpha(a)
        R._rushTint:SetAlpha(R._rushOn and (Fx().reduced and 0.05 or (0.09 + 0.03 * math.sin(t * 5))) or 0)
        return true
    end)
end

function R:OnTick(view)
    if self.state ~= "PLAYING" then return end
    self._shiftNote = nil   -- Schicht in der offenen Schmiede geschlossen: Hinweis läuft schon
    self._lastLevels = view.levels
    self._rushOn = view.rush
    if view.courier and not self._courierMove then
        self._courierWave = not self._courierWave
        self:SetCourierCell(self._courierWave and 2 or 1)
    end
    self:Refresh(view)
end

function R:OnStrike(gained, piece, total)
    if self.state ~= "PLAYING" then return end
    -- Schlag: Ausholen → Schlag → Ruhe (eine Figur, Zellen 2 → 3 → 1)
    self:SetPeonCell(2)
    local raise, hit = Fx():Dur(CFG.t_strike_raise), Fx():Dur(CFG.t_strike_hit)
    self._guard:After(raise, function()
        R:SetPeonCell(3)
        local sp = CFG.strike_point
        Fx():Sparks(sp[1], sp[2], CFG.sparks_per_strike)
    end)
    self._guard:After(raise + hit, function()
        if R._peonCell == 3 then R:SetPeonCell(1) end
    end)
    self:_FloatGain(gained)
    if piece then
        local sp, cp = CFG.strike_point, CFG.crate_point
        local icons = CFG.piece_icons
        Fx():Piece(icons[(total - 1) % #icons + 1], sp[1], sp[2] - 10, cp[1], cp[2])
        if Settings():Get("floatNumbers") then
            Fx():Float("+" .. R.Num(piece), cp[1], cp[2] - 40, CFG.c_gold, "GameFontNormalHuge")
        end
    end
    if math.random(1, 40) == 1 then self:Say(Loc()["speech_" .. math.random(1, 5)]) end
end

--- Schwebende Zahlen zusammenfassen: höchstens eine je float_merge Sekunden (02 §7).
function R:_FloatGain(gained)
    if not Settings():Get("floatNumbers") or (gained or 0) <= 0 then return end
    local now = GetTime()
    self._floatSum = (self._floatSum or 0) + gained
    if not self._lastFloat or now - self._lastFloat >= CFG.float_merge then
        self:_FlushFloat()
    elseif not self._floatPending then
        self._floatPending = true
        self._guard:After(CFG.float_merge, function() R._floatPending = false; R:_FlushFloat() end)
    end
end

function R:_FlushFloat()
    local sum = self._floatSum or 0
    if sum <= 0 or self.state ~= "PLAYING" then return end
    self._floatSum = 0
    self._lastFloat = GetTime()
    local sp = CFG.strike_point
    Fx():Float("+" .. R.Num(sum), sp[1] + math.random(-10, 10), sp[2] - 34)
end

function R:OnBought(kind, id, n, view)
    if self.state ~= "PLAYING" then return end
    if kind == "station" then
        local foot = CFG.stations[id]
        Fx():Coins(foot[1], foot[2] - 50, CFG.coins_per_buy)
        self:UpdateStations(view)
    elseif kind == "tool" then
        Fx():Coins(CFG.strike_point[1], CFG.strike_point[2] - 20, CFG.coins_per_buy)
        if Settings():Get("speech") and math.random(1, 3) == 1 then self:Say(Loc().speech_5) end
    elseif kind == "stage" then
        self:PlayRenovation(view)
    end
    self:Refresh(view)
end

function R:PlayRenovation(view)
    local L = Loc()
    local flash = self._flash
    flash:SetAlpha(0.85)
    self:ApplyStage(view.stage)
    self:UpdateStations(view)
    Fx():Tween(CFG.t_flash * (Fx().reduced and 1 or 2), function(p) flash:SetAlpha(0.85 * (1 - p)) end,
        function() flash:SetAlpha(0) end)
    self:Cheer()
    self:Say(L.speech_stage, true)
    self:Toast(string.format(L.stage_open, R.StageName(view.stage)), true)
end

function R:OnMilestone(key, isRecord, view)
    if self.state ~= "PLAYING" then return end
    local L = Loc()
    local i, lvl = key:match("^s(%d+):(%d+)$")
    if i then
        i, lvl = tonumber(i), tonumber(lvl)
        if lvl == 1 then self:Toast(string.format(L.st_built, R.StationName(i)), isRecord)
        else self:Toast(string.format(L.milestone, R.StationName(i), lvl), isRecord) end
        local foot = CFG.stations[i]
        Fx():Sparks(foot[1], foot[2] - 60, 6, CFG.c_gold)
        self:UpdateStations(view)
        if lvl >= 10 then self:Cheer() end
        return
    end
    local kind, n = key:match("^(%a+):(%d+)$")
    n = tonumber(n)
    if kind == "rank" then
        self:Toast(string.format(L.rank_up, R.RankName(n)), true)
        self:Cheer()
    elseif kind == "star" then
        self:Toast(string.format(L.star_up, n), true)
        self:Cheer()
    end
end

function R:OnCourier(ev, view)
    if self.state ~= "PLAYING" then return end
    if ev == "arrive" then
        self._courierBtn:Show()   -- annehmen geht sofort, auch auf dem Weg
        self:MoveCourier(true)
        if Settings():Get("speech") then self:Toast(Loc().courier_say, false) end
    else
        self._courierBtn:Hide()
        self:MoveCourier(false)
        if GameTooltip:GetOwner() == self._courierBtn then GameTooltip:Hide() end
    end
end

function R:OnRush(on, view)
    if self.state ~= "PLAYING" then return end
    self._rushOn = on
    if on then
        self._courierBtn:Hide()
        self:MoveCourier(false)
        self:Say(Loc().speech_rush, true)
    end
    self:Refresh(view)
end

function R:OnShift(data)
    if self.state ~= "PLAYING" or type(data) ~= "table" then return end
    local L = Loc()
    local text = data.result == "WIN" and L.shift_win or (data.result == "DRAW" and L.shift_draw or L.shift_stats)
    if data.rejected then
        text = L.shift_rejected
    elseif not data.processed then
        text = L.shift_pending   -- gesichert, noch nicht gebucht: RetryPending holt es beim nächsten Öffnen nach
    elseif (data.awardedXP or 0) > 0 then
        text = string.format(L.shift_xp, text, data.awardedXP)
    end
    -- Beim Verlassen folgt sofort der Leerlauf: Der Hinweis wird dort erneut gezeigt (EnterIdleState).
    local gold = data.result == "WIN" and not data.rejected
    self._shiftNote = { text = text, gold = gold }
    self:Toast(text, gold)
end

-- ── Hinweise ─────────────────────────────────────────────────
function R:Toast(text, gold)
    if not text then return end
    local q = self._toastQueue
    q[#q + 1] = { text = text, gold = gold }
    while #q > 4 do table.remove(q, 1) end
    if not self._toastBusy then self:_NextToast() end
end

--- Ein offener Dialog („Willkommen zurück“) liegt über den Hinweisen: Sie warten, bis er zu ist (Audit 1.3.0, N-054).
local function DialogOpen()
    local UI = ArcadiaNexus.UI
    return UI ~= nil and UI.IsInputOverlayOpen ~= nil and UI.IsInputOverlayOpen()
end

function R:_NextToast()
    if #self._toastQueue > 0 and DialogOpen() then
        self._toastBusy = true
        self._toast:Hide()
        self._toastGuard:AfterHold(0, DialogOpen, function() R:_NextToast() end)
        return
    end
    local item = table.remove(self._toastQueue, 1)
    if not item then self._toastBusy = false; self._toast:Hide(); return end
    self._toastBusy = true
    local c = item.gold and CFG.c_gold or CFG.c_text
    self._toast.text:SetText(item.text)
    self._toast.text:SetTextColor(c[1], c[2], c[3])
    self._toast:SetWidth(math.max(200, self._toast.text:GetStringWidth() + 40))
    self._toast:Show()
    local dur = #self._toastQueue > 0 and CFG.t_toast * 0.6 or CFG.t_toast
    self._toastGuard:After(dur, function() R:_NextToast() end)
end

-- [GAMEHUB_REGISTERED]
ArcadiaNexus.RegisterGame({
    save      = { slots = 1 },
    id        = GAME_ID,
    lifecycle = { leave = "SaveAndPause" },
    -- Gamepad und Tastatur (01 §5, E-WW29): Aktionen senden dieselben Tasten wie die Tastatur. Szene und Laden sind
    -- keine Fokusziele; die Fokus-Navigation bleibt für Knöpfe und Dialoge.
    input = {
        actions = {
            { id = "STRIKE", key = "SPACE", pad = "PAD1",         labelKey = "pad_action_strike" },
            { id = "BUY",    key = "E",     pad = "PAD3",         labelKey = "pad_action_buy" },
            { id = "RUSH",   key = "R",     pad = "PAD4",         labelKey = "pad_action_rush" },
            { id = "UP",     key = "UP",    pad = "PADDUP",       labelKey = "pad_action_up" },
            { id = "DOWN",   key = "DOWN",  pad = "PADDDOWN",     labelKey = "pad_action_down" },
            { id = "LEFT",   key = "LEFT",  pad = "PADDLEFT",     labelKey = "pad_action_left" },
            { id = "RIGHT",  key = "RIGHT", pad = "PADDRIGHT",    labelKey = "pad_action_right" },
            { id = "AMOUNT", key = "M",     pad = "PADRSHOULDER", labelKey = "pad_action_amount" },
        },
        -- Wie die Tastatur: Bei Eingabefokus (Chat, Suchfeld) löst das Pad keine Spielaktion aus (Audit A-11).
        send = function(key, down)
            if down and GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
            ArcadiaNexus.WW_Renderer:PadInput(key, down)
        end,
        focus = {
            exclude = function(f) return f._wwPlay == true end,
        },
    },
    label     = ArcadiaNexus.ActiveLocale == "deDE" and "Arbeit, Arbeit!" or "Work, Work!",
    renderer  = "WW_Renderer",
    engine    = "WW_Engine",
    container = "_wwContainer",
    category  = "IDLE",
    logo      = R.LogoPath(),
    addedIn   = "1.3.0",
    xp        = 10,
})

--[[
    ArcadiaNexus – HubSettings Tab: Gamepad
    UI/Settings/HubSettings_TabGamepad.lua

    Roadmap 1.5, Schritt 6.3 (docs/rebuild/PLAN_ROADMAP_1.5.md, Abschnitt 9.4):
        - Gamepad in Spielen an/aus (padEnabled), Status (WoW-Gamepad, Controller), Controller-Art (padStyle, fürs Bild 6.4)
        - Spiel wählen, Liste „Aktion → Taste“ mit Blizzard-Symbol, „Belegen“ (nächster Tastendruck am Controller,
          ESC bricht ab), „Entfernen“, „Standard wiederherstellen“. Gleiche Taste bei einer anderen Aktion → Tausch.
    Belegen nur außerhalb des Kampfes (Abfangen der Pad-Tasten ist im Kampf geschützt). Die Umschalttasten L1/L2/R2
    kommen als RALT/RSHIFT/RCTRL und werden wie im Spiel übersetzt (GamepadInput.ModifierButton).

    Abhängigkeiten: HubSettings_Core.lua, HubSettings_Kit.lua, UI/Core/GamepadInput.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI          = ArcadiaNexus.UI
local HubSettings = ArcadiaNexus.HubSettings
local Kit         = ArcadiaNexus.SettingsKit

local ROW_H    = 28
local LIST_TOP = 0
local LIST_X   = 0   -- Belegungszeilen bündig mit den Zeilenbeschriftungen (Kit.PAGE.LABEL_X − Blockrand 16)

--- Ein Platzhalter "[schlüssel]" (fehlender Sprachschlüssel) zählt als fehlend, damit Ersatztexte greifen.
local function Real(text, key)
    if type(text) ~= "string" or text == "" or text == key or text == "[" .. tostring(key) .. "]" then return nil end
    return text
end

local function L(key)
    local tbl = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("UI")
    return tbl and Real(tbl[key], key) or nil
end

local function T(key, fallback, ...)
    local text = L(key) or fallback
    if select("#", ...) > 0 then text = string.format(text, ...) end
    return text
end

local function GI() return UI.GamepadInput end
local function CS() return ArcadiaNexus.ClientSettingsStore end
-- Beim Ereignis PLAYER_REGEN_DISABLED meldet InCombatLockdown noch false; darum merkt sich die Seite den Kampf selbst.
local inCombat = false
local function InCombat() return inCombat or (InCombatLockdown and InCombatLockdown()) end

--- Name einer Pad-Taste für die Anzeige (Symbol kommt separat).
local BUTTON_NAMES = {
    PAD1 = "A / Kreuz", PAD2 = "B / Kreis", PAD3 = "X / Viereck", PAD4 = "Y / Dreieck",
    PADDUP = "Steuerkreuz hoch", PADDDOWN = "Steuerkreuz runter", PADDLEFT = "Steuerkreuz links", PADDRIGHT = "Steuerkreuz rechts",
    PADLSHOULDER = "L1 / LB", PADRSHOULDER = "R1 / RB", PADLTRIGGER = "L2 / LT", PADRTRIGGER = "R2 / RT",
    PADLSTICK = "L3", PADRSTICK = "R3", PADFORWARD = "Options / Menü", PADBACK = "Touchpad / Ansicht",
    PADSYSTEM = "PS / Xbox", PADSOCIAL = "Teilen", PAD5 = "Mikrofon", PAD6 = "Touchpad rechts",
}
function HubSettings.PadButtonName(button)
    if not button then return T("hubsettings_pad_none", "– frei –") end
    return L("hubsettings_pad_btn_" .. button) or BUTTON_NAMES[button] or button
end

local function ActionLabel(gameId, action)
    local key = action.labelKey
    local text = key and L(key)
    if not text and key and ArcadiaNexus.GetLocaleTable then
        local gameTbl = ArcadiaNexus.GetLocaleTable(gameId)
        text = gameTbl and Real(gameTbl[key], key)
    end
    return text or action.id
end

--- Spiele mit Gamepad-Aktionen, sortiert nach Name.
local function PadGames()
    local GR = ArcadiaNexus.GameRegistry
    local list = {}
    if GR and GR.Iterate then
        GR.Iterate(GR.FILTER_HUB_MANAGE, function(info)
            if info.input and info.input.actions then list[#list + 1] = { id = info.id, label = info.label or info.id } end
        end)
    end
    table.sort(list, function(a, b) return tostring(a.label):lower() < tostring(b.label):lower() end)
    return list
end

local function StatusText()
    local on = GetCVar and GetCVar("GamePadEnable") == "1"
    local parts = { on and T("hubsettings_pad_wow_on", "|cff00ff88Gamepad in WoW: an|r")
        or T("hubsettings_pad_wow_off", "|cffff5555Gamepad in WoW: aus|r – in den WoW-Einstellungen unter Steuerung einschalten.") }
    local GP = C_GamePad
    local id = GP and GP.GetActiveDeviceID and GP.GetActiveDeviceID()
    if id and GP.GetDeviceMappedState then
        local ok, st = pcall(GP.GetDeviceMappedState, id)
        if ok and type(st) == "table" and st.name then
            parts[#parts + 1] = T("hubsettings_pad_device", "Controller: %s", tostring(st.name))
        end
    elseif on then
        parts[#parts + 1] = T("hubsettings_pad_no_device", "Kein Controller erkannt.")
    end
    return table.concat(parts, "   ")
end

-- ── Aufbau ───────────────────────────────────────────────────

local function ApplyPadView()
    local FM = UI.FocusMode
    if GI() and FM then GI():SetView(nil, nil); GI():SetView(FM.GetView()) end
end

--- Seite „Steuerung“ (PLAN_SETTINGSPANEL Schritt 4): Abschnitt Gamepad (Zeilen) und Belegung (Spiel, Bild, Liste).
function HubSettings:_BuildTabGamepad(parent)
    local page = Kit.Page(parent, { shift = -60 })
    self._padPage = page

    -- ── Gamepad ───────────────────────────────────────────────
    page:Section("hubsettings_pad_section", "Gamepad")
    local cb = Kit.Checkbox(parent, "hubsettings_pad_enabled", "Gamepad in Spielen nutzen", "hubsettings_pad_enabled_tt")
    cb:SetScript("OnClick", function(self2)
        CS().SetFlag("padEnabled", self2:GetChecked() and true or false)
        ApplyPadView()
    end)
    page:Row("hubsettings_pad_enabled", "Gamepad in Spielen nutzen", "hubsettings_pad_enabled_tt", cb)
    self._padEnabledCB = cb

    local styleOpts = {
        { key = "auto", label = L("hubsettings_pad_style_auto") or "Automatisch" },
        { key = "ps",   label = "PlayStation" },
        { key = "xbox", label = "Xbox" },
    }
    local styleDD = Kit.Dropdown(parent, 160, styleOpts,
        function() return CS().GetString("padStyle", "auto") end,
        function(key) CS().SetString("padStyle", key); HubSettings:_RefreshGamepad() end,
        "hubsettings_pad_style", "hubsettings_pad_style_tt")
    page:Row("hubsettings_pad_style", "Controller-Art", "hubsettings_pad_style_tt", styleDD)
    self._padStyleDD = styleDD

    local status = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    page:Note(nil, nil, status)
    self._padStatus = status

    -- ── Belegung ──────────────────────────────────────────────
    page:Section("hubsettings_pad_bindings", "Belegung")
    self._padGameOptions = {}
    local gameDD = Kit.Dropdown(parent, 200, self._padGameOptions,
        function() return HubSettings._padGame end,
        function(id) HubSettings:_StopPadCapture(); HubSettings._padGame = id; HubSettings:_RefreshGamepad() end,
        "hubsettings_pad_game", "hubsettings_pad_game_tt")
    self._padGameDD = gameDD
    local resetBtn = Kit.Button(parent, "hubsettings_pad_reset", "Standard für dieses Spiel", nil, nil, "hubsettings_pad_reset_tt")
    resetBtn:SetScript("OnClick", function()
        HubSettings:_StopPadCapture()
        if HubSettings._padGame then GI():ResetGame(HubSettings._padGame) end
        HubSettings:_SetPadHint(T("hubsettings_pad_reset_done", "Standardbelegung wiederhergestellt."))
        HubSettings:_RefreshGamepad()
    end)
    self._padResetBtn = resetBtn
    page:Row("hubsettings_pad_game", "Spiel", "hubsettings_pad_game_tt", gameDD, resetBtn)

    -- Controller-Bild mit Tastenflächen (Roadmap 1.5 Schritt 6.4)
    local img = CreateFrame("Frame", nil, parent)
    self._padImgHost = img
    self._padImage = img:CreateTexture(nil, "ARTWORK")
    self._padHotspots = {}
    page:Block(img, function(w) HubSettings:_LayoutPadImage(w); return HubSettings._padImgBoxH end)

    -- Belegungsliste
    local list = CreateFrame("Frame", nil, parent)
    self._padList = list
    local hint = list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetJustifyH("LEFT"); hint:SetWordWrap(true)
    hint:SetTextColor(0.75, 0.70, 0.55)
    self._padHint = hint
    self._padRows = {}
    page:Block(list, function() return HubSettings._padListH or 60 end)

    page:Finish(560) -- vorläufige Breite; refreshLayout setzt die echte
end

--- „Standard“ (E-SP4): Gamepad an, Controller-Art automatisch. Die Belegungen bleiben (eigener Knopf je Spiel).
function HubSettings:_DefaultsGamepad()
    self:_StopPadCapture()
    CS().SetFlag("padEnabled", true)
    CS().SetString("padStyle", "auto")
    ApplyPadView()
end

-- ── Controller-Bild (Schritt 6.4) ────────────────────────────

--- Bilder (Shared/Gamepad, 1024 × 512) und Lage der leeren Mulden in Bildkoordinaten (Mittelpunkt x, y, Radius der
--- Fläche, optional Anteil des Symbols daran). Gemessen an den Bildern, docs/GDD/Gamepad/assets/manifest.json.
--- Das Steuerkreuz teilt sich eine Mulde: gleicher Mittelpunkt, der Radius gilt für das ganze Kreuz.
local IMAGE = {
    ps   = "Interface\\AddOns\\ArcadiaNexus\\Shared\\Gamepad\\gamepad_ps.tga",
    xbox = "Interface\\AddOns\\ArcadiaNexus\\Shared\\Gamepad\\gamepad_xbox.tga",
}
local IMG_W, IMG_H, IMG_MAX_W, IMG_TOP = 1024, 512, 640, 4
HubSettings.PAD_HOTSPOTS = {
    ps = {
        PADDUP = { 248.5, 196, 57 }, PADDDOWN = { 248.5, 196, 57 }, PADDLEFT = { 248.5, 196, 57 }, PADDRIGHT = { 248.5, 196, 57 },
        PAD4 = { 777, 138.5, 30 }, PAD3 = { 718.5, 196, 30 }, PAD2 = { 834.5, 196, 30 }, PAD1 = { 777, 254, 30 },
        PADLSTICK = { 395.5, 290, 37, 0.85 }, PADRSTICK = { 628.5, 290, 37, 0.85 },
        PADSOCIAL = { 350, 123, 20 }, PADFORWARD = { 675, 123, 20 }, PADBACK = { 512, 149.5, 32 },
        PADSYSTEM = { 512, 252, 22 }, PAD5 = { 512.5, 310, 18 },
        PADLTRIGGER = { 206, 50, 26, 0.88 }, PADLSHOULDER = { 311.5, 50, 26, 0.88 },
        PADRSHOULDER = { 712.5, 50, 26, 0.88 }, PADRTRIGGER = { 818.5, 50, 26, 0.88 },
    },
    xbox = {
        PADDUP = { 388, 287, 57 }, PADDDOWN = { 388, 287, 57 }, PADDLEFT = { 388, 287, 57 }, PADDRIGHT = { 388, 287, 57 },
        PAD4 = { 775.5, 133, 30 }, PAD3 = { 718.5, 191.5, 30 }, PAD2 = { 834.5, 191.5, 30 }, PAD1 = { 775.5, 249, 30 },
        PADLSTICK = { 260.5, 191, 37, 0.85 }, PADRSTICK = { 635.5, 289, 37, 0.85 },
        PADBACK = { 420, 150, 20 }, PADFORWARD = { 603.5, 150, 20 },
        PADSYSTEM = { 512, 142.5, 30 }, PADSOCIAL = { 512.5, 222.5, 18 },
        PADLTRIGGER = { 205.5, 51.5, 26, 0.88 }, PADLSHOULDER = { 311, 51, 26, 0.88 },
        PADRSHOULDER = { 712, 51, 26, 0.88 }, PADRTRIGGER = { 818, 51.5, 26, 0.88 },
    },
}

--- Arme des Steuerkreuzes: jedes Blizzard-Symbol zeigt das ganze Kreuz mit einem hellen Arm. Das Bild setzt das große
--- Kreuz aus vier Ausschnitten zusammen. Ein freier Arm kommt aus dem Symbol der Gegenrichtung, dort ist er dunkel.
local CROSS_SIDE = 0.3   -- Anteil links/rechts bzw. oben/unten neben dem mittleren Balken
local CROSS_OPPOSITE = { PADDUP = "PADDDOWN", PADDDOWN = "PADDUP", PADDLEFT = "PADDRIGHT", PADDRIGHT = "PADDLEFT" }

--- Ausschnitt eines Arms im Kreuz der Kantenlänge size (ganze Pixel, die Teile grenzen lückenlos aneinander).
function HubSettings.PadCrossRect(button, size)
    local near = math.floor(size * CROSS_SIDE + 0.5)
    local far, mid = size - near, math.floor(size / 2)
    if button == "PADDUP" then return near, far, 0, mid end
    if button == "PADDDOWN" then return near, far, mid, size end
    if button == "PADDLEFT" then return 0, near, near, far end
    return far, size, near, far
end

--- Blizzard-Symbole je Controller-Art (ingame geprüft 2026-11-16); Xbox hat keine Stick-Klick-Symbole → PS-Symbol.
local ATLAS_NAME = {
    ps = { PAD1 = "Cross", PAD2 = "Circle", PAD3 = "Square", PAD4 = "Triangle", PAD5 = "MicMute",
        PADFORWARD = "Menu", PADBACK = "TouchpadL", PADSYSTEM = "System", PADSOCIAL = "Share" },
    xbox = { PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y", PADFORWARD = "Menu", PADBACK = "View",
        PADSYSTEM = "System", PADSOCIAL = "Share" },
}
local ATLAS_COMMON = { PADDUP = "Up", PADDDOWN = "Down", PADDLEFT = "Left", PADDRIGHT = "Right",
    PADLSHOULDER = "LShoulder", PADRSHOULDER = "RShoulder", PADLTRIGGER = "LTrigger", PADRTRIGGER = "RTrigger" }

--- Aufgelöste Controller-Art: "ps" | "xbox" (automatisch nach dem angeschlossenen Controller, sonst PlayStation).
function HubSettings.PadStyle()
    local style = CS() and CS().GetString and CS().GetString("padStyle", "auto") or "auto"
    if style == "ps" or style == "xbox" then return style end
    local GP = C_GamePad
    local id = GP and GP.GetActiveDeviceID and GP.GetActiveDeviceID()
    if id and GP.GetDeviceMappedState then
        local ok, st = pcall(GP.GetDeviceMappedState, id)
        if ok and type(st) == "table" and st.labelStyle == "Letters" then return "xbox" end
    end
    return "ps"
end

--- Atlas-Name einer Taste für eine Controller-Art.
function HubSettings.PadAtlas(button, style)
    if not button then return nil end
    style = style or HubSettings.PadStyle()
    local name = ATLAS_NAME[style][button] or ATLAS_COMMON[button]
    if name then return "Gamepad_" .. (style == "xbox" and "Ltr" or "Shp") .. "_" .. name .. "_64" end
    if button == "PADLSTICK" then return "Gamepad_Shp_LStickIn_64" end
    if button == "PADRSTICK" then return "Gamepad_Shp_RStickIn_64" end
    return nil
end

local function SetAtlasSafe(tex, atlas)
    if atlas and (not (C_Texture and C_Texture.GetAtlasInfo) or C_Texture.GetAtlasInfo(atlas)) then
        tex:SetAtlas(atlas)
        return true
    end
    tex:SetColorTexture(0, 0, 0, 0)
    return false
end

--- Ausschnitt (Bildpunkte x0..x1, y0..y1 bei Kantenlänge size) eines Atlas auf eine Textur legen.
local function SetAtlasPart(tex, atlas, size, x0, x1, y0, y1)
    local info = atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
    local file = info and (info.file or info.filename)
    if not file then tex:SetColorTexture(0, 0, 0, 0); return end
    local l, t = info.leftTexCoord, info.topTexCoord
    local w, h = info.rightTexCoord - l, info.bottomTexCoord - t
    tex:SetTexture(file)
    tex:SetTexCoord(l + w * x0 / size, l + w * x1 / size, t + h * y0 / size, t + h * y1 / size)
end

--- Aktion, die diese Taste im gewählten Spiel hat (oder nil).
function HubSettings:_PadActionFor(button)
    local GR = ArcadiaNexus.GameRegistry
    local info = self._padGame and GR.GetById(self._padGame)
    if not (info and info.input and info.input.actions) then return nil end
    local eff = GI().Effective(self._padGame)
    for _, a in ipairs(info.input.actions) do
        if eff[a.id] == button then return a end
    end
    return nil
end

--- Menüeinträge für einen Klick auf eine Taste im Bild: jede Aktion des Spiels (Häkchen = aktuelle) und „frei“.
function HubSettings:_PadMenuEntries(button)
    local GR = ArcadiaNexus.GameRegistry
    local info = self._padGame and GR.GetById(self._padGame)
    local entries = {}
    if not (info and info.input and info.input.actions) then return entries end
    local game = self._padGame
    local current = self:_PadActionFor(button)
    for _, a in ipairs(info.input.actions) do
        entries[#entries + 1] = { label = ActionLabel(game, a), checked = current == a, select = function()
            GI():Assign(game, a.id, button)
            HubSettings:_SetPadHint(T("hubsettings_pad_assigned", "%s belegt.", HubSettings.PadButtonName(button)))
            HubSettings:_RefreshGamepad()
        end }
    end
    entries[#entries + 1] = { label = T("hubsettings_pad_none", "– frei –"), checked = current == nil, select = function()
        if current then GI():Unbind(game, current.id) end
        HubSettings:_RefreshGamepad()
    end }
    return entries
end

function HubSettings:_OpenPadMenu(owner, button)
    self:_StopPadCapture()
    local entries = self:_PadMenuEntries(button)
    if #entries == 0 then return end
    local menu = { { title = HubSettings.PadButtonName(button) } }
    for _, e in ipairs(entries) do
        menu[#menu + 1] = { text = e.label, radio = true, checked = e.checked, onClick = e.select }
    end
    ArcadiaNexus.UI.Menu.OpenContext(owner, menu)
end

--- Fläche für eine Taste (persistentes Skelett, eine je Pad-Taste).
function HubSettings:_PadHotspot(button)
    local hs = self._padHotspots[button]
    if hs then return hs end
    hs = CreateFrame("Button", nil, self._padImgHost)
    hs:SetFrameLevel(self._padImgHost:GetFrameLevel() + 5)
    local icon = hs:CreateTexture(nil, "OVERLAY")
    icon:SetPoint("CENTER")
    hs._icon = icon
    hs:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    hs._padButton = button
    -- Tooltip mit dem aktuellen Stand (Tooltip-Pflicht: Titel/Erklärung als Sprachschlüssel hinterlegt).
    hs._settingTip = { titleKey = "hubsettings_pad_hotspot", textKey = "hubsettings_pad_hotspot_tt" }
    hs:SetScript("OnEnter", function(self2)
        local action = HubSettings:_PadActionFor(self2._padButton)
        UI.ShowFrameTooltip(self2, HubSettings.PadButtonName(self2._padButton),
            (action and T("hubsettings_pad_hotspot_action", "Aktion: %s", ActionLabel(HubSettings._padGame, action))
                or T("hubsettings_pad_hotspot_free", "Nicht belegt.")) .. "\n" .. T("hubsettings_pad_hotspot_tt",
                "Klicken, um eine Aktion zu wählen."))
    end)
    hs:SetScript("OnLeave", function() UI.HideFrameTooltip() end)
    hs:SetScript("OnClick", function(self2) HubSettings:_OpenPadMenu(self2, self2._padButton) end)
    self._padHotspots[button] = hs
    return hs
end

--- Bildgröße aus der verfügbaren Breite; setzt self._padImgBoxH (Höhe des Bildbereichs).
function HubSettings:_LayoutPadImage(innerW)
    local w = math.floor(math.min(math.max(innerW or 560, 300), IMG_MAX_W))
    local h = math.floor(w * IMG_H / IMG_W)
    self._padImgW, self._padImgH = w, h
    self._padImgBoxH = IMG_TOP + h + 8
    local tex = self._padImage
    tex:ClearAllPoints()
    tex:SetSize(w, h)
    tex:SetPoint("TOPLEFT", self._padImgHost, "TOPLEFT", math.floor(((innerW or w) - w) / 2), -IMG_TOP)
    self:_RefreshPadImage()
end

--- Bild und Flächen für Controller-Art und Spiel auffrischen.
function HubSettings:_RefreshPadImage()
    if not self._padImage or not self._padImgW then return end
    local style = HubSettings.PadStyle()
    self._padImage:SetTexture(IMAGE[style])
    local scale = self._padImgW / IMG_W
    local spots = HubSettings.PAD_HOTSPOTS[style]
    for button, hs in pairs(self._padHotspots) do
        if not spots[button] then hs:Hide() end
    end
    for button, spot in pairs(spots) do
        local hs = self:_PadHotspot(button)
        local bound = self:_PadActionFor(button) ~= nil
        local size = math.max(math.floor(spot[3] * 2 * scale + 0.5), 16)
        hs:ClearAllPoints()
        if CROSS_OPPOSITE[button] then
            local x0, x1, y0, y1 = HubSettings.PadCrossRect(button, size)
            local left = math.floor(spot[1] * scale - size / 2 + 0.5)
            local top = math.floor(spot[2] * scale - size / 2 + 0.5)
            hs:SetSize(x1 - x0, y1 - y0)
            hs:SetPoint("TOPLEFT", self._padImage, "TOPLEFT", left + x0, -(top + y0))
            hs._icon:SetSize(x1 - x0, y1 - y0)
            SetAtlasPart(hs._icon, HubSettings.PadAtlas(bound and button or CROSS_OPPOSITE[button], style),
                size, x0, x1, y0, y1)
        else
            hs:SetSize(size, size)
            hs:SetPoint("CENTER", self._padImage, "TOPLEFT", math.floor(spot[1] * scale + 0.5),
                -math.floor(spot[2] * scale + 0.5))
            local iconSize = math.floor(size * (spot[4] or 1) + 0.5)
            hs._icon:SetSize(iconSize, iconSize)
            SetAtlasSafe(hs._icon, HubSettings.PadAtlas(button, style))
            hs._icon:SetAlpha(bound and 1 or 0.45)
        end
        hs._bound = bound
        hs:Show()
    end
end

function HubSettings:_SetPadHint(text)
    if self._padHint then self._padHint:SetText(text or "") end
end

--- Zeile i (persistentes Skelett, wird bei Bedarf angelegt).
function HubSettings:_PadRow(i)
    local row = self._padRows[i]
    if row then return row end
    local list = self._padList
    row = {}
    local y = -(LIST_TOP + (i - 1) * ROW_H)
    row.label = list:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.label:SetPoint("TOPLEFT", list, "TOPLEFT", LIST_X, y - 6)
    row.label:SetWidth(150); row.label:SetJustifyH("LEFT")
    row.icon = list:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("TOPLEFT", list, "TOPLEFT", LIST_X + 156, y - 1)
    row.button = list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.button:SetPoint("TOPLEFT", list, "TOPLEFT", LIST_X + 184, y - 6)
    row.button:SetWidth(130); row.button:SetJustifyH("LEFT")
    row.bind = Kit.Button(list, "hubsettings_pad_bind", "Belegen", 90, 22, "hubsettings_pad_bind_tt")
    row.bind:SetPoint("TOPLEFT", list, "TOPLEFT", LIST_X + 320, y)
    row.unbind = Kit.Button(list, "hubsettings_pad_unbind", "Entfernen", 90, 22, "hubsettings_pad_unbind_tt")
    row.unbind:SetPoint("LEFT", row.bind, "RIGHT", 6, 0)
    row.bind:SetScript("OnClick", function() HubSettings:_StartPadCapture(row.actionId) end)
    row.unbind:SetScript("OnClick", function()
        HubSettings:_StopPadCapture()
        GI():Unbind(HubSettings._padGame, row.actionId)
        HubSettings:_RefreshGamepad()
    end)
    self._padRows[i] = row
    return row
end

local function ShowRow(row, on)
    for _, r in ipairs({ row.label, row.icon, row.button, row.bind, row.unbind }) do
        if on then r:Show() else r:Hide() end
    end
end

function HubSettings:_RefreshGamepad()
    if not self._padList then return end
    self._padEnabledCB:SetChecked(CS().GetFlag("padEnabled", true) ~= false)
    self._padStatus:SetText(StatusText())
    if self._padStyleDD.RefreshDisplay then self._padStyleDD.RefreshDisplay() end

    local games = PadGames()
    local opts = self._padGameOptions
    for i = #opts, 1, -1 do opts[i] = nil end
    local known = false
    for i, g in ipairs(games) do
        opts[i] = { key = g.id, label = g.label }
        if g.id == self._padGame then known = true end
    end
    if not known then self._padGame = games[1] and games[1].id or nil end
    if self._padGameDD.RefreshDisplay then self._padGameDD.RefreshDisplay() end

    local GR = ArcadiaNexus.GameRegistry
    local info = self._padGame and GR.GetById(self._padGame)
    local actions = info and info.input and info.input.actions or {}
    local eff = GI().Effective(self._padGame)
    local combat = InCombat()
    for i, action in ipairs(actions) do
        local row = self:_PadRow(i)
        row.actionId = action.id
        local button = eff[action.id]
        local capturing = self._padCapture and self._padCapture.actionId == action.id
        row.label:SetText(ActionLabel(self._padGame, action))
        SetAtlasSafe(row.icon, HubSettings.PadAtlas(button))
        row.button:SetText(capturing and ("|cffffd700" .. T("hubsettings_pad_press", "Taste drücken …") .. "|r")
            or HubSettings.PadButtonName(button))
        if combat then row.bind:Disable() else row.bind:Enable() end
        if button then row.unbind:Enable() else row.unbind:Disable() end
        ShowRow(row, true)
    end
    for i = #actions + 1, #self._padRows do ShowRow(self._padRows[i], false) end

    self._padHint:ClearAllPoints()
    self._padHint:SetPoint("TOPLEFT", self._padList, "TOPLEFT", LIST_X, -(LIST_TOP + #actions * ROW_H + 6))
    self._padHint:SetPoint("RIGHT", self._padList, "RIGHT", 0, 0)
    if #games == 0 then self:_SetPadHint(T("hubsettings_pad_no_games", "Noch kein Spiel unterstützt das Gamepad.")) end
    if combat then self:_SetPadHint(T("hubsettings_pad_combat", "Belegen ist im Kampf nicht möglich.")) end
    self._padListH = LIST_TOP + #actions * ROW_H + 40
    self:_RefreshPadImage()
    if self._padPage then self._padPage:Relayout() end
end

-- ── Belegen: nächster Tastendruck am Controller ──────────────

function HubSettings:_EnsurePadCaptureFrame()
    if self._padCaptureFrame then return self._padCaptureFrame end
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:Hide()
    f:SetScript("OnGamePadButtonDown", function(_, button)
        if GI().IsEmulated(button) then return end
        HubSettings:_FinishPadCapture(button)
    end)
    f:SetScript("OnKeyDown", function(_, key)
        if key == "ESCAPE" then HubSettings:_StopPadCapture(); HubSettings:_RefreshGamepad(); return end
        local button = GI().ModifierButton(key)
        if button then HubSettings:_FinishPadCapture(button) end
    end)
    -- Einmalig außerhalb des Kampfes: Eingaben empfangen (nur solange sichtbar).
    f:EnableGamePadButton(true)
    f:EnableKeyboard(true)
    self._padCaptureFrame = f
    return f
end

function HubSettings:_StartPadCapture(actionId)
    if InCombat() then
        self:_SetPadHint(T("hubsettings_pad_combat", "Belegen ist im Kampf nicht möglich."))
        return
    end
    local f = self:_EnsurePadCaptureFrame()
    -- Bei jedem Öffnen: Der Kampfwächter schaltet den Rahmen bei Kampfbeginn auf Weitergabe (Audit 1.3.0, N-024).
    UI.SetKeyPropagation(f, false)
    f:Show()
    self._padCapture = { actionId = actionId }
    self:_SetPadHint(T("hubsettings_pad_capture_hint", "Jetzt die gewünschte Taste am Controller drücken. ESC bricht ab."))
    self:_RefreshGamepad()
end

function HubSettings:_StopPadCapture()
    if self._padCaptureFrame then self._padCaptureFrame:Hide() end
    self._padCapture = nil
end

--- Kampfbeginn bricht das Belegen ab, sonst bliebe die Tastatur gesperrt; Kampfende gibt die Knöpfe wieder frei.
function HubSettings:_OnPadCombat(on)
    inCombat = on
    self:_StopPadCapture()
    if not (self._padList and self._padList:IsVisible()) then return end
    if not on then self:_SetPadHint("") end
    self:_RefreshGamepad()
end

function HubSettings:_FinishPadCapture(button)
    local cap = self._padCapture
    self:_StopPadCapture()
    if not cap or not self._padGame then return end
    local before = GI().Effective(self._padGame)
    GI():Assign(self._padGame, cap.actionId, button)
    local swapped
    for id, b in pairs(before) do
        if id ~= cap.actionId and b == button then swapped = id end
    end
    if swapped then
        local info = ArcadiaNexus.GameRegistry.GetById(self._padGame)
        local label = swapped
        for _, a in ipairs(info and info.input and info.input.actions or {}) do
            if a.id == swapped then label = ActionLabel(self._padGame, a) end
        end
        self:_SetPadHint(T("hubsettings_pad_swapped", "%s belegt. Die Taste war vorher bei „%s“ – getauscht.",
            HubSettings.PadButtonName(button), label))
    else
        self:_SetPadHint(T("hubsettings_pad_assigned", "%s belegt.", HubSettings.PadButtonName(button)))
    end
    self:_RefreshGamepad()
end

ArcadiaNexus.RegisterHubSettingsTab({
    id            = "GAMEPAD",
    labelKey      = "hubsettings_tab_gamepad",
    tooltipKey    = "hubsettings_tab_gamepad_tt",
    labelFallback = "Steuerung",
    order         = 18,   -- Steuerung vor Spiele (PLAN_SETTINGSPANEL 3.1)
    group         = "arcadia",
    buildContent  = function(parent)
        HubSettings:_BuildTabGamepad(parent)
        parent:HookScript("OnHide", function() HubSettings:_StopPadCapture() end)
        local watch = CreateFrame("Frame")
        watch:RegisterEvent("PLAYER_REGEN_DISABLED")
        watch:RegisterEvent("PLAYER_REGEN_ENABLED")
        watch:SetScript("OnEvent", function(_, event) HubSettings:_OnPadCombat(event == "PLAYER_REGEN_DISABLED") end)
        HubSettings._padCombatWatch = watch
    end,
    refreshLayout = function(hs, pw)
        if hs._padPage then hs._padPage:Finish(pw) end
    end,
    defaults      = function() HubSettings:_DefaultsGamepad() end,
    onSelect = function(hs)
        hs:_SetPadHint("")
        hs:_RefreshGamepad()
    end,
})

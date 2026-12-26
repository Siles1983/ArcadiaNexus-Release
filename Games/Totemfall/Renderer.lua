local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/Totemfall/Renderer.lua
-- Startbild → Slot-Menü → Kampagnenkarte → Partie. Alles im Feld ist gemalt. Liest den Spielstand und ruft Befehle auf; Regeln stehen in Logic.lua.

local A = ArcadiaNexus
local UI = A.UI
local GAME_ID = "TOTEMFALL"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ICON = "Interface\\Icons\\"
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\Totemfall\\assets\\"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local R = {}
A.TF_Renderer = R

local CFG = {
    view_x = 20, view_y = 36,              -- Spielfeld 14 × 10 Felder zu 40 px = 560 × 400
    bar_y = 442, bar_h = 46, card_w = 84, gap = 4, wave_w = 116,
    panel_w = 236, panel_h = 116,
    frame_w = 620, frame_h = 514,          -- Rahmen um das ganze Fenster, Öffnung = Spielfeld
    bar_frame_w = 190, bar_frame_h = 30,   -- Fassung der Aufladung, Öffnung 170 × 18
    logo = 264, logo_y = 44, hint_y = -118,          -- Startbild
    bolt_life = 0.22, pulse_life = 0.4, blast_life = 0.6, text_life = 0.9,
    bolt = 24, bolt_big = 30, shot = 26, stun_w = 44, stun_h = 22,
    fx_scale = 256 / 240,                  -- Ringe und Explosionen: der Kreis von 120 px im 256er-Bild ist die Reichweite
    -- Gemalte Bilder: 256 px mit Fußpunkt (128, 228). totem_size = Anzeigegröße (Gegner: ENEMY), *_foot = Fußpunkt unter der Feldmitte
    totem_size = 76, totem_foot = 13, enemy_foot = 13, foot_share = 100 / 256,
    shake_life = 0.28, shake_max = 6,
}
R.CFG = CFG

local TOTEM = {
    water = { color = { 0.30, 0.65, 1 } },
    air = { color = { 0.80, 0.85, 1 } },
    fire = { color = { 1, 0.45, 0.15 } },
    earth = { color = { 0.70, 0.55, 0.30 } },
}
-- Anzeigegröße und Höhe der Figur im 256er-Bild (für den Lebensbalken)
local ENEMY = {
    void = { 56, 185 }, imp = { 44, 190 }, guard = { 64, 192 }, infernal = { 64, 190 }, hunter = { 56, 150 }, warlock = { 56, 195 },
    boss = { 92, 210 }, pit = { 104, 200 },
}
local STATE = { none = { 0.10, 0.10, 0.12 }, wet = { 0.30, 0.65, 1 }, burn = { 1, 0.45, 0.10 }, stun = { 1, 0.90, 0.30 },
    channel = { 0.80, 0.25, 1 } }
-- Riss als Ring am Boden, auf der letzten Karte das Dunkle Portal. size = Anzeigegröße, y = Bildmitte über der Feldmitte,
-- open = Mitte der Öffnung über der Bildmitte (dort sitzt die Energie)
local RIFT = { file = "tf_rift", size = 72, y = 0, open = 0 }
local PORTAL = { file = "tf_portal", size = 96, y = 96 * CFG.foot_share - CFG.enemy_foot, open = -96 * 22 / 256 }
local GOLD, RED, GREY = { 1, 0.82, 0 }, { 1, 0.30, 0.25 }, { 0.55, 0.55, 0.55 }

local function Loc() return A.GetLocaleTable(GAME_ID) end
local function E() return A.TF_Engine end
local function Lg() return A.TF_Logic end
local function Game() return E().state == "RUN" and E().game or nil end

local function Tex(parent, layer, sub, c, a)
    local t = parent:CreateTexture(nil, layer, nil, sub or 0)
    t:SetTexture(WHITE)
    if c then t:SetVertexColor(c[1], c[2], c[3], a or 1) end
    return t
end

--- Runde Fläche oder rundes Symbol.
local function Disc(parent, layer, sub, c, a)
    local t = Tex(parent, layer, sub, c, a)
    local m = parent:CreateMaskTexture()
    m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(t)
    t:AddMaskTexture(m)
    return t
end

--- Gemaltes Bild.
local function Image(parent, sub)
    return parent:CreateTexture(nil, "ARTWORK", nil, sub)
end

local function TotemFile(kind, level) return "tf_totem_" .. kind .. "_" .. level end
local function SetImage(t, file)                            -- nur bei echtem Wechsel, die Aufrufer laufen in jedem Bild
    if t.image == file then return end
    t.image = file
    t:SetTexture(ASSET .. file, "CLAMP", "CLAMP", "TRILINEAR")
end

--- Tiefe nach Feldreihe: Was weiter unten steht, verdeckt, was dahinter steht. Gilt für Totems und Gegner gemeinsam.
local function SetRow(s, y)
    local sub = math.max(1, math.min(10, math.floor(y / 40) + 1)) - 4
    if s.sub == sub then return end
    s.sub = sub
    s.image:SetDrawLayer("ARTWORK", sub)
    if s.state then s.state:SetDrawLayer("ARTWORK", sub + 1) end
end

local function Text(parent, size, gold)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetFont("Fonts\\FRIZQT__.TTF", size, "OUTLINE")
    if gold then fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
    return fs
end

-- ── Aufbau ───────────────────────────────────────────────────
function R:Init()
    if self.frame then return end
    local panel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not panel then return end
    local viewport = UI.CreateGameViewport(panel, { outerName = "ArcadiaNexus_TF_Container", designW = 600, designH = 498 })
    self.frame, self.canvas = viewport.outer, viewport.canvas
    self.frame:Hide()
    A._tfContainer = self.frame
    self.frame:SetScript("OnHide", function()
        if E().state == "MAP" then E():SaveAndPause() end           -- die Karte hat keine Sitzung
        local result = A.GameSession:HandleRendererHide(GAME_ID, E(), function(Eng) return Eng:SaveAndPause() end)
        if E().state == "IDLE" then R:EnterIdle() end
        return result
    end)
    Tex(self.canvas, "BACKGROUND", 0, { 0.05, 0.05, 0.06 }):SetAllPoints()
    self.pulses, self.blasts, self.bolts, self.texts = {}, {}, {}, {}

    self:_BuildView()
    self:_BuildHud()
    self:_BuildBar()
    self:_BuildPanel()
    self:_BuildMenus()

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local function Button(seg, label, w, fn)
        local b = UI.CreateArcadiaButton(bar.frame, label, w, 32)
        b:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[seg], bar.y.button)
        b:SetScript("OnClick", fn)
        return b
    end
    self.speedBtn = Button(1, string.format(Loc().btn_speed, E().speed), 120, function() R:CycleSpeed() end)
    self.mainBtn = Button(2, Loc().btn_start, 160, function() R:OnMainButton() end)
    self.restartBtn = Button(3, Loc().btn_restart, 120, function() R:AskRestart() end)
    self:_BuildKeys()
    self:EnterIdle()
end

function R:_BuildView()
    local L = Lg()
    local v = CreateFrame("Button", nil, self.canvas)
    v:SetPoint("TOPLEFT", self.canvas, "TOPLEFT", CFG.view_x, -CFG.view_y)     -- wird beim Wackeln kurz verschoben
    v:SetSize(L.COLS * L.CELL, L.ROWS * L.CELL)
    v:SetClipsChildren(true)
    v:SetScript("OnMouseDown", function(_, button) R:OnClick(button) end)
    self.view = v
    self.mapImage = v:CreateTexture(nil, "BACKGROUND")       -- quadratische Datei, hier wieder auf 7:5 gezogen
    self.mapImage:SetAllPoints()

    local function Layer(level)
        local f = CreateFrame("Frame", nil, v)
        f:SetAllPoints()
        f:SetFrameLevel(v:GetFrameLevel() + level)
        return f
    end
    self.grid, self.ground, self.units, self.fx, self.front = Layer(1), Layer(2), Layer(3), Layer(4), Layer(6)

    -- Riss: feste Fassung, die Energie darin wächst mit der Aufladung. Bild und Lage setzt SetField.
    self.rift = { frame = Image(self.ground, 1), energy = Image(self.ground, 2) }

    -- Felder ohne Weg, sichtbar nur beim Bauen
    self.grid:Hide()
    self.tiles = {}
    for c = 1, L.COLS do
        for r = 1, L.ROWS do
            local t = Tex(self.grid, "BACKGROUND", 0, { 1, 1, 1 }, 0.07)
            t:SetSize(L.CELL - 2, L.CELL - 2)
            t:SetPoint("TOPLEFT", v, "TOPLEFT", (c - 1) * L.CELL + 1, -(r - 1) * L.CELL - 1)
            self.tiles[#self.tiles + 1] = { t = t, c = c, r = r }
        end
    end

    self.arrows = {}                       -- Eingänge der nächsten Welle
    for lane = 1, 3 do self.arrows[lane] = Text(self.front, 26, true) end

    self.range = Disc(self.ground, "ARTWORK", 3, { 1, 1, 1 }, 0.14)
    self.cell = Tex(self.ground, "ARTWORK", 4, { 1, 1, 1 }, 0.35)
    self.cell:SetSize(L.CELL - 2, L.CELL - 2)
    self.ghost = Image(self.ground, 6)
    self.ghost:SetSize(CFG.totem_size, CFG.totem_size)
    self.ghost:SetAlpha(0.7)

    self.info = Text(self.front, 13)
    self.info:SetPoint("TOP", v, "TOP", 0, -10)
    self.info:SetWidth(540)
    self.warn = Text(self.front, 15)
    self.warn:SetTextColor(RED[1], RED[2], RED[3])
    self.totems, self.enemies, self.shots = {}, {}, {}
    self.face = setmetatable({}, { __mode = "k" })         -- Gegner → schaut nach links

    local o = Layer(14)
    Tex(o, "BACKGROUND", 0, { 0, 0, 0 }, 0.62):SetAllPoints()
    o.logo = Image(o, 0)
    SetImage(o.logo, "tf_logo")
    o.logo:SetSize(CFG.logo, CFG.logo)
    o.logo:SetPoint("CENTER", o, "CENTER", 0, CFG.logo_y)
    o.text = Text(o, 14)
    o.text:SetPoint("CENTER", o, "CENTER", 0, CFG.hint_y)
    o.text:SetWidth(520)
    self.overlay = o

    -- Rahmen über dem Feld, damit beim Wackeln nichts auf ihn rutscht; Anzeigen und Leiste liegen darüber
    local border = CreateFrame("Frame", nil, self.canvas)
    border:SetAllPoints()
    border:SetFrameLevel(v:GetFrameLevel() + 15)
    self.border = Image(border, 0)
    SetImage(self.border, "tf_frame")
    self.border:SetSize(CFG.frame_w, CFG.frame_h)
    self.border:SetPoint("CENTER", self.canvas, "CENTER", 0, 0)
end

--- Feld des Levels einrichten: Karte, Riss, Pfeile an den Eingängen, freigegebene Totems.
function R:SetField(g)
    local L, map, v = Lg(), g.map, self.view
    if self.map ~= map then
        self.map = map
        SetImage(self.mapImage, "tf_map_" .. map.id)
        for _, tile in ipairs(self.tiles) do tile.t:SetShown(not L.IsPath(map, tile.c, tile.r)) end
        local px, py = L.Center(map.rift.c, map.rift.r)
        local look, rift = map.id == "blasted" and PORTAL or RIFT, self.rift
        rift.size = look.size
        SetImage(rift.frame, look.file .. "_frame")
        SetImage(rift.energy, look.file .. "_energy")
        rift.frame:SetSize(look.size, look.size)
        rift.frame:SetPoint("CENTER", v, "TOPLEFT", px, -py + look.y)
        rift.energy:SetPoint("CENTER", v, "TOPLEFT", px, -py + look.y + look.open)
        local w, h = L.COLS * L.CELL, L.ROWS * L.CELL
        for lane, arrow in ipairs(self.arrows) do
            arrow:Hide()
            if map.routes[lane] then
                local x, y = L.At(map, lane, 0)
                arrow:ClearAllPoints()
                arrow:SetPoint("CENTER", v, "TOPLEFT", math.max(16, math.min(w - 16, x)), -math.max(48, math.min(h - 16, y)))       -- oben unter der Infozeile
                arrow:SetText(x < 0 and "»" or x > w and "«" or y < 0 and "v" or "^")
            end
        end
    end
    for kind, b in pairs(self.cards) do b.allowed = L.Allowed(g, kind) end
end

function R:_BuildHud()
    local f = CreateFrame("Frame", nil, self.canvas)      -- Anzeigen und Leiste, nur während einer Partie sichtbar
    f:SetAllPoints()
    f:SetFrameLevel(self.view:GetFrameLevel() + 16)
    self.hud = f
    self.hudMana = Text(f, 18)
    self.hudMana:SetTextColor(0.45, 0.75, 1)
    self.hudMana:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -10)
    self.hudWave = Text(f, 16, true)
    self.hudWave:SetPoint("TOP", f, "TOP", 0, -11)
    local b = CreateFrame("Frame", nil, f)
    b:SetSize(170, 18)
    b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -20, -10)
    Tex(b, "BACKGROUND", 0, { 0.14, 0.14, 0.17 }):SetAllPoints()
    b.fill = Tex(b, "ARTWORK", 0, { 0.35, 0.85, 0.25 })
    b.fill:SetPoint("LEFT")
    b.fill:SetHeight(18)
    b.frame = Image(b, 5)
    SetImage(b.frame, "tf_bar_frame")
    b.frame:SetSize(CFG.bar_frame_w, CFG.bar_frame_h)
    b.frame:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.text = Text(b, 12)
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
    self.portal = b
end

local function Tip(frame, title, body)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title, 1, 0.82, 0)
        GameTooltip:AddLine(body, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

--- Leiste unter dem Feld: vier Totems, Kettenblitz, Welle rufen.
function R:_BuildBar()
    local L, loc, x = Lg(), Loc(), CFG.view_x
    local function Card(w, file, key, name, fn)
        local b = CreateFrame("Button", nil, self.hud)
        b:SetSize(w, CFG.bar_h)
        b:SetPoint("TOPLEFT", self.hud, "TOPLEFT", x, -CFG.bar_y)
        x = x + w + CFG.gap
        local plate = b:CreateTexture(nil, "BACKGROUND")
        SetImage(plate, file)
        plate:SetAllPoints()
        if key then
            b.edge = Image(b, 2)                             -- leuchtende Kante: gewählt oder bereit
            SetImage(b.edge, "tf_card_edge")
            b.edge:SetAllPoints()
            b.icon = Image(b, 0)
            b.icon:SetSize(30, 30)
            b.icon:SetPoint("LEFT", b, "LEFT", 6, 0)
            b.key = Text(b, 11)
            b.key:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 2, -3)
            b.key:SetText(key)
        end
        b.name = Text(b, 11)
        b.name:SetText(name)
        b.value = Text(b, 13, true)
        b:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then fn() end end)
        return b
    end
    self.cards = {}
    for i, kind in ipairs(L.KINDS) do
        local b = Card(CFG.card_w, "tf_card", tostring(i), loc["totem_" .. kind], function() R:Choose(kind) end)
        SetImage(b.icon, TotemFile(kind, 1))
        b.icon:SetTexCoord(58 / 256, 198 / 256, 100 / 256, 240 / 256)              -- nur die Figur der ersten Stufe
        b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 4, 0)
        b.value:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 4, 0)
        Tip(b, loc["totem_" .. kind], loc["tip_" .. kind])
        self.cards[kind] = b
    end
    local c = Card(CFG.card_w, "tf_card", "Q", "", function() R:Aim() end)
    c.icon:SetTexture(ICON .. "Spell_Nature_ChainLightning")
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.value:SetPoint("LEFT", c.icon, "RIGHT", 6, 0)
    Tip(c, loc.cast, loc.tip_cast)
    self.castCard = c
    local w = Card(CFG.wave_w, "tf_card_wave", nil, "", function() R:CallWave() end)
    w.name:SetPoint("CENTER", w, "CENTER", 0, 0)
    self.waveCard = w
end

--- Fenster des gewählten Totems: Werte jetzt und nach dem Ausbau.
function R:_BuildPanel()
    local p = CreateFrame("Frame", nil, self.view)
    p:SetSize(CFG.panel_w, CFG.panel_h)
    p:SetFrameLevel(self.view:GetFrameLevel() + 8)
    p:EnableMouse(true)
    Tex(p, "BACKGROUND", 0, GOLD, 0.8):SetAllPoints()
    local bg = Tex(p, "BACKGROUND", 1, { 0.07, 0.07, 0.09 })
    bg:SetPoint("TOPLEFT", p, "TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -1, 1)
    p.title = Text(p, 13, true)
    p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 8, -8)
    p.stats = Text(p, 11)
    p.stats:SetPoint("TOPLEFT", p, "TOPLEFT", 8, -27)
    p.stats:SetJustifyH("LEFT")
    p.up = UI.CreateArcadiaButton(p, "", 112, 24)
    p.up:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 5, 6)
    p.up:SetScript("OnClick", function() R:Upgrade() end)
    p.sell = UI.CreateArcadiaButton(p, "", 108, 24)
    p.sell:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -5, 6)
    p.sell:SetScript("OnClick", function() R:Sell() end)
    p:Hide()
    self.panel = p
end

--- Slot-Menü und Kampagnenkarte.
function R:_BuildMenus()
    local loc, D = Loc(), A.TF_Levels
    self.slotMenu = UI.CreateSaveSlotMenu({
        parent = self.canvas, maxSlots = A.TF_Settings.MAX_SLOTS, L = loc,
        loadSlot = function(slot) return A.TF_Settings:LoadSlot(slot) end,
        deleteSlot = function(slot) A.TF_Settings:DeleteSlot(slot) end,
        canContinue = function(save) return E():CanContinueSave(save) end,
        formatInfo = function(save)
            if not E():CanContinueSave(save) then return Loc().slot_invalid end
            return string.format(Loc().slot_campaign, save.campaign.currentLevel, A.CampaignProgress.TotalStars(save.campaign), D.COUNT * 3)
        end,
        isPaused = function(save) return save.run ~= nil end,
        onNewGame = function(slot) E():OpenMap(slot, "new") end,
        onContinue = function(slot) E():OpenMap(slot, "continue") end,
    })
    self.campaignMap = UI.CreateCampaignMap({
        parent = self.canvas, pageSize = D.PER_CHAPTER,
        getView = function() return R:_MapView() end,
        getPage = function(page)
            R:_ShowGround((page - 1) * D.PER_CHAPTER + 1)
            local own = A.TF_CampaignMap.GetPage(page)
            return { title = string.format(Loc().map_chapter, page, Loc()["chapter_" .. page]), texture = own.texture, nodes = own.nodes }
        end,
        onSelect = function(level) R:OnLevel(level) end,
        onAction = function() R:CloseMap() end,
    })
end

function R:_MapView()
    local loc, save, D = Loc(), E().save, A.TF_Levels
    if not save then return {} end
    return {
        levelCount = D.COUNT, currentLevel = save.campaign.currentLevel, actionLabel = loc.btn_back,
        subtitle = string.format(loc.map_stars, A.CampaignProgress.TotalStars(save.campaign), D.COUNT * 3),
        getLevel = function(level)
            local lines = { loc["hint_" .. level], string.format(loc.map_waves, #D.LEVELS[level].waves), string.format(loc.map_goal, 10, 40) }
            local best, run = save.best[level], save.run and save.run.level == level and save.run
            if best then lines[#lines + 1] = string.format(loc.map_best, best) end
            if run then lines[#lines + 1] = "|cff44ff44" .. string.format(loc.map_running, run.wave) .. "|r" end
            return { unlocked = E():IsUnlocked(level), stars = A.CampaignProgress.GetStars(save.campaign, level), special = run and true or nil,
                tooltipTitle = string.format(loc.title_level, level, loc["level_" .. level]), tooltipText = table.concat(lines, "\n") }
        end,
    }
end

--- Rückfrage mit zwei Antworten; solange sie offen ist, steht das Spiel (Engine:_Tick).
function R:_Ask(title, body, yes, onYes, no, onNo)
    local function Answer(fn)
        return function()
            UI.HideChoicePopup(R.canvas)
            if fn then fn() end
        end
    end
    UI.ShowChoicePopup({ parent = self.canvas, title = title, body = body, width = 340, height = 196,
        buttons = { { label = yes, onClick = Answer(onYes) }, { label = no, onClick = Answer(onNo) } } })
end

--- Level auf der Karte gewählt; liegt eine unterbrochene Partie im Slot, wird gefragt.
function R:OnLevel(level)
    local loc, run = Loc(), E().save and E().save.run
    local ok, why = E():SelectLevel(level)
    if ok or not run then return end
    if why == "resume" then
        self:_Ask(string.format(loc.ask_resume_title, level), string.format(loc.ask_resume_body, run.wave, #A.TF_Levels.LEVELS[level].waves),
            loc.btn_resume, function() E():SelectLevel(level, "resume") end, loc.btn_restart, function() E():SelectLevel(level, "new") end)
    elseif why == "discard" then
        self:_Ask(loc.ask_other_title, string.format(loc.ask_other_body, run.level, run.wave),
            loc.btn_discard, function() E():SelectLevel(level, "new") end, loc.btn_cancel)
    end
end

function R:AskRestart()
    local loc = Loc()
    if not Game() then return end
    self:_Ask(loc.ask_restart_title, loc.ask_restart_body, loc.btn_restart, function() E():Restart() end, loc.btn_cancel)
end

function R:AskPause()
    local loc = Loc()
    if not Game() then return end
    self:_Ask(loc.ask_pause_title, loc.ask_pause_body, loc.btn_resume, nil, loc.btn_map, function() E():BackToMap() end)
end

--- Mittlerer Knopf: Starten, Zurück oder Zur Karte, je nach Ansicht.
function R:OnMainButton()
    if E().state == "MAP" then self:CloseMap()
    elseif E().state ~= "IDLE" then E():BackToMap()
    elseif self.slotMenu:IsShown() then self:EnterIdle()
    else self:ShowSlots() end
end

-- ── Eingabe ──────────────────────────────────────────────────
--- Mausposition im Spielfeld in px, nil außerhalb. Mit dem Gamepad die Mitte des gewählten Felds.
function R:Cursor()
    if self.pad then return Lg().Center(self.pad.c, self.pad.r) end
    local v = self.view
    local left, top, scale = v:GetLeft(), v:GetTop(), v:GetEffectiveScale()
    if not left or not top then return nil end
    local x, y = GetCursorPosition()
    x, y = x / scale - left, top - y / scale
    if x < 0 or y < 0 or x >= Lg().COLS * Lg().CELL or y >= Lg().ROWS * Lg().CELL then return nil end
    return x, y
end

function R:_Warn(key, x, y)
    self.warn:SetText(Loc()[key])
    self.warn:ClearAllPoints()
    self.warn:SetPoint("BOTTOM", self.view, "TOPLEFT", math.max(80, math.min(480, x or 280)), -math.max(40, y or 200) + 18)
    self.warnLeft = 1.2
end

--- Totem zum Bauen wählen; noch einmal dieselbe Wahl legt es wieder weg.
function R:Choose(kind)
    local g = Game()
    if not g then return end
    if not Lg().Allowed(g, kind) then self:_Warn("err_totem") return end
    self.choice, self.aim = self.choice ~= kind and kind or nil, false
    self:Select(nil)
end

function R:Aim()
    local g = Game()
    if not g or g.cast > 0 then return end
    self.aim, self.choice = not self.aim, nil
    self:Select(nil)
end

function R:Cast(x, y)
    local g = Game()
    if not g or g.cast > 0 or not x then return end
    if Lg().Cast(g, x, y) then self.aim = false else self:_Warn("err_target", x, y) end
end

function R:CallWave()
    if Game() then E():CallWave() end
end

function R:Select(t)
    self.selected = t
    self:_RefreshPanel()
end

function R:Upgrade()
    local g, t = Game(), self.selected
    if not g or not t or not Lg().UpgradeCost(t) then return end
    if not Lg().Upgrade(g, t) then self:_Warn("err_mana", t.x, t.y) end
    self:_RefreshPanel()
end

function R:Sell()
    local g = Game()
    if g and self.selected then Lg().Sell(g, self.selected) end
    self:Select(nil)
end

function R:OnClick(button)
    local g, L = Game(), Lg()
    if not g then return end
    if button == "RightButton" then
        self.choice, self.aim = nil, false
        self:Select(nil)
        return
    end
    local x, y = self:Cursor()
    if button ~= "LeftButton" or not x then return end
    if self.aim then return self:Cast(x, y) end
    local c, r = L.CellAt(x, y)
    local t = L.TotemAt(g, c, r)
    if t then
        self.choice = nil
        self:Select(self.selected ~= t and t or nil)
    elseif self.choice then
        local kind = self.choice
        if not L.CanPlace(g, c, r) then self:_Warn("err_place", x, y)
        elseif not L.Place(g, kind, c, r) then self:_Warn("err_mana", x, y)
        elseif not L.CanPay(g, L.TOTEM[kind][1].cost) then self.choice = nil end
    else
        self:Select(nil)
    end
end

local KEYS = {
    ["1"] = function() R:Choose("water") end, ["2"] = function() R:Choose("air") end,
    ["3"] = function() R:Choose("fire") end, ["4"] = function() R:Choose("earth") end,
    Q = function() R:Cast(R:Cursor()) end, R = function() R:Upgrade() end, SPACE = function() R:CallWave() end,
}

function R:_BuildKeys()
    local f = self.frame
    f:EnableKeyboard(true)
    UI.SetKeyPropagation(f, true)   -- gleich beim Kampfwächter anmelden (N-041)
    f:SetScript("OnKeyDown", function(frame, key)
        local Eng = E()
        local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        local mine = KEYS[key] and Eng.state == "RUN" and A.GameSession:IsSession(Eng, Eng._sessionId)
            and not focus and not UI.IsInputOverlayOpen()
        UI.SetKeyPropagation(frame, not mine)
        if mine then KEYS[key]() end
    end)
end

-- Gamepad: Steuerkreuz wählt ein Feld, die Maus hebt die Wahl wieder auf.
local PAD_MOVE = { UP = { 0, -1 }, DOWN = { 0, 1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }

function R:_PadMove(dx, dy)
    local L, p = Lg(), self.pad
    if not p then
        local x, y = self:Cursor()
        local c, r = 7, 5
        if x then c, r = L.CellAt(x, y) end
        self.pad, self.padMouse = { c = c, r = r }, { GetCursorPosition() }
        return
    end
    p.c, p.r = math.max(1, math.min(L.COLS, p.c + dx)), math.max(1, math.min(L.ROWS, p.r + dy))
    if self.selected then self:Select(nil) end
end

--- Nächstes oder voriges freigegebenes Totem in die Hand nehmen.
function R:_PadTotem(step)
    local g, kinds = Game(), Lg().KINDS
    local at = step > 0 and 0 or #kinds + 1
    for i, kind in ipairs(kinds) do if kind == self.choice then at = i end end
    for i = 1, #kinds do
        local kind = kinds[(at + step * i - 1) % #kinds + 1]
        if Lg().Allowed(g, kind) then
            if kind ~= self.choice then self:Choose(kind) end
            return
        end
    end
end

--- Kettenblitz am gewählten Feld, sonst auf den vordersten Gegner.
function R:_PadCast(g)
    local L = Lg()
    if g.cast > 0 then return end
    local x, y = self:Cursor()
    if self.pad and L.Cast(g, x, y) then return end
    local e = L.Lead(g)
    if e then L.Cast(g, e.x, e.y) else self:_Warn("err_target", x, y) end
end

local PAD = {
    ENTER = function(g)
        if not R.pad then return R:_PadMove(0, 0) end
        if R.selected and Lg().TotemAt(g, R.pad.c, R.pad.r) == R.selected then R:Upgrade() else R:OnClick("LeftButton") end
    end,
    ESCAPE = function() R:OnClick("RightButton") end,
    PAGEUP = function() R:_PadTotem(-1) end, PAGEDOWN = function() R:_PadTotem(1) end,
    Q = function(g) R:_PadCast(g) end, SPACE = function() R:CallWave() end,
    DELETE = function() R:Sell() end, T = function() R:CycleSpeed() end, P = function() R:AskPause() end,
}

function R:PadInput(key, down)
    local g = Game()
    if not down or not g then return end
    if PAD_MOVE[key] then self:_PadMove(PAD_MOVE[key][1], PAD_MOVE[key][2]) elseif PAD[key] then PAD[key](g) end
end

function R:CycleSpeed() self.speedBtn:SetLabel(string.format(Loc().btn_speed, E():CycleSpeed())) end

-- ── Ansichten ────────────────────────────────────────────────
--- Abgedunkeltes Feld; mit Text ist es das Startbild samt Logo.
function R:_Overlay(text)
    self.overlay.logo:SetShown(text ~= nil)
    self.overlay.text:SetText(text or "")
    self.overlay:Show()
end

function R:_Reset()
    self.choice, self.aim, self.anim, self.warnLeft, self.chainText, self.shake = nil, false, 0, 0, 0, 0
    self.step, self.stepUntil, self.pad = 1, 0, nil
    self:Select(nil)
    self:_PlaceView(0, 0)
    self.warn:SetText("")
    for _, part in ipairs({ self.grid, self.ghost, self.cell, self.range }) do part:Hide() end
    for _, list in ipairs({ self.pulses, self.blasts, self.bolts, self.texts }) do
        for _, f in ipairs(list) do f.left = 0 f.obj:Hide() end
    end
end

--- Leeres Feld eines Levels als Hintergrund für Startbild und Karte.
function R:_ShowGround(level)
    local g = Lg().New(level)
    self:SetField(g)
    self:Tick(g, 1, 0)
    self.info:SetText("")
    for _, arrow in ipairs(self.arrows) do arrow:Hide() end
end

--- Beschriftung und Sichtbarkeit der Steuerleiste, Anzeigen nur während einer Partie.
function R:_Controls()
    local loc, state = Loc(), E().state
    local play = state == "RUN" or state == "RESULT"
    self.hud:SetShown(play)
    self.speedBtn:SetShown(play)
    self.restartBtn:SetShown(state == "RUN")
    self.speedBtn:SetLabel(string.format(loc.btn_speed, E().speed))
    self.mainBtn:SetLabel(play and loc.btn_map or (state == "MAP" or self.slotMenu:IsShown()) and loc.btn_back or loc.btn_start)
end

function R:_CloseDialogs()
    UI.HideChoicePopup(self.canvas)
    UI.HideArcadeResult(self.canvas)
    self.slotMenu:Hide()
    self.campaignMap:Hide()
end

function R:EnterIdle()
    if not self.frame then return end
    self:_CloseDialogs()
    self:_Reset()
    self:_ShowGround(1)
    self:_Overlay(Loc().hint_start)
    self:_Controls()
end

function R:ShowSlots()
    self:_Overlay()
    self.slotMenu:Show()
    self:_Controls()
end

--- Von der Engine: Karte des geöffneten Slots.
function R:ShowMap(focus)
    self:_CloseDialogs()
    self:_Reset()
    self:_Overlay()
    self.campaignMap:Show(focus)
    self:_Controls()
end

--- Von der Karte zurück zum Slot-Menü.
function R:CloseMap()
    if not E():CloseMap() then return end
    self:EnterIdle()
    self:ShowSlots()
end

function R:OnRunStarted(g)
    self:_CloseDialogs()
    self:_Reset()
    self:SetField(g)
    self.overlay:Hide()
    self:_Controls()
end

--- out: Was aus dem Ergebnis wurde (Engine:_Finish).
function R:OnFinished(g, out)
    local loc, won = Loc(), g.phase == "won"
    local sum, by = 0, { water = 0, air = 0, fire = 0, earth = 0 }
    for _, t in ipairs(g.totems) do by[t.kind], sum = by[t.kind] + t.damage, sum + t.damage end
    local function Share(kind) return sum > 0 and math.floor(by[kind] / sum * 100 + 0.5) or 0 end
    UI.HideChoicePopup(self.canvas)
    self:_Reset()
    self:_Controls()
    local lines = { won and string.format(loc.result_stars, Lg().Stars(g.portal), g.portal) or string.format(loc.result_rift, g.wave, #g.waves) }
    local function Add(text) lines[#lines + 1] = text end
    if won and g.portal == 0 then Add("|cff44ff44" .. loc.result_clean .. "|r") end
    if out.more and not out.unlocked then Add("|cff44ff44" .. loc.result_more .. "|r") end
    if out.unlocked then Add("|cff44ff44" .. string.format(loc.result_unlocked, out.unlocked) .. "|r") end
    Add(string.format(loc.result_time, g.kills, math.floor(g.t / 60), math.floor(g.t % 60)))
    Add(string.format(loc.result_combo, g.chains, g.eruptions, g.casts))
    if g.eruptions > 0 then Add(string.format(loc.result_boom, g.boom, g.reaction)) end
    Add(string.format(loc.result_share, Share("water"), Share("air"), Share("fire"), Share("earth")))
    if out.dev then Add(loc.result_dev) elseif out.short then Add(loc.result_short) elseif out.pending then Add(loc.result_pending) end
    local buttons = { { label = loc.btn_again, onClick = function() E():Restart() end }, { label = loc.btn_map, onClick = function() E():BackToMap() end } }
    if E():HasNext() then table.insert(buttons, 1, { label = loc.btn_next, width = 136, onClick = function() E():Next() end }) end
    local session = E()._sessionId
    UI.ShowArcadeResult(self.canvas, {
        gameId = GAME_ID, difficulty = "campaign", result = won and "WIN" or "LOSS", L = loc, title = won and loc.result_won or loc.result_lost,
        hideHighscore = true, xp = out.xp or 0, gold = out.gold or 0, lines = lines, buttons = buttons,
        isCurrent = function() return E().state == "RESULT" and E()._sessionId == session end,
    })
end

-- ── Effekte ──────────────────────────────────────────────────
--- Freies Element aus einem Vorrat, sonst ein neues.
local function Take(list, make, life)
    for _, f in ipairs(list) do
        if f.left <= 0 then f.left, f.life = life, life f.obj:Show() return f end
    end
    local f = { obj = make(), left = life, life = life }
    list[#list + 1] = f
    return f
end

--- Welle am Boden, wächst bis zur Reichweite r. Ohne Farbe bleibt das Bild, wie es gemalt ist.
function R:_Pulse(file, x, y, r, alpha, c)
    local f = Take(self.pulses, function() return R.ground:CreateTexture(nil, "OVERLAY") end, CFG.pulse_life)
    f.r, f.alpha = r, alpha
    SetImage(f.obj, file)
    f.obj:SetRotation((x * 0.37 + y * 0.61) % 6.28)          -- je Ort anders gedreht
    f.obj:SetVertexColor(c and c[1] or 1, c and c[2] or 1, c and c[3] or 1, 1)
    f.obj:SetPoint("CENTER", self.view, "TOPLEFT", x, -y)
end

--- Eruption in drei Bildern: Aufplatzen, Ausbruch, Rauch. Liegt über den Gegnern.
function R:_Blast(x, y, r)
    local f = Take(self.blasts, function() return Image(R.fx, 0) end, CFG.blast_life)
    f.r = r
    f.obj:SetRotation((x * 0.37 + y * 0.61) % 6.28)
    f.obj:SetPoint("CENTER", self.view, "TOPLEFT", x, -y)
end

local function DrawBlast(f, k)
    local t = 1 - k
    local phase = t < 0.15 and 1 or t < 0.5 and 2 or 3
    SetImage(f.obj, "tf_fx_eruption_" .. phase)
    local grow = phase == 1 and 0.8 + t * 1.3 or phase == 2 and 0.75 + 0.25 * math.sqrt((t - 0.15) / 0.35) or 1 + (t - 0.5) * 0.2
    local size = f.r * 2 * CFG.fx_scale * grow
    f.obj:SetSize(size, size)
    f.obj:SetAlpha(math.min(1, k * 2.2))
end

--- Ein Stück Blitz zwischen zwei Punkten.
function R:_Bolt(x1, y1, x2, y2, big)
    local f = Take(self.bolts, function() return Image(R.fx, 1) end, CFG.bolt_life)
    local dx, dy = x2 - x1, y2 - y1
    local len = math.max(1, math.sqrt(dx * dx + dy * dy))
    f.obj:SetVertexColor(big and 1 or 0.75, big and 0.95 or 0.88, big and 0.45 or 1, 1)
    f.obj:SetSize(len, math.min(big and CFG.bolt_big or CFG.bolt, 8 + len * 0.4))
    f.obj:SetRotation(-math.atan2(dy, dx))
    f.obj:SetPoint("CENTER", self.view, "TOPLEFT", (x1 + x2) / 2, -(y1 + y2) / 2)
end

local function DrawBolt(f, k)
    SetImage(f.obj, math.floor(k * 4) % 2 == 0 and "tf_fx_bolt_1" or "tf_fx_bolt_2")      -- flackert
    f.obj:SetAlpha(math.min(1, k * 1.5))
end

function R:_Float(text, x, y, c, size)
    local f = Take(self.texts, function() return Text(R.fx, 14) end, CFG.text_life)
    f.x, f.y = x, y
    f.obj:SetFont("Fonts\\FRIZQT__.TTF", size or 13, "OUTLINE")
    f.obj:SetText(text)
    f.obj:SetTextColor(c[1], c[2], c[3])
end

function R:_PlaceView(dx, dy)
    self.view:SetPoint("TOPLEFT", self.canvas, "TOPLEFT", CFG.view_x + dx, -CFG.view_y + dy)
end

--- Eruption: je weiter die Kettenreaktion, desto größer. Große Treffer lassen das Feld wackeln.
function R:_Eruption(e)
    local grow = 1 + math.min(4, e.step - 1) * 0.12
    self:_Blast(e.x, e.y, Lg().ERUPTION.radius * grow)
    if self.anim > self.stepUntil then self.step = 1 end                -- je Kette zählt der Text nur hoch
    self.stepUntil = self.anim + 0.4
    if e.step > self.step then
        self.step = e.step
        self:_Float(string.format(Loc().fx_reaction, e.step), e.x, e.y - 16 - e.step * 4, GOLD, math.min(22, 14 + e.step * 2))
    elseif e.step == 1 then self:_Float(Loc().fx_eruption, e.x, e.y - 16, STATE.burn, 15) end
    if Lg().IsBigEruption(e) and A.TF_Settings:Get("screenShake") then
        self.shake, self.shakeSize = CFG.shake_life, math.min(CFG.shake_max, math.max(e.step, e.hits * 0.6))
    end
end

function R:OnEvent(e)
    local loc = Loc()
    if e.kind == "bolt" then
        local p = e.path
        for i = 1, #p - 3, 2 do self:_Bolt(p[i], p[i + 1], p[i + 2], p[i + 3], e.big) end
        if #p >= 8 and not e.big and self.anim >= self.chainText then       -- höchstens alle 1,5 s, sonst verdeckt es das Feld
            self.chainText = self.anim + 1.5
            self:_Float(loc.fx_chain, p[3], p[4] - 14, STATE.wet)
        end
    elseif e.kind == "pulse" then self:_Pulse(e.totem == "water" and "tf_fx_water" or "tf_fx_quake", e.x, e.y, e.r, e.totem == "water" and 0.4 or 0.9)
    elseif e.kind == "burst" then self:_Pulse("tf_fx_impact", e.x, e.y, e.r, 0.9)
    elseif e.kind == "eruption" then self:_Eruption(e)
    elseif e.kind == "heal" then
        self:_Pulse("tf_fx_ring", e.x, e.y, e.r, 0.9, { 0.3, 1, 0.4 })
        self:_Float(loc.fx_heal, e.x, e.y - 16, { 0.4, 1, 0.5 })
    elseif e.kind == "roar" then
        self:_Pulse("tf_fx_ring", e.x, e.y, 70, 1, RED)
        self:_Float(loc.fx_roar, e.x, e.y - 30, RED, 16)
    elseif e.kind == "place" or e.kind == "upgrade" then self:_Pulse("tf_fx_ring", e.x, e.y, 34, 1, GOLD)
    elseif e.kind == "leak" then
        self:_Pulse("tf_fx_ring", e.x, e.y, 60, 1, { 0.35, 1, 0.25 })
        self:_Float(string.format(loc.fx_leak, e.value), e.x, e.y - 24, RED, 16)
    elseif e.kind == "cleared" then self:_Float(string.format(loc.fx_mana, e.mana), 280, 150, GOLD, 20)
    end
end

local function Fade(list, dt, fn)
    for _, f in ipairs(list) do
        if f.left > 0 then
            f.left = f.left - dt
            if f.left <= 0 then f.obj:Hide() else fn(f, f.left / f.life) end
        end
    end
end

-- ── Zeichnen ─────────────────────────────────────────────────
function R:_RefreshPanel()
    local p, t, L, loc = self.panel, self.selected, Lg(), Loc()
    p:SetShown(t ~= nil)
    if not t then return end
    local now, up, lines = L.TOTEM[t.kind][t.level], L.TOTEM[t.kind][t.level + 1], {}
    for _, key in ipairs({ "damage", "range", "every" }) do
        local text = loc["stat_" .. key] .. ": " .. now[key]
        if up and up[key] ~= now[key] then text = text .. " |cff55ff55> " .. up[key] .. "|r" end
        lines[#lines + 1] = text
    end
    lines[#lines + 1] = string.format(loc.sel_damage, t.damage)
    p.title:SetText(string.format(loc.sel_title, loc["totem_" .. t.kind], t.level))
    p.stats:SetText(table.concat(lines, "\n"))
    p.up:SetLabel(up and string.format(loc.btn_upgrade, up.cost) or loc.btn_max)
    p.sell:SetLabel(string.format(loc.btn_sell, L.SellValue(t)))
    local right = t.x < L.COLS * L.CELL / 2
    local top = math.max(6, math.min(L.ROWS * L.CELL - CFG.panel_h - 6, t.y - CFG.panel_h / 2))
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", self.view, "TOPLEFT", right and t.x + 28 or t.x - 28 - CFG.panel_w, -top)
end

function R:_DrawTotems(g)
    for i = 1, math.max(#g.totems, #self.totems) do
        local t, s = g.totems[i], self.totems[i]
        if t and not s then
            s = { image = Image(self.units, 0) }
            s.image:SetSize(CFG.totem_size, CFG.totem_size)
            self.totems[i] = s
        end
        s.image:SetShown(t ~= nil)
        if t then
            SetRow(s, t.y)
            SetImage(s.image, TotemFile(t.kind, t.level))
            s.image:SetPoint("CENTER", self.view, "TOPLEFT", t.x, -t.y - CFG.totem_foot + CFG.totem_size * CFG.foot_share)
        end
    end
end

function R:_DrawEnemies(g, alpha)
    for i = 1, math.max(#g.enemies, #self.enemies) do
        local e, s = g.enemies[i], self.enemies[i]
        if e and not s then
            s = { ring = Disc(self.units, "BORDER", 1), image = Image(self.units, 0), state = Image(self.units, 1), stun = Image(self.units, 7),
                back = Tex(self.units, "OVERLAY", 0, { 0, 0, 0 }, 0.8), hp = Tex(self.units, "OVERLAY", 1) }
            s.back:SetHeight(4)
            s.hp:SetHeight(3)
            s.hp:SetPoint("LEFT", s.back, "LEFT", 0, 0)
            SetImage(s.stun, "tf_fx_stun")
            s.stun:SetSize(CFG.stun_w, CFG.stun_h)
            self.enemies[i] = s
        end
        for _, t in pairs({ s.ring, s.image, s.back, s.hp }) do t:SetShown(e ~= nil) end
        local stun, burn, wet = e and e.stunUntil > g.t or false, e and e.burnUntil > g.t or false, e and e.wetUntil > g.t or false
        s.stun:SetShown(stun)
        s.state:SetShown(burn or wet)
        if e then
            local size, full = e.def.size, ENEMY[e.kind][1]                  -- size: Schatten und Balken, full: ganzes Bild
            if s.kind ~= e.kind then
                s.kind = e.kind
                SetImage(s.image, "tf_enemy_" .. e.kind)
                s.image:SetSize(full, full)
                s.state:SetSize(full, full)
                s.ring:SetSize(size + 12, (size + 12) * 0.45)               -- Schatten am Boden, zeigt den Zustand
                s.back:SetWidth(size + 4)
            end
            local x, y = e.px + (e.x - e.px) * alpha, e.py + (e.y - e.py) * alpha
            SetRow(s, y)
            local bob = (stun or e.channel) and 0 or math.abs(math.sin(e.d * 0.22)) * 2
            local foot = -y - CFG.enemy_foot
            if e.x ~= e.px then self.face[e] = e.x < e.px end               -- auf senkrechten Stücken bleibt die letzte Richtung
            s.image:SetTexCoord(self.face[e] and 1 or 0, self.face[e] and 0 or 1, 0, 1)
            s.image:SetPoint("CENTER", self.view, "TOPLEFT", x, foot + bob + full * CFG.foot_share)
            if burn or wet then                                             -- Flammen oder Pfütze mit Tropfen; Feuer geht vor und züngelt
                local flip = burn and math.floor(self.anim * 7 + i) % 2
                SetImage(s.state, burn and "tf_fx_burn" or "tf_fx_wet")
                s.state:SetTexCoord(flip == 1 and 1 or 0, flip == 1 and 0 or 1, 0, 1)
                s.state:SetAlpha(burn and 0.95 or 0.8)
                s.state:SetPoint("CENTER", self.view, "TOPLEFT", x, foot + full * CFG.foot_share)
            end
            s.ring:SetPoint("CENTER", self.view, "TOPLEFT", x, foot)
            local head = foot + bob + full * ENEMY[e.kind][2] / 256 + 6
            s.back:SetPoint("CENTER", self.view, "TOPLEFT", x, math.min(-5, head))                                -- bleibt im Feld
            s.stun:SetPoint("CENTER", self.view, "TOPLEFT", x + math.sin(self.anim * 6) * 2, math.min(-12, head + 9))
            local c = stun and STATE.stun or e.channel and STATE.channel or burn and STATE.burn or wet and STATE.wet
                or STATE.none
            s.ring:SetVertexColor(c[1], c[2], c[3], 1)
            local share = math.max(0.01, e.hp / e.max)
            s.hp:SetWidth((size + 4) * share)
            s.hp:SetVertexColor(1 - share * 0.7, 0.25 + share * 0.6, 0.2, 1)
        end
    end
end

function R:_DrawShots(g, alpha)
    for i = 1, math.max(#g.shots, #self.shots) do
        local p, s = g.shots[i], self.shots[i]
        if p and not s then
            s = Image(self.fx, 2)
            SetImage(s, "tf_fx_fireball")
            s:SetSize(CFG.shot, CFG.shot)
            self.shots[i] = s
        end
        s:SetShown(p ~= nil)
        if p then
            s:SetPoint("CENTER", self.view, "TOPLEFT", p.px + (p.x - p.px) * alpha, -(p.py + (p.y - p.py) * alpha))
            s:SetRotation(-math.atan2(p.ty - p.y, p.tx - p.x))              -- das Bild fliegt nach rechts
        end
    end
end

--- Vorschau beim Bauen, Reichweite des gewählten Totems, Zielkreis des Zaubers.
function R:_DrawCursor(g)
    local L, sel = Lg(), self.selected
    local cx, cy, radius, color, cell
    local x, y
    if self.choice or self.aim then x, y = self:Cursor() end
    if x and self.aim then
        cx, cy, radius, color = x, y, L.CAST.radius, GOLD
    elseif x then
        local c, r = L.CellAt(x, y)
        cx, cy = L.Center(c, r)
        radius, cell = L.TOTEM[self.choice][1].range, true
        color = L.CanPlace(g, c, r) and L.CanPay(g, L.TOTEM[self.choice][1].cost) and { 0.4, 1, 0.4 } or RED
        SetImage(self.ghost, TotemFile(self.choice, 1))
        self.ghost:SetPoint("CENTER", self.view, "TOPLEFT", cx, -cy - CFG.totem_foot + CFG.totem_size * CFG.foot_share)
        self.cell:SetPoint("CENTER", self.view, "TOPLEFT", cx, -cy)
        self.cell:SetVertexColor(color[1], color[2], color[3], 0.35)
    elseif sel then
        cx, cy, radius, color = sel.x, sel.y, L.TOTEM[sel.kind][sel.level].range, TOTEM[sel.kind].color
    end
    if self.pad and not cell then                          -- gewähltes Feld des Gamepads
        local px, py = L.Center(self.pad.c, self.pad.r)
        self.cell:SetPoint("CENTER", self.view, "TOPLEFT", px, -py)
        self.cell:SetVertexColor(1, 1, 1, 0.35)
    end
    self.range:SetShown(cx ~= nil)
    self.cell:SetShown(cell == true or self.pad ~= nil)
    self.ghost:SetShown(cell == true)
    self.grid:SetShown(self.choice ~= nil)
    if cx then
        self.range:SetPoint("CENTER", self.view, "TOPLEFT", cx, -cy)
        self.range:SetSize(radius * 2, radius * 2)
        self.range:SetVertexColor(color[1], color[2], color[3], 0.16)
    end
end

--- Zeile über dem Feld: was als Nächstes kommt und wo.
function R:_DrawInfo(g)
    local L, loc = Lg(), Loc()
    local wave = g.phase == "build" and L.NextWave(g)
    local lanes, text = {}, ""
    if wave then
        local parts = {}
        for i, group in ipairs(wave) do
            local lane, name = group[3], loc["enemy_" .. group[1]]
            parts[i] = #g.lanes == 1 and string.format(loc.next_group, group[2], name)
                or string.format(loc.next_lane, group[2], name, lane == 0 and loc.lane_0 or loc["from_" .. g.map.from[lane]])
            for _, open in ipairs(g.lanes) do if lane == 0 or lane == open then lanes[open] = true end end
        end
        local list = table.concat(parts, ", ")
        text = g.timer and string.format(loc.next_timer, math.ceil(g.timer), list) or (g.wave > 0 and loc.next_resume or loc.next_first) .. "\n" .. list
    end
    if self.aim then text = loc.aim_hint end
    self.info:SetText(text)
    for lane, arrow in ipairs(self.arrows) do
        arrow:SetShown(lanes[lane] == true)
        arrow:SetAlpha(0.55 + math.sin(self.anim * 5) * 0.45)
    end
    local running = g.phase ~= "build"
    local bonus = L.CallBonus(g)
    self.waveCard.name:SetText(running and loc.wave_run or bonus > 0 and string.format(loc.wave_call, bonus) or loc.wave_first)
    local c = running and GREY or GOLD
    self.waveCard.name:SetTextColor(c[1], c[2], c[3])
end

function R:_DrawHud(g)
    local L, loc = Lg(), Loc()
    self.hudMana:SetText(g.free and loc.hud_free or string.format(loc.hud_mana, math.floor(g.mana)))
    self.hudWave:SetText(string.format(loc.hud_wave, g.wave, #g.waves))
    self.portal.fill:SetWidth(math.max(0.01, 170 * g.portal / L.PORTAL_MAX))
    self.portal.text:SetText(string.format(loc.hud_portal, g.portal))
    local charge = math.min(1, g.portal / L.PORTAL_MAX)
    local size = self.rift.size * (0.6 + 0.52 * charge + math.sin(self.anim * (3 + 3 * charge)) * 0.03)
    self.rift.energy:SetSize(size, size)
    self.rift.energy:SetAlpha(0.7 + 0.3 * charge)
    for kind, b in pairs(self.cards) do
        local pay, on = b.allowed and L.CanPay(g, L.TOTEM[kind][1].cost), self.choice == kind
        b.edge:SetShown(on)
        b.edge:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
        b.icon:SetAlpha(pay and 1 or 0.35)
        local c = pay and GOLD or RED
        b.value:SetTextColor(c[1], c[2], c[3])
        b.value:SetText(b.allowed and string.format(loc.cost, L.TOTEM[kind][1].cost) or "-")
    end
    local ready = g.cast <= 0
    local c = self.aim and GOLD or { 0.45, 0.75, 1 }
    self.castCard.edge:SetShown(self.aim or ready)
    self.castCard.edge:SetVertexColor(c[1], c[2], c[3], 1)
    self.castCard.icon:SetAlpha(ready and 1 or 0.35)
    self.castCard.value:SetText(ready and "" or tostring(math.ceil(g.cast)))
end

function R:Tick(g, alpha, dt)
    if not self.view or not g then return end
    self.anim = self.anim + dt
    if self.pad then
        local mx, my = GetCursorPosition()
        if math.abs(mx - self.padMouse[1]) + math.abs(my - self.padMouse[2]) > 3 then self.pad = nil end
    end
    self:_DrawTotems(g)
    self:_DrawEnemies(g, alpha)
    self:_DrawShots(g, alpha)
    self:_DrawCursor(g)
    self:_DrawInfo(g)
    self:_DrawHud(g)
    if self.selected then self:_RefreshPanel() end
    Fade(self.pulses, dt, function(f, k)
        local size = f.r * 2 * CFG.fx_scale * (1 - k * 0.5)
        f.obj:SetSize(size, size)
        f.obj:SetAlpha(f.alpha * math.min(1, k * 1.5))
    end)
    Fade(self.blasts, dt, DrawBlast)
    Fade(self.bolts, dt, DrawBolt)
    Fade(self.texts, dt, function(f, k)
        f.obj:SetPoint("CENTER", self.view, "TOPLEFT", f.x, -f.y + (1 - k) * 22)
        f.obj:SetAlpha(math.min(1, k * 2))
    end)
    if self.shake > 0 then
        self.shake = math.max(0, self.shake - dt)
        local k = self.shake / CFG.shake_life * self.shakeSize
        self:_PlaceView(math.sin(self.anim * 95) * k, math.cos(self.anim * 80) * k)
    end
    if self.warnLeft > 0 then
        self.warnLeft = self.warnLeft - dt
        self.warn:SetAlpha(math.max(0, math.min(1, self.warnLeft * 2)))
    end
end

A.RegisterGame({
    save = { slots = 3 },
    lifecycle = { leave = "SaveAndPause" },
    id = GAME_ID,
    label = "Totemfall",
    renderer = "TF_Renderer",
    engine = "TF_Engine",
    container = "_tfContainer",
    category = "STRATEGIE",
    logo = ASSET .. "tf_logo",
    addedIn = "1.3.0",
    xp = 10,
    input = {
        actions = {
            { id = "UP", key = "UP", pad = "PADDUP", labelKey = "pad_action_up" },
            { id = "DOWN", key = "DOWN", pad = "PADDDOWN", labelKey = "pad_action_down" },
            { id = "LEFT", key = "LEFT", pad = "PADDLEFT", labelKey = "pad_action_left" },
            { id = "RIGHT", key = "RIGHT", pad = "PADDRIGHT", labelKey = "pad_action_right" },
            { id = "OK", key = "ENTER", pad = "PAD1", labelKey = "pad_action_totem_ok" },
            { id = "CANCEL", key = "ESCAPE", pad = "PAD2", labelKey = "pad_action_cancel" },
            { id = "CAST", key = "Q", pad = "PAD3", labelKey = "pad_action_cast" },
            { id = "WAVE", key = "SPACE", pad = "PAD4", labelKey = "pad_action_wave" },
            { id = "PREV", key = "PAGEUP", pad = "PADLSHOULDER", labelKey = "pad_action_totem_prev" },
            { id = "NEXT", key = "PAGEDOWN", pad = "PADRSHOULDER", labelKey = "pad_action_totem_next" },
            { id = "SELL", key = "DELETE", pad = "PADLTRIGGER", labelKey = "pad_action_totem_sell" },
            { id = "SPEED", key = "T", pad = "PADRTRIGGER", labelKey = "pad_action_speed" },
            { id = "PAUSE", key = "P", pad = "PADFORWARD", labelKey = "pad_action_pause" },
        },
        send = function(key, down) ArcadiaNexus.TF_Renderer:PadInput(key, down) end,
    },
})

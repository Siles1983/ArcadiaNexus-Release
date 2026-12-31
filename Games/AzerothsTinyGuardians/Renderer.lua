--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Renderer.lua
    Reine Darstellung und Eingabe (docs/GDD/ATG/01_GDD.md §3). Regeln und Speichern: Logic, Growth, Needs, Engine.

    Aufbau: _panel (Rahmen 620 × 514) > Kopfzeile, _fieldFrame (Öffnung 560 × 340, schneidet ab), Pflegeleiste, Fußknöpfe.
    In der Öffnung liegen die Ansichten _playPanel (zu Hause), _gamePanel (Pflege-Spiel), _adoptPanel, _stallPanel,
    _tripPanel (Ausflug wählen), _roomPanel (Zuhause) und _albumPanel.
    _stage liegt darüber und trägt Logo, Sprechblase, Meldungen und den Namensdialog.
    Alle Bilder sind gemalt (assets/atg_*); Herz, Stern und Fragezeichen teilt sich das Spiel mit anderen und den Sammlungen.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.ATG_Renderer = {}
local R = ArcadiaNexus.ATG_Renderer

local GAME_ID = "AZEROTHTINYGUARDIANS"
local PATH    = "Interface\\AddOns\\ArcadiaNexus\\Games\\AzerothsTinyGuardians\\assets\\"
local WHITE   = "Interface\\Buttons\\WHITE8X8"
local GOLD    = { 0.90, 0.75, 0.30 }

local ART = {
    logo = PATH .. "atg_logo", room = PATH .. "atg_room", frame = PATH .. "atg_frame", bed = PATH .. "atg_bed",
    ringGoal = PATH .. "atg_ring_goal", ringBeat = PATH .. "atg_ring_beat",
    food = PATH .. "atg_food", boot = PATH .. "atg_boot", treat = PATH .. "atg_treat_",
    ball = PATH .. "atg_ball", sponge = PATH .. "atg_sponge", dirt = PATH .. "atg_dirt", trip = PATH .. "atg_trip_", star = "Interface\\AddOns\\ArcadiaNexus\\Shared\\Lives\\an_star",
}

local PANEL_W, PANEL_H, PANEL_X, PANEL_Y = 620, 514, -10, 8
local HOLE_X, HOLE_Y, W, H = 30, -44, 560, 340
local HEAD_X = 52                         -- Kopfzeile: Abstand zum Rand, frei von den Knoten in den Ecken
local FIELD_W, FIELD_H, FIELD_STEP, BAR_Y = 98, 72, 107, -390
local FOOT_Y, FOOT_W, FOOT_H, FOOT_STEP = -470, 130, 30, 135
local ROW_H, ROWS = 48, 24
local PET_SIZE, TRICK_SIZE = 260, 210
local QUESTION = "Interface\\AddOns\\ArcadiaNexus\\UI\\Assets\\Collections\\col_question"
local SLOT_AT = { wall = { 92, 86, 64 }, corner = { 478, 246, 72 }, floor = { 128, 288, 64 } }   -- Platz und Größe der Möbel
local BANNER_TIME, BUBBLE_TIME, EMOTE_TIME = 3.5, 3.5, 2.5

-- Pflegeleiste: Balken und Knopf sind eins. Beim Kunststück zeigt der Balken die Übung. Gestreichelt wird am Tier.
local FIELDS = {
    { kind = "feed",   need = "hunger",    icon = PATH .. "atg_icon_feed",    label = "btn_feed" },
    { kind = "wash",   need = "hygiene",   icon = PATH .. "atg_icon_wash",    label = "btn_wash" },
    { kind = "ball",   need = "happiness", icon = PATH .. "atg_icon_ball",    label = "btn_ball" },
    { kind = "trick",                      icon = PATH .. "atg_icon_trick",   label = "btn_trick" },
    { kind = "sleep",  need = "energy",    icon = PATH .. "atg_icon_sleep",   label = "btn_sleep" },
}
local COMMENT  = { feed = "feed", wash = "wash", cuddle = "pet", sleep = "sleep", ball = "ball", trick = "train" }
-- Kunststücke bewegen das ganze Bild: Anteil p (0 bis 1) → Versatz x, y und Drehung
local TRICK_TIME = 1.8
local RING_EDGE = 512 / 216               -- Kantenlänge des Ringbilds je Pixel Halbmesser (bau_ringe.py)
local GAME_HEIGHT, GAME_FEET = 112, 327   -- Futter und Ball: Tiere jeder Stufe gleich groß, Sohlen auf dem Boden
local WASH_HEIGHT, WASH_FEET = 236, 300
local MOTION = {
    wave       = function(p) return math.sin(p * 8 * math.pi) * 8, 0, 0 end,
    hop        = function(p) return 0, -math.abs(math.sin(p * 3 * math.pi)) * 34, 0 end,
    spin       = function(p) return 0, 0, p * 4 * math.pi, true end,   -- um die eigene Achse
    dance      = function(p) return math.sin(p * 4 * math.pi) * 34, -math.abs(math.sin(p * 8 * math.pi)) * 14, math.sin(p * 4 * math.pi) * 0.7 end,
    play_dead  = function(p) local k = math.min(1, p * 5, (1 - p) * 5); return 0, k * 60, k * 1.45 end,
    somersault = function(p) return 0, -math.sin(p * math.pi) * 60, p * 2 * math.pi end,
}
local STAGE    = { BABY = "stage_baby", YOUTH = "stage_youth", ADULT = "stage_adult" }
local KEYS     = { A = "LEFT", LEFT = "LEFT", D = "RIGHT", RIGHT = "RIGHT", W = "UP", UP = "UP", S = "DOWN", DOWN = "DOWN", SPACE = "SPACE" }
-- Zeichen über dem Tier: Bei einem Wunsch das Symbol des Feldes, das ihn erfüllt.
local HEART = "Interface\\AddOns\\ArcadiaNexus\\Shared\\Lives\\an_heart"
local EMOTE = {
    hungry = PATH .. "atg_icon_feed", dirty = PATH .. "atg_icon_wash", bored = PATH .. "atg_icon_ball", tired = PATH .. "atg_icon_sleep",
    happy = HEART, pet = HEART, evolved = ART.star,
}

local function UI() return ArcadiaNexus.UI end
local function E() return ArcadiaNexus.ATG_Engine end
local function S() return ArcadiaNexus.ATG_Settings end
local function Trips() return ArcadiaNexus.ATG_Trips end
local function CareModule(kind) return ArcadiaNexus[ArcadiaNexus.ATG_Logic.CARE[kind].game] end
local function PetData() return ArcadiaNexus.ATG_PetData end
local function L(key)
    local t = ArcadiaNexus.GetLocaleTable(GAME_ID)
    return t and t[key] or key
end

-- Per Dev-Sprung hochgestufte Tiere tragen die Marke dauerhaft, auch ohne Dev-Addon (PLAN_DEVMODE Schritt 7).
local function NameOf(pet)
    if pet.devTouched then return string.format("%s |cffff5050[%s]|r", pet.name, L("lbl_dev_marker")) end
    return pet.name
end

local function TraitLabel(trait) return L("trait_" .. trait:lower()) end

local function TraitList(pet)
    local out = {}
    for _, trait in ipairs(pet.traits or {}) do out[#out + 1] = TraitLabel(trait) end
    return table.concat(out, ", ")
end

local function Text(parent, font, point, x, y, w, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", font)
    fs:SetPoint(point, parent, point, x, y)
    if w then fs:SetWidth(w) end
    if justify then fs:SetJustifyH(justify) end
    return fs
end

local function Box(frame, r, g, b, a)
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    frame:SetBackdropColor(r, g, b, a or 1)
    frame:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
end

local function Button(parent, label, w, h, fn)
    local b = UI().CreateArcadiaButton(parent, label, w, h)
    b:SetLabel(label)
    b:SetScript("OnClick", fn)
    return b
end

-- ══════════════════════════════════════════════════════════════
--  AUFBAU
-- ══════════════════════════════════════════════════════════════

function R:Init()
    if self.frame then return end
    self:_CreateMainFrame()
    if not self.frame then return end
    self:_CreatePanel()
    self:_CreateHome()
    self:_CreateGame()
    self:_CreateAdoption()
    self:_CreateStall()
    self:_CreateTrips()
    self:_CreateRoom()
    self:_CreateAlbum()
    self:_CreateStage()
    self:_CreateBar()
    self:_CreateKeyFrame()
    self:_CreateControls()
    self:EnterIdleState()
end

function R:_CreateMainFrame()
    local gamesPanel = UI().Hub and UI().Hub.GetGamesPanel and UI().Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = UI().CreateGameViewport(gamesPanel, { outerName = "ArcadiaNexus_ATG_Container", designW = 600, designH = 498 })
    local f = viewport.outer
    f:Hide()
    self.frame, self._canvas, ArcadiaNexus._atgContainer = f, viewport.canvas, f
    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide(GAME_ID, E(), function(eng) eng:SaveAndPause() end)
        R:EnterIdleState()
    end)
    f:SetScript("OnShow", function() R:EnterIdleState() end)
end

function R:_CreatePanel()
    local panel = CreateFrame("Frame", nil, self._canvas)
    panel:SetSize(PANEL_W, PANEL_H)
    panel:SetPoint("TOPLEFT", self._canvas, "TOPLEFT", PANEL_X, PANEL_Y)
    local art = panel:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints(panel)
    art:SetTexture(ART.frame)
    self._panel = panel
    self._headL = Text(panel, "GameFontNormalLarge", "TOPLEFT", HEAD_X, -18, 146, "LEFT")
    self._headM = Text(panel, "GameFontHighlightSmall", "TOP", 0, 0, 214, "CENTER")
    self._headM:ClearAllPoints()
    self._headM:SetPoint("CENTER", panel, "TOP", 0, -25)
    self._headR = Text(panel, "GameFontNormal", "TOPRIGHT", -HEAD_X, -20, 146, "RIGHT")
    self._headL:SetWordWrap(false)

    local field = CreateFrame("Frame", nil, panel)
    field:SetSize(W, H)
    field:SetPoint("TOPLEFT", panel, "TOPLEFT", HOLE_X, HOLE_Y)
    field:SetClipsChildren(true)
    field:EnableMouse(true)
    field:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then R:_PressBeat() end end)
    self._fieldFrame = field
    local bg = field:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(field)
    bg:SetTexture(ART.room)

    self._slotTex = {}
    for slot, at in pairs(SLOT_AT) do
        local tex = field:CreateTexture(nil, "BORDER")
        tex:SetSize(at[3], at[3])
        tex:SetPoint("CENTER", field, "TOPLEFT", at[1], -at[2])
        tex:Hide()
        self._slotTex[slot] = tex
    end

    -- Eine Figur für Stube, Pflege-Spiele und Stall-Ansicht
    local icon = field:CreateTexture(nil, "ARTWORK")
    icon:Hide()
    self._petIcon = icon
end

--- dim: so stark dunkelt die Ansicht die Stube ab, damit Schrift darauf lesbar bleibt.
local function View(self, dim)
    local v = CreateFrame("Frame", nil, self._fieldFrame)
    if dim then
        local shade = v:CreateTexture(nil, "BACKGROUND")
        shade:SetAllPoints(v)
        shade:SetTexture(WHITE)
        shade:SetVertexColor(0.05, 0.04, 0.03, dim)
    end
    v:SetAllPoints(self._fieldFrame)
    v:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 6)
    v:Hide()
    return v
end

function R:_CreateHome()
    local v = View(self)
    self._playPanel = v
    local bed = v:CreateTexture(nil, "BACKGROUND", nil, -1)   -- vor dem Tier, unter dem Nachtschleier
    bed:SetSize(280, 120)
    bed:SetPoint("TOPLEFT", v, "TOPLEFT", 140, -212)
    bed:SetTexture(ART.bed)
    self._bedTex = bed
    local dark = v:CreateTexture(nil, "BACKGROUND")
    dark:SetAllPoints(v)
    dark:SetTexture(WHITE)
    dark:SetVertexColor(0.02, 0.03, 0.12, 0.5)
    self._nightTex = dark
    local hit = CreateFrame("Button", nil, v)
    hit:SetSize(230, 230)
    hit:SetPoint("CENTER", v, "CENTER", 0, -10)
    hit:SetScript("OnClick", function() E():Care("cuddle") end)
    self._petBtn = hit
    local strip = v:CreateTexture(nil, "ARTWORK")
    strip:SetTexture(WHITE)
    strip:SetVertexColor(0.05, 0.04, 0.03, 0.6)
    strip:SetHeight(26)
    strip:SetPoint("BOTTOMLEFT")
    strip:SetPoint("BOTTOMRIGHT")
    self._noteFS = Text(v, "GameFontHighlight", "BOTTOM", 0, 8, W - 30, "CENTER")
end

function R:_CreateGame()
    local v = View(self)
    self._gamePanel = v
    self._timeFS  = Text(v, "GameFontNormalLarge", "TOPLEFT", 12, -10, 120, "LEFT")
    self._scoreFS = Text(v, "GameFontNormalLarge", "TOPRIGHT", -12, -10, 200, "RIGHT")
    self._bigFS   = Text(v, "GameFontNormalHuge", "CENTER", 0, 60, W - 60, "CENTER")
    self._starTex = {}
    for i = 1, 3 do
        local tex = v:CreateTexture(nil, "OVERLAY")
        tex:SetSize(46, 46)
        tex:SetPoint("CENTER", v, "CENTER", (i - 2) * 50, 64)
        tex:SetTexture(ART.star)
        tex:Hide()
        self._starTex[i] = tex
    end
    self._hintFS  = Text(v, "GameFontHighlight", "CENTER", 0, 24, W - 60, "CENTER")
    self._itemTex, self._spotTex = {}, {}
    for i = 1, 8 do
        local tex = v:CreateTexture(nil, "ARTWORK")
        tex:SetSize(38, 38)
        self._itemTex[i] = tex
    end
    for i = 1, ArcadiaNexus.ATG_WashGame.SPOTS do
        local tex = v:CreateTexture(nil, "ARTWORK")
        tex:SetTexture(ART.dirt)
        tex:SetSize(56, 56)
        self._spotTex[i] = tex
    end
    local sponge = v:CreateTexture(nil, "ARTWORK", nil, 3)
    sponge:SetTexture(ART.sponge)
    sponge:SetSize(48, 48)
    self._spongeTex = sponge
    self._goalRing = v:CreateTexture(nil, "ARTWORK", nil, 2)
    self._goalRing:SetTexture(ART.ringGoal)
    self._beatRing = v:CreateTexture(nil, "ARTWORK", nil, 3)
    self._beatRing:SetTexture(ART.ringBeat)
end

function R:_CreateAdoption()
    local v = View(self, 0.45)
    self._adoptPanel, self._adoptCards = v, {}
    for i, petType in ipairs(PetData().adoptionOrder) do
        local card = CreateFrame("Button", nil, v, "BackdropTemplate")
        card:SetSize(164, 130)
        card:SetPoint("CENTER", v, "CENTER", ((i - 1) % 3 - 1) * 178, i <= 3 and 72 or -72)
        Box(card, 0.12, 0.08, 0.05, 0.9)
        local icon = card:CreateTexture(nil, "ARTWORK")
        icon:SetSize(60, 60)
        icon:SetPoint("TOP", card, "TOP", 0, -16)
        PetData():SetIcon(icon, petType, "BABY")
        Text(card, "GameFontNormal", "BOTTOM", 0, 16, 150, "CENTER"):SetText(L(PetData().types[petType].localeKey))
        card:SetScript("OnClick", function() R:ShowNameDialog(petType) end)
        card:SetScript("OnEnter", function(b) b:SetBackdropBorderColor(1, 1, 1, 1) end)
        card:SetScript("OnLeave", function(b) b:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1) end)
        self._adoptCards[i] = card
    end
end

function R:_CreateStall()
    local v = View(self)
    self._stallPanel = v
    local dark = v:CreateTexture(nil, "BACKGROUND")
    dark:SetAllPoints(v)
    dark:SetTexture(WHITE)
    dark:SetVertexColor(0.05, 0.04, 0.03, 0.7)

    local holder = CreateFrame("Frame", nil, v)
    holder:SetPoint("TOPLEFT", v, "TOPLEFT", 8, -8)
    holder:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -8, 8)
    local scroll = CreateFrame("ScrollFrame", nil, holder)
    scroll:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -26, 0)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(W - 42, ROW_H)
    scroll:SetScrollChild(child)
    if UI().CreateNexusScrollbar then UI().CreateNexusScrollbar(scroll, holder) end
    self._stallHolder, self._stallScroll, self._stallChild, self._stallRows = holder, scroll, child, {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, child, "BackdropTemplate")
        row:SetSize(W - 46, ROW_H - 4)
        row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(i - 1) * ROW_H)
        Box(row, 0.12, 0.08, 0.05, 0.9)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(32, 32)
        row.icon:SetPoint("LEFT", row, "LEFT", 8, 0)
        row.name = Text(row, "GameFontNormal", "LEFT", 50, 0, 190, "LEFT")
        row.info = Text(row, "GameFontHighlightSmall", "LEFT", 244, 0, 160, "LEFT")
        row.where = Text(row, "GameFontHighlightSmall", "RIGHT", -12, 0, 90, "RIGHT")
        row:SetScript("OnClick", function(b) R:ShowStallDetail(b.petId) end)
        row:Hide()
        self._stallRows[i] = row
    end

    local detail = CreateFrame("Frame", nil, v)
    detail:SetAllPoints(v)
    detail:Hide()
    self._stallDetail = detail
    self._detailFS = Text(detail, "GameFontHighlight", "TOPLEFT", 270, -40, 270, "LEFT")
    if self._detailFS.SetSpacing then self._detailFS:SetSpacing(4) end
end

--- Karte mit Bild, Name und Zustand, als Knopf auch mit dem Gamepad erreichbar.
local function Card(parent, w, h, iconSize, fn)
    local card = CreateFrame("Button", nil, parent, "BackdropTemplate")
    card:SetSize(w, h)
    Box(card, 0.12, 0.08, 0.05, 0.92)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(iconSize, iconSize)
    card:SetScript("OnClick", fn)
    card:SetScript("OnEnter", function(b) b:SetBackdropBorderColor(1, 1, 1, 1) end)
    card:SetScript("OnLeave", function(b) b:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1) end)
    return card
end

function R:_CreateTrips()
    local v = View(self, 0.45)
    self._tripPanel, self._tripCards = v, {}
    self._tripHint = Text(v, "GameFontHighlight", "TOP", 0, -26, W - 60, "CENTER")
    for i, len in ipairs(Trips().ORDER) do
        local card = Card(v, 168, 190, 64, function() R:_ChooseTrip(len) end)
        card:SetPoint("CENTER", v, "CENTER", (i - 2) * 180, -14)
        card.icon:SetPoint("TOP", card, "TOP", 0, -18)
        card.icon:SetTexture(ART.trip .. len)
        card.name = Text(card, "GameFontNormal", "TOP", 0, -92, 154, "CENTER")
        card.info = Text(card, "GameFontHighlightSmall", "TOP", 0, -116, 150, "CENTER")
        self._tripCards[len] = card
    end
end

function R:_CreateRoom()
    local v = View(self, 0.45)
    self._roomPanel, self._roomCards = v, {}
    local count = {}
    for col, slot in ipairs(Trips().SLOTS) do
        Text(v, "GameFontNormal", "TOP", (col - 2) * 182, -12, 170, "CENTER"):SetText(L("slot_" .. slot))
        count[slot] = { col = col, n = 0 }
    end
    for _, def in ipairs(Trips().ITEMS) do
        local at = count[def.slot]
        local card = Card(v, 174, 92, 40, function()
            if S():ToggleItem(def.id) then R:ShowRoom() end
        end)
        card:SetPoint("TOP", v, "TOP", (at.col - 2) * 182, -36 - at.n * 98)
        at.n = at.n + 1
        card.icon:SetPoint("LEFT", card, "LEFT", 10, 0)
        card.name = Text(card, "GameFontNormalSmall", "TOPLEFT", 58, -18, 108, "LEFT")
        card.info = Text(card, "GameFontHighlightSmall", "TOPLEFT", 58, -52, 108, "LEFT")
        self._roomCards[def.id] = card
    end
end

function R:_CreateAlbum()
    local v = View(self)
    self._albumPanel, self._albumStages, self._albumRows, self._albumPage = v, {}, {}, 1
    local dark = v:CreateTexture(nil, "BACKGROUND")
    dark:SetAllPoints(v)
    dark:SetTexture(WHITE)
    dark:SetVertexColor(0.05, 0.04, 0.03, 0.8)
    for i, stage in ipairs({ "BABY", "YOUTH", "ADULT" }) do
        local tex = v:CreateTexture(nil, "ARTWORK")
        tex:SetSize(60, 60)
        tex:SetPoint("TOPLEFT", v, "TOPLEFT", 24 + (i - 1) * 84, -12)
        local label = Text(v, "GameFontHighlightSmall", "TOPLEFT", 14 + (i - 1) * 84, -76, 80, "CENTER")
        self._albumStages[i] = { stage = stage, tex = tex, label = label }
    end
    self._albumFS = Text(v, "GameFontHighlight", "TOPLEFT", 284, -22, 262, "LEFT")
    for i = 1, 4 do
        local y = -100 - (i - 1) * 59
        local row = { icon = v:CreateTexture(nil, "ARTWORK") }
        row.icon:SetSize(44, 44)
        row.icon:SetPoint("TOPLEFT", v, "TOPLEFT", 18, y - 2)
        row.name = Text(v, "GameFontNormal", "TOPLEFT", 76, y, 460, "LEFT")
        row.story = Text(v, "GameFontHighlightSmall", "TOPLEFT", 76, y - 18, 466, "LEFT")
        self._albumRows[i] = row
    end
end

function R:_CreateStage()
    local stage = CreateFrame("Frame", nil, self._panel)
    stage:SetAllPoints(self._fieldFrame)
    stage:SetFrameLevel(self._fieldFrame:GetFrameLevel() + 30)
    stage:EnableMouse(false)
    self._stage = stage
    self._logoTex = UI().CreateGameLogo(stage, ART.logo, { w = 330, h = 330, x = 0, y = 0 })
    self._bannerFS = Text(stage, "GameFontNormalLarge", "TOP", 0, -14, W - 60, "CENTER")

    local emote = CreateFrame("Frame", nil, stage)
    emote:SetSize(34, 34)
    emote:Hide()
    emote.tex = emote:CreateTexture(nil, "OVERLAY")
    emote.tex:SetAllPoints(emote)
    emote.fs = Text(emote, "GameFontNormalHuge", "CENTER", 0, 0)
    self._emote = emote

    local bubble = CreateFrame("Frame", nil, stage, "BackdropTemplate")
    bubble:SetSize(160, 40)
    bubble:SetPoint("LEFT", stage, "CENTER", 100, 60)
    bubble:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    bubble:SetBackdropColor(0.97, 0.96, 0.93, 0.96)
    bubble:SetBackdropBorderColor(0.35, 0.32, 0.38, 1)
    bubble:Hide()
    bubble.fs = Text(bubble, "GameFontHighlightSmall", "CENTER", 0, 0, 144, "LEFT")
    bubble.fs:SetTextColor(0.12, 0.10, 0.08, 1)
    self._bubble = bubble
    self:_CreateNameDialog()
end

function R:_CreateNameDialog()
    local dlg = CreateFrame("Frame", nil, self._stage, "BackdropTemplate")
    dlg:SetSize(290, 140)
    dlg:SetPoint("CENTER", self._stage, "CENTER", 0, 10)
    dlg:SetFrameLevel(self._stage:GetFrameLevel() + 20)
    dlg:EnableMouse(true)
    Box(dlg, 0.08, 0.07, 0.12, 0.98)
    dlg:Hide()
    dlg:SetScript("OnShow", function(f) UI().PushInputOverlay(f) end)
    dlg:SetScript("OnHide", function(f) UI().PopInputOverlay(f) end)
    Text(dlg, "GameFontHighlight", "TOP", 0, -16, 260, "CENTER"):SetText(L("lbl_name_hint"))
    local eb = CreateFrame("EditBox", nil, dlg, "InputBoxTemplate")
    eb:SetSize(200, 24)
    eb:SetPoint("TOP", dlg, "TOP", 0, -46)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(16)
    eb:SetScript("OnEscapePressed", function() R:HideNameDialog() end)
    -- Die Eingabetaste beendet nur das Tippen; adoptiert wird mit dem Knopf.
    eb:SetScript("OnEnterPressed", function(box) box:ClearFocus() end)
    self._nameDialog, self._nameEdit = dlg, eb
    local ok = Button(dlg, L("btn_adopt"), 110, 28, function()
        local petType, name = R._adoptType, eb:GetText()
        R:HideNameDialog()
        E():AdoptPet(petType, name)
    end)
    ok:SetPoint("BOTTOMLEFT", dlg, "BOTTOMLEFT", 24, 14)
    Button(dlg, L("btn_cancel"), 110, 28, function() R:HideNameDialog() end):SetPoint("BOTTOMRIGHT", dlg, "BOTTOMRIGHT", -24, 14)
end

function R:ShowNameDialog(petType)
    self._adoptType = petType
    self._nameEdit:SetText(PetData():GetDefaultName(petType))
    self._nameDialog:Show()
    self._nameEdit:SetFocus()
    self._nameEdit:HighlightText()
end

function R:HideNameDialog()
    self._adoptType = nil
    self._nameEdit:ClearFocus()
    self._nameDialog:Hide()
end

function R:_CreateBar()
    self._fields, self._foot = {}, {}
    for i, def in ipairs(FIELDS) do
        local f = CreateFrame("Button", nil, self._panel, "BackdropTemplate")
        f:SetSize(FIELD_W, FIELD_H)
        f:SetPoint("TOP", self._panel, "TOP", (i - (#FIELDS + 1) / 2) * FIELD_STEP, BAR_Y)
        Box(f, 0.10, 0.07, 0.04, 0.95)
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetSize(30, 30)
        f.icon:SetPoint("TOP", f, "TOP", 0, -7)
        f.icon:SetTexture(def.icon)
        f.label = Text(f, "GameFontNormalSmall", "TOP", 0, -39, FIELD_W - 8, "CENTER")
        f.label:SetText(L(def.label))
        local back = f:CreateTexture(nil, "ARTWORK")
        back:SetTexture(WHITE)
        back:SetVertexColor(0, 0, 0, 0.7)
        back:SetSize(FIELD_W - 16, 9)
        back:SetPoint("BOTTOM", f, "BOTTOM", 0, 8)
        f.fill = f:CreateTexture(nil, "OVERLAY")
        f.fill:SetTexture(WHITE)
        f.fill:SetHeight(9)
        f.fill:SetPoint("LEFT", back, "LEFT", 0, 0)
        f:SetScript("OnClick", function()
            if def.kind == "sleep" and R._sleeping then E():Wake() else E():Care(def.kind) end
        end)
        f:SetScript("OnEnter", function(b) b:SetBackdropBorderColor(1, 1, 1, 1) end)
        f:SetScript("OnLeave", function(b) b:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1) end)
        self._fields[def.kind] = f
    end
    for i = 1, 4 do
        local b = Button(self._panel, "", FOOT_W, FOOT_H, function(btn) if btn.run then btn.run() end end)
        b:Hide()
        self._foot[i] = b
    end
end

--- Fußknöpfe der Ansicht: Liste aus { Textschlüssel, Funktion }.
function R:_SetFoot(list)
    for i, b in ipairs(self._foot) do
        local def = list[i]
        if def then
            b:SetLabel(L(def[1]))
            b.run = def[2]
            b:ClearAllPoints()
            b:SetPoint("TOP", self._panel, "TOP", (i - (#list + 1) / 2) * FOOT_STEP, FOOT_Y)
            b:Show()
        else
            b.run = nil
            b:Hide()
        end
    end
end

function R:_CreateControls()
    local bar = UI().CreateGameControlsBar(self.frame, "narrow")
    local btn = Button(bar.frame, L("btn_start"), 144, 32, function()
        if E().state == "PLAYING" then E():StopGame() else E():StartGame() end
    end)
    btn:SetPoint("BOTTOM", bar.frame, "BOTTOM", bar.segX[2], bar.y.button)
    self._startBtn = btn
end

function R:_RefreshControls()
    self._startBtn:SetLabel(L(E().state == "PLAYING" and "btn_stop" or "btn_start"))
end

-- ══════════════════════════════════════════════════════════════
--  EINGABE (nur im Pflege-Spiel)
-- ══════════════════════════════════════════════════════════════

function R:_CreateKeyFrame()
    local kf = CreateFrame("Frame", nil, self._fieldFrame)
    kf:SetAllPoints(self._fieldFrame)
    UI().SetKeyPropagation(kf, true)
    kf:EnableKeyboard(false)
    self._held, self._blocked = {}, {}
    kf:SetScript("OnKeyDown", function(f, key)
        if UI().DialogTakesKey(f, key) then return end
        UI().SetKeyPropagation(f, not R:_KeyDown(key))
    end)
    kf:SetScript("OnKeyUp", function(f, key)
        UI().SetKeyPropagation(f, not R:_KeyUp(key))
    end)
    self._keyFrame = kf
end

--- Tastatur und Gamepad. Rückgabe: true = vom Spiel verwendet.
function R:_KeyDown(key)
    local dir = KEYS[key]
    if not dir or E().phase ~= "GAME" or E():DialogOpen() then return false end
    if not self._blocked[dir] then
        if dir == "SPACE" and not self._held.SPACE then self:_PressBeat() end
        self._held[dir] = true
    end
    return true
end

function R:_KeyUp(key)
    local dir = KEYS[key]
    if not dir then return false end
    self._held[dir], self._blocked[dir] = nil, nil
    return E().phase == "GAME"
end

--- „Im Takt“: Leertaste, Mausklick oder Gamepad-Knopf, sofort statt erst im nächsten Bild.
function R:_PressBeat()
    local care = E().care
    if care and care.kind == "trick" and not care.ready and not care.done and not E():DialogOpen() then
        ArcadiaNexus.ATG_TrickGame.Press(care.game)
    end
end

--- Offener Dialog: gehaltene Tasten gelten erst nach dem Loslassen wieder.
function R:NeutralizeInput()
    for dir in pairs(self._held) do self._blocked[dir] = true end
    self._held = {}
end

--- Mauszeiger in Feld-Koordinaten oder nil, wenn er außerhalb liegt.
function R:_Cursor()
    local f = self._fieldFrame
    local left, top = f:GetLeft(), f:GetTop()
    if not left or not top then return nil end
    local x, y = GetCursorPosition()
    local scale = f:GetEffectiveScale()
    x, y = x / scale - left, top - y / scale
    if x < 0 or y < 0 or x > W or y > H then return nil end
    return x, y
end

function R:FeedInput(care)
    local held, g = self._held, care.game
    local dx = (held.RIGHT and 1 or 0) - (held.LEFT and 1 or 0)
    local x, y = self:_Cursor()
    local moved = x and (x ~= self._mouseX or y ~= self._mouseY)
    self._mouseX, self._mouseY = x, y
    if care.kind == "feed" or care.kind == "ball" then
        g.dir = dx
        if moved and dx == 0 then g.targetX = x end
    elseif care.kind == "wash" then
        g.dx, g.dy = dx, (held.DOWN and 1 or 0) - (held.UP and 1 or 0)
        if moved then ArcadiaNexus.ATG_WashGame.Move(g, x, y) end
        g.scrub = held.SPACE or (x ~= nil and IsMouseButtonDown("LeftButton")) or false
    end
end

-- ══════════════════════════════════════════════════════════════
--  TIER
-- ══════════════════════════════════════════════════════════════

--- sx, sy: Streckung der Figur (Atmen, Kreiseln), die Sohlen bleiben am Boden.
function R:_PlacePet(x, y, size, sx, sy)
    local w, h = size * (sx or 1), size * (sy or 1)
    self._petIcon:ClearAllPoints()
    self._petIcon:SetSize(w, h)
    self._petIcon:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", x, -(y + (size - h) * (PetData().FEET - 0.5)))
end

--- Mitte und Größe, mit denen die Figur height hoch auf feet steht.
function R:_FitPet(pet, height, feet)
    local _, figure = PetData():GetPainted(pet.petType, pet.stage)
    local size = height / figure.height
    return feet - (PetData().FEET - 0.5) * size, size
end

--- Futter und Ball: Das Tier läuft und wippt dabei.
function R:_WalkPet(x)
    self:_PlacePet(x, self._gameY, self._gameSize)
    self._petIcon:SetRotation(x ~= self._walkX and math.sin(x / 11) * 0.09 or 0)
    self._walkX = x
end

--- Ein Kunststück vorführen (zu Hause und im Taktspiel).
function R:PlayTrick(name)
    self._motion = { fn = MOTION[name], t = 0 }
end

--- Laufende Vorführung; x, y und size sind der Ruheplatz.
function R:_TickMotion(dt, x, y, size)
    local m = self._motion
    if not m then
        if self._petKey then
            self._breath = (self._breath or 0) + dt * (self._sleeping and 1.3 or 2.4)
            self:_PlacePet(x, y, size, 1, 1 + 0.012 * math.sin(self._breath))
        end
        return
    end
    m.t = m.t + dt
    if m.t >= TRICK_TIME then
        self._motion = nil
        self:_PlacePet(x, y, size)
        self._petIcon:SetRotation(0)
        return
    end
    local dx, dy, turn, axis = m.fn(m.t / TRICK_TIME)
    if axis then
        self:_PlacePet(x + dx, y + dy, size, math.max(0.08, math.abs(math.cos(turn))))
        turn = 0
    else
        self:_PlacePet(x + dx, y + dy, size)
    end
    self._petIcon:SetRotation(turn)
end

--- Gesicht der Figur: schlafend, froh (Vorführung, Lob, Streicheln) oder ruhig.
function R:_Face(joy)
    if not self._petKey then return end
    local mood = self._sleeping and "_sleep" or (joy or self._motion or (self._joyLeft or 0) > 0) and "_happy" or ""
    if mood == self._mood then return end
    self._mood = mood
    self._petIcon:SetTexture(self._faceArt .. mood)
end

function R:_ShowPet(pet, x, y, size)
    self:_PlacePet(x, y, size)
    local key = pet.petType .. pet.stage .. size
    if self._petKey == key then return end
    self._petKey, self._mood = key, ""
    self._faceArt = PetData():GetPainted(pet.petType, pet.stage)
    self._petIcon:SetRotation(0)
    self._petIcon:SetTexture(self._faceArt)
    self._petIcon:Show()
end

function R:_HidePet()
    self._petKey, self._motion = nil, nil
    self._petIcon:Hide()
end

--- Zeichen knapp über dem Kopf; "sleep" zeigt ein Z.
function R:ShowEmote(id)
    local art, pet = EMOTE[id], E().gameState
    if not (art or id == "sleep") or not pet or not S():Get("showEmotes") then return end
    self._emote.tex:SetShown(art ~= nil)
    if art then self._emote.tex:SetTexture(art) end
    self._emote.fs:SetText(art and "" or "Z")
    local _, figure = PetData():GetPainted(pet.petType, pet.stage)
    local head = H / 2 + 10 + (PetData().FEET - 0.5 - figure.height) * PET_SIZE
    self._emote:ClearAllPoints()
    self._emote:SetPoint("CENTER", self._stage, "TOP", 0, -math.max(20, head - 24))
    self._emote:Show()
    self._emoteLeft = EMOTE_TIME
end

function R:Say(text)
    if not text or not S():Get("showSpeechBubble") then return end
    self._bubble.fs:SetText(text)
    self._bubble:SetHeight(math.max(34, self._bubble.fs:GetStringHeight() + 16))
    self._bubble:Show()
    self._bubbleLeft = BUBBLE_TIME
    E():PlaySoundEvent("comment")
end

function R:ShowComment(pet, context)
    if self._sleeping and context ~= "sleep" then self:ShowEmote("sleep"); return end
    self:Say(PetData():PickComment(pet.petType, context, pet.dominantTrait))
    self:ShowEmote(context)
end

function R:_Banner(text)
    self._bannerFS:SetText(text)
    self._bannerLeft = BANNER_TIME
end

function R:_ClearComm()
    self._bubble:Hide()
    self._emote:Hide()
    self._bannerFS:SetText("")
    self._bubbleLeft, self._emoteLeft, self._bannerLeft, self._joyLeft = 0, 0, 0, 0
end

--- Takt der Stube: Blase, Zeichen, Meldung und Bewegung klingen ab.
function R:Animate(dt)
    local function Count(key, done)
        local left = self[key] or 0
        if left <= 0 then return end
        self[key] = left - dt
        if self[key] <= 0 then done() end
    end
    Count("_bubbleLeft", function() self._bubble:Hide() end)
    Count("_emoteLeft", function() self._emote:Hide() end)
    Count("_bannerLeft", function() self._bannerFS:SetText("") end)
    Count("_joyLeft", function() end)
    self:_Face()
    if E().phase == "HOME" then self:_TickMotion(dt, W / 2, H / 2 + 10, PET_SIZE) end
end

-- ══════════════════════════════════════════════════════════════
--  ANSICHTEN
-- ══════════════════════════════════════════════════════════════

function R:_ShowView(view)
    UI().HideChoicePopup(self._stage)
    self:HideNameDialog()
    self:_ClearComm()
    for _, v in ipairs({ self._playPanel, self._gamePanel, self._adoptPanel, self._stallPanel,
        self._tripPanel, self._roomPanel, self._albumPanel }) do v:SetShown(v == view) end
    for _, f in pairs(self._fields) do f:SetShown(view == self._playPanel) end
    self:_DrawRoom(view == self._playPanel)
    if self._motion then self._motion = nil; self._petIcon:SetRotation(0) end
    if self._logoTex then self._logoTex:SetShown(view == nil) end
    if view ~= self._playPanel and view ~= self._gamePanel then self:_HidePet() end
    self._held, self._blocked = {}, {}
    self._keyFrame:EnableKeyboard(view == self._gamePanel)
    self._sleeping, self._footView = false, nil
    self:_RefreshControls()
end

function R:_Head(left, middle, right)
    self._headL:SetText(left or "")
    self._headM:SetText(middle or "")
    self._headR:SetText(right or "")
end

function R:EnterIdleState()
    if not self._keyFrame then return end
    self:_ShowView(nil)
    self:_Head()
    self:_SetFoot({})
end

function R:_StageText(pet)
    local G, stage = ArcadiaNexus.ATG_Growth, L(STAGE[pet.stage])
    if pet.stage == "ADULT" then return pet.title and (stage .. ": " .. pet.title) or stage end
    local text = string.format(L("lbl_progress"), stage, pet.careDays, pet.stage == "BABY" and G.YOUTH_DAYS or G.ADULT_DAYS)
    if pet.stage == "YOUTH" then text = text .. "\n" .. string.format(L("lbl_tends"), TraitLabel(G.Style(pet))) end
    return text
end

function R:_BondText(pet)
    local G = ArcadiaNexus.ATG_Growth
    local level = G.BondLevel(pet)
    local nextAt = G.BOND_STEPS[level + 1]
    if not nextAt then return string.format(L("lbl_bond_max"), level) end
    return string.format(L("lbl_bond"), level, pet.bond or 0, nextAt)
end

--- Aufgestellte Möbel; zu sehen nur in der Stube.
function R:_DrawRoom(on)
    local placed = on and S():Album().placed or {}
    for slot, tex in pairs(self._slotTex) do
        local def = Trips().Item(placed[slot])
        if def then tex:SetTexture(def.icon) end
        tex:SetShown(def ~= nil)
    end
end

function R:ShowHome(pet)
    self:_ShowView(self._playPanel)
    self:RefreshHUD(pet)
    if E().unreadable > 0 and not self._unreadableTold then
        self._unreadableTold = true
        self:_Banner(string.format(L("msg_unreadable"), E().unreadable))
    end
end

--- Kopfzeile, Balken und Hinweis auffrischen; ändert nie den Spielstand.
function R:RefreshHUD(pet)
    local Needs, now = ArcadiaNexus.ATG_Needs, E():Now()
    self:_Head(NameOf(pet), self:_StageText(pet), self:_BondText(pet))
    local back = Trips().IsBack(pet, now)
    local away = pet.trip ~= nil and not back
    if away then
        if self._petKey then self:_HidePet() end
    elseif not self._motion then
        self:_ShowPet(pet, W / 2, H / 2 + 10, PET_SIZE)
    end
    self._petBtn:SetShown(pet.trip == nil)
    local sleeping = not pet.trip and Needs.SleepState(pet, now) ~= nil
    self._sleeping = sleeping
    self._nightTex:SetShown(self._sleeping)
    self._bedTex:SetShown(self._sleeping)
    for _, def in ipairs(FIELDS) do
        local f, value = self._fields[def.kind], def.need and Needs.Get(pet, def.need, now)
        local locked = pet.trip or self._sleeping and def.kind ~= "sleep" or def.kind == "trick" and pet.stage == "BABY"
        if not value then
            local _, _, done = Trips().Tricks(pet)
            value = Needs.MAX * done / Trips().PRACTICE
        end
        f.fill:SetWidth(math.max(0.1, (FIELD_W - 16) * value / Needs.MAX))
        if not def.need then f.fill:SetVertexColor(0.35, 0.60, 0.90, 1)
        elseif value < Needs.LOW then f.fill:SetVertexColor(0.85, 0.25, 0.15, 1)
        elseif value < Needs.CONTENT then f.fill:SetVertexColor(0.90, 0.70, 0.20, 1)
        else f.fill:SetVertexColor(0.35, 0.75, 0.30, 1) end
        f:SetAlpha(locked and 0.45 or 1)
    end
    self._fields.sleep.label:SetText(L(self._sleeping and "btn_wake" or "btn_sleep"))
    local G, day = ArcadiaNexus.ATG_Growth, E():Day()
    local kinds = math.min(G.KINDS_PER_DAY, G.KindsToday(pet, day))
    if back then self._noteFS:SetText(string.format(L("state_back"), pet.name))
    elseif away then
        local minutes = math.ceil(Trips().TimeLeft(pet, now) / 60)
        self._noteFS:SetText(string.format(L("state_away"), pet.name, math.floor(minutes / 60), minutes % 60))
    elseif self._sleeping then self._noteFS:SetText(L("state_sleeping"))
    elseif kinds >= G.KINDS_PER_DAY then self._noteFS:SetText(L("lbl_today_done"))
    else self._noteFS:SetText(string.format(L("lbl_today"), kinds, G.KINDS_PER_DAY)) end
    local footView = back and "home_back" or away and "home_away" or "home"
    if self._footView ~= footView then
        self._footView = footView
        self:_SetFoot({
            back and { "btn_collect", function() E():CollectTrip() end }
                or away and { "btn_recall", function() R:AskRecall(E().gameState, function() E():RecallTrip() end) end }
                or { "btn_trip", function() E():OpenTrips() end },
            { "btn_room", function() E():OpenRoom() end },
            { "btn_album", function() E():OpenAlbum() end },
            { "btn_stall", function() E():OpenStall() end },
        })
    end
end

function R:_Ask(title, body, okKey, fn)
    local function close() UI().HideChoicePopup(R._stage) end
    local buttons = { { label = L(okKey), onClick = function() close(); if fn then fn() end end } }
    if fn then buttons[2] = { label = L("btn_cancel"), onClick = close } end
    UI().ShowChoicePopup({ parent = self._stage, width = 340, height = 180, title = title, body = body, buttons = buttons })
end

function R:AskRetire(petId)
    self:_Ask(L("btn_retire"), L("confirm_retire"), "btn_confirm", function() E():Retire(petId) end)
end

function R:AskRecall(pet, fn)
    self:_Ask(L("btn_recall"), string.format(L("confirm_recall"), pet.name), "btn_recall", fn)
end

--- Ein Tier wartet mit seinem Fund, bevor ein anderes einziehen darf.
function R:AskTripWaiting(pet, fn)
    self:_Ask(L("btn_trip"), string.format(L("state_back"), pet.name), "btn_ok", fn)
end

--- Fund zeigen: Name und Geschichte.
function R:OnTripBack(pet, out)
    local key = out.item and "item_" .. out.item or "find_" .. out.find
    local body = out.item and L("msg_new_item") or L(key .. "_story")
    if not out.new then body = body .. "\n\n" .. L("msg_known_find") end
    self:ShowEmote("evolved")
    self._joyLeft = EMOTE_TIME
    self:_Ask(string.format(L("msg_brought"), pet.name, L(key)), body, "btn_ok")
end

function R:ShowPetLimitPopup()
    self:_Ask(L("title_pet_limit"), string.format(L("msg_pet_limit"), ArcadiaNexus.ATG_Logic.MAX_PETS), "btn_ok")
end

function R:OnCareRefused(kind, reason)
    local pet = E().gameState
    if not pet then return end
    if reason == "asleep" then self:ShowEmote("sleep")
    elseif reason == "soon" then self:ShowEmote("pet")
    elseif reason == "young" or reason == "tired" then self:_Banner(string.format(L("msg_" .. reason), pet.name))
    elseif reason == "content" then self:_Banner(string.format(L("msg_content_" .. kind), pet.name)) end
end

function R:OnCared(kind, pet, out)
    self:RefreshHUD(pet)
    if kind ~= "sleep" then self._joyLeft = EMOTE_TIME end
    self:_Face()
    local news = {}
    if out.evolved then news[1] = string.format(L("msg_evolved_" .. out.evolved:lower()), pet.name, pet.title or "")
    elseif out.careDay then news[1] = L("msg_care_day") end
    if out.learned then news[#news + 1] = string.format(L("msg_learned"), pet.name, L("trick_" .. out.learned)) end
    if out.item then news[#news + 1] = string.format(L("msg_bond_item"), L("item_" .. out.item)) end
    if news[1] then self:_Banner(table.concat(news, "\n")) end
    if out.learned then self:PlayTrick(out.learned) end
    if out.evolved then self:ShowComment(pet, "evolved"); return end
    self:ShowComment(pet, COMMENT[kind])
end

-- ── Pflege-Spiele ─────────────────────────────────────────────
function R:ShowCareGame(care, pet)
    self:_ShowView(self._gamePanel)
    self._footView = "game"
    self:_SetFoot({ { "btn_cancel", function() E():CancelCare() end } })
    self._mouseX, self._mouseY = self:_Cursor()
    local wash = care.kind == "wash"
    self._gameY, self._gameSize = self:_FitPet(pet, wash and WASH_HEIGHT or GAME_HEIGHT, wash and WASH_FEET or GAME_FEET)
    if wash then self:_ShowPet(pet, ArcadiaNexus.ATG_WashGame.PET_X, self._gameY, self._gameSize)
    elseif care.kind == "trick" then self:_ShowPet(pet, W / 2, H / 2 + 20, TRICK_SIZE)
    else self:_ShowPet(pet, care.game.x, self._gameY, self._gameSize) end
    for _, tex in ipairs(self._itemTex) do tex:Hide() end
    for _, tex in ipairs(self._spotTex) do tex:Hide() end
    self._spongeTex:Hide()
    self._goalRing:Hide()
    self._beatRing:Hide()
    self:UpdateCareGame(care, 0)
end

local function Put(tex, frame, x, y)
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", frame, "TOPLEFT", x, -y)
    tex:Show()
end

-- Schwenken beim Fallen, nur Anzeige: Ausschlag (rad), Takt (rad/s), Weg zur Seite (px). Der Stiefel ist schwerer und träger.
local SWAY = { food = { 0.30, 3.6, 5 }, treat = { 0.34, 4.2, 6 }, boot = { 0.20, 2.6, 3 } }

function R:_DrawCatch(g, pet)
    self:_WalkPet(g.x)
    for i, tex in ipairs(self._itemTex) do
        local item = g.items[i]
        if item then
            tex:SetTexture(item.kind == "treat" and ART.treat .. pet.petType:lower() or ART[item.kind])
            local sway = SWAY[item.kind]
            local swing = math.sin((item.y / item.vy) * sway[2] + item.x)   -- item.x: Nicht alles schwenkt im Gleichtakt
            tex:SetRotation(swing * sway[1])
            Put(tex, self._gamePanel, item.x + swing * sway[3], item.y)
        else
            tex:Hide()
        end
    end
    self._scoreFS:SetText(string.format(L("lbl_caught"), g.caught))
end

function R:_DrawWash(g)
    local C = ArcadiaNexus.ATG_WashGame
    local shake = g.mode == "shake" and math.sin(g.t * 45) * 9 or g.mode == "warn" and math.sin(g.t * 30) * 2 or 0
    self:_PlacePet(C.PET_X + shake, self._gameY, self._gameSize)
    for i, spot in ipairs(g.spots) do
        local tex = self._spotTex[i]
        if spot.dirt > 0 then
            tex:SetAlpha(0.3 + 0.7 * spot.dirt)
            Put(tex, self._gamePanel, spot.x + shake, spot.y)
        else
            tex:Hide()
        end
    end
    self._spongeTex:SetAlpha(g.scrub and 1 or 0.75)
    Put(self._spongeTex, self._gamePanel, g.x, g.y)
    self._scoreFS:SetText(string.format(L("lbl_clean"), C.CleanCount(g), C.SPOTS))
end

function R:_DrawBall(g)
    self:_WalkPet(g.x)
    local tex = self._itemTex[1]
    tex:SetTexture(ART.ball)
    tex:SetRotation(-g.angle)   -- der Client dreht gegen den Uhrzeigersinn
    Put(tex, self._gamePanel, g.bx, g.by)
    self._scoreFS:SetText(string.format(L("lbl_hits"), g.hits))
end

function R:_DrawTrick(g, pet, dt)
    local C, x, y = ArcadiaNexus.ATG_TrickGame, W / 2, H / 2 + 20
    for _, event in ipairs(g.events) do
        if event.type ~= "miss" then
            local _, trick = Trips().Tricks(pet)
            self:PlayTrick(event.type == "perfect" and trick or "hop")
        end
    end
    self:_TickMotion(dt, x, y, TRICK_SIZE)
    local radius = C.Radius(g)
    self._goalRing:SetSize(C.R_GOAL * RING_EDGE, C.R_GOAL * RING_EDGE)
    Put(self._goalRing, self._gamePanel, x, y)
    if radius then
        self._beatRing:SetSize(radius * RING_EDGE, radius * RING_EDGE)
        Put(self._beatRing, self._gamePanel, x, y)
    else
        self._beatRing:Hide()
    end
    self._scoreFS:SetText(string.format("%d / %d", g.n, C.RINGS))
end

function R:UpdateCareGame(care, dt)
    local g, kind = care.game, care.kind
    self:_Face(care.done ~= nil)
    if kind == "feed" then self:_DrawCatch(g, E().gameState)
    elseif kind == "ball" then self:_DrawBall(g)
    elseif kind == "trick" then self:_DrawTrick(g, E().gameState, dt)
    else self:_DrawWash(g) end
    for i, tex in ipairs(self._starTex) do
        local won = care.done and i <= g.stars
        tex:SetDesaturated(not won)
        tex:SetVertexColor(won and 1 or 0.35, won and 1 or 0.35, won and 1 or 0.35, 1)
        tex:SetShown(care.done ~= nil)
    end
    self._timeFS:SetText(string.format("%d s", math.ceil(CareModule(kind).TimeLeft(g))))
    if care.ready then
        self._bigFS:SetText(L("game_" .. care.kind))
        self._hintFS:SetText(L("hint_" .. care.kind))
    elseif care.done then
        self._bigFS:SetText("")
        self._hintFS:SetText(L("lbl_stars_" .. g.stars))
    else
        local text = ""
        if kind == "wash" and g.mode ~= "calm" then text = L(g.mode == "warn" and "wash_warn" or "wash_shake")
        elseif kind == "trick" and g.pause then text = L("beat_" .. g.last)
        elseif kind == "ball" and g.wait then text = L("ball_drop") end
        self._bigFS:SetText(text)
        self._hintFS:SetText("")
    end
end

-- ── Ausflug, Zuhause, Album ───────────────────────────────────
function R:ShowTrips(pet)
    self:_ShowView(self._tripPanel)
    self._footView = "trips"
    self:_Head(NameOf(pet), L("title_trips"))
    self._tripHint:SetText(L("lbl_trip_hint"))
    for len, card in pairs(self._tripCards) do
        local ok, reason = Trips().CanStart(pet, len, E():Now())
        card.reason = reason
        card.name:SetText(L("trip_" .. len))
        card.info:SetText(ok and L("trip_" .. len .. "_info") or reason == "young" and string.format(L("lbl_trip_from"), L(STAGE[Trips().LEN[len].stage]))
            or string.format(L("msg_" .. reason), pet.name))
        card:SetAlpha(ok and 1 or 0.5)
    end
    self:_SetFoot({ { "btn_back", function() E():CloseView() end } })
end

function R:_ChooseTrip(len)
    local ok = E():StartTrip(len)
    if not ok and self._tripCards[len].reason then self:_Banner(self._tripCards[len].info:GetText()) end
end

function R:ShowRoom()
    self:_ShowView(self._roomPanel)
    self._footView = "room"
    local album, owned = S():Album(), 0
    for _, def in ipairs(Trips().ITEMS) do
        local card, has = self._roomCards[def.id], album.items[def.id]
        if has then owned = owned + 1 end
        card.icon:SetTexture(has and def.icon or QUESTION)
        card.name:SetText(has and L("item_" .. def.id) or "???")
        card.info:SetText(has and (album.placed[def.slot] == def.id and L("lbl_placed") or L("lbl_stored"))
            or def.bond and string.format(L("lbl_from_bond"), def.bond) or L("lbl_from_trip"))
        card:SetAlpha(has and 1 or 0.55)
    end
    self:_Head(L("btn_room"), L("lbl_room_hint"), string.format("%d / %d", owned, #Trips().ITEMS))
    self:_SetFoot({ { "btn_back", function() E():CloseView() end } })
end

--- petType: Seite, die zuerst aufgeschlagen wird.
function R:ShowAlbum(petType)
    self:_ShowView(self._albumPanel)
    self._footView = "album"
    for i, id in ipairs(PetData().adoptionOrder) do
        if id == petType then self._albumPage = i end
    end
    self:_DrawAlbum()
    self:_SetFoot({
        { "btn_prev", function() R:_TurnPage(-1) end },
        { "btn_next", function() R:_TurnPage(1) end },
        { "btn_back", function() E():CloseView() end },
    })
end

function R:_TurnPage(step)
    self._albumPage = (self._albumPage - 1 + step) % #PetData().adoptionOrder + 1
    self:_DrawAlbum()
end

function R:_DrawAlbum()
    local album, petType, total = S():Album(), PetData().adoptionOrder[self._albumPage], 0
    local seen, adult = album.stages[petType] or {}, album.adults[petType]
    for _, page in ipairs(self._albumStages) do
        if seen[page.stage] then PetData():SetIcon(page.tex, petType, page.stage)
        else page.tex:SetTexture(QUESTION); page.tex:SetTexCoord(0, 1, 0, 1) end
        page.tex:SetAlpha(seen[page.stage] and 1 or 0.4)
        page.label:SetText(L(STAGE[page.stage]))
    end
    self._albumFS:SetText(adult and string.format(L("lbl_first_adult"), adult.name, adult.trait and TraitLabel(adult.trait) or "-") or L("lbl_no_adult"))
    local row = 0
    for _, def in ipairs(Trips().FINDS) do
        local n = album.finds[def.id]
        if n then total = total + 1 end
        if def.home == petType then
            row = row + 1
            local view = self._albumRows[row]
            view.icon:SetTexture(n and def.icon or QUESTION)
            view.icon:SetAlpha(n and 1 or 0.4)
            view.name:SetText(n and (L("find_" .. def.id) .. (n > 1 and "  ×" .. n or "")) or "???")
            view.story:SetText(n and L("find_" .. def.id .. "_story") or L("lbl_find_tier_" .. def.tier))
        end
    end
    self:_Head(L("btn_album"), L(PetData().types[petType].localeKey) .. "\n" .. L("home_" .. petType:lower()),
        string.format(L("lbl_finds"), total, #Trips().FINDS))
end

-- ── Adoption ──────────────────────────────────────────────────
function R:ShowAdoption()
    self:_ShowView(self._adoptPanel)
    self._footView = "adopt"
    self:_Head(L("btn_new_pet"), L("state_adopting"))
    self:_SetFoot(S():HasAnyPets() and { { "btn_back", function() E():OpenStall() end } } or {})
end

-- ── Stall ─────────────────────────────────────────────────────
function R:ShowStall()
    self:_ShowView(self._stallPanel)
    self._footView = "stall"
    self._stallDetail:Hide()
    self._stallHolder:Show()
    local pets, homeId = S():GetPets(), S():GetHomeId()
    self:_Head(L("lbl_stall"), E().unreadable > 0 and string.format(L("msg_unreadable"), E().unreadable) or L("lbl_stall_hint"),
        string.format("%d / %d", S():CountPets(), ArcadiaNexus.ATG_Logic.MAX_PETS))
    for i, row in ipairs(self._stallRows) do
        local pet = pets[i]
        row.petId = pet and pet.id
        if pet then
            PetData():SetIcon(row.icon, pet.petType, pet.stage)
            row.name:SetText(NameOf(pet))
            row.info:SetText(L(PetData().types[pet.petType].localeKey) .. ", " .. L(STAGE[pet.stage] or "stage_adult"))
            row.where:SetText(L(pet.status == "retired" and "lbl_retired" or pet.id == homeId and "lbl_home" or "lbl_resting"))
        end
        row:SetShown(pet ~= nil)
    end
    self._stallChild:SetHeight(math.max(1, #pets) * ROW_H)
    if UI().UpdateScrollbar then UI().UpdateScrollbar(self._stallScroll, self._stallChild) end
    local foot = { { "btn_new_pet", function() E():EnterAdopting() end }, { "btn_album", function() E():OpenAlbum() end } }
    if homeId then foot[3] = { "btn_back", function() E():Back() end } end
    self:_SetFoot(foot)
end

function R:ShowStallDetail(petId)
    local pet = petId and S():GetPet(petId)
    if not pet or E().phase ~= "STALL" then return end
    local retired = pet.status == "retired"
    self._stallHolder:Hide()
    self._stallDetail:Show()
    self:_ShowPet(pet, 140, H / 2, 240)
    self:_Head(NameOf(pet), pet.title or "", retired and L("lbl_retired") or self:_BondText(pet))
    local c, lines = pet.traitCounters or {}, {}
    local function Line(key, value) lines[#lines + 1] = string.format("|cffe6bf4d%s:|r %s", L(key), value) end
    Line("lbl_species", L(PetData().types[pet.petType].localeKey))
    if retired then
        Line("lbl_stage", L(STAGE[pet.stage] or "stage_adult"))
        Line("lbl_retired_on", pet.retiredAtText or "-")
    else
        Line("lbl_stage", (self:_StageText(pet):gsub("\n", "\n    ")))
    end
    local traits = TraitList(pet)
    if traits ~= "" then Line("lbl_traits", traits) end
    local learned, tricks = Trips().Tricks(pet), {}
    for i = 1, learned do tricks[i] = L("trick_" .. Trips().TRICKS[i]) end
    if learned > 0 then Line("lbl_tricks", table.concat(tricks, ", ")) end
    lines[#lines + 1] = ""
    for _, key in ipairs({ "fed", "washed", "petted", "slept", "played", "trained", "healed" }) do
        if (c[key] or 0) > 0 then Line("lbl_" .. key, c[key]) end
    end
    self._detailFS:SetText(table.concat(lines, "\n"))
    local foot = {}
    if not retired then foot[1] = { "btn_care", function() E():GoHome(petId) end } end
    if E():CanRetire(petId) then foot[#foot + 1] = { "btn_retire", function() R:AskRetire(petId) end } end
    foot[#foot + 1] = { "title_release", function()
        R:_Ask(L("title_release"), string.format(L("confirm_release"), pet.name), "title_release", function() E():ReleasePet(petId) end)
    end }
    foot[#foot + 1] = { "btn_back", function() E():OpenStall() end }
    self:_SetFoot(foot)
end

ArcadiaNexus.RegisterGame({ save = { collection = true },
    gameOfDay = false,   -- Pflege gibt keine XP, nur der Ruhestand (PLAN_HUB_FEINSCHLIFF E-HF2)
    id        = GAME_ID,
    label     = "Azeroth's Tiny Guardians",
    category  = "IDLE",
    renderer  = "ATG_Renderer",
    engine    = "ATG_Engine",
    container = "_atgContainer",
    logo      = ART.logo,
    xp        = 10,
    -- Gamepad: überall Fokus-Navigation, nur im Pflege-Spiel die Tasten des Spiels.
    input = {
        actions = {
            { id = "LEFT",   key = "LEFT",   pad = "PADDLEFT",  hold = true, labelKey = "pad_action_left" },
            { id = "RIGHT",  key = "RIGHT",  pad = "PADDRIGHT", hold = true, labelKey = "pad_action_right" },
            { id = "UP",     key = "UP",     pad = "PADDUP",    hold = true, labelKey = "pad_action_up" },
            { id = "DOWN",   key = "DOWN",   pad = "PADDDOWN",  hold = true, labelKey = "pad_action_down" },
            { id = "SCRUB",  key = "SPACE",  pad = "PAD1",      hold = true, labelKey = "pad_action_scrub" },
            { id = "CANCEL", key = "CANCEL", pad = "PAD2",      labelKey = "pad_action_cancel" },
        },
        send = function(key, down)
            local renderer = ArcadiaNexus.ATG_Renderer
            if key == "CANCEL" then
                if down then ArcadiaNexus.ATG_Engine:CancelCare() end
            elseif down then renderer:_KeyDown(key) else renderer:_KeyUp(key) end
        end,
        focus = { when = function() return ArcadiaNexus.ATG_Engine.phase ~= "GAME" end },
    },
})

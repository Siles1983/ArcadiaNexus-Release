--[[
    ArcadiaNexus
    Games/AzerothConquest/Renderer.lua
    Kartentisch der Admiralität (docs/GDD/AzerothConquest/01_GDD.md)

    Aufbau von hinten nach vorn: Kartentisch (azc_table, mit Schildern und Kajüte) und zwei Seekarten, Schaltflächen der
    Felder, Schiffe, Feldzeichen, Geisterschiff und Fadenkreuz, Effekte, Knöpfe, Rahmen, Kopfzeile. Dialoge liegen darüber.

    Seite 1 ist die eigene Karte, Seite 2 die gegnerische. Verborgene Schiffe der Seite 2 bekommen bis zum Spielende
    weder Bild noch Lage (RenderBoard). Welcher Schuss neu ist, folgt aus dem Zustand (OnShotFired); nach dem Laden
    kommt nur AC_GAME_STARTED, darum löst ein Spielstand nie Effekte aus.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AC_Renderer = {}
local R = ArcadiaNexus.AC_Renderer

local Animate, StopAnimation = ArcadiaNexus.GameLoop.Animate, ArcadiaNexus.GameLoop.StopAnimation
local _dialogGuard = ArcadiaNexus.TimerGuard.New()

local SIZE, FLEET = 10, 5

local CFG = {
    -- Öffnung des Fensters auf der Leinwand, alle Lagen darunter gelten in der Öffnung
    field_x     = 20,
    field_y     = 36,
    field_w     = 560,
    field_h     = 436,
    frame_w     = 620,           -- Rahmen um das ganze Fenster
    frame_h     = 514,
    map_x       = { 24, 300 },   -- Seekarten: linke obere Ecke
    map_y       = 40,
    cell        = 25,
    label_y     = 14,            -- „Dein Feld“, „Gegner“
    letter_y    = 30,
    number_x    = -10,           -- ab der Karte
    sign_x      = { 10, 350 },   -- Schilder unter den Karten
    sign_y      = 300,
    sign_w      = 200,
    sign_h      = 128,
    small       = 18,            -- Restflotte: Feldmaß, Reihen und Lücke
    small_y     = { 30, 58 },
    small_gap   = 10,
    strike      = 2,
    shot_y      = 96,
    foe_x       = 280,           -- Gegner: Mitte und Unterkante des Bilds
    foe_y       = 430,
    foe         = 130,
    breath      = 0.02,          -- so viel höher wird er beim Einatmen, die Unterkante bleibt stehen
    breath_time = 3.4,
    move_time   = 0.45,          -- Nicken und Wackeln
    nod         = 0.05,
    shake       = 4,
    flicker     = 0.04,
    ghost_alpha = 0.55,
    cross       = 5,             -- kleines Kreuz im ungültigen Geisterschiff: halbe Breite
    fx_time     = 0.5,
    smoke_time  = 0.8,
    splash      = 50,
    blast       = 60,
    glow        = 110,
    smoke       = 52,
    spark       = 14,
    sparks      = 6,
    dialog_in   = 1.2,           -- so viel später kommt der Ergebnisdialog; gebucht ist dann längst
    head_y      = 235,           -- Mitte der Kopfzeile, ab Mitte der Leinwand
    head_w      = 500,
    logo        = 270,
    dd_w        = 120,
    btn_w       = 144,
    btn_h       = 32,
    act_w       = 164,           -- Knöpfe der Aufstellung
    act_h       = 28,
}

local CLR_HEAD  = { 1.00, 0.91, 0.69 }
local CLR_LABEL = { 1.00, 0.83, 0.42 }
local CLR_COORD = { 0.91, 0.84, 0.66 }
local CLR_GOOD  = { 0.40, 1.00, 0.55 }
local CLR_BAD   = { 1.00, 0.45, 0.35 }
local CLR_LINE  = { 0.85, 0.76, 0.63 }
local CHART     = { { 1, 1, 1 }, { 0.78, 0.86, 1 } }   -- Karte des Gegners kühler
local SUNK, SUNK_SMALL = 0.40, 0.38                     -- versenkt: so dunkel

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\Games\\AzerothConquest\\assets\\"
local LOGO  = ASSET .. "azc_logo"
local FONT  = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- Symbolname des Schiffs (Logic:GetShipDefinitions) → Bild. Die Namen sind nur noch Schlüssel.
local SHIP_TILES = {
    ["achievement_fleet_admiral"]         = { "azc_ship_5" },
    ["ability_vehicle_siegeenginecannon"] = { "azc_ship_4" },
    ["inv_misc_enggizmos_32"]             = { "azc_ship_3a", "azc_ship_3b" },   -- ungerade ID → a, gerade → b
    ["inv_misc_cannon_01"]                = { "azc_ship_2" },
}
local MARKS   = { HIT = "azc_mark_fire", MISS = "azc_mark_ring", SUNK = "azc_mark_wreck" }
local PRELOAD = { "azc_ship_5", "azc_ship_4", "azc_ship_3a", "azc_ship_3b", "azc_ship_2", "azc_mark_fire", "azc_mark_ring",
    "azc_mark_wreck", "azc_aim", "azc_fx_splash", "azc_fx_blast", "azc_fx_smoke", "azc_fx_glow", "azc_fx_spark",
    "azc_admiral_easy", "azc_admiral_normal", "azc_admiral_hard" }
-- Restflotte: Schiffe je Reihe, als Nummer in board.ships
local FLEET_ROWS   = { { 1, 2 }, { 3, 4, 5 } }
local FLEET_LENGTH = { 5, 4, 3, 3, 2 }
local FLEET_NAMES  = { { 5, "fleet_fortress" }, { 4, "fleet_galleon" }, { 3, "fleet_zeppelin" }, { 2, "fleet_gunboat" } }

-- State-Felder
R.frame          = nil
R.state          = "IDLE"
R._fieldFrame    = nil
R._logoTex       = nil
R._controlsFrame = nil
R._startBtn      = nil
R._randomBtn     = nil
R.grids          = { {}, {} }    -- [seite][zeile][spalte] = { frame = Schaltfläche, mark = Feldzeichen }
R.hoverR         = nil           -- Feld unter der Maus beim Aufstellen
R.hoverC         = nil
R.keyFrame       = nil

local function Text() return ArcadiaNexus.GetLocaleTable("AZEROTHCONQUEST") end

local function SetArt(tex, name) tex:SetTexture(ASSET .. name, "CLAMP", "CLAMP", "TRILINEAR") end

local function Art(parent, layer, name, sub)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    if name then SetArt(tex, name) end
    return tex
end

local function Label(parent, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetFont(FONT, size, "")
    fs:SetTextColor(color[1], color[2], color[3])
    return fs
end

--- Mitte eines Felds, ab der linken oberen Ecke der Öffnung (y nach unten).
local function CellCenter(side, r, c)
    return CFG.map_x[side] + (c - 0.5) * CFG.cell, CFG.map_y + (r - 0.5) * CFG.cell
end

--- Bildmitte auf einen Punkt der Öffnung setzen.
function R:_At(region, x, y)
    region:ClearAllPoints()
    region:SetPoint("CENTER", self._fieldFrame, "TOPLEFT", x, -y)
end

function R:_Layer(level, parent)
    local f = CreateFrame("Frame", nil, parent or self._fieldFrame)
    f:SetAllPoints(self._fieldFrame)
    f:SetFrameLevel(self._fieldFrame:GetFrameLevel() + level)
    return f
end

-- ============================================================
-- INIT
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    self:_CreateField()
    self:_CreateMaps()
    self:_CreateGhost()
    self:_CreateFoe()
    self:_CreateFleets()
    self:_CreateEffects()
    self:_CreateControls()
    self:_CreatePlacementControls()
    self:_CreateKeyFrame()
    self:EnterIdleState()

    local Engine = ArcadiaNexus.Engine
    Engine:On("AC_GAME_STARTED",      function(state)  R:OnGameStarted(state)      end)
    Engine:On("AC_PLACEMENT_UPDATED", function(state)  R:OnPlacementUpdated(state) end)
    Engine:On("AC_BATTLE_STARTED",    function(state)  R:OnBattleStarted(state)    end)
    Engine:On("AC_SHOT_FIRED",        function(state)  R:OnShotFired(state)        end)
    Engine:On("AC_GAME_OVER",         function(result) R:OnGameOver(result)        end)
    Engine:On("AC_GAME_STOPPED",      function()       R:EnterIdleState()          end)
    Engine:On("AC_INVALID_SAVE", function() end)
    Engine:On("AC_PLACEMENT_INVALID", function() R:ShowPlacementError("placement_invalid") end)
    Engine:On("AC_PLACEMENT_FAILED", function() R:ShowPlacementError("placement_failed") end)
end

-- ============================================================
-- MAIN FRAME
-- ============================================================
function R:_CreateMainFrame()
    if self.frame then return end
    local gamesPanel = ArcadiaNexus.UI.Hub and ArcadiaNexus.UI.Hub.GetGamesPanel
        and ArcadiaNexus.UI.Hub.GetGamesPanel()
    if not gamesPanel then return end

    local viewport = ArcadiaNexus.UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_AC_Container",
        designW   = 600,
        designH   = 498,
    })
    local f = viewport.outer
    f:Hide()
    self.frame = f
    self._canvas = viewport.canvas
    if _G.ArcadiaNexus then _G.ArcadiaNexus._acContainer = f end

    f:SetScript("OnHide", function()
        ArcadiaNexus.GameSession:HandleRendererHide("AZEROTHCONQUEST", ArcadiaNexus.AC_Engine, function(E)
            if E.activeGame then
                E:StopGame()
            end
        end)
    end)
end

-- ============================================================
-- KARTENTISCH, LOGO, KOPFZEILE
-- ============================================================
function R:_CreateField()
    local canvas = self._canvas
    local field = CreateFrame("Frame", nil, canvas)
    field:SetSize(CFG.field_w, CFG.field_h)
    field:SetPoint("TOPLEFT", canvas, "TOPLEFT", CFG.field_x, -CFG.field_y)
    self._fieldFrame = field

    -- Vorab laden: Alle Bilder liegen einmal verdeckt hinter dem deckenden Tisch, so wartet kein Wechsel auf eine Datei.
    for _, name in ipairs(PRELOAD) do
        local tex = Art(field, "BACKGROUND", name, -8)
        tex:SetSize(64, 64)
        tex:SetPoint("CENTER", field, "CENTER", 0, 0)
    end
    Art(field, "BACKGROUND", "azc_table", 0):SetAllPoints(field)

    local map = SIZE * CFG.cell
    for side = 1, 2 do
        local chart = Art(field, "BORDER", "azc_chart")
        chart:SetSize(map, map)
        chart:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.map_x[side], -CFG.map_y)
        chart:SetVertexColor(CHART[side][1], CHART[side][2], CHART[side][3], 1)
    end

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(field, LOGO, {
        w = CFG.logo, h = CFG.logo, x = 0, y = CFG.field_h / 2 - CFG.map_y - map / 2,
    })

    local border = CreateFrame("Frame", nil, canvas)
    border:SetSize(CFG.frame_w, CFG.frame_h)
    border:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    border:SetFrameLevel(field:GetFrameLevel() + 10)
    Art(border, "ARTWORK", "azc_frame"):SetAllPoints(border)
    self._borderFrame = border

    local head = CreateFrame("Frame", nil, canvas)
    head:SetAllPoints(canvas)
    head:SetFrameLevel(field:GetFrameLevel() + 11)
    self._headFS = head:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self._headFS:SetPoint("CENTER", canvas, "CENTER", 0, CFG.head_y)
    self._headFS:SetWidth(CFG.head_w)
end

--- Kopfzeile: immer genau eine Meldung.
function R:_Head(text, color)
    color = color or CLR_HEAD
    self._headFS:SetText(text)
    self._headFS:SetTextColor(color[1], color[2], color[3])
end

-- ============================================================
-- SEEKARTEN: Koordinaten, Felder, Schiffe, Zeichen
-- ============================================================
local function CreateCell(parent, side, r, c)
    local cell = CreateFrame("Button", nil, parent)
    cell:SetSize(CFG.cell, CFG.cell)
    cell._acSide, cell._acRow, cell._acCol = side, r, c
    cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cell:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            R:RotatePlacement()
        elseif button == "LeftButton" then
            R:OnCellClick(self._acSide, self._acRow, self._acCol)
        end
    end)
    cell:SetScript("OnEnter", function(self) R:OnCellEnter(self._acSide, self._acRow, self._acCol) end)
    cell:SetScript("OnLeave", function(self) R:OnCellLeave(self._acSide) end)
    return cell
end

function R:_CreateMaps()
    local field = self._fieldFrame
    self._mapFrame  = self:_Layer(2)   -- alles, was nur im Spiel zu sehen ist
    self._shipFrame = self:_Layer(3, self._mapFrame)
    self._markFrame = self:_Layer(4, self._mapFrame)
    self._ships = { {}, {} }
    for side = 1, 2 do
        local x, title = CFG.map_x[side], Label(self._mapFrame, 12, CLR_LABEL)
        self:_At(title, x + SIZE * CFG.cell / 2, CFG.label_y)
        title:SetText(Text()[side == 1 and "label_player" or "label_enemy"])
        for i = 1, SIZE do
            local cx, cy = CellCenter(side, i, i)
            local letter, number = Label(self._mapFrame, 9, CLR_COORD), Label(self._mapFrame, 9, CLR_COORD)
            letter:SetText(string.char(64 + i))
            number:SetText(tostring(i))
            self:_At(letter, cx, CFG.letter_y)
            self:_At(number, x + CFG.number_x, cy)
        end
        for r = 1, SIZE do
            self.grids[side][r] = {}
            for c = 1, SIZE do
                local cell = CreateCell(self._mapFrame, side, r, c)
                cell:SetPoint("TOPLEFT", field, "TOPLEFT", x + (c - 1) * CFG.cell, -(CFG.map_y + (r - 1) * CFG.cell))
                local mark = Art(self._markFrame, "ARTWORK")
                mark:SetSize(CFG.cell, CFG.cell)
                self:_At(mark, CellCenter(side, r, c))
                mark:Hide()
                self.grids[side][r][c] = { frame = cell, mark = mark }
            end
        end
        for id = 1, FLEET do
            local ship = Art(self._shipFrame, "ARTWORK")
            ship:Hide()
            self._ships[side][id] = ship
        end
    end
    self._fires = {}
    self._mapFrame:Hide()
end

--- Bildname eines Schiffs; die Zeppelin-Variante folgt aus der Nummer.
local function ShipArt(icon, id)
    local tiles = SHIP_TILES[icon]
    return tiles and (tiles[2] and id % 2 == 0 and tiles[2] or tiles[1])
end

--- Schiff auf die Karte legen. Gemalt ist es mit dem Bug nach rechts; senkrecht dreht SetTexCoord es um 90° im
--- Uhrzeigersinn, der Bug zeigt nach unten. `shown` Felder ab dem Heck sind zu sehen (über den Rand: nur der Teil auf der Karte).
function R:_LayShip(tex, side, name, r, c, horiz, length, shown)
    local long, part = shown * CFG.cell, shown / length
    local x, y = CellCenter(side, r, c)
    SetArt(tex, name)
    if horiz then
        tex:SetTexCoord(0, 0, 0, 1, part, 0, part, 1)
        tex:SetSize(long, CFG.cell)
        x = x + (shown - 1) * CFG.cell / 2
    else
        tex:SetTexCoord(0, 1, part, 1, 0, 0, part, 0)
        tex:SetSize(CFG.cell, long)
        y = y + (shown - 1) * CFG.cell / 2
    end
    self:_At(tex, x, y)
    tex:Show()
end

function R:SetMarker(side, r, c, kind)
    local mark = self.grids[side][r][c].mark
    if mark._kind ~= kind then
        mark._kind = kind
        if kind then SetArt(mark, MARKS[kind]) end
        mark:SetSize(CFG.cell, CFG.cell)
        mark:SetShown(kind ~= nil)
    end
    if kind == "HIT" then self._fires[#self._fires + 1] = mark end
end

--- Eine Karte zeichnen. `reveal`: auch unversenkte Schiffe zeigen (eigene Karte, Gegner erst nach dem Ende).
function R:RenderBoard(side, board, reveal)
    for r = 1, SIZE do
        for c = 1, SIZE do
            local kind
            if board.hits[r][c] then
                local ship = board.ships[board.cells[r][c]]
                kind = not ship and "MISS" or ship.sunk and "SUNK" or "HIT"
            end
            self:SetMarker(side, r, c, kind)
        end
    end
    for id = 1, FLEET do
        local tex, ship = self._ships[side][id], board.ships[id]
        local name = ship and (reveal or ship.sunk) and ShipArt(ship.icon, id)
        if name then
            self:_LayShip(tex, side, name, ship.startR, ship.startC, ship.horizontal, ship.length, ship.length)
            local v = ship.sunk and SUNK or 1
            tex:SetVertexColor(v, v, v, 1)
        elseif tex:IsShown() then
            tex:Hide()
            tex:SetTexture(nil)
            tex:ClearAllPoints()
        end
    end
end

function R:RenderBoards(state)
    self._fires = {}
    self:RenderBoard(1, state.playerBoard, true)
    self:RenderBoard(2, state.aiBoard, state.gameOver)
    self:_UpdateFlicker()
end

--- Feuer flackert: eine Animation für alle, jede Flamme mit eigenem Takt.
function R:_UpdateFlicker()
    StopAnimation(self._markFrame)
    if #self._fires == 0 then return end
    local t = 0
    Animate(self._markFrame, function(dt)
        t = t + dt
        for i, mark in ipairs(self._fires) do
            local s = CFG.cell * (1 + CFG.flicker * math.sin(t * 9 + i * 1.7))
            mark:SetSize(s, s)
        end
    end)
end

-- ============================================================
-- GEISTERSCHIFF, FADENKREUZ
-- ============================================================
function R:_CreateGhost()
    local f = self:_Layer(5)
    self._ghost = Art(f, "ARTWORK")
    self._ghost:Hide()
    self._crosses = {}
    for i = 1, FLEET do
        local pair = {}
        for k = 1, 2 do
            local line = f:CreateLine(nil, "OVERLAY")
            line:SetColorTexture(1, 0.93, 0.85, 1)
            line:SetThickness(2)
            line:Hide()
            pair[k] = line
        end
        self._crosses[i] = pair
    end
    self._aim = Art(f, "OVERLAY", "azc_aim")
    self._aim:SetSize(CFG.cell, CFG.cell)
    self._aim:Hide()
end

function R:ClearGhost()
    self._ghost:Hide()
    for _, pair in ipairs(self._crosses) do
        pair[1]:Hide()
        pair[2]:Hide()
    end
end

--- Nächstes Schiff unter der Maus: passt es, halb durchsichtig; sonst rot und mit einem kleinen Kreuz auf jedem Feld.
function R:UpdateGhost(state)
    self:ClearGhost()
    local ship, r, c = state.currentShip, self.hoverR, self.hoverC
    if not r or not ship then return end
    local horiz = state.placementHoriz
    local shown = math.min(ship.length, SIZE + 1 - (horiz and c or r))
    self:_LayShip(self._ghost, 1, ShipArt(ship.icon, state.shipsPlaced + 1), r, c, horiz, ship.length, shown)
    if ArcadiaNexus.AC_Logic:IsValidPlacement(state.playerBoard, r, c, ship.length, horiz) then
        self._ghost:SetVertexColor(1, 1, 1, CFG.ghost_alpha)
        return
    end
    self._ghost:SetVertexColor(1, 0.35, 0.30, 0.75)
    for i = 1, shown do
        local x, y = CellCenter(1, r + (horiz and 0 or i - 1), c + (horiz and i - 1 or 0))
        for k, line in ipairs(self._crosses[i]) do
            local d = k == 1 and CFG.cross or -CFG.cross
            line:SetStartPoint("TOPLEFT", self._fieldFrame, x - CFG.cross, -(y - d))
            line:SetEndPoint("TOPLEFT", self._fieldFrame, x + CFG.cross, -(y + d))
            line:Show()
        end
    end
end

--- Fadenkreuz nur in deinem Zug und nur auf einem unbeschossenen Feld.
function R:_UpdateAim()
    local game, r, c = ArcadiaNexus.AC_Engine.activeGame, self._aimR, self._aimC
    local on = r and game and self.state == "BATTLE" and not game.gameOver and game.turnPhase == "PLAYER_TURN"
        and not game.aiBoard.hits[r][c]
    if on then self:_At(self._aim, CellCenter(2, r, c)) end
    self._aim:SetShown(on and true or false)
end

function R:OnCellEnter(side, r, c)
    if side == 2 then
        self._aimR, self._aimC = r, c
        self:_UpdateAim()
    elseif self.state == "PLACEMENT" then
        self.hoverR, self.hoverC = r, c
        local game = ArcadiaNexus.AC_Engine.activeGame
        if game then
            local state = game:GetBoardState()
            self:UpdateGhost(state)
            self:UpdatePlacementHint(state)
        end
    end
end

function R:OnCellLeave(side)
    if side == 2 then
        self._aimR, self._aimC = nil, nil
        self:_UpdateAim()
    else
        self.hoverR, self.hoverC = nil, nil
        self:ClearGhost()
    end
end

function R:OnCellClick(side, r, c)
    if self.state == "PLACEMENT" and side == 1 then
        ArcadiaNexus.AC_Engine:HandlePlacement(r, c)
    elseif self.state == "BATTLE" and side == 2 then
        ArcadiaNexus.AC_Engine:HandleShot(r, c)
    end
end

-- ============================================================
-- GEGNER
-- ============================================================
function R:_CreateFoe()
    local f = self:_Layer(2)
    self._foeFrame = f
    self._foe = Art(f, "ARTWORK")
    self._foe:SetSize(CFG.foe, CFG.foe)
    self._foe:SetPoint("BOTTOM", self._fieldFrame, "TOPLEFT", CFG.foe_x, -CFG.foe_y)

    -- Atmen: Das Bild hängt an der Unterkante, darum bleiben die Arme auf der Tischkante. Nicken und Wackeln kommen dazu.
    local t = 0
    Animate(f, function(dt)
        t = (t + dt) % CFG.breath_time
        local high, x = CFG.breath * (1 - math.cos(t / CFG.breath_time * 2 * math.pi)) / 2, 0
        local move = self._foeMove
        if move then
            move.t = move.t + dt
            local u = math.min(1, move.t / CFG.move_time)
            if move.kind == "nod" then
                high = high - CFG.nod * math.sin(u * math.pi)
            else
                x = CFG.shake * (1 - u) * math.sin(u * 6 * math.pi)
                self._foe:SetPoint("BOTTOM", self._fieldFrame, "TOPLEFT", CFG.foe_x + x, -CFG.foe_y)
            end
            if u >= 1 then self._foeMove = nil end
        end
        self._foe:SetHeight(CFG.foe * (1 + high))
    end)
end

function R:_MoveFoe(kind)
    self._foe:SetPoint("BOTTOM", self._fieldFrame, "TOPLEFT", CFG.foe_x, -CFG.foe_y)
    self._foeMove = kind and { kind = kind, t = 0 } or nil
end

--- Je Schwierigkeit ein eigener Gegner; im Spiel zählt die Stufe der Partie.
function R:_UpdateFoe()
    local game = ArcadiaNexus.AC_Engine.activeGame
    local level = ArcadiaNexus.AC_Logic:NormalizeDifficulty(game and game.aiDifficulty or ArcadiaNexus.AC_Settings:Get("aiDifficulty"))
    if level == self._foeLevel then return end
    self._foeLevel = level
    SetArt(self._foe, "azc_admiral_" .. level)
end

-- ============================================================
-- SCHILDER: Restflotte und letzter Schuss
-- ============================================================
function R:_CreateFleets()
    local field = self._fieldFrame
    self._fleetFrames = {}
    for side = 1, 2 do
        local f = CreateFrame("Frame", nil, field)
        f:SetSize(CFG.sign_w, CFG.sign_h)
        f:SetPoint("TOPLEFT", field, "TOPLEFT", CFG.sign_x[side], -CFG.sign_y)
        f:SetFrameLevel(field:GetFrameLevel() + 2)
        f:EnableMouse(true)
        f:SetScript("OnEnter", function(frame) R:ShowFleetTooltip(frame, side) end)
        f:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f:Hide()
        f._ships, f._strikes = {}, {}
        for row, ids in ipairs(FLEET_ROWS) do
            local x = -CFG.small_gap * (#ids - 1)
            for _, id in ipairs(ids) do x = x - FLEET_LENGTH[id] * CFG.small end
            x = (CFG.sign_w + x) / 2
            for _, id in ipairs(ids) do
                local w = FLEET_LENGTH[id] * CFG.small
                local ship = Art(f, "ARTWORK")
                ship:SetSize(w, CFG.small)
                ship:SetPoint("CENTER", f, "TOPLEFT", x + w / 2, -CFG.small_y[row])
                local strike = f:CreateTexture(nil, "OVERLAY")
                strike:SetColorTexture(CLR_LINE[1], CLR_LINE[2], CLR_LINE[3], 1)
                strike:SetSize(w - 6, CFG.strike)
                strike:SetPoint("CENTER", ship, "CENTER", 0, 0)
                f._ships[id], f._strikes[id] = ship, strike
                x = x + w + CFG.small_gap
            end
        end
        f._shotFS = Label(f, 12, CLR_HEAD)
        f._shotFS:SetPoint("CENTER", f, "TOPLEFT", CFG.sign_w / 2, -CFG.shot_y)
        self._fleetFrames[side] = f
    end
end

local function ShotText(shot)
    if not shot then return "—" end
    return string.format("%s%d · %s", string.char(64 + shot.c), shot.r, Text()["shot_" .. shot.result])
end

--- Links steht deine Flotte mit dem letzten Gegnerschuss, rechts die gegnerische mit deinem.
function R:UpdateFleets(state)
    for side, f in ipairs(self._fleetFrames) do
        local board = side == 1 and state.playerBoard or state.aiBoard
        for id, ship in ipairs(board.ships) do
            SetArt(f._ships[id], ShipArt(ship.icon, id))
            local v = ship.sunk and SUNK_SMALL or 1
            f._ships[id]:SetVertexColor(v, v, v, 1)
            f._strikes[id]:SetShown(ship.sunk)
        end
        f._shotFS:SetText(ShotText(side == 1 and state.lastAiShot or side == 2 and state.lastShot or nil))
        f:Show()
    end
end

function R:ShowFleetTooltip(frame, side)
    local game, L = ArcadiaNexus.AC_Engine.activeGame, Text()
    if not game then return end
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    GameTooltip:SetText(L.fleet_remaining)
    for _, group in ipairs(FLEET_NAMES) do
        local left, total = 0, 0
        for _, ship in ipairs((side == 1 and game.playerBoard or game.aiBoard).ships) do
            if ship.length == group[1] then
                total = total + 1
                if not ship.sunk then left = left + 1 end
            end
        end
        GameTooltip:AddLine(string.format("%s %d/%d", L[group[2]], left, total), 1, 1, 1)
    end
    GameTooltip:Show()
end

-- ============================================================
-- EFFEKTE
-- ============================================================
--- Je Karte ein eigener Satz: Der Rauch deiner Versenkung läuft weiter, während der Gegner schon schießt.
function R:_CreateEffects()
    self._fx = {}
    for side = 1, 2 do
        local f = self:_Layer(6)
        local function Fx(name, add, layer)
            local tex = Art(f, layer or "ARTWORK", name)
            if add then tex:SetBlendMode("ADD") end
            tex:Hide()
            return tex
        end
        local fx = { frame = f, smoke = {}, sparks = {} }
        for i = 1, FLEET do fx.smoke[i] = Fx("azc_fx_smoke", false, "BORDER") end
        fx.glow = Fx("azc_fx_glow", true)
        fx.glow:SetVertexColor(1, 0.45, 0.12, 1)
        fx.splash = Fx("azc_fx_splash")
        fx.blast = Fx("azc_fx_blast", true, "OVERLAY")
        for i = 1, CFG.sparks do fx.sparks[i] = Fx("azc_fx_spark", true, "OVERLAY") end
        self._fx[side] = fx
    end
end

local function StopFx(fx)
    StopAnimation(fx.frame)
    fx.glow:Hide()
    fx.splash:Hide()
    fx.blast:Hide()
    for _, tex in ipairs(fx.smoke) do tex:Hide() end
    for _, tex in ipairs(fx.sparks) do tex:Hide() end
end

function R:_StopEffects()
    for _, fx in ipairs(self._fx) do StopFx(fx) end
    self:_MoveFoe(nil)
end

local function Scale(tex, size, alpha)
    tex:SetSize(size, size)
    tex:SetAlpha(math.max(0, math.min(1, alpha)))
end

--- Letzter Schuss: Fontäne oder Explosion, beim Versenken dazu Rauch über dem ganzen Schiff.
function R:_PlayShot(side, shot, board)
    local fx = self._fx[side]
    StopFx(fx)
    local x, y = CellCenter(side, shot.r, shot.c)
    local hit = shot.result ~= "MISS"
    local cells = shot.result == "SUNK" and board.ships[board.cells[shot.r][shot.c]].cells or {}
    if hit then
        self:_At(fx.glow, x, y)
        self:_At(fx.blast, x, y)
        fx.glow:Show()
        fx.blast:Show()
        for _, spark in ipairs(fx.sparks) do
            local a = math.random() * 2 * math.pi
            spark._dx, spark._dy = math.cos(a), math.sin(a)
            spark._far = 22 + 16 * math.random()
            spark:Show()
        end
    else
        fx.splash:Show()
    end
    for i in ipairs(cells) do fx.smoke[i]:Show() end

    local t, total = 0, #cells > 0 and CFG.smoke_time or CFG.fx_time
    local function Draw()
        local u = math.min(1, t / CFG.fx_time)
        if hit then
            Scale(fx.glow, CFG.glow * (0.7 + 0.3 * u), 0.7 * (1 - u))
            Scale(fx.blast, CFG.blast * (0.6 + 0.5 * u), 1 - u * u)
            for _, spark in ipairs(fx.sparks) do
                local d = spark._far * (1 - (1 - u) * (1 - u))
                self:_At(spark, x + spark._dx * d, y + spark._dy * d)
                Scale(spark, CFG.spark * (1 - 0.5 * u), 1 - u)
            end
        else
            Scale(fx.splash, CFG.splash * (0.6 + 0.4 * u), 2 * (1 - u))
            self:_At(fx.splash, x, y - 4)
        end
        local v = math.min(1, t / CFG.smoke_time)
        for i, cell in ipairs(cells) do
            local sx, sy = CellCenter(side, cell.r, cell.c)
            self:_At(fx.smoke[i], sx, sy - 10 * v)
            Scale(fx.smoke[i], CFG.smoke * (0.7 + 0.4 * v), 0.75 * math.sin(math.pi * v))
        end
    end
    Draw()
    Animate(fx.frame, function(dt)
        t = t + dt
        if t >= total then
            StopFx(fx)
            return false
        end
        Draw()
    end)
end

-- ============================================================
-- CONTROLS – 3 Segmente (narrow): Schwierigkeit | Start | Weiterspielen / Zufällig
-- Segment 3 teilen sich beide Buttons, zentriert auf X, nie gleichzeitig sichtbar.
-- ============================================================
function R:_CreateControls()
    local L  = ArcadiaNexus.GetLocaleTable("AZEROTHCONQUEST")
    local UI = ArcadiaNexus.UI
    local S  = ArcadiaNexus.AC_Settings

    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    -- Segment 1: Dropdown Schwierigkeit
    local DIFFS = {
        { key = "easy",   label = L["diff_easy"]   or "Einfach" },
        { key = "normal", label = L["diff_normal"]  or "Normal"  },
        { key = "hard",   label = L["diff_hard"]    or "Schwer"  },
    }
    local ddAnchor = CreateFrame("Frame", nil, cf)
    ddAnchor:SetSize(CFG.dd_w, CFG.btn_h)
    ddAnchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._diffDropdown = UI.CreateSimpleDropdown(ddAnchor, 0, 0, CFG.dd_w, "", DIFFS,
        function()
            return S and S:Get("aiDifficulty") or "easy"
        end,
        function(key)
            if S then S:Set("aiDifficulty", key) end
            R:_UpdateFoe()
            -- Starttaste aktivieren sobald Schwierigkeit gewaehlt
            if R._startBtn then R._startBtn:Enable() end
        end
    )

    -- Segment 2: Toggle-Button (initial deaktiviert)
    local startBtn = UI.CreateArcadiaButton(cf, L["btn_start"] or "Spiel starten", CFG.btn_w, CFG.btn_h)
    startBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    startBtn:SetScript("OnClick", function()
        local Eng = ArcadiaNexus.AC_Engine
        if not Eng then return end
        if Eng.activeGame and R.state ~= "IDLE" and R.state ~= "GAMEOVER" then
            Eng:StopGame()
        else
            if Eng.activeGame then Eng:StopGame() end
            Eng:StartGame({ mode = "new" })
        end
        R:_RefreshContinueButton()
    end)
    -- Initial deaktiviert bis Schwierigkeit gewaehlt
    local hasDiff = S and S:Get("aiDifficulty") ~= nil
    if not hasDiff then startBtn:Disable() end
    self._startBtn = startBtn

    local continueBtn = UI.CreateArcadiaButton(cf, L["btn_resume"] or "Weiterspielen", CFG.btn_w, CFG.btn_h)
    continueBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    continueBtn:SetScript("OnClick", function()
        R:ContinueGame()
    end)
    self._continueBtn = continueBtn
    self:_RefreshContinueButton()

    -- Segment 3: Zufällig platzieren (gleiche X-Mitte wie Weiterspielen, initial versteckt)
    local randomBtn = UI.CreateArcadiaButton(cf, L["btn_random"] or "Zufällig", CFG.btn_w, CFG.btn_h)
    randomBtn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.button)
    randomBtn:SetScript("OnClick", function()
        local Eng = ArcadiaNexus.AC_Engine
        if Eng then Eng:HandleRandomPlacement() end
    end)
    randomBtn:Hide()
    self._randomBtn = randomBtn
end

--- Knöpfe der Aufstellung auf den beiden Schildern.
function R:_CreatePlacementControls()
    local UI, L = ArcadiaNexus.UI, Text()
    local holder = self:_Layer(6)
    local actions = {
        { key = "btn_rotate", side = 1, y = 30, method = "ToggleOrientation" },
        { key = "btn_undo",   side = 1, y = 68, method = "UndoPlacement" },
        { key = "btn_battle", side = 2, y = 49, method = "StartBattle" },
    }
    self._actionBtns = {}
    for i, action in ipairs(actions) do
        local method = action.method
        local btn = UI.CreateArcadiaButton(holder, L[action.key], CFG.act_w, CFG.act_h)
        self:_At(btn, CFG.sign_x[action.side] + CFG.sign_w / 2, CFG.sign_y + action.y)
        btn:SetScript("OnClick", function() ArcadiaNexus.AC_Engine[method](ArcadiaNexus.AC_Engine) end)
        if method == "StartBattle" then self._battleBtn = btn end
        if method == "UndoPlacement" then self._undoBtn = btn end
        self._actionBtns[i] = btn
    end
    holder:Hide()
    self._placementControls = holder
end

function R:RefreshConfigLock()
    self:_UpdateFoe()
    if self._diffDropdown then
        self._diffDropdown:SetEnabled(not ArcadiaNexus.AC_Engine:IsConfigLocked())
        self._diffDropdown:RefreshDisplay()
    end
end

function R:_RefreshContinueButton()
    local btn = self._continueBtn
    local randomBtn = self._randomBtn
    local placing = self.state == "PLACEMENT"
    if randomBtn then
        if placing then randomBtn:Show() else randomBtn:Hide() end
    end
    if not btn then return end
    local E = ArcadiaNexus.AC_Engine
    local can = E and not E.activeGame and E:CanContinue(ArcadiaNexus.AC_Settings:LoadSave())
    if can then btn:Enable() else btn:Disable() end
    if placing then btn:Hide() else btn:Show() end
end

-- ============================================================
-- KEY FRAME (R = rotieren waehrend Placement)
-- ============================================================
function R:_CreateKeyFrame()
    if self.keyFrame then return end
    local kf = CreateFrame("Frame", nil, self.frame)
    kf:SetAllPoints(self.frame)
    kf:EnableKeyboard(false)
    ArcadiaNexus.UI.SetKeyPropagation(kf, false)
    kf:SetScript("OnKeyDown", function(_, key)
        if ArcadiaNexus.UI.DialogTakesKey(kf, key) then return end
        local focused = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
        if not focused and (key == "R" or key == "r") and R:RotatePlacement() then
            ArcadiaNexus.UI.SetKeyPropagation(kf, false)
        else
            ArcadiaNexus.UI.SetKeyPropagation(kf, true)
        end
    end)
    self.keyFrame = kf
end

--- Schiff beim Platzieren drehen (Taste R, Rechtsklick und Gamepad-Dreieck). Rückgabe: true = gedreht.
function R:RotatePlacement()
    local E = ArcadiaNexus.AC_Engine
    if not E or E.state ~= "PLACEMENT" then return false end
    E:ToggleOrientation()
    if R.hoverR and R.hoverC then
        local state = E.activeGame and E.activeGame:GetBoardState()
        if state then R:UpdateGhost(state) end
    end
    return true
end

-- ============================================================
-- MELDUNGEN
-- ============================================================
function R:UpdatePlacementHint(state)
    local L, ship = Text(), state.currentShip
    if ship then
        self:_Head(string.format(L.placement_place, ship.name, ship.length,
            state.placementHoriz and L.orientation_horizontal or L.orientation_vertical, state.shipsPlaced, state.totalShips))
    else
        self:_Head(L.placement_done)
    end
    self._battleBtn:SetEnabled(state.shipsPlaced == state.totalShips)
    self._undoBtn:SetEnabled(state.shipsPlaced > 0)
end

function R:ShowPlacementError(key)
    if self.state == "PLACEMENT" then self:_Head(Text()[key], CLR_BAD) end
end

function R:UpdateBattleStatus(state)
    local L = Text()
    if state.gameOver then
        local won = state.result == "WIN"
        self:_Head(won and L.result_win or L.result_loss, won and CLR_GOOD or CLR_BAD)
    else
        self:_Head(state.turnPhase == "AI_PENDING" and L.hint_pending or L.hint_battle)
    end
    self:UpdateFleets(state)
    self:_UpdateAim()
end

-- ============================================================
-- ANSICHTEN
-- ============================================================
--- Alles Laufende einer Partie beenden, auch einen noch ausstehenden Ergebnisdialog.
function R:_ResetView()
    _dialogGuard:Cancel()
    self:_StopEffects()
    self.hoverR, self.hoverC, self._aimR, self._aimC = nil, nil, nil, nil
    self:ClearGhost()
    self._aim:Hide()
    for _, f in ipairs(self._fleetFrames) do f:Hide() end
    self._placementControls:Hide()
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
end

function R:EnterIdleState()
    local L = Text()
    self.state = "IDLE"
    self:_ResetView()
    self._mapFrame:Hide()
    self.keyFrame:EnableKeyboard(false)
    self:RefreshConfigLock()
    self:_Head(L.hint_start)
    if self._logoTex then self._logoTex:Show() end
    self._startBtn:SetLabel(L["btn_start"] or "Spiel starten")
    -- Nur aktivieren wenn Schwierigkeit bereits gesetzt
    self._startBtn:SetEnabled(ArcadiaNexus.AC_Settings:Get("aiDifficulty") ~= nil)
    self:_RefreshContinueButton()
end

function R:OnGameStarted(state)
    self.state = state.phase
    self:_ResetView()
    if self._logoTex then self._logoTex:Hide() end
    self:RenderBoards(state)
    self._mapFrame:Show()
    self:RefreshConfigLock()
    self._startBtn:SetLabel(Text()["btn_exit"] or "Beenden")
    self._startBtn:Enable()
    self:_RefreshContinueButton()
    if state.phase == "BATTLE" then
        self:OnBattleStarted(state)
        return
    end
    self._placementControls:Show()
    self.keyFrame:EnableKeyboard(true)
    self:UpdatePlacementHint(state)
end

function R:OnPlacementUpdated(state)
    self:RenderBoards(state)
    self:ClearGhost()
    self:UpdatePlacementHint(state)
end

function R:OnBattleStarted(state)
    self.state = "BATTLE"
    self:_RefreshContinueButton()
    self._placementControls:Hide()
    self.keyFrame:EnableKeyboard(false)
    self.hoverR, self.hoverC = nil, nil
    self:ClearGhost()
    self:RenderBoards(state)
    self:UpdateBattleStatus(state)
end

function R:OnShotFired(state)
    self:RenderBoards(state)
    self:UpdateBattleStatus(state)
    local mine = state.turnPhase == "AI_PENDING" or state.result == "WIN"
    local shot = mine and state.lastShot or not mine and state.lastAiShot
    if not shot then return end
    self:_PlayShot(mine and 2 or 1, shot, mine and state.aiBoard or state.playerBoard)
    if shot.result ~= "MISS" then self:_MoveFoe(mine and "shake" or "nod") end
end

--- Die Karten sind schon aufgedeckt (AC_SHOT_FIRED mit gameOver); der Dialog wartet, damit man die Versenkung sieht.
function R:OnGameOver(data)
    self.state = "GAMEOVER"
    local E = ArcadiaNexus.AC_Engine
    local game = E.activeGame
    self.keyFrame:EnableKeyboard(false)
    self:RefreshConfigLock()
    self._startBtn:SetLabel(Text()["btn_start"] or "Spiel starten")
    self:_RefreshContinueButton()
    self:_UpdateAim()
    local function owned() return game ~= nil and E.activeGame == game and E.state == "GAMEOVER" end
    _dialogGuard:Cancel()
    _dialogGuard:After(CFG.dialog_in, function()
        if owned() then self:_ShowResultDialog(data, owned) end
    end)
end

function R:_ShowResultDialog(data, owned)
    local L   = Text()
    local won = data.result == "WIN"
    ArcadiaNexus.UI.ShowArcadeResult(self._canvas, {
        title      = won and L["result_win"] or L["result_loss"],
        titleColor = won and {1, 0.84, 0} or {1, 0.3, 0.3},
        subtitle   = won and L["result_win_sub"] or L["result_loss_sub"],
        gameId     = "AZEROTHCONQUEST",
        difficulty = data.difficulty,
        hideHighscore = true,
        newHighscore = false,
        xp = data.awardedXP or 0,
        gold = data.awardedGold or 0,
        lines = {string.format(L.result_stats, data.stats.shotsTotal, data.stats.misses, data.stats.hitRate), L["diff_" .. data.difficulty]},
        isCurrent  = owned,
        result     = won and "WIN" or "LOSS",
        L          = L,
        onRetry    = function()
            local Eng = ArcadiaNexus.AC_Engine
            if Eng then
                Eng:StopGame()
                Eng:StartGame({ mode = "new", aiDifficulty = data.difficulty })
            end
        end,
        onExit     = function()
            local Eng = ArcadiaNexus.AC_Engine
            if Eng then Eng:StopGame() end
        end,
    })
end

function R:ContinueGame()
    local E = ArcadiaNexus.AC_Engine
    if not E or E.activeGame then return end
    if not E:CanContinue(ArcadiaNexus.AC_Settings:LoadSave()) then return end
    ArcadiaNexus.UI.HideResultDialog(self._canvas)
    E:StartGame({ mode = "continue" })
    self:_RefreshContinueButton()
end

function R:RequestExit()
    ArcadiaNexus.AC_Engine:StopGame()
end

-- ============================================================
-- REGISTRIERUNG (Datei-Ebene)
-- ============================================================
ArcadiaNexus.RegisterGame({ save = { slots = 1 },
    id        = "AZEROTHCONQUEST",
    label     = "Azeroth Conquest",
    renderer  = "AC_Renderer",
    engine    = "AC_Engine",
    container = "_acContainer",
    category  = "STRATEGIE",
    logo      = LOGO,
    xp        = 10,
    -- Gamepad (Roadmap 1.5, Schritt 6.6): Fokus-Navigation über die Felder; Dreieck dreht beim Platzieren (wie R).
    -- Geisterschiff und Fadenkreuz kommen über das nachgebildete Darüberfahren (OnEnter) des gewählten Feldes.
    input = {
        focus = {
            actions = {
                { id = "ROTATE", pad = "PAD4", labelKey = "pad_action_rotate",
                  run = function() ArcadiaNexus.AC_Renderer:RotatePlacement() end },
            },
        },
    },
})

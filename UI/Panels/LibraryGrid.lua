local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus
    UI/Panels/LibraryGrid.lua

    Rasteransicht der Spielebibliothek (docs/rebuild/PLAN_SPIELEBIBLIOTHEK.md, Schritt 5).
    Erscheint im Reiter „Spiele“ ohne offenes Spiel, wenn die Spieleansicht „Raster“ gewählt ist; die Startseite
    (WelcomePanel) zeigt dann das Raster statt ihrer Box (WP:Show/Hide steuern beides, alle bisherigen Wege bleiben).

    Aufbau (E-SB5): Kopfzeile mit kleinem Logo links und „Spiel des Tages“ rechts (mit dem Logo des Spiels links vom
    Knopf, UI.GetGameOfDayInfo, PLAN_BIBLIOTHEK_UMSCHALTER Schritt 3), Suchzeile mit Umschalter
    Liste/Raster (UI.CreateLibraryViewToggle, PLAN_BIBLIOTHEK_UMSCHALTER) und Chromie's Gambit (E-SB4, E-SB11),
    darunter das scrollbare Raster mit 3 bis 6 Spalten (E-SB2, E-BF5). Der Regler neben der Suche setzt die
    Kachelgröße (rechts = größer); gespeichert über UI.SetLibraryColumns (LibraryData.lua).
    Inhalt (E-SB12): Gruppen und Spiele nur aus UI.GetLibraryEntries() (gleiche Reihenfolge, Suche, Filter und
    Klappzustand wie die Leiste), dazu nur hier die Gruppe „Zuletzt gespielt“ (genau eine Reihe, E-BF7) und die
    Plakette „Neu“ (KnownGamesStore.IsNew: bis zum ersten Start, höchstens 30 Tage, E-BF8). Kachel = Logo (GR.GetLogo, ohne Logo der Name groß), Name, Favoriten-Stern,
    Tooltip mit Namen und Kategorie, Rechtsklick = Favoriten-Menü, Klick = ActivateGame, aktives Spiel markiert.
    Kacheln und Köpfe kommen aus FramePools: Neuaufbau gibt alles zurück und holt es neu, nichts wächst (U-07).
    Suche schreibt in ArcadiaNexus._filterState.query (dieselbe wie die Leiste). Das Raster wird nur versteckt,
    nicht neu gebaut: Suche und Scrollposition bleiben, bis der Reiter wechselt (E-SB10).

    Exportiert (ArcadiaNexus.UI.LibraryGrid):
        LG.Build(parent)       (einmal; parent = Inhaltsbereich)
        LG.Show() / LG.Hide() / LG.IsShown()
        LG.Refresh()           (Neuaufbau aus GetLibraryEntries; versteckt nur vormerken)
        LG.SetQuery(text)      (Suche setzen, wie Tippen)
        LG.ClearSearch()       (Suche leeren, ohne Neuaufbau, wenn versteckt)
        LG.GetTiles()          → Liste der sichtbaren Kacheln (für Tests und das Gamepad)
        LG.GetHeaders()        → Liste der sichtbaren Gruppenköpfe
        LG.PAD_DECL            Fokus-Hinweise für die Ansicht „Bibliothek“ des Gamepads
        LG.COLUMNS, LG.TILE_W, LG.TILE_H, LG.GAP   (Maße der aktuellen Stufe)
        LG.ApplyColumns()      (Stufe aus dem Speicher übernehmen, Regler und Raster nachziehen)
    Dazu ArcadiaNexus.UI.ClearLibrarySearch(): leert die Suche in Raster und Leiste (beim Wechsel der Ansicht).

    Gamepad (Schritt 6): Das sichtbare Raster meldet sich als Quelle „grid“ bei UI.GamepadInput an (OnShow/OnHide).
    Ziele: Kacheln, Gruppenköpfe, Suche (Bildschirmtastatur), Umschalter, Chromie's Gambit, Spiel des Tages; nicht: Bildlaufleiste,
    Löschknopf der Suche, Regler der Kachelgröße, Stern (Viereck auf der Kachel schaltet den Favoriten). Kreis leert eine Suche. Der Neuaufbau
    hält den Fokus auf demselben Spiel bzw. Kopf. „« Bibliothek“ über einem Spiel ist ein Zusatzziel (GF.AddExtra).
]]

local A  = ArcadiaNexus
local UI = A.UI

local LG = {}
UI.LibraryGrid = LG

local INSET_X, TOP_Y, BOTTOM_Y = 14, -40, 12   -- unter der Trennlinie (−30), im Goldrahmen
local HEAD_H    = 60
local SEARCH_H  = 26
local GAMBIT_W  = 176
local TOGGLE_GAP = 6                            -- Abstand Suchfeld ↔ Umschalter
local GOTD_LOGO, GOTD_LOGO_GAP = 48, 8          -- Logo des Spiels des Tages im Kopf
local GOTD_MIN_W, GOTD_MAX_W = 140, 320         -- Knopf „Spiel des Tages“: Breite folgt dem Namen
local SCROLL_W  = 22                           -- Platz für die Leiste rechts
local SIZE_W, SIZE_GAP = 140, 10                -- Regler der Kachelgröße samt Symbolen, Abstand zum Umschalter
LG.GAP = 10
-- Kachel je Spaltenzahl: Höhe, Platz für den Namen (Rest = Logo), kleine Schrift
local TILE_SPECS = {
    [3] = { h = 168, foot = 36 },
    [4] = { h = 128, foot = 36 },
    [5] = { h = 112, foot = 32, small = true },
    [6] = { h = 98,  foot = 30, small = true },
}
local HDR_H, HDR_GAP, HINT_H = 24, 6, 22
local LOGO = "Interface/AddOns/ArcadiaNexus/UI/Assets/Logo/an01.tga"
local DEBOUNCE_SEC = 0.05

local function L(key)
    return A.LocaleText("UI", key)
end

-- Kachelbreite aus der festen Inhaltsbreite (800): alle Spalten über die Scrollfläche.
local function GridWidth()
    local w = (A.Layout and A.Layout.content and A.Layout.content.width) or 800
    return w - INSET_X * 2 - SCROLL_W
end
local function LoadColumns()
    LG.COLUMNS = UI.GetLibraryColumns()
    LG.TILE_W = math.floor((GridWidth() - LG.GAP * (LG.COLUMNS - 1)) / LG.COLUMNS)
    LG.TILE_H = TILE_SPECS[LG.COLUMNS].h
end

local function ActiveId()
    local state = UI.TabState
    local id = state and state.activeCategory
    if id then return id end
    local LC = A.Lifecycle
    return LC and LC.GetActiveGame and LC:GetActiveGame() or nil
end

-- ============================================================
-- KACHEL
-- ============================================================
-- Goldrand beim aktiven Spiel und beim Überfahren; der Schimmer der Fläche kommt aus UISkin
local function TileRefreshBorder(tile, hover)
    if hover or tile._active then
        tile:SetBackdropBorderColor(1.00, 0.82, 0.00, 1)
    else
        tile:SetBackdropBorderColor(0.55, 0.45, 0.20, 0.9)
    end
end

local function TileSetActive(tile, active)
    tile._active = active and true or false
    tile._activeGlow:SetAlpha(active and 1 or 0)
    TileRefreshBorder(tile)
end

local function TileRefreshStar(tile)
    local FM = UI.FavMgr
    local fav = FM and tile._gameId and FM:IsFavorite(tile._gameId)
    if fav then
        tile._starTex:SetVertexColor(1, 1, 1, 1)
    else
        tile._starTex:SetVertexColor(0.60, 0.60, 0.60, 0.75)
    end
    tile._isFav = fav and true or false
end

-- Kacheln kommen aus dem Pool und tragen die Maße der Stufe, in der sie zuletzt gezeigt wurden
local function TileApplySize(tile)
    if tile._columns == LG.COLUMNS then return end
    tile._columns = LG.COLUMNS
    local spec = TILE_SPECS[LG.COLUMNS]
    tile:SetSize(LG.TILE_W, LG.TILE_H)
    tile._logo:SetSize(LG.TILE_H - spec.foot, LG.TILE_H - spec.foot)
    tile._name:SetFontObject(spec.small and "GameFontNormalSmall" or "GameFontNormal")
    tile._bigName:SetFontObject(spec.small and "GameFontNormal" or "GameFontNormalLarge")
end

local function CreateTile(poolParent)
    local tile = CreateFrame("Button", nil, poolParent, "BackdropTemplate")
    tile:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    tile:SetBackdropColor(0.05, 0.05, 0.08, 0.85)

    tile._activeGlow = UI.CreateGoldActive(tile, 3, 3, 3, 3)
    UI.CreateGoldHover(tile, 3, 3, 3, 3)

    local logo = tile:CreateTexture(nil, "ARTWORK", nil, 1)
    logo:SetPoint("TOP", tile, "TOP", 0, -6)
    tile._logo = logo

    -- Ohne Logo: Name groß auf dunklem Grund
    local big = tile:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    big:SetPoint("TOPLEFT", tile, "TOPLEFT", 10, -10)
    big:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -10, 28)
    big:SetJustifyH("CENTER")
    big:SetJustifyV("MIDDLE")
    big:SetWordWrap(true)
    tile._bigName = big

    local name = tile:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    name:SetPoint("BOTTOMLEFT", tile, "BOTTOMLEFT", 8, 9)
    name:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -8, 9)
    name:SetJustifyH("CENTER")
    name:SetWordWrap(false)
    tile._name = name

    -- Plakette „Neu“ oben links: nimmt keine Maus, Klicks landen auf der Kachel
    local new = CreateFrame("Frame", nil, tile)
    new:SetPoint("TOPLEFT", tile, "TOPLEFT", 6, -6)
    new:SetFrameLevel(tile:GetFrameLevel() + 3)
    local edge = new:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints(new)
    edge:SetColorTexture(0.90, 0.75, 0.30, 1)
    local fill = new:CreateTexture(nil, "BORDER")
    fill:SetPoint("TOPLEFT", new, "TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", new, "BOTTOMRIGHT", -1, 1)
    fill:SetColorTexture(0.50, 0.04, 0.02, 1)
    local newText = new:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    newText:SetPoint("CENTER", new, "CENTER", 0, 0)
    newText:SetText(L("library_new") or "New")
    new:SetSize(math.ceil(newText:GetStringWidth() or 24) + 10, 16)
    new:Hide()
    tile._new = new

    -- Favoriten-Stern oben rechts (wie in der Leiste: Klick schaltet, Rechtsklick Menü)
    local star = CreateFrame("Button", nil, tile)
    star._padSkip = true -- kein eigenes Gamepad-Ziel: Viereck auf der Kachel schaltet den Favoriten
    star:SetSize(16, 16)
    star:SetPoint("TOPRIGHT", tile, "TOPRIGHT", -7, -7)
    star:SetFrameLevel(tile:GetFrameLevel() + 3)
    local starTex = star:CreateTexture(nil, "ARTWORK", nil, 2)
    starTex:SetAllPoints(star)
    starTex:SetAtlas("auctionhouse-icon-favorite", false)
    tile._star, tile._starTex = star, starTex
    star:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    star:SetScript("OnMouseUp", function(_, button)
        local FM, id = UI.FavMgr, tile._gameId
        if not (FM and id) then return end
        if button == "RightButton" then
            if UI.OpenFavContextMenu then UI.OpenFavContextMenu(star, id) end
        else
            FM:Toggle(id)
            FM:RebuildAll()
        end
    end)
    star:SetScript("OnEnter", function()
        tile:LockHighlight()
        TileRefreshBorder(tile, true)
        if not tile._isFav then starTex:SetVertexColor(1.00, 0.82, 0.00, 1.0) end
    end)
    star:SetScript("OnLeave", function()
        tile:UnlockHighlight()
        TileRefreshBorder(tile)
        TileRefreshStar(tile)
    end)

    tile:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    tile:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            local GF = UI.GamepadFocus
            if GF and GF.IsPadClick() and self._gameId and UI.FavMgr then
                -- Gamepad (Viereck): Das Kontextmenü ist nicht per Fokus bedienbar; direkt umschalten.
                UI.FavMgr:Toggle(self._gameId)
                UI.FavMgr:RebuildAll()
                return
            end
            if UI.OpenFavContextMenu and self._gameId then UI.OpenFavContextMenu(self, self._gameId) end
            return
        end
        local fn = UI._ActivateGameFn
        if fn and self._gameId then fn(self._gameId) end
    end)
    tile:SetScript("OnEnter", function(self)
        TileRefreshBorder(self, true)
        local text = self._groupLabel or ""
        if self._new:IsShown() then
            text = text .. "\n|cffffd100" .. (L("library_new_tt") or "New: you haven't played it yet.") .. "|r"
        end
        if UI.ShowFrameTooltip then UI.ShowFrameTooltip(self, self._label or "", text) end
    end)
    tile:SetScript("OnLeave", function(self)
        TileRefreshBorder(self)
        if UI.HideFrameTooltip then UI.HideFrameTooltip() end
    end)
    tile:Hide()
    return tile
end

local function FillTile(tile, game, groupLabel, activeId)
    tile._gameId, tile._label, tile._groupLabel = game.id, game.label, groupLabel
    tile._libTile = true
    TileApplySize(tile)
    local GR = A.GameRegistry
    local path = GR and GR.GetLogo and GR.GetLogo(game.id)
    if path then
        tile._logo:SetTexture(path)
        tile._logo:Show()
        tile._bigName:Hide()
    else
        tile._logo:Hide()
        tile._bigName:SetText(game.label or game.id)
        tile._bigName:Show()
    end
    tile._name:SetText(game.label or game.id)
    TileSetActive(tile, activeId ~= nil and activeId == game.id)
    TileRefreshStar(tile)
    tile._new:SetShown(A.KnownGamesStore.IsNew(game.id))
end

-- ============================================================
-- GRUPPENKOPF
-- ============================================================
-- Roter Balken wie in der Bestenliste (E-BF3): Plus/Minus links, Name mit Anzahl in der Mitte
local function CreateHeader(poolParent)
    local hdr = CreateFrame("Button", nil, poolParent)
    hdr:SetSize(GridWidth(), HDR_H)
    UI.CreateRedBar(hdr)
    UI.CreateGoldHover(hdr, 3, 4, 3, 2)
    local icon = hdr:CreateTexture(nil, "ARTWORK")
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", hdr, "LEFT", 10, -1)
    hdr._icon = icon
    local lbl = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    lbl:SetPoint("CENTER", hdr, "CENTER", 0, -1)
    lbl:SetTextColor(1.00, 0.82, 0.00, 1)
    lbl:SetWordWrap(false)
    hdr._lbl = lbl
    local fav = hdr:CreateTexture(nil, "OVERLAY", nil, 3)
    fav:SetAtlas("auctionhouse-icon-favorite", false)
    fav:SetSize(14, 14)
    fav:SetPoint("RIGHT", lbl, "LEFT", -6, 1)
    hdr._favIcon = fav
    hdr:SetScript("OnClick", function(self)
        if not self._groupId then return end
        UI.SetLibraryGroupOpen(self._groupId, not UI.GetLibraryGroupOpen(self._groupId))
        LG.Refresh()
        -- Leiste teilt den Klappzustand: Pfeile und Liste dort nachziehen
        if UI.GamesPanelRelayout then ArcadiaNexus.SafeCall("LibraryGrid", UI.GamesPanelRelayout) end
    end)
    hdr:Hide()
    return hdr
end

local function FillHeader(hdr, entry)
    hdr._groupId = entry.id
    hdr._libHeader = true
    UI.SetPlusMinus(hdr._icon, entry.open)
    hdr._favIcon:SetShown(entry.isFavGrp and true or false)
    -- Anzahl der sichtbaren Spiele; bei einer Suche sind das die Treffer
    local label, count = entry.label or entry.id, #entry.games
    hdr._lbl:SetText(count > 0 and ("%s (%d)"):format(label, count) or label)
end

-- ============================================================
-- POOLS
-- ============================================================
local function MakePool(name, create)
    return UI.FramePool.New({
        name = name,
        create = create,
        onAcquire = function(frame, ctx)
            frame:SetParent(ctx.parent)
            frame:ClearAllPoints()
            frame:Show()
        end,
        onRelease = function(frame)
            frame:Hide()
            frame:ClearAllPoints()
        end,
    })
end

-- ============================================================
-- AUFBAU
-- ============================================================
local function BuildHead(root)
    local logo = root:CreateTexture(nil, "ARTWORK")
    logo:SetSize(math.floor(HEAD_H * 223 / 142), HEAD_H)
    logo:SetPoint("TOPLEFT", root, "TOPLEFT", 4, 0)
    logo:SetTexture(LOGO)

    local gotdBtn = UI.CreateArcadiaButton(root, "…")
    gotdBtn:SetPoint("TOPRIGHT", root, "TOPRIGHT", -4, -22)
    gotdBtn:SetScript("OnClick", function(self)
        local fn = UI._ActivateGameFn
        if fn and self._gameId then fn(self._gameId) end
    end)
    local gotdHead = root:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    gotdHead:SetPoint("BOTTOM", gotdBtn, "TOP", 0, 4)
    gotdHead:SetText("|cffffd700" .. (L("welcome_gotd_header") or "Game of the Day") .. "|r")
    LG._gotdBtn = gotdBtn

    -- Kleines Spiel-Logo links neben dem Knopf (PLAN_BIBLIOTHEK_UMSCHALTER Schritt 3, E-UM7); Kopfhöhe bleibt
    local gotdLogo = root:CreateTexture(nil, "ARTWORK")
    gotdLogo:SetSize(GOTD_LOGO, GOTD_LOGO)
    gotdLogo:SetPoint("RIGHT", gotdBtn, "LEFT", -GOTD_LOGO_GAP, 0)
    gotdLogo:Hide()
    LG._gotdLogo = gotdLogo
end

-- Regler der Kachelgröße: links neun kleine Felder, rechts vier große, dazwischen der WoW-Regler, alles in einer
-- dunklen Box mit goldenem Rand. Die Symbole sind Farbflächen wie beim Umschalter (scharf auf jeder Skalierung). Der Wert ist gespiegelt, damit rechts = größer ist.
local function SliderValue(columns)
    local C = UI.LIBRARY_COLUMNS
    return C.MIN + C.MAX - columns
end

local GOLD = { 0.90, 0.75, 0.30 }
local SIZE_H, SIZE_PAD = 22, 8   -- Höhe der Box (wie der Umschalter), Innenabstand der Symbole

-- Raster-Symbol aus n × n Feldern, senkrecht mittig an einer Seite von box
local function FieldIcon(box, side, n, field, gap)
    local size = n * field + (n - 1) * gap
    local left = side == "LEFT" and SIZE_PAD or SIZE_W - SIZE_PAD - size
    local icon = {}
    for row = 0, n - 1 do
        for col = 0, n - 1 do
            local t = box:CreateTexture(nil, "ARTWORK")
            t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
            t:SetSize(field, field)
            t:SetPoint("TOPLEFT", box, "TOPLEFT", left + col * (field + gap), -((SIZE_H - size) / 2 + row * (field + gap)))
            icon[#icon + 1] = t
        end
    end
    return icon
end

local function BuildSizeSlider(root, rightOffset, y)
    local C = UI.LIBRARY_COLUMNS
    local box = CreateFrame("Frame", nil, root, "BackdropTemplate")
    box:SetSize(SIZE_W, SIZE_H)
    box:SetPoint("TOPRIGHT", root, "TOPRIGHT", -rightOffset, y - (SEARCH_H - SIZE_H) / 2)
    box._small = FieldIcon(box, "LEFT", 3, 3, 2)
    box._large = FieldIcon(box, "RIGHT", 2, 6, 2)

    -- Box um Symbole und Regler: hebt sie vom Pergament ab
    box:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    box:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
    box:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.8)

    local slider = UI.CreateSlider(box, "", C.MIN, C.MAX, 1, SliderValue(LG.COLUMNS), function(v)
        local columns = SliderValue(math.floor(v + 0.5))
        if columns ~= LG.COLUMNS then UI.SetLibraryColumns(columns) end
    end)
    -- 13 und 14 px: Breite der Symbole; dazwischen 7 px Luft
    slider:SetPoint("LEFT", box, "LEFT", SIZE_PAD + 13 + 7, 0)
    slider:SetPoint("RIGHT", box, "RIGHT", -(SIZE_PAD + 14 + 7), 0)
    slider._label:Hide()
    slider._valFS:Hide()
    slider._padSkip = true -- die Fokus-Navigation bedient keine Regler
    slider:SetScript("OnEnter", function(self)
        UI.ShowFrameTooltip(self, L("library_tile_size") or "Tile size", L("library_tile_size_tt") or "")
    end)
    slider:SetScript("OnLeave", function() UI.HideFrameTooltip() end)
    LG._sizeBox, LG._sizeSlider = box, slider
end

local function BuildSearch(root)
    local y = -(HEAD_H + 8)
    -- Umschalter Liste/Raster zwischen Suchfeld und Gambit (PLAN_BIBLIOTHEK_UMSCHALTER Schritt 1, E-UM1)
    local toggleW = 0
    if UI.CreateLibraryViewToggle then
        local toggle = UI.CreateLibraryViewToggle(root, "ArcadiaNexus_LibraryGridToggle")
        toggle:SetPoint("TOPRIGHT", root, "TOPRIGHT", -(GAMBIT_W + 8), y - math.floor((SEARCH_H - toggle:GetHeight()) / 2))
        toggleW = toggle:GetWidth() + TOGGLE_GAP
        LG._toggle = toggle
    end
    -- Kachelgröße links neben dem Umschalter (PLAN_BIBLIOTHEK_FEINSCHLIFF Schritt 5)
    BuildSizeSlider(root, GAMBIT_W + 8 + toggleW + SIZE_GAP - TOGGLE_GAP, y)
    toggleW = toggleW + SIZE_W + SIZE_GAP
    -- Nur Anker und Maß: Den Rahmen bringt SearchBoxTemplate selbst mit
    local bg = CreateFrame("Frame", nil, root)
    bg:SetPoint("TOPLEFT", root, "TOPLEFT", 0, y)
    bg:SetPoint("TOPRIGHT", root, "TOPRIGHT", -(GAMBIT_W + 8 + toggleW), y)
    bg:SetHeight(SEARCH_H)

    local sb = CreateFrame("EditBox", "ArcadiaNexus_LibrarySearch", bg, "SearchBoxTemplate")
    sb:SetPoint("TOPLEFT", bg, "TOPLEFT", 6, 0)
    sb:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT", -4, 0)
    sb:SetAutoFocus(false)
    LG._search = sb

    local timer
    local function Fire(text)
        timer = nil
        A._filterState.query = text or ""
        LG.Refresh()
    end
    -- HookScript: SetScript überschriebe den Handler der Vorlage (Hinweistext „Suchen“)
    sb:HookScript("OnTextChanged", function(self)
        if LG._muted then return end
        local text = self:GetText() or ""
        if timer then timer:Cancel(); timer = nil end
        if text == "" or not (C_Timer and C_Timer.NewTimer) then
            Fire(text)
        else
            timer = C_Timer.NewTimer(DEBOUNCE_SEC, function() Fire(text) end)
        end
    end)
    sb:HookScript("OnEscapePressed", function(self)
        self:ClearFocus()
        self:SetText("")
    end)
    LG._cancelTimer = function() if timer then timer:Cancel(); timer = nil end end

    local gambit = CreateFrame("Button", "ArcadiaNexus_LibraryGambit", root, "BackdropTemplate")
    gambit:SetSize(GAMBIT_W, SEARCH_H + 2)
    gambit:SetPoint("TOPRIGHT", root, "TOPRIGHT", 0, y + 1)
    if UI.DecorateGambitButton then UI.DecorateGambitButton(gambit) end
    gambit:SetScript("OnClick", function() if UI.ChromiesGambit then UI.ChromiesGambit() end end)
    LG._gambit = gambit
end

function LG.Build(parent)
    if LG._root then return LG._root end
    local root = CreateFrame("Frame", "ArcadiaNexus_LibraryGrid", parent)
    root:SetPoint("TOPLEFT", parent, "TOPLEFT", INSET_X, TOP_Y)
    root:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -INSET_X, BOTTOM_Y)
    root:Hide()
    LG._root = root
    LoadColumns()

    -- Über die ganze Inhaltsfläche; gehört dem Raster und verschwindet mit ihm
    LG._bg = UI.CreateHubBackground(root, parent)

    BuildHead(root)
    BuildSearch(root)

    local top = HEAD_H + 8 + SEARCH_H + 10
    local sf = CreateFrame("ScrollFrame", "ArcadiaNexus_LibraryScroll", root)
    sf:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -top)
    sf:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -SCROLL_W, 0)
    local sc = CreateFrame("Frame", nil, sf)
    sc:SetWidth(GridWidth())
    sc:SetHeight(1)
    sf:SetScrollChild(sc)
    if UI.CreateNexusScrollbar then
        local bar = UI.CreateNexusScrollbar(sf, root)
        if bar then
            bar:ClearAllPoints()
            bar:SetPoint("TOPRIGHT", root, "TOPRIGHT", -4, -top)
            bar:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -4, 0)
        end
    end
    LG._sf, LG._sc = sf, sc

    local hint = sc:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetJustifyH("CENTER")
    hint:Hide()
    LG._hint = hint

    LG._tiles = MakePool("LibraryGrid.Tiles", CreateTile)
    LG._headers = MakePool("LibraryGrid.Headers", CreateHeader)

    -- Gamepad: Ansicht „Bibliothek“, solange das Raster zu sehen ist (auch Hub zu/auf, Spiel startet).
    root:SetScript("OnShow", function(self)
        local GI = UI.GamepadInput
        if GI and GI.SetLibrarySource then GI:SetLibrarySource("grid", self, LG.PAD_DECL) end
    end)
    root:SetScript("OnHide", function()
        local GI = UI.GamepadInput
        if GI and GI.SetLibrarySource then GI:SetLibrarySource("grid", nil) end
    end)
    return root
end

-- ============================================================
-- GAMEPAD
-- ============================================================
local function Within(f, ancestor)
    local p = f
    while p do
        if p == ancestor then return true end
        p = p.GetParent and p:GetParent()
    end
    return false
end

LG.PAD_DECL = {
    focus = {
        exclude = function(f)
            if f._padSkip then return true end
            local bar = LG._sf and LG._sf.ScrollBar
            if bar and Within(f, bar) then return true end
            -- Löschknopf im Suchfeld: Kreis leert die Suche
            return LG._search ~= nil and f ~= LG._search and Within(f, LG._search)
        end,
        back = function()
            if LG._search and (LG._search:GetText() or "") ~= "" then LG.SetQuery("") end
        end,
    },
}

-- ============================================================
-- NEUAUFBAU
-- ============================================================
local shownTiles = {}
local shownHeaders = {}

function LG.GetTiles()
    return shownTiles
end

function LG.GetHeaders()
    return shownHeaders
end

-- Gamepad-Fokus über den Neuaufbau hinweg: Die Pools vergeben Kacheln und Köpfe neu, das gewählte Element soll
-- aber dasselbe Spiel bzw. dieselbe Gruppe bleiben (Favorit umschalten, Gruppe auf-/zuklappen).
local function FocusKey()
    local GF = UI.GamepadFocus
    local cur = GF and GF.IsShown() and GF.Current()
    if not cur then return nil end
    if cur._libTile then return { tile = cur._gameId, group = cur._groupId } end
    if cur._libHeader then return { header = cur._groupId } end
    return nil
end

local function RestoreFocus(key)
    if not key then return end
    local GF = UI.GamepadFocus
    local found
    if key.header then
        for _, h in ipairs(shownHeaders) do if h._groupId == key.header then found = h end end
    else
        for _, t in ipairs(shownTiles) do
            if t._gameId == key.tile and (not found or t._groupId == key.group) then found = t end
        end
    end
    -- Nicht mehr da (Suche, zugeklappt): GamepadFocus wählt das Element nächst der letzten Position.
    if found and found ~= GF.Current() then GF:SetCurrent(found) end
end

local function RefreshGotd()
    local btn = LG._gotdBtn
    if not btn then return end
    local info = UI.GetGameOfDayInfo and UI.GetGameOfDayInfo()
    btn._gameId = info and info.id or nil
    if info then
        if btn.SetLabel then btn:SetLabel(info.label) end
        btn:Enable()
    else
        if btn.SetLabel then btn:SetLabel("–") end
        btn:Disable()
    end
    -- Knopf folgt dem Namen; das Logo hängt links am Knopf und rückt mit
    btn:FitLabel(GOTD_MIN_W, GOTD_MAX_W)
    local logo = LG._gotdLogo
    if logo then
        if info and info.logo then
            logo:SetTexture(info.logo)
            logo:Show()
        else
            logo:Hide()
        end
    end
end

-- Oberstes sichtbares Element (Kopf oder Kachel) samt Abstand zur Oberkante; nil, wenn ganz oben.
local function TopAnchor()
    local scroll = LG._sf:GetVerticalScroll()
    if scroll <= 0 then return nil end
    local best, bestH
    local function Look(list, h)
        for _, f in ipairs(list) do
            if f._y + h > scroll and (not best or f._y < best._y) then best, bestH = f, h end
        end
    end
    Look(shownHeaders, HDR_H)
    Look(shownTiles, LG.TILE_H)
    if not best then return nil end
    return { header = best._libHeader, group = best._groupId, game = best._gameId, part = (scroll - best._y) / bestH }
end

local function ScrollToAnchor(anchor)
    for _, f in ipairs(anchor.header and shownHeaders or shownTiles) do
        if f._groupId == anchor.group and (anchor.header or f._gameId == anchor.game) then
            local sf = LG._sf
            local target = f._y + anchor.part * (anchor.header and HDR_H or LG.TILE_H)
            sf:UpdateScrollChildRect() -- Scrollbereich gilt sonst erst im nächsten Frame
            sf:SetVerticalScroll(math.max(0, math.min(sf:GetVerticalScrollRange(), target)))
            return
        end
    end
end

-- Die Gruppe „Zuletzt gespielt“ kommt erst mit dem ersten Spiel dazu (oder fällt wieder weg). Dann verschiebt sich
-- alles darunter; was oben im Bild steht, soll dort bleiben. Während einer Suche fehlt sie immer, das zählt nicht.
local function RecentChanged(entries)
    if (A._filterState.query or "") ~= "" then return false end
    local shown = false
    for _, e in ipairs(entries) do if e.isRecentGrp then shown = true end end
    local changed = LG._recentShown ~= nil and LG._recentShown ~= shown
    LG._recentShown = shown
    return changed
end

function LG.Refresh()
    if not LG._root then return end
    if not LG._root:IsShown() then
        LG._dirty = true
        return
    end
    LG._dirty = false
    -- Sichtbar ist das Suchfeld des Rasters maßgeblich: Die versteckte Leiste leert den gemeinsamen Zustand beim
    -- Verstecken (auch beim Neuaufbau nach Registry-Änderungen), das Feld zeigt aber weiter den Text.
    if LG._search and A._filterState then A._filterState.query = LG._search:GetText() or "" end
    local focusKey = FocusKey()
    local entries = UI.GetLibraryEntries({ recent = LG.COLUMNS })
    local anchor = RecentChanged(entries) and TopAnchor()
    LG._tiles:ReleaseAll()
    LG._headers:ReleaseAll()
    for i = #shownTiles, 1, -1 do shownTiles[i] = nil end
    for i = #shownHeaders, 1, -1 do shownHeaders[i] = nil end
    LG._hint:Hide()

    local sc = LG._sc
    local activeId = ActiveId()
    local y, anyGame = 0, false
    for _, entry in ipairs(entries) do
        local hdr = LG._headers:Acquire({ parent = sc })
        if hdr then
            FillHeader(hdr, entry)
            hdr:SetPoint("TOPLEFT", sc, "TOPLEFT", 0, -y)
            hdr._y = y
            shownHeaders[#shownHeaders + 1] = hdr
        end
        y = y + HDR_H + HDR_GAP
        if #entry.games > 0 then anyGame = true end
        if entry.open then
            if #entry.games == 0 and entry.isFavGrp then
                LG._hint:SetText(L("fav_empty") or "No favorites yet.")
                LG._hint:ClearAllPoints()
                LG._hint:SetPoint("TOP", sc, "TOP", 0, -y)
                LG._hint:Show()
                y = y + HINT_H
            end
            for i, game in ipairs(entry.games) do
                local col = (i - 1) % LG.COLUMNS
                local row = math.floor((i - 1) / LG.COLUMNS)
                local tile = LG._tiles:Acquire({ parent = sc })
                if tile then
                    FillTile(tile, game, entry.label, activeId)
                    tile._groupId = entry.id
                    tile._y = y + row * (LG.TILE_H + LG.GAP)
                    tile:SetPoint("TOPLEFT", sc, "TOPLEFT", col * (LG.TILE_W + LG.GAP), -tile._y)
                    shownTiles[#shownTiles + 1] = tile
                end
            end
            local rows = math.ceil(#entry.games / LG.COLUMNS)
            if rows > 0 then y = y + rows * (LG.TILE_H + LG.GAP) end
        end
        y = y + HDR_GAP
    end
    -- Suche ohne Treffer: Hinweis unter den Köpfen
    if not anyGame and (A._filterState and A._filterState.query or "") ~= "" then
        LG._hint:SetText(L("library_no_results") or "No games found.")
        LG._hint:ClearAllPoints()
        LG._hint:SetPoint("TOP", sc, "TOP", 0, -y)
        LG._hint:Show()
        y = y + HINT_H
    end
    sc:SetHeight(math.max(y, 1))
    if UI.UpdateScrollbar then UI.UpdateScrollbar(LG._sf, sc) end
    if anchor then ScrollToAnchor(anchor) end
    RestoreFocus(focusKey)
end

-- ============================================================
-- KACHELGRÖSSE
-- ============================================================
--- Stufe aus dem Speicher übernehmen; was oben im Bild steht, bleibt im Blick.
function LG.ApplyColumns()
    if not LG._root or LG.COLUMNS == UI.GetLibraryColumns() then return end
    local anchor = LG._root:IsShown() and TopAnchor()
    LoadColumns()
    LG._sizeSlider:SetValue(SliderValue(LG.COLUMNS))
    LG.Refresh()
    if anchor then ScrollToAnchor(anchor) end
end

-- ============================================================
-- SICHTBARKEIT, SUCHE
-- ============================================================
function LG.Show()
    local root = LG._root
    if not root then
        local F = UI.GetF and UI.GetF()
        if not (F and F.content) then return end
        root = LG.Build(F.content)
    end
    -- Suche im Feld = gemeinsamer Zustand (die Leiste leert ihn beim Verstecken)
    local q = A._filterState and A._filterState.query or ""
    if LG._search and (LG._search:GetText() or "") ~= q then
        LG._muted = true
        LG._search:SetText(q)
        LG._muted = false
    end
    root:Show()
    RefreshGotd()
    LG.Refresh()
end

function LG.Hide()
    if LG._root then LG._root:Hide() end
end

function LG.IsShown()
    return LG._root ~= nil and LG._root:IsShown() and true or false
end

function LG.SetQuery(text)
    if not LG._search then
        A._filterState.query = text or ""
        return
    end
    LG._search:SetText(text or "")
end

--- Suche leeren (Reiterwechsel, Wechsel der Ansicht). Baut nur neu auf, wenn das Raster zu sehen ist.
function LG.ClearSearch()
    if LG._cancelTimer then LG._cancelTimer() end
    A._filterState.query = ""
    if LG._search then
        LG._muted = true
        LG._search:SetText("")
        LG._muted = false
    end
    LG.Refresh()
end

--- Suche in Raster und Leiste leeren (beide teilen _filterState.query).
function UI.ClearLibrarySearch()
    LG.ClearSearch()
    local F = UI.GetF and UI.GetF()
    local sb = F and F.catPanel and F.catPanel._sidebarSearchBox
    if sb and (sb:GetText() or "") ~= "" then sb:SetText("") end
    if UI.GamesPanelRelayout then ArcadiaNexus.SafeCall("LibraryGrid", UI.GamesPanelRelayout) end
end

-- „« Bibliothek“ (UI/GamesPanel/LibraryView.lua) liegt über dem Spielfenster, nicht darin: Zusatzziel der Fokus-Navigation.
if UI.GamepadFocus and UI.GamepadFocus.AddExtra then
    UI.GamepadFocus.AddExtra(function()
        local b = UI._libraryBack
        return b and b:IsVisible() and b or nil
    end)
end

-- Favoriten ändern Reihenfolge und Sterne; Spiele kommen und gehen mit der Registry.
if UI.FavMgr and UI.FavMgr.AddListener then
    UI.FavMgr:AddListener(function() LG.Refresh() end)
end
if A.Engine and A.Engine.On then
    A.Engine:On("HUB_REGISTRY_CHANGED", function() LG.Refresh() end)
end
-- E-SB10: Suche und Scrollposition bleiben bis zum Reiterwechsel.
if UI.Tabs and UI.Tabs.OnTabChanged then
    UI.Tabs.OnTabChanged(function(id, prevId)
        if prevId == id then return end
        LG.ClearSearch()
        if LG._sf then LG._sf:SetVerticalScroll(0) end
    end)
end

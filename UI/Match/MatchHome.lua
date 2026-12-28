--[[
    UI/Match/MatchHome.lua
    Startseite des Mehrspieler-Tabs, solange kein Spiel gewählt ist: offene Sitzungen aller Spiele, darunter die
    Mehrspieler-Titel als Kacheln (seit 1.3.1, vorher ein festes Bild).

    MatchHome.Build(parent, area, handlers)   parent = Ansicht, area = Fläche für den Hintergrund
        handlers.onGame(gameId)               Klick auf eine Kachel
        handlers.onSession(session)           Klick auf eine Sitzung (Eintrag aus MatchBrowser.List)
        handlers.policyText(session)          Text für die Beitrittsart
    MatchHome.Refresh()                       nur wenn sichtbar; läuft beim Anzeigen und danach alle 3 s
    Zeilen und Kacheln werden wiederverwendet, nichts wächst beim Auffrischen.
]]

local ArcadiaNexus = _G.ArcadiaNexus
if not ArcadiaNexus.HasMultiplayer or not ArcadiaNexus.HasMultiplayer() then
    return
end

local UI = ArcadiaNexus.UI
local H = {}
ArcadiaNexus.MatchHome = H

local INSET, SCROLL_W = 14, 22
local HEAD_H, HEAD_GAP, BLOCK_GAP = 24, 8, 14
local ROW_H, ROW_STEP, ROW_LOGO = 38, 42, 30
local COLUMNS, TILE_H, TILE_GAP, TILE_LOGO = 4, 150, 10, 96
local REFRESH_SEC = 3

local function Loc(key)
    local tbl = ArcadiaNexus.GetLocaleTable("UI")
    return tbl and tbl[key] or key
end

local function ContentWidth()
    local content = ArcadiaNexus.Layout and ArcadiaNexus.Layout.content
    return ((content and content.width) or 800) - INSET * 2 - SCROLL_W
end

local function Text(parent, font, justify)
    local fs = parent:CreateFontString(nil, "ARTWORK", font)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function StyleBox(btn)
    btn:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    btn:SetBackdropColor(0.05, 0.05, 0.08, 0.85)
    btn:SetBackdropBorderColor(0.55, 0.45, 0.20, 0.9)
    UI.CreateGoldHover(btn, 3, 3, 3, 3)
    btn:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(1.00, 0.82, 0.00, 1) end)
    btn:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.55, 0.45, 0.20, 0.9) end)
end

local function CreateHead(parent, width)
    local head = CreateFrame("Frame", nil, parent)
    head:SetSize(width, HEAD_H)
    UI.CreateRedBar(head)
    head._label = Text(head, "GameFontNormalLarge", "CENTER")
    head._label:SetPoint("CENTER", head, "CENTER", 0, -1)
    head._label:SetTextColor(1.00, 0.82, 0.00)
    head._side = Text(head, "GameFontHighlightSmall", "RIGHT")
    head._side:SetPoint("RIGHT", head, "RIGHT", -12, -1)
    return head
end

local function CreateRow(parent, width)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetSize(width, ROW_H)
    StyleBox(row)
    row._logo = row:CreateTexture(nil, "ARTWORK")
    row._logo:SetSize(ROW_LOGO, ROW_LOGO)
    row._logo:SetPoint("LEFT", row, "LEFT", 8, 0)
    local x = 8 + ROW_LOGO + 10
    row._game = Text(row, "GameFontNormal")
    row._game:SetPoint("LEFT", row, "LEFT", x, 0)
    row._game:SetWidth(260)
    row._host = Text(row, "GameFontHighlight")
    row._host:SetPoint("LEFT", row, "LEFT", x + 270, 0)
    row._host:SetWidth(170)
    row._seats = Text(row, "GameFontHighlight", "CENTER")
    row._seats:SetPoint("LEFT", row, "LEFT", x + 450, 0)
    row._seats:SetWidth(60)
    row._policy = Text(row, "GameFontNormal", "RIGHT")
    row._policy:SetPoint("RIGHT", row, "RIGHT", -14, 0)
    row._policy:SetWidth(150)
    row:SetScript("OnClick", function(self)
        if self._session then H._handlers.onSession(self._session) end
    end)
    return row
end

local function CreateTile(parent, width)
    local tile = CreateFrame("Button", nil, parent, "BackdropTemplate")
    tile:SetSize(width, TILE_H)
    StyleBox(tile)
    tile._logo = tile:CreateTexture(nil, "ARTWORK")
    tile._logo:SetSize(TILE_LOGO, TILE_LOGO)
    tile._logo:SetPoint("TOP", tile, "TOP", 0, -8)
    tile._name = Text(tile, "GameFontNormal", "CENTER")
    tile._name:SetPoint("BOTTOMLEFT", tile, "BOTTOMLEFT", 6, 25)
    tile._name:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -6, 25)
    tile._seats = Text(tile, "GameFontHighlightSmall", "CENTER")
    tile._seats:SetPoint("BOTTOMLEFT", tile, "BOTTOMLEFT", 6, 9)
    tile._seats:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -6, 9)
    tile:SetScript("OnClick", function(self)
        if self._gameId then H._handlers.onGame(self._gameId) end
    end)
    return tile
end

local function SetLogo(texture, gameId)
    local path = ArcadiaNexus.GameRegistry.GetLogo(gameId)
    if path then texture:SetTexture(path) end
    texture:SetShown(path ~= nil)
end

--- Nur Sitzungen von Spielen, die auch als Kachel erscheinen: unbekannte und ausgeblendete Spiele bleiben draußen.
local function OpenSessions(games)
    local known, out = {}, {}
    for _, game in ipairs(games) do known[game.id] = true end
    for _, session in ipairs(ArcadiaNexus.MatchBrowser and ArcadiaNexus.MatchBrowser.List() or {}) do
        if known[session.gameId] then out[#out + 1] = session end
    end
    return out
end

local function HintKey(restricted, groupSize, sessionCount)
    if restricted then return "match_hint_trial" end
    if sessionCount > 0 then return nil end
    return groupSize > 1 and "match_home_none" or "match_home_solo"
end

function H.Refresh()
    local view = H._view
    if not view or not view:IsVisible() then return end
    local Shell, MT = ArcadiaNexus.MatchShell, ArcadiaNexus.MatchTransport
    local GR = ArcadiaNexus.GameRegistry
    local sc, width = H._content, ContentWidth()
    local games = Shell.HostableGames()
    local sessions = OpenSessions(games)
    local groupSize = MT and MT.GroupSize() or 1

    H._sessionHead._label:SetText(#sessions > 0
        and ("%s (%d)"):format(Loc("match_home_sessions"), #sessions) or Loc("match_home_sessions"))
    H._sessionHead._side:SetText(groupSize > 1 and Loc("match_home_group"):format(groupSize) or Loc("match_home_no_group"))
    local y = HEAD_H + HEAD_GAP

    local restricted = Shell.IsAccountRestricted()
    local hintKey = HintKey(restricted, groupSize, #sessions)
    H._hint:SetShown(hintKey ~= nil)
    if hintKey then
        H._hint:SetText(Loc(hintKey))
        if restricted then H._hint:SetTextColor(0.95, 0.72, 0.35) else H._hint:SetTextColor(0.85, 0.78, 0.60) end
        H._hint:ClearAllPoints()
        H._hint:SetPoint("TOPLEFT", sc, "TOPLEFT", 10, -(y + 2))
        y = y + math.ceil(H._hint:GetStringHeight()) + 10
    end

    for i = 1, math.max(#sessions, #H._rows) do
        local row, session = H._rows[i], sessions[i]
        if session then
            if not row then
                row = CreateRow(sc, width)
                H._rows[i] = row
            end
            row._session = session
            SetLogo(row._logo, session.gameId)
            row._game:SetText(GR.GetLabel(session.gameId))
            row._host:SetText(session.host:match("^([^-]+)") or session.host)
            row._seats:SetText(("%d/%d"):format(session.taken, session.maxSeats))
            row._policy:SetText(H._handlers.policyText(session))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", sc, "TOPLEFT", 0, -y)
            row:Show()
            y = y + ROW_STEP
        else
            row._session = nil
            row:Hide()
        end
    end

    y = y + BLOCK_GAP
    H._gamesHead:ClearAllPoints()
    H._gamesHead:SetPoint("TOPLEFT", sc, "TOPLEFT", 0, -y)
    y = y + HEAD_H + HEAD_GAP

    local tileW = math.floor((width - TILE_GAP * (COLUMNS - 1)) / COLUMNS)
    for i = 1, math.max(#games, #H._tiles) do
        local tile, game = H._tiles[i], games[i]
        if game then
            if not tile then
                tile = CreateTile(sc, tileW)
                H._tiles[i] = tile
            end
            tile._gameId = game.id
            SetLogo(tile._logo, game.id)
            tile._name:SetText(GR.GetLabel(game.id))
            tile._seats:SetText(Loc(game.maxSeats > 2 and "match_home_seats_upto" or "match_home_seats"):format(game.maxSeats))
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", sc, "TOPLEFT", ((i - 1) % COLUMNS) * (tileW + TILE_GAP),
                -(y + math.floor((i - 1) / COLUMNS) * (TILE_H + TILE_GAP)))
            tile:Show()
        else
            tile._gameId = nil
            tile:Hide()
        end
    end
    y = y + math.ceil(#games / COLUMNS) * (TILE_H + TILE_GAP)

    -- Nur bei neuer Höhe: Das Auffrischen soll die Scrollposition nicht anfassen.
    if y ~= H._height then
        H._height = y
        sc:SetHeight(y)
        UI.UpdateScrollbar(H._scroll, sc)
    end
end

function H.Build(parent, area, handlers)
    if H._view then return H._view end
    H._handlers, H._rows, H._tiles = handlers, {}, {}
    local width = ContentWidth()

    local view = CreateFrame("Frame", nil, parent)
    view:SetAllPoints(parent)
    view:Hide()
    H._view = view
    UI.CreateHubBackground(view, area)

    local sf = CreateFrame("ScrollFrame", nil, view)
    sf:SetPoint("TOPLEFT", view, "TOPLEFT", INSET, 0)
    sf:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -(INSET + SCROLL_W), 12)
    local sc = CreateFrame("Frame", nil, sf)
    sc:SetSize(width, 1)
    sf:SetScrollChild(sc)
    local bar = UI.CreateNexusScrollbar(sf, view)
    bar:ClearAllPoints()
    bar:SetPoint("TOPRIGHT", view, "TOPRIGHT", -(INSET + 4), 0)
    bar:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", -(INSET + 4), 12)
    H._scroll, H._content = sf, sc

    H._sessionHead = CreateHead(sc, width)
    H._sessionHead:SetPoint("TOPLEFT", sc, "TOPLEFT", 0, 0)
    H._gamesHead = CreateHead(sc, width)
    H._gamesHead._label:SetText(Loc("match_home_games"))

    local hint = Text(sc, "GameFontNormal")
    hint:SetWidth(width - 20)
    hint:SetWordWrap(true)
    H._hint = hint

    -- Der Ticker hält Gruppengröße und abgelaufene Sitzungen aktuell; neue Sitzungen meldet der MatchBrowser sofort.
    local guard = ArcadiaNexus.TimerGuard.New()
    view:SetScript("OnShow", function()
        guard:Cancel()
        guard:EveryTicker(REFRESH_SEC, H.Refresh)
        H.Refresh()
    end)
    view:SetScript("OnHide", function() guard:Cancel() end)
    return view
end

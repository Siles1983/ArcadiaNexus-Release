local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus
    UI/Panels/CollectionsPanel.lua

    Das Tab „Sammlungen“ (docs/GDD/Sammlungen/01_KONZEPT.md §4): Trophäen in Vitrinen, nach Spiel gruppiert.
    Registry, Freischalten und Speicher liegen in Core/CollectionManager.lua; hier wird nur gezeigt und enthüllt.

    Aufbau: Kopfzeile mit Titel und Zählern links, rechts Filter, Suche und Größenregler (4 bis 8 Spalten, accountweit);
    darunter das scrollbare Raster. Gruppen klappbar: „Arcadia“ zuerst, dann die Spiele in der Reihenfolge der Bibliothek.
    Zustände: gesperrt = dunkles Fragezeichen, Tooltip nur mit dem Hinweis; bereit = leuchtendes Fragezeichen, Klick
    enthüllt; enthüllt = Trophäe (manche schweben, ein Klick zeigt ihre Jubelpose), Tooltip mit Name, Seltenheit, Bedingung und Datum. Die Suche findet nicht enthüllte
    Trophäen nur über das Spiel, sonst verriete sie den Namen.
    Nur sichtbare Reihen haben Rahmen: Layout() rechnet alle Plätze aus, Render() holt beim Scrollen Rahmen aus den Pools
    und gibt sie zurück. So bleibt das Tab auch mit einigen hundert Trophäen flüssig.
    Enthüllen: Gespeichert wird sofort beim Klick, die Animation ist nur Schau. `anims` hängt an der Trophäe,
    nicht am Rahmen: Neuaufbau und Scrollen stören sie nicht. Klick auf die Vitrine oder ins Freie springt ans Ende,
    Klick auf ein anderes Fragezeichen beendet die laufende und startet die neue. Schließen verliert nichts.
    Bilder: Vitrine, Fragezeichen und je Seltenheit ein Beschlag über der enthüllten Trophäe, nie vorher.

    Gamepad: Das sichtbare Tab meldet sich als Quelle „collections“ bei UI.GamepadInput an. Kreuz klickt (enthüllen, Jubelpose,
    Gruppe klappen), Kreis überspringt das Enthüllen und leert sonst die Suche. Der Größenregler bleibt der Maus vorbehalten.

    Exportiert (ArcadiaNexus.UI.CollectionsPanel):
        CP.Build(parent) → frame      einmal
        CP.Refresh()                  Neuaufbau; versteckt nichts (OnShow baut neu auf)
        CP.SetQuery(text) / CP.ClearSearch() / CP.SetFilter("all" | "ready" | "revealed" | "missing")
        CP.SetColumns(n) → bool
        CP.RevealAll()                alle bereiten; nur die im Bild mit Animation. CP.Skip() → bool springt ans Ende
        CP.Focus(trophyId)            zeigt diese Vitrine (Suche und Filter leer, Gruppe offen)
        CP.GetTiles() / CP.GetHeaders()   sichtbare Rahmen
]]

local A  = ArcadiaNexus
local UI = A.UI

local CP = {}
UI.CollectionsPanel = CP

local COLUMNS = { KEY = "collectionColumns", MIN = 4, MAX = 8, DEFAULT = 6 }
local GROUP_PREFIX = "col_" -- Klappzustand in ClientSettingsStore categoryGroupState
local GLOBAL_GROUP = "ARCADIA"

local INSET_X, TOP_Y, BOTTOM_Y = 14, 12, 12
local HEAD_H, HEAD_GAP = 28, 10
local SCROLL_W = 22 -- Platz für die Leiste rechts
local GAP = 10
local HDR_H, HDR_GAP = 24, 6
local HINT_H = 40
local SEARCH_W, FILTER_W, REVEAL_W = 170, 120, 170
local DEBOUNCE_SEC = 0.05
local ASSET = "Interface\\AddOns\\ArcadiaNexus\\UI\\Assets\\Collections\\"
-- Maße im Vitrinenbild (docs/GDD/Sammlungen/bau_vorlagen.py): Feld der Trophäe, ihre Standlinie auf dem Brett, Fragezeichen
local CASE = { W = 384, H = 512, FIELD = 288, FOOT = 420, QUESTION = 192, MIDDLE = 276 }
local WHOLE = { 1, 1, 0, 0, 1, 1 } -- Trophäe ohne box: das ganze Bild, quadratisch
-- Büste (trophy.bust): kleiner und hinter dem Sockel, der ihre abgeschnittene Unterkante verdeckt
local BUST = { FIELD = 240, FOOT = 372, SOCKLE = { 48, 348, 288, 72 } }
local HANG = { FIELD = 220, TOP = 52 } -- hängt von hier herab, die Oberkante knapp vor dem Holz des Bogens
local FRAMES_PER_SEC = 8
-- Beschlag je Seltenheit; Gewöhnlich bleibt blankes Holz.
local RIM = { rare = ASSET .. "col_rim_rare", epic = ASSET .. "col_rim_epic", legendary = ASSET .. "col_rim_legendary" }
-- Schmuck auf dem Brett in jeder dritten Vitrine: { Bild, x, y, Breite, Höhe }
local DECO = {
    [0] = { ASSET .. "col_deco_books", 36, 356, 88, 60 },
    [3] = { ASSET .. "col_deco_candle", 300, 332, 48, 84 },
    [6] = { ASSET .. "col_deco_ink", 36, 316, 68, 100 },
}
local DURATION = { reveal = 1.2, cheer = 1.0 }
local STAGGER = 0.12 -- „Alle enthüllen“: Abstand zwischen zwei Vitrinen

local FILTERS = { "all", "ready", "revealed", "missing" }
local STATE_OF_FILTER = { ready = "ready", revealed = "revealed", missing = "locked" }
-- Farbe der Seltenheit im Tooltip, wie bei Gegenständen in WoW
local RARITY = {
    common    = { 0.78, 0.74, 0.66 },
    rare      = { 0.00, 0.44, 0.87 },
    epic      = { 0.64, 0.21, 0.93 },
    legendary = { 1.00, 0.50, 0.00 },
}

local filter = "all"
local items = {}              -- Plätze von oben nach unten: { kind, group|trophy, state, x, y, h }
local shown = {}              -- [platz] = Rahmen
local columns, tileW, tileH
local totalH = 1
local anims = {}              -- [trophäen-id] = { kind = "reveal" | "cheer", t = Sekunden, < 0 = wartet noch }
local clock, ticking = 0, false
local revealingAll, muted = false, false

local function L(key) return A.LocaleText("UI", key) or key end

local function GridWidth()
    return (A.Layout.GetContentSize(false)) - INSET_X * 2 - SCROLL_W
end
local function ViewHeight()
    return select(2, A.Layout.GetContentSize(false)) - TOP_Y - HEAD_H - HEAD_GAP - BOTTOM_Y
end

--- Text der Trophäe in der aktiven Sprache; Englisch ist Pflicht und damit der Rückfall.
local function Text(trophy, field)
    local de = A.ActiveLocale == "deDE" and trophy[field .. "_de"]
    return type(de) == "string" and de ~= "" and de or trophy[field .. "_en"]
end

-- ============================================================
-- GRÖSSE
-- ============================================================
local function ValidColumns(n)
    return type(n) == "number" and n >= COLUMNS.MIN and n <= COLUMNS.MAX and n % 1 == 0
end

local function LoadColumns()
    local n = A.ClientSettingsStore.GetNumber(COLUMNS.KEY, COLUMNS.DEFAULT)
    columns = ValidColumns(n) and n or COLUMNS.DEFAULT
    tileW = math.floor((GridWidth() - GAP * (columns - 1)) / columns)
    tileH = math.floor(tileW * 4 / 3) -- S3: Vitrine im Verhältnis 3:4
end

-- ============================================================
-- VITRINE
-- ============================================================
local function IsRevealing(trophy)
    local anim = anims[trophy.id]
    return anim ~= nil and anim.kind == "reveal"
end

local function ShowTip(tile)
    local trophy = tile._trophy
    if IsRevealing(trophy) then
        UI.HideFrameTooltip() -- der Name kommt erst mit dem Bild
    elseif tile._state == "locked" then
        UI.ShowFrameTooltip(tile, nil, Text(trophy, "hint"))
    elseif tile._state == "ready" then
        UI.ShowFrameTooltip(tile, nil, L("collections_ready_tt"))
    else
        local c = RARITY[trophy.rarity]
        local text = ("|cff%02x%02x%02x%s|r\n%s"):format(c[1] * 255, c[2] * 255, c[3] * 255,
            L("collections_rarity_" .. trophy.rarity), Text(trophy, "desc"))
        local day = A.Format.Date(A.CollectionStore.Get().unlocked[trophy.id], { year4 = true })
        if day ~= "" then text = text .. "\n|cff999999" .. L("collections_earned"):format(day) .. "|r" end
        UI.ShowFrameTooltip(tile, Text(trophy, "title"), text)
    end
end

local function OnTileClick(tile)
    local trophy, state = tile._trophy, tile._state
    if not trophy then return end
    local own = IsRevealing(trophy)
    CP.Skip()
    if state == "ready" then
        CP.Reveal(trophy)
    elseif state == "revealed" and trophy.cheer and not own then
        anims[trophy.id] = { kind = "cheer", t = 0 }
        CP.StartLoop()
    end
end

local function CreateTile(poolParent)
    local tile = CreateFrame("Button", nil, poolParent)
    local case = tile:CreateTexture(nil, "BACKGROUND")
    case:SetAllPoints(tile)
    case:SetTexture(ASSET .. "col_case")
    tile._deco = tile:CreateTexture(nil, "BORDER")
    tile._glow = UI.CreateGoldActive(tile, 3, 3, 3, 3)
    UI.CreateGoldHover(tile, 3, 3, 3, 3)

    -- Trophäen externer Addons können Client-Symbole sein: Die nie mit Wrap- oder Filterangaben laden.
    local question = tile:CreateTexture(nil, "ARTWORK", nil, 1)
    question:SetTexture(ASSET .. "col_question")
    tile._question = question

    local art = tile:CreateTexture(nil, "ARTWORK", nil, 2)
    tile._art = art
    local shine = tile:CreateTexture(nil, "ARTWORK", nil, 3) -- dasselbe Bild noch einmal als Licht (flackern)
    shine:SetAllPoints(art)
    shine:SetBlendMode("ADD")
    tile._shine = shine
    tile._sockle = tile:CreateTexture(nil, "ARTWORK", nil, 4)
    tile._sockle:SetTexture(ASSET .. "col_sockle")
    tile._rim = tile:CreateTexture(nil, "ARTWORK", nil, 5)
    tile._rim:SetAllPoints(tile)

    -- Rauch und Glanz über den Nachbarn
    local fx = CreateFrame("Frame", nil, tile)
    fx:SetAllPoints(tile)
    fx:SetFrameLevel(tile:GetFrameLevel() + 5)
    tile._fx, tile._smoke = fx, {}
    for i = 1, 2 do
        local smoke = fx:CreateTexture(nil, "ARTWORK", nil, i)
        smoke:SetPoint("CENTER", question, "CENTER", 0, 0)
        smoke:SetTexture(ASSET .. "col_fx_smoke")
        tile._smoke[i] = smoke
    end
    local flash = fx:CreateTexture(nil, "BACKGROUND")
    flash:SetPoint("TOPLEFT", fx, "TOPLEFT", 3, -3)
    flash:SetPoint("BOTTOMRIGHT", fx, "BOTTOMRIGHT", -3, 3)
    flash:SetColorTexture(1.00, 0.85, 0.45, 1)
    flash:SetBlendMode("ADD")
    tile._flash = flash

    tile:SetScript("OnClick", OnTileClick)
    tile:SetScript("OnEnter", function(self)
        ShowTip(self)
    end)
    tile:SetScript("OnLeave", UI.HideFrameTooltip)
    tile:Hide()
    return tile
end

-- ============================================================
-- BEWEGUNG
-- ============================================================
--- Fortschritt 0 bis 1 zwischen den Zeitpunkten a und b
local function Progress(t, a, b) return math.max(0, math.min(1, (t - a) / (b - a))) end

--- Rechteck x, y, Breite, Höhe im Vitrinenbild
local function PlacePart(tile, tex, x, y, w, h)
    local k = tileW / CASE.W
    tex:SetSize(w * k, h * k)
    tex:SetPoint("TOPLEFT", tile, "TOPLEFT", x * k, -y * k)
end

--- Fest nach Gruppe und Nummer, damit sich beim Scrollen und Umschalten nichts ändert. Büsten haben keinen Platz dafür.
local function PlaceDeco(tile, trophy)
    local deco = not trophy.bust and DECO[(trophy.nr + #trophy.group) % 9]
    tile._deco:SetShown(deco and true or false)
    if deco then
        tile._deco:SetTexture(deco[1])
        PlacePart(tile, tile._deco, deco[2], deco[3], deco[4], deco[5])
    end
end

--- Das Motiv (trophy.box) füllt das Trophäenfeld und steht auf dem Brett; beim Vergrößern wächst es von dort nach oben.
--- Hängendes wächst vom Bogen nach unten, Schwebendes hält sich in der Mitte des Felds.
local function PlaceArt(tile, scale, y)
    local box = tile._trophy.box or WHOLE
    local w, h, left, top, bottom = box[1], box[2], box[3], box[4], box[6]
    local k = tileW / CASE.W
    local place = tile._trophy.hang and HANG or tile._trophy.bust and BUST or CASE
    local px = place.FIELD * k / math.max(box[5] - left, bottom - top) * scale
    local foot = place.FOOT and place.FOOT * k or HANG.TOP * k + (bottom - top) * px
    if tile._trophy.motion == "float" then foot = foot - (place.FIELD * k * scale - (bottom - top) * px) / 2 end
    tile._art:SetSize(w * px, h * px)
    tile._art:SetPoint("CENTER", tile, "CENTER", (w - left - box[5]) / 2 * px, CASE.H / 2 * k - foot + (bottom - h / 2) * px + y)
end

local function PlaceQuestion(tile, scale, angle)
    local k = tileW / CASE.W
    tile._question:SetSize(CASE.QUESTION * k * scale, CASE.QUESTION * k * scale)
    tile._question:SetPoint("CENTER", tile, "CENTER", 0, (CASE.H / 2 - CASE.MIDDLE) * k)
    tile._question:SetRotation(angle)
end

local function SetArtPath(tile, path)
    if tile._artPath == path then return end
    tile._artPath = path
    tile._art:SetTexture(path)
end

local function ShowArt(tile, on)
    tile._art:SetShown(on)
    tile._question:SetShown(not on)
    tile._shine:SetShown(on and tile._trophy.motion == "flicker" and not tile._trophy.frames)
    tile._sockle:SetShown(on and tile._trophy.bust == true)
    local rim = on and RIM[tile._trophy.rarity]
    if rim then tile._rim:SetTexture(rim) end
    tile._rim:SetShown(rim ~= nil and rim ~= false)
end

--- Bereit: alle drei Sekunden kurz wackeln, jede Vitrine zu ihrer eigenen Zeit; dazu ruhig leuchten.
local function DrawReady(tile)
    local t = (clock + tile._trophy.nr * 0.73) % 3
    PlaceQuestion(tile, 1, t < 0.6 and math.sin(t / 0.6 * math.pi * 4) * 0.22 * (1 - t / 0.6) or 0)
    tile._glow:SetAlpha(0.7 + 0.3 * math.sin(clock * 2.5))
end

--- Fragezeichen bläht sich auf, Rauch quillt, bei 0,4 s erscheint die Trophäe mit kurzem Glanz.
local function DrawReveal(tile, t)
    local out = t >= 0.4
    ShowArt(tile, out)
    tile._glow:SetAlpha(out and 0 or 1)
    if t < 0 then return DrawReady(tile) end
    if out then
        local p = Progress(t, 0.4, 0.8)
        PlaceArt(tile, 0.6 + 0.4 * p + 0.12 * math.sin(p * math.pi), 0)
    else
        PlaceQuestion(tile, 1 + 0.6 * Progress(t, 0, 0.35), 0)
    end
    local alpha = Progress(t, 0.18, 0.4) * (1 - Progress(t, 0.55, 1.2))
    local size = tileW * (0.6 + 0.8 * Progress(t, 0.18, 1.2))
    for i, smoke in ipairs(tile._smoke) do
        smoke:SetSize(size, size)
        smoke:SetRotation((i == 1 and 0.7 or -0.9) * t + i)
        smoke:SetAlpha(alpha)
    end
    tile._flash:SetAlpha(out and 0.6 * (1 - Progress(t, 0.4, 0.9)) or 0)
    tile._fx:Show()
end

--- Zwei ungleiche Wellen: unruhig wie eine Flamme, ohne zu blitzen. Mit frames wechseln sich stattdessen die Bilder ab.
local function DrawFlicker(tile)
    local trophy = tile._trophy
    if trophy.frames then
        SetArtPath(tile, trophy.frames[math.floor(clock * FRAMES_PER_SEC) % #trophy.frames + 1])
    else
        tile._shine:SetAlpha(0.18 + 0.10 * math.sin(clock * 9 + trophy.nr) + 0.08 * math.sin(clock * 23))
    end
end

--- Ein Bild der Animation. Rückgabe: true, solange sich hier etwas bewegt.
local function DrawTile(tile)
    local trophy, state = tile._trophy, tile._state
    local anim = anims[trophy.id]
    if anim and anim.kind == "reveal" then
        DrawReveal(tile, anim.t)
        return true
    elseif state == "ready" then
        DrawReady(tile)
        return true
    elseif state == "revealed" then
        local y = trophy.motion == "float" and 4 + 4 * math.sin(clock * 1.8 + trophy.nr) or 0 -- nie ins Brett
        -- Eine Büste hüpft nur so weit, wie der Sockel ihre Unterkante verdeckt.
        if anim then y = y + (trophy.bust and 4 or 10) * math.abs(math.sin(anim.t * math.pi * 2)) * (1 - anim.t / DURATION.cheer) end
        if trophy.motion == "flicker" then
            DrawFlicker(tile)
        else
            SetArtPath(tile, anim and trophy.cheer or trophy.art)
        end
        if anim or trophy.motion == "float" then
            PlaceArt(tile, 1, y)
            return true
        end
        return trophy.motion == "flicker"
    end
    return false
end

--- Ruhebild des Zustands; danach das aktuelle Bild einer Animation darüber.
local function FillTile(tile, item)
    local trophy, state = item.trophy, item.state
    local revealed, ready = state == "revealed", state == "ready"
    tile._trophy, tile._state = trophy, state
    tile:SetSize(tileW, tileH)
    if revealed then
        SetArtPath(tile, trophy.art)
        if trophy.motion == "flicker" and not trophy.frames then tile._shine:SetTexture(trophy.art) end
        PlaceArt(tile, 1, 0)
    end
    PlaceQuestion(tile, 1, 0)
    PlacePart(tile, tile._sockle, unpack(BUST.SOCKLE))
    PlaceDeco(tile, trophy)
    local lit = ready or IsRevealing(trophy)
    tile._question:SetDesaturated(not lit)
    tile._question:SetAlpha(lit and 1 or 0.45)
    ShowArt(tile, revealed)
    tile._glow:SetAlpha(ready and 1 or 0)
    tile._fx:Hide()
    DrawTile(tile)
end

-- ============================================================
-- GRUPPENKOPF (roter Balken wie im Raster der Bibliothek)
-- ============================================================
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
    hdr:SetScript("OnClick", function(self)
        local group = self._group
        if not group then return end
        A.ClientSettingsStore.SetGroupOpen(GROUP_PREFIX .. group.id, not group.open)
        CP.Refresh()
    end)
    hdr:Hide()
    return hdr
end

local function FillHeader(hdr, item)
    local group = item.group
    hdr._group = group
    UI.SetPlusMinus(hdr._icon, group.open)
    -- Immer der Stand der ganzen Gruppe, auch bei Suche und Filter
    local revealed, _, total = A.CollectionManager:GetCounts(group.id)
    hdr._lbl:SetText(("%s (%d/%d)"):format(group.label, revealed, total))
end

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
-- INHALT
-- ============================================================
--- Gruppen in Anzeigereihenfolge: Arcadia, Spiele wie in der Bibliothek, danach ausgeblendete alphabetisch.
local function SortedGroups()
    local GR, order, n = A.GameRegistry, { [GLOBAL_GROUP] = 0 }, 0
    for _, category in ipairs(UI.GetCategoryGroups(false)) do
        if not category.isFavGrp then
            for _, game in ipairs(category.games) do
                n = n + 1
                order[game.id] = n
            end
        end
    end
    local out = {}
    for _, group in ipairs(A.CollectionManager:GetGroups()) do
        local label = group.id == GLOBAL_GROUP and "Arcadia" or GR.GetLabel(group.id) or group.id
        out[#out + 1] = { id = group.id, label = label, trophies = group.trophies,
            open = A.ClientSettingsStore.GetGroupOpen(GROUP_PREFIX .. group.id, true) }
    end
    table.sort(out, function(a, b)
        local oa, ob = order[a.id] or math.huge, order[b.id] or math.huge
        if oa ~= ob then return oa < ob end
        if a.label ~= b.label then return a.label < b.label end
        return a.id < b.id
    end)
    return out
end

local function Query()
    return string.lower(strtrim(CP._search:GetText() or ""))
end

--- Trophäen der Gruppe nach Filter und Suche: { trophy, state }
local function Matching(group, query)
    local list = {}
    local byGroup = query == "" or string.find(string.lower(group.label), query, 1, true) ~= nil
    for _, trophy in ipairs(group.trophies) do
        local state = A.CollectionManager:GetState(trophy.id)
        local hit = byGroup
            or state == "revealed" and string.find(string.lower(Text(trophy, "title")), query, 1, true) ~= nil
        -- Was gerade enthüllt wird, bleibt auch im Filter „Bereit“ bis zum Ende stehen
        if hit and (filter == "all" or STATE_OF_FILTER[filter] == state or IsRevealing(trophy)) then
            list[#list + 1] = { trophy = trophy, state = state }
        end
    end
    return list
end

--- Rechnet alle Plätze aus, ohne Rahmen anzulegen.
local function Layout()
    items = {}
    local y, query = 0, Query()
    for _, group in ipairs(SortedGroups()) do
        local list = Matching(group, query)
        if #list > 0 then
            items[#items + 1] = { kind = "header", group = group, x = 0, y = y, h = HDR_H }
            y = y + HDR_H + HDR_GAP
            if group.open then
                for i, item in ipairs(list) do
                    item.kind, item.h = "tile", tileH
                    item.x = (i - 1) % columns * (tileW + GAP)
                    item.y = y + math.floor((i - 1) / columns) * (tileH + GAP)
                    items[#items + 1] = item
                end
                y = y + math.ceil(#list / columns) * (tileH + GAP)
            end
            y = y + HDR_GAP
        end
    end
    CP._hint:SetShown(#items == 0)
    totalH = math.max(y, #items == 0 and HINT_H or 1)
end

--- Rahmen nur für Plätze im Bild; eine Kachelhöhe Vorrat oben und unten.
local function Render()
    local top = CP._sf:GetVerticalScroll() - tileH
    local bottom = top + ViewHeight() + 2 * tileH
    local function InView(item) return item.y + item.h > top and item.y < bottom end
    for item, frame in pairs(shown) do
        if not InView(item) then
            shown[item] = nil
            CP._pools[item.kind]:Release(frame)
        end
    end
    for _, item in ipairs(items) do
        if not shown[item] and InView(item) then
            local frame = CP._pools[item.kind]:Acquire({ parent = CP._sc })
            if frame then
                shown[item] = frame
                if item.kind == "tile" then FillTile(frame, item) else FillHeader(frame, item) end
                frame:SetPoint("TOPLEFT", CP._sc, "TOPLEFT", item.x, -item.y)
            end
        end
    end
    CP.StartLoop()
end

--- Trophäe oder Gruppe unter dem Gamepad-Rahmen. Die Pools vergeben beim Neuaufbau die Rahmen neu, der Fokus soll auf
--- derselben Vitrine bleiben.
local function PadKey()
    local GF = UI.GamepadFocus
    if not GF.IsShown() then return nil end
    for item, frame in pairs(shown) do
        if frame == GF.Current() then return item.trophy or item.group.id end
    end
    return nil
end

local function RestorePad(key)
    if not key then return end
    for item, frame in pairs(shown) do
        if (item.trophy or item.group.id) == key then
            if frame ~= UI.GamepadFocus.Current() then UI.GamepadFocus:SetCurrent(frame) end
            return
        end
    end
    -- Nicht mehr da (Filter, zugeklappt): GamepadFocus wählt das Element nächst der letzten Position.
end

local function RefreshCounts()
    local revealed, ready, total = A.CollectionManager:GetCounts()
    CP._count:SetText(L("collections_count"):format(revealed, total))
    local btn = CP._revealAll
    if revealingAll then
        btn:SetLabel(L("collections_skip"))
    else
        btn:SetLabel(ready > 0 and L("collections_reveal_all_n"):format(ready) or L("collections_reveal_all"))
    end
    if revealingAll or ready > 0 then btn:Enable() else btn:Disable() end
end

function CP.Refresh()
    if muted or not CP._root or not CP._root:IsVisible() then return end
    local padKey = PadKey()
    Layout()
    for item, frame in pairs(shown) do CP._pools[item.kind]:Release(frame) end
    shown = {}
    CP._sc:SetHeight(totalH)
    -- Der neue Inhalt kann kürzer sein als die alte Position
    local range = math.max(0, totalH - ViewHeight())
    if CP._sf:GetVerticalScroll() > range then CP._sf:SetVerticalScroll(range) end
    Render()
    RefreshCounts()
    UI.UpdateScrollbar(CP._sf, CP._sc)
    RestorePad(padKey)
end

-- ============================================================
-- ENTHÜLLEN
-- ============================================================
local function AnyRevealing()
    for _, anim in pairs(anims) do if anim.kind == "reveal" then return true end end
    return false
end

--- Steht die Maus oder der Gamepad-Rahmen auf dieser Vitrine?
local function Hovered(frame)
    local GF = UI.GamepadFocus
    return frame:IsMouseOver() or GF.IsShown() and GF.Current() == frame
end

--- Nach dem Ende: Ruhebild, Knopf und, wenn Maus oder Gamepad noch darauf stehen, der Tooltip.
local function Settle()
    if not AnyRevealing() then revealingAll = false end
    if filter == "ready" and not AnyRevealing() then
        CP.Refresh() -- die enthüllten fallen jetzt aus dem Filter
    else
        for item, frame in pairs(shown) do
            if item.kind == "tile" and not anims[item.trophy.id] then FillTile(frame, item) end
        end
        RefreshCounts()
    end
    for item, frame in pairs(shown) do
        if item.kind == "tile" and Hovered(frame) and not anims[item.trophy.id] then
            ShowTip(frame)
        end
    end
end

local function Tick(dt)
    clock = clock + dt
    local ended, moving = false, false
    for id, anim in pairs(anims) do
        anim.t = anim.t + dt
        if anim.t >= DURATION[anim.kind] then
            anims[id] = nil
            ended = true
        end
    end
    if ended then Settle() end
    for item, frame in pairs(shown) do
        if item.kind == "tile" and DrawTile(frame) then moving = true end
    end
    ticking = moving or next(anims) ~= nil
    return ticking
end

--- Läuft nur, solange sich etwas bewegt; ruht mit dem Panel.
function CP.StartLoop()
    if ticking then return end
    ticking = true
    A.GameLoop.Animate(CP._root, Tick)
end

--- Laufendes Enthüllen ans Ende springen. Rückgabe: true, wenn etwas lief.
function CP.Skip()
    if not AnyRevealing() then return false end
    for id, anim in pairs(anims) do if anim.kind == "reveal" then anims[id] = nil end end
    Settle()
    return true
end

--- Die Animation steht vor dem Speichern bereit: TROPHY_REVEALED baut das Raster schon neu auf.
function CP.Reveal(trophy)
    anims[trophy.id] = { kind = "reveal", t = 0 }
    UI.HideFrameTooltip()
    if not A.CollectionManager:Reveal(trophy.id) then
        anims[trophy.id] = nil
        CP.Refresh()
    end
end

function CP.RevealAll()
    if revealingAll then CP.Skip() return end
    CP.Skip()
    local top = CP._sf:GetVerticalScroll()
    local bottom, delay = top + ViewHeight(), 0
    for _, item in ipairs(items) do
        if item.state == "ready" and item.y + item.h > top and item.y < bottom then
            anims[item.trophy.id] = { kind = "reveal", t = -delay }
            delay = delay + STAGGER
        end
    end
    revealingAll = delay > 0
    -- Erst sammeln: Enthüllen kann selbst neue Trophäen bereit machen, die bleiben für den nächsten Klick.
    local ready = {}
    for _, group in ipairs(A.CollectionManager:GetGroups()) do
        for _, trophy in ipairs(group.trophies) do
            if A.CollectionManager:GetState(trophy.id) == "ready" then ready[#ready + 1] = trophy.id end
        end
    end
    muted = true
    for _, id in ipairs(ready) do A.SafeCall("CollectionsPanel", A.CollectionManager.Reveal, A.CollectionManager, id) end
    muted = false
    CP.Refresh()
end

local function FromTop()
    CP._sf:SetVerticalScroll(0)
    CP.Refresh()
end

-- ============================================================
-- BEDIENUNG
-- ============================================================
function CP.SetFilter(value)
    if value ~= "all" and not STATE_OF_FILTER[value] then return end
    filter = value
    FromTop()
end

function CP.SetQuery(text) CP._search:SetText(text or "") end

--- Beim Verlassen des Reiters: ohne Neuaufbau, OnShow baut neu auf.
function CP.ClearSearch()
    if not CP._search then return end
    CP._muted = true
    CP._search:SetText("")
    CP._muted = false
    CP._search:ClearFocus()
end

function CP.Focus(trophyId)
    local trophy = A.CollectionManager:GetTrophy(trophyId)
    if not trophy or not CP._root then return end
    CP.ClearSearch()
    filter = "all"
    CP._filter:RefreshDisplay()
    A.ClientSettingsStore.SetGroupOpen(GROUP_PREFIX .. trophy.group, true)
    CP.Refresh()
    for _, item in ipairs(items) do
        if item.trophy == trophy then
            local middle = item.y - (ViewHeight() - item.h) / 2
            CP._sf:UpdateScrollChildRect() -- Scrollbereich gilt sonst erst im nächsten Frame
            CP._sf:SetVerticalScroll(math.max(0, math.min(middle, totalH - ViewHeight())))
            Render()
        end
    end
end

--- Spalten setzen und speichern. Die oberste sichtbare Vitrine bleibt im Blick.
function CP.SetColumns(n)
    if not ValidColumns(n) then return false end
    local scroll, anchor = CP._sf:GetVerticalScroll(), nil
    if scroll > 0 then
        for _, item in ipairs(items) do
            if item.y + item.h > scroll then anchor = item; break end
        end
    end
    A.ClientSettingsStore.SetNumber(COLUMNS.KEY, n)
    LoadColumns()
    CP._size:SetColumns(n)
    CP.Refresh()
    if anchor then
        for _, item in ipairs(items) do
            if item.kind == anchor.kind and item.trophy == anchor.trophy
                and (item.kind == "tile" or item.group.id == anchor.group.id) then
                CP._sf:UpdateScrollChildRect() -- Scrollbereich gilt sonst erst im nächsten Frame
                CP._sf:SetVerticalScroll(math.min(item.y, math.max(0, totalH - ViewHeight())))
                Render()
                break
            end
        end
    end
    return true
end

CP.PAD_DECL = {
    focus = {
        exclude = function(f)
            local Within = UI.GamepadFocus.Within
            return Within(f, CP._bar) or f ~= CP._search and Within(f, CP._search) -- Leiste; Löschknopf im Suchfeld
        end,
        back = function()
            if not CP.Skip() and CP._search:GetText() ~= "" then CP.SetQuery("") end
        end,
    },
}

local function Visible(kind)
    local out = {}
    for _, item in ipairs(items) do
        if item.kind == kind and shown[item] then out[#out + 1] = shown[item] end
    end
    return out
end
function CP.GetTiles() return Visible("tile") end
function CP.GetHeaders() return Visible("header") end

-- ============================================================
-- AUFBAU
-- ============================================================
local function BuildSearch(root)
    local sb = CreateFrame("EditBox", "ArcadiaNexus_CollectionsSearch", root, "SearchBoxTemplate")
    sb:SetSize(SEARCH_W, 26)
    sb:SetPoint("RIGHT", CP._size, "LEFT", -12, 0)
    sb:SetAutoFocus(false)
    local timer
    -- HookScript: SetScript überschriebe den Handler der Vorlage (Hinweistext „Suchen“)
    sb:HookScript("OnTextChanged", function()
        if timer then timer:Cancel(); timer = nil end
        if CP._muted then return end
        timer = C_Timer.NewTimer(DEBOUNCE_SEC, function()
            timer = nil
            FromTop()
        end)
    end)
    sb:HookScript("OnEscapePressed", function(self)
        self:ClearFocus()
        self:SetText("")
    end)
    CP._search = sb
end

local function BuildHead(root)
    local title = root:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", root, "TOPLEFT", INSET_X + 4, -TOP_Y - 6)
    title:SetText(L("tab_collections"))
    CP._count = root:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    CP._count:SetPoint("LEFT", title, "RIGHT", 12, 0)

    CP._size = UI.CreateTileSizeSlider(root, COLUMNS, columns, function(n)
        if n ~= columns then CP.SetColumns(n) end
    end, L("collections_size"), L("collections_size_tt"))
    CP._revealAll = UI.CreateArcadiaButton(root, "", REVEAL_W, HEAD_H)
    CP._revealAll:SetPoint("TOPRIGHT", root, "TOPRIGHT", -INSET_X, -TOP_Y)
    CP._revealAll:SetScript("OnClick", CP.RevealAll)
    CP._size:SetPoint("RIGHT", CP._revealAll, "LEFT", -12, 0)
    BuildSearch(root)

    local options = {}
    for i, key in ipairs(FILTERS) do options[i] = { key = key, label = L("collections_filter_" .. key) } end
    local dd = UI.CreateSimpleDropdown(root, 0, 0, FILTER_W, nil, options, function() return filter end, CP.SetFilter,
        { title = L("collections_filter"), text = L("collections_filter_tt") })
    dd:ClearAllPoints()
    dd:SetPoint("RIGHT", CP._search, "LEFT", -16, 0)
    CP._filter = dd
end

function CP.Build(parent)
    if CP._root then return CP._root end
    LoadColumns()
    local root = CreateFrame("Frame", "ArcadiaNexus_CollectionsPanel", parent)
    root:Hide()
    CP._root = root
    local bg = UI.CreateHubBackground(root)
    bg:SetTexture(ASSET .. "col_bg")
    bg:SetVertexColor(1, 1, 1)
    BuildHead(root)

    local top = TOP_Y + HEAD_H + HEAD_GAP
    local sf = CreateFrame("ScrollFrame", "ArcadiaNexus_CollectionsScroll", root)
    sf:SetPoint("TOPLEFT", root, "TOPLEFT", INSET_X, -top)
    sf:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -INSET_X - SCROLL_W, BOTTOM_Y)
    local sc = CreateFrame("Frame", nil, sf)
    sc:SetSize(GridWidth(), 1)
    sf:SetScrollChild(sc)
    local bar = UI.CreateNexusScrollbar(sf, root)
    bar:ClearAllPoints()
    bar:SetPoint("TOPRIGHT", root, "TOPRIGHT", -INSET_X - 4, -top)
    bar:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -INSET_X - 4, BOTTOM_Y)
    sf:HookScript("OnVerticalScroll", Render) -- nach der Leiste: Sie setzt ihren Empfänger mit SetScript
    CP._sf, CP._sc, CP._bar = sf, sc, bar

    CP._hint = sc:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    CP._hint:SetPoint("TOP", sc, "TOP", 0, -16)
    CP._hint:SetText(L("collections_none"))
    CP._hint:Hide()

    CP._pools = { tile = MakePool("Collections.Tiles", CreateTile), header = MakePool("Collections.Headers", CreateHeader) }

    root:SetScript("OnShow", function()
        CP.Refresh()
        UI.GamepadInput:SetLibrarySource("collections", root, CP.PAD_DECL)
    end)
    root:SetScript("OnHide", function()
        UI.GamepadInput:SetLibrarySource("collections", nil)
        anims, revealingAll = {}, false -- gespeichert ist längst; beim nächsten Öffnen steht alles fertig da
    end)
    -- Klick ins Freie: Das Panel nimmt selbst keine Maus, sonst ließe sich das Fenster hier nicht mehr ziehen.
    parent:HookScript("OnMouseDown", function()
        if root:IsVisible() then CP.Skip() end
    end)
    for _, event in ipairs({ "TROPHIES_UNLOCKED", "TROPHY_REVEALED", "HUB_REGISTRY_CHANGED" }) do
        A.Engine:On(event, CP.Refresh)
    end
    return root
end

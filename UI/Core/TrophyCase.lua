local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus
    UI/Core/TrophyCase.lua

    Die Vitrine einer Trophäe: Maße im Bild, Teile und ihre Lage. Gemeinsam für das Tab „Sammlungen“
    (UI/Panels/CollectionsPanel.lua, dort mit Bewegung) und die Präsentationsbox im Profil (UI/Panels/Stats_Showcase.lua, still).
    Felder einer Trophäe: Kopf von Core/CollectionManager.lua.

        TC.Height(breite)                 Höhe der Vitrine (3:4)
        TC.AddBack(tile) / TC.AddArt(tile)   Teile anlegen; dazwischen kommt der Goldrahmen des Aufrufers
        TC.Fit(tile, trophäe, breite)     Größe, Sockel und Schmuck; zuerst aufrufen
        TC.SetArt(tile, trophäe)          Ruhebild einsetzen
        TC.ShowStill(tile, trophäe, breite)  enthüllte Trophäe ohne Bewegung, alles in einem
        TC.PlaceArt / PlaceQuestion / SetArtPath / ShowArt   Einzelteile für die Animationen
        TC.Text(trophäe, feld) / RarityText / EarnedText / GroupLabel(gruppe)
]]

local A  = ArcadiaNexus
local UI = A.UI

local TC = { GLOBAL_GROUP = "ARCADIA" }
UI.TrophyCase = TC

local ASSET = "Interface\\AddOns\\ArcadiaNexus\\UI\\Assets\\Collections\\"
-- Maße im Vitrinenbild (docs/GDD/Sammlungen/bau_vorlagen.py): Feld der Trophäe, ihre Standlinie auf dem Brett, Fragezeichen
local CASE = { W = 384, H = 512, FIELD = 288, FOOT = 420, QUESTION = 192, MIDDLE = 276 }
local WHOLE = { 1, 1, 0, 0, 1, 1 } -- Trophäe ohne box: das ganze Bild, quadratisch
-- Büste (trophy.bust): kleiner und hinter dem Sockel, der ihre abgeschnittene Unterkante verdeckt
local BUST = { FIELD = 240, FOOT = 372, SOCKLE = { 48, 348, 288, 72 } }
local HANG = { FIELD = 220, TOP = 52 } -- hängt von hier herab, die Oberkante knapp vor dem Holz des Bogens
-- Beschlag je Seltenheit; Gewöhnlich bleibt blankes Holz.
local RIM = { rare = ASSET .. "col_rim_rare", epic = ASSET .. "col_rim_epic", legendary = ASSET .. "col_rim_legendary" }
-- Schmuck auf dem Brett in jeder dritten Vitrine: { Bild, x, y, Breite, Höhe }
local DECO = {
    [0] = { ASSET .. "col_deco_books", 36, 356, 88, 60 },
    [3] = { ASSET .. "col_deco_candle", 300, 332, 48, 84 },
    [6] = { ASSET .. "col_deco_ink", 36, 316, 68, 100 },
}
-- Farbe der Seltenheit im Tooltip, wie bei Gegenständen in WoW
local RARITY = {
    common    = { 0.78, 0.74, 0.66 },
    rare      = { 0.00, 0.44, 0.87 },
    epic      = { 0.64, 0.21, 0.93 },
    legendary = { 1.00, 0.50, 0.00 },
}

-- ============================================================
-- TEXTE
-- ============================================================
--- Text der Trophäe in der aktiven Sprache; Englisch ist Pflicht und damit der Rückfall.
function TC.Text(trophy, field)
    local de = A.ActiveLocale == "deDE" and trophy[field .. "_de"]
    return type(de) == "string" and de ~= "" and de or trophy[field .. "_en"]
end

--- Seltenheit in ihrer Farbe
function TC.RarityText(trophy)
    local c = RARITY[trophy.rarity]
    return ("|cff%02x%02x%02x%s|r"):format(c[1] * 255, c[2] * 255, c[3] * 255, A.LocaleText("UI", "collections_rarity_" .. trophy.rarity))
end

--- „Verdient am …“ oder nil ohne Datum
function TC.EarnedText(trophy)
    local day = A.Format.Date(A.CollectionStore.Get().unlocked[trophy.id], { year4 = true })
    return day ~= "" and A.LocaleText("UI", "collections_earned"):format(day) or nil
end

function TC.GroupLabel(groupId)
    return groupId == TC.GLOBAL_GROUP and "Arcadia" or A.GameRegistry.GetLabel(groupId) or groupId
end

-- ============================================================
-- TEILE
-- ============================================================
function TC.Height(w) return math.floor(w * 4 / 3) end

--- Vitrine und Schmuck, hinter allem anderen.
function TC.AddBack(tile)
    local case = tile:CreateTexture(nil, "BACKGROUND")
    case:SetAllPoints(tile)
    case:SetTexture(ASSET .. "col_case")
    tile._deco = tile:CreateTexture(nil, "BORDER")
end

--- Fragezeichen, Trophäe, Licht, Sockel und Beschlag.
function TC.AddArt(tile)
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
end

--- Rechteck x, y, Breite, Höhe im Vitrinenbild
local function PlacePart(tile, tex, x, y, w, h)
    local k = tile._w / CASE.W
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
function TC.PlaceArt(tile, scale, y)
    local box = tile._trophy.box or WHOLE
    local w, h, left, top, bottom = box[1], box[2], box[3], box[4], box[6]
    local k = tile._w / CASE.W
    local place = tile._trophy.hang and HANG or tile._trophy.bust and BUST or CASE
    local px = place.FIELD * k / math.max(box[5] - left, bottom - top) * scale
    local foot = place.FOOT and place.FOOT * k or HANG.TOP * k + (bottom - top) * px
    if tile._trophy.motion == "float" then foot = foot - (place.FIELD * k * scale - (bottom - top) * px) / 2 end
    tile._art:SetSize(w * px, h * px)
    tile._art:SetPoint("CENTER", tile, "CENTER", (w - left - box[5]) / 2 * px, CASE.H / 2 * k - foot + (bottom - h / 2) * px + y)
end

function TC.PlaceQuestion(tile, scale, angle)
    local k = tile._w / CASE.W
    tile._question:SetSize(CASE.QUESTION * k * scale, CASE.QUESTION * k * scale)
    tile._question:SetPoint("CENTER", tile, "CENTER", 0, (CASE.H / 2 - CASE.MIDDLE) * k)
    tile._question:SetRotation(angle)
end

function TC.SetArtPath(tile, path)
    if tile._artPath == path then return end
    tile._artPath = path
    tile._art:SetTexture(path)
end

function TC.ShowArt(tile, on)
    tile._art:SetShown(on)
    tile._question:SetShown(not on)
    tile._shine:SetShown(on and tile._trophy.motion == "flicker" and not tile._trophy.frames)
    tile._sockle:SetShown(on and tile._trophy.bust == true)
    local rim = on and RIM[tile._trophy.rarity]
    if rim then tile._rim:SetTexture(rim) end
    tile._rim:SetShown(rim ~= nil and rim ~= false)
end

--- Größe der Vitrine und alles, was darin fest steht. tile._w gilt danach für alle Einzelteile.
function TC.Fit(tile, trophy, w)
    tile._trophy, tile._w = trophy, w
    tile:SetSize(w, TC.Height(w))
    PlacePart(tile, tile._sockle, unpack(BUST.SOCKLE))
    PlaceDeco(tile, trophy)
end

function TC.SetArt(tile, trophy)
    TC.SetArtPath(tile, trophy.art)
    if trophy.motion == "flicker" and not trophy.frames then tile._shine:SetTexture(trophy.art) end
    TC.PlaceArt(tile, 1, 0)
end

function TC.ShowStill(tile, trophy, w)
    TC.Fit(tile, trophy, w)
    TC.SetArt(tile, trophy)
    tile._shine:SetAlpha(0.18)
    TC.ShowArt(tile, true)
end

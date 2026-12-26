local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus
    UI/GamesPanel/LibraryData.lua

    Gemeinsame Datenquelle der Spielebibliothek (docs/rebuild/PLAN_SPIELEBIBLIOTHEK.md, Schritt 1).
    Liefert die Gruppen und Spiele genau so, wie die Seitenleiste des Spiele-Reiters sie zeigt:
        - Gruppen aus UI.GetCategoryGroups(false) (Favoriten zuerst, Kategorien in Registry-Reihenfolge,
          Spiele alphabetisch, Favoriten in Nutzer-Reihenfolge)
        - je Spiel derselbe Filter wie die Leiste: UI.ShouldShowGame (Sichtbarkeit FILTER_SIDEBAR + Suchtext
          ArcadiaNexus._filterState.query)
        - Gruppen ohne sichtbares Spiel entfallen, die Favoriten-Gruppe bleibt immer (Leerhinweis)
        - Klappzustand derselbe wie in der Leiste (ClientSettingsStore categoryGroupState, Präfix "")
    Keine zweite Filter- oder Sortierlogik: Das Raster (Schritt 5) baut nur auf dieser Funktion auf.

    Exportiert:
        ArcadiaNexus.UI.GetLibraryEntries(opts) → groups[]
            { id, label, isFavGrp, open, games = { { id, label }, ... } }
            opts.recent = n: dazu die Gruppe „Zuletzt gespielt“ (isRecentGrp) mit höchstens n Spielen, direkt nach
            den Favoriten (nur das Raster, PLAN_BIBLIOTHEK_FEINSCHLIFF E-BF7)
        ArcadiaNexus.UI.GetLibraryGroupOpen(groupId) → bool
        ArcadiaNexus.UI.SetLibraryGroupOpen(groupId, open)
        ArcadiaNexus.UI.GetLibraryColumns() / SetLibraryColumns(n)   Spalten des Rasters, 3 bis 6
        ArcadiaNexus.UI.GetLibraryView() → "list" | "grid"      (Schritt 4, E-SB1: ClientSettingsStore libraryView)
        ArcadiaNexus.UI.SetLibraryView(view)                    (ohne /reload: Anker, Leiste, Startseite ↔ Raster,
                                                                 Knopf „Bibliothek“; leert die Suche)
        ArcadiaNexus.UI.OnLibraryViewChanged(fn)                fn(view) nach jedem Wechsel (Umschalter, Dropdown)
        ArcadiaNexus.UI.GetGameOfDayInfo() → { id, label, logo, category } | nil   (Startseite, Rasterkopf)

    Abhängigkeiten (zur Laufzeit, nicht zur Ladezeit):
        UI/GamesPanel/CategoryBuilder.lua  (UI.GetCategoryGroups)
        UI/GamesPanel/GamesPanel_Core.lua  (UI.ShouldShowGame)
        Core/Stores.lua                    (ClientSettingsStore.GetGroupOpen/SetGroupOpen)
]]

local UI = ArcadiaNexus.UI

-- Präfix des Spiele-Reiters in categoryGroupState (GamesPanel_Games.lua: groupStatePrefix = "").
local GROUP_STATE_PREFIX = ""

function UI.GetLibraryGroupOpen(groupId)
    local CS = ArcadiaNexus.ClientSettingsStore
    if CS and CS.GetGroupOpen then return CS.GetGroupOpen(GROUP_STATE_PREFIX .. groupId, true) end
    return true
end

function UI.SetLibraryGroupOpen(groupId, open)
    local CS = ArcadiaNexus.ClientSettingsStore
    if CS and CS.SetGroupOpen then CS.SetGroupOpen(GROUP_STATE_PREFIX .. groupId, open and true or false) end
end

local function Visible(game)
    local fn = UI.ShouldShowGame
    if fn then return fn(game) end
    return true
end

UI.LIBRARY_RECENT = "RECENT" -- Gruppen-ID von „Zuletzt gespielt“

--- „Zuletzt gespielt“: neuestes zuerst, ohne ausgeblendete und unbekannte Spiele. nil ohne Einträge und bei einer Suche.
local function RecentGroup(max)
    local RS, GR = ArcadiaNexus.RecentGamesStore, ArcadiaNexus.GameRegistry
    if not RS or (ArcadiaNexus._filterState and ArcadiaNexus._filterState.query or "") ~= "" then return nil end
    local games = {}
    for _, id in ipairs(RS.GetList()) do
        if #games >= max then break end
        local game = GR.GetById(id) and { id = id, label = GR.GetLabel(id) }
        if game and Visible(game) then games[#games + 1] = game end
    end
    if #games == 0 then return nil end
    local id = UI.LIBRARY_RECENT
    return { id = id, label = ArcadiaNexus.LocaleText("UI", "library_recent") or "Recently played",
        isFavGrp = false, isRecentGrp = true, open = UI.GetLibraryGroupOpen(id), games = games }
end

--- Gruppen und sichtbare Spiele der Bibliothek, frisch aus Registry, Favoriten, Filter und Suche.
function UI.GetLibraryEntries(opts)
    local out = {}
    local build = UI.GetCategoryGroups
    if not build then return out end
    for _, grp in ipairs(build(false)) do
        local games = {}
        for _, game in ipairs(grp.games or {}) do
            if Visible(game) then
                games[#games + 1] = { id = game.id, label = game.label }
            end
        end
        if #games > 0 or grp.isFavGrp then
            out[#out + 1] = {
                id       = grp.id,
                label    = grp.label,
                isFavGrp = grp.isFavGrp == true,
                open     = UI.GetLibraryGroupOpen(grp.id),
                games    = games,
            }
        end
    end
    local recent = opts and opts.recent and RecentGroup(opts.recent)
    if recent then
        table.insert(out, out[1] and out[1].isFavGrp and 2 or 1, recent)
    end
    return out
end

-- ============================================================
-- SPIEL DES TAGES (PLAN_BIBLIOTHEK_UMSCHALTER Schritt 3: eine Quelle für Startseite und Rasterkopf)
-- ============================================================
--- { id, label, logo (Pfad oder nil), category (Anzeigename oder nil) } oder nil ohne Spiel des Tages.
function UI.GetGameOfDayInfo()
    local CM = ArcadiaNexus.ChallengeManager
    local id = CM and CM.GetGameOfDay and CM:GetGameOfDay()
    if not id then return nil end
    local GR = ArcadiaNexus.GameRegistry
    local info = GR and GR.GetById and GR.GetById(id)
    local category
    local CR = ArcadiaNexus.CategoryRegistry
    if info and info.category and CR and CR.GetLabel then
        local loc = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("UI") or {}
        category = CR.GetLabel(info.category, function(key) return loc[key] end)
    end
    return {
        id       = id,
        label    = GR and GR.GetLabel and GR.GetLabel(id) or id,
        logo     = GR and GR.GetLogo and GR.GetLogo(id) or nil,
        category = category,
    }
end

-- ============================================================
-- KACHELGRÖSSE (PLAN_BIBLIOTHEK_FEINSCHLIFF Schritt 5, E-BF5; accountweit): Spalten des Rasters
-- ============================================================
UI.LIBRARY_COLUMNS = { KEY = "libraryColumns", MIN = 3, MAX = 6, DEFAULT = 4 }

local function ValidColumns(n)
    local C = UI.LIBRARY_COLUMNS
    n = tonumber(n)
    return n and n >= C.MIN and n <= C.MAX and n == math.floor(n) and n or nil
end

function UI.GetLibraryColumns()
    local C, CS = UI.LIBRARY_COLUMNS, ArcadiaNexus.ClientSettingsStore
    return ValidColumns(CS and CS.GetNumber and CS.GetNumber(C.KEY, C.DEFAULT)) or C.DEFAULT
end

--- Speichert und baut das Raster um. Ungültige Werte: false.
function UI.SetLibraryColumns(n)
    local CS = ArcadiaNexus.ClientSettingsStore
    n = ValidColumns(n)
    if not (n and CS and CS.SetNumber) then return false end
    CS.SetNumber(UI.LIBRARY_COLUMNS.KEY, n)
    local LG = UI.LibraryGrid
    if LG and LG.ApplyColumns then LG.ApplyColumns() end
    return true
end

-- ============================================================
-- ANSICHT LISTE / RASTER (Schritt 4, E-SB1; accountweit, Standard Liste)
-- ============================================================
local VIEW_KEY = "libraryView"
local VIEWS = { list = true, grid = true }

function UI.GetLibraryView()
    local CS = ArcadiaNexus.ClientSettingsStore
    local v = CS and CS.GetString and CS.GetString(VIEW_KEY, "list")
    return VIEWS[v] and v or "list"
end

-- Meldestelle (PLAN_BIBLIOTHEK_UMSCHALTER Schritt 1): Umschalter und Dropdown hören hier mit, statt einander zu kennen.
local viewListeners = {}

--- fn(view) nach jedem Wechsel der Ansicht.
function UI.OnLibraryViewChanged(fn)
    viewListeners[#viewListeners + 1] = fn
end

--- Wechsel ohne /reload. Läuft ein Spiel, wird es nur verschoben (Breite bleibt 800).
function UI.SetLibraryView(view)
    if not VIEWS[view] then return false end
    local CS = ArcadiaNexus.ClientSettingsStore
    if not (CS and CS.SetString) then return false end
    local changed = UI.GetLibraryView() ~= view
    CS.SetString(VIEW_KEY, view)
    if changed then
        -- Suche gilt nur für die Ansicht, in der sie getippt wurde (Leiste und Raster haben eigene Felder)
        if UI.ClearLibrarySearch then UI.ClearLibrarySearch() end
        local Tabs = UI.Tabs
        if Tabs and Tabs.RefreshPanelVisibility then Tabs.RefreshPanelVisibility() end
        if UI.WelcomePanel and UI.WelcomePanel.RefreshView then UI.WelcomePanel:RefreshView() end
        if UI.RefreshLibraryBack then UI.RefreshLibraryBack() end
        for _, fn in ipairs(viewListeners) do
            local ok, err = pcall(fn, view)
            if not ok and GH_LogError then GH_LogError("LibraryData", "OnLibraryViewChanged: " .. tostring(err)) end
        end
    end
    return true
end

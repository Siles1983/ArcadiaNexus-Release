--[[
    ArcadiaNexus
    UI/GamesPanel/FavoritesManager.lua

    Favoriten-Manager Singleton.
    Persistenz: FavoritesStore.

    Exportiert:
        ArcadiaNexus.UI.FavMgr  – Singleton mit IsFavorite/Add/Remove/Toggle/GetList
                                + RegisterRebuild/RebuildAll
                                + AddListener (bleibt beim Neuaufbau der Leisten, z. B. für das Raster)
]]

local ArcadiaNexus = _G.ArcadiaNexus

local FavMgr = {}

function FavMgr:IsFavorite(gameId)
    return ArcadiaNexus.FavoritesStore.IsFavorite(gameId)
end

function FavMgr:Add(gameId)
    ArcadiaNexus.FavoritesStore.Add(gameId)
end

function FavMgr:Remove(gameId)
    ArcadiaNexus.FavoritesStore.Remove(gameId)
end

function FavMgr:Toggle(gameId)
    if self:IsFavorite(gameId) then
        self:Remove(gameId)
    else
        self:Add(gameId)
    end
end

function FavMgr:GetList()
    return ArcadiaNexus.FavoritesStore.GetList()
end

-- Rebuild-Callbacks: alle Panels nach Favoriten-Änderung aktualisieren
local _rebuildFavCallbacks = {}

function FavMgr:RegisterRebuild(fn)
    table.insert(_rebuildFavCallbacks, fn)
end

-- Hörer, die ClearRebuildCallbacks überleben (PLAN_SPIELEBIBLIOTHEK Schritt 5: das Raster wird nicht mit den
-- Leisten neu gebaut).
local _listeners = {}

function FavMgr:AddListener(fn)
    if type(fn) == "function" then table.insert(_listeners, fn) end
end

function FavMgr:RebuildAll()
    for _, fn in ipairs(_rebuildFavCallbacks) do
        ArcadiaNexus.SafeCall("FavoritesManager", fn)
    end
    for _, fn in ipairs(_listeners) do
        ArcadiaNexus.SafeCall("FavoritesManager", fn)
    end
end

function FavMgr:ClearRebuildCallbacks()
    _rebuildFavCallbacks = {}
end

-- Export
ArcadiaNexus.UI.FavMgr = FavMgr

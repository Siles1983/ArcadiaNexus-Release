--[[
    ArcadiaNexus – Arcadia's Echo
    Games/ArcadiasEcho/Settings.lua
    runeTones: eigener Ton je Rune statt des Klickens (Siles, 2026-12-17). Den früheren Wert `theme` liest niemand mehr.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.AE_Settings = {}
local S = ArcadiaNexus.AE_Settings

S.Defaults = {
    difficulty      = "easy",
    soundEnabled    = true,
    soundOnFlash    = true,
    soundOnInput    = true,
    soundOnWin      = true,
    soundOnLose     = true,
    runeTones       = true,
}

local DB_KEY = "ARCADIASECHO"
local P = ArcadiaNexus.Persistence

local function GetDB()
    return P:GetGameSettings(DB_KEY)
end

function S:Get(key)
    local db = GetDB()
    if db[key] ~= nil then return db[key] end
    return self.Defaults[key]
end

function S:Set(key, value)
    local E = ArcadiaNexus.AE_Engine
    if key == "difficulty" then
        if E and E.activeGame then return false end
        if not ArcadiaNexus.AE_Themes.DIFFICULTY[value] then return false end
    end
    P:SetGameSetting(DB_KEY, key, value)
    if ArcadiaNexus.AE_Renderer then ArcadiaNexus.AE_Renderer:RefreshConfiguration() end
    return true
end

function S:Reset()
    local db = GetDB()
    for k in pairs(self.Defaults) do db[k] = nil end
    local E = ArcadiaNexus.AE_Engine
    if E and E.activeGame then db.difficulty = E.activeGame.board.difficulty end
    if ArcadiaNexus.AE_Renderer then ArcadiaNexus.AE_Renderer:RefreshConfiguration() end
end

function S:GetAll()
    local r = {}
    for k in pairs(self.Defaults) do r[k] = self:Get(k) end
    return r
end

-- ============================================================
--  ShellGame – Settings.lua
--  Persistente Einstellungen über Persistence/GameSettingsStore (kein direkter DB-Zugriff)
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.SHG_Settings = {}
local S = ArcadiaNexus.SHG_Settings

S.Defaults = {
    difficulty      = "easy",
    themeGroup      = "alliance",   -- "alliance" | "horde" | "neutral" | "random"
    theme           = "random",     -- konkreter Key oder "random"
    ball            = "random",     -- "blue"|"green"|"red"|"violett"|"yellow"|"random"
    chips           = 100,
    bet             = 25,
    soundEnabled    = true,
    soundOnReveal   = true,
    soundOnShuffle  = true,
    soundOnLift     = true,
    soundOnWin      = true,
    soundOnLose     = true,
    soundOnBankrupt = true,
}

local DB_KEY = "SHELLGAME"
local P = ArcadiaNexus.Persistence

local function GetDB()
    return P:GetGameSettings(DB_KEY)
end

function S:Get(key)
    local db = GetDB()
    if db[key] ~= nil then return db[key] end
    return self.Defaults[key]
end

function S:Set(key,value)
    if key=="difficulty" then
        if ArcadiaNexus.SHG_Engine.gameState or not ArcadiaNexus.SHG_Logic:IsDifficulty(value) then return false end
    end
    P:SetGameSetting(DB_KEY,key,value)
    local R=ArcadiaNexus.SHG_Renderer; if R and R.RefreshConfiguration then R:RefreshConfiguration() end
    return true
end

function S:Reset()
    local db = GetDB()
    for k in pairs(self.Defaults) do if k~="chips" and k~="bet" then db[k]=nil end end
    local E=ArcadiaNexus.SHG_Engine
    if E.gameState then db.difficulty=E.gameState.difficulty end
    local R=ArcadiaNexus.SHG_Renderer; if R and R.RefreshConfiguration then R:RefreshConfiguration() end
end

function S:GetAll()
    local r = {}
    for k in pairs(self.Defaults) do r[k] = self:Get(k) end
    return r
end

S.MAX_SLOTS=1
--- Roadmap 1.25 (R2): nur noch ein Slot. Spielstände in höheren Slots fallen weg, außer dort wartet ein
--- ungebuchtes Ergebnis (RESULT_PENDING) – das bleibt liegen, damit kein Ergebnis verloren geht.
function S:TrimSlots()
    local db=GetDB(); if type(db.slots)~="table" then return end
    for i=S.MAX_SLOTS+1,3 do
        local save=db.slots[i]
        if save~=nil and not (type(save)=="table" and save.phase=="RESULT_PENDING") then db.slots[i]=nil end
    end
end
--- Spielstand-Tabelle sicherstellen. Die frühere Umstellung alter chips-Felder (1.2.x) ist entfernt (Altformate Stufe A).
function S:EnsureSlots()
    local db=GetDB(); if type(db.slots)~="table" then db.slots={} end
end
function S:LoadSlot(slot) self:EnsureSlots(); self:TrimSlots(); return GetDB().slots[slot] end
function S:SaveSlot(slot,save)
    if not ArcadiaNexus.SHG_Logic:IsUnits(slot) or slot<1 or slot>S.MAX_SLOTS then return false end
    local db=GetDB(); db.slots=db.slots or {}; db.slots[slot]=save
    save.timestamp=time and time() or 0; return true -- Datum im Slot-Menü (Audit 1.3.0, N-034)
end
function S:DeleteSlot(slot)
    local E=ArcadiaNexus.SHG_Engine
    if E.gameState and E.activeSlot==slot then return false end
    local db=GetDB(); if db.slots then db.slots[slot]=nil end
    ArcadiaNexus.LocalResults:Prune(); return true
end

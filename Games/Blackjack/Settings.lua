-- ============================================================
--  Blackjack – Settings.lua
--  Persistente Einstellungen über Persistence/GameSettingsStore (kein direkter DB-Zugriff)
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.BJ_Settings = {}
local S = ArcadiaNexus.BJ_Settings

S.Defaults = {
    theme        = "neutral",
    aiCount      = 0,
    soundEnabled = true,
    soundOnDeal  = true,
    soundOnFlip  = true,
    soundOnWin   = true,
    soundOnLose  = true,
    soundOnBust  = true,
    soundOnChip  = true,
}

local DB_KEY = "BLACKJACK"
local P = ArcadiaNexus.Persistence

local function GetDB()
    return P:GetGameSettings(DB_KEY)
end

function S:Get(key)
    local db = GetDB()
    local E=ArcadiaNexus.BJ_Engine
    if key=="aiCount" and E and E.gameState then return E.gameState.aiCount end
    if db[key] ~= nil then return db[key] end
    return self.Defaults[key]
end

function S:Set(key,value)
    if self.Defaults[key]==nil then return false end
    if key=="aiCount" then return ArcadiaNexus.BJ_Engine:SetAICount(value) end
    P:SetGameSetting(DB_KEY,key,value); return true
end

function S:Reset()
    local db = GetDB()
    for k in pairs(self.Defaults) do db[k] = nil end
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
    if type(slot)~="number" or slot~=math.floor(slot) or slot<1 or slot>S.MAX_SLOTS then return false end
    local db=GetDB(); db.slots=db.slots or {}; db.slots[slot]=save
    save.timestamp=time and time() or 0; return true -- Zeitpunkt des Speicherns
end
--- Nach der Pleite ist der Tisch zu Ende: Der Spielstand ist frei, das Ergebnis schon gebucht (PLAN_REMASTER_9, A2).
function S:FreeSlot(slot,runId) ArcadiaNexus.LocalResults:FreeSlot(GetDB(),"slots",slot,runId) end
--- Pleite Tische aus 1.3.0 aufräumen.
function S:CleanSlots()
    ArcadiaNexus.LocalResults:FreeFinished("BLACKJACK",GetDB(),"slots",function(save) return save.phase=="GAMEOVER" end)
end
function S:DeleteSlot(slot)
    local E=ArcadiaNexus.BJ_Engine
    if E.gameState and E.activeSlot==slot then return false end
    local db=GetDB(); if db.slots then db.slots[slot]=nil end
    ArcadiaNexus.LocalResults:Prune(); return true
end
function S:_SetAICount(value) P:SetGameSetting(DB_KEY,"aiCount",value) end

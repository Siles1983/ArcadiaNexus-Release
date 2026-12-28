-- Preferences and independent, complete table saves. Reset never refills capital.
local ArcadiaNexus = _G.ArcadiaNexus
local A=_G.ArcadiaNexus
local S={MAX_SLOTS=1}; A.HOL_Settings=S
S.Defaults={theme="neutral",soundEnabled=true,soundOnFlip=true,
    soundOnCorrect=true,soundOnWrong=true,soundOnCashout=true}
local function DB() return A.Persistence:GetGameSettings("HIGHERORLOWER") end
function S:Get(key)
    local db=DB(); if db[key]~=nil then return db[key] end
    return self.Defaults[key]
end
function S:Set(key,value)
    if self.Defaults[key]==nil then return false end
    A.Persistence:SetGameSetting("HIGHERORLOWER",key,value); return true
end
function S:Reset()
    local db=DB()
    for k in pairs(self.Defaults) do db[k]=nil end
end
function S:GetAll() local out={}; for k in pairs(self.Defaults) do out[k]=self:Get(k) end; return out end
--- Spielstand-Tabelle sicherstellen. Die frühere Umstellung alter chips-Felder (1.2.x) ist entfernt (Altformate Stufe A).
function S:EnsureSlots()
    local db=DB(); if type(db.slots)~="table" then db.slots={} end
    db.variant,db.soundOnJoker=nil,nil -- Einstellungen des entfernten Joker-Modus
end
--- Roadmap 1.25 (R2): nur noch ein Slot. Spielstände in höheren Slots fallen weg, außer dort wartet ein
--- ungebuchtes Ergebnis (RESULT_PENDING) – das bleibt liegen, damit kein Ergebnis verloren geht.
--- Stände mit alten Regeln (Joker, alte Gewinnleiter) fallen in jedem Slot weg, auch ungebuchte (HL4, 2026-12-24).
function S:TrimSlots()
    local db=DB(); if type(db.slots)~="table" then return end
    for i=1,3 do
        local save=db.slots[i]
        if type(save)=="table" and save.ruleVersion~=A.HOL_Logic.RULE_VERSION then db.slots[i]=nil
        elseif i>S.MAX_SLOTS and save~=nil and not (type(save)=="table" and save.phase=="RESULT_PENDING") then db.slots[i]=nil end
    end
end
function S:LoadSlot(slot) self:EnsureSlots(); self:TrimSlots(); return DB().slots[slot] end
function S:SaveSlot(slot,save)
    if type(slot)~="number" or slot~=math.floor(slot) or slot<1 or slot>S.MAX_SLOTS then return false end
    local db=DB(); db.slots=db.slots or {}; db.slots[slot]=save
    save.timestamp=time and time() or 0; return true -- Zeitpunkt des Speicherns
end
--- Nach der Pleite ist der Tisch zu Ende: Der Spielstand ist frei, das Ergebnis schon gebucht (PLAN_REMASTER_9, A2).
function S:FreeSlot(slot,runId) ArcadiaNexus.LocalResults:FreeSlot(DB(),"slots",slot,runId) end
--- Pleite Tische aus 1.3.0 aufräumen.
function S:CleanSlots()
    ArcadiaNexus.LocalResults:FreeFinished("HIGHERORLOWER",DB(),"slots",function(save) return save.phase=="GAMEOVER" end)
end
function S:DeleteSlot(slot)
    local E=A.HOL_Engine; if E.gameState and E.activeSlot==slot then return false end
    local db=DB(); if db.slots then db.slots[slot]=nil end
    A.LocalResults:Prune(); return true
end

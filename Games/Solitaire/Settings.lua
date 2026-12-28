-- Existing three saves stay in the original .saves path; no parallel persistence.
local ArcadiaNexus = _G.ArcadiaNexus
local A=_G.ArcadiaNexus
local S={MAX_SLOTS=3}; A.SOL_Settings=S
S.Defaults = {
    theme        = "neutral",
    mode         = "1card",
    soundEnabled = true,
    soundOnDeal  = true,
    soundOnPlace = true,
    soundOnFnd   = true,
    soundOnInval = true,
    soundOnWin   = true,
    soundOnUndo  = true,
}

local function DB() return A.Persistence:GetGameSettings("SOLITAIRE") end
function S:Get(key)
    local E=A.SOL_Engine
    if key=="mode" and E and E.gameState then return E.gameState.mode end
    local db=DB(); if db[key]~=nil then return db[key] end; return self.Defaults[key]
end
function S:Set(key,value)
    if self.Defaults[key]==nil then return false end
    if key=="mode" then return A.SOL_Engine:SetMode(value) end
    A.Persistence:SetGameSetting("SOLITAIRE",key,value); return true
end
function S:_SetMode(mode) A.Persistence:SetGameSetting("SOLITAIRE","mode",mode) end
function S:Reset()
    local db=DB(); for key in pairs(self.Defaults) do
        if key~="mode" or not (A.SOL_Engine and A.SOL_Engine.gameState) then db[key]=nil end
    end
end
function S:GetAll() local out={}; for key in pairs(self.Defaults) do out[key]=self:Get(key) end; return out end
local function Slot(slot) return type(slot)=="number" and slot==math.floor(slot) and slot>=1 and slot<=3 end
function S:EnsureSaves()
    local db=DB(); db.saves=db.saves or {}; if not Slot(db.activeSlot) then db.activeSlot=1 end
    -- Altformate entfernt (Stufe A): savedMode/…-Felder und Mid-Games ohne saveVersion aus 1.2.x werden nicht mehr
    -- umgestellt; solche Stände sind nicht fortsetzbar und bleiben unverändert.
    return db.saves
end
function S:GetActiveSlot() self:EnsureSaves(); return DB().activeSlot end
function S:SetActiveSlot(slot) if not Slot(slot) then return false end; DB().activeSlot=slot; return true end
function S:LoadSlot(slot) slot=slot or self:GetActiveSlot(); if not Slot(slot) then return nil end; return self:EnsureSaves()[slot] end
function S:SaveSlot(slot,data)
    if not Slot(slot) then return false end
    self:EnsureSaves()[slot]=data; return true
end
function S:DeleteSlot(slot)
    local E=A.SOL_Engine; if not Slot(slot) or E.gameState and E.activeSlot==slot then return false end
    self:EnsureSaves()[slot]=nil; A.LocalResults:Prune(); return true
end
--- Beendete Runde: Slot freigeben und buchen (LR:BookFinished).
function S:BookFinished(slot,data) return A.LocalResults:BookFinished(DB(),"saves",slot,data) end
--- Offene Ergebnisse nachbuchen, beendete Altstände aufräumen.
function S:CleanSlots()
    local LR,db=A.LocalResults,DB()
    LR:RetryFinished(db)
    LR:FreeFinished("SOLITAIRE",db,"saves",function(save)
        local phase=type(save.midGame)=="table" and save.midGame.phase
        return phase=="WIN" or phase=="LOSS"
    end)
end
function S:SaveGame(gs)
    local slot=A.SOL_Engine.activeSlot or self:GetActiveSlot()
    return self:SaveSlot(slot,{mode=gs.mode,score=gs.score,elapsed=gs.elapsed,runId=gs.runId,
        midGame=A.SOL_Logic:DeepCopy(gs),timestamp=GetServerTime()})
end
function S:LoadGame(slot)
    local L=A.SOL_Logic; local save=self:LoadSlot(slot); local gs=save and L:DeepCopy(save.midGame)
    if gs and L:ValidateSave(gs) then L:SortFoundations(gs) end
    return gs
end
function S:HasSavedGame(slot) return A.SOL_Engine:CanContinueSave(self:LoadSlot(slot)) end
function S:_DeepCopy(value) return A.SOL_Logic:DeepCopy(value) end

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
    repeatBet       = true,         -- letzten Einsatz zu Beginn der Runde gleich wieder setzen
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

-- Ein Konto je Schwierigkeit: db.slots.easy, .normal, .hard (docs/GDD/ShellGame/04_KONZEPT_Konten.md §1).
-- Der Name `slots` bleibt, weil LocalResults:Prune dort die noch gebrauchten Belege findet.
S.MAX_SLOTS=3
local function IsAccount(slot) return ArcadiaNexus.SHG_Logic:IsDifficulty(slot) end

--- Konten sicherstellen. Stände aus 1.3.0 (slots[1], selten 2 und 3) wandern in das Konto ihrer Schwierigkeit. Ist es belegt
--- oder der Stand nicht lesbar, bleibt er liegen; später frei gewordene Konten nehmen ihn dann auf. Beliebig oft wiederholbar.
function S:EnsureSlots()
    local db=GetDB(); if type(db.slots)~="table" then db.slots={} end
    local slots,Logic=db.slots,ArcadiaNexus.SHG_Logic
    for i=1,3 do
        local save=slots[i]
        if save~=nil and Logic:ValidateSave(save) and save.phase~="GAMEOVER" and slots[save.difficulty]==nil then
            slots[save.difficulty],slots[i]=save,nil
        end
    end
end
function S:LoadSlot(slot) self:EnsureSlots(); return GetDB().slots[slot] end
function S:SaveSlot(slot,save)
    if not IsAccount(slot) then return false end
    local db=GetDB(); db.slots=db.slots or {}; db.slots[slot]=save
    save.timestamp=time and time() or 0; return true -- Zeitpunkt des Speicherns
end
--- Nach der Pleite ist der Tisch zu Ende: Das Konto ist frei, das Ergebnis schon gebucht (PLAN_REMASTER_9, A2).
function S:FreeSlot(slot,runId) ArcadiaNexus.LocalResults:FreeSlot(GetDB(),"slots",slot,runId) end
--- Pleite Tische aus 1.3.0 aufräumen.
function S:CleanSlots()
    ArcadiaNexus.LocalResults:FreeFinished("SHELLGAME",GetDB(),"slots",function(save) return save.phase=="GAMEOVER" end)
end
function S:DeleteSlot(slot)
    local E=ArcadiaNexus.SHG_Engine
    if E.gameState and E.activeSlot==slot then return false end
    local db=GetDB(); if db.slots then db.slots[slot]=nil end
    ArcadiaNexus.LocalResults:Prune(); return true
end

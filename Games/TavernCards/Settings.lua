-- ============================================================
--  Tavern Cards – Settings.lua
-- ============================================================

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.TC_Settings = {}
local S = ArcadiaNexus.TC_Settings

S.Defaults = {
    difficulty      = "easy",
    aiCount         = 1,
    gameMode        = "single",
    pointTarget     = 500,
    theme           = "neutral",
    playerCharacter = "innkeeper",
    randomPlayerCharacter = false,
    showCardTooltips = true,
    showHouseRulesButton = true,
    soundEnabled    = true,
    soundOnPlay     = true,
    soundOnDraw     = true,
    soundOnShuffle  = true,
    soundOnSpecial  = true,
    soundOnLastCall = true,
    soundOnPenalty  = true,
    soundOnWin      = true,
    soundOnLose     = true,
    rules = {
        stackDraw2     = true,
        stackDraw4     = true,
        playDrawn      = true,
        unoCallRule    = true,
        challengeDraw4 = true,
    },
    stats = {
        played = 0, won = 0, lost = 0,
        unosCalled = 0, unosMissed = 0, unosCaught = 0,
    },
    pausedState = nil,
}

local DB_KEY = "TAVERNCARDS"
local P = ArcadiaNexus.Persistence

local function GetDB()
    local db = P:GetGameSettings(DB_KEY)
    -- Bis 1.3.1 galt „Karte ziehen“ auch fürs Mischen, „Sonderkarten“ auch für „Letzte Runde!“ und Strafkarten. Wer das
    -- abgeschaltet hatte, behält es dort einmalig aus; danach sind die Schalter unabhängig.
    if not db.cardSoundsSplit then
        for key, old in pairs({ soundOnShuffle = "soundOnDraw", soundOnLastCall = "soundOnSpecial", soundOnPenalty = "soundOnSpecial" }) do
            if db[old] == false and db[key] == nil then db[key] = false end
        end
        db.cardSoundsSplit = true
    end
    return db
end

function S:Get(key)
    local db = GetDB()
    local E = ArcadiaNexus.TC_Engine
    local gs = E and E.mode == "hotseat" and E.gameState
    if gs and (key == "difficulty" or key == "aiCount" or key == "gameMode" or key == "pointTarget" or key == "rules") then
        if key == "rules" then return ArcadiaNexus.TC_Logic:CloneGameState(gs.rules) end
        return gs[key]
    end
    if key=="rules" and E and E.mode~="hotseat" and E.match and (E.match:GetState()=="PLAYING" or E.match:GetState()=="FINISHED") then
        local board=E:GetBoardState(); if board then return ArcadiaNexus.TC_Logic:CloneGameState(board.rules) end
    end
    if key == "rules" then
        local r = db.rules or {}
        local out = {}
        for k, v in pairs(self.Defaults.rules) do
            if r[k] ~= nil then out[k] = r[k] else out[k] = v end
        end
        return out
    end
    if key == "stats" then
        local st = db.stats or {}
        local out = {}
        for k, v in pairs(self.Defaults.stats) do
            out[k] = st[k] or v
        end
        -- The leaderboard owns completed-game W/L. Retain historical action counters as stored.
        local SM=ArcadiaNexus.ScoreManager
        local entries=SM and SM.GetAllEntries and SM:GetAllEntries("TAVERNCARDS")
        if entries and next(entries) then
            out.played=0; out.won=0; out.lost=0
            for _,entry in pairs(entries) do out.played=out.played+((tonumber(entry.gamesPlayed) or 0)>0 and tonumber(entry.gamesPlayed) or (entry.wins or 0)+(entry.losses or 0)+(entry.draws or 0)); out.won=out.won+(entry.wins or 0); out.lost=out.lost+(entry.losses or 0) end
        end
        return out
    end
    if key == "playerCharacter" then   -- auch Figuren aus 1.2.4
        return ArcadiaNexus.TC_Guests:Map(db.playerCharacter) or self.Defaults.playerCharacter
    end
    if db[key] ~= nil then return db[key] end
    return self.Defaults[key]
end

function S:IsConfigurationLocked()
    local E=ArcadiaNexus.TC_Engine
    return E and (E.gameState~=nil or E.mode~="hotseat" and E.match~=nil) or false
end
function S:Set(key, value)
    if self:IsConfigurationLocked() and (key=="difficulty" or key=="aiCount" or key=="gameMode" or key=="pointTarget" or key=="rules") then return false end
    P:SetGameSetting(DB_KEY, key, value)
    if key=="showCardTooltips" or key=="showHouseRulesButton" then
        local R=ArcadiaNexus.TC_Renderer
        if R and R.RefreshDisplayOptions then R:RefreshDisplayOptions() end
    end
    return true
end

function S:GetRule(key)
    return self:Get("rules")[key]
end

function S:SetRule(key, value)
    local rules = self:Get("rules")
    rules[key] = value
    return self:Set("rules", rules)
end

function S:GetAll()
    local r = {}
    for k in pairs(self.Defaults) do
        if k ~= "pausedState" then r[k] = self:Get(k) end
    end
    return r
end

S.MAX_SLOTS=3
local function Slot(slot) return type(slot)=="number" and slot==math.floor(slot) and slot>=1 and slot<=3 end
function S:EnsureSlots()
    local db=GetDB(); db.slots=db.slots or {}; if not Slot(db.activeSlot) then db.activeSlot=1 end
    -- Altformat pausedState (1.2.x) wird nicht mehr nach Slot 1 umgestellt (Altformate Stufe A).
    return db.slots
end
function S:GetActiveSlot() self:EnsureSlots(); return GetDB().activeSlot end
function S:SetActiveSlot(slot) if not Slot(slot) then return false end; GetDB().activeSlot=slot; return true end
function S:LoadSlot(slot) slot=slot or self:GetActiveSlot(); return Slot(slot) and self:EnsureSlots()[slot] or nil end
--- Beendete Partie: Slot freigeben und buchen (LR:BookFinished).
function S:BookFinished(slot,data) return ArcadiaNexus.LocalResults:BookFinished(GetDB(),"slots",slot,data) end
--- Offene Ergebnisse nachbuchen, beendete Altstände aufräumen.
function S:CleanSlots()
    local LR,db=ArcadiaNexus.LocalResults,GetDB()
    LR:RetryFinished(db)
    LR:FreeFinished(DB_KEY,db,"slots",function(save) return save.phase=="FINISHED" end)
end
function S:SaveGame(gs)
    local E=ArcadiaNexus.TC_Engine; local slot=E.activeSlot or self:GetActiveSlot()
    local save=ArcadiaNexus.TC_Logic:CloneGameState(gs)
    save.timestamp=time and time() or 0 -- Datum im Slot-Menü (Audit 1.3.0, N-034)
    self:EnsureSlots()[slot]=save
end
function S:DeleteSlot(slot)
    local E=ArcadiaNexus.TC_Engine
    if not Slot(slot) or E.gameState and E.activeSlot==slot then return false end
    self:EnsureSlots()[slot]=nil; ArcadiaNexus.LocalResults:Prune(); return true
end

function S:Reset()
    for k, v in pairs(self.Defaults) do
        if k ~= "stats" and k ~= "pausedState" then
            if k == "rules" then
                local rules = {}
                for rk, rv in pairs(v) do rules[rk] = rv end
                self:Set("rules", rules)
            else
                self:Set(k, v)
            end
        end
    end
end

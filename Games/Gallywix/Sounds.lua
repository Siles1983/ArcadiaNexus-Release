-- Local presentation only: settings never change rules or MATCH timing.
local ArcadiaNexus = _G.ArcadiaNexus
local A=ArcadiaNexus
A.GWX_Sounds={}
local S=A.GWX_Sounds
-- Reihenfolge der Schalter. Mit id: Klang des WoW-Clients, in Retail und WoW Forever bestätigt, er bleibt (Siles, 2026-12-30).
S.catalog={
    {key="soundStart"},
    {key="soundTurn"},
    {key="soundWheel",kit="UI_BONUS_LOOT_ROLL_LOOP",id=31580},
    {key="soundWheelStop",kit="UI_BONUS_LOOT_ROLL_END",id=31581},
    {key="soundHit",kit="LOOT_WINDOW_COIN_SOUND",id=120},
    {key="soundMiss",kit="IG_QUEST_CANCEL",id=879},
    {key="soundVowel",kit="IG_BACKPACK_COIN_SELECT",id=864},
    {key="soundBankrupt",kit="UI_GARRISON_MISSION_COMPLETE_MISSION_FAIL_STINGER",id=43503},
    {key="soundSkip",kit="UI_GARRISON_MISSION_COMPLETE_ENCOUNTER_FAIL",id=43501},
    {key="soundExtra",kit="UI_BONUS_EVENT_SYSTEM_VIGNETTES",id=45142},
    {key="soundRound",kit="UI_SCENARIO_STAGE_END",id=31757},
    {key="soundWin",kit="UI_SCENARIO_ENDING",id=31754},
    {key="soundLose",kit="UI_GARRISON_MISSION_COMPLETE_ENCOUNTER_FAIL",id=43501},
    {key="soundDraw"},
    {key="soundGallywix"}, -- Existing native Goblin laugh file in Renderer CFG.
}
local events={hit="soundHit",miss="soundMiss",wrong_solution="soundMiss",
    vowel="soundVowel",bankrupt="soundBankrupt",lose_turn="soundSkip",
    extra_spin="soundExtra",round_won="soundRound"}
-- Eigene Klänge für das, was bisher stumm war: neues Rätsel, „Du bist am Zug“, Unentschieden.
local own=A.UI.Sounds.New({
    dir="Games\\Gallywix\\assets\\sounds\\",settings=function() return A.GWX_Settings end,
    cues={
        round={file="gwx_round",switch="soundStart"},
        turn={shared="notice",switch="soundTurn"},
        draw={shared="draw",switch="soundDraw"},
    },
})
local FOLLOW=0.6 -- s nach dem Klang des Gegnerzugs, damit beide einzeln zu hören sind
--- Ein Klang außerhalb von `own` begann gerade (Klänge des Clients, Lachen).
function S:Touch() own:Touch() end
function S:Enabled(key)
    return A.GWX_Settings:Get("soundEnabled")==true and A.GWX_Settings:Get(key)==true
end
function S:Play(key)
    if not self:Enabled(key) or not PlaySound then return end
    for _,item in ipairs(self.catalog) do
        if item.key==key and item.id then
            local id=SOUNDKIT and SOUNDKIT[item.kit] or item.id
            if not id or id<=0 then return end
            local ok,played,handle=pcall(PlaySound,id,"SFX")
            if ok and played then own:Touch(); return handle end
            return
        end
    end
end
function S:StopWheel(landed)
    local wasSpinning=self.spinning
    self.spinning=false
    if self.wheelHandle and StopSound then StopSound(self.wheelHandle) end
    self.wheelHandle=nil
    if landed and wasSpinning then self:Play("soundWheelStop") end
end
function S:StartWheel()
    self:StopWheel(false)
    self.spinning=true
    self.wheelHandle=self:Play("soundWheel")
end
function S:Observe(state)
    local event=state.event
    if self.event==event then return end
    local first=self.event==nil
    self.event=event
    local wasMine,mine=self.mine,state.active==(state.localSeat or 1)
    self.mine=mine
    if event and event.kind=="round_start" then
        -- Auch das erste Rätsel einer neuen Partie, nicht ein geladener Spielstand.
        if not first or (state.round==1 and not (A.GWX_Engine and A.GWX_Engine._restoring)) then own:Play("round") end
        return
    end
    -- Initial and recovered boards establish a baseline, never replay old cues.
    if not first and state.phase~="SPINNING" and event and events[event.kind] then self:Play(events[event.kind]) end
    if not first and mine and not wasMine and state.phase=="CHOICE" then own:Follow("turn",FOLLOW) end
end
function S:Result(result)
    if self.resultPlayed then return end
    self.resultPlayed=true
    if result=="WIN" then self:Play("soundWin")
    elseif result=="LOSS" then self:Play("soundLose")
    elseif result=="DRAW" then own:Follow("draw",FOLLOW) end
end
function S:Reset()
    self:StopWheel(false)
    own:Cancel()
    self.event=nil; self.mine=nil; self.resultPlayed=false
end

-- Removal schema: obsolete game data is cleaned at load and after old imports.
-- Earned achievements and historical profile/rewards are deliberately untouched.
local ArcadiaNexus = _G.ArcadiaNexus
local A=_G.ArcadiaNexus
local R={VERSION=5}; A.RetiredContent=R
local deleted={MATCH3=true,Match3=true}
local ids={MATCH3=true,Match3=true,AZEROTHWORDS=true,AzerothWords=true,WHACKAMOLE=true,CODEBREAKER=true,
    BARREL_BRAWL=true}
-- Azeroth Words history stays in its original storage, including old imports.
-- Whack-a-Mole (ersetzt durch Mrgl-Bash, 1.3.0) ebenso: Bestenliste und Einstellungen bleiben gespeichert, weil die
-- Gesamtzähler (Spiele, Siege, Alleskönner) daraus zählen. Ausgeblendet überall, Ergebnisse werden abgelehnt.
-- Codebreaker (ersetzt durch Titan's Seal, 1.3.0) genauso: Bestenliste und gameSettings samt altem Spielstand bleiben
-- gespeichert (E-TS8/E-TS9), werden aber nirgends mehr gezeigt.
-- Barrel Brawl (ersetzt durch Kegfall, 1.3.0) genauso.
local retiredChallenges={d_match3_1500=true,d_words_win=true,d_wam_score=true,d_code_win=true,d_barrel_1k=true}
function R:IsGame(id) return ids[id]==true end
-- Bestenliste bleibt gespeichert und zählt in die Gesamterfolge (alle außer den gelöschten Spielen). Der Profil-Import
-- nimmt sie darum an (Audit 1.3.0, N-006).
function R:KeepsHistory(id) return ids[id]==true and not deleted[id] end
function R:CleanLeaderboard(leaderboard)
    if type(leaderboard)~="table" then return end
    for id in pairs(deleted) do leaderboard[id]=nil end
end
local function cleanIds(t)
    if type(t)~="table" then return end
    for i=#t,1,-1 do if ids[t[i]] then table.remove(t,i) end end
    for id in pairs(ids) do t[id]=nil end
end
function R:CleanDB(db)
    if type(db)~="table" then return end
    for id in pairs(deleted) do
        db[id]=nil
        if type(db.gameSettings)=="table" then db.gameSettings[id]=nil end
    end
    self:CleanLeaderboard(db.leaderboard)
    cleanIds(db.categoryGroupState)
    cleanIds(db.favorites); cleanIds(db.hiddenGames)
    cleanIds(db.recentGames); cleanIds(db.lastPlayed); cleanIds(db.knownGames)
    if type(db.gameLists)=="table" then
        for _,list in ipairs(db.gameLists) do if type(list)=="table" then cleanIds(list.hidden) end end
    end
    local ch=db.challenges
    if type(ch)=="table" then
        for _,key in ipairs({"daily","weekly"}) do
            local bucket=ch[key]
            local active=type(bucket)=="table" and bucket.active
            if type(active)=="table" then
                for i=#active,1,-1 do
                    local task=active[i]
                    if type(task)=="table" and (ids[task.gameId] or retiredChallenges[task.id]) then table.remove(active,i) end
                end
            end
        end
        cleanIds(ch._uniqueGames); cleanIds(ch._hsGames)
    end
    db.contentMigrationVersion=self.VERSION
end

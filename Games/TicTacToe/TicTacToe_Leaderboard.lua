--[[
    ArcadiaNexus - TicTacToe Leaderboard-Schema
    Games/TicTacToe/TicTacToe_Leaderboard.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local LR = ArcadiaNexus.LeaderboardRegistry
local S  = LR.SECTION

-- 18 Solo-Varianten (Schwierigkeit × Brett × Reihe) in drei Gruppen nach Schwierigkeit (PLAN_BESTENLISTE_REITER,
-- E-BR5); innerhalb der Gruppe nur der Brettname. Match bleibt eigener Abschnitt.
local variants,groups={},{}
for _,diff in ipairs({"easy","normal","hard"}) do
    local group={id=diff,labelKey="diff_"..diff,variants={}}
    for size=3,5 do for win=3,size do
        local id="solo_"..diff.."_"..size.."_"..win
        variants[#variants+1]={id=id,labelKey=id}
        group.variants[#group.variants+1]={id=id,labelKey="lb_board_"..size.."_"..win}
    end end
    groups[#groups+1]=group
end
local solo=S.StatsWLD("lb_solo"); solo.difficulties=variants
local match=S.StatsWLD("lb_match"); match.difficulties={{id="match",labelKey="lb_match"}}
ArcadiaNexus.RegisterLeaderboard({
    gameId = "TICTACTOE",
    difficulties = variants,
    groups = groups,
    sections = { solo, match },
})

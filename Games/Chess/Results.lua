--[[
    ArcadiaNexus – Games/Chess/Results.lua
    Ergebnisvertrag von Azeroth Gambit für Core/LocalResults.lua (Roadmap 1.25, Schritt 5).
    Gilt für Partien gegen die KI (mit runId). MATCH-Partien buchen weiter über ihre resultId.
    Punkte wie bisher: Sieg 100/150/200 nach Schwierigkeit, Remis 50, Niederlage 0.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local WIN_SCORE = { easy = 100, normal = 150, hard = 200 }

local function int(n) return type(n) == "number" and n >= 0 and n < math.huge and n % 1 == 0 end

ArcadiaNexus.LocalResults:RegisterContract("CHESS", {
    outcomes = { WIN = true, LOSS = true, DRAW = true },
    -- Schwierigkeiten easy/normal/hard: Standard des Vertrags.
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= 1 or type(st) ~= "table" or not int(st.moveCount) then return false end
        local want = data.result == "WIN" and WIN_SCORE[data.difficulty] or data.result == "DRAW" and 50 or 0
        if data.score ~= want then return false end
        if old and (old.score ~= data.score or old.personalStats.moveCount ~= st.moveCount) then return false end
        return true
    end,
    personalStats = true,
})

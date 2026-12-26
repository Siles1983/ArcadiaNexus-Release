--[[
    ArcadiaNexus – Games/ArcadiaRows/Results.lua
    Ergebnisvertrag von Arcadia Rows (gegen die KI und Rätsel) für Core/LocalResults.lua
    (PLAN_AUDIT_2026-11-22, Paket 5.2, K-14). Mehrspieler (resultId) läuft wie bisher über den MATCH-Weg.

    Rätsel zählen wie bisher nur für die Bestenliste (rewarded = false: keine XP, Erfolge, Challenges, kein Gespielt).
    Die Zähler in gameSettings.ARCADIAROWS (Rätsel-Index, gelöste Rätsel, Pop-out-Siege) bucht apply innerhalb der
    Transaktion (ownsSettings): Ein Fehler spielt sie mit zurück.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local function int(n) return type(n) == "number" and n >= 0 and n < math.huge and n % 1 == 0 end

ArcadiaNexus.LocalResults:RegisterContract("ARCADIAROWS", {
    outcomes = { WIN = true, LOSS = true, DRAW = true },
    -- Schwierigkeit easy/normal/hard: Standard des Vertrags.
    validate = function(data, old)
        local st, L = data.stats, ArcadiaNexus.AR_Logic
        if data.ruleVersion ~= 1 or type(st) ~= "table" or not int(st.moveCount)
            or (st.fork ~= 0 and st.fork ~= 1) or type(data.popUsed) ~= "boolean" then return false end
        if data.playMode == "puzzle" then
            if not int(data.puzzleIndex) or data.puzzleIndex < 1 or data.popUsed then return false end
        elseif data.playMode ~= "play" then
            return false
        end
        if data.score ~= L.ResultScore(data.result, data.difficulty) then return false end
        if old and (old.score ~= data.score or old.playMode ~= data.playMode
            or old.personalStats.moveCount ~= st.moveCount) then return false end
        return true
    end,
    rewarded = function(data) return data.playMode ~= "puzzle" end,
    ownsSettings = true,
    apply = function(work, old)
        if old then return end -- Zähler nur bei der ersten Buchung eines Laufs
        local S = ArcadiaNexus.AR_Settings
        if work.playMode == "puzzle" then
            if work.result == "WIN" then
                S:SetPuzzleIndex(work.difficulty, work.puzzleIndex + 1)
                work.stats.puzzleSolved = S:IncrementPuzzlesSolved()
            else
                work.stats.puzzleSolved = S:GetPuzzlesSolved()
            end
        elseif work.result == "WIN" and work.popUsed then
            work.stats.popWins = S:IncrementPopWins()
        else
            work.stats.popWins = S:GetPopWins()
        end
    end,
    readback = function(data, _, work)
        data.stats.puzzleSolved, data.stats.popWins = work.stats.puzzleSolved, work.stats.popWins
    end,
    receipt = { "playMode" },
    personalStats = true,
    score = {
        runs = true, -- ein Lauf belegt höchstens einen Highscore-Platz
    },
})

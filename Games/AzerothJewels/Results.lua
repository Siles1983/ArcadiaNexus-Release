--[[
    ArcadiaNexus – Games/AzerothJewels/Results.lua
    Ergebnisvertrag von Azeroth Jewels für Core/LocalResults.lua (PLAN_AUDIT_2026-11-22, Paket 5.4, K-14).

    WIN  = Level oder Endlos-Welle geschafft: Kampagne (Sterne, Freischaltung), Statistik und Spielstand schreibt
           AJ_Engine.ApplyBooking in apply, also innerhalb der Buchung (ownsSettings: Fehler spielt alles zurück).
    LOSS = Game Over: nur die Statistik in apply.
    Jeder Levelversuch hat eine eigene runId (Engine). Score = Rohwertung, auf Schwer × 1,5 (nur Bestenliste).
]]

local ArcadiaNexus = _G.ArcadiaNexus

local function int(n) return type(n) == "number" and n >= 0 and n < math.huge and n % 1 == 0 end

ArcadiaNexus.LocalResults:RegisterContract("AZEROTHJEWELS", {
    -- Ergebnisse WIN/LOSS, Schwierigkeit easy/normal/hard: Standard des Vertrags.
    validate = function(data, old)
        local st, a, E = data.stats, data.aj, ArcadiaNexus.AJ_Engine
        if data.ruleVersion ~= 1 or not int(data.rawScore) or type(st) ~= "table" or type(a) ~= "table"
            or data.score ~= E.LeaderboardScore(data.rawScore, data.difficulty)
            or not int(st.levelReached) or st.levelReached < 1 or a.level ~= st.levelReached
            or not int(st.maxCombo) or not int(st.powerUpsUsed) or not int(st.iceDestroyed)
            or type(a.add) ~= "table" then return false end
        if data.result == "WIN" then
            if not int(a.slot) or type(a.endless) ~= "boolean" or not int(a.wave) or not int(a.totalScore)
                or not int(a.grade) or a.grade > 3 or (a.endless and a.grade ~= 0)
                or type(a.powerUps) ~= "table" or type(a.progress) ~= "table" then return false end
        end
        if old and (old.score ~= data.score or old.personalStats.levelReached ~= st.levelReached) then return false end
        return true
    end,
    ownsSettings = true,
    apply = function(work, old)
        if old then return end -- Fortschritt nur bei der ersten Buchung eines Levelversuchs
        ArcadiaNexus.AJ_Engine.ApplyBooking(work)
    end,
    readback = function(data, _, work)
        data.bestStars, data.endlessRunScore = work.bestStars, work.endlessRunScore
        for _, k in ipairs({ "levelsCompleted", "bestStars", "totalStars", "endlessBestWave" }) do
            data.stats[k] = work.stats[k]
        end
    end,
    personalStats = true,
    score = {
        runs = true, -- ein Levelversuch belegt höchstens einen Highscore-Platz
    },
})

--[[
    ArcadiaNexus – Games/ArcadiaPairs/Results.lua
    Ergebnisvertrag von Arcadia Pairs (Solo) für Core/LocalResults.lua (PLAN_AUDIT_2026-11-22, Paket 5.1, K-14).
    Solo bucht mit runId, Beleg und Sicherungspunkt. Mehrspieler (resultId) läuft wie bisher über den MATCH-Weg.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local function int(n) return type(n) == "number" and n >= 0 and n < math.huge and n % 1 == 0 end

ArcadiaNexus.LocalResults:RegisterContract("ARCADIAPAIRS", {
    -- Ergebnisse WIN/LOSS, Schwierigkeit easy/normal/hard: Standard des Vertrags.
    validate = function(data, old)
        local st, L = data.stats, ArcadiaNexus.AP_Logic
        local cfg = L and L.CONFIGS and L.CONFIGS[data.difficulty]
        if data.ruleVersion ~= 1 or not cfg or type(st) ~= "table" or not int(st.moves) or st.pairs ~= cfg.pairs then
            return false
        end
        if data.result == "WIN" then
            if st.moves < st.pairs or data.score ~= L.SoloScore(data.difficulty, st.pairs, st.moves) then return false end
        elseif data.score ~= 0 then
            return false
        end
        if old and (old.score ~= data.score or old.personalStats.moves ~= st.moves) then return false end
        return true
    end,
    personalStats = true,
    score = {
        runs = true, -- ein Lauf belegt höchstens einen Highscore-Platz
    },
})

--[[
    ArcadiaNexus – Games/Snake/Results.lua
    Ergebnisvertrag von Snake für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus dem früheren SNAKE-Zweig von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local function int(n) return type(n) == "number" and n >= 0 and n < math.huge and n % 1 == 0 end

ArcadiaNexus.LocalResults:RegisterContract("SNAKE", {
    -- Ergebnisse WIN/LOSS und Schwierigkeiten easy/normal/hard: Standard des Vertrags.
    validate = function(data, old)
        local st = data.stats
        local diff = ArcadiaNexus.SNK_Themes.DIFFICULTY[data.difficulty]
        if data.ruleVersion ~= 2 or not diff or type(st) ~= "table" or not int(st.length) or not int(st.fruitsEaten)
            or st.length ~= st.fruitsEaten + 3 or st.length > diff.gridSize ^ 2 or data.score ~= st.fruitsEaten * diff.multiplier
            or (data.result == "WIN") ~= (st.length == diff.gridSize ^ 2)
            or old and (old.score ~= data.score or old.personalStats.length ~= st.length
                or old.personalStats.fruitsEaten ~= st.fruitsEaten) then return false end
        return true
    end,
    personalStats = true,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
    },
})

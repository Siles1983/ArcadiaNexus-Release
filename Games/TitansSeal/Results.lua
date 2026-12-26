local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/TitansSeal/Results.lua
-- Ergebnisvertrag von Titan's Seal für Core/LocalResults.lua. WIN/LOSS und easy/normal/hard sind Standard des
-- Vertrags; die Bestenliste ist neu und leer (E-TS8, alte Codebreaker-Werte erscheinen hier nie).

ArcadiaNexus.LocalResults:RegisterContract("TITANSSEAL", {
    validate = function(data, old)
        local st = data.stats
        if type(st) ~= "table" or type(st.attemptCount) ~= "number" or st.attemptCount < 1
            or st.attemptCount ~= math.floor(st.attemptCount) then return false end
        -- Eine Wiederholung darf den Score nicht ändern.
        if old and old.score ~= data.score then return false end
        return true
    end,
    score = { runs = true },
})

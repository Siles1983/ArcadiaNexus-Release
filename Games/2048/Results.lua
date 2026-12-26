--[[
    ArcadiaNexus – Games/2048/Results.lua
    Ergebnisvertrag von 2048 für Core/LocalResults.lua (Phase 2.3).
    Übernommen unverändert aus dem früheren 2048-Zweig von LocalResults:Process.
]]

local ArcadiaNexus = _G.ArcadiaNexus

ArcadiaNexus.LocalResults:RegisterContract("2048", {
    -- Ergebnisse WIN/LOSS und Schwierigkeiten easy/normal/hard: Standard des Vertrags.
    -- Der Score steht nicht im Beleg; Ranglisten führt der ScoreManager über die runId.
    receiptScore = false,
    -- Bestenlisten-Regeln (Core/ScoreManager.lua, Phase 2.4).
    score = {
        runs = true,
        -- "default" (Brettgröße unbekannt) stammt aus früheren Versionen; Punkte dort verfallen.
        oldScoreKeys = { "default" },
    },
})

--[[
    ArcadiaNexus – Games/AzerothsTinyGuardians/Results.lua
    Ergebnisvertrag von Azeroth's Tiny Guardians für Core/LocalResults.lua (PLAN_AUDIT_2026-11-22, Paket 5.3, K-14).

    STATS = Adoption: nur Bestenliste (Zähler adoptions), keine XP/Erfolge/Challenges, zählt nicht als gespielt.
            Mit stats.care = 1 eine Pflegeaktion: zählt nur für die Challenges dieses Spiels (ownChallenges).
    WIN   = Ruhestand eines erwachsenen Tiers: belohnt wie bisher. Dev-Tiere (devTouched) buchen nie (Engine).
    Jede Buchung hat eine eigene runId (Engine). Die Erfolge prüft die Engine über AchievementManager:HandleProgress.
]]

local ArcadiaNexus = _G.ArcadiaNexus

local function int(n) return type(n) == "number" and n >= 0 and n < math.huge and n % 1 == 0 end

ArcadiaNexus.LocalResults:RegisterContract("AZEROTHTINYGUARDIANS", {
    outcomes = { WIN = true, STATS = true },
    difficulty = function(data) return data.difficulty == "default" end,
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= 1 or data.score ~= 0 or type(st) ~= "table" or not int(st.adoptions) then return false end
        if st.care ~= nil and (st.care ~= 1 or data.result ~= "STATS") then return false end
        if old and (old.result ~= data.result or old.personalStats.adoptions ~= st.adoptions) then return false end
        return true
    end,
    rewarded = function(data) return data.result ~= "STATS" end,
    ownChallenges = function(data) return data.stats.care == 1 end,
    personalStats = true,
})

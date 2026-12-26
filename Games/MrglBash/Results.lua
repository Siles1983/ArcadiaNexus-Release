-- ArcadiaNexus – Games/MrglBash/Results.lua
-- Ergebnisvertrag von Mrgl-Bash für Core/LocalResults.lua (PLAN_MRGLBASH Schritt 5, E-MB2/E-MB3).
-- Jede gewertete Runde ist WIN (Zeitablauf, Bombe auf 0 s oder Finley). Bestenliste je Schwierigkeit und Overflow
-- (6 Schlüssel); Belohnung, Erfolge und Challenges sehen nur easy/normal/hard.

local ArcadiaNexus = _G.ArcadiaNexus

local VARIANTS = {
    easy = "easy", normal = "normal", hard = "hard",
    easy_calm = "easy", normal_calm = "normal", hard_calm = "hard",
}
local REASONS = { TIME = true, BOMB = true, FINLEY = true }
local COUNTS = { "hits", "maxCombo", "cookieHits", "feintHits", "overflowHits", "fails", "bombs" }
local FLAGS = { "finleyHit", "bombEnd", "hardRound" }

local function integer(n) return type(n) == "number" and n >= 0 and n <= 2147483647 and n == math.floor(n) end
-- Erst beim Prüfen nachschlagen: Werkzeuge laden Ergebnisverträge auch ohne die Spiellogik.
local function VariantKey(difficulty, overflow) return ArcadiaNexus.MBH_Logic.VariantKey(difficulty, overflow) end

ArcadiaNexus.LocalResults:RegisterContract("MRGLBASH", {
    outcomes = { WIN = true },
    difficulty = function(data) return VARIANTS[data.difficulty] ~= nil end,
    validate = function(data, old)
        local st = data.stats
        if data.ruleVersion ~= 1 or data.result ~= "WIN" or not REASONS[data.reason] or type(st) ~= "table"
            or not integer(data.score) or type(data.overflow) ~= "boolean"
            or VariantKey(VARIANTS[data.difficulty], data.overflow) ~= data.difficulty then
            return false
        end
        for _, key in ipairs(COUNTS) do if not integer(st[key]) then return false end end
        for _, key in ipairs(FLAGS) do if st[key] ~= 0 and st[key] ~= 1 then return false end end
        if st.maxCombo > st.hits or st.cookieHits > 1 or st.feintHits > st.hits or st.overflowHits > st.hits
            or (st.finleyHit == 1) ~= (data.reason == "FINLEY") or (st.bombEnd == 1) ~= (data.reason == "BOMB")
            or (st.hardRound == 1) ~= (VARIANTS[data.difficulty] == "hard")
            or not data.overflow and st.overflowHits ~= 0 then
            return false
        end
        if old and (old.score ~= data.score or old.reason ~= data.reason
            or old.personalStats.hits ~= st.hits or old.personalStats.maxCombo ~= st.maxCombo) then
            return false
        end
        return true
    end,
    receipt = { "reason" },
    personalStats = true,
    rewardDifficulty = function(work) return VARIANTS[work.difficulty] end,
    score = {
        runs = true,
        zeroCounts = function() return true end,
        -- Summen für die Erfolge (Treffer, Cookie, Finten, Overflow-Treffer); nur bei der ersten Buchung eines Laufs.
        aggregate = function(entry, data)
            if data.recordPlayed == false or type(data.stats) ~= "table" then return end
            local st = data.stats
            entry.mbhHits = (entry.mbhHits or 0) + st.hits
            entry.mbhCookies = (entry.mbhCookies or 0) + st.cookieHits
            entry.mbhFeints = (entry.mbhFeints or 0) + st.feintHits
            entry.mbhOverflowHits = (entry.mbhOverflowHits or 0) + st.overflowHits
        end,
    },
})

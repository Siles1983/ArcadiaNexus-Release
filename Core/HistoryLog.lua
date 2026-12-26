--[[
    ArcadiaNexus – Core/HistoryLog.lua
    Roadmap 1.5, Schritt 3: füllt den Verlauf (HistoryStore) aus Ereignissen.

        ACHIEVEMENT_UNLOCKED → { k = "ach",    id = tierId,   v = xp }
        GOLD_UPDATED         → { k = "gold",   id = reason,   v = delta }   (nur delta ~= 0)
        CHALLENGE_COMPLETE   → { k = "daily" | "weekly", id = challengeId, v = Gold-Belohnung }

    Atomare Buchungen (Plan 5.3): history steht in den Sicherungspunkten der Buchungen. Schlägt eine Buchung fehl,
    verschwinden ihre Einträge mit dem Zurückspielen; HistoryLog selbst puffert nichts.
    Beim Login läuft das automatische Löschen (autoPruneDays).
]]

local ArcadiaNexus = _G.ArcadiaNexus
local HL = {}
ArcadiaNexus.HistoryLog = HL

local function Store() return ArcadiaNexus.HistoryStore end

function HL:OnAchievement(data)
    if type(data) ~= "table" or type(data.tierId) ~= "string" then return end
    Store().Add("ach", data.tierId, data.xp)
end

function HL:OnGold(data)
    if type(data) ~= "table" or type(data.delta) ~= "number" or data.delta == 0 then return end
    Store().Add("gold", type(data.reason) == "string" and data.reason or "unknown", data.delta)
end

function HL:OnChallenge(ch)
    if type(ch) ~= "table" or type(ch.id) ~= "string" then return end
    local CM = ArcadiaNexus.ChallengeManager
    local kind = CM and CM.KindOf and CM:KindOf(ch) or "daily"
    Store().Add(kind, ch.id, ch.reward and ch.reward.gold or nil)
end

function HL:Init()
    Store().Prune()
    if self._subscribed then return end
    self._subscribed = true
    local E = ArcadiaNexus.Engine
    E:On("ACHIEVEMENT_UNLOCKED", function(data) HL:OnAchievement(data) end)
    E:On("GOLD_UPDATED", function(data) HL:OnGold(data) end)
    E:On("CHALLENGE_COMPLETE", function(ch) HL:OnChallenge(ch) end)
end

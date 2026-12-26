--[[
    ArcadiaNexus – TavernGold
    Core/TavernGold.lua
    Kosmetische Währung (Äquivalent zu Kriegsmeutenerfolgspunkten).
    Wird vergeben, nicht ausgegeben — alle Gutschriften laufen hier durch.
    Emittiert GOLD_UPDATED nach jeder Änderung.
    Buchungsliste: der Verlauf (Core/HistoryLog.lua hört GOLD_UPDATED). Das frühere eigene Protokoll
    (tavernGold.log, 20 Einträge, nie angezeigt) ist entfallen (Roadmap 1.5, E-V2, Siles 2026-11-18).
]]

local ArcadiaNexus = _G.ArcadiaNexus
local TG = {}
ArcadiaNexus.TavernGold = TG

-- ============================================================
-- INIT
-- ============================================================
function TG:Init()
    ArcadiaNexus.TavernGoldStore.Get()
end

-- ============================================================
-- API
-- ============================================================
function TG:Add(amount, reason)
    if not amount or amount <= 0 then return end
    local db = ArcadiaNexus.TavernGoldStore.Get()

    db.balance  = (db.balance  or 0) + amount
    db.lifetime = (db.lifetime or 0) + amount

    -- Der Gold-Toast hört auf GOLD_UPDATED (UI/Core/GoldToast.lua, K-02). Während einer Buchung puffert
    -- ResultTransaction das Ereignis; der Toast erscheint dann erst nach dem Commit.
    ArcadiaNexus.Engine:Emit("GOLD_UPDATED", { balance=db.balance, delta=amount, reason=reason })
end

function TG:GetBalance()
    return ArcadiaNexus.TavernGoldStore.GetBalance()
end

function TG:GetLifetime()
    return ArcadiaNexus.TavernGoldStore.GetLifetime()
end

-- ============================================================
-- Gold aus Achievement-XP-Wert berechnen (5–50 Gold)
-- Wird von AchievementManager aufgerufen
-- ============================================================
function TG:GoldFromXP(xpValue)
    if not xpValue or xpValue <= 0 then return 0 end
    -- Lineare Skalierung: 50 XP → 5 Gold, 500 XP → 50 Gold
    local gold = math.floor(xpValue / 10)
    return math.max(5, math.min(50, gold))
end

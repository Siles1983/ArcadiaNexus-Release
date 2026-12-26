local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – UI/Core/GoldToast.lua
    Gold-Toast als Empfänger von GOLD_UPDATED (PLAN_ARCHITEKTUR_PAKET9 Schritt 2, K-02). Vorher riefen
    Core/TavernGold.lua und Core/ResultTransaction.lua den ToastManager direkt auf.
    Während einer Buchung puffert ResultTransaction das Ereignis; der Toast kommt erst nach dem Commit.
]]

local E = ArcadiaNexus.Engine
if E and E.On then
    E:On("GOLD_UPDATED", function(gold)
        local TM = ArcadiaNexus.ToastManager
        if type(gold) == "table" and TM and TM.ShowGold then
            TM:ShowGold(gold.delta, gold.reason)
        end
    end)
end
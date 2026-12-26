--[[
    Games/SI7/PartnerAI.lua
    KI-Partner (Agent) des menschlichen Spions im Solo gegen KI (PLAN_SI7_KI, E-KI3/E-KI4).

    Die Referenz SI7_AI rät "alles oder nichts": Ist die Grenze der genannten Gruppe knapp, passt sie ganz,
    auch wenn die stärkste Karte eindeutig ist. Der Partner nimmt in diesem Fall trotzdem die Spitze, wenn
    sie klar vorn liegt (Vorsprung >= 10) oder die Beziehung stark ist (>= 80, auch bei Gleichstand).
    Sonst passt er und nennt die Karten, die für ihn gleichauf lagen.

    AI.lua und Knowledge.lua bleiben unverändert (eingefrorene Referenz mit Prüfsummen). Der Partner sieht wie
    die Referenz nur die öffentliche Beobachtung, nie die Farbkarte.
]]
local ArcadiaNexus = _G.ArcadiaNexus
local A = ArcadiaNexus
local Ref, K = A.SI7_AI, A.SI7_Knowledge
local P = { VERSION = 1 }
A.SI7_PartnerAI = P

local MARGIN, STRONG, MAX_TIED = 10, 80, 3

local function Rank(obs)
    local meanings, ranked = K.Resolve(obs.clue, obs.locale), {}
    for i = 1, 25 do
        if obs.mask:sub(i, i) == "." then
            local weight = 0
            for _, concept in ipairs(meanings) do weight = math.max(weight, K.Weight(obs.ids[i], concept)) end
            ranked[#ranked + 1] = { i = i, weight = weight }
        end
    end
    table.sort(ranked, function(a, b)
        if a.weight ~= b.weight then return a.weight > b.weight end
        return a.i < b.i -- gleiche öffentliche Reihenfolge wie die Referenz
    end)
    return ranked
end

--- Entscheidung des Partners.
--- @return action|nil, reason, tied  tied = Brettpositionen der gleichauf liegenden Karten (nur bei Passen wegen
---         Mehrdeutigkeit, öffentlich, höchstens drei).
function P.Agent(observation)
    -- Die Referenz prüft die Beobachtung (Allowlist) und entscheidet den eindeutigen Fall.
    local action, reason = Ref.Agent(observation, "partner")
    if not action or action.kind ~= "PASS" or reason ~= "ambiguous_clue" then return action, reason end
    -- "ambiguous_clue" setzt eine Spitze über dem Mindestgewicht voraus (sonst "weak_association").
    local ranked = Rank(observation)
    local top, second = ranked[1], ranked[2]
    if top.weight >= STRONG or not second or top.weight - second.weight >= MARGIN then
        return { kind = "GUESS", i = top.i }, "clear_first"
    end
    local tied = {}
    for _, card in ipairs(ranked) do
        if #tied >= MAX_TIED or top.weight - card.weight >= MARGIN then break end
        tied[#tied + 1] = card.i
    end
    return action, reason, tied
end

--[[
    Games/SI7/SpyFallback.lua
    Rückfall-Tipp für beide KI-Spione im Solo gegen KI (PLAN_SI7_KI, E-KI6).

    Findet die Spion-Suche keinen sicheren Tipp (`no_safe_clue`), endete die Partie bisher mit `solo_blocked`.
    Stattdessen gibt der Spion einen Tipp mit Zahl 1 für die eigene Karte, die für seinen Agenten am deutlichsten
    vorn liegt (größter Abstand zur nächsten Karte, dann höchstes Gewicht, dann Reihenfolge der Begriffe).
    Ob der Agent rät oder passt, entscheidet er wie immer selbst. Nur wenn kein Begriff eine eigene Karte an die
    Spitze bringt, gibt es keinen Rückfall.

    Der Spion kennt die Farbkarte (wie die Suche); die Wissenstabelle ist die seines Agenten:
    eigenes Team `SI7_Knowledge`, Gegner `SI7_RestraintKnowledge`.
]]
local ArcadiaNexus = _G.ArcadiaNexus
local A = ArcadiaNexus
local C = A.SI7_Clues
local F = { VERSION = 1 }
A.SI7_SpyFallback = F

local function Leaders(obs, knowledge, clue)
    local meanings = knowledge.Resolve(clue, obs.locale)
    local top, second
    for i = 1, 25 do
        if obs.mask:sub(i, i) == "." then
            local weight = 0
            for _, concept in ipairs(meanings) do weight = math.max(weight, knowledge.Weight(obs.ids[i], concept)) end
            -- Gleiche Reihenfolge wie die Agenten: höheres Gewicht zuerst, bei Gleichstand kleinere Position.
            if not top or weight > top.weight then
                top, second = { i = i, weight = weight }, top
            elseif not second or weight > second.weight then
                second = { i = i, weight = weight }
            end
        end
    end
    return top, second
end

--- @param job table Spion-Job aus `NewSpySearch` (observation, key, forbidden, candidates)
--- @param knowledge table Wissenstabelle des eigenen Agenten
--- @return table|nil Aktion `{ kind = "CLUE", c, n = 1 }`
function F.Clue(job, knowledge)
    if type(job) ~= "table" or type(job.observation) ~= "table" or type(job.key) ~= "string"
        or type(job.candidates) ~= "table" or type(job.forbidden) ~= "table" or type(knowledge) ~= "table" then
        return nil
    end
    local obs, best = job.observation, nil
    for _, concept in ipairs(job.candidates) do
        local clue = C.ValidatePrepared(job.forbidden, knowledge.Clue(concept, obs.locale))
        if clue then
            local top, second = Leaders(obs, knowledge, clue)
            if top and top.weight > 0 and job.key:sub(top.i, top.i) == obs.team then
                local gap = top.weight - (second and second.weight or 0)
                if not best or gap > best.gap or (gap == best.gap and top.weight > best.weight) then
                    best = { clue = clue, gap = gap, weight = top.weight }
                end
            end
        end
    end
    return best and { kind = "CLUE", c = best.clue, n = 1 } or nil
end

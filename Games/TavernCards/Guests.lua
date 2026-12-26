-- Tavern Cards – Guests.lua
-- Die acht Stammgäste der Schenke. Gespeichert und über die Leitung geschickt wird nur der Schlüssel.
-- Schlüssel aus 1.2.4 (bekannte Helden als 3D-Figuren) bekommen einen Gast zugeordnet: docs/GDD/TavernCards/01_GDD.md §6 und §7.

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.TC_Guests = {}
local G = ArcadiaNexus.TC_Guests

G.DEFAULT = "innkeeper"
G.LIST = { "innkeeper", "herbalist", "apothecary", "cook", "brewer", "fisher", "sentinel", "tinker" }
G.OLD = {
    jaina = "innkeeper", anduin = "innkeeper", lorthemar = "innkeeper",
    baine = "herbalist",
    arthas = "apothecary", sylvanas = "apothecary",
    thrall = "cook",
    muradin = "brewer",
    rokhan = "fisher",
    tyrande = "sentinel", illidan = "sentinel",
    gelbin = "tinker",
}

local known = {}
for _, key in ipairs(G.LIST) do known[key] = true end

--- Gast zu einem neuen oder alten Schlüssel, nil bei unbekanntem.
function G:Map(key)
    if known[key] then return key end
    return self.OLD[key]
end

--- Ein Gast je Platz, keiner doppelt: Ist er schon vergeben oder unbekannt, kommt der erste freie der Liste.
--- Das Ergebnis hängt nur von den Schlüsseln ab und ist darum bei allen Mitspielern gleich.
function G:Resolve(keys, count)
    local out, used = {}, {}
    for seat = 1, count or #keys do
        local key = self:Map(keys[seat])
        if not key or used[key] then
            for _, free in ipairs(self.LIST) do
                if not used[free] then key = free; break end
            end
        end
        out[seat], used[key] = key, true
    end
    return out
end

function G:Name(key)
    local L = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("TAVERNCARDS")
    return L and L["guest_" .. key] or key
end

function G:Random() return self.LIST[math.random(1, #self.LIST)] end

function G:GetDropdownOptions()
    local opts = {}
    for i, key in ipairs(self.LIST) do opts[i] = { key = key, label = self:Name(key) } end
    return opts
end

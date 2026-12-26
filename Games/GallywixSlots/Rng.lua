local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Rng.lua
-- Spiel-Zufall (02 §2.2): Lehmer/Park–Miller x · 48271 mod (2^31 − 1), ganzzahlig exakt in Lua-5.1-Doubles
-- (Produkt < 2^53). Der Zustand ist eine Zahl im Feld `rng` der Partie; nichts sonst in dieser Datei hat Zustand.
-- Kosmetik (durchlaufende Walzen, Partikel, Kommentare) nutzt nie diesen Generator.
-- Spiegel in _tools/gws_reference.py; Änderungen immer an beiden Stellen.

local R = {}
ArcadiaNexus.GWS_Rng = R

R.MOD = 2147483647
R.MUL = 48271

--- Startzustand aus einem beliebigen Seed (1 … MOD − 1).
function R.Seed(seed)
    local s = math.floor(tonumber(seed) or 1) % R.MOD
    if s <= 0 then s = 1 end
    return s
end

--- Gleichverteilt 1 … n; schreibt den neuen Zustand nach holder.rng.
function R.Int(holder, n)
    holder.rng = (holder.rng * R.MUL) % R.MOD
    return holder.rng % n + 1
end

--- Index nach ganzzahligen Gewichten (erste `count` Einträge, Standard alle).
function R.Weighted(holder, weights, count)
    count = count or #weights
    local total = 0
    for i = 1, count do total = total + weights[i] end
    local roll = R.Int(holder, total)
    for i = 1, count do
        roll = roll - weights[i]
        if roll <= 0 then return i end
    end
    return count
end

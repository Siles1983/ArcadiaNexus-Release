--[[
    ArcadiaNexus – Core/ProfileShowcase.lua
    Belegungen der Präsentationsbox im Profil (docs/GDD/Arcadia Profile/01_GDD.md §5 und §8).

    Der Hub und einzelne Spiele melden an, was sich im Profil vorzeigen lässt. Welche Belegung gezeigt wird und was darin
    ausgewählt ist, speichert ProfileLookStore; gezeichnet wird in UI/Panels/Stats_Showcase.lua.
    Eine Belegung liest nur, sie ändert nie etwas am Gezeigten.

    ArcadiaNexus.RegisterProfileShowcase{
        id       = "trophies"            bleibt für immer gleich
        order    = 20                    Reihenfolge in der Auswahl
        locale   = "UI"                  Sprachtabelle der folgenden Schlüssel
        labelKey = Name der Belegung, zugleich Überschrift der Box; headerKey: andere Überschrift, freiwillig
        emptyKey = noch nichts gewählt; noneKey = es gibt noch nichts zu wählen
        max      = 3                     so viele Inhalte höchstens; ohne max gibt es nichts zu wählen
        rows     = true                  eine Zeile je Inhalt (Symbol, Name, Angaben, Wert), freiwillig
        groupInLabel = true              label nennt group schon, die Liste hängt es nicht noch einmal an, freiwillig
        list     = function() → { { id = "…", label = "…", group = "…" }, … }   alles Wählbare; group = Filter, freiwillig
        get      = function(id) → { title, lines = { … }, art = Bildpfad | trophy = Trophäe } oder nil, wenn es das nicht (mehr) gibt
                   mit rows: { title, lines = { eine }, value, icon = Erfolgssymbol | logo = Bildpfad, tip = Text, freiwillig,
                   open = Klick auf die Zeile, openKey = Hinweis dazu (UI-Schlüssel) }
    }

    API: PSC:Register(info) → bool, PSC:GetAll(), PSC:GetById(id), PSC:Text(info, feld), PSC:List(info), PSC:Get(info, id)
    Fehler einer Belegung kosten nur ihren Inhalt, nie das Profil.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local PSC = {}
ArcadiaNexus.ProfileShowcase = PSC

local all, byId = {}, {}

local function IsText(v) return type(v) == "string" and v ~= "" end

local function Check(info)
    if type(info) ~= "table" or not IsText(info.id) then return "id fehlt" end
    if byId[info.id] then return "id schon vergeben" end
    if type(info.order) ~= "number" then return "order fehlt" end
    if not IsText(info.locale) or not IsText(info.labelKey) then return "locale oder labelKey fehlt" end
    if info.max == nil then return nil end
    if type(info.max) ~= "number" or info.max < 1 or info.max % 1 ~= 0 then return "max ungültig" end
    if type(info.list) ~= "function" or type(info.get) ~= "function" then return "list oder get fehlt" end
    if not IsText(info.emptyKey) or not IsText(info.noneKey) then return "emptyKey oder noneKey fehlt" end
end

function PSC:Register(info)
    local why = Check(info)
    if why then
        GH_LogError("ProfileShowcase", tostring(type(info) == "table" and info.id) .. ": " .. why)
        return false
    end
    byId[info.id] = info
    all[#all + 1] = info
    table.sort(all, function(a, b) return a.order < b.order end)
    return true
end

function PSC:GetAll() return all end
function PSC:GetById(id) return byId[id] end

function PSC:Text(info, field)
    return info[field] and ArcadiaNexus.LocaleText(info.locale, info[field]) or ""
end

function PSC:List(info)
    if not info.list then return {} end
    local ok, list = ArcadiaNexus.SafeCall("ProfileShowcase " .. info.id, info.list)
    return ok and type(list) == "table" and list or {}
end

function PSC:Get(info, id)
    if not info.get then return nil end
    local ok, item = ArcadiaNexus.SafeCall("ProfileShowcase " .. info.id, info.get, id)
    return ok and type(item) == "table" and item or nil
end

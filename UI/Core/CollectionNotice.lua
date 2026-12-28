local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus – UI/Core/CollectionNotice.lua
    Hinweise auf neue Trophäen (docs/GDD/Sammlungen/01_KONZEPT.md §5): Zahl am Reiter, ein Toast ohne Namen, beim Login
    eine Zeile im Chat statt Toasts. Alles nur, solange der Reiter zu sehen ist (UI.CollectionsVisible).
]]

local UI = ArcadiaNexus.UI
local Notice = {}
UI.CollectionNotice = Notice

local ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local COLLECT_SEC = 0.5       -- ein Ergebnis kann mehrere Trophäen nacheinander freischalten: ein Toast
local SEEN = "collectionsSeen" -- accountweit: Die Chatzeile zum ersten Login mit Sammlungen ist erschienen

local pending                 -- erste Trophäe, auf die der nächste Toast zeigt
local atLogin = false

local function Open(trophyId)
    local main = UI.GetF().main
    if main and not main:IsShown() then main:Show() end
    UI.Tabs.SetActive("COLLECTIONS", trophyId)
end

local function ShowToast()
    local id = pending
    pending = nil
    local panel = UI.CollectionsPanel._root
    if not id or panel and panel:IsVisible() then return end -- wer davorsteht, sieht es selbst
    local text = ArcadiaNexus.LocaleText("UI", "collections_toast")
    ArcadiaNexus.ToastManager:Show({
        _type = "trophy", icon = ICON, title_de = text, title_en = text,
        header = ArcadiaNexus.LocaleText("UI", "tab_collections"),
        onClick = function() Open(id) end,
    })
end

--- Nach dem Aufbau des Hubs, also hinter der Prüfung beim Login. Auch beim ersten Login, bei dem der Reiter zu sehen
--- ist: Freigeschaltet wird schon vorher, still.
function Notice.OnHubBuilt()
    local CS = ArcadiaNexus.ClientSettingsStore
    local _, ready = ArcadiaNexus.CollectionManager:GetCounts()
    if ready > 0 and (atLogin or not CS.GetFlag(SEEN, false)) then
        print("|cffffd100Arcadia Nexus:|r " .. ArcadiaNexus.LocaleText("UI", "collections_chat"):format(ready))
        CS.SetFlag(SEEN, true)
    end
    atLogin = false
end

ArcadiaNexus.Engine:On("TROPHIES_UNLOCKED", function(info)
    if info.login then
        atLogin = true
        return
    end
    if not UI.CollectionsVisible() then return end
    UI.Tabs.RefreshBadges()
    if pending then return end
    pending = info.ids[1]
    C_Timer.After(COLLECT_SEC, function() ArcadiaNexus.SafeCall("CollectionNotice", ShowToast) end)
end)
ArcadiaNexus.Engine:On("TROPHY_REVEALED", function() UI.Tabs.RefreshBadges() end)

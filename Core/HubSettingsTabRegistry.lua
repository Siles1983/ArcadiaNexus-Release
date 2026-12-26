--[[
    ArcadiaNexus – Core/HubSettingsTabRegistry.lua

    Zentrale Registry für Hub-Settings-SubTabs.
    Jedes Tab-Modul registriert sich via ArcadiaNexus.RegisterHubSettingsTab().

    Öffentliche API:
        ArcadiaNexus.RegisterHubSettingsTab(info)   – Facade (Bootstrap.lua)
        ArcadiaNexus.HubSettingsTabRegistry.Register(info)
        ArcadiaNexus.HubSettingsTabRegistry.GetAll()
        ArcadiaNexus.HubSettingsTabRegistry.GetById(id)
        ArcadiaNexus.HubSettingsTabRegistry.Exists(id)
        ArcadiaNexus.HubSettingsTabRegistry.GetGroups()      – Leiste: Gruppen mit ihren gelisteten Reitern
        ArcadiaNexus.HubSettingsTabRegistry.GetDefaultTabId()

    PLAN_SETTINGSPANEL Schritt 1: Reiter gehören zu einer Gruppe der Leiste (`group`), können ohne Eintrag in der
    Leiste existieren (`nav = false`, z. B. Kompendium, erreichbar über „?“) und eine Funktion `defaults` für den
    Knopf „Standardeinstellungen“ mitbringen.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.HubSettingsTabRegistry = {}
local HSTR = ArcadiaNexus.HubSettingsTabRegistry

local byId = {}
local list = {}

-- Gruppen der Leiste in fester Reihenfolge. Unbekannte oder fehlende `group` = "addons" (Reiter anderer Addons).
HSTR.GROUPS = {
    { id = "arcadia", labelKey = "hubsettings_group_arcadia", labelFallback = "Arcadia Nexus" },
    { id = "data",    labelKey = "hubsettings_group_data",    labelFallback = "Daten" },
    { id = "addons",  labelKey = "hubsettings_group_addons",  labelFallback = "Erweiterungen" },
}
local GROUP_IDS = {}
for _, g in ipairs(HSTR.GROUPS) do GROUP_IDS[g.id] = true end

local function GroupOf(tab)
    return GROUP_IDS[tab.group] and tab.group or "addons"
end
HSTR.GroupOf = GroupOf

--- Erscheint der Reiter in der Leiste? (`nav = false` oder `isVisible() == false` → nein)
function HSTR.IsListed(tab)
    if not tab or tab.nav == false then return false end
    if tab.isVisible and not tab.isVisible() then return false end
    return true
end

local function SortTabs()
    table.sort(list, function(a, b)
        local ao = a.order or 999
        local bo = b.order or 999
        if ao == bo then
            return a.id < b.id
        end
        return ao < bo
    end)
end

-- K-02: Ereignis statt UI-Aufruf (Empfänger UI/Settings/HubSettings_Core.lua)
local function RequestTabBarRebuild()
    local E = ArcadiaNexus.Engine
    if E and E.Emit then E:Emit("HUB_SETTINGS_TABS_CHANGED") end
end


--- @param info table  { id, labelKey?, labelFallback?, order?, icon?, tooltipKey?, group?, nav?, defaults?,
---   buildContent(parent), onSelect?, refreshLayout(hs, scrollWidth) }
---   group: "arcadia" | "data" | sonst "addons"; nav = false: Seite ohne Eintrag in der Leiste;
---   defaults(): setzt die Werte der Seite zurück (Knopf „Standardeinstellungen“ erscheint nur damit).
---   icon: Texturpfad (16×16) in der senkrechten Reiterleiste; tooltipKey: UI-Sprachschlüssel für den Reiter-Tooltip.
---   tooltip: fertiger Tooltip-Text, wenn kein tooltipKey (Reiter aus anderen Addons); die Tour nutzt ihn als Beschreibung.
--- @return table|boolean
function HSTR.Register(info)
    if not info or not info.id then
        GH_LogError("HubSettingsTabRegistry", "RegisterHubSettingsTab requires id")
        return false
    end

    if not info.buildContent then
        GH_LogError("HubSettingsTabRegistry", "RegisterHubSettingsTab requires buildContent for: " .. tostring(info.id))
        return false
    end

    if byId[info.id] then
        GH_LogWarn("HubSettingsTabRegistry", "Settings-Tab bereits registriert: " .. tostring(info.id))
        return false
    end

    info.order = info.order or (#list + 1) * 10
    byId[info.id] = info
    table.insert(list, info)
    SortTabs()
    RequestTabBarRebuild()
    return info
end

--- @param id string
function HSTR.Unregister(id)
    if not byId[id] then return end

    byId[id] = nil
    for i, registered in ipairs(list) do
        if registered.id == id then
            table.remove(list, i)
            break
        end
    end
    RequestTabBarRebuild()
end

--- @return table[]
function HSTR.GetAll()
    return list
end

--- @param id string
--- @return table|nil
function HSTR.GetById(id)
    return byId[id]
end

--- @param id string
--- @return boolean
function HSTR.Exists(id)
    return byId[id] ~= nil
end

--- Gruppen der Leiste mit ihren gelisteten Reitern (nach `order`); leere Gruppen fehlen.
--- @return table[] { { id, labelKey, labelFallback, tabs = { tab… } } … }
function HSTR.GetGroups()
    local out, byGroup = {}, {}
    for _, g in ipairs(HSTR.GROUPS) do
        byGroup[g.id] = { id = g.id, labelKey = g.labelKey, labelFallback = g.labelFallback, tabs = {} }
    end
    for _, tab in ipairs(list) do
        if HSTR.IsListed(tab) then
            local tabs = byGroup[GroupOf(tab)].tabs
            tabs[#tabs + 1] = tab
        end
    end
    for _, g in ipairs(HSTR.GROUPS) do
        if #byGroup[g.id].tabs > 0 then out[#out + 1] = byGroup[g.id] end
    end
    return out
end

--- Erster Reiter der Leiste (Gruppenreihenfolge, dann `order`).
--- @return string|nil
function HSTR.GetDefaultTabId()
    local groups = HSTR.GetGroups()
    local first = groups[1] and groups[1].tabs[1]
    return first and first.id or nil
end

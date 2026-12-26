--[[
    ArcadiaNexus – HubSettings Tab: Profile
    UI/Settings/HubSettings_TabProfiles.lua

    Roadmap 1.5, Schritt 4 (Plan Abschnitt 6.3): aktives Profil, Auswahl, Wechseln (mit /reload),
    Neu / Kopieren / Umbenennen / Löschen. Höchstens 10 Profile.
    Daten: Core/Stores.lua ProfileListStore; das Laden und Tauschen macht Persistence beim Login.

    Abhängigkeiten: HubSettings_Core.lua, HubSettings_Kit.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local HubSettings = ArcadiaNexus.HubSettings
local Kit         = ArcadiaNexus.SettingsKit

-- Echter Text oder nil (U-14): Rückfälle `L(x) or …` greifen; fehlende Schlüssel zeigen nicht mehr "[key]".
local function L(key)
    return ArcadiaNexus.LocaleText("UI", key)
end

local function Store() return ArcadiaNexus.ProfileListStore end

local function T(key, fallback, ...)
    local text = L(key) or fallback
    if select("#", ...) > 0 then text = string.format(text, ...) end
    return text
end

local function NameOf(id)
    local e = Store().Get(id)
    return e and tostring(e.name) or tostring(id)
end

function HubSettings:_SetProfileStatus(key, fallback, ...)
    if self._profileStatus then self._profileStatus:SetText(T(key, fallback, ...)) end
    if self._profilesPage then self._profilesPage:Relayout() end
end

local ERRORS = {
    name  = { "hubsettings_profiles_err_name",  "Bitte einen Namen eingeben." },
    taken = { "hubsettings_profiles_err_taken", "Dieser Name ist schon vergeben." },
    full  = { "hubsettings_profiles_err_full",  "Höchstens %d Profile. Bitte zuerst eines löschen." },
    missing = { "hubsettings_profiles_err_missing", "Bitte ein Profil wählen." },
    active = { "hubsettings_profiles_err_active", "Das aktive Profil kann nicht gelöscht werden." },
    assigned = { "hubsettings_profiles_err_assigned", "Das Profil gehört noch zu: %s." },
    last  = { "hubsettings_profiles_err_last", "Das letzte Profil kann nicht gelöscht werden." },
}

function HubSettings:_ProfileError(why, chars)
    local e = ERRORS[why] or ERRORS.missing
    if why == "full" then return self:_SetProfileStatus(e[1], e[2], Store().MaxProfiles()) end
    if why == "assigned" then return self:_SetProfileStatus(e[1], e[2], table.concat(chars or {}, ", ")) end
    self:_SetProfileStatus(e[1], e[2])
end

--- Seite „Profile“ (PLAN_SETTINGSPANEL Schritt 4): Aktives Profil (Info, Auswahl + Wechseln, Charaktere),
--- Verwalten (Name + Neu/Kopieren, Umbenennen/Löschen, Hinweis, Status).
function HubSettings:_BuildTabProfiles(parent)
    local content = parent
    local page = Kit.Page(parent, { shift = -60 })
    self._profilesPage = page

    -- ── Aktives Profil ────────────────────────────────────────
    page:Section("hubsettings_profiles_active_section", "Aktives Profil")
    local info = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    info:SetTextColor(0.75, 0.70, 0.55)
    page:Note(nil, nil, info)
    self._profileInfo = info

    -- Auswahl + Wechseln
    self._profileOptions = {}
    local nameBox
    local dd = Kit.Dropdown(content, 200, self._profileOptions,
        function() return HubSettings._selectedProfile end,
        function(id)
            HubSettings._selectedProfile = id
            if nameBox then nameBox:SetText(NameOf(id)) end
            HubSettings:_RefreshProfiles()
        end,
        "hubsettings_profiles_dd", "hubsettings_profiles_dd_tt")
    self._profileDD = dd

    local switchBtn = Kit.Button(content, "hubsettings_profiles_switch", "Wechseln", 100, nil, "hubsettings_profiles_switch_tt")
    switchBtn:SetScript("OnClick", function()
        local id = HubSettings._selectedProfile
        if not Store().Get(id) then return end
        HubSettings:_ShowReloadConfirm(
            T("hubsettings_profiles_switch_title", "Profil wechseln?"),
            T("hubsettings_profiles_switch_body", "Dieser Charakter nutzt danach das Profil „%s“. Das Addon wird neu geladen.", NameOf(id)),
            function()
                return Store().AssignCurrent(id) and true or false
            end)
    end)
    self._profileSwitchBtn = switchBtn
    page:Row("hubsettings_profiles_dd", "Profil", "hubsettings_profiles_dd_tt", dd, switchBtn)

    local chars = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    chars:SetTextColor(0.75, 0.70, 0.55)
    page:Note(nil, nil, chars)
    self._profileChars = chars

    -- ── Verwalten ─────────────────────────────────────────────
    page:Section("hubsettings_profiles_manage_section", "Verwalten")
    nameBox = Kit.EditBox(content, 200, 24, "hubsettings_profiles_name", "hubsettings_profiles_name_tt")
    self._profileNameBox = nameBox

    local newBtn = Kit.Button(content, "hubsettings_profiles_new", "Neu", 80, nil, "hubsettings_profiles_new_tt")
    newBtn:SetScript("OnClick", function() HubSettings:_CreateProfile(nameBox:GetText()) end)
    local copyBtn = Kit.Button(content, "hubsettings_profiles_copy", "Kopieren", 80, nil, "hubsettings_profiles_copy_tt")
    copyBtn:SetScript("OnClick", function() HubSettings:_CopyProfile(HubSettings._selectedProfile, nameBox:GetText()) end)
    page:Row("hubsettings_profiles_name", "Name", "hubsettings_profiles_name_tt", nameBox, newBtn, { more = { copyBtn } })

    local renameBtn = Kit.Button(content, "hubsettings_profiles_rename", "Umbenennen", 100, nil, "hubsettings_profiles_rename_tt")
    renameBtn:SetScript("OnClick", function() HubSettings:_RenameProfile(HubSettings._selectedProfile, nameBox:GetText()) end)
    local deleteBtn = Kit.Button(content, "hubsettings_profiles_delete", "Löschen", 80, nil, "hubsettings_profiles_delete_tt")
    deleteBtn:SetScript("OnClick", function() HubSettings:_DeleteProfile(HubSettings._selectedProfile) end)
    page:Row("hubsettings_profiles_selected_row", "Gewähltes Profil", "hubsettings_profiles_selected_row_tt",
        renameBtn, deleteBtn)
    self._profileNewBtn, self._profileCopyBtn = newBtn, copyBtn
    self._profileRenameBtn, self._profileDeleteBtn = renameBtn, deleteBtn

    page:Note("hubsettings_profiles_hint",
        "|cffffaa00Ein Profil enthält den ganzen Fortschritt: Level, Erfolge, Tavern Gold, Bestenlisten, Spielstände und Verlauf. Einstellungen gelten für alle Profile.|r")

    local status = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    status:SetTextColor(0.75, 0.70, 0.55)
    status:SetText("")
    page:Note(nil, nil, status)
    self._profileStatus = status

    page:Finish(560) -- vorläufige Breite; refreshLayout setzt die echte
end

function HubSettings:_RefreshProfiles()
    if not self._profileOptions then return end
    local S = Store()
    local list = S.List()
    local opts = self._profileOptions
    for i = #opts, 1, -1 do opts[i] = nil end
    for i, p in ipairs(list) do
        local mark = p.active and (" |cff00ff88" .. T("hubsettings_profiles_mark_active", "(aktiv)") .. "|r") or ""
        opts[i] = { key = p.id, label = p.name .. mark }
    end
    if not S.Get(self._selectedProfile) then self._selectedProfile = S.ActiveId() end
    if self._profileDD.RefreshDisplay then self._profileDD.RefreshDisplay() end

    local active, assigned = S.ActiveId(), S.AssignedId()
    local text = T("hubsettings_profiles_active", "Aktives Profil: |cffffd700%s|r (%d von %d Profilen).",
        NameOf(active), #list, S.MaxProfiles())
    if assigned and assigned ~= active then
        text = text .. "\n" .. T("hubsettings_profiles_pending", "|cffffaa00Nach /reload: %s|r", NameOf(assigned))
    end
    self._profileInfo:SetText(text)

    local sel = self._selectedProfile
    local chars = S.CharactersOf(sel)
    self._profileChars:SetText(T("hubsettings_profiles_chars", "Charaktere: %s",
        #chars > 0 and table.concat(chars, ", ") or T("hubsettings_profiles_chars_none", "keine")))

    local has = S.Get(sel) ~= nil
    if has and sel ~= assigned then self._profileSwitchBtn:Enable() else self._profileSwitchBtn:Disable() end
    for _, btn in ipairs({ self._profileCopyBtn, self._profileRenameBtn }) do
        if has then btn:Enable() else btn:Disable() end
    end
    if #list < S.MaxProfiles() then self._profileNewBtn:Enable() else self._profileNewBtn:Disable() end
    if S.CanDelete(sel) then self._profileDeleteBtn:Enable() else self._profileDeleteBtn:Disable() end
    if self._profilesPage then self._profilesPage:Relayout() end -- Infozeile kann zweizeilig werden
end

function HubSettings:_CreateProfile(name)
    local id, why = Store().Create(name)
    if not id then return self:_ProfileError(why) end
    self._selectedProfile = id
    self:_RefreshProfiles()
    self:_SetProfileStatus("hubsettings_profiles_created", "Profil „%s“ angelegt (leer). Mit „Wechseln“ nutzen.", NameOf(id))
end

function HubSettings:_CopyProfile(srcId, name)
    local id, why = Store().Copy(srcId, name)
    if not id then return self:_ProfileError(why) end
    self._selectedProfile = id
    self:_RefreshProfiles()
    self:_SetProfileStatus("hubsettings_profiles_copied", "„%s“ als „%s“ kopiert.", NameOf(srcId), NameOf(id))
end

function HubSettings:_RenameProfile(id, name)
    local old = NameOf(id)
    local ok, why = Store().Rename(id, name)
    if not ok then return self:_ProfileError(why) end
    self:_RefreshProfiles()
    self:_SetProfileStatus("hubsettings_profiles_renamed", "„%s“ heißt jetzt „%s“.", old, NameOf(id))
end

function HubSettings:_DeleteProfile(id)
    local ok, why, chars = Store().CanDelete(id)
    if not ok then return self:_ProfileError(why, chars) end
    local name = NameOf(id)
    self:_ShowConfirm(
        T("hubsettings_profiles_delete_title", "Profil löschen?"),
        T("hubsettings_profiles_delete_body", "Das Profil „%s“ und sein ganzer Fortschritt werden endgültig gelöscht.", name),
        function()
            if Store().Delete(id) then
                HubSettings._selectedProfile = nil
                HubSettings:_RefreshProfiles()
                HubSettings:_SetProfileStatus("hubsettings_profiles_deleted", "Profil „%s“ gelöscht.", name)
            end
        end)
end

ArcadiaNexus.RegisterHubSettingsTab({
    id            = "PROFILES",
    labelKey      = "hubsettings_tab_profiles",
    tooltipKey    = "hubsettings_tab_profiles_tt",
    labelFallback = "Profile",
    order         = 30,
    group         = "data",
    buildContent  = function(parent)
        HubSettings:_BuildTabProfiles(parent)
    end,
    refreshLayout = function(hs, pw)
        if hs._profilesPage then hs._profilesPage:Finish(pw) end
    end,
    onSelect = function(hs)
        hs._selectedProfile = nil
        hs:_RefreshProfiles()
        if hs._profileNameBox then hs._profileNameBox:SetText("") end
    end,
})

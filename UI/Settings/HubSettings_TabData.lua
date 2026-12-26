--[[
    ArcadiaNexus – HubSettings Tab: Daten (Export / Import)
    UI/Settings/HubSettings_TabData.lua

    Roadmap 1.5, Schritt 5 (Plan Abschnitte 7 und 8):
        - Export: Fortschritt des aktiven Profils als Text (Core/ProfileTransfer.lua), zum Kopieren mit Strg+C.
        - Import: Text einfügen, Name wählen → immer ein NEUES Profil; gewechselt wird im Reiter „Profile“.
        - Der Wegweiser „Zurücksetzen“ entfällt seit PLAN_SETTINGSPANEL Schritt 4 (Seite heißt „Export & Import“).

    Abhängigkeiten: HubSettings_Core.lua, HubSettings_Kit.lua
]]

local ArcadiaNexus = _G.ArcadiaNexus
local HubSettings = ArcadiaNexus.HubSettings
local Kit         = ArcadiaNexus.SettingsKit

local TEXT_H = 70   -- Höhe der Textfelder

-- Echter Text oder nil (U-14): Rückfälle `L(x) or …` greifen; fehlende Schlüssel zeigen nicht mehr "[key]".
local function L(key)
    return ArcadiaNexus.LocaleText("UI", key)
end

local function T(key, fallback, ...)
    local text = L(key) or fallback
    if select("#", ...) > 0 then text = string.format(text, ...) end
    return text
end

local IMPORT_ERRORS = {
    empty    = { "hubsettings_data_err_empty", "Bitte zuerst einen Exporttext einfügen." },
    size     = { "hubsettings_data_err_size", "Der Text ist zu groß." },
    format   = { "hubsettings_data_err_format", "Das ist kein Arcadia-Exporttext (oder er ist unvollständig)." },
    checksum = { "hubsettings_data_err_checksum", "Prüfsumme stimmt nicht: Der Text wurde beim Kopieren verändert oder abgeschnitten." },
    parse    = { "hubsettings_data_err_parse", "Der Text ist beschädigt." },
    version  = { "hubsettings_data_err_version", "Dieser Export stammt aus einer anderen Version und kann nicht gelesen werden." },
    area     = { "hubsettings_data_err_area", "Ungültige Daten im Bereich „%s“. Es wurde nichts übernommen." },
    name     = { "hubsettings_profiles_err_name", "Bitte einen Namen eingeben." },
    taken    = { "hubsettings_profiles_err_taken", "Dieser Name ist schon vergeben." },
    full     = { "hubsettings_profiles_err_full", "Höchstens %d Profile. Bitte zuerst eines löschen." },
}

function HubSettings:_SetDataStatus(text)
    if self._dataStatus then self._dataStatus:SetText(text) end
    if self._dataPage then self._dataPage:Relayout() end -- Meldungen können mehrzeilig sein
end

function HubSettings:_ExportProfile()
    local text = ArcadiaNexus.ProfileTransfer:Export()
    if not text then
        return self:_SetDataStatus(T("hubsettings_data_err_export", "Export fehlgeschlagen."))
    end
    local eb = self._exportBox
    eb:SetText(text)
    eb:SetFocus()
    eb:HighlightText()
    self:_SetDataStatus(T("hubsettings_data_exported", "Export erstellt (%d Zeichen). Mit Strg+C kopieren.", #text))
end

function HubSettings:_ImportProfile(text, name)
    local id, a, b = ArcadiaNexus.ProfileTransfer:Import(text, name)
    if not id then
        local e = IMPORT_ERRORS[a] or IMPORT_ERRORS.parse
        local extra = (a == "area" and b) or (a == "full" and ArcadiaNexus.ProfileListStore.MaxProfiles()) or nil
        if extra ~= nil then return self:_SetDataStatus(T(e[1], e[2], extra)) end
        return self:_SetDataStatus(T(e[1], e[2]))
    end
    local summary = a
    local entry = ArcadiaNexus.ProfileListStore.Get(id)
    self._importBox:SetText("")
    self:_SetDataStatus(T("hubsettings_data_imported",
        "Neues Profil „%s“ angelegt: Level %d, %d Erfolge, %d Gold, Bestenlisten aus %d Spielen%s. Wechseln auf der Seite „Profile“.",
        entry and entry.name or "?", summary.level or 1, summary.achievements or 0, summary.gold or 0, summary.games or 0,
        (summary.skipped or 0) > 0 and T("hubsettings_data_skipped", ", %d ungültige Werte übersprungen", summary.skipped) or ""))
end

--- Seite „Export & Import“ (PLAN_SETTINGSPANEL Schritt 4): Exportieren (Inhalt sichtbar, Knopf, Textfeld),
--- Importieren (Hinweis, Textfeld, Name + Knopf, Status). Der Wegweiser „Zurücksetzen“ entfällt.
function HubSettings:_BuildTabData(parent)
    local page = Kit.Page(parent, { shift = -60 })
    self._dataPage = page

    -- ── Exportieren ───────────────────────────────────────────
    page:Section("hubsettings_data_export_section", "Exportieren")
    page:Note(nil, T("hubsettings_data_export_desc",
        "Fortschritt des aktiven Profils als Text: Level, Erfolge, Bestenlisten, Login-Serie, Challenge-Summen, Verlauf und Tavern Gold. Spielstände und Einstellungen sind nicht enthalten."))
    local exBtn = Kit.Button(parent, "hubsettings_data_export_btn", "Export erstellen", nil, nil, "hubsettings_data_export_btn_tt")
    exBtn:SetScript("OnClick", function() HubSettings:_ExportProfile() end)
    page:Row("hubsettings_data_export_row", "Export", "hubsettings_data_export_btn_tt", exBtn)
    local exEdit, exScroll = Kit.TextArea(parent, TEXT_H, "hubsettings_data_export_text", "hubsettings_data_export_text_tt")
    page:Block(exScroll, TEXT_H, { x = Kit.PAGE.LABEL_X, right = 40 })
    self._exportBox = exEdit

    -- ── Importieren ───────────────────────────────────────────
    page:Section("hubsettings_data_import_section", "Importieren")
    page:Note(nil, T("hubsettings_data_import_desc",
        "Exporttext einfügen (Strg+V). Daraus entsteht immer ein neues Profil; bestehende Profile bleiben unverändert, so lässt sich kein Fortschritt doppelt einspielen."))
    local imEdit, imScroll = Kit.TextArea(parent, TEXT_H, "hubsettings_data_import_text", "hubsettings_data_import_text_tt")
    page:Block(imScroll, TEXT_H, { x = Kit.PAGE.LABEL_X, right = 40 })
    self._importBox = imEdit
    local nameBox = Kit.EditBox(parent, 200, 24, "hubsettings_data_import_name", "hubsettings_data_import_name_tt")
    self._importNameBox = nameBox
    local imBtn = Kit.Button(parent, "hubsettings_data_import_btn", "Als neues Profil importieren", nil, nil, "hubsettings_data_import_btn_tt")
    imBtn:SetScript("OnClick", function() HubSettings:_ImportProfile(imEdit:GetText(), nameBox:GetText()) end)
    page:Row("hubsettings_data_import_name", "Name", "hubsettings_data_import_name_tt", nameBox, imBtn)

    local status = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    status:SetTextColor(0.75, 0.70, 0.55)
    status:SetText("")
    page:Note(nil, nil, status)
    self._dataStatus = status

    page:Finish(560) -- vorläufige Breite; refreshLayout setzt die echte
end

ArcadiaNexus.RegisterHubSettingsTab({
    id            = "DATA",
    labelKey      = "hubsettings_tab_data",
    tooltipKey    = "hubsettings_tab_data_tt",
    labelFallback = "Export & Import",
    order         = 32,
    group         = "data",
    buildContent  = function(parent)
        HubSettings:_BuildTabData(parent)
    end,
    refreshLayout = function(hs, pw)
        if hs._dataPage then hs._dataPage:Finish(pw) end
    end,
    onSelect = function(hs)
        hs:_SetDataStatus("")
    end,
})

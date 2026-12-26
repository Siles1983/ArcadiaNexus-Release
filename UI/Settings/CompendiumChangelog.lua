local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus
    UI/Settings/CompendiumChangelog.lua

    Kompendium-Seite „Changelog“ (docs/rebuild/PLAN_SPIELEBIBLIOTHEK.md, Schritt 2, E-SB8).
    Daten: ArcadiaNexus.ChangelogData (generiert aus changelog.md, nur Clientsprache).
    Aufbau erst beim ersten Öffnen der Seite; je Version ein aufklappbarer Abschnitt (Kit.Page), die neueste offen.
    Der Text einer Version wird erst beim ersten Aufklappen gesetzt. Klappzustand gilt bis zum Neuladen.

    Exportiert:
        Compendium.FormatChangelog(lines, sep) → string ("• Punkt", Fett als Gold, `Code` ohne Backticks;
                                                   sep zwischen den Punkten, Standard Leerzeile)
        Compendium.ShowChangelog(parent, anchor)      (Ansicht zeigen, ggf. aufbauen; parent = Kompendium-Panel)
        Compendium.HideChangelog(parent)
        Compendium.LayoutChangelog(parent, width) → Höhe der Ansicht
]]

local A = ArcadiaNexus
local C = A.Compendium

local BODY_COLOR = { 0.90, 0.84, 0.70 }

--- Punkte einer Version als Anzeigetext: Aufzählung, **fett** in Gold, `Code` als normaler Text.
--- Auch vom Fenster „Was gibt's Neues?“ genutzt (Schritt 3, sep = "\n").
function C.FormatChangelog(lines, sep)
    local out = {}
    for i, line in ipairs(lines or {}) do
        local s = line:gsub("%*%*(.-)%*%*", "|cffffd100%1|r"):gsub("`(.-)`", "%1")
        out[i] = "• " .. s
    end
    return table.concat(out, sep or "\n\n")
end

local function Build(parent, anchor)
    -- An der Artikelansicht: „Zurück“ zur Übersicht blendet sie mit aus.
    local host = parent._articleView or parent
    local view = CreateFrame("Frame", nil, host)
    view:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -14)
    view:SetPoint("RIGHT", host, "RIGHT", 0, 0)
    view:SetHeight(1)
    local page = A.SettingsKit.Page(view)
    view._page = page

    -- Schritt 3 (E-SB6): Fenster „Was gibt's Neues?“ wieder öffnen, rechts neben dem Seitentitel.
    local again = A.SettingsKit.Button(view, "whatsnew_open", "What's new?", nil, nil, "whatsnew_open_tt")
    again:SetPoint("BOTTOMRIGHT", view, "TOPRIGHT", 0, 10)
    again:SetScript("OnClick", function()
        local WN = A.UI.WhatsNew
        if WN then WN.Show() end
    end)
    view._whatsNew = again
    for i, entry in ipairs(A.ChangelogData or {}) do
        local _, item = page:Section(nil, "Version " .. entry.version, { collapsible = true, open = i == 1 })
        local fs = view:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetTextColor(BODY_COLOR[1], BODY_COLOR[2], BODY_COLOR[3])
        page:Note(nil, nil, fs)
        local function Fill()
            if not fs._filled then
                fs._filled = true
                fs:SetText(C.FormatChangelog(entry.lines))
            end
        end
        if item.open then Fill() end
        item.btn:SetScript("OnClick", function()
            if not item.open then Fill() end
            page:SetOpen(item, not item.open)
        end)
    end
    return view
end

function C.ShowChangelog(parent, anchor)
    if not parent._changelog then parent._changelog = Build(parent, anchor) end
    parent._changelog:Show()
end

function C.HideChangelog(parent)
    if parent._changelog then parent._changelog:Hide() end
end

function C.LayoutChangelog(parent, width)
    local view = parent._changelog
    if not view then return 0 end
    local w = math.max(200, (width or 0) - 20)
    local h = view._page:Finish(w)
    view:SetHeight(math.max(1, h))
    return h
end

local ArcadiaNexus = _G.ArcadiaNexus
--[[
    ArcadiaNexus
    UI/Panels/WhatsNewWindow.lua

    Fenster „Was gibt's Neues?“ (docs/rebuild/PLAN_SPIELEBIBLIOTHEK.md, Schritt 3, E-SB6/E-SB7).
    Zeigt für die Addon-Version (TOC) Logo, neue Spiele und Höhepunkte aus ArcadiaNexus.ChangelogData
    (Blöcke „Neue Spiele“/„Höhepunkte“ in changelog.md), Knopf „Vollständiges Changelog“ (Kompendium-Seite),
    Häkchen „Für diese Version nicht mehr anzeigen“ und „Weiter“.

    Regel E-SB6 (automatisch, WN.OnHubShown aus MainFrame OnShow nach dem Tourstart):
        - höchstens einmal je Sitzung, nur beim Öffnen des Hubs (nie beim Reiterwechsel)
        - nur wenn changelog.md einen Eintrag für die TOC-Version hat und das Häkchen für die gezeigte
          Version nicht gesetzt ist (Zwischenupdate ohne Höhepunkte: gezeigt wird die Version davor)
        - nicht im Kampf, nicht während der Tour: dann zählt das Öffnen nicht, das Fenster kommt beim nächsten Öffnen
    Von Hand (Kompendium → Changelog → „Was gibt's Neues?“) immer, ohne die Sitzungsregel zu berühren.
    Häkchen speichert die Version in ClientSettingsStore `whatsNewSeenVersion` (accountweit), Abwählen löscht sie;
    übernommen wird beim Schließen (auch wenn der Hub geschlossen wird). Esc schließt nur das Fenster.
    Höhe (Audit 1.3.0, N-017): höchstens Hub bzw. Bildschirm minus Rand. Logo, Titel, Häkchen und Knöpfe stehen fest,
    neue Spiele und Höhepunkte liegen in einem Bildlauf (Leiste nur, wenn der Text nicht passt).
    Gamepad (Schritt 6): meldet sich als Quelle „whatsnew“ der Ansicht „Bibliothek“ an (UI.GamepadInput), auch in
    der Listenansicht; Start auf „Weiter“, Kreis schließt, hoch/runter scrollt über den Knöpfen hinaus den Text.

    Exportiert (ArcadiaNexus.UI.WhatsNew):
        WN.GetCurrentVersion() → string|nil
        WN.GetEntry(version)   → Eintrag aus ChangelogData oder nil
        WN.GetDisplayEntry(version) → Eintrag, den das Fenster zeigt (Zwischenupdate: letzte Version mit Höhepunkten)
        WN.ShouldAutoShow()    → bool, grund ("session"|"noentry"|"seen"|"combat"|"tour"|nil)
        WN.OnHubShown()
        WN.Show(version?)      → Fenster für version (Standard: TOC-Version, sonst neueste); false ohne Daten/Hub
        WN.Close()             (idempotent; schließt die Anzeige genau einmal ab)
        WN.OnHubHidden()       (aus MainFrame OnHide)
        WN.IsShown()           (IsVisible: eigener Zustand und Hub)
]]

local A = ArcadiaNexus
local UI = A.UI

local WN = {}
UI.WhatsNew = WN

local SEEN_KEY = "whatsNewSeenVersion"
local LOGO = "Interface/AddOns/ArcadiaNexus/UI/Assets/Logo/an01.tga"
local WIN_W, PAD = 490, 18
local LOGO_W, LOGO_H = 160, 102
local BAR_W = 26          -- Platz rechts neben dem Text für die Bildlaufleiste
local EDGE = 20           -- Mindestabstand des Fensters zum Rand von Hub und Bildschirm
local FOOT_H = 14 + 32 + 22 + PAD -- Abstand, Häkchen, Knöpfe, Rand

WN._shownThisSession = false

local function L(key)
    return A.LocaleText("UI", key) or key
end

local function Store() return A.ClientSettingsStore end

function WN.GetCurrentVersion()
    local md = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local v = md and md("ArcadiaNexus", "Version")
    if type(v) == "string" and v ~= "" then return v end
    return nil
end

function WN.GetEntry(version)
    if not version then return nil end
    for _, e in ipairs(A.ChangelogData or {}) do
        if e.version == version then return e end
    end
    return nil
end

--- Eintrag für das Fenster. Ein Zwischenupdate ohne neue Spiele und Höhepunkte zeigt die der letzten Version
--- davor, die welche hat; auch das Häkchen gilt dann für jene Version. ChangelogData: neueste zuerst.
function WN.GetDisplayEntry(version)
    if not WN.GetEntry(version) then return nil end
    local reached = false
    for _, e in ipairs(A.ChangelogData) do
        reached = reached or e.version == version
        if reached and (e.newGames or e.highlights) then return e end
    end
    return nil
end

local function IsSeen(version)
    local CS = Store()
    return CS ~= nil and CS.GetString(SEEN_KEY) == version
end

function WN.ShouldAutoShow()
    if WN._shownThisSession then return false, "session" end
    local entry = WN.GetDisplayEntry(WN.GetCurrentVersion())
    if not entry then return false, "noentry" end
    if IsSeen(entry.version) then return false, "seen" end
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    local GT = A.GuideTour
    if GT and GT._active then return false, "tour" end
    return true
end

function WN.OnHubShown()
    if not WN.ShouldAutoShow() then return end
    if WN.Show() then WN._shownThisSession = true end
end

-- ============================================================
-- FENSTER
-- ============================================================

local function Format(list)
    local C = A.Compendium
    if C and C.FormatChangelog then return C.FormatChangelog(list, "\n") end
    return "• " .. table.concat(list, "\n• ")
end

-- Abschluss einer Anzeige, genau einmal (die Version ist die Marke): Sperre lösen, Häkchen übernehmen.
-- Gleich, ob Close, Esc, Weiter oder das Schließen des Hubs zuerst ankommt.
local function Finish(cover)
    UI.PopInputOverlay(cover)
    local GI = UI.GamepadInput
    if GI and GI.SetLibrarySource then GI:SetLibrarySource("whatsnew", nil) end
    local version = cover._version
    if not version then return end
    cover._version = nil
    local CS = Store()
    if not CS then return end
    if cover._check:GetChecked() then
        CS.SetString(SEEN_KEY, version)
    elseif CS.GetString(SEEN_KEY) == version then
        CS.SetString(SEEN_KEY, nil)
    end
end

--- Größte erlaubte Fensterhöhe in Einheiten des Hubs (der Hub kann größer skaliert sein als der Bildschirm).
local function MaxHeight(main)
    local screen = UIParent:GetHeight() * UIParent:GetEffectiveScale() / main:GetEffectiveScale()
    return math.min(main:GetHeight(), screen) - 2 * EDGE
end

local function Build(main)
    local cover = CreateFrame("Frame", "ArcadiaNexus_WhatsNew", main)
    cover:SetAllPoints(main)
    cover:SetFrameStrata("DIALOG")
    cover:SetFrameLevel((main:GetFrameLevel() or 1) + 100)
    cover:EnableMouse(true)
    cover:Hide()
    local dim = cover:CreateTexture(nil, "BACKGROUND")
    dim:SetAllPoints(cover)
    dim:SetColorTexture(0, 0, 0, 0.55)

    local win = CreateFrame("Frame", nil, cover, "BackdropTemplate")
    win:SetWidth(WIN_W)
    win:SetPoint("CENTER", cover, "CENTER", 0, 0)
    win:EnableMouse(true)
    win:SetClampedToScreen(true)
    win:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    win:SetBackdropColor(0.05, 0.05, 0.08, 0.97)
    win:SetBackdropBorderColor(0.90, 0.75, 0.30, 1)
    cover._win = win

    local logo = win:CreateTexture(nil, "ARTWORK")
    logo:SetSize(LOGO_W, LOGO_H)
    logo:SetTexture(LOGO)

    local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetJustifyH("CENTER")
    cover._title = title

    -- Bildlauf für die Texte
    local sf = CreateFrame("ScrollFrame", nil, win)
    local sc = CreateFrame("Frame", nil, sf)
    sc:SetSize(WIN_W - PAD * 2 - BAR_W, 1)
    sf:SetScrollChild(sc)
    local bar = UI.CreateNexusScrollbar(sf, win)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", sf, "TOPRIGHT", 8, 0)
    bar:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 8, 0)
    cover._sf, cover._sc = sf, sc
    local function Scroll(delta) UI.ScrollByWheel(sf, delta) end
    -- Mausrad überall auf der Abdeckung, sonst scrollte der Hub dahinter.
    cover:EnableMouseWheel(true)
    cover:SetScript("OnMouseWheel", function(_, delta) Scroll(delta) end)

    local function Section()
        local head = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        head:SetJustifyH("LEFT")
        head:SetTextColor(1, 0.82, 0)
        local body = sc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        body:SetJustifyH("LEFT")
        body:SetJustifyV("TOP")
        body:SetWordWrap(true)
        body:SetTextColor(0.90, 0.84, 0.70)
        return { head = head, body = body }
    end
    cover._games, cover._highlights = Section(), Section()
    cover._games.head:SetText(L("whatsnew_new_games"))
    cover._highlights.head:SetText(L("whatsnew_highlights"))

    local cb = UI.CreateCheckbox(win, L("whatsnew_dont_show"), PAD, 0)
    cover._check = cb

    local cont = UI.CreatePanelButton(win, L("whatsnew_continue"))
    cont:SetScript("OnClick", function() WN.Close() end)
    cover._continue = cont

    local full = UI.CreatePanelButton(win, L("whatsnew_full_changelog"))
    full:SetScript("OnClick", function()
        WN.Close()
        local C = A.Compendium
        if C and C.Open then C.Open("changelog") end
    end)
    cover._full = full

    -- Gamepad (Spielebibliothek Schritt 6): Start auf „Weiter“, Kreis schließt wie Esc.
    cover._padStart = cont
    cover._padBack = function() WN.Close() end
    cover._padScroll = Scroll

    -- Esc schließt nur das Fenster; andere Tasten gehen weiter (kampfsicher über UI.SetKeyPropagation).
    cover:EnableKeyboard(true)
    cover:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then
            UI.SetKeyPropagation(self, false)
            WN.Close()
        else
            UI.SetKeyPropagation(self, true)
        end
    end)
    -- Versteckt der Hub (Elternframe) das Fenster, kommt OnHide, aber IsShown() bleibt wahr. Darum hier den eigenen
    -- Zustand mitziehen: sonst tauchte das Fenster beim nächsten Öffnen des Hubs ohne Sperre und ohne Version wieder auf.
    cover:SetScript("OnHide", function(self)
        Finish(self)
        if self:IsShown() then self:Hide() end
    end)
    -- Sicherung: sichtbar ohne laufende Anzeige (keine Version) gibt es nicht.
    cover:SetScript("OnShow", function(self)
        if not self._version then self:Hide() end
    end)

    cb:ClearAllPoints()
    cb:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", PAD, PAD + 32)
    cont:ClearAllPoints()
    cont:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -PAD, PAD)
    full:ClearAllPoints()
    full:SetPoint("RIGHT", cont, "LEFT", -8, 0)
    logo:SetPoint("TOP", win, "TOP", 0, -PAD)
    title:SetPoint("TOP", win, "TOP", 0, -(PAD + LOGO_H + 8))
    title:SetWidth(WIN_W - PAD * 2)

    -- Kopf und Fuß fest, dazwischen der Text: Höhe aus dem Text, höchstens MaxHeight.
    function cover:Layout(entry)
        title:SetText(L("whatsnew_title"):format(entry.version))
        local top = PAD + LOGO_H + 8 + math.max(18, title:GetStringHeight()) + 14
        local textW, y = WIN_W - PAD * 2 - BAR_W, 0
        for _, part in ipairs({ { self._games, entry.newGames }, { self._highlights, entry.highlights } }) do
            local sec, list = part[1], part[2]
            if list and #list > 0 then
                if y > 0 then y = y + 14 end
                sec.head:ClearAllPoints()
                sec.head:SetPoint("TOPLEFT", sc, "TOPLEFT", 0, -y)
                sec.head:Show()
                y = y + 18
                sec.body:ClearAllPoints()
                sec.body:SetPoint("TOPLEFT", sc, "TOPLEFT", 6, -y)
                sec.body:SetWidth(textW - 6)
                sec.body:SetText(Format(list))
                sec.body:Show()
                y = y + sec.body:GetStringHeight()
            else
                sec.head:Hide()
                sec.body:Hide()
                sec.body:SetText("")
            end
        end
        local contentH = math.max(1, math.ceil(y))
        local viewH = math.max(1, math.min(contentH, MaxHeight(main) - top - FOOT_H))
        sc:SetHeight(contentH)
        sf:ClearAllPoints()
        sf:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -top)
        sf:SetSize(textW, viewH)
        sf:SetVerticalScroll(0)
        win:SetHeight(top + viewH + FOOT_H)
        UI.UpdateScrollbar(sf, sc)
    end

    return cover
end

function WN.Show(version)
    local main = UI.GetF and UI.GetF().main
    if not main or not main:IsVisible() then return false end
    local newest = (A.ChangelogData or {})[1]
    local entry = WN.GetDisplayEntry(version or WN.GetCurrentVersion()) or (newest and WN.GetDisplayEntry(newest.version))
    if not entry then return false end
    if not WN._frame then WN._frame = Build(main) end
    local cover = WN._frame
    WN.Close() -- schließt eine laufende Anzeige ab (Häkchen übernommen)
    cover:Layout(entry)
    cover._version = entry.version
    cover._check:SetChecked(IsSeen(entry.version))
    cover:Show()
    cover:Raise()
    UI.PushInputOverlay(cover)
    -- Ohne Raster (Listenansicht) ist das Fenster selbst die Wurzel der Gamepad-Ansicht „Bibliothek“.
    local GI = UI.GamepadInput
    if GI and GI.SetLibrarySource then GI:SetLibrarySource("whatsnew", cover) end
    return true
end

function WN.Close()
    local cover = WN._frame
    if not cover then return end
    Finish(cover)
    if cover:IsShown() then cover:Hide() end
end

--- Aus MainFrame OnHide: Fenster ausdrücklich schließen, nicht auf den Elternframe verlassen.
function WN.OnHubHidden()
    WN.Close()
end

--- Wirklich zu sehen (eigener Zustand und Hub sichtbar).
function WN.IsShown()
    return WN._frame ~= nil and WN._frame:IsVisible() and true or false
end

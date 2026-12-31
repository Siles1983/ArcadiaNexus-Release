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
    Versionen (Siles, 2026-12-30): Unter der gezeigten Version stehen die früheren derselben Reihe (1.3.x) mit neuen Spielen
    oder Höhepunkten, je eine Kopfzeile zum Auf- und Zuklappen. Die neueste ist offen, es ist höchstens eine offen.
    Bei nur einer Version entfällt die Kopfzeile. Die Höhe folgt dem Inhalt; der obere Rand bleibt dabei stehen.
    Kopf: Logo mit Funkeln (UI.WelcomeLogo), darunter die Sprechblase mit Titel und Spruch, rechts die Figur aus
    MailManager:GetAnnouncer() (ein Klick bringt den nächsten Spruch). Ohne Figur nimmt die Sprechblase die ganze Breite.
    Höhe (Audit 1.3.0, N-017): höchstens Hub bzw. Bildschirm minus Rand. Logo, Titel, Häkchen und Knöpfe stehen fest,
    neue Spiele und Höhepunkte liegen in einem Bildlauf (Leiste nur, wenn der Text nicht passt).
    Gamepad (Schritt 6): meldet sich als Quelle „whatsnew“ der Ansicht „Bibliothek“ an (UI.GamepadInput), auch in
    der Listenansicht; Start auf „Weiter“, Kreis schließt, hoch/runter scrollt über den Knöpfen hinaus den Text. Auf der Kopfzeile einer
    offenen Version blättert runter zuerst durch ihren Text (_padRead), dann erst weiter zur nächsten.

    Exportiert (ArcadiaNexus.UI.WhatsNew):
        WN.GetCurrentVersion() → string|nil
        WN.GetEntry(version)   → Eintrag aus ChangelogData oder nil
        WN.GetDisplayEntry(version) → Eintrag, den das Fenster zeigt (Zwischenupdate: letzte Version mit Höhepunkten)
        WN.GetDisplayEntries(version) → Liste: dieser Eintrag und die früheren seiner Reihe mit Inhalt, neueste zuerst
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
local BUBBLE = "Interface/AddOns/ArcadiaNexus/UI/Assets/WhatsNew/wn_bubble" -- 344 × 84 für ein Schriftfeld von 324 × 74
local WIN_W, PAD = 490, 18
local LOGO_W, LOGO_H = 146, 93
local FIGURE_H, NOTE_H = 132, 74 -- Figur und Pergament stehen auf einer Linie
local TOP_H = PAD + LOGO_H + 6 + NOTE_H + 14
local SIDE = 26           -- Rand links und rechts; rechts liegt darin die Bildlaufleiste
local EDGE = 20           -- Mindestabstand des Fensters zum Rand von Hub und Bildschirm
local HEAD_H, HEAD_GAP = 26, 4 -- Kopfzeile einer Version (roter Balken der Bibliothek)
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

local function Series(version) return version:match("^%d+%.%d+") end

function WN.GetDisplayEntries(version)
    local first = WN.GetDisplayEntry(version)
    if not first then return nil end
    local list, reached = {}, false
    for _, e in ipairs(A.ChangelogData) do
        reached = reached or e == first
        if reached and Series(e.version) == Series(first.version) and (e.newGames or e.highlights) then
            list[#list + 1] = e
        end
    end
    return list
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
    win:EnableMouse(true)
    win:SetClampedToScreen(true)
    win:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tileEdge = true, edgeSize = 16,
    })
    -- Deckend: Die Bibliothek dahinter darf nicht durchscheinen.
    local solid = win:CreateTexture(nil, "BACKGROUND", nil, -8)
    solid:SetPoint("TOPLEFT", win, "TOPLEFT", 3, -3)
    solid:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -3, 3)
    solid:SetColorTexture(0.04, 0.03, 0.03, 1)
    local bg = UI.CreateHubBackground(win)
    bg:SetDrawLayer("BACKGROUND", -7)
    win:SetBackdropBorderColor(0.90, 0.75, 0.30, 1)
    cover._win = win

    -- Figur rechts (nil, wenn kein Absender eine stellt)
    local MM = A.MailManager
    local who = MM and MM.GetAnnouncer and MM:GetAnnouncer()
    local figure, figureW
    if who then
        local b = who.box
        figureW = math.floor(FIGURE_H * (b[5] - b[3]) / (b[6] - b[4]) + 0.5)
        figure = CreateFrame("Button", nil, win)
        figure:SetSize(figureW, FIGURE_H)
        figure:SetPoint("TOPRIGHT", win, "TOPRIGHT", -SIDE + 6, -(TOP_H - 14 - FIGURE_H))
        figure._tex = figure:CreateTexture(nil, "ARTWORK")
        figure._tex:SetAllPoints(figure)
        figure:SetScript("OnClick", function() cover:Speak(1) end)
        cover._figure = figure
    end
    local noteW = WIN_W - SIDE * 2 - (figure and figureW + 8 or 0)

    local logo = UI.WelcomeLogo:Create(win, LOGO_W, LOGO_H)
    logo:SetPoint("TOP", win, "TOPLEFT", SIDE + noteW / 2, -PAD)
    cover._logo = logo

    -- Schriftfeld: Titel und Spruch
    local note = CreateFrame("Frame", nil, win)
    note:SetSize(noteW, NOTE_H)
    note:SetPoint("TOPLEFT", win, "TOPLEFT", SIDE, -(TOP_H - 14 - NOTE_H))
    -- Gemalte Sprechblase; das Bild ragt rundum etwas über das Schriftfeld, rechts mit der Spitze zur Figur.
    local bubble = note:CreateTexture(nil, "BACKGROUND")
    bubble:SetPoint("TOPLEFT", note, "TOPLEFT", -4, 5)
    bubble:SetPoint("BOTTOMRIGHT", note, "BOTTOMRIGHT", 16, -5)
    bubble:SetTexture(BUBBLE)
    cover._bubble = bubble
    local title = note:CreateFontString(nil, "OVERLAY", "QuestTitleFont")
    title:SetPoint("TOP", note, "TOP", 0, -9)
    title:SetWidth(noteW - 8)
    title:SetWordWrap(false)
    title:SetJustifyH("CENTER")
    title:SetTextColor(0.30, 0.10, 0.04)
    cover._title = title
    local line = note:CreateFontString(nil, "OVERLAY", "QuestFont")
    line:SetPoint("TOP", note, "TOP", 0, -32)
    line:SetSize(noteW - 24, NOTE_H - 38)
    line:SetJustifyH("CENTER")
    line:SetJustifyV("TOP")
    line:SetWordWrap(true)
    line:SetTextColor(0.21, 0.13, 0.06)
    cover._line = line

    --- Nächster Spruch der Figur (step) oder ein zufälliger (nil); die Haltung wechselt beim Klick mit.
    function cover:Speak(step)
        if not who then return end
        self._said = step and self._said % #who.lines + 1 or math.random(#who.lines)
        self._pose = step and self._pose % #who.textures + 1 or 1
        line:SetText(who.lines[self._said])
        local b = who.box
        figure._tex:SetTexture(who.textures[self._pose])
        figure._tex:SetTexCoord(b[3] / b[1], b[5] / b[1], b[4] / b[2], b[6] / b[2])
    end

    -- Bildlauf für die Texte
    local sf = CreateFrame("ScrollFrame", nil, win)
    local sc = CreateFrame("Frame", nil, sf)
    local textW = WIN_W - SIDE * 2
    sc:SetSize(textW, 1)
    sf:SetScrollChild(sc)
    local bar = UI.CreateNexusScrollbar(sf, win)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", sf, "TOPRIGHT", 5, 0)
    bar:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 5, 0)
    cover._sf, cover._sc = sf, sc
    local function Scroll(delta) UI.ScrollByWheel(sf, delta) end
    -- Mausrad überall auf der Abdeckung, sonst scrollte der Hub dahinter.
    cover:EnableMouseWheel(true)
    cover:SetScript("OnMouseWheel", function(_, delta) Scroll(delta) end)

    local function Part(headKey)
        local head = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        head:SetJustifyH("LEFT")
        head:SetTextColor(1, 0.82, 0)
        head:SetText(L(headKey))
        local body = sc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        body:SetJustifyH("LEFT")
        body:SetJustifyV("TOP")
        body:SetWordWrap(true)
        body:SetTextColor(0.90, 0.84, 0.70)
        return { head = head, body = body }
    end

    -- Abschnitte je Version, wiederverwendet: Kopfzeile wie im Kompendium, darunter neue Spiele und Höhepunkte.
    cover._sections = {}
    local function Section(i)
        local sec = cover._sections[i]
        if sec then return sec end
        local btn = CreateFrame("Button", nil, sc)
        btn:SetHeight(HEAD_H)
        UI.CreateRedBar(btn)
        UI.CreateGoldHover(btn, 3, 4, 3, 2)
        local arrow = btn:CreateTexture(nil, "ARTWORK")
        arrow:SetSize(14, 14)
        arrow:SetPoint("LEFT", btn, "LEFT", 10, -1)
        local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetPoint("CENTER", btn, "CENTER", 0, -1)
        label:SetTextColor(1, 0.82, 0)
        sec = { btn = btn, arrow = arrow, label = label,
            games = Part("whatsnew_new_games"), highlights = Part("whatsnew_highlights") }
        btn:SetScript("OnClick", function() cover:Toggle(sec) end)
        cover._sections[i] = sec
        return sec
    end

    local cb = UI.CreateCheckbox(win, L("whatsnew_dont_show"), SIDE, 0)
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
    cover._padRead = function(cmd, focus)
        for i = 1, cover._count or 0 do
            local sec = cover._sections[i]
            if sec.btn == focus and sec.open then
                local at = sf:GetVerticalScroll()
                if cmd == "DOWN" and sec.bottom > at + cover._viewH + 1 then Scroll(-1); return true end
                if cmd == "UP" and sec.top < at - 1 then Scroll(1); return true end
            end
        end
        return false
    end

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
    cb:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", SIDE, PAD + 32)
    cont:ClearAllPoints()
    cont:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -SIDE, PAD)
    full:ClearAllPoints()
    full:SetPoint("RIGHT", cont, "LEFT", -8, 0)

    -- Überschrift und Text eines Blocks ab Höhe y; Rückgabe: Höhe darunter. shown = false versteckt ihn.
    local function PlacePart(part, shown, y, filled)
        part.head:SetShown(shown)
        part.body:SetShown(shown)
        if not shown then return y end
        if filled then y = y + 14 end
        part.head:ClearAllPoints()
        part.head:SetPoint("TOPLEFT", sc, "TOPLEFT", 0, -y)
        y = y + 18
        part.body:ClearAllPoints()
        part.body:SetPoint("TOPLEFT", sc, "TOPLEFT", 6, -y)
        return y + part.body:GetStringHeight()
    end

    -- Abschnitte untereinander setzen; Rückgabe: Höhe des Inhalts.
    function cover:Arrange()
        local y, several = 0, self._count > 1
        for i, sec in ipairs(self._sections) do
            local used = i <= self._count
            local open = used and (sec.open or not several)
            sec.btn:SetShown(used and several)
            if used and i > 1 then y = y + HEAD_GAP end
            sec.top = y
            if used and several then
                sec.btn:ClearAllPoints()
                sec.btn:SetPoint("TOPLEFT", sc, "TOPLEFT", 0, -y)
                sec.btn:SetWidth(textW)
                UI.SetPlusMinus(sec.arrow, open)
                y = y + HEAD_H + (open and 8 or 0)
            end
            y = PlacePart(sec.games, open and sec.hasGames, y, false)
            y = PlacePart(sec.highlights, open and sec.hasHighlights, y, sec.hasGames)
            if open and several then y = y + 8 end
            sec.bottom = y
        end
        local contentH = math.max(1, math.ceil(y))
        sc:SetHeight(contentH)
        return contentH
    end

    -- Fenster auf den Inhalt einstellen, höchstens MaxHeight; darüber hinaus rollt der Text.
    local function Fit(contentH)
        cover._viewH = math.max(1, math.min(contentH, MaxHeight(main) - TOP_H - FOOT_H))
        sf:SetSize(textW, cover._viewH)
        local h = TOP_H + cover._viewH + FOOT_H
        win:SetHeight(h)
        -- Ausschnitt im Maßstab des Hubs: Das Muster steht beim Klappen still und verzerrt sich nicht.
        bg:SetTexCoord(0, math.min(1, WIN_W / main:GetWidth()), 0, math.min(1, h / main:GetHeight()))
    end

    --- Version auf- oder zuklappen. Eine andere offene schließt sich, die Kopfzeile rückt nach oben ins Bild.
    function cover:Toggle(sec)
        local open = not sec.open
        for _, other in ipairs(self._sections) do other.open = false end
        sec.open = open
        local contentH = self:Arrange()
        Fit(contentH)
        sf:SetVerticalScroll(open and math.max(0, math.min(sec.top, contentH - self._viewH)) or 0)
        UI.UpdateScrollbar(sf, sc)
    end

    -- Kopf und Fuß fest, dazwischen der Text (neueste Version offen).
    function cover:Layout(entries)
        title:SetText(L("whatsnew_title"):format(entries[1].version))
        self:Speak()
        self._count = #entries
        for i, entry in ipairs(entries) do
            local sec = Section(i)
            sec.label:SetText("Version " .. entry.version)
            sec.hasGames = entry.newGames ~= nil and #entry.newGames > 0
            sec.hasHighlights = entry.highlights ~= nil and #entry.highlights > 0
            sec.games.body:SetWidth(textW - 6)
            sec.games.body:SetText(sec.hasGames and Format(entry.newGames) or "")
            sec.highlights.body:SetWidth(textW - 6)
            sec.highlights.body:SetText(sec.hasHighlights and Format(entry.highlights) or "")
        end
        -- Der obere Rand steht so, dass auch der längste Abschnitt mittig ins Fenster passt; zuletzt ist die neueste offen.
        local tallest, contentH = 0, 0
        for i = #entries, 1, -1 do
            for j, sec in ipairs(self._sections) do sec.open = j == i end
            contentH = self:Arrange()
            tallest = math.max(tallest, contentH)
        end
        Fit(tallest)
        win:ClearAllPoints()
        win:SetPoint("TOP", cover, "TOP", 0, -(main:GetHeight() - win:GetHeight()) / 2)
        Fit(contentH)
        sf:ClearAllPoints()
        sf:SetPoint("TOPLEFT", win, "TOPLEFT", SIDE, -TOP_H)
        sf:SetVerticalScroll(0)
        UI.UpdateScrollbar(sf, sc)
    end

    return cover
end

function WN.Show(version)
    local main = UI.GetF and UI.GetF().main
    if not main or not main:IsVisible() then return false end
    local newest = (A.ChangelogData or {})[1]
    local entries = WN.GetDisplayEntries(version or WN.GetCurrentVersion()) or (newest and WN.GetDisplayEntries(newest.version))
    if not entries then return false end
    if not WN._frame then WN._frame = Build(main) end
    local cover = WN._frame
    WN.Close() -- schließt eine laufende Anzeige ab (Häkchen übernommen)
    cover:Layout(entries)
    cover._version = entries[1].version
    cover._check:SetChecked(IsSeen(cover._version))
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

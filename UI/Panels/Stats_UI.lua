--[[
    ArcadiaNexus – Stats_UI
    UI/Stats_UI.lua
    Spieler-Statistik Profil Panel (Profil-Tab).
    Layout: Identitätskopf + 2×2 Boxen mit horizontalem + vertikalem Divider.

    Hero                 – Portrait, Name, Titel (Klick: Auswahl), XP-Balken, Tavern Gold, Streak
    Box 1 (oben links)  – Nächster Titel, Gesamt-XP, beste Streak
    Box 2 (oben rechts) – Spielstatistik (Bilanz, Top-3, Kategorien, Logo-Wasserzeichen)
    Box 3 (unten links) – Challenges (GOTD, Daily/Weekly, Lifetime)
    Box 4 (unten rechts)– Präsentationsbox (Stats_Showcase.lua); im Standard der Titel-Katalog von hier (Auswahl, Kopfzeile des Hubs)

    Umbau „Make It Yours“ (docs/GDD/Arcadia Profile/01_GDD.md, Schritte in §9): Kopf und Raster nutzen die volle Breite,
    Verlauf und Postfach bleiben bei 770 px. Gamepad: Übersicht, Verlauf und Postfach sind je eine Quelle bei
    UI.GamepadInput (_BindPad); der Kopf gehört zu allen dreien.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local Stats = {}
ArcadiaNexus.StatsUI = Stats

local UI = ArcadiaNexus.UI

local function Profile()
    local PS = ArcadiaNexus.ProfileStore
    return PS and PS.Get() or {}
end

-- ============================================================
-- LAYOUT-KONSTANTEN
-- ============================================================
-- Panel füllt das Full-Width-Content-Maß (Layout.content.height = 600).
-- MARGIN: Abstand zum Rahmen rundum
-- GAP: zwischen den Boxen (Divider-Bereich)
local Layout = ArcadiaNexus.Layout
local PANEL_W  = (Layout and Layout.GetContentSize and Layout.GetContentSize(false)) or 1004
local PANEL_H  = (Layout and Layout.content and Layout.content.height) or 600
local MARGIN   = 5
local GAP      = 8
local HERO_H   = 86
local HERO_GAP = 8
local AVAIL_W  = PANEL_W - MARGIN * 2
local AVAIL_H  = PANEL_H - MARGIN * 2
-- Gleich große 2×2-Kacheln unter dem Identitätskopf; Divider folgen BOX_H.
local BOX_W    = math.floor((AVAIL_W - GAP) / 2)
local BOX_H    = math.floor((AVAIL_H - GAP - HERO_H - HERO_GAP) / 2)
local PAD      = 8
local GRID_W   = BOX_W * 2 + GAP
-- Breite von Verlauf und Postfach, mittig unter dem Kopf: Dort ist das Briefpapier auf dieses Maß gemalt.
Stats.VIEW_W   = 770
-- Rechts im Kopf: Umschalter „Übersicht | Verlauf“ (Stats_History.lua), Tavern Gold und Login-Serie.
Stats.SWITCH_X = -170  -- rechter Rand der Umschalter, daneben Platz für „99999999 Tavern Gold“
local HERO_RIGHT_W = 346
local TITLE_ARROW  = 16
local CONTENT_TOP = 32
local CONTENT_BOTTOM = 8
-- Wasserzeichen in der Spielstatistik: Quadrat, kürzere Kante der Box ~244.
local BOX2_WM_SIZE  = 200
local BOX2_WM_ALPHA = 0.18
local ARCADIA_LOGO  = "Interface/AddOns/ArcadiaNexus/UI/Assets/Logo/an01.tga"

-- ============================================================
-- BERECHNUNGS-HELPER
-- ============================================================
function Stats:GetCategoryLabel(catId)
    local L = ArcadiaNexus.GetLocaleTable("UI")
    local CR = ArcadiaNexus.CategoryRegistry
    if CR and CR.GetLabel then
        return CR.GetLabel(catId, function(key)
            return L and L[key]
        end)
    end
    return (L and L["cat_" .. tostring(catId)]) or catId or "–"
end

function Stats:GetTopCategories(limit, ranked)
    limit = limit or 3
    local SM = ArcadiaNexus.ScoreManager
    if ranked == nil then
        ranked = (SM and SM.GetRankedGames) and SM:GetRankedGames() or {}
    end
    local GR = ArcadiaNexus.GameRegistry
    local byCat = {}
    for i = 1, #ranked do
        local row = ranked[i]
        local cat = "SONSTIGE"
        if GR and GR.GetById then
            local info = GR.GetById(row.gameId)
            if info and info.category then
                cat = info.category
            end
        end
        byCat[cat] = (byCat[cat] or 0) + (row.plays or 0)
    end
    local list = {}
    for catId, plays in pairs(byCat) do
        list[#list + 1] = { catId = catId, plays = plays }
    end
    table.sort(list, function(a, b)
        if a.plays ~= b.plays then return a.plays > b.plays end
        return tostring(a.catId) < tostring(b.catId)
    end)
    if #list > limit then
        for i = #list, limit + 1, -1 do
            list[i] = nil
        end
    end
    return list
end

function Stats:GetHighestScoreEver(lb)
    if lb == nil then
        local SS = ArcadiaNexus.StatsStore
        lb = SS and SS.GetLeaderboard()
    end
    if not lb then return 0, nil, nil end
    -- Nur Werte, die die Bestenliste als Top 3 zeigt (keine historischen Highscores,
    -- PLAN_HISTORISCHE_HIGHSCORES), und keine entfernten Spiele.
    local LR, RC = ArcadiaNexus.LeaderboardRegistry, ArcadiaNexus.RetiredContent
    local best, bestGame, bestDiff = 0, nil, nil
    for gameId, diffs in pairs(lb) do
        if not (RC and RC:IsGame(gameId)) then
            for diff, entry in pairs(diffs) do
                if not (LR and LR.ShowsHighscores) or LR.ShowsHighscores(gameId, diff) then
                    for _, hs in ipairs(entry.highscores or {}) do
                        if hs > best then best = hs; bestGame = gameId; bestDiff = diff end
                    end
                end
            end
        end
    end
    return best, bestGame, bestDiff
end

function Stats:GetWinRate()
    local PS = ArcadiaNexus.ProfileStore
    local p = PS and PS.Get()
    if not p or (p.totalGames or 0) == 0 then return 0 end
    return math.floor(((p.wins or 0) / p.totalGames) * 100)
end

function Stats:GetAchievementCount()
    -- Dieselbe Zählung wie Erfolgsseite und Seitenleiste, ohne Heldentaten (Audit 1.3.0, N-055).
    return ArcadiaNexus.AchievementManager:GetOverallCounts()
end

function Stats:GetGameLabel(gameId)
    local GR = ArcadiaNexus.GameRegistry
    if GR and GR.GetLabel then
        return GR.GetLabel(gameId)
    end
    return gameId or "–"
end

--- Anzeigename einer Variante. Mit gameId wie in der Bestenliste: labelKey aus dem Schema des Spiels,
--- zuerst in dessen Locale, dann in der UI-Locale (z. B. Pinball-Tisch "darkmoon_midway" → "Darkmoon Midway").
function Stats:GetDiffLabel(diff, gameId)
    local L = ArcadiaNexus.GetLocaleTable("UI")
    if not diff then return "–" end
    local LR = ArcadiaNexus.LeaderboardRegistry
    if gameId and LR and LR.GetSchema and LR.GetSchema(gameId) then
        for _, d in ipairs(LR.GetDifficulties(gameId)) do
            if d.id == diff and d.labelKey then
                local text = ArcadiaNexus.LocaleText and ArcadiaNexus.LocaleText(gameId, d.labelKey)
                    or L[d.labelKey]
                if text and text ~= "" and text ~= ("[" .. d.labelKey .. "]") then return text end
            end
        end
    end
    local d = diff:lower()
    if     d == "easy"   then return L["lb_diff_easy"]    or "Einfach"
    elseif d == "normal" then return L["lb_diff_normal"]  or "Normal"
    elseif d == "hard"   then return L["lb_diff_hard"]    or "Schwer"
    end
    return diff
end

-- Gibt sortierte Liste aller freigeschalteten Titel zurück
-- { { key = "Novice of the Nexus Arcade", label = "Novice of the Nexus Arcade" }, ... }
function Stats:GetUnlockedTitles()
    local XPM    = ArcadiaNexus.XPManager
    local prof   = Profile()
    local level  = prof.level or 1
    local catalog = (XPM and XPM.GetTitleCatalog) and XPM:GetTitleCatalog() or {}
    local result = {}
    for i = 1, #catalog do
        local e = catalog[i]
        if e.level <= level then
            local label = (XPM.GetLocalizedTitle and XPM:GetLocalizedTitle(e.level)) or e.key
            result[#result + 1] = { key = e.key, label = label, level = e.level }
        end
    end
    return result
end

function Stats:GetDisplayTitle()
    local prof = Profile()
    local XPM = ArcadiaNexus.XPManager
    if prof.activeTitle and prof.activeTitle ~= "" then
        if XPM and XPM.GetLocalizedTitleForKey then
            return XPM:GetLocalizedTitleForKey(prof.activeTitle)
        end
        return prof.activeTitle
    end
    local level = prof.level or 1
    if XPM and XPM.GetLocalizedTitle then
        return XPM:GetLocalizedTitle(level)
    end
    return (XPM and XPM.GetTitle) and XPM:GetTitle(level) or "Arcade Initiate"
end

local function GetPlayerIdentity()
    local L = ArcadiaNexus.GetLocaleTable("UI")
    local name = (L and L["stats_adventurer"]) or "Abenteurer"
    if UnitName then
        local n = UnitName("player")
        if type(n) == "string" and n ~= "" then
            name = n
        end
    end
    local className, classFile
    if UnitClass then
        className, classFile = UnitClass("player")
    end
    local color = { 1.00, 0.82, 0.00 }
    local rcc = RAID_CLASS_COLORS
    if classFile and type(rcc) == "table" and rcc[classFile] then
        local c = rcc[classFile]
        color = { c.r or color[1], c.g or color[2], c.b or color[3] }
    end
    return name, className, classFile, color
end

local function ApplyPortrait(tex, classFile)
    if not tex then return end
    tex:SetTexCoord(0, 1, 0, 1)
    if SetPortraitTexture then
        local ok = pcall(SetPortraitTexture, tex, "player")
        if ok then return end
    end
    local coords = CLASS_ICON_TCOORDS
    if classFile and type(coords) == "table" and coords[classFile] then
        local c = coords[classFile]
        tex:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        tex:SetTexCoord(c[1], c[2], c[3], c[4])
        return
    end
    tex:SetTexture("Interface\\Icons\\INV_Misc_GroupLooking")
end

-- ============================================================
-- THEME (UI/Core/ProfileThemes.lua)
-- ============================================================

--- Gezeichnetes Theme (_ApplyTheme), beim Aufbau das gewählte.
local function Theme() return Stats._theme or UI.ProfileThemes:Get() end
local function Colors() return Theme().colors end

--- paint(colors, art) färbt etwas Bleibendes: jetzt und bei jedem Wechsel des Themes. Zeilen holen ihre Farbe beim Zeichnen.
function Stats:_Themed(paint)
    self._painters = self._painters or {}
    self._painters[#self._painters + 1] = paint
    local theme = Theme()
    paint(theme.colors, theme.art or {})
end

--- Rahmenfarbe des Themes für einen Rahmen mit Backdrop; field: "frame" (Standard) oder "inner".
function Stats:_ThemedBorder(f, field)
    self:_Themed(function(colors) f:SetBackdropBorderColor(unpack(colors[field or "frame"])) end)
end

--- Gemalter Rahmen über f statt der Kante des Clients. key: Feld in art.
local function ThemedArt(f, key, layer, subLevel, bottom)
    local tex = f:CreateTexture(nil, layer, nil, subLevel)
    tex:SetAllPoints(f)
    Stats:_Themed(function(colors, art)
        tex:SetShown(art[key] ~= nil)
        if art[key] then
            tex:SetTexture(art[key])
            tex:SetTexCoord(0, 1, 0, bottom or 1)
        end
        local c = colors.frame
        f:SetBackdropBorderColor(c[1], c[2], c[3], art[key] and 0 or c[4])
    end)
    return tex
end

function Stats:_ApplyTheme()
    local theme = UI.ProfileThemes:Get()
    if self._theme == theme then return end
    self._theme = theme
    for _, paint in ipairs(self._painters or {}) do paint(theme.colors, theme.art or {}) end
end

-- ============================================================
-- PANEL AUFBAUEN
-- ============================================================
function Stats:BuildPanel(parent)
    if self._panel then return self._panel end

    local p = CreateFrame("Frame", "ArcadiaNexus_StatsPanel", parent, "BackdropTemplate")
    p:SetAllPoints(parent)
    p:Hide()
    self._panel = p
    ArcadiaNexus.UI.CreateHubBackground(p)

    -- Subframes für die 4 Boxen (werden in _Rebuild befüllt)
    self._box1Content = nil
    self._box2Content = nil
    self._box3Content = nil
    self._box4Content = nil

    -- Identitätskopf + Boxen einmalig aufbauen (Struktur ist statisch)
    self:_BuildHero(p)
    self:_BuildBoxes(p)
    -- Umschalter „Übersicht | Verlauf“ (Stats_History.lua, lädt nach dem Settings-Baukasten)
    if self._BuildHistoryView then self:_BuildHistoryView(p) end
    if self._BuildMailView then self:_BuildMailView(p) end -- „Postfach“ (Stats_Mail.lua)
    if self._BuildCustomize then self:_BuildCustomize(p) end -- „Anpassen“ (Stats_Customize.lua)

    -- Auf relevante Events reagieren
    ArcadiaNexus.Engine:On("XP_UPDATED",     function() if p:IsShown() then ArcadiaNexus.SafeCall("Stats", function() Stats:_Rebuild() end) end end)
    ArcadiaNexus.Engine:On("GOLD_UPDATED",   function() if p:IsShown() then ArcadiaNexus.SafeCall("Stats", function() Stats:_Rebuild() end) end end)
    ArcadiaNexus.Engine:On("STREAK_UPDATED", function() if p:IsShown() then ArcadiaNexus.SafeCall("Stats", function() Stats:_Rebuild() end) end end)
    ArcadiaNexus.Engine:On("GAME_RESULT",    function() if p:IsShown() then ArcadiaNexus.SafeCall("Stats", function() Stats:_Rebuild() end) end end)
    ArcadiaNexus.Engine:On("CHALLENGE_PROGRESS", function() if p:IsShown() then ArcadiaNexus.SafeCall("Stats", function() Stats:_Rebuild() end) end end)
    ArcadiaNexus.Engine:On("CHALLENGE_COMPLETE", function() if p:IsShown() then ArcadiaNexus.SafeCall("Stats", function() Stats:_Rebuild() end) end end)
    ArcadiaNexus.Engine:On("ACHIEVEMENT_UNLOCKED", function() if p:IsShown() then ArcadiaNexus.SafeCall("Stats", function() Stats:_Rebuild() end) end end)
    ArcadiaNexus.Engine:On("ACHIEVEMENTS_REGISTERED", function() if p:IsShown() then ArcadiaNexus.SafeCall("Stats", function() Stats:_Rebuild() end) end end)

    return p
end

-- ============================================================
-- IDENTITÄTSKOPF (einmalig)
-- ============================================================
function Stats:_BuildHero(p)
    local hero = CreateFrame("Frame", nil, p, "BackdropTemplate")
    hero:SetSize(GRID_W, HERO_H)
    hero:SetPoint("TOP", p, "TOP", 0, -MARGIN)
    hero:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    self:_Themed(function(colors) hero:SetBackdropColor(unpack(colors.back)) end)
    self._heroArt = ThemedArt(hero, "hero", "BORDER", 0, UI.ProfileThemes.HERO_V)
    self._hero = hero

    local portBox = CreateFrame("Frame", nil, hero, "BackdropTemplate")
    portBox:SetSize(68, 68)
    portBox:SetPoint("LEFT", hero, "LEFT", 10, 0)
    portBox:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    self._avatarArt = ThemedArt(portBox, "avatar", "OVERLAY", 1)

    local portBg = portBox:CreateTexture(nil, "BACKGROUND")
    portBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    portBg:SetVertexColor(0, 0, 0, 0.65)
    portBg:SetPoint("TOPLEFT", 4, -4)
    portBg:SetPoint("BOTTOMRIGHT", -4, 4)

    local port = portBox:CreateTexture(nil, "ARTWORK")
    port:SetPoint("TOPLEFT", 4, -4)
    port:SetPoint("BOTTOMRIGHT", -4, 4)
    if port.AddMaskTexture and hero.CreateMaskTexture then
        local mask = hero:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        mask:SetAllPoints(port)
        port:AddMaskTexture(mask)
    end
    self._heroPortrait = port

    local nameFS = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    nameFS:SetPoint("TOPLEFT", portBox, "TOPRIGHT", 12, -2)
    nameFS:SetWidth(GRID_W - 68 - 24 - HERO_RIGHT_W)
    nameFS:SetJustifyH("LEFT")
    nameFS:SetWordWrap(false)
    self._heroNameFS = nameFS

    local titleFS = hero:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleFS:SetPoint("TOPLEFT", nameFS, "BOTTOMLEFT", 0, -3)
    self:_Themed(function(colors) titleFS:SetTextColor(unpack(colors.header)) end)
    titleFS:SetJustifyH("LEFT")
    titleFS:SetWordWrap(false)
    self._heroTitleFS = titleFS
    self:_BuildTitleButton(hero, titleFS)

    local levelFS = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    levelFS:SetPoint("TOPLEFT", titleFS, "BOTTOMLEFT", 0, -4)
    self:_Themed(function(colors) levelFS:SetTextColor(unpack(colors.label)) end)
    self._heroLevelFS = levelFS

    local goldFS = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    goldFS:SetPoint("TOPRIGHT", hero, "TOPRIGHT", -14, -10)
    goldFS:SetJustifyH("RIGHT")
    self._heroGoldFS = goldFS

    local streakFS = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    streakFS:SetPoint("TOPRIGHT", goldFS, "BOTTOMRIGHT", 0, -6)
    streakFS:SetJustifyH("RIGHT")
    self._heroStreakFS = streakFS

    local barHolder = CreateFrame("Frame", nil, hero)
    barHolder:SetHeight(14)
    barHolder:SetPoint("TOPLEFT", titleFS, "BOTTOMLEFT", 0, -21) -- nicht am Level: Das rückt ohne Titel nach oben
    barHolder:SetPoint("RIGHT", hero, "RIGHT", -14, 0)

    local barBG = barHolder:CreateTexture(nil, "BACKGROUND")
    barBG:SetTexture("Interface\\Buttons\\WHITE8X8")
    barBG:SetAllPoints(barHolder)
    barBG:SetVertexColor(0, 0, 0, 0.45)

    local bar = CreateFrame("StatusBar", nil, barHolder)
    bar:SetPoint("TOPLEFT", barHolder, "TOPLEFT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", barHolder, "BOTTOMRIGHT", 0, 0)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    self:_Themed(function(colors) bar:SetStatusBarColor(unpack(colors.xp)) end)
    self._heroXPBar = bar

    local barBorder = CreateFrame("Frame", nil, barHolder, "BackdropTemplate")
    barBorder:SetPoint("TOPLEFT", barHolder, "TOPLEFT", -1, 1)
    barBorder:SetPoint("BOTTOMRIGHT", barHolder, "BOTTOMRIGHT", 1, -1)
    barBorder:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileEdge = true, tileSize = 16, edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    self:_ThemedBorder(barBorder, "inner")
    barBorder:SetFrameLevel(bar:GetFrameLevel() + 1)

    local xpFS = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    xpFS:SetPoint("CENTER", barHolder, "CENTER", 0, 0)
    self:_Themed(function(colors) xpFS:SetTextColor(unpack(colors.xpText)) end)
    xpFS:SetShadowOffset(1, -1)
    xpFS:SetShadowColor(0, 0, 0, 1)
    self._heroXPFS = xpFS
    self:_SetHeroTextWidth(0)
end

--- Name und Titel weichen einem dritten Umschalter aus (Stats_Mail.lua), der Titel beim Anpassen auch der Theme-Auswahl.
function Stats:_SetHeroTextWidth(less)
    self._heroLess = less or self._heroLess
    local w = GRID_W - 68 - 24 - HERO_RIGHT_W - self._heroLess
    local themes = self.IsCustomizing ~= nil and self:IsCustomizing() and self.THEME_SPACE or 0
    self._heroNameFS:SetWidth(w)
    self._heroTitleFS:SetWidth(w - TITLE_ARROW - 8 - themes)
    self:_FitTitleButton()
end

-- ── Titelauswahl im Kopf ─────────────────────────────────────

--- Knopf über dem Titel, so breit wie der Text samt Pfeil. Ein Klick öffnet die freigeschalteten Titel.
function Stats:_BuildTitleButton(hero, titleFS)
    local L = ArcadiaNexus.GetLocaleTable("UI")
    local btn = CreateFrame("Button", nil, hero)
    btn:SetPoint("TOPLEFT", titleFS, "TOPLEFT", -3, 3)
    local hover = btn:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints(btn)
    hover:SetColorTexture(1, 0.82, 0, 0.12)
    local arrow = btn:CreateTexture(nil, "ARTWORK")
    arrow:SetAtlas("common-dropdown-a-button")
    arrow:SetSize(TITLE_ARROW, TITLE_ARROW)
    arrow:SetPoint("RIGHT", btn, "RIGHT", -1, 0)
    function btn:IsMenuOpen() return UI.Menu.IsOpen(self) end -- der zweite Klick gehört dem Knopf, siehe Menu.lua
    btn:SetScript("OnClick", function(self)
        if UI.HideFrameTooltip then UI.HideFrameTooltip() end
        if UI.Menu.IsOpen(self) then UI.Menu.Close() else UI.Menu.OpenBelow(self, Stats:_TitleEntries()) end
    end)
    btn:SetScript("OnEnter", function(self)
        if not UI.Menu.IsOpen(self) then UI.ShowFrameTooltip(self, L["stats_title_pick"], L["stats_title_pick_tt"]) end
    end)
    btn:SetScript("OnLeave", function() UI.HideFrameTooltip() end)
    self._heroTitleBtn = btn
end

function Stats:_FitTitleButton()
    local fs = self._heroTitleFS
    local textW = math.min(fs:GetStringWidth() or 0, fs:GetWidth())
    self._heroTitleBtn:SetSize(math.ceil(textW) + TITLE_ARROW + 10, 18)
end

--- Einträge der Titelauswahl: „Immer der höchste Titel“ (nichts gewählt), dann alle freigeschalteten.
function Stats:_TitleEntries()
    local L = ArcadiaNexus.GetLocaleTable("UI")
    local active = Profile().activeTitle
    if active == "" then active = nil end
    local entries = {
        { title = L["stats_title_pick"] },
        { text = L["stats_title_auto"], radio = true, checked = active == nil,
            onClick = function() Stats:_SelectTitle(nil) end },
    }
    for _, t in ipairs(self:GetUnlockedTitles()) do
        entries[#entries + 1] = { text = t.level .. "  " .. t.label, radio = true, checked = t.key == active,
            onClick = function() Stats:_SelectTitle(t.key) end }
    end
    return entries
end

-- ── Ansichten und Gamepad ────────────────────────────────────

--- Verlauf und Postfach: mittig an der Stelle des Rasters.
function Stats:_PlaceView(view)
    view:SetSize(self.VIEW_W, self._grid:GetHeight())
    view:SetPoint("TOP", self._grid, "TOP", 0, 0)
end

--- Meldet view beim Gamepad an, solange sie zu sehen ist.
function Stats:_BindPad(key, view, decl)
    self._padViews = self._padViews or {}
    self._padViews[view] = true
    view:SetScript("OnShow", function() UI.GamepadInput:SetLibrarySource(key, view, decl) end)
    view:SetScript("OnHide", function() UI.GamepadInput:SetLibrarySource(key, nil) end)
end

--- Kopf-Elemente nach Auswahl. Beim Anpassen steht Ausgeblendetes abgedunkelt da, der Titel bleibt so wählbar.
function Stats:_ApplyHeroElements()
    local shown = ArcadiaNexus.ProfileLookStore.Get().shown
    local editing = self.IsCustomizing ~= nil and self:IsCustomizing()
    local function Apply(id, ...)
        for _, region in ipairs({ ... }) do
            region:SetShown(shown[id] or editing)
            region:SetAlpha(shown[id] and 1 or 0.4)
        end
        return shown[id] or editing
    end
    local title = Apply("hero.title", self._heroTitleFS, self._heroTitleBtn)
    self._heroLevelFS:ClearAllPoints()
    if title then self._heroLevelFS:SetPoint("TOPLEFT", self._heroTitleFS, "BOTTOMLEFT", 0, -4)
    else self._heroLevelFS:SetPoint("TOPLEFT", self._heroNameFS, "BOTTOMLEFT", 0, -11) end
    local gold = Apply("hero.gold", self._heroGoldFS)
    Apply("hero.streak", self._heroStreakFS)
    self._heroStreakFS:ClearAllPoints()
    if gold then self._heroStreakFS:SetPoint("TOPRIGHT", self._heroGoldFS, "BOTTOMRIGHT", 0, -6)
    else self._heroStreakFS:SetPoint("TOPRIGHT", self._hero, "TOPRIGHT", -14, -10) end
end

function Stats:_RefreshHero()
    if not self._hero then return end
    self:_ApplyHeroElements()

    local L       = ArcadiaNexus.GetLocaleTable("UI")
    local profile = Profile()
    local SS      = ArcadiaNexus.StatsStore
    local streak  = (SS and SS.GetStreak()) or {}
    local gold    = (ArcadiaNexus.TavernGoldStore and ArcadiaNexus.TavernGoldStore.GetBalance()) or 0
    local XPM     = ArcadiaNexus.XPManager

    local level = profile.level or 1
    local xp    = profile.xp or 0
    local xpReq = profile.xpRequired
    if not xpReq and XPM and XPM.GetXPRequired then
        xpReq = XPM:GetXPRequired(level)
    end
    xpReq = xpReq or 93

    local name, _, classFile, color = GetPlayerIdentity()
    ApplyPortrait(self._heroPortrait, classFile)
    self._heroNameFS:SetText(name)
    self._heroNameFS:SetTextColor(color[1], color[2], color[3])
    self._heroTitleFS:SetText(self:GetDisplayTitle())
    self:_FitTitleButton()
    self._heroLevelFS:SetText(string.format(L["stats_hero_level"] or "Level %d", level))

    self._heroGoldFS:SetText("|cffffd700" .. tostring(gold) .. " Tavern Gold|r")
    self._heroStreakFS:SetText("|TInterface\\Icons\\Spell_Fire_SealOfFire:14:14:0:0|t "
        .. (streak.current or 0) .. " " .. (L["stats_days"] or "Tage"))

    local maxLevel = XPM and XPM.IsMaxLevel and XPM:IsMaxLevel()
    if maxLevel or xpReq == 0 then
        self._heroXPBar:SetValue(1)
        self._heroXPFS:SetText(L["stats_max_level"] or "Max-Level")
    else
        local ratio = math.min(1, xp / xpReq)
        self._heroXPBar:SetValue(ratio)
        local pct = math.floor(ratio * 100)
        self._heroXPFS:SetText(xp .. " / " .. xpReq .. " XP  " .. pct .. "%")
    end
end

-- ============================================================
-- BOXEN BAUEN (Struktur – einmalig)
-- ============================================================
function Stats:_BuildBoxes(p)
    local L = ArcadiaNexus.GetLocaleTable("UI")

    local GRID_H = BOX_H * 2 + GAP

    -- Raster unter dem Identitätskopf, gleiche Breite
    local grid = CreateFrame("Frame", nil, p)
    grid:SetSize(GRID_W, GRID_H)
    if self._hero then
        grid:SetPoint("TOP", self._hero, "BOTTOM", 0, -HERO_GAP)
    else
        grid:SetPoint("CENTER", p, "CENTER", 0, 0)
    end
    self._grid = grid
    self:_BindPad("profile", grid, self.GRID_PAD)
    if UI.GamepadFocus then
        UI.GamepadFocus.AddExtra(function()
            return Stats._padViews[UI.GamepadFocus:Root()] and Stats._hero or nil
        end)
    end

    -- Hilfsfunktion: Box ohne CreateBox-Titel, Titel zentriert + Divider
    local function MakeBox(parent, titleText, x, y, w, h)
        -- UI.CreateBox mit echtem Titel (baut intern FontString + UI-Achievement-Divider)
        local box, content = UI.CreateBox(parent, titleText, x, y, w, h)

        -- titleFS via GetRegions() auf CENTER umanchern
        for _, region in ipairs({box:GetRegions()}) do
            if region:IsObjectType("FontString") then
                box._titleFS = region
                region:SetText(titleText) -- ohne den Farbcode aus CreateBox, die Farbe gehört dem Theme
                self:_Themed(function(colors) region:SetTextColor(unpack(colors.title)) end)
                region:ClearAllPoints()
                region:SetPoint("TOP", box, "TOP", 0, -7)
                break
            end
        end

        -- Eigener Divider mit WHITE8X8 (UI-Achievement-Divider rendert hier nicht)
        local div = box:CreateTexture(nil, "OVERLAY", nil, 7)
        div:SetTexture("Interface\\Buttons\\WHITE8X8")
        self:_Themed(function(colors)
            div:SetVertexColor(unpack(colors.divider))
            box:SetBackdropColor(unpack(colors.back))
        end)
        box._frameArt = ThemedArt(box, "box", "BORDER", 0)
        div:SetPoint("TOPLEFT",  box, "TOPLEFT",  20, -22)
        div:SetPoint("TOPRIGHT", box, "TOPRIGHT", -20, -22)
        div:SetHeight(2)

        -- Content unter Divider, etwas weniger Boden-Pad damit die letzte Zeile hineinpasst
        content:ClearAllPoints()
        content:SetPoint("TOPLEFT",     box, "TOPLEFT",     UI.PAD, -CONTENT_TOP)
        content:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -UI.PAD, CONTENT_BOTTOM)

        local help = CreateFrame("Button", nil, box)
        help:SetSize(20, 20)
        help:SetPoint("TOPRIGHT", box, "TOPRIGHT", -8, -4)
        local mark = help:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        mark:SetAllPoints(help)
        mark:SetText("?")
        self:_Themed(function(colors) mark:SetTextColor(unpack(colors.header)) end)
        help:SetScript("OnClick", function()
            if ArcadiaNexus.Compendium then ArcadiaNexus.Compendium.Open("profile") end
        end)
        help:SetScript("OnEnter", function(self)
            if GameTooltip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(L["stats_profile_help"] or "")
                GameTooltip:Show()
            end
        end)
        help:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        return box, content
    end

    -- 4 Boxen relativ zum zentrierten grid-Frame
    local box1, c1 = MakeBox(grid, L["stats_header_profile"] or "Spieler-Profil",
        0, 0, BOX_W, BOX_H)
    self._box1Content = c1
    self._tourBoxes = self._tourBoxes or {}
    self._tourBoxes[1] = box1

    local box2, c2 = MakeBox(grid, L["stats_header_games"] or "Spielstatistik",
        BOX_W + GAP, 0, BOX_W, BOX_H)
    self._box2Content = c2
    self._tourBoxes[2] = box2
    self._box2Frame   = box2
    if UI.CreateWatermarkLogo then
        local wm = UI.CreateWatermarkLogo(box2, {
            w = BOX2_WM_SIZE,
            h = BOX2_WM_SIZE,
            alpha = BOX2_WM_ALPHA,
            drawLayer = "ARTWORK",
            subLevel = 0,
        })
        if wm then
            wm:EnableMouse(false)
            if wm.SetMouseClickEnabled then wm:SetMouseClickEnabled(false) end
            local boxLevel = (box2.GetFrameLevel and box2:GetFrameLevel()) or 1
            wm:SetFrameLevel(boxLevel)
            c2:SetFrameLevel(boxLevel + 2)
            self._box2Wm = wm
        end
    end

    local box3, c3 = MakeBox(grid, L["stats_header_challenges"] or "Challenges",
        0, BOX_H + GAP, BOX_W, BOX_H)
    self._box3Content = c3
    self._tourBoxes[3] = box3

    local box4, c4 = MakeBox(grid, L["stats_header_titles"] or "Titel",
        BOX_W + GAP, BOX_H + GAP, BOX_W, BOX_H)
    self._box4Content = c4
    self._tourBoxes[4] = box4
    self._box4Frame   = box4
    self._box4Title   = box4._titleFS
    self._boxes = { profile = box1, games = box2, challenges = box3, showcase = box4 }

    -- ── Horizontaler Divider (zwischen oberer und unterer Zeile) ──
    local hDiv = grid:CreateTexture(nil, "OVERLAY", nil, 7)
    hDiv:SetTexture("Interface\\Buttons\\WHITE8X8")
    hDiv:SetPoint("TOPLEFT",  grid, "TOPLEFT",  10, -(BOX_H + GAP/2 - 1))
    hDiv:SetPoint("TOPRIGHT", grid, "TOPRIGHT", -10, -(BOX_H + GAP/2 - 3))
    hDiv:SetHeight(1)

    -- ── Vertikaler Divider (20px kürzer oben+unten) ───────────
    local vDiv = grid:CreateTexture(nil, "OVERLAY", nil, 7)
    vDiv:SetTexture("Interface\\Buttons\\WHITE8X8")
    self:_Themed(function(colors, art) -- zwischen gemalten Rahmen stören die Linien
        hDiv:SetShown(art.box == nil)
        vDiv:SetShown(art.box == nil)
        hDiv:SetVertexColor(unpack(colors.divider))
        vDiv:SetVertexColor(unpack(colors.divider))
    end)
    vDiv:SetPoint("TOPLEFT",    grid, "TOPLEFT",    BOX_W + GAP/2 - 1, -10)
    vDiv:SetPoint("BOTTOMLEFT", grid, "BOTTOMLEFT", BOX_W + GAP/2 - 1,  10)
    vDiv:SetWidth(2)

    -- Initialen Inhalt befüllen
    self:_Rebuild()
end

--- Boxen auf ihre Plätze: oben links, oben rechts, unten links, unten rechts.
function Stats:_PlaceBoxes(order)
    if not self._boxes then return end
    for i, id in ipairs(order) do
        local box = self._boxes[id]
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", self._grid, "TOPLEFT", (i - 1) % 2 * (BOX_W + GAP), i > 2 and -(BOX_H + GAP) or 0)
    end
end

--- Steht die Box gerade in der oberen Reihe? (Rundgang)
function Stats:IsTopBox(id)
    local order = ArcadiaNexus.ProfileLookStore.Get().order
    return order[1] == id or order[2] == id
end

-- ============================================================
-- REBUILD: Inhalt der 4 Boxen neu zeichnen
-- ============================================================
local ROW_H  = 20
local INDENT = 6

local function CreateStatsRowPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "Stats.Rows",
        create = function(poolParent)
            poolParentRef = poolParent
            local wrap = CreateFrame("Button", nil, poolParent)
            wrap:SetHeight(ROW_H)
            wrap:EnableMouse(false)
            wrap._headerFS = wrap:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
            wrap._labelFS  = wrap:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
            wrap._valueFS  = wrap:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
            return wrap
        end,
        onRelease = function(wrap)
            wrap:Hide()
            wrap:ClearAllPoints()
            wrap._isHeader = nil
            wrap._valueColor = nil
            wrap:EnableMouse(false)
            wrap:SetScript("OnClick", nil)
            wrap:SetScript("OnEnter", nil)
            wrap:SetScript("OnLeave", nil)
            if UI.HideFrameTooltip then UI.HideFrameTooltip() end
            if wrap._headerFS then wrap._headerFS:SetText("") end
            if wrap._labelFS  then
                wrap._labelFS:SetText("")
                wrap._labelFS:SetJustifyH("LEFT")
            end
            if wrap._valueFS  then
                wrap._valueFS:SetText("")
                wrap._valueFS:SetJustifyH("LEFT")
            end
            if poolParentRef then wrap:SetParent(poolParentRef) end
        end,
    })
end

local function CreateStatsProgressPool()
    local poolParentRef = nil
    return ArcadiaNexus.UI.FramePool.New({
        name = "Stats.ProgressBars",
        create = function(poolParent)
            poolParentRef = poolParent
            local wrap = CreateFrame("Frame", nil, poolParent)
            wrap._bg = wrap:CreateTexture(nil, "BACKGROUND", nil, 0)
            wrap._bg:SetTexture("Interface\\Buttons\\WHITE8X8")
            wrap._fill = CreateFrame("StatusBar", nil, wrap)
            wrap._fill:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
            wrap._fill:SetMinMaxValues(0, 1)
            wrap._border = CreateFrame("Frame", nil, wrap, "BackdropTemplate")
            wrap._border:SetBackdrop({
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileEdge = true, tileSize = 16, edgeSize = 10,
                insets = { left = 2, right = 2, top = 2, bottom = 2 },
            })
            wrap._labelFS = wrap:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            return wrap
        end,
        onRelease = function(wrap)
            wrap:Hide()
            wrap:ClearAllPoints()
            if wrap._labelFS then wrap._labelFS:SetText("") end
            if poolParentRef then wrap:SetParent(poolParentRef) end
        end,
    })
end

function Stats:_EnsureContentPools()
    if not self._rowPool then self._rowPool = CreateStatsRowPool() end
    if not self._progressPool then self._progressPool = CreateStatsProgressPool() end
end

function Stats:GetChallengeLabel(ch)
    if not ch then return "–" end
    local german = GetLocale and GetLocale() == "deDE"
    if german then
        return ch.title_de or ch.title_en or ch.id or "–"
    end
    return ch.title_en or ch.title_de or ch.id or "–"
end

function Stats:GetChallengeDesc(ch)
    if not ch then return "" end
    local german = GetLocale and GetLocale() == "deDE"
    if german then
        return ch.desc_de or ch.desc_en or ""
    end
    return ch.desc_en or ch.desc_de or ""
end

function Stats:GetChallengeTooltip(ch)
    local L = ArcadiaNexus.GetLocaleTable("UI")
    local title = self:GetChallengeLabel(ch)
    local desc = self:GetChallengeDesc(ch)
    local reward = ch and ch.reward or {}
    local line = string.format(
        (L and L["stats_challenge_reward"]) or "Belohnung: %d XP, %d Gold",
        reward.xp or 0, reward.gold or 0)
    if desc ~= "" then
        return title, desc .. "\n" .. line
    end
    return title, line
end

function Stats:_OpenGame(gameId)
    local open = ArcadiaNexus.UI and ArcadiaNexus.UI.OpenGameFromOverlay
    if gameId and open then
        open(gameId)
        return
    end
    if ArcadiaNexus.UI.Tabs and ArcadiaNexus.UI.Tabs.SetActive then
        ArcadiaNexus.UI.Tabs.SetActive("GAMES")
    end
end

function Stats:_OpenAchievements()
    if ArcadiaNexus.UI.Tabs and ArcadiaNexus.UI.Tabs.SetActive then
        ArcadiaNexus.UI.Tabs.SetActive("ACHIEVEMENTS")
    end
end

function Stats:_BindRowClick(row, onClick, tooltipTitle, tooltipText)
    if not row then return end
    local hasClick = type(onClick) == "function"
    local hasTip = (tooltipTitle and tooltipTitle ~= "") or (tooltipText and tooltipText ~= "")
    if not hasClick and not hasTip then return end
    local labelR, labelG, labelB = row._labelFS:GetTextColor()
    local hover, header = Colors().hover, Colors().header
    row:EnableMouse(true)
    if hasClick then
        row:SetScript("OnClick", function()
            ArcadiaNexus.SafeCall("Stats", onClick)
        end)
    else
        row:SetScript("OnClick", function() end) -- nur ein Tooltip: Das Gamepad erreicht nur Zeilen mit OnClick
    end
    row:SetScript("OnEnter", function(self)
        if self._labelFS then self._labelFS:SetTextColor(unpack(hover)) end
        if self._valueFS then self._valueFS:SetTextColor(unpack(hover)) end
        if self._headerFS and self._isHeader then
            self._headerFS:SetTextColor(unpack(hover))
        end
        if hasTip and UI.ShowFrameTooltip then
            UI.ShowFrameTooltip(self, tooltipTitle, tooltipText)
        end
    end)
    row:SetScript("OnLeave", function(self)
        if self._labelFS then self._labelFS:SetTextColor(labelR, labelG, labelB) end
        if self._valueFS then
            local c = self._valueColor
            if c then
                self._valueFS:SetTextColor(c[1], c[2], c[3])
            else
                self._valueFS:SetTextColor(1.00, 1.00, 1.00)
            end
        end
        if self._headerFS and self._isHeader then
            self._headerFS:SetTextColor(unpack(header))
        end
        if UI.HideFrameTooltip then
            UI.HideFrameTooltip()
        end
    end)
end

function Stats:_Row(parent, yOff, labelText, valueText, isHeader, opts)
    opts = opts or {}
    local row = self._rowPool:Acquire({})
    row:SetParent(parent)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -yOff)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, -yOff)
    row:SetHeight(ROW_H)
    row._isHeader = isHeader

    if isHeader then
        row._headerFS:ClearAllPoints()
        row._headerFS:SetPoint("TOPLEFT", parent, "TOPLEFT", INDENT, -yOff)
        row._headerFS:SetTextColor(unpack(Colors().header))
        row._headerFS:SetText(labelText)
        row._headerFS:Show()
        row._labelFS:Hide()
        row._valueFS:Hide()
    else
        row._headerFS:Hide()
        row._labelFS:ClearAllPoints()
        row._labelFS:SetTextColor(unpack(Colors().label))
        row._labelFS:SetText(labelText)
        row._labelFS:SetWordWrap(false)
        row._labelFS:Show()
        if valueText then
            row._valueFS:ClearAllPoints()
            row._valueFS:SetTextColor(1.00, 1.00, 1.00)
            row._valueFS:SetText(valueText)
            row._valueFS:Show()
            if opts.valueRight then
                row._valueFS:SetJustifyH("RIGHT")
                row._valueFS:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -INDENT, -yOff)
                row._labelFS:SetPoint("TOPLEFT", parent, "TOPLEFT", INDENT, -yOff)
                row._labelFS:SetPoint("TOPRIGHT", row._valueFS, "TOPLEFT", -8, 0)
                row._labelFS:SetJustifyH("LEFT")
            else
                row._valueFS:SetJustifyH("LEFT")
                row._labelFS:SetPoint("TOPLEFT", parent, "TOPLEFT", INDENT, -yOff)
                row._valueFS:SetPoint("TOPLEFT", parent, "TOPLEFT", 150, -yOff)
            end
        else
            row._labelFS:SetPoint("TOPLEFT", parent, "TOPLEFT", INDENT, -yOff)
            row._labelFS:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -INDENT, -yOff)
            row._valueFS:Hide()
        end
    end
    if opts.onClick or opts.tooltipTitle or opts.tooltipText then
        self:_BindRowClick(row, opts.onClick, opts.tooltipTitle, opts.tooltipText)
    end
    if opts.valueColor and row._valueFS then
        local c = opts.valueColor
        row._valueColor = c
        row._valueFS:SetTextColor(c[1], c[2], c[3])
    end
    row:Show()
    return yOff + ROW_H, row
end

function Stats:_ProgressBar(parent, yOff, fraction, label)
    local BAR_W = math.floor(BOX_W * 0.65)
    local BAR_H = 12

    local wrap = self._progressPool:Acquire({})
    wrap:SetParent(parent)
    wrap:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -yOff)
    wrap:SetSize(BAR_W + 80, BAR_H)

    wrap._bg:ClearAllPoints()
    wrap._bg:SetPoint("TOPLEFT", parent, "TOPLEFT", INDENT, -yOff)
    wrap._bg:SetSize(BAR_W, BAR_H)
    wrap._bg:SetVertexColor(0, 0, 0, 0.45)
    wrap._bg:Show()

    wrap._fill:ClearAllPoints()
    wrap._fill:SetPoint("TOPLEFT", parent, "TOPLEFT", INDENT, -yOff)
    wrap._fill:SetSize(BAR_W, BAR_H)
    wrap._fill:SetValue(math.min(1, fraction))
    wrap._fill:SetStatusBarColor(unpack(Colors().progress))
    wrap._fill:Show()

    wrap._border:ClearAllPoints()
    wrap._border:SetPoint("TOPLEFT", parent, "TOPLEFT", INDENT - 1, -(yOff - 1))
    wrap._border:SetSize(BAR_W + 2, BAR_H + 2)
    wrap._border:SetBackdropBorderColor(unpack(Colors().inner))
    wrap._border:SetFrameLevel(wrap._fill:GetFrameLevel() + 1)
    wrap._border:Show()

    if label then
        wrap._labelFS:ClearAllPoints()
        wrap._labelFS:SetPoint("LEFT", wrap._fill, "RIGHT", 6, 0)
        wrap._labelFS:SetTextColor(unpack(Colors().label))
        wrap._labelFS:SetText(label)
        wrap._labelFS:Show()
    else
        wrap._labelFS:Hide()
    end
    wrap:Show()
    return yOff + BAR_H + 6
end

function Stats:_Rebuild()
    local GF = UI.GamepadFocus
    if GF and self._grid then GF:KeepPlace(self._grid, function() Stats:_Redraw() end) else self:_Redraw() end
end

function Stats:_Redraw()
    local L       = ArcadiaNexus.GetLocaleTable("UI")
    local profile = Profile()
    local SS      = ArcadiaNexus.StatsStore
    local streak  = (SS and SS.GetStreak()) or {}

    local totalXP = profile.totalXP    or 0
    local wins    = profile.wins       or 0
    local losses  = profile.losses     or 0
    local draws   = profile.draws      or 0
    local total   = profile.totalGames or 0
    local wr      = self:GetWinRate()
    local best    = streak.best        or 0

    -- Nur fuer diesen Aufbau lesen; hoechsten Score wie bisher vor den Ranglisten bestimmen.
    local lb                      = SS and SS.GetLeaderboard()
    local hsVal, hsGame, hsDiff   = self:GetHighestScoreEver(lb)
    local achUnlocked, achTotal   = self:GetAchievementCount()
    local SM                      = ArcadiaNexus.ScoreManager
    local rankedGames             = (SM and SM.GetRankedGames) and SM:GetRankedGames(lb) or {}
    local topCats                 = self:GetTopCategories(2, rankedGames)

    local CM        = ArcadiaNexus.ChallengeManager
    local gotd      = CM and CM.GetGameOfDay and CM:GetGameOfDay()
    local gotdLabel = gotd and self:GetGameLabel(gotd) or "–"
    local hist      = CM and CM:GetHistory() or {}

    local p = self._panel
    if not p then return end

    self:_ApplyTheme()
    self:_EnsureContentPools()
    self._rowPool:ReleaseAll()
    self._progressPool:ReleaseAll()

    self:_RefreshHero()

    -- Aussehen: Anordnung und sichtbare Einträge („Anpassen“, Stats_Customize.lua)
    local look = ArcadiaNexus.ProfileLookStore.Get()
    local shown = look.shown
    self:_PlaceBoxes(look.order)

    local function AchievementRow(parent, y)
        local pct = achTotal > 0 and math.floor(achUnlocked / achTotal * 100) or 0
        return (self:_Row(parent, y, L["stats_header_achievements"] or "Erfolge",
            achUnlocked .. " / " .. achTotal .. "  (" .. pct .. "%)",
            false, { onClick = function() Stats:_OpenAchievements() end }))
    end

    -- ── BOX 1: Nächster Titel + Restprofil ────────────────────
    do
        local newC = self._box1Content
        if not newC then return end

        local y = 4
        if shown["profile.nextTitle"] then
            local XPM = ArcadiaNexus.XPManager
            local tp = (XPM and XPM.GetTitleProgress) and XPM:GetTitleProgress(profile) or nil

            y = self:_Row(newC, y, L["stats_next_title"] or "Nächster Titel", nil, true)
            if not tp or tp.maxed then
                y = self:_Row(newC, y, L["stats_all_titles"] or "Alle Titel erreicht.")
            else
                y = self:_Row(newC, y, (XPM and XPM.GetLocalizedTitleForKey)
                    and XPM:GetLocalizedTitleForKey(tp.nextTitle) or tp.nextTitle)
                y = self:_Row(newC, y, L["stats_xp_remaining"] or "Noch nötig:",
                    tostring(tp.remaining) .. " XP  ·  "
                    .. string.format(L["stats_next_title_level"] or "ab Level %d", tp.nextLevel))
                local pct = math.floor((tp.fraction or 0) * 100)
                y = self:_ProgressBar(newC, y, tp.fraction or 0, pct .. "%")
            end
            y = y + 6
        end

        if shown["profile.totalXP"] then
            y = self:_Row(newC, y, L["stats_total_xp"] or "Gesamt-XP:", tostring(totalXP))
        end
        if shown["profile.bestStreak"] then
            y = self:_Row(newC, y, L["stats_best_streak"] or "Beste Streak:",
                tostring(best) .. " " .. (L["stats_days"] or "Tage"))
        end
        if shown["profile.achievements"] then y = AchievementRow(newC, y) end
        if shown["profile.collection"] then
            local revealed, _, all = ArcadiaNexus.CollectionManager:GetCounts()
            y = self:_Row(newC, y, L["stats_collection"] or "Trophäen:", revealed .. " / " .. all, false,
                { onClick = function() UI.Tabs.SetActive("COLLECTIONS") end })
        end
        if shown["profile.gold"] then
            self:_Row(newC, y, "Tavern Gold:", tostring(ArcadiaNexus.TavernGoldStore.GetBalance()))
        end
    end

    -- ── BOX 2: Spielstatistik ─────────────────────────────────
    do
        local newC = self._box2Content
        if not newC then return end

        local topId = rankedGames[1] and rankedGames[1].gameId
        local GR = ArcadiaNexus.GameRegistry
        local logoPath = (topId and GR and GR.GetLogo) and GR.GetLogo(topId) or nil
        if self._box2Wm and self._box2Wm.SetLogo then
            if look.watermark == "arcadia" then logoPath = ARCADIA_LOGO elseif look.watermark == "off" then logoPath = nil end
            self._box2Wm:SetLogo(logoPath)
        end

        local y = 4
        if shown["games.total"] then
            y = self:_Row(newC, y, L["stats_total_games"] or "Spiele gesamt:",
                tostring(total) .. "  (" .. wr .. "%)")
        end
        if shown["games.record"] then
            y = self:_Row(newC, y, L["stats_record"] or "Bilanz:",
                string.format(L["stats_wld"] or "%dS / %dN / %dU", wins, losses, draws))
        end

        if shown["games.topScore"] and hsVal > 0 then
            local hsLabel = (self:GetGameLabel(hsGame) or "?")
                .. (hsDiff and ("  ·  " .. self:GetDiffLabel(hsDiff, hsGame)) or "")
            y = self:_Row(newC, y, L["stats_top_score"] or "Höchster Score:",
                tostring(hsVal) .. "  |cff888888(" .. hsLabel .. ")|r",
                false, {
                    valueRight = true,
                    onClick = hsGame and function() Stats:_OpenGame(hsGame) end or nil,
                })
        end

        if shown["games.topGames"] then
            y = self:_Row(newC, y, L["stats_header_top_games"] or "Meiste Partien", nil, true)
        end
        if shown["games.topGames"] and #rankedGames == 0 then
            y = self:_Row(newC, y, L["stats_no_games"] or "Noch keine Partien.")
        elseif shown["games.topGames"] then
            local n = math.min(3, #rankedGames)
            local playFmt = L["stats_plays_count"] or "%dx"
            for i = 1, n do
                local row = rankedGames[i]
                local gid = row.gameId
                y = self:_Row(newC, y, self:GetGameLabel(gid),
                    string.format(playFmt, row.plays), false, {
                        valueRight = true,
                        onClick = function() Stats:_OpenGame(gid) end,
                    })
            end
        end

        if shown["games.categories"] and #topCats > 0 then
            y = self:_Row(newC, y, L["stats_header_categories"] or "Kategorien", nil, true)
            local playFmt = L["stats_plays_count"] or "%dx"
            for i = 1, #topCats do
                local cat = topCats[i]
                y = self:_Row(newC, y, self:GetCategoryLabel(cat.catId),
                    string.format(playFmt, cat.plays), false, { valueRight = true })
            end
        end
        -- Höchster Score und Kategorien fehlen ohne Partien; sind nur sie gewählt, bliebe die Box leer.
        if y == 4 then self:_Row(newC, y, L["stats_no_games"] or "Noch keine Partien.") end
    end

    -- ── BOX 3: Challenge-Zentrale ─────────────────────────────
    do
        local newC = self._box3Content
        if not newC then return end

        local y = 4
        if shown["challenges.achievements"] then y = AchievementRow(newC, y) end

        if shown["challenges.gotd"] then
            local gotdValue = gotd
                and (gotdLabel .. "  |cff00ff88(" .. (L["stats_gotd_bonus"] or "+25% XP") .. ")|r")
                or "–"
            y = self:_Row(newC, y, L["stats_gotd"] or "Spiel des Tages:", gotdValue, false, {
                valueRight = true,
                onClick = gotd and function() Stats:_OpenGame(gotd) end or nil,
            })
        end

        local function addChallenge(ch)
            if not ch then return end
            local claimed = ch.claimed or ((ch.progress or 0) >= (ch.goal or 1))
            local progText
            local valueColor
            if claimed then
                progText = L["stats_challenge_done"] or "Fertig"
                valueColor = { 0.20, 1.00, 0.45 }
            else
                local cur = math.min(ch.progress or 0, ch.goal or 1)
                progText = cur .. " / " .. (ch.goal or 1)
            end
            local click
            if ch.gameId then
                click = function() Stats:_OpenGame(ch.gameId) end
            end
            local tipTitle, tipText = self:GetChallengeTooltip(ch)
            y = self:_Row(newC, y, self:GetChallengeLabel(ch), progText, false, {
                valueRight = true,
                onClick = click,
                valueColor = valueColor,
                tooltipTitle = tipTitle,
                tooltipText = tipText,
            })
        end

        local function addGroup(header, list)
            y = self:_Row(newC, y, header, nil, true)
            if #list == 0 then y = self:_Row(newC, y, "–") end
            for i = 1, #list do addChallenge(list[i]) end
        end
        if shown["challenges.daily"] then
            addGroup(L["stats_header_daily"] or "Täglich", (CM and CM.GetDailies and CM:GetDailies()) or {})
        end
        if shown["challenges.weekly"] then
            addGroup(L["stats_header_weekly"] or "Wöchentlich", (CM and CM.GetWeekly and CM:GetWeekly()) or {})
        end

        if shown["challenges.done"] then
            self:_Row(newC, y, L["stats_challenges_done"] or "Abgeschlossen:",
                tostring(hist.completedTotal or 0) .. "  ·  |cffffd700"
                .. tostring(hist.goldEarned or 0) .. " Tavern Gold|r")
        end
    end

    -- ── BOX 4: Präsentationsbox, im Standard der Titel-Katalog ─
    local titles = self._DrawShowcase == nil or self:_DrawShowcase()
    if not self._titleCB then
        self:_BuildBox4Chrome()
    else
        UI.SetCheckboxValue(self._titleCB, Profile().titleVisible ~= false)
    end
    if self._titleCB then self._titleCB:SetShown(titles) end
    if titles then self:_RefreshTitleCatalog() end
end

-- ============================================================
-- BOX 4: Checkbox (einmalig) + Titel-Katalog (pro Rebuild)
-- ============================================================
function Stats:_BuildBox4Chrome()
    local c4 = self._box4Content
    if not c4 then return end
    local L = ArcadiaNexus.GetLocaleTable("UI")
    local prof = Profile()

    local cb = UI.CreateCheckbox(c4,
        L["stats_title_visible"] or "Titel in der Kopfzeile des Hubs",
        INDENT, 2)
    UI.SetCheckboxValue(cb, prof.titleVisible ~= false)
    cb:SetScript("OnClick", function(self_cb)
        Stats:_SetHubTitle(UI.GetCheckboxValue(self_cb))
    end)
    self._titleCB = cb
end

--- „Titel in der Kopfzeile des Hubs“, hier und beim Anpassen des Kopfes.
function Stats:_SetHubTitle(on)
    local PS = ArcadiaNexus.ProfileStore
    if PS and PS.SetTitleVisible then
        PS.SetTitleVisible(on)
    end
    if ArcadiaNexus.UI and ArcadiaNexus.UI.UpdateBadge then
        ArcadiaNexus.SafeCall("Stats", ArcadiaNexus.UI.UpdateBadge)
    end
end

--- key = nil: immer der höchste freigeschaltete Titel.
function Stats:_SelectTitle(key)
    local PS = ArcadiaNexus.ProfileStore
    if PS and PS.SetActiveTitle then
        PS.SetActiveTitle(key)
    end
    local vis = Profile().titleVisible ~= false
    if vis and ArcadiaNexus.UI and ArcadiaNexus.UI.UpdateBadge then
        ArcadiaNexus.SafeCall("Stats", ArcadiaNexus.UI.UpdateBadge)
    end
    if self._panel and self._panel:IsShown() then
        ArcadiaNexus.SafeCall("Stats", function() Stats:_Rebuild() end)
    end
end

function Stats:_RefreshTitleCatalog()
    local c4 = self._box4Content
    if not c4 then return end
    local L = ArcadiaNexus.GetLocaleTable("UI")
    local XPM = ArcadiaNexus.XPManager
    local prof = Profile()
    local level = prof.level or 1
    local catalog = self:GetUnlockedTitles()
    local activeKey = prof.activeTitle
    if (not activeKey or activeKey == "") and XPM and XPM.GetTitle then
        activeKey = XPM:GetTitle(level)
    end

    local CHIP_H = 14
    local COL_GAP = 8
    local colW = math.floor((BOX_W - 36) / 2)
    local listTop = 28
    local perCol = math.ceil(#catalog / 2)

    for i = 1, #catalog do
        local entry = catalog[i]
        local active = entry.key == activeKey
        local titleLabel = entry.label
        local label = entry.level .. "  " .. titleLabel
        local unlockHint = string.format(L["stats_title_locked"] or "ab Level %d", entry.level)

        local col = (i <= perCol) and 0 or 1
        local row = (i <= perCol) and (i - 1) or (i - 1 - perCol)
        local x = INDENT + col * (colW + COL_GAP)
        local y = listTop + row * CHIP_H

        local chip = self._rowPool:Acquire({})
        chip:SetParent(c4)
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", c4, "TOPLEFT", x, -y)
        chip:SetSize(colW, CHIP_H)
        chip._isHeader = false
        chip._headerFS:Hide()
        chip._valueFS:Hide()
        chip._labelFS:ClearAllPoints()
        chip._labelFS:SetPoint("LEFT", chip, "LEFT", 0, 0)
        chip._labelFS:SetPoint("RIGHT", chip, "RIGHT", 0, 0)
        chip._labelFS:SetJustifyH("LEFT")
        chip._labelFS:SetWordWrap(false)
        chip._labelFS:SetText(label)
        chip._labelFS:Show()
        chip._labelFS:SetTextColor(unpack(active and Colors().header or Colors().label))
        local key = entry.key
        self:_BindRowClick(chip, function() Stats:_SelectTitle(key) end, titleLabel, unlockHint)
        chip:Show()
    end
end

-- ============================================================
-- REFRESH / SHOW / HIDE (externe API)
-- ============================================================
function Stats:Refresh()
    if self._panel and self._panel:IsShown() then
        ArcadiaNexus.SafeCall("Stats", function() self:_Rebuild() end)
    end
end

function Stats:Show()
    if self._panel then
        self._panel:Show()
        ArcadiaNexus.SafeCall("Stats", function() self:_Rebuild() end)
    end
end

function Stats:Hide()
    if self._panel then self._panel:Hide() end
end

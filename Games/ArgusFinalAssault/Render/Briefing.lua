local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Briefing vor dem Level (Phase 4.4)
    Games/ArgusFinalAssault/Render/Briefing.lua

    GDD §17, O-25: Kapitelbriefing (erstes Level eines Kapitels) und Missionsbriefing je Level, Text DE/EN,
    Missionsziel und Sternkriterien sichtbar. Beim ersten Versuch lässt sich das Briefing nach 1 s mit Feuer/Esc
    (oder dem Knopf) schließen und das Level startet. Bei Wiederholung (save.levels[n] vorhanden) und Einstellung
    skipBriefings startet das Level nach einem Banner von 1 s direkt.

    Das Briefing liegt vor dem Levelstart: Die Engine bleibt IDLE (keine Sitzung, kein runId), Verlassen ist frei.
    Zeitgeber über GameLoop.Animate am Panel (kein C_Timer, kein eigenes OnUpdate).
]]

local A = _G.ArcadiaNexus
local R = A.AFA_Renderer
local GAME_ID = "ARGUSASSAULT"
R.BRIEF_LOCK = 1.0             -- Sekunden bis Feuer/Esc das Briefing schließen (GDD §17)
R.BRIEF_BANNER = 1.0           -- Bannerdauer bei Wiederholung

local function Loc() return A.GetLocaleTable(GAME_ID) end
local function Engine() return A.AFA_Engine end

local function Text(parent, template, point, rel, relPoint, x, y)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormal")
    fs:SetPoint(point, rel, relPoint, x or 0, y or 0)
    return fs
end

function R:_EnsureBriefing()
    if self._brief then return self._brief end
    local UI, L = A.UI, Loc()
    local p = self.Panel(self._canvas, 560, 330)
    p:SetFrameLevel((self._canvas:GetFrameLevel() or 1) + 45)
    local b = { panel = p }
    b.chapter = Text(p, "GameFontNormal", "TOP", p, "TOP", 0, -14)
    b.title = Text(p, "GameFontNormalLarge", "TOP", b.chapter, "BOTTOM", 0, -6)
    b.body = Text(p, "GameFontHighlight", "TOP", b.title, "BOTTOM", 0, -14)
    b.body:SetWidth(510)
    b.mission = Text(p, "GameFontNormal", "BOTTOM", p, "BOTTOM", 0, 92)
    b.mission:SetWidth(510)
    b.stars = Text(p, "GameFontHighlightSmall", "TOP", b.mission, "BOTTOM", 0, -6)
    b.stars:SetWidth(510)
    b.hint = Text(p, "GameFontDisableSmall", "BOTTOM", p, "BOTTOM", 0, 12)
    b.launch = UI.CreateArcadiaButton(p, L.brief_launch, 120, 26)
    b.launch:SetPoint("BOTTOM", p, "BOTTOM", 66, 32)
    b.launch:SetScript("OnClick", function() R:LaunchBriefing() end)
    b.back = UI.CreateArcadiaButton(p, L.brief_map, 120, 26)
    b.back:SetPoint("BOTTOM", p, "BOTTOM", -66, 32)
    b.back:SetScript("OnClick", function() R:CancelBriefing() end)
    self._brief = b
    return b
end

--- Level n des Slots über das Briefing starten (Karte, Weiter, Wiederholen). false = nicht spielbar → Karte.
function R:BeginLevel(slot, n)
    local E, S, L = Engine(), A.AFA_Settings, Loc()
    if E.sim then E:StopGame() end
    local save = S:LoadSlot(slot)
    if not E:LevelPlayable(save, n) then
        if S:ValidateSave(save) then self:ShowMap(slot, n) else self:ShowSlots() end
        return false
    end
    local Pg, D = A.AFA_Progression, A.AFA_Data
    local level = D.Levels[Pg.LevelId(n)]
    local repeatRun = save.levels[n] ~= nil and S:Get("skipBriefings") == true
    local b = self:_EnsureBriefing()
    self:_HideMenus()
    self.state = "BRIEFING"
    self._briefSlot, self._briefLevel, self._briefTime, self._briefBanner = slot, n, 0, repeatRun
    local ch = Pg.Chapter(D.Rules, n)
    b.chapter:SetText(L["chapter_" .. ch] or "")
    self:_SetBriefingEmblem(b, ch)                -- AFA-UI-11 (3.6), gelöst in _CloseBriefing
    b.title:SetText(string.format(L.tip_title, n, L["lv_" .. n] or ""))
    local body = L["brief_lv_" .. n] or ""
    if (n - 1) % D.Rules.levelsPerChapter == 0 and L["brief_ch_" .. ch] then
        body = L["brief_ch_" .. ch] .. (body ~= "" and "\n\n" .. body or "")
    end
    b.body:SetText(repeatRun and L.brief_repeat or body)
    b.mission:SetText(string.format(L.brief_mission, L["ms_" .. n] or ""))
    b.stars:SetText(string.format(L.brief_stars, Pg.StarThreshold(D, level, save.difficulty)))
    b.hint:SetText(repeatRun and "" or L.brief_wait)
    b.launch:SetShown(not repeatRun)
    b.back:SetShown(not repeatRun)
    b.launch:Disable()
    b.panel:Show()
    A.AFA_Input:SetActive(true)                 -- Feuer/Esc schließen das Briefing (R:BriefingKey)
    A.GameLoop.Animate(b.panel, function(dt) return R:_BriefingTick(dt) end)
    self:_RefreshButtons()
    return true
end

--- Takt des Briefings; false beendet die Animation.
function R:_BriefingTick(dt)
    if self.state ~= "BRIEFING" then return false end
    self._briefTime = self._briefTime + (dt > 0.25 and 0.25 or dt)
    if self._briefBanner then
        if self._briefTime >= R.BRIEF_BANNER then self:LaunchBriefing(); return false end
        return true
    end
    if self._briefTime >= R.BRIEF_LOCK then
        local b = self._brief
        b.launch:Enable()
        b.hint:SetText(Loc().brief_hint)
        return false
    end
    return true
end

function R:BriefingReady()
    return self.state == "BRIEFING" and (self._briefBanner or self._briefTime >= R.BRIEF_LOCK)
end

--- Briefing schließen und das Level starten (scheitert der Start, zurück zur Karte).
function R:LaunchBriefing()
    if not self:BriefingReady() then return false end
    local slot, n = self._briefSlot, self._briefLevel
    self:_CloseBriefing()
    local ok = Engine():StartGame({ slot = slot, level = n })
    if not ok then self:ShowMap(slot, n) end
    return ok
end

--- Zurück zur Karte (Knopf, Leiste, Verlassen des Tabs).
function R:CancelBriefing()
    if self.state ~= "BRIEFING" then return false end
    local slot, n = self._briefSlot, self._briefLevel
    self:_CloseBriefing()
    A.AFA_Input:SetActive(false)
    return self:ShowMap(slot, n)
end

function R:_CloseBriefing()
    local b = self._brief
    if b then
        A.GameLoop.StopAnimation(b.panel)
        b.panel:Hide()
        self:_ClearBriefingEmblem(b)
    end
    self._briefSlot, self._briefLevel, self._briefBanner = nil, nil, nil
    if self.state == "BRIEFING" then self.state = "IDLE" end
end

--- Tastatur/Gamepad im Briefing: Feuer und Esc schließen es nach der Sperrzeit; andere Spieltasten werden geschluckt.
--- Rückgabe true = verwendet (nicht an WoW weiterreichen).
function R:BriefingKey(action)
    if self.state == "CREDITS" then return self:CreditsKey(action) end      -- Abspann (9.5) wie das Briefing
    if self.state ~= "BRIEFING" then return false end
    if (action == "FIRE" or action == "PAUSE") and not self._briefBanner then self:LaunchBriefing() end
    return true
end

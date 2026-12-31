local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Briefing vor dem Level (Phase 4.4)
    Games/ArgusFinalAssault/Render/Briefing.lua

    GDD §17, O-25: Kapitelbriefing (erstes Level eines Kapitels) und Missionsbriefing je Level, Text DE/EN,
    Missionsziel und Sternkriterien sichtbar. Beim ersten Versuch lässt sich das Briefing nach 1 s mit Feuer/Esc
    (oder dem Knopf) schließen und das Level startet. Bei Wiederholung (save.levels[n] vorhanden) und Einstellung
    skipBriefings startet das Level nach einem Banner von 1 s direkt.

    Seit dem Remaster (04_EXARCH.md §3) leitet Exarch Haaveth die Besprechung: Fenster wie Spiel und Werft, links sein
    Porträt, rechts sein Text, darunter Mission, Sterne und was im Level neu ist.

    Das Briefing liegt vor dem Levelstart: Die Engine bleibt IDLE (keine Sitzung, kein runId), Verlassen ist frei.
    Zeitgeber über GameLoop.Animate am Panel (kein C_Timer, kein eigenes OnUpdate).
]]

local A = _G.ArcadiaNexus
local R = A.AFA_Renderer
local GAME_ID = "ARGUSASSAULT"
R.BRIEF_LOCK = 1.0             -- Sekunden bis Feuer/Esc das Briefing schließen (GDD §17)
R.BRIEF_TEA = 0.5              -- so kurz nach der Sperre weggedrückt gilt als überhastet (Erfolg AFA_TEA)
R.BRIEF_BANNER = 1.0           -- Bannerdauer bei Wiederholung
R.BRIEF_LINES = 3              -- Sätze bei Wiederholung (brief_again_n, brief_retry_n)

local function Loc() return A.GetLocaleTable(GAME_ID) end
local function Engine() return A.AFA_Engine end

function R:_EnsureBriefing()
    if self._brief then return self._brief end
    local L, B, W, Pl = Loc(), R.CFG.brief, R.CFG.window, R.Plates
    local p = CreateFrame("Frame", nil, self._canvas)
    p:SetSize(W.w, W.h)
    p:SetPoint("CENTER", self._canvas, "CENTER", 0, 0)
    p:SetFrameLevel((self._canvas:GetFrameLevel() or 1) + 45)
    p:EnableMouse(true)
    p:Hide()
    Pl.Art(p, "afa_brief_bg"):SetAllPoints(p)                     -- Tafeln sind eingemalt
    local b = { panel = p }

    local head = Pl.Area(p, B.head)
    b.chapter = Pl.Text(head, "GameFontNormalLarge", "CENTER")
    b.emblem = head:CreateTexture(nil, "ARTWORK")                 -- Kapitelemblem, gesetzt in _SetBriefingEmblem
    b.emblem:SetSize(B.emblem, B.emblem)
    b.emblem:SetPoint("LEFT", head, "LEFT", 4, 0)
    b.emblem:Hide()

    local niche = Pl.Area(p, B.portrait)
    b.exarch = Pl.Art(niche, "afa_exarch", nil, "ARTWORK")
    b.exarch:SetSize(B.exarch[1], B.exarch[2])
    b.exarch:SetPoint("BOTTOM", niche, "BOTTOM", 0, 3)            -- 3: Goldrand der Nische
    b.name = Pl.Text(Pl.Area(p, B.name), "GameFontNormal", "CENTER")
    b.name:SetText(L.exarch_name)

    local text = Pl.Area(p, B.text)
    b.title = Pl.Text(text, "GameFontNormalLarge", "TOPLEFT", 12, -10, B.text[3] - 24)
    b.title:SetJustifyH("LEFT")
    b.body = Pl.Text(text, "GameFontHighlight", "TOPLEFT", 12, -34, B.text[3] - 24)
    b.body:SetJustifyH("LEFT")

    local orders = Pl.Area(p, B.orders)
    local function line(i, label)
        local fs = Pl.Text(orders, "GameFontNormalSmall", "TOPLEFT", 12, -B.lineY[i])
        fs:SetText(label)
        local value = Pl.Text(orders, "GameFontHighlightSmall", "TOPLEFT", B.valueX, -B.lineY[i],
            B.orders[3] - B.valueX - 12)
        value:SetJustifyH("LEFT")
        return value
    end
    b.mission = line(1, L.brief_mission)
    b.stars = line(2, L.brief_stars_label)
    b.news = line(3, L.brief_new)

    b.hint = Pl.Text(p, "GameFontDisableSmall", "BOTTOM", 0, 14)
    b.back = Pl.TextButton(p, L.brief_map, 150, 28, function() R:CancelBriefing() end)
    b.back:SetPoint("TOP", p, "TOP", -80, -B.buttonY)
    b.launch = Pl.TextButton(p, L.brief_launch, 150, 28, function() R:LaunchBriefing() end)
    b.launch:SetPoint("TOP", p, "TOP", 80, -B.buttonY)
    self._brief = b
    return b
end

--- Kurzer Satz des Exarchen statt der Besprechung: nach einem Sieg brief_again_n, sonst brief_retry_n.
local function RepeatLine(info)
    R._briefCount = (R._briefCount or 0) + 1
    local n = R._briefCount % R.BRIEF_LINES + 1
    if (info.clears or 0) > 0 then return Loc()["brief_again_" .. n] end
    return Loc()["brief_retry_" .. n]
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
    self:_ShowWindow(false)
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
    b.body:SetText(string.format(L.exarch_quote, repeatRun and RepeatLine(save.levels[n]) or body))
    b.mission:SetText(L["ms_" .. n] or "")
    b.news:SetText(L["new_lv_" .. n] or "")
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
    local b = self._brief
    if self._briefTime >= R.BRIEF_LOCK and not b.launch:IsEnabled() then
        b.launch:Enable()
        b.hint:SetText(Loc().brief_hint)
    end
    return self._briefTime < R.BRIEF_LOCK + R.BRIEF_TEA
end

function R:BriefingReady()
    return self.state == "BRIEFING" and (self._briefBanner or self._briefTime >= R.BRIEF_LOCK)
end

--- Briefing schließen und das Level starten (scheitert der Start, zurück zur Karte).
function R:LaunchBriefing()
    if not self:BriefingReady() then return false end
    local slot, n = self._briefSlot, self._briefLevel
    local hasty = not self._briefBanner and self._briefTime < R.BRIEF_LOCK + R.BRIEF_TEA
    self:_CloseBriefing()
    local ok = Engine():StartGame({ slot = slot, level = n, hasty = hasty })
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

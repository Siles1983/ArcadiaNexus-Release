local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Abspann nach dem Sieg in Level 20 (Phase 9.5)
    Games/ArgusFinalAssault/Render/Credits.lua

    GDD §7 („Nach Level 20: Abspanntext, Slot bleibt nutzbar“), E-9-7: nach JEDEM Sieg in L20 (Kampagne und Testflug)
    liegt vor dem Ergebnisdialog ein Bildschirm wie das Briefing – Kapitel-V-Hintergrund (ENV-5A, verdunkelt) über dem
    ganzen Feld, Kapitelemblem, Titel und Lore-Abschluss DE/EN. Nach R.CREDITS_LOCK (1 s) schließen ihn Feuer, Esc,
    ein Klick, der Knopf oder das Pad; danach folgt der normale Ergebnisdialog (nach L20 ohne „Weiter“, Rules.levelCount).

    Die Buchung ist zu diesem Zeitpunkt schon geschehen (E:_Finish); der Abspann ändert nichts am Ergebnis und hat kein
    Speicherfeld. Zeitgeber über GameLoop.Animate am Panel. Verlassen (Stopp, Tab zu) räumt ihn über R:_HideMenus ab.
]]

local A = _G.ArcadiaNexus
local R = A.AFA_Renderer
local GAME_ID = "ARGUSASSAULT"
R.CREDITS_LOCK = 1.0          -- Sekunden bis zum Überspringen (wie das Briefing)
R.CREDITS_BG = "afa_bg_c5_far"
R.CREDITS_TILE = 256          -- Kachelgröße des Hintergrunds in px

local function Loc() return A.GetLocaleTable(GAME_ID) end
local function Engine() return A.AFA_Engine end

--- Zeigt dieses Ergebnis den Abspann? Nur ein Sieg im letzten Level der Kampagne.
function R:WantsCredits(res)
    local D = A.AFA_Data
    return res ~= nil and res.result == "win" and res.level == A.AFA_Progression.LevelId(D.Rules.levelCount)
end

function R:_EnsureCredits()
    if self._credits then return self._credits end
    local UI, L = A.UI, Loc()
    local host = self._overlayHost
    local p = CreateFrame("Frame", nil, host)
    p:SetAllPoints(host)
    p:SetFrameLevel((host:GetFrameLevel() or 1) + 40)
    p:EnableMouse(true)
    p:SetScript("OnMouseUp", function() R:SkipCredits() end)
    p:Hide()
    local c = { panel = p }
    c.bg = p:CreateTexture(nil, "BACKGROUND")
    c.bg:SetAllPoints(p)
    c.shade = p:CreateTexture(nil, "BORDER")
    c.shade:SetAllPoints(p)
    c.shade:SetColorTexture(0, 0, 0, 0.55)
    c.chapter = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    c.chapter:SetPoint("TOP", p, "TOP", 0, -78)
    c.title = p:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    c.title:SetPoint("TOP", c.chapter, "BOTTOM", 0, -8)
    c.body = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    c.body:SetPoint("TOP", c.title, "BOTTOM", 0, -22)
    c.body:SetWidth(math.min(520, (self._fw or 560) - 40))
    c.body:SetSpacing(4)
    c.hint = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    c.hint:SetPoint("BOTTOM", p, "BOTTOM", 0, 14)
    c.skip = UI.CreateArcadiaButton(p, L.credits_skip, 120, 26)
    c.skip:SetPoint("BOTTOM", p, "BOTTOM", 0, 36)
    c.skip:SetScript("OnClick", function() R:SkipCredits() end)
    self._credits = c
    return c
end

--- Abspann zum Ergebnis res zeigen (statt sofort den Ergebnisdialog).
function R:ShowCredits(res)
    local L, D = Loc(), A.AFA_Data
    local c = self:_EnsureCredits()
    self.state = "CREDITS"
    self._creditsRes, self._creditsTime = res, 0
    if A.AFA_Sound then A.AFA_Sound:StartMusic(A.AFA_Sound.MUSIC.credits) end    -- E-10-7
    local a = A.AFA_Media.Get(R.CREDITS_BG)
    c.bg:SetTexture(a.path, "REPEAT", "REPEAT")
    if not c.bg:GetTexture() then c.bg:SetTexture(a.path) end
    c.bg:SetTexCoord(0, (self._fw or R.CREDITS_TILE) / R.CREDITS_TILE, 0, (self._fh or R.CREDITS_TILE) / R.CREDITS_TILE)
    local ch = A.AFA_Progression.Chapter(D.Rules, D.Rules.levelCount)
    c.chapter:SetText(L["chapter_" .. ch] or "")
    self:_SetBriefingEmblem(c, ch)                -- AFA-UI-11 wie im Briefing, gelöst in _CloseCredits
    c.title:SetText(L.credits_title)
    c.body:SetText(L.credits_text)
    c.hint:SetText(L.brief_wait)
    c.skip:Disable()
    c.panel:Show()
    A.AFA_Input:SetActive(true)                   -- Feuer/Esc überspringen (R:BriefingKey → R:CreditsKey)
    A.GameLoop.Animate(c.panel, function(dt) return R:_CreditsTick(dt) end)
    self:_RefreshButtons()
    return true
end

--- Takt des Abspanns; false beendet die Animation.
function R:_CreditsTick(dt)
    if self.state ~= "CREDITS" then return false end
    self._creditsTime = self._creditsTime + (dt > 0.25 and 0.25 or dt)
    if self._creditsTime >= R.CREDITS_LOCK then
        local c = self._credits
        c.skip:Enable()
        c.hint:SetText(Loc().credits_hint)
        return false
    end
    return true
end

function R:CreditsReady()
    return self.state == "CREDITS" and self._creditsTime >= R.CREDITS_LOCK
end

--- Abspann schließen und den Ergebnisdialog zeigen (nur, wenn das Ergebnis noch aktuell ist).
function R:SkipCredits()
    if not self:CreditsReady() then return false end
    local res = self._creditsRes
    self:_CloseCredits()
    local E = Engine()
    if E.lastResult == res and E.state == "RESULT" then self:_ShowResult(res) end
    return true
end

function R:_CloseCredits()
    local c = self._credits
    if c then
        A.GameLoop.StopAnimation(c.panel)
        c.panel:Hide()
        c.bg:SetTexture(nil)                      -- Datei lösen (Assetvertrag §7)
        self:_ClearBriefingEmblem(c)
    end
    if self._creditsRes and A.AFA_Sound then A.AFA_Sound:StopMusic() end
    self._creditsRes = nil
    if self.state == "CREDITS" then self.state = "RESULT" end
end

--- Tastatur/Pad im Abspann: Feuer und Esc überspringen nach der Sperrzeit; alle Spieltasten werden geschluckt.
function R:CreditsKey(action)
    if self.state ~= "CREDITS" then return false end
    if action == "FIRE" or action == "PAUSE" then self:SkipCredits() end
    return true
end

local ArcadiaNexus = _G.ArcadiaNexus
-- ArcadiaNexus – Games/GallywixSlots/Host.lua
-- Gallywix neben dem Automaten (10_Ueberarbeitung.md §5): gemalte Figur mit vier Stimmungen (lauert, jubelt, tobt,
-- lacht), Sprechblase und Kommentarwahl. Reine Darstellung: liest keine Zufallsinformation, ruft die Engine nie.
-- Atmen, Hüpfer und Dauer der Stimmung rechnet Host:_Step; den Takt gibt der Renderer (opts animate), hier läuft
-- keine eigene Schleife. „Weniger Bewegung“ lässt nur die Stimmung wechseln.
-- Kommentare kommen aus Pools je Ereignis (Texte gx_<ereignis>_<n> in Language.lua), Auswahl per math.random
-- (kosmetisch), Abklingzeit 4 s; wichtige Ereignisse (Ausfall, Jackpot, Pleite) gehen immer durch.

local Host = {}
ArcadiaNexus.GWS_Host = Host
Host.__index = Host

--- Ereignisse und Anzahl der Varianten je Pool (Texte in Language.lua, DE und EN).
Host.POOLS = {
    pull = 4, preview_low = 4, preview_high = 4, strike_ok_1 = 4, strike_ok_2 = 4, strike_ok_3 = 4, bust = 4,
    secure_small = 4, secure_big = 4, jackpot = 4, jackpot_lost = 4, dyn = 4, vault = 4, free = 4, bankrupt = 4,
    idle = 4,
}
Host.PRIORITY = { bust = true, jackpot = true, bankrupt = true }
Host.COOLDOWN = 4

--- parent = Ebene der Figur in der Szene; cfg = R.CFG; loc() = Locale-Tabelle; S = GWS_Settings;
--- animate(frame, fn) ruft fn(dt) je Bild, bis fn false liefert; ohne fn endet die Bewegung.
function Host.New(parent, cfg, loc, S, animate)
    local self = setmetatable({ cfg = cfg, loc = loc, S = S, animate = animate, last = {}, lastAt = -100, mood = "idle", t = 0 }, Host)
    self.parent = parent
    self.bubble = parent:CreateTexture(nil, "ARTWORK")
    self.bubble:SetTexture(cfg.media.bubble)
    self.text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.text:SetTextColor(0.25, 0.16, 0.06)
    self:_SetBubble(nil)

    local figure = CreateFrame("Frame", nil, parent)
    figure.art = figure:CreateTexture(nil, "ARTWORK")
    figure.art:SetAllPoints(figure)
    figure:Hide()
    self.figure = figure
    self:_Face("idle")
    self:ApplyLayout()
    return self
end

--- Lage von Sprechblase und Figur aus dem CFG (beim Aufbau und aus dem Dev-Layout-Editor).
function Host:ApplyLayout()
    local cfg, parent, b = self.cfg, self.parent, self.cfg.bubble
    self.bubble:SetSize(b[3], b[4])
    self.bubble:SetPoint("TOPLEFT", parent, "TOPLEFT", b[1], -b[2])
    local bt = cfg.bubble_text
    self.text:SetPoint("CENTER", parent, "TOPLEFT", bt[1] + bt[3] / 2, -(bt[2] + bt[4] / 2))
    self.text:SetWidth(bt[3])
    self:_Pose(0, 0)
end

--- Figur auf ihren Sohlen: breath = Anteil, um den sie höher und schmaler wird, hop = Höhe über der Kiste.
function Host:_Pose(breath, hop)
    local h = self.cfg.host
    self.figure:SetSize(h[3] * (1 - breath * 0.5), h[4] * (1 + breath))
    self.figure:SetPoint("BOTTOM", self.parent, "TOPLEFT", h[1] + h[3] / 2, -(h[2] + h[4]) + hop)
end

function Host:_SetBubble(msg)
    local on = msg ~= nil and self.S:Get("gallywixComments")
    self.bubble:SetShown(on and true or false)
    self.text:SetShown(on and true or false)
    self.text:SetText(on and msg or "")
end

function Host:_Face(mood)
    if mood ~= self.mood then self.hop = 0 end
    self.mood = mood
    self.figure.art:SetTexture(self.cfg.media["host_" .. mood])
end

--- Ein Bild der Figur; false = Ruhe (nur bei „Weniger Bewegung“).
function Host:_Step(dt)
    local c, still = self.cfg, self.S:Get("reducedMotion")
    if self.left then
        self.left = self.left - dt
        if self.left <= 0 then self:Mood(self.after) end
    end
    if still then
        self:_Pose(0, 0)
        return self.left ~= nil
    end
    self.t = self.t + dt
    local lift = 0
    if self.hop then
        self.hop = self.hop + dt / c.host_hop_time
        if self.hop >= 1 then self.hop = self.dancing and self.hop % 1 or nil end
        lift = self.hop and math.sin(self.hop * math.pi) * c.host_hop or 0
    end
    self:_Pose(c.host_breath * math.sin(self.t / c.host_breath_time * 2 * math.pi), lift)
end

function Host:_Run()
    if not self.figure:IsShown() then return end
    self.animate(self.figure, function(dt) return self:_Step(dt) end)
end

--- Sichtbar machen (Konto offen); die Figur nur mit der Einstellung „Gallywix anzeigen“ (Schlüssel showModel).
function Host:Show()
    self.visible = true
    self.figure:SetShown(self.S:Get("showModel") and true or false)
    self:_Run()
end

function Host:Hide()
    self.visible, self.dancing = false, false
    self:Mood(nil)
    self.hop = nil
    self.animate(self.figure, nil)
    self:_Pose(0, 0)
    self.figure:Hide()
    self:_SetBubble(nil)
end

--- Einstellungen geändert (showModel, gallywixComments, reducedMotion).
function Host:Refresh()
    if self.visible then self:Show() end
    if not self.S:Get("gallywixComments") then self:_SetBubble(nil) end
end

--- Stimmung: "cheer" | "laugh" | "rage", nil = lauert. Sie hält kurz an; „after“ folgt darauf (sonst lauert er wieder).
function Host:Mood(kind, after)
    if self.dancing and kind ~= "cheer" then self.dancing = false end
    self:_Face(kind or "idle")
    self.after = after
    self.left = kind and (after and self.cfg.host_rage_time or self.cfg.host_mood_time) or nil
    self:_Run()
end

--- Jackpot: hüpft jubelnd, bis es abgeschaltet wird.
function Host:Dance(on)
    self.dancing = on == true
    if not on then return self:Mood(nil) end
    self:_Face("cheer")
    self.hop, self.left, self.after = 0, nil, nil
    self:_Run()
end

--- Lachen als Ton (vorhandene Client-Datei, Muster Wheel of Fortune); nur mit soundEnabled.
function Host:Laugh()
    if not self.S:Get("soundEnabled") or not PlaySoundFile then return false end
    local ok, played = pcall(PlaySoundFile, self.cfg.host_laugh_file, "SFX")
    return ok and played and true or false
end

--- Kommentar zum Ereignis; Rückgabe: Text oder nil (Abklingzeit, ausgeschaltet, unbekannt).
function Host:Say(event, force)
    local n = Host.POOLS[event]
    if not self.S:Get("gallywixComments") then
        self:_SetBubble(nil)
        return nil
    end
    if not n then return nil end
    local now = GetTime()
    if not force and not Host.PRIORITY[event] and now - self.lastAt < Host.COOLDOWN then return nil end
    local i = math.random(1, n)
    if n > 1 and i == self.last[event] then i = i % n + 1 end
    self.last[event], self.lastAt = i, now
    local msg = self.loc()["gx_" .. event .. "_" .. i]
    self:_SetBubble(msg)
    return msg
end

--- Für Tests und das Dev-Addon.
function Host:State()
    return { mood = self.mood, dancing = self.dancing == true, shown = self.figure:IsShown() == true,
        text = self.text:IsShown() and self.text:GetText() or nil }
end

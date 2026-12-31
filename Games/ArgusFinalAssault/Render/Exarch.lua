local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Funk des Exarchen (Remaster, 04_EXARCH.md §4)
    Games/ArgusFinalAssault/Render/Exarch.lua

    Haaveth sitzt klein in der linken Spalte und spricht im Level. Drei Arten, nie zwei zugleich:
        Warnung    rotes Band im Feld mit Name und Satz (Bosse, Vorhut, Kommandantenduell; CFG.radio.warnings)
        Ansage     Einblendung der Zeitachse wie bisher (self._banner); während einer Warnung wartet sie auf deren Ende
        Bemerkung  kurzer Satz unter dem Kopfband (Hülle fast leer, Boss besiegt, Nachschub abgeräumt, Mission verfehlt);
                   nur mit der Einstellung exarchRemarks, höchstens alle remarkGap s, wird nie nachgeholt
    Reine Anzeige: liest die Simulation, ändert sie nie.
]]

local A = ArcadiaNexus
local R = A.AFA_Renderer

local function Loc() return A.GetLocaleTable("ARGUSASSAULT") end
local function Now() return GetTime and GetTime() or 0 end

--- Porträt, Warnband und Schriften anlegen (einmal, aus _CreateHud).
function R:_CreateExarch(hud, left, field)
    local C, Pl = R.CFG.radio, R.Plates
    local face = Pl.Board(left, C.portrait, "calm", 2)
    local tex = face:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", face, "TOPLEFT", 3, -3)
    tex:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", -3, 3)
    face:Hide()

    local w = R.CFG.window.field[3]
    local band = CreateFrame("Frame", nil, hud)
    band:SetSize(w, C.band[2])
    band:SetPoint("TOP", field, "TOP", 0, -C.band[1])
    Pl.Plate(band, "warning", 2)
    local title = Pl.Text(band, "GameFontNormalLarge", "TOP", 0, -8)
    local text = Pl.Text(band, "GameFontHighlight", "TOP", 0, -28, w - 20)
    band:Hide()

    local banner = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    banner:SetPoint("TOP", field, "TOP", 0, C.hintY)
    banner:SetWidth(w - 20)
    banner:SetAlpha(0)
    self._banner = banner
    local remark = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    remark:SetPoint("TOP", field, "TOP", 0, C.remarkY)
    remark:SetWidth(w - 20)
    remark:SetAlpha(0)
    self._exarch = { face = face, tex = tex, band = band, title = title, text = text, remark = remark }
    self:_RadioReset()
end

--- Neuer Versuch: alles still, nichts gemerkt.
function R:_RadioReset()
    self._bannerUntil = 0
    local ex = self._exarch
    if not ex then return end
    ex.warnUntil, ex.remarkUntil, ex.nextRemark, ex.proudUntil, ex.talkUntil = 0, 0, 0, 0, 0
    ex.pending, ex.lowSaid, ex.missionSaid, ex.beaten, ex.bossFight = nil, false, false, 0, false
    ex.lineAt = ex.lineAt or {}                                   -- letzter Satz je Anlass, läuft über Versuche weiter
    ex.band:Hide()
end

--- Porträt zeigen bzw. samt Datei lösen (mit den Anzeigen, _HudEnter/_HudLeave).
function R:_RadioShow(on)
    local ex = self._exarch
    if not ex then return end
    ex.tex:SetTexture(on and A.AFA_Media.Get(R.CFG.radio.faces).path or nil)
    ex.shown = nil                                                -- Ausschnitt neu setzen (_DrawRadio)
    if on then
        ex.face:Show()
    else
        ex.face:Hide()
        ex.band:Hide()
        ex.remark:SetAlpha(0)
    end
end

function R:RadioWarning(name, text)
    local ex, now = self._exarch, Now()
    ex.title:SetText(string.format(Loc().radio_warning, name))
    ex.text:SetText(string.format(Loc().exarch_quote, text))
    ex.warnUntil = now + R.CFG.radio.warnTime
    ex.talkUntil = ex.warnUntil
    ex.remarkUntil, self._bannerUntil = 0, 0
    ex.band:Show()
    A.AFA_Sound:Play("alarm")
end

--- Ansage. speaks = false: Titel und Hinweise des Spiels, der Exarch schweigt dazu. quiet = ohne Funkklick.
function R:RadioHint(text, speaks, time, quiet)
    local ex, now = self._exarch, Now()
    if ex and ex.warnUntil > now then
        ex.pending = { text = text, speaks = speaks, time = time }
        return
    end
    self._banner:SetText(text)
    self._bannerUntil = now + (time or R.CFG.radio.hintTime)
    if ex then
        ex.remarkUntil = 0
        if speaks then ex.talkUntil = self._bannerUntil end
    end
    if speaks and not quiet then A.AFA_Sound:Play("radio") end
end

--- Bemerkung zu einem Anlass (hull, boss, reserve, mission). true, wenn sie gezeigt wird.
function R:RadioRemark(kind)
    local ex, C, now = self._exarch, R.CFG.radio, Now()
    if not ex or not A.AFA_Settings:Get("exarchRemarks") then return false end
    if now < ex.nextRemark or ex.warnUntil > now or (self._bannerUntil or 0) > now then return false end
    local n = (ex.lineAt[kind] or 0) % C.lines[kind] + 1
    ex.lineAt[kind] = n
    ex.remark:SetText(string.format(Loc().exarch_quote, Loc()["rm_" .. kind .. "_" .. n]))
    ex.remarkUntil, ex.nextRemark = now + C.remarkTime, now + C.remarkGap
    ex.talkUntil = ex.remarkUntil
    A.AFA_Sound:Play("radio")
    return true
end

--- Ereignisse der Simulation (aus R:OnSimEvent).
function R:_RadioEvent(st, code, a)
    if not self._banner then return end
    local EV, ex = A.AFA_Sim.EV, self._exarch
    if code == EV.BANNER then
        local ev = st and st.level.timeline[a]
        local text = ev and ev.key and Loc()[ev.key]
        if not text then return end
        local name = ex and R.CFG.radio.warnings[ev.key]
        if name then return self:RadioWarning(Loc()[name], text) end
        self:RadioHint(text, not (ev.key:find("^lv_") or ev.key:find("_title$")))
    elseif code == EV.RESERVE and a == 1 then                     -- nur die erste Gruppe je Pause, nie über einer Ansage
        if (self._bannerUntil or 0) <= Now() and not (ex and ex.warnUntil > Now()) then
            self:RadioHint(Loc().afa_reserve, true, 1.5, true)       -- hier klingt das Horn (AFA_Sound)
        end
    elseif ex and code == EV.BOSS_START then
        ex.bossFight = st ~= nil and st.boss ~= nil and st.boss.kind == "boss"
    elseif ex and code == EV.BOSS_DOWN and ex.bossFight then
        ex.bossFight = false
        ex.proudUntil = Now() + R.CFG.radio.proudTime
        self:RadioRemark("boss")
    end
end

--- Anlässe ohne eigenes Ereignis. Jeder zählt einmal, auch wenn die Bemerkung gerade nicht passt.
local function Watch(ex, st)
    local p, C, rv = st.player, R.CFG.radio, st.reserve
    local low = not p.dead and p.hull <= C.lowHull and p.hullMax > C.lowHull
    if low and not ex.lowSaid then R:RadioRemark("hull") end
    ex.lowSaid = low
    if st.missionBroken and not ex.missionSaid then
        ex.missionSaid = true
        R:RadioRemark("mission")
    end
    local beaten = rv and rv.beaten or 0
    if beaten > ex.beaten then R:RadioRemark("reserve") end
    ex.beaten = beaten
    return low
end

--- Je Bild: Ein- und Ausblenden, Stimmung des Porträts.
function R:_DrawRadio(st)
    local ex, C, now = self._exarch, R.CFG.radio, Now()
    if ex then
        local low = Watch(ex, st)
        if ex.warnUntil <= now then
            ex.band:Hide()
            local wait = ex.pending
            ex.pending = nil
            if wait then self:RadioHint(wait.text, wait.speaks, wait.time) end
        end
        local r = ex.remarkUntil - now
        ex.remark:SetAlpha(r > 0 and math.min(1, 2 * r) or 0)
        local mood = "calm"
        if ex.warnUntil > now then mood = "stern"
        elseif ex.proudUntil > now then mood = "proud"
        elseif low then mood = "worried" end
        ex.mood = mood
        if ex.shown ~= mood then
            ex.shown = mood
            local c = A.AFA_Media.Cell(R.CFG.radio.faces, mood)
            ex.tex:SetTexCoord(c[1], c[2], c[3], c[4])
        end
        -- Solange er spricht, blinkt sein Rahmen
        if ex.talkUntil > now and math.floor(now * 2 * C.blink) % 2 == 0 then mood = "chosen" end
        if ex.face.look ~= mood then ex.face:SetLook(mood) end
    end
    local b = (self._bannerUntil or 0) - now
    self._banner:SetAlpha(b > 0 and math.min(1, b) or 0)
end

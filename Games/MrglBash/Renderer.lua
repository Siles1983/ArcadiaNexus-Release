-- ArcadiaNexus – Games/MrglBash/Renderer.lua
-- Darstellung von Mrgl-Bash: Spielfeld mit 8 Höhlen (Clipping am Höhlenrand), Murloc-Animation, Hitboxen,
-- Feedback (Combo, FAIL, Punkte), Anzeigen im Rahmen (Zeit, Combo, Punkte, Murloc-Flut), Countdown, Steuerleiste und Ergebnis.
-- Keine Spielregeln hier; alle Maße und Zeiten aus MBH_Config, der Zustand der Murlocs aus Logic.lua.

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.MBH_Renderer = {}
local R = ArcadiaNexus.MBH_Renderer
local CFG = ArcadiaNexus.MBH_Config
local GAME_ID = "MRGLBASH"   -- = CFG.GAME_ID; als Literal, weil die Registry-Tests die ID im Renderer lesen
local GL = ArcadiaNexus.GameLoop

R.state = "IDLE"
R._holes = {}

local FONT = "Fonts\\FRIZQT__.TTF"
local GOLD = { 1, 0.82, 0.2 }

local function L() return ArcadiaNexus.GetLocaleTable(GAME_ID) end
local function E() return ArcadiaNexus.MBH_Engine end
local function S() return ArcadiaNexus.MBH_Settings end

local function BigText(parent, size, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT, size, "THICKOUTLINE")
    fs:SetTextColor(r, g, b)
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(2, -2)
    return fs
end

-- ============================================================
-- Init
-- ============================================================
function R:Init()
    self:_CreateMainFrame()
    if not self.frame then return end
    self:_CreateField()
    self:_CreateHoles()
    self:_CreateFeedback()
    self:_CreateHUD()
    self:_CreateControls()
    self:ApplyLayout()
    self:EnterIdleState()
end

function R:_CreateMainFrame()
    if self.frame then return end
    local UI = ArcadiaNexus.UI
    local gamesPanel = UI.Hub and UI.Hub.GetGamesPanel and UI.Hub.GetGamesPanel()
    if not gamesPanel then return end
    local viewport = UI.CreateGameViewport(gamesPanel, {
        outerName = "ArcadiaNexus_MBH_Container",
        designW = CFG.layout.design_w,
        designH = CFG.layout.design_h,
    })
    local f = viewport.outer
    f:Hide()
    self.frame, self._canvas = f, viewport.canvas
    ArcadiaNexus._mbhContainer = f
    f:SetScript("OnHide", function()
        -- Fenster zu = Abbruch ohne Wertung (GDD 7).
        ArcadiaNexus.GameSession:HandleRendererHide(GAME_ID, E(), function(eng)
            if eng._round then R:StopGame() end
        end)
    end)
end

function R:_CreateField()
    local canvas = self._canvas
    local ff = CreateFrame("Frame", nil, canvas)
    ff:EnableMouse(true)
    ff:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then R:_OnFieldMouseDown() end
    end)
    self._fieldFrame = ff

    local bg = ff:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetTexture(CFG.media.bg)
    self._bgTex = bg

    local border = CreateFrame("Frame", nil, canvas)
    border:SetFrameLevel(ff:GetFrameLevel() + 30)
    local btex = border:CreateTexture(nil, "OVERLAY", nil, 1)
    btex:SetTexture(CFG.media.border)
    btex:SetAllPoints(border)
    self._borderFrame = border

    self._logoTex = ArcadiaNexus.UI.CreateGameLogo(ff, CFG.media.logo,
        { w = CFG.layout.logo_w, h = CFG.layout.logo_h, x = CFG.layout.logo_ofs_x, y = CFG.layout.logo_ofs_y })

    -- Countdown und große Hinweise liegen über den Höhlen, unter dem Rahmen.
    local top = CreateFrame("Frame", nil, ff)
    top:SetAllPoints(ff)
    top:SetFrameLevel(ff:GetFrameLevel() + 20)
    self._overlay = top
    local cd = BigText(top, CFG.layout.countdown_size, 1, 0.85, 0.1)
    cd:SetPoint("CENTER", top, "CENTER", 0, 0)
    cd:Hide()
    self._countdownFS = cd
end

-- ============================================================
-- Höhlen: je Höhle ein Clip-Rahmen, dessen Unterkante der Höhlenrand ist. Das Sprite steckt in einem Kind-Rahmen
-- und wird zum Auftauchen nach oben geschoben (GDD 9: Bewegung mit Clipping, keine Sprite-Frames).
-- Spätere Höhlen (weiter vorn) liegen über früheren.
-- ============================================================
function R:_CreateHoles()
    local ff = self._fieldFrame
    for i = 1, #CFG.holes do
        local clip = CreateFrame("Frame", nil, ff)
        clip:SetClipsChildren(true)
        clip:SetFrameLevel(ff:GetFrameLevel() + 2 + i)
        local holder = CreateFrame("Frame", nil, clip)
        -- Finley: goldener Leuchtrand als Farbüberlagerung (kein Glow-Asset, GDD 4.3/9).
        local glow = holder:CreateTexture(nil, "BACKGROUND")
        glow:SetBlendMode("ADD")
        glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
        glow:Hide()
        local tex = holder:CreateTexture(nil, "ARTWORK")
        tex:SetAllPoints(holder)
        holder:Hide()
        -- Punkte-Popup über den Murlocs; eigener Animationsträger je Höhle, damit Popups parallel laufen.
        local popup = BigText(self._overlay, 16, 1, 1, 1)
        popup:Hide()
        local anim = CreateFrame("Frame", nil, self._overlay)
        self._holes[i] = { index = i, clip = clip, holder = holder, tex = tex, glow = glow, popup = popup, anim = anim }
    end
end

--- Höhe im Gemälde (Anteil) → Pixel von der Oberkante der Öffnung; oben ist das Gemälde beschnitten.
local function ArtY(y) return y * CFG.layout.art_h - CFG.layout.art_top end

--- Mitte, Randlinie (von oben) und Breite der Höhle in Pixeln des Spielfelds.
local function HoleGeometry(i, fw)
    local h = CFG.holes[i]
    return h.x * fw, ArtY(h.y + (h.rim or 0)), h.w * fw
end

--- Rechteck der Höhlenöffnung in Pixeln des Spielfelds (Klickfläche FindHole, Layout-Editor).
function R:HoleRect(i)
    local h, fw = CFG.holes[i], self._fieldFrame:GetWidth()
    local cx, cy, rx, ry = h.x * fw, ArtY(h.y), h.w / 2 * fw, h.w / 4 * CFG.layout.art_h
    return cx - rx, cy - ry, cx + rx, cy + ry
end

local function SpriteSize(i, kind, fw)
    return CFG.holes[i].w * fw * CFG.sprites[kind].size
end

--- Hebt das Sprite in Höhle i auf `rise` (0 = ganz unten, 1 = ganz aufgetaucht).
function R:_PlaceSprite(hole, rise)
    local sp = CFG.sprites[hole.kind]
    local size = hole.size
    hole.rise = rise
    hole.holder:ClearAllPoints()
    hole.holder:SetPoint("BOTTOM", hole.clip, "BOTTOM", 0, -sp.sink * size - (1 - rise) * size)
end

--- Zeigt ein Sprite in Höhle i (ohne Murloc der Logik: Vorschau, z. B. für den Layout-Editor).
function R:SetHoleSprite(i, kind, rise)
    local hole = self._holes[i]
    if not hole then return end
    if not kind then
        hole.holder:Hide(); hole.glow:Hide(); hole.kind, hole.m = nil, nil
        return
    end
    local size = SpriteSize(i, kind, self._fieldFrame:GetWidth())
    hole.kind, hole.size = kind, size
    hole.tex:SetTexture(CFG.sprites[kind].tex)
    hole.holder:SetSize(size, size)
    hole.holder:SetAlpha(1)
    local glow = kind == "finley"
    hole.glow:SetShown(glow)
    if glow then
        hole.glow:SetTexture(CFG.sprites[kind].tex)
        hole.glow:ClearAllPoints()
        hole.glow:SetPoint("CENTER", hole.holder, "CENTER", 0, 0)
        hole.glow:SetSize(size * 1.12, size * 1.12)
    end
    self:_PlaceSprite(hole, rise or 1)
    hole.holder:Show()
end

function R:_LayoutHoles()
    local fw = self._fieldFrame:GetWidth()
    local maxSize = 0
    for _, sp in pairs(CFG.sprites) do if sp.size > maxSize then maxSize = sp.size end end
    for i, hole in ipairs(self._holes) do
        local cx, rimY, holeW = HoleGeometry(i, fw)
        hole.clip:SetSize(holeW * maxSize * 1.3, holeW * maxSize)
        hole.clip:ClearAllPoints()
        hole.clip:SetPoint("BOTTOM", self._fieldFrame, "TOPLEFT", cx, -rimY)
        hole.popup:ClearAllPoints()
        hole.popup:SetPoint("BOTTOM", self._fieldFrame, "TOPLEFT", cx, -rimY + holeW * 0.9)
        if hole.kind then self:SetHoleSprite(i, hole.kind, hole.rise or 1) end
    end
end

-- ============================================================
-- Murlocs der Logik: auftauchen (riseTime), stehen, zurückziehen (retreatTime), Treffer-Reaktion (hitReactTime).
-- Die Lage ergibt sich in jedem Frame aus den Zeiten des Murlocs (Engine ruft Frame()).
-- ============================================================
function R:OnSpawn(m)
    self:SetHoleSprite(m.hole, m.kind, 0)
    self._holes[m.hole].m = m
end

function R:OnGone(m)
    local hole = self._holes[m.hole]
    if hole and hole.m == m then self:SetHoleSprite(m.hole, nil) end
end

--- Anteil des Auftauchens zum Zeitpunkt `now` (rein aus den Zeiten des Murlocs).
function R.RiseAt(m, now)
    local rules = CFG.rules
    if m.hitAt then return 1 end
    local t = now - m.spawnAt
    if t < rules.riseTime then return math.max(0, t / rules.riseTime) end
    if now < m.visibleUntil then return 1 end
    local p = (now - m.visibleUntil) / rules.retreatTime
    return math.max(0, 1 - p)
end

function R:Frame(round, now)
    for _, hole in ipairs(self._holes) do
        local m = hole.m
        if m then
            self:_PlaceSprite(hole, R.RiseAt(m, now))
            if m.hitAt then
                -- R-17: kurzes Zusammenzucken und Ausblenden
                local p = math.min(1, (now - m.hitAt) / CFG.rules.hitReactTime)
                hole.holder:SetAlpha(1 - p)
                hole.holder:SetSize(hole.size * (1 - 0.12 * p), hole.size * (1 - 0.2 * p))
            elseif m.kind == "finley" then
                hole.glow:SetAlpha(0.55 + 0.35 * math.sin(now * 8))
            end
        end
    end
    self:UpdateHUD(round)
end

-- ============================================================
-- Klicks: Punkt im Spielfeld → (Höhle, Hitbox getroffen?) oder nil (außerhalb aller Höhlen, GDD 2).
-- Zuerst die Sprites der Murlocs (vorne zuerst), dann die Höhlenöffnungen.
-- ============================================================
local function CursorInFrame(frame)
    local x, y = GetCursorPosition()
    local s = frame:GetEffectiveScale()
    local left, top, w, h = frame:GetLeft(), frame:GetTop(), frame:GetWidth(), frame:GetHeight()
    if not left or not top or w <= 0 or h <= 0 then return nil end
    return (x / s - left) / w, (top - y / s) / h
end

--- Rechteck (Pixel im Spielfeld, oben links = 0/0) eines Bereichs im Sprite (0..1) bei aktuellem Auftauchen,
--- abgeschnitten an der Höhlenkante (nur der sichtbare Teil oberhalb des Rands zählt, R-18).
function R:SpriteRect(i, area)
    local hole = self._holes[i]
    local cx, rimY = HoleGeometry(i, self._fieldFrame:GetWidth())
    local sp, size = CFG.sprites[hole.kind], hole.size
    local bottom = rimY + sp.sink * size + (1 - (hole.rise or 1)) * size
    local top, left = bottom - size, cx - size / 2
    local x1, y1 = left + area[1] * size, top + area[2] * size
    local x2, y2 = left + area[3] * size, math.min(top + area[4] * size, rimY)
    return x1, y1, x2, y2
end

function R:HitTest(u, v)
    if not u then return nil end
    local fw, fh = self._fieldFrame:GetWidth(), self._fieldFrame:GetHeight()
    local px, py = u * fw, v * fh
    local FULL = { 0, 0, 1, 1 }
    for i = #self._holes, 1, -1 do
        local hole = self._holes[i]
        if hole.m and not hole.m.hitAt then
            local x1, y1, x2, y2 = self:SpriteRect(i, CFG.sprites[hole.kind].hit)
            if px >= x1 and px <= x2 and py >= y1 and py <= y2 then return i, true end
        end
    end
    for i = #self._holes, 1, -1 do
        local hole = self._holes[i]
        if hole.m and not hole.m.hitAt then
            local x1, y1, x2, y2 = self:SpriteRect(i, FULL)
            if px >= x1 and px <= x2 and py >= y1 and py <= y2 then return i, false end
        end
    end
    return self:FindHole(u, v), false
end

--- Höhlenöffnung: Ellipse im Rechteck HoleRect.
function R:FindHole(u, v)
    if not u then return nil end
    local px, py = u * self._fieldFrame:GetWidth(), v * self._fieldFrame:GetHeight()
    for i = #CFG.holes, 1, -1 do
        local x1, y1, x2, y2 = self:HoleRect(i)
        local dx, dy = (2 * px - x1 - x2) / (x2 - x1), (2 * py - y1 - y2) / (y2 - y1)
        if dx * dx + dy * dy <= 1 then return i end
    end
    return nil
end

function R:_OnFieldMouseDown()
    local eng = E()
    if self.state == "PLAYING" and eng and eng.state == "PLAYING" then
        eng:OnFieldClick(self:HitTest(CursorInFrame(self._fieldFrame)))
    end
end

-- ============================================================
-- Feedback (GDD 8): Combo-Text, FAIL mit Aufblitzen und Wackeln, Punkte-Popups; der Beginn der Murloc-Flut steht in der Kopfzeile
-- Kein kursiver WoW-Font vorhanden: fett mit dickem schwarzem Rand.
-- ============================================================
function R:_CreateFeedback()
    local top, fb = self._overlay, CFG.feedback
    local function holder(y)
        local f = CreateFrame("Frame", nil, top)
        f:SetSize(1, 1)
        f:SetPoint("CENTER", top, "CENTER", 0, y)
        f:Hide()
        return f
    end
    self._comboFrame = holder(110)
    self._comboFS = BigText(self._comboFrame, 30, 1, 0.9, 0.1)
    self._comboFS:SetPoint("CENTER", self._comboFrame, "CENTER", 0, 0)
    self._failFrame = holder(60)
    self._failFS = BigText(self._failFrame, 34, 1, 0.15, 0.1)
    self._failFS:SetPoint("CENTER", self._failFrame, "CENTER", 0, 0)
    self._failFS:SetText(L().fail_text)
    local flash = top:CreateTexture(nil, "BACKGROUND")
    flash:SetAllPoints(top)
    flash:SetColorTexture(1, 0, 0, 1)
    flash:SetAlpha(0)
    flash:Hide()
    self._flashTex = flash
    self._fb = fb
end

--- Scale-Punch 1,0 → 1,4 → 1,0, halten, ausblenden (Combo-Text, Murloc-Flut).
local function Punch(frame, hold, fade)
    local fb, t = CFG.feedback, 0
    frame:SetAlpha(1)
    frame:SetScale(1)
    frame:Show()
    GL.Animate(frame, function(dt)
        t = t + dt
        local p = fb.comboPunchTime
        if t < p then
            local k = t / p
            frame:SetScale(1 + (fb.comboPunchScale - 1) * (k < 0.5 and k * 2 or (1 - k) * 2))
        else
            frame:SetScale(1)
        end
        if t >= p + hold then frame:SetAlpha(math.max(0, 1 - (t - p - hold) / fade)) end
        if t >= p + hold + fade then frame:Hide(); return false end
    end)
end

function R:ShowCombo(combo)
    self._comboFS:SetText(string.format(L().combo_text, combo))
    Punch(self._comboFrame, CFG.feedback.comboHold, CFG.feedback.comboFade)
end

function R:ShowFail()
    local fb, t, frame, flash = CFG.feedback, 0, self._failFrame, self._flashTex
    GL.StopAnimation(self._comboFrame)
    self._comboFrame:Hide()                                            -- Combo ist weg
    frame:SetAlpha(1)
    frame:Show()
    flash:Show()
    GL.Animate(frame, function(dt)
        t = t + dt
        local shake = t < fb.failShakeTime and fb.failShakePx * math.sin(t * 90) or 0
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", R._overlay, "CENTER", shake, 60)
        flash:SetAlpha(t < fb.failShakeTime and 0.35 * (1 - t / fb.failShakeTime) or 0)
        if t >= fb.failHold then frame:SetAlpha(math.max(0, 1 - (t - fb.failHold) / 0.2)) end
        if t >= fb.failHold + 0.2 then frame:Hide(); flash:Hide(); return false end
    end)
end

--- Punkte-Popup über der Höhle: 0,5 s nach oben schweben und ausblenden.
function R:ShowPopup(i, text, r, g, b)
    local hole = self._holes[i]
    if not hole then return end
    local fs, fb, t = hole.popup, CFG.feedback, 0
    local cx, rimY, holeW = HoleGeometry(i, self._fieldFrame:GetWidth())
    fs:SetText(text)
    fs:SetTextColor(r, g, b)
    fs:SetAlpha(1)
    fs:Show()
    GL.Animate(hole.anim, function(dt)
        t = t + dt
        local p = math.min(1, t / fb.popupRise)
        fs:ClearAllPoints()
        fs:SetPoint("BOTTOM", R._fieldFrame, "TOPLEFT", cx, -rimY + holeW * 0.9 + fb.popupRisePx * p)
        fs:SetAlpha(1 - p)
        if p >= 1 then fs:Hide(); return false end
    end)
end

local function Signed(n)
    if n > 0 then return "+" .. n end
    if n < 0 then return "\226\136\146" .. (-n) end                   -- echtes Minuszeichen
    return "0"
end

--- Zahl in der Schreibweise der Sprache (deutsch mit Komma).
local function Decimal(fmt, n)
    return (string.format(fmt, n):gsub("%.", L().decimal_sep))
end

function R:OnHit(res)
    local m = res.murloc
    if res.result == "finley" then return end
    local text = Signed(res.points)
    if m.kind == "cookie" then
        self:ShowPopup(m.hole, text, GOLD[1], GOLD[2], GOLD[3])
    elseif res.time and res.time > 0 then
        self:ShowPopup(m.hole, text .. "  +" .. Decimal("%.1f s", res.time), 0.4, 0.9, 1)
    else
        self:ShowPopup(m.hole, text, 0.4, 1, 0.4)
    end
    if res.showCombo then self:ShowCombo(res.combo) end
end

function R:OnBomb(res)
    self:ShowPopup(res.murloc.hole, Signed(res.points) .. "  \226\136\146" .. Decimal("%.1f s", -res.time), 1, 0.3, 0.3)
    self:ShowFail()
end

function R:OnFail()
    self:ShowFail()
end

function R:OnOverflow()
    self._headFS:Hide()
    Punch(self._overflowFrame, CFG.gauges.msgHold, CFG.gauges.msgFade)
end

-- ============================================================
-- Anzeigen im Rahmen und Steuerleiste
-- Kopfzeile: Zeit · Combo-Multiplikator (Startansicht: Hinweis) · Punkte. Links die Zeitröhre, rechts vier Perlen.
-- ============================================================
function R:_CreateHUD()
    local bf, g, t = self._borderFrame, CFG.gauges, L()
    local function text(size, r, gr, b, value)
        local fs = bf:CreateFontString(nil, "OVERLAY")
        fs:SetFont(FONT, size, "OUTLINE")
        fs:SetTextColor(r, gr, b)
        fs:SetText(value or "")
        return fs
    end
    local head = g.head
    local timeLbl = text(11, 0.85, 0.72, 0.56, t.lbl_time)
    timeLbl:SetPoint("LEFT", bf, "TOPLEFT", head.left, -head.y)
    self._timeFS = text(18, 1, 0.95, 0.82)
    self._timeFS:SetPoint("LEFT", timeLbl, "RIGHT", 6, 0)
    self._scoreFS = text(18, GOLD[1], GOLD[2], GOLD[3])
    self._scoreFS:SetPoint("RIGHT", bf, "TOPLEFT", head.right, -head.y)
    local scoreLbl = text(11, 0.85, 0.72, 0.56, t.lbl_score)
    scoreLbl:SetPoint("RIGHT", self._scoreFS, "LEFT", -6, 0)
    self._headFS = text(13, 0.91, 0.82, 0.63)
    self._headFS:SetPoint("CENTER", bf, "TOPLEFT", head.mid, -head.y)

    local msg = CreateFrame("Frame", nil, bf)
    msg:SetSize(1, 1)
    msg:SetPoint("CENTER", self._headFS, "CENTER", 0, 0)
    msg:Hide()
    self._overflowFrame = msg
    self._overflowFS = BigText(msg, 17, 1, 0.6, 0.24)
    self._overflowFS:SetPoint("CENTER", msg, "CENTER", 0, 0)
    self._overflowFS:SetText(t.overflow_text)
    msg:SetScript("OnHide", function() R._headFS:Show() end)

    local tube = g.tube
    self._waterTex = bf:CreateTexture(nil, "OVERLAY", nil, 2)
    self._waterTex:SetTexture(CFG.media.water)
    self._waterTex:SetPoint("BOTTOMLEFT", bf, "TOPLEFT", tube.x, -(tube.y + tube.h))
    self._floodMark = bf:CreateTexture(nil, "OVERLAY", nil, 3)
    self._floodMark:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
    self._floodMark:SetSize(tube.w + 8, 2)

    self._pearls = {}
    for i, y in ipairs(g.pearls.y) do
        local pearl = bf:CreateTexture(nil, "OVERLAY", nil, 2)
        pearl:SetTexture(CFG.media.pearl)
        pearl:SetSize(g.pearls.size, g.pearls.size)
        pearl:SetPoint("CENTER", bf, "TOPLEFT", g.pearls.x, -y)
        pearl:Hide()
        self._pearls[i] = pearl
        local lbl = text(10, 0.91, 0.80, 0.60, Decimal("%g", CFG.combo[i + 1].mul))
        lbl:SetPoint("CENTER", bf, "TOPLEFT", g.pearls.x, -(y + g.pearls.labelY))
    end
end

--- Höchste erreichte Combo-Stufe (1 = ×1,0).
local function ComboStep(combo)
    local found = 1
    for i, step in ipairs(CFG.combo) do if combo >= step.from then found = i end end
    return found
end

--- @param hint string|nil  ersetzt den Combo-Multiplikator in der Kopfzeile (Startansicht)
function R:UpdateHUD(round, hint)
    if not round or not self._timeFS then return end
    local g, left, step = CFG.gauges, math.max(0, round.timeLeft or 0), ComboStep(round.combo or 0)
    local flood = round.overflowActive
    self._timeFS:SetText(Decimal("%.1f", left))
    if flood then self._timeFS:SetTextColor(1, 0.42, 0.29) else self._timeFS:SetTextColor(1, 0.95, 0.82) end
    self._scoreFS:SetText(tostring(round.score or 0))
    self._headFS:SetText(hint or (L().lbl_combo .. " \195\151" .. Decimal("%g", CFG.combo[step].mul)))
    for i, pearl in ipairs(self._pearls) do pearl:SetShown(step > i) end

    -- Zeitbonus kann über die Rundendauer hinausgehen, die Röhre bleibt dann voll.
    local tube, frac = g.tube, math.min(1, left / round.baseTime)
    local c = flood and g.flood or g.water
    self._waterTex:SetShown(frac > 0)
    if frac > 0 then
        self._waterTex:SetSize(tube.w, tube.h * frac)
        self._waterTex:SetTexCoord(0, 1, 1 - frac, 1)
        self._waterTex:SetVertexColor(c[1], c[2], c[3])
    end
end

--- Marke an der Zeitröhre: Ab hier beginnt die Murloc-Flut. Ohne Flut keine Marke.
function R:_UpdateFloodMark(difficulty, enabled)
    local d, tube = CFG.difficulty[difficulty], CFG.gauges.tube
    self._floodMark:SetShown(enabled)
    self._floodMark:ClearAllPoints()
    self._floodMark:SetPoint("CENTER", self._borderFrame, "TOPLEFT", tube.x + tube.w / 2,
        -(tube.y + tube.h * (1 - d.overflowAt / d.roundTime)))
end

function R:_CreateControls()
    local UI, t = ArcadiaNexus.UI, L()
    local bar = UI.CreateGameControlsBar(self.frame, "narrow")
    local cf = bar.frame
    self._controlsFrame = cf

    local options = {}
    for _, key in ipairs(CFG.DIFFICULTIES) do
        local d = CFG.difficulty[key]
        options[#options + 1] = { key = key, label = t["diff_" .. key:lower()],
            tooltip = string.format(t.tip_format, d.roundTime, d.visible, d.maxActive, d.basePoints) }
    end
    local anchor = CreateFrame("Frame", nil, cf)
    anchor:SetSize(CFG.layout.dd_w, CFG.layout.btn_h)
    anchor:SetPoint("CENTER", cf, "CENTER", bar.segX[1], bar.y.dropdownOfs)
    self._difficultyDD = UI.CreateSimpleDropdown(anchor, 0, 0, CFG.layout.dd_w, "", options,
        function()
            local round = E()._round
            return round and round.difficulty or S():NormalizeDifficulty(S():Get("difficulty"))
        end,
        function(key) S():Set("difficulty", key) end)

    local btn = UI.CreateArcadiaButton(cf, t.btn_start, CFG.layout.btn_w, CFG.layout.btn_h)
    btn:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[2], bar.y.button)
    btn:SetScript("OnClick", function()
        if R.state == "PLAYING" or R.state == "COUNTDOWN" then R:StopGame()
        else E():StartGame(S():Get("difficulty")) end
    end)
    self._startBtn = btn

    -- Murloc-Flut (Einstellung „overflow“): vor dem Start wählbar, während der Runde fest.
    local holder, chk = UI.CreateBarCheckbox(cf, t.opt_overflow, { w = 120, h = 36, size = CFG.layout.chk_size })
    holder:SetPoint("BOTTOM", cf, "BOTTOM", bar.segX[3], bar.y.checkbox)
    chk:SetHitRectInsets(0, -96, 0, 0)                                 -- die Schrift gehört zur Klickfläche
    chk:SetMotionScriptsWhileDisabled(true)
    chk:SetScript("OnClick", function(box)
        S():Set("overflow", box:GetChecked() and true or false)
        R:RefreshControls()
    end)
    chk:SetScript("OnEnter", function(box)
        local tip = t.opt_overflow_hint
        if S():IsConfigLocked() then tip = tip .. "\n\n" .. t.opt_overflow_locked end
        UI.ShowFrameTooltip(box, t.opt_overflow, tip)
    end)
    chk:SetScript("OnLeave", function() UI.HideFrameTooltip() end)
    self._overflowChk = chk
end

function R:RefreshControls()
    if not self._startBtn then return end
    local t, eng = L(), E()
    local locked = eng and eng._round ~= nil
    self._difficultyDD:SetEnabled(not locked)
    self._difficultyDD:RefreshDisplay()
    self._startBtn:SetLabel((self.state == "PLAYING" or self.state == "COUNTDOWN") and t.btn_exit or t.btn_start)
    local overflow
    if locked then overflow = eng._round.overflowEnabled else overflow = S():Get("overflow") ~= false end
    local chk = self._overflowChk
    chk:SetChecked(overflow)
    chk:SetEnabled(not locked)
    local shade = locked and 0.5 or 1
    chk._label:SetTextColor(GOLD[1] * shade, GOLD[2] * shade, GOLD[3] * shade)
    local difficulty = locked and eng._round.difficulty or S():NormalizeDifficulty(S():Get("difficulty"))
    self:_UpdateFloodMark(difficulty, overflow)
    if self.state == "IDLE" then
        local time = CFG.difficulty[difficulty].roundTime
        self:UpdateHUD({ timeLeft = time, baseTime = time }, t.hint_start)
    end
end

-- ============================================================
-- Layout (auch für die Layout-Vorschau im Dev-Addon)
-- ============================================================
function R:ApplyLayout()
    local c, canvas = CFG.layout, self._canvas
    local ff = self._fieldFrame
    ff:SetSize(c.field_w, c.field_h)
    ff:ClearAllPoints()
    ff:SetPoint("CENTER", canvas, "CENTER", c.field_ofs_x, c.field_ofs_y)
    self._bgTex:ClearAllPoints()
    self._bgTex:SetAllPoints(ff)
    self._borderFrame:SetSize(c.border_w, c.border_h)
    self._borderFrame:ClearAllPoints()
    self._borderFrame:SetPoint("CENTER", ff, "CENTER", c.border_ofs_x, c.border_ofs_y)
    if self._logoTex then
        self._logoTex:SetSize(c.logo_w, c.logo_h)
        self._logoTex:ClearAllPoints()
        self._logoTex:SetPoint("CENTER", ff, "CENTER", c.logo_ofs_x, c.logo_ofs_y)
    end
    self:_LayoutHoles()
end

-- ============================================================
-- Zustände (Engine ruft direkt auf)
-- ============================================================
function R:_ClearHoles()
    for i = 1, #self._holes do self:SetHoleSprite(i, nil) end
end

function R:EnterIdleState()
    self:CancelEffects()
    self.state = "IDLE"
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self:_ClearHoles()
    self._countdownFS:Hide()
    if self._logoTex then self._logoTex:Show() end
    self:RefreshControls()
end

function R:EnterCountdown(round)
    self:CancelEffects()
    self.state = "COUNTDOWN"
    ArcadiaNexus.UI.HideResultDialog(self._fieldFrame)
    self:_ClearHoles()
    if self._logoTex then self._logoTex:Hide() end
    self:UpdateHUD(round)
    self:RefreshControls()
end

function R:ShowCountdown(n)
    local fs = self._countdownFS
    fs:SetText(tostring(n))
    fs:SetAlpha(1)
    fs:Show()
end

function R:EnterPlay(round)
    self.state = "PLAYING"
    local fs, t = self._countdownFS, 0
    fs:SetText(L().countdown_go)
    fs:Show()
    GL.Animate(self._overlay, function(dt)
        t = t + dt
        fs:SetAlpha(math.max(0, 1 - t / 0.6))
        if t >= 0.6 then fs:Hide(); return false end
    end)
    self:UpdateHUD(round)
    self:RefreshControls()
end

function R:ShowGameOver(round)
    local eng = E()
    local sid = eng._sessionId
    self.state = "GAMEOVER"
    self:CancelEffects()
    self:_ClearHoles()
    self:UpdateHUD(round)
    self:RefreshControls()
    local t = L()
    local data = round.resultData or {}
    local lines = {
        t.go_max_combo .. tostring(round.maxCombo or 0),
        t.go_variant .. t["diff_" .. round.difficulty:lower()] .. " · "
            .. (round.overflowEnabled and t.lbl_overflow_on or t.lbl_overflow_off),
    }
    if round.resultData and not data.processed then lines[#lines + 1] = t.go_pending end
    if round.devTouched then lines[#lines + 1] = t.go_dev end
    -- GDD 7: Punkte, höchste Combo, Highscore der Schwierigkeits-/Overflow-Variante, Hinweis auf neuen Highscore.
    ArcadiaNexus.UI.ShowArcadeResult(self._fieldFrame, {
        title = round.reason == "FINLEY" and t.go_finley or t.go_title,
        titleColor = { 1, 0.84, 0 },
        score = round.score,
        result = "WIN",
        gameId = GAME_ID,
        difficulty = data.difficulty,
        xp = data.awardedXP,
        gold = data.awardedGold,
        newHighscore = data.newHighscore,
        lines = lines,
        L = t,
        isCurrent = function()
            return eng._round == round and eng.state == "GAMEOVER" and ArcadiaNexus.GameSession:IsSession(eng, sid)
        end,
        onRetry = function() eng:StartGame(round.difficulty) end,
        onExit = function() R:StopGame() end,
    })
end

--- Vorschau für den Layout-Editor im Dev-Addon: Murloc-Art `kind` voll aufgetaucht in allen Höhlen, Anzeigen mit Beispielwerten,
--- Logo aus. Nur im Leerlauf; EnterIdleState beendet die Vorschau.
function R:ShowLayoutPreview(kind)
    if self.state ~= "IDLE" or not CFG.sprites[kind] then return false end
    self:ApplyLayout()
    for i = 1, #self._holes do self:SetHoleSprite(i, kind, 1) end
    if self._logoTex then self._logoTex:Hide() end
    self:UpdateHUD({ score = 1234, timeLeft = 12.3, baseTime = 60, combo = 5 })
    return true
end

function R:StopGame()
    local eng = E()
    if eng then eng:StopGame() end
    self:EnterIdleState()
end

function R:CancelEffects()
    if not self._overlay then return end
    GL.StopAnimation(self._overlay)
    for _, f in ipairs({ self._comboFrame, self._failFrame, self._overflowFrame }) do
        GL.StopAnimation(f); f:Hide()
    end
    self._flashTex:Hide()
    for _, hole in ipairs(self._holes) do
        GL.StopAnimation(hole.anim)
        hole.popup:Hide()
    end
end

-- ============================================================
-- Registrierung
-- ============================================================
ArcadiaNexus.RegisterGame({ save = { slots = 0 }, lifecycle = { leave = "StopGame" },
    id        = "MRGLBASH",
    label     = "Mrgl-Bash",
    renderer  = "MBH_Renderer",
    engine    = "MBH_Engine",
    container = "_mbhContainer",
    category  = "GESCHICK",
    logo      = CFG.media.logo,
    addedIn   = "1.3.0",
    xp        = 8,
})

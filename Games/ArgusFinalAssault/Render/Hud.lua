local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – HUD (Phase 3.6)
    Games/ArgusFinalAssault/Render/Hud.lua

    Anzeigen im Fenster neben und über dem Feld, nie darauf (Remaster §4), Statusteile aus dem Atlas AFA-UI-09.
      Kopfband Levelname; im Bosskampf Balken mit Name (Rahmen/Füllung, Vertrag §7.6) und Phasenmarken
      links    Punkte, Zeit, Nachschub, Zeit-Power-ups AFA-UI-08 (2 × 2, Restsekunden, Blinken in den letzten 2 s),
               Wellenpunkte (geräumt voll, laufend pulsierend)
      rechts   Hülle (Pips voll/leer bis hullMax), Schild (Pips, bläulich), Matrix (Säule, Segmentmarke bei zwei
               Ladungen, Pulsieren bei voll)
    Zahlen bleiben Schrift. Kapitelemblem AFA-UI-11 im Briefing (Render/Briefing.lua).
    Ladeumfang „dauerhaft während des Spiels“: Dateien werden mit dem Level gesetzt (R:_HudEnter) und beim Verlassen
    gelöst (R:_HudLeave, PR-11). Rein lesend; Änderungen nur bei geändertem Wert (Cache).
]]

local A = _G.ArcadiaNexus
local R = A.AFA_Renderer
local CFG = R.CFG
local GAME_ID = "ARGUSASSAULT"

local floor, ceil, max, min, cos, sin = math.floor, math.ceil, math.max, math.min, math.cos, math.sin

local function Loc() return A.GetLocaleTable(GAME_ID) end
local function Media() return A.AFA_Media end
local function H() return CFG.hud end

local function Text(parent, template, point, rel, relPoint, x, y)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormal")
    fs:SetPoint(point, rel, relPoint, x or 0, y or 0)
    return fs
end

-- Texturen mit fester Datei: beim Betreten setzen, beim Verlassen lösen.
-- entry = { tex, asset, uv }   uv = { l, r, t, b } oder Zellname (Media) oder nil
local function Track(self, tex, asset, uv)
    self._hudTex[#self._hudTex + 1] = { tex, asset, uv }
    return tex
end

local function CellUV(asset, cell)
    local c = Media().Get(asset).cells[cell]
    return c[1], c[2], c[3], c[4]
end

--- Atlas-Rechteck [x, y, b, h] in px → TexCoord, waagrecht auf den Anteil ratio gekürzt.
local function RectUV(rect, ratio)
    local w, h = H().atlasW, H().atlasH
    local l = rect[1] / w
    return l, l + rect[3] * (ratio or 1) / w, rect[2] / h, (rect[2] + rect[4]) / h
end
R.HudRectUV = RectUV

-- ============================================================
-- Aufbau
-- ============================================================
local function Slot(col, w, hh, x, y)
    local f = CreateFrame("Frame", nil, col)
    f:SetSize(w, hh)
    f:SetPoint("TOP", col, "TOP", x, y)
    return f
end

function R:_CreateHud()
    local L, canvas, field, h = Loc(), self._canvas, self._field, H()
    local hud = CreateFrame("Frame", nil, canvas)
    hud:SetAllPoints(canvas)
    hud:SetFrameLevel(field:GetFrameLevel() + 20)
    self._hud = hud
    self._hudTex = {}
    local function part(name)
        local f = CreateFrame("Frame", nil, hud)
        f:SetAllPoints(self._windowParts[name])
        return f
    end
    local head, left, right = part("head"), part("left"), part("right")
    self._hudHead, self._hudLeft, self._hudRight = head, left, right
    local function label(col, y, text)
        local l = Text(col, "GameFontNormalSmall", "TOP", col, "TOP", 0, y)
        l:SetText(text)
        return l
    end
    local function value(col, l) return Text(col, "GameFontHighlightLarge", "TOP", l, "BOTTOM", 0, -3) end

    self._levelName = Text(head, "GameFontHighlight", "CENTER", head, "CENTER", 0, 0)

    -- links
    local score = value(left, label(left, -10, L.hud_score))
    local time = value(left, label(left, -56, L.hud_time))
    local reserve = value(left, label(left, -102, L.hud_reserve))      -- gestartete Nachschubgruppen (Sim/Reserve.lua)
    self._puSlots = {}
    for i = 1, #h.timed do                                       -- Zeit-Power-ups (höchstens so viele wie Arten)
        local cx = ((i - 1) % h.iconRow - (h.iconRow - 1) / 2) * (h.iconSlot + h.iconGap)
        local slot = Slot(left, h.iconSlot, h.iconSlot, cx, -152 - floor((i - 1) / h.iconRow) * h.iconStep)
        local tile = Track(self, slot:CreateTexture(nil, "BACKGROUND"), h.tile, "idle")
        tile:SetAllPoints(slot)
        local icon = slot:CreateTexture(nil, "ARTWORK")
        icon:SetSize(h.icon, h.icon)
        icon:SetPoint("CENTER", slot, "CENTER", 0, 0)
        Track(self, icon, h.icons)
        icon:Hide()
        local secs = Text(slot, "GameFontHighlightSmall", "TOP", slot, "BOTTOM", 0, 0)
        self._puSlots[i] = { icon = icon, secs = secs }
    end
    local lWaves = label(left, -254, L.hud_waves)
    self._waveDots = {}
    for i = 1, h.dotMax do
        local t = left:CreateTexture(nil, "ARTWORK")
        t:SetSize(h.dot, h.dot)
        t:SetPoint("TOP", lWaves, "BOTTOM", ((i - 1) % h.dotRow - (h.dotRow - 1) / 2) * (h.dot + h.dotGap),
            -5 - floor((i - 1) / h.dotRow) * (h.dot + h.dotGap))
        Track(self, t, h.atlas)
        t:Hide()
        self._waveDots[i] = t
    end

    -- rechts: Hülle, Schild (Pips), Matrix (Säule)
    local under = -4 - 2 * (h.pip + h.pipGap)
    local lHull = label(right, -10, L.hud_hull)
    local hull = Text(right, "GameFontHighlightSmall", "TOP", lHull, "BOTTOM", 0, under)
    local lShield = label(right, -84, L.hud_shield)
    local shield = Text(right, "GameFontHighlightSmall", "TOP", lShield, "BOTTOM", 0, under)
    self._pips = { hull = self:_CreatePips(right, lHull, "hull"), shield = self:_CreatePips(right, lShield, "shield") }
    label(right, -158, L.hud_matrix)
    self._matrixBar = self:_CreateMatrixBar(right, -174)
    local matrix = Text(right, "GameFontHighlightSmall", "TOP", self._matrixBar, "BOTTOM", 0, -4)

    self._hudFS = { score = score, time = time, reserve = reserve, hull = hull, shield = shield, matrix = matrix }
    self._hudCache = {}
    self:_CreateExarch(hud, left, field)                          -- Funk: Porträt, Warnband, Einblendung (Render/Exarch.lua)
    self:_CreateBossBar(head)
end

function R:_CreatePips(col, anchor, kind)
    local h, row = H(), { kind = kind }
    for i = 1, h.pipMax do
        local t = col:CreateTexture(nil, "ARTWORK")
        t:SetSize(h.pip, h.pip)
        Track(self, t, h.atlas)
        t:Hide()
        row[i] = t
    end
    row.anchor = anchor
    return row
end

--- Matrixsäule (AFA-UI-20): Kristall hinter der Fassung, wächst von unten; der Ausschnitt wächst mit.
function R:_CreateMatrixBar(col, y)
    local h = H()
    local win = h.matrixWin
    local k = h.matrixW / win.w
    local bar = Slot(col, h.matrixW, h.matrixH, 0, y)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(win[3] * k, win[4] * k)
    bg:SetPoint("TOPLEFT", bar, "TOPLEFT", win[1] * k, -win[2] * k)
    bg:SetColorTexture(unpack(h.slot))
    local fill = Track(self, bar:CreateTexture(nil, "ARTWORK"), h.matrix)
    fill:SetPoint("BOTTOM", bg, "BOTTOM", 0, 0)
    fill:SetSize(win[3] * k, 1)
    fill:Hide()
    local mark = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    mark:SetSize(win[3] * k, 2)
    mark:SetPoint("CENTER", bg, "CENTER", 0, 0)
    mark:SetColorTexture(unpack(CFG.window.gold))
    mark:Hide()
    bar.frame = Track(self, bar:CreateTexture(nil, "ARTWORK", nil, 2), h.matrix, "frame")
    bar.frame:SetAllPoints(bar)
    bar.fill, bar.mark, bar.fillH = fill, mark, win[4] * k
    return bar
end

--- Boss-LP-Balken (4K.6, Vertrag §7.6; Grafik 3.6): verwundbare LP der Phase, Phasenmarken, Name. Liest Boss.Bar.
function R:_CreateBossBar(head)
    local h = H()
    local win = h.bossWin
    local s, sy = CFG.bossbar_w / win[3], CFG.bossbar_frame_h / win.h
    local fillH = win[4] * sy
    local bar = CreateFrame("Frame", nil, head)
    bar:SetSize(win.w * s, CFG.bossbar_frame_h)
    bar:SetPoint("LEFT", head, "LEFT", CFG.bossbar_x, 0)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", bar, "TOPLEFT", win[1] * s, -win[2] * sy)
    bg:SetSize(CFG.bossbar_w, fillH)
    bg:SetColorTexture(unpack(CFG.bossbar_bg))
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", bar, "TOPLEFT", win[1] * s, -win[2] * sy)
    fill:SetSize(CFG.bossbar_w, fillH)
    Track(self, fill, h.atlas, { RectUV(h.bossFill) })
    bar.fill = fill
    -- Kommandantenpaar (9.3, E-9-4): zweite Hälfte und Trennstrich; im Bosskampf ausgeblendet
    local half = floor((CFG.bossbar_w - CFG.bossbar_gap) / 2)
    local fill2 = bar:CreateTexture(nil, "ARTWORK")
    fill2:SetPoint("TOPLEFT", bar, "TOPLEFT", win[1] * s + CFG.bossbar_w - half, -win[2] * sy)
    fill2:SetSize(half, fillH)
    Track(self, fill2, h.atlas, { RectUV(h.bossFill) })
    fill2:Hide()
    bar.fill2, bar.half = fill2, half
    local div = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    div:SetPoint("TOPLEFT", bar, "TOPLEFT", win[1] * s + half, -win[2] * sy)
    div:SetSize(CFG.bossbar_w - 2 * half, fillH)
    div:SetColorTexture(unpack(CFG.bossbar_bg))
    div:Hide()
    bar.div = div
    bar.frame = Track(self, bar:CreateTexture(nil, "ARTWORK", nil, 2), h.atlas, "bar_frame_boss")
    bar.frame:SetAllPoints(bar)
    bar.marker = bar:CreateTexture(nil, "OVERLAY")
    bar.marker:SetSize(CFG.bossbar_marker, CFG.bossbar_marker)
    bar.marker:SetPoint("RIGHT", bar, "LEFT", 0, 0)
    Track(self, bar.marker, h.atlas, "boss_marker")
    bar.name = Text(bar, "GameFontHighlightSmall", "CENTER", bar, "CENTER", 0, 0)
    bar.pips = {}
    for i = 1, 6 do
        local t = bar:CreateTexture(nil, "OVERLAY")
        t:SetSize(CFG.bossbar_pip, CFG.bossbar_pip)
        Track(self, t, h.atlas, "phase_pip")
        t:SetPoint("RIGHT", head, "RIGHT", -18 - (i - 1) * (CFG.bossbar_pip + 3), 0)
        bar.pips[i] = t
    end
    bar:Hide()
    self._bossBar = bar
end

-- ============================================================
-- Dateien setzen / lösen (PR-11)
-- ============================================================
function R:_HudEnter()
    if not self._hudTex then return end
    local M = Media()
    for _, e in ipairs(self._hudTex) do
        local t, asset, uv = e[1], e[2], e[3]
        t:SetTexture(M.Get(asset).path)
        if type(uv) == "string" then t:SetTexCoord(CellUV(asset, uv))
        elseif uv then t:SetTexCoord(uv[1], uv[2], uv[3], uv[4]) end
    end
    self._hudIn = true
    self:_RadioShow(true)
    self._pipState, self._puState, self._matrixState, self._waveState = {}, {}, {}, {}
    self._waveSim = nil
    if self._bossBar then self._bossBar._w, self._bossBar._sealed, self._bossBar._id = nil, nil, nil end
end

function R:_HudLeave()
    if not self._hudTex then return end
    for _, e in ipairs(self._hudTex) do e[1]:SetTexture(nil) end
    self._hudIn = false
    self:_RadioShow(false)
    for _, row in pairs(self._pips or {}) do for i = 1, #row do row[i]:Hide() end end
    for _, s in ipairs(self._puSlots or {}) do s.icon:Hide(); s.secs:SetText(""); s.text, s.kind = nil, nil end
    if self._matrixBar then self._matrixBar.mark:Hide(); self._matrixBar.fill:Hide() end
    for _, t in ipairs(self._waveDots or {}) do t:Hide() end
    if self._levelName then self._levelName:SetText("") end
    if self._bossBar then self._bossBar:Hide() end
end

-- ============================================================
-- Zeichnen
-- ============================================================
function R:_SetHud(key, value)
    if self._hudCache[key] ~= value then
        self._hudCache[key] = value
        self._hudFS[key]:SetText(value)
    end
end

--- Pips: value volle, bis maxValue leere, Rest versteckt; Reihen zu pipRow mittig unter dem Label.
function R:_DrawPips(row, value, maxValue)
    local h = H()
    local nmax = min(maxValue, h.pipMax)
    local key = value * 100 + nmax
    if self._pipState[row.kind] == key then return end
    self._pipState[row.kind] = key
    local full, empty = row.kind .. "_pip_full", row.kind .. "_pip_empty"
    local step = h.pip + h.pipGap
    for i = 1, h.pipMax do
        local t = row[i]
        if i <= nmax then
            t:SetTexCoord(CellUV(h.atlas, i <= value and full or empty))
            t._full = i <= value
            local line, pos = floor((i - 1) / h.pipRow), (i - 1) % h.pipRow
            local inLine = min(h.pipRow, nmax - line * h.pipRow)
            t:SetPoint("TOP", row.anchor, "BOTTOM", (pos - (inLine - 1) / 2) * step, -2 - line * step)
            t:Show()
        else
            t._full = nil
            t:Hide()
        end
    end
end

--- Matrixsäule: Füllung (Ladungen + Ladefortschritt) / maxCharges, Segmentmarke bei zwei Ladungen.
function R:_DrawMatrix(p, t)
    local h, bar = H(), self._matrixBar
    local ratio = max(0, min(1, (p.charges + (p.charges < p.maxCharges and p.charge or 0)) / p.maxCharges))
    local fh = floor(bar.fillH * ratio + 0.5)
    local st = self._matrixState
    if st.h ~= fh then
        st.h = fh
        if fh <= 0 then bar.fill:Hide()
        else
            local win, l = h.matrixWin, CellUV(h.matrix, "fill")
            local bottom = (win[2] + win[4]) / win.h
            bar.fill:SetHeight(fh)
            bar.fill:SetTexCoord(l + win[1] / (2 * win.w), l + (win[1] + win[3]) / (2 * win.w),
                bottom - fh * win.w / h.matrixW / win.h, bottom)
            bar.fill:Show()
        end
        bar._h = fh
    end
    if st.marks ~= p.maxCharges then
        st.marks = p.maxCharges
        if p.maxCharges == 2 then bar.mark:Show() else bar.mark:Hide() end
    end
    local full = p.charges >= p.maxCharges
    local a = full and (0.75 + 0.25 * sin(t * h.matrixPulse)) or 1
    bar.fill:SetAlpha(a)
    bar._full = full
end

--- Zeit-Power-ups: aktive Arten in fester Reihenfolge, Restsekunden, Blinken in den letzten blinkFrom s.
function R:_DrawPowerups(p)
    local h, slots, st = H(), self._puSlots, self._puState
    local n = 0
    for _, kind in ipairs(h.timed) do
        local left = p.temp[kind] or 0
        if left > 0 then
            n = n + 1
            local s = slots[n]
            if st[n] ~= kind then
                st[n] = kind
                s.icon:SetTexCoord(CellUV(h.icons, kind))
                s.icon:Show()
                s.kind = kind
            end
            local secs = tostring(ceil(left))
            if s.text ~= secs then s.text = secs; s.secs:SetText(secs) end
            local a = 1
            if left < h.blinkFrom then a = 0.6 + 0.4 * cos(left * h.blinkRate * 2 * math.pi) end
            s.icon:SetAlpha(a)
            s.alpha = a
        end
    end
    for i = n + 1, #slots do
        if st[i] then
            st[i] = nil
            local s = slots[i]
            s.icon:Hide(); s.secs:SetText(""); s.text, s.kind = nil, nil
        end
    end
end

--- Wellenpunkte: geräumt voll, laufend pulsierend, offen leer. Reihenfolge wie im Level.
function R:_DrawWaves(st, t)
    local h, dots, state = H(), self._waveDots, self._waveState
    if self._waveSim ~= st then
        self._waveSim, self._waveState = st, {}
        state = self._waveState
        local ids = {}
        for i = 1, st.cw.nseg do ids[#ids + 1] = st.cw.waveOrder[i] end
        self._waveIds = ids
        for i = 1, #dots do
            if ids[i] then dots[i]:Show() else dots[i]:Hide() end
        end
        local n = st.level.index
        local name = n and Loc()["lv_" .. n]
        self._levelName:SetText(name and string.format(Loc().tip_title, n, name) or "")
    end
    for i = 1, min(#self._waveIds, #dots) do
        local w = st.waves.wave[self._waveIds[i]]
        local s = w.cleared and 2 or ((w.alive > 0 or w.doneEvents > 0) and 1 or 0)
        local tex = dots[i]
        if state[i] ~= s then
            state[i] = s
            tex:SetTexCoord(CellUV(h.atlas, s == 0 and "wave_empty" or "wave_full"))
            tex:SetAlpha(1)
        end
        if s == 1 then tex:SetAlpha(0.6 + 0.4 * sin(t * h.matrixPulse)) end
    end
end

local function PlayedPhases(def, diff, out)
    local n = 0
    for i, ph in ipairs(def.phases) do
        if not (ph.skip and ph.skip[diff]) then n = n + 1; out[n] = i end
    end
    for i = n + 1, #out do out[i] = nil end
    return n
end

--- Eine Hälfte des Paarbalkens auf Anteil ratio setzen (9.3).
local function SetHalf(t, bar, key, ratio)
    local w = max(1, floor(bar.half * ratio + 0.5))
    if bar[key] ~= w then
        bar[key] = w
        t:SetWidth(w)
        t:SetTexCoord(RectUV(H().bossFill, w / CFG.bossbar_w))
    end
    if ratio > 0 then t:Show() else t:Hide() end
end

--- Paarbalken (9.3, E-9-4): zwei Hälften für die Kommandanten, Name aus bar; liegend = leere Hälfte.
function R:_DrawPairBar(st, bar)
    local ra, rb, name = A.AFA_Sim.PairBar(st)
    if not ra then
        if bar:IsShown() then bar:Hide() end
        return
    end
    if not bar:IsShown() then bar:Show() end
    local id = "pair:" .. name
    if bar._id ~= id then
        bar._id, bar._w, bar._sealed, bar._wa, bar._wb = id, nil, nil, nil, nil
        bar.name:SetText(Loc()[name] or name)
        local c = CFG.bossbar_fill
        bar.fill:SetVertexColor(c[1], c[2], c[3], c[4])
        bar.fill2:SetVertexColor(c[1], c[2], c[3], c[4])
        bar.div:Show()
        for i = 1, #bar.pips do bar.pips[i]:Hide(); bar.pips[i]._state = nil end
    end
    SetHalf(bar.fill, bar, "_wa", ra)
    SetHalf(bar.fill2, bar, "_wb", rb)
end

function R:_DrawBossBar(st)
    local bar, b = self._bossBar, st.boss
    if not b or b.state == "dying" or b.state == "leaving" then
        if st.pairBar then return self:_DrawPairBar(st, bar) end
        if bar:IsShown() then bar:Hide() end
        return
    end
    local cur, maxHp, phase = A.AFA_Boss.Bar(st)
    if not bar:IsShown() then bar:Show() end
    if bar._id ~= b.id then
        bar._id, bar._w = b.id, nil
        bar.name:SetText(Loc()["boss_" .. b.id] or b.id)
        bar.fill2:Hide()
        bar.div:Hide()
        bar.fill:Show()
    end
    local ratio = maxHp > 0 and cur / maxHp or 0
    local w = max(1, CFG.bossbar_w * ratio)
    if bar._w ~= w then
        bar.fill:SetWidth(w)
        bar.fill:SetTexCoord(RectUV(H().bossFill, w / CFG.bossbar_w))
        bar._w = w
    end
    local sealed = b.state ~= "fight" or (b.invuln or 0) > 0
    if bar._sealed ~= sealed then
        bar._sealed = sealed
        local c = sealed and CFG.bossbar_sealed or CFG.bossbar_fill
        bar.fill:SetVertexColor(c[1], c[2], c[3], c[4])
    end
    -- Phasenmarken: von rechts nach links in Spielreihenfolge, aktuelle hell, erledigte gedimmt
    self._phaseList = self._phaseList or {}
    local list = self._phaseList
    local n = b.kind == "boss" and PlayedPhases(b.def, st.comp.diff, list) or 0
    for i = 1, #bar.pips do
        local t = bar.pips[i]
        local idx = list[n - i + 1]
        if i <= n then
            local state = (idx == phase) and 2 or ((idx < phase) and 0 or 1)
            if t._state ~= state then
                t._state = state
                if state == 2 then t:SetVertexColor(1, 1, 1, 1)
                elseif state == 1 then t:SetVertexColor(0.55, 0.55, 0.6, 1)
                else t:SetVertexColor(0.25, 0.25, 0.3, 0.7) end
            end
            if not t:IsShown() then t:Show() end
        elseif t:IsShown() then t:Hide() end
    end
end

--- Ganzes HUD für einen Frame (aus R:Draw).
function R:_DrawHud(st, alpha)
    local p = st.player
    local t = st.time - (1 - alpha) / 60
    if not self._hudIn then self:_HudEnter() end
    self:_DrawBossBar(st)
    if self._bossBar:IsShown() then self._levelName:Hide() else self._levelName:Show() end
    self:_SetHud("score", tostring(st.score.score))
    self:_SetHud("time", string.format("%d:%02d", floor(st.time / 60), floor(st.time) % 60))
    self:_SetHud("reserve", st.reserve.groups and tostring(st.reserve.launched) or "–")
    self:_SetHud("hull", string.format("%d/%d", p.hull, p.hullMax))
    self:_SetHud("shield", string.format("%d/%d", p.shield, p.shieldMax))
    self:_SetHud("matrix", string.format("%d · %d%%", p.charges, floor(p.charge * 100)))
    self:_DrawPips(self._pips.hull, p.hull, p.hullMax)
    self:_DrawPips(self._pips.shield, p.shield, p.shieldMax)
    self:_DrawMatrix(p, t)
    self:_DrawPowerups(p)
    self:_DrawWaves(st, t)
end

-- ============================================================
-- Kapitelemblem im Briefing (AFA-UI-11)
-- ============================================================
function R:_SetBriefingEmblem(b, chapter)
    local h = H()
    if not b.emblem then
        b.emblem = b.panel:CreateTexture(nil, "ARTWORK")
        b.emblem:SetSize(h.emblem, h.emblem)
        b.emblem:SetPoint("TOPLEFT", b.panel, "TOPLEFT", 14, -10)
    end
    local a = Media().Get(h.emblems)
    local cell = a.cells["chapter_" .. tostring(chapter)]
    if cell then
        b.emblem:SetTexture(a.path)
        b.emblem:SetTexCoord(cell[1], cell[2], cell[3], cell[4])
        b.emblem:Show()
    else
        b.emblem:SetTexture(nil)
        b.emblem:Hide()
    end
end

function R:_ClearBriefingEmblem(b)
    if b and b.emblem then b.emblem:SetTexture(nil); b.emblem:Hide() end
end

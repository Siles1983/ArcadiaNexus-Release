local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – HUD (Phase 3.6)
    Games/ArgusFinalAssault/Render/Hud.lua

    HUD-Spalten links/rechts neben dem Feld mit AFA-UI-10 (rechts gespiegelt), Statusteile aus dem Atlas AFA-UI-09,
    Power-up-Leiste AFA-UI-08, Boss-Balken mit Rahmen/Füllung/Phasenmarken (Vertrag §7.6), Kapitelemblem AFA-UI-11
    im Briefing (Render/Briefing.lua). Zahlen bleiben Schrift.
      links    Punkte (Punkteplatte), Zeit, Zeit-Power-ups (Icon, Restsekunden, Blinken in den letzten 2 s), Tag
      rechts   Hülle (Pips voll/leer bis hullMax), Schild (Pips, bläulich), Matrix (Rahmen, Füllung, Segmentmarke bei
               zwei Ladungen, Pulsieren bei voll)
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
    local n = H().atlasPx
    local l = rect[1] / n
    return l, l + rect[3] * (ratio or 1) / n, rect[2] / n, (rect[2] + rect[4]) / n
end
R.HudRectUV = RectUV

-- ============================================================
-- Aufbau
-- ============================================================
function R:_CreateHud()
    local L, canvas, field, h = Loc(), self._canvas, self._field, H()
    local hud = CreateFrame("Frame", nil, canvas)
    hud:SetAllPoints(canvas)
    hud:SetFrameLevel(field:GetFrameLevel() + 20)
    self._hud = hud
    self._hudTex = {}
    local function column(anchor, sign)
        local col = CreateFrame("Frame", nil, hud)
        col:SetSize(CFG.side_w, CFG.field_h)
        col:SetPoint(sign < 0 and "RIGHT" or "LEFT", field, anchor, sign * CFG.side_gap, 0)
        local bg = col:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(col)
        -- Goldleiste an der rechten Bildkante = Feldseite der linken Spalte; rechts gespiegelt (Katalog AFA-UI-10)
        col.bg = Track(self, bg, h.panel, sign < 0 and { 0, 1, 0, 1 } or { 1, 0, 0, 1 })
        return col
    end
    local left, right = column("LEFT", -1), column("RIGHT", 1)
    self._hudLeft, self._hudRight = left, right
    local function label(col, y, text)
        local l = Text(col, "GameFontNormalSmall", "TOP", col, "TOP", 0, y)
        l:SetText(text)
        return l
    end

    -- links: Punkte auf der Punkteplatte, Zeit
    local lScore = label(left, -10, L.hud_score)
    local plate = left:CreateTexture(nil, "ARTWORK")
    plate:SetSize(h.plate[1], h.plate[2])
    plate:SetPoint("TOP", lScore, "BOTTOM", 0, -3)
    Track(self, plate, h.atlas, "score_plate")
    local score = Text(left, "GameFontHighlightLarge", "CENTER", plate, "CENTER", 0, 0)
    local lTime = label(left, -72, L.hud_time)
    local time = Text(left, "GameFontHighlightLarge", "TOP", lTime, "BOTTOM", 0, -4)

    -- links: Zeit-Power-ups (höchstens so viele wie Arten)
    self._puSlots = {}
    local n = #h.timed
    local x0 = -(n * h.icon + (n - 1) * h.iconGap) / 2 + h.icon / 2
    for i = 1, n do
        local icon = left:CreateTexture(nil, "ARTWORK")
        icon:SetSize(h.icon, h.icon)
        icon:SetPoint("TOP", left, "TOP", x0 + (i - 1) * (h.icon + h.iconGap), -128)
        Track(self, icon, h.icons)
        icon:Hide()
        local secs = Text(left, "GameFontHighlightSmall", "TOP", icon, "BOTTOM", 0, -1)
        self._puSlots[i] = { icon = icon, secs = secs }
    end

    -- rechts: Hülle, Schild (Pips), Matrix (Leiste)
    local lHull = label(right, -10, L.hud_hull)
    local hull = Text(right, "GameFontHighlightSmall", "TOP", lHull, "BOTTOM", 0, -2 - h.pip - 4)
    local lShield = label(right, -62, L.hud_shield)
    local shield = Text(right, "GameFontHighlightSmall", "TOP", lShield, "BOTTOM", 0, -2 - h.pip - 4)
    self._pips = { hull = self:_CreatePips(right, lHull, "hull"), shield = self:_CreatePips(right, lShield, "shield") }
    local lMatrix = label(right, -114, L.hud_matrix)
    self._matrixBar = self:_CreateMatrixBar(right, lMatrix)
    local matrix = Text(right, "GameFontHighlightSmall", "TOP", self._matrixBar, "BOTTOM", 0, -3)

    self._hudFS = { score = score, time = time, hull = hull, shield = shield, matrix = matrix }
    self._hudCache = {}
    self._banner = Text(hud, "GameFontNormalHuge", "TOP", field, "TOP", 0, -60)
    self._banner:SetAlpha(0)
    self:_CreateBossBar(hud, field)
end

function R:_CreatePips(col, anchor, kind)
    local h, row = H(), { kind = kind }
    for i = 1, h.pipMax do
        local t = col:CreateTexture(nil, "ARTWORK")
        t:SetSize(h.pip, h.pip)
        Track(self, t, h.atlas)
        if kind == "shield" then t:SetVertexColor(h.shieldTint[1], h.shieldTint[2], h.shieldTint[3], 1) end
        t:Hide()
        row[i] = t
    end
    row.anchor = anchor
    return row
end

function R:_CreateMatrixBar(col, anchor)
    local h = H()
    local win = h.matrixWin
    local s = h.matrixW / win.w
    local bar = CreateFrame("Frame", nil, col)
    bar:SetSize(h.matrixW, win.h * s)
    bar:SetPoint("TOP", anchor, "BOTTOM", 0, -3)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", bar, "TOPLEFT", win[1] * s, -win[2] * s)
    bg:SetSize(win[3] * s, win[4] * s)
    bg:SetColorTexture(unpack(CFG.bossbar_bg))
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", bar, "TOPLEFT", win[1] * s, -win[2] * s)
    fill:SetSize(win[3] * s, win[4] * s)
    fill:SetVertexColor(h.matrixColor[1], h.matrixColor[2], h.matrixColor[3], 1)
    Track(self, fill, h.atlas, { RectUV(h.matrixFill) })
    local frame = bar:CreateTexture(nil, "OVERLAY")
    frame:SetAllPoints(bar)
    Track(self, frame, h.atlas, "bar_frame_matrix")
    local mark = bar:CreateTexture(nil, "OVERLAY")
    mark:SetSize(h.matrixMarker, h.matrixMarker)
    mark:SetPoint("CENTER", bar, "TOPLEFT", (win[1] + win[3] / 2) * s, -(win[2] + win[4] / 2) * s)
    Track(self, mark, h.atlas, "bar_segment_marker")
    mark:Hide()
    bar.fill, bar.frame, bar.mark, bar.fillW = fill, frame, mark, win[3] * s
    return bar
end

--- Boss-LP-Balken (4K.6, Vertrag §7.6; Grafik 3.6): verwundbare LP der Phase, Phasenmarken, Name. Liest Boss.Bar.
function R:_CreateBossBar(hud, field)
    local h = H()
    local win = h.bossWin
    local s = CFG.bossbar_w / win[3]
    local bar = CreateFrame("Frame", nil, hud)
    bar:SetSize(win.w * s, win.h * s)
    bar:SetPoint("TOP", field, "TOP", 0, CFG.bossbar_y)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", bar, "TOPLEFT", win[1] * s, -win[2] * s)
    bg:SetSize(CFG.bossbar_w, CFG.bossbar_h)
    bg:SetColorTexture(unpack(CFG.bossbar_bg))
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", bar, "TOPLEFT", win[1] * s, -win[2] * s)
    fill:SetSize(CFG.bossbar_w, CFG.bossbar_h)
    Track(self, fill, h.atlas, { RectUV(h.bossFill) })
    bar.fill = fill
    -- Kommandantenpaar (9.3, E-9-4): zweite Hälfte und Trennstrich; im Bosskampf ausgeblendet
    local half = floor((CFG.bossbar_w - CFG.bossbar_gap) / 2)
    local fill2 = bar:CreateTexture(nil, "ARTWORK")
    fill2:SetPoint("TOPLEFT", bar, "TOPLEFT", win[1] * s + CFG.bossbar_w - half, -win[2] * s)
    fill2:SetSize(half, CFG.bossbar_h)
    Track(self, fill2, h.atlas, { RectUV(h.bossFill) })
    fill2:Hide()
    bar.fill2, bar.half = fill2, half
    local div = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    div:SetPoint("TOPLEFT", bar, "TOPLEFT", win[1] * s + half, -win[2] * s)
    div:SetSize(CFG.bossbar_w - 2 * half, CFG.bossbar_h)
    div:SetColorTexture(unpack(CFG.bossbar_bg))
    div:Hide()
    bar.div = div
    bar.frame = Track(self, bar:CreateTexture(nil, "OVERLAY"), h.atlas, "bar_frame_boss")
    bar.frame:SetAllPoints(bar)
    bar.marker = bar:CreateTexture(nil, "OVERLAY")
    bar.marker:SetSize(CFG.bossbar_marker, CFG.bossbar_marker)
    bar.marker:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", win[1] * s, 0)
    Track(self, bar.marker, h.atlas, "boss_marker")
    bar.name = Text(bar, "GameFontNormalSmall", "LEFT", bar.marker, "RIGHT", 3, 0)
    bar.pips = {}
    for i = 1, 6 do
        local t = bar:CreateTexture(nil, "OVERLAY")
        t:SetSize(CFG.bossbar_pip, CFG.bossbar_pip)
        Track(self, t, h.atlas, "phase_pip")
        t:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", -win[1] * s - (i - 1) * (CFG.bossbar_pip + 3), 2)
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
    self._pipState, self._puState, self._matrixState = {}, {}, {}
    if self._bossBar then self._bossBar._w, self._bossBar._sealed, self._bossBar._id = nil, nil, nil end
end

function R:_HudLeave()
    if not self._hudTex then return end
    for _, e in ipairs(self._hudTex) do e[1]:SetTexture(nil) end
    self._hudIn = false
    for _, row in pairs(self._pips or {}) do for i = 1, #row do row[i]:Hide() end end
    for _, s in ipairs(self._puSlots or {}) do s.icon:Hide(); s.secs:SetText(""); s.text, s.kind = nil, nil end
    if self._matrixBar then self._matrixBar.mark:Hide() end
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

--- Pipreihe: value volle, bis maxValue leere, Rest versteckt; Reihe mittig unter dem Label.
function R:_DrawPips(row, value, maxValue)
    local h = H()
    local nmax = min(maxValue, h.pipMax)
    local key = value * 100 + nmax
    if self._pipState[row.kind] == key then return end
    self._pipState[row.kind] = key
    local full, empty = row.kind .. "_pip_full", row.kind .. "_pip_empty"
    local x0 = -(nmax * h.pip + (nmax - 1) * h.pipGap) / 2 + h.pip / 2
    for i = 1, h.pipMax do
        local t = row[i]
        if i <= nmax then
            t:SetTexCoord(CellUV(h.atlas, i <= value and full or empty))
            t._full = i <= value
            t:SetPoint("TOP", row.anchor, "BOTTOM", x0 + (i - 1) * (h.pip + h.pipGap), -2)
            t:Show()
        else
            t._full = nil
            t:Hide()
        end
    end
end

--- Matrixleiste: Füllung (Ladungen + Ladefortschritt) / maxCharges, Segmentmarke bei zwei Ladungen.
function R:_DrawMatrix(p, t)
    local h, bar = H(), self._matrixBar
    local ratio = max(0, min(1, (p.charges + (p.charges < p.maxCharges and p.charge or 0)) / p.maxCharges))
    local w = floor(bar.fillW * ratio + 0.5)
    local st = self._matrixState
    if st.w ~= w then
        st.w = w
        if w <= 0 then bar.fill:Hide()
        else
            bar.fill:SetWidth(w)
            bar.fill:SetTexCoord(RectUV(h.matrixFill, w / bar.fillW))
            bar.fill:Show()
        end
        bar._w = w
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
                if state == 2 then t:SetVertexColor(1, 0.8, 0.3, 1)
                elseif state == 1 then t:SetVertexColor(0.5, 0.5, 0.55, 0.9)
                else t:SetVertexColor(0.25, 0.25, 0.3, 0.6) end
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
    self:_SetHud("score", tostring(st.score.score))
    self:_SetHud("time", string.format("%d", floor(st.time)))
    self:_SetHud("hull", string.format("%d/%d", p.hull, p.hullMax))
    self:_SetHud("shield", string.format("%d/%d", p.shield, p.shieldMax))
    self:_SetHud("matrix", string.format("%d · %d%%", p.charges, floor(p.charge * 100)))
    self:_DrawPips(self._pips.hull, p.hull, p.hullMax)
    self:_DrawPips(self._pips.shield, p.shield, p.shieldMax)
    self:_DrawMatrix(p, t)
    self:_DrawPowerups(p)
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

--[[
    ArcadiaNexus – Gamepad-Fokus-Navigation
    UI/Core/GamepadFocus.lua

    Roadmap 1.5, Schritt 6.6 (docs/rebuild/PLAN_ROADMAP_1.5.md, Abschnitt 9.5; Entscheidungen G-6 bis G-8).
    Wie auf Konsolen: Ein Leuchtrahmen liegt auf einem anklickbaren Element des Spielfensters (bzw. des obersten
    offenen Dialogs). Steuerkreuz/Stick bewegt ihn räumlich zum nächsten Element in der gedrückten Richtung,
    Kreuz/A klickt (links), Viereck/X klickt rechts, Kreis/B = „Zurück“ (bricht eine Navigations-Rückfrage ab; verlässt
    nie das Spiel).

    Gesteuert von UI/Core/GamepadInput.lua: aktiv für Spiele ohne Gamepad-Aktionen, für Aktionsspiele außerhalb einer
    laufenden Runde und bei offenem Dialog (G-7). Der Rahmen erscheint erst nach dem ersten Druck, damit
    Mausspieler nichts davon sehen.

    Kandidaten: sichtbare, aktivierte, mausaktive Buttons mit OnClick-Skript (Größe ≥ 6 px, nicht durchsichtig).
    Beim Wechsel bekommt das Element OnEnter, das vorherige OnLeave (Hover wie mit der Maus).
    Spiel-Hinweise in RegisterGame{ input = { focus = { … } } }:
        exclude = function(frame) → bool        Elemente ausschließen
        actions = { { id, pad, labelKey, run } } Zusatztasten im Fokusmodus (z. B. Drehen)
        back    = function()                     Kreis, wenn keine Navigations-Rückfrage offen ist
        preferred = function() → frame          Ziel, sobald es anklickbar wird, und Ersatz bei verschwundenem Ziel
        root    = function() → frame|nil         eigener Bereich (z. B. Ziffernfeld), solange sichtbar
        when    = function() → bool              Fokus auch während der Runde (z. B. Joker-Farbwahl), GamepadInput
    Dropdowns (UI.CreateSimpleDropdown, Methode _padCycle): Kreuz startet den Wählmodus (blauer Rahmen), Richtungen
    schalten den Wert, Kreuz/Kreis beenden ihn; Viereck schaltet direkt eins weiter.
    Eingabefelder (EditBox): Kreuz öffnet die Bildschirmtastatur (UI/Core/GamepadKeyboard.lua).
    Frames/Buttons ohne OnClick, aber mit OnMouseUp (Solitaire-Karten) sind Ziele; Kreuz = OnMouseDown + OnMouseUp.
    „Aufnehmen/Ablegen“ (6.6.5) ist damit der vorhandene Klick-Weg der Spiele (Klick wählt, zweiter Klick legt ab).
    Dialoge können _padStart (Startelement), _padBack (Kreis) und _padRClick (Viereck) setzen.
    _padScroll(delta) (hoch = 1, runter = -1) scrollt Text, wenn in dieser Richtung kein Element mehr liegt.
    _padRead(richtung, element) → true: Der Dialog hat selbst gescrollt (langer Text unter dem gewählten Element); die Wahl
    bleibt, auch wenn das Element dabei aus dem Bild rutscht.
    Verschwindet das gewählte Element, wählt der Rahmen das bevorzugte Element, sonst das Element nächst der letzten
    Position. Richtungswahl bevorzugt Elemente im „Strahl“ (quer überlappend), siehe GF.Nearest.
    Spielebibliothek Schritt 6 (docs/rebuild/PLAN_SPIELEBIBLIOTHEK.md, B-17): Liegt das gewählte Element in einem
    ScrollFrame, wird es beim Wählen ins Bild gescrollt (GF.ScrollIntoView). Ziele außerhalb des sichtbaren Ausschnitts
    zählen weiter als Nachbarn. Der Rahmen wird am Ausschnitt abgeschnitten; scrollt der Spieler das Element mit der Maus
    hinaus, verschwindet er bis zum nächsten Druck (GF:_ScrolledAway). GF.AddExtra(fn) meldet Ziele außerhalb der Wurzel an (Knopf „« Bibliothek“ über dem
    Spielfenster); sie zählen nur, solange kein Dialog und kein spieleigener Bereich die Wurzel ist.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI = ArcadiaNexus.UI

local GF = {}
UI.GamepadFocus = GF

--- Feste Belegung der Fokus-Navigation (Pad-Taste → Befehl).
GF.BUTTONS = {
    PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT",
    PAD1 = "CLICK", PAD3 = "RCLICK", PAD2 = "BACK",
}
GF.MIN_SIZE = 6
GF.CROSS_WEIGHT = 2.5   -- Abweichung quer zur Richtung zählt stärker als der Abstand in Richtung

GF._root = nil        -- Spielfenster
GF._decl = nil        -- input-Deklaration des Spiels (optional, für focus.exclude)
GF._active = false
GF._shown = false     -- Rahmen sichtbar (erst nach dem ersten Druck)
GF._current = nil
GF._extras = {}       -- fn() → frame|nil: zusätzliche Ziele neben der Wurzel (GF.AddExtra)
GF.SCROLL_MARGIN = 6  -- Abstand zum Rand des sichtbaren Ausschnitts nach dem Scrollen
GF.CLIP_MARGIN = 6    -- so weit darf der Rahmen über den Ausschnitt ragen (er liegt 4 px um das Element)

--- Aktionstabelle für GamepadInput: { [padTaste] = action } mit eigenem Sender. Zusatztasten eines Spiels
--- (input.focus.actions = { { id, pad, labelKey?, run = function() } }) kommen dazu, ohne die festen Tasten zu ersetzen.
function GF.Map(decl)
    local map = {}
    for button, cmd in pairs(GF.BUTTONS) do
        map[button] = { id = "FOCUS_" .. cmd, key = cmd, focus = true,
            _send = function(down) if down then GF:Command(cmd) end end }
    end
    local extra = decl and decl.focus and decl.focus.actions
    for _, a in ipairs(extra or {}) do
        if not map[a.pad] then
            map[a.pad] = { id = a.id, key = a.id, focus = true, labelKey = a.labelKey,
                _send = function(down) if down and GF._active then a.run(); GF:_Place() end end }
        end
    end
    return map
end

-- ── Kandidaten ───────────────────────────────────────────────

local function Center(f)
    local l, b, w, h = f:GetRect()
    if not l then return nil end
    local s = f.GetEffectiveScale and f:GetEffectiveScale() or 1
    return (l + w / 2) * s, (b + h / 2) * s, w * s, h * s
end

--- Element reagiert auf Loslassen der Maus statt auf Klick (Solitaire-Karten, ATG-Adoptionskarten/Stallzeilen).
--- Nur Frames und Buttons – Modelle (Drehen per Ziehen) bleiben außen vor.
local function MouseUpOnly(f, kind)
    return (kind == "Frame" or kind == "Button") and not f._padPressVisual and f.GetScript ~= nil
        and f:GetScript("OnClick") == nil and f:GetScript("OnMouseUp") ~= nil
end
GF.MouseUpOnly = MouseUpOnly

local function Usable(f)
    if not (f.IsVisible and f:IsVisible()) then return false end
    if f.IsEnabled and not f:IsEnabled() then return false end
    if f.IsMouseEnabled and not f:IsMouseEnabled() then return false end
    local kind = f.GetObjectType and f:GetObjectType()
    if not (f._padCycle or kind == "EditBox" or MouseUpOnly(f, kind) or f.GetScript and f:GetScript("OnClick")) then
        return false
    end
    if f.GetEffectiveAlpha and f:GetEffectiveAlpha() < 0.05 then return false end
    local _, _, w, h = Center(f)
    return w ~= nil and w >= GF.MIN_SIZE and h >= GF.MIN_SIZE
end

--- Wurzel der Suche: oberster offener Dialog, sonst ein spieleigener Bereich (input.focus.root, z. B. das
--- Sudoku-Ziffernfeld), sonst das Spielfenster.
function GF:Root()
    local top = UI.TopInputOverlay and UI.TopInputOverlay()
    if top then return top end
    local fn = self._decl and self._decl.focus and self._decl.focus.root
    if fn then
        local ok, f = ArcadiaNexus.SafeCall("GamepadFocus", fn)
        if ok and f and f.IsVisible and f:IsVisible() then return f end
    end
    return self._root
end

--- Zusatzziel außerhalb der Wurzel anmelden: fn() → frame|nil (nur wenn es gerade gilt).
function GF.AddExtra(fn)
    GF._extras[#GF._extras + 1] = fn
end

--- Aktuell gültige Zusatzziele: nur, wenn die Wurzel das Spielfenster bzw. die Bibliothek selbst ist.
function GF:_ExtraFrames()
    local out = {}
    if not self._root or self:Root() ~= self._root then return out end
    for _, fn in ipairs(self._extras) do
        local ok, f = ArcadiaNexus.SafeCall("GamepadFocus", fn)
        if ok and f and f ~= self._root then out[#out + 1] = f end
    end
    return out
end

--- Alle anklickbaren Elemente unter der Wurzel.
function GF:Collect()
    local root = self:Root()
    local out = {}
    if not root then return out end
    local exclude = self._decl and self._decl.focus and self._decl.focus.exclude
    -- Flächige Klickfänger (OnMouseUp über halbem Fenster, z. B. BubbleShooter-Zielfläche) sind keine Ziele.
    local _, _, rw, rh = Center(root)
    local bigArea = rw and rw * rh * 0.5
    local function walk(f)
        if f == self._frame or not (f.IsVisible and f:IsVisible()) then return end
        local kind = f.GetObjectType and f:GetObjectType()
        local big = false
        if bigArea and MouseUpOnly(f, kind) then
            local _, _, w, h = Center(f)
            big = w ~= nil and w * h >= bigArea
        end
        local at
        if (kind == "Button" or kind == "CheckButton" or kind == "EditBox" or f._padCycle
                or kind == "Frame" and MouseUpOnly(f, kind))
            and not big and Usable(f) and not (exclude and exclude(f)) then
            out[#out + 1] = f
            at = #out
        end
        for _, child in ipairs({ f:GetChildren() }) do walk(child) end
        -- Loslassen-Element mit eigenen Zielen darin ist ein Container (Spielfeld unter Kampagnenkarte), kein Ziel.
        if at and #out > at and MouseUpOnly(f, kind) then table.remove(out, at) end
    end
    walk(root)
    for _, f in ipairs(self:_ExtraFrames()) do walk(f) end
    return out
end

--- Startelement: oben links (größte y, dann kleinste x).
local function First(list)
    local best, bx, by
    for _, f in ipairs(list) do
        local x, y = Center(f)
        if x and (not best or y > by + 4 or (math.abs(y - by) <= 4 and x < bx)) then best, bx, by = f, x, y end
    end
    return best
end

--- Element, dessen Mitte einem Punkt am nächsten liegt (Ersatz, wenn das gewählte Element verschwindet).
local function Closest(list, px, py)
    local best, bestD
    for _, f in ipairs(list) do
        local x, y = Center(f)
        if x then
            local d = (x - px) ^ 2 + (y - py) ^ 2
            if not bestD or d < bestD then best, bestD = f, d end
        end
    end
    return best
end
GF.Closest = Closest

--- Überlappung zweier Spannen [a1,a2] und [b1,b2].
local function Overlap(a1, a2, b1, b2) return math.min(a2, b2) - math.max(a1, b1) end

--- Nächstes Element in Richtung dir ("UP"/"DOWN"/"LEFT"/"RIGHT") von from aus, sonst nil.
--- Zuerst zählen Elemente im „Strahl“ (überlappen quer zur Richtung mit from): das nächste davon in Richtung.
--- Erst wenn keines im Strahl liegt, entscheidet Abstand + gewichtete Querabweichung. So bleiben schmale oder
--- versetzte Elemente erreichbar (Backgammon-Bar zwischen zwei Punktreihen, Befund 2026-11-18).
function GF.Nearest(list, from, dir)
    local fx, fy, fw, fh = Center(from)
    if not fx then return nil end
    local horizontal = dir == "LEFT" or dir == "RIGHT"
    local best, bestScore, bestBeam
    for _, f in ipairs(list) do
        if f ~= from then
            local x, y, w, h = Center(f)
            local dx, dy = x - fx, y - fy
            local along, cross
            if dir == "RIGHT" then along, cross = dx, dy
            elseif dir == "LEFT" then along, cross = -dx, dy
            elseif dir == "UP" then along, cross = dy, dx
            else along, cross = -dy, dx end
            if along > 1 then
                local ov
                if horizontal then ov = Overlap(fy - fh / 2, fy + fh / 2, y - h / 2, y + h / 2)
                else ov = Overlap(fx - fw / 2, fx + fw / 2, x - w / 2, x + w / 2) end
                local beam = ov > 2
                local score = beam and (along + 0.01 * math.abs(cross)) or (along + GF.CROSS_WEIGHT * math.abs(cross))
                if not best or (beam and not bestBeam) or (beam == bestBeam and score < bestScore) then
                    best, bestScore, bestBeam = f, score, beam
                end
            end
        end
    end
    return best
end

-- ── Rahmen ───────────────────────────────────────────────────

function GF:_Frame()
    if self._frame then return self._frame end
    -- Der Rahmen liegt über allem und wird darum nicht vom ScrollFrame abgeschnitten; das übernimmt dieser Halter.
    local clip = CreateFrame("Frame", nil, UIParent)
    clip:SetFrameStrata("TOOLTIP")
    clip:SetClipsChildren(true)
    self._clip = clip
    local f = CreateFrame("Frame", nil, clip, "BackdropTemplate")
    -- Oberste Ebene: Dialoge (z. B. Ergebnisdialog) liegen auf FULLSCREEN_DIALOG mit hohem Level und dunklem
    -- Hintergrund; auf derselben Ebene wurde der Rahmen verdeckt (Befund 2026-11-18).
    f:SetFrameStrata("TOOLTIP")
    f:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
    f:SetBackdropBorderColor(1, 0.82, 0, 1)
    f:EnableMouse(false)
    f:Hide()
    local glow = f:CreateTexture(nil, "BACKGROUND")
    glow:SetAllPoints(f)
    glow:SetColorTexture(1, 0.82, 0, 0.12)
    -- Ziel verschwunden (Brett neu gezeichnet, Dialog zu): nächstbestes Element wählen.
    f:SetScript("OnUpdate", function() GF:_Follow() end)
    self._frame = f
    return f
end

-- Hover nachbilden (Schritt 6.6.2): Das Spiel bekommt OnEnter/OnLeave wie mit der Maus (Karte anheben, Spalte
-- markieren, Platzierungsvorschau, Tooltip). Fehler im Skript des Spiels werden protokolliert, nie weitergereicht.
local function Hover(f, event)
    local fn = f and f.GetScript and f:GetScript(event)
    if not fn then return end
    local ok, err = pcall(fn, f, event == "OnEnter" and true or nil)
    if not ok and GH_LogError then GH_LogError("GamepadFocus", event .. ": " .. tostring(err)) end
end

function GF:_SetHover(target)
    if target == self._hovered then return end
    if self._hovered then Hover(self._hovered, "OnLeave") end
    self._hovered = target
    if target then Hover(target, "OnEnter") end
end

--- Nächster ScrollFrame über f (oder nil).
local function ScrollParent(f)
    local p = f.GetParent and f:GetParent()
    while p do
        if p.GetObjectType and p:GetObjectType() == "ScrollFrame" then return p end
        p = p.GetParent and p:GetParent()
    end
    return nil
end

--- Element in den sichtbaren Ausschnitt seines ScrollFrames scrollen (B-17). Rückgabe: true, wenn gescrollt wurde.
function GF.ScrollIntoView(t)
    local sf = t and ScrollParent(t)
    if not (sf and sf.GetVerticalScroll and sf.SetVerticalScroll) then return false end
    local _, sy, _, sh = Center(sf)
    local _, ty, _, th = Center(t)
    if not (sy and ty) then return false end
    -- Center liefert Mitten; Ober-/Unterkante daraus (effektive Skala ist schon eingerechnet).
    local top, bottom = sy + sh / 2, sy - sh / 2
    local ttop, tbottom = ty + th / 2, ty - th / 2
    local s = (sf.GetEffectiveScale and sf:GetEffectiveScale()) or 1
    local m = GF.SCROLL_MARGIN * s
    local delta = 0
    if ttop > top - m then
        delta = -(ttop - top + m)
    elseif tbottom < bottom + m then
        delta = (bottom + m) - tbottom
    end
    if delta == 0 then return false end
    local cur = sf:GetVerticalScroll() or 0
    local max = sf.GetVerticalScrollRange and sf:GetVerticalScrollRange() or math.huge
    local new = math.max(0, math.min(max, cur + delta / s))
    if new == cur then return false end
    sf:SetVerticalScroll(new)
    return true
end

--- Halter auf den Ausschnitt des Elements legen und merken, wo es darin liegt.
function GF:_Anchor(t)
    local sf = ScrollParent(t)
    self._clip:ClearAllPoints()
    self._scroll = nil
    if not sf then self._clip:SetAllPoints(UIParent); return end
    local m = GF.CLIP_MARGIN
    self._clip:SetPoint("TOPLEFT", sf, "TOPLEFT", -m, m)
    self._clip:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", m, -m)
    local child = sf.GetScrollChild and sf:GetScrollChild()
    if not (child and sf.GetVerticalScroll) then return end
    local _, cy, _, ch = Center(child)
    local _, ty = Center(t)
    if cy and ty then
        self._scroll = { sf = sf, child = child, at = sf:GetVerticalScroll() or 0, depth = cy + ch / 2 - ty }
    end
end

--- Hat der Spieler das gewählte Element aus dem Ausschnitt gescrollt (Mitte nicht mehr im Bild)? Gerechnet wird mit dem
--- gemerkten Platz im Inhalt: Raster vergeben Rahmen außerhalb des Bilds neu, das Element kann schon woanders stehen.
function GF:_ScrolledAway()
    local s = self._scroll
    if not s or s.sf:GetVerticalScroll() == s.at then return false end
    local _, sy, _, sh = Center(s.sf)
    local _, cy, _, ch = Center(s.child)
    if not (sy and cy) then return false end
    return math.abs(cy + ch / 2 - s.depth - sy) > sh / 2
end

function GF:_Place()
    local f, t = self:_Frame(), self._current
    self:_SetHover(self._active and self._shown and t or nil)
    if not (self._active and self._shown and t) then f:Hide(); return end
    GF.ScrollIntoView(t)
    self._lastX, self._lastY = Center(t)
    self:_Anchor(t)
    -- Wählmodus eines Dropdowns: blauer Rahmen.
    if self._editing then f:SetBackdropBorderColor(0.3, 0.75, 1, 1) else f:SetBackdropBorderColor(1, 0.82, 0, 1) end
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", t, "TOPLEFT", -4, 4)
    f:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 4, -4)
    f:Show()
end

function GF:_Valid(f) return f ~= nil and Usable(f) and self:_InRoot(f) end

--- Vom Spiel bevorzugtes Element (input.focus.preferred), nur wenn es gerade anklickbar ist.
function GF:_Preferred()
    local fn = self._decl and self._decl.focus and self._decl.focus.preferred
    if not fn then return nil end
    local ok, f = ArcadiaNexus.SafeCall("GamepadFocus", fn)
    if ok and f and self:_Valid(f) and not (self._decl.focus.exclude and self._decl.focus.exclude(f)) then return f end
    return nil
end

--- Ersatz, wenn das gewählte Element nicht mehr anklickbar ist: bevorzugtes Element des Spiels, sonst das
--- Element nächst der letzten Rahmenposition, sonst oben links. Früher immer oben links – bei Ludo sprang der
--- Rahmen zwischen den Zügen auf „Beenden“ (Befund 2026-11-18).
function GF:_Fallback(list)
    -- Dialog mit eigenem Startelement (Bildschirmtastatur: „A“).
    local root = self:Root()
    if root and root._padStart and self:_Valid(root._padStart) then return root._padStart end
    local pref = self:_Preferred()
    if pref then return pref end
    if self._lastX then
        local near = Closest(list, self._lastX, self._lastY)
        if near then return near end
    end
    return First(list)
end

function GF:_Follow()
    if self:_ScrolledAway() then
        -- Wie vor dem ersten Druck: Der nächste zeigt nur den Rahmen, auf dem Element nächst der letzten Position.
        self._shown, self._editing, self._current = false, nil, nil
        self:_Place()
        return
    end
    if self._editing and not (self._editing == self._current and self:_Valid(self._current)) then
        self._editing = nil
        self:_Place()
    end
    -- Ein (anderes) bevorzugtes Element wird anklickbar (Ludo: Würfel zu Beginn des eigenen Zugs, danach die erste
    -- ziehbare Figur) → Rahmen springt hin. Solange es dasselbe bleibt, darf der Spieler frei weiterwandern.
    local pref = self:_Preferred()
    local became = pref ~= nil and pref ~= self._prefWas
    self._prefWas = pref
    if became and self._current ~= pref then
        self._current = pref
        self:_Place()
        return
    end
    if self:_Valid(self._current) then return end
    self._current = self:_Fallback(self:Collect())
    self:_Place()
end

--- Liegt f in ancestor (oder ist es selbst)? Für focus.exclude.
function GF.Within(f, ancestor)
    local p = f
    while p do
        if p == ancestor then return true end
        p = p.GetParent and p:GetParent()
    end
    return false
end

function GF:_InRoot(f)
    local roots = { self:Root() }
    for _, x in ipairs(self:_ExtraFrames()) do roots[#roots + 1] = x end
    local p = f
    while p do
        for _, r in ipairs(roots) do if p == r then return true end end
        p = p.GetParent and p:GetParent()
    end
    return false
end

-- ── Steuerung ────────────────────────────────────────────────

function GF:SetRoot(frame, decl)
    if frame ~= self._root then self._current, self._lastX, self._lastY, self._prefWas = nil, nil, nil, nil end
    self._root, self._decl = frame, decl
end

--- Fokus-Navigation an/aus (von GamepadInput je nach Modus).
function GF:SetActive(on)
    on = on and self._root ~= nil or false
    if on == self._active then return end
    self._active = on
    if not on then self._shown, self._editing = false, nil end
    self:_Place() -- beim Ausschalten auch OnLeave des zuletzt gewählten Elements
end

function GF:Command(cmd)
    if not self._active then return end
    local list = self:Collect()
    if not self:_Valid(self._current) then self._current = self:_Fallback(list) end
    if not self._shown then
        -- Erster Druck zeigt nur den Rahmen; Bewegen/Klicken erst ab dem zweiten (Spieler sieht, wo er ist).
        self._shown = true
        self:_Place()
        if cmd ~= "BACK" then return end
    end
    if self._editing then
        -- Wählmodus (Dropdown): Richtungen schalten den Wert, Kreuz/Kreis beenden.
        local t = self._editing
        if cmd == "LEFT" or cmd == "UP" then t:_padCycle(-1)
        elseif cmd == "RIGHT" or cmd == "DOWN" then t:_padCycle(1)
        elseif cmd == "CLICK" or cmd == "BACK" then self._editing = nil end
        self:_Place()
        return
    end
    if cmd == "UP" or cmd == "DOWN" or cmd == "LEFT" or cmd == "RIGHT" then
        local root = self:Root()
        if root and root._padRead and root._padRead(cmd, self._current) then
            local s = self._scroll
            if s then s.at = s.sf:GetVerticalScroll() or 0 end -- gewollt gescrollt, nicht „weggescrollt“
            return
        end
        local nxt = self._current and GF.Nearest(list, self._current, cmd)
        if nxt then
            self._current = nxt
        elseif root and root._padScroll and (cmd == "UP" or cmd == "DOWN") then
            root._padScroll(cmd == "UP" and 1 or -1)
        end
    elseif cmd == "RCLICK" and self:Root() and self:Root()._padRClick then
        self:Root()._padRClick() -- Dialog-eigenes Viereck (Bildschirmtastatur: Löschen)
    elseif cmd == "CLICK" or cmd == "RCLICK" then
        local t = self._current
        if t and Usable(t) then
            if t:GetObjectType() == "EditBox" then
                -- Eingabefeld: Bildschirmtastatur (UI/Core/GamepadKeyboard.lua) öffnen.
                if cmd == "CLICK" and UI.GamepadKeyboard then UI.GamepadKeyboard:Open(t) end
            elseif t._padCycle then
                -- Dropdown: Kreuz = Wählmodus, Viereck = direkt eins weiter.
                if cmd == "CLICK" then self._editing = t else t:_padCycle(1) end
            elseif MouseUpOnly(t, t:GetObjectType()) then
                -- Klick nachbilden: Drücken, sofort Loslassen (Spiel wertet das als Klick, nicht als Ziehen).
                local mb = cmd == "CLICK" and "LeftButton" or "RightButton"
                for _, ev in ipairs({ "OnMouseDown", "OnMouseUp" }) do
                    local fn = t:GetScript(ev)
                    if fn then
                        local ok, err = pcall(fn, t, mb)
                        if not ok and GH_LogError then GH_LogError("GamepadFocus", ev .. ": " .. tostring(err)) end
                    end
                end
            else
                -- Während des Klicks meldet GF.IsPadClick() true: Spiele, die die Mausposition prüfen (BubbleShooter
                -- „Cursor im Kreis“), lassen den Gamepad-Klick durch.
                GF._padClicking = true
                local ok, err = pcall(t.Click, t, cmd == "CLICK" and "LeftButton" or "RightButton")
                GF._padClicking = false
                if not ok and GH_LogError then GH_LogError("GamepadFocus", "Click: " .. tostring(err)) end
            end
        end
    elseif cmd == "BACK" and self:Root() and self:Root()._padBack then
        self:Root()._padBack() -- Dialog-eigenes Kreis (Bildschirmtastatur: Abbrechen)
    elseif cmd == "BACK" then
        -- Zuerst eine Navigations-Rückfrage, dann das Spiel (input.focus.back, z. B. Auswahl aufheben).
        local Nav = UI.Navigation
        local handled = Nav and Nav.Cancel and Nav.Cancel()
        local back = self._decl and self._decl.focus and self._decl.focus.back
        if not handled and back then
            local ok, err = pcall(back)
            if not ok and GH_LogError then GH_LogError("GamepadFocus", "back: " .. tostring(err)) end
        end
    end
    self:_Place()
end

--- Rahmen gezielt auf ein Element setzen (z. B. zurück aufs Eingabefeld nach der Bildschirmtastatur).
function GF:SetCurrent(f)
    self._current = f
    self:_Place()
end

--- Baut fn den Inhalt von area neu auf (Zeilen aus einem Pool), bleibt der Rahmen an seiner Stelle statt an der Zeile:
--- Der Pool vergibt sie danach irgendwohin.
function GF:KeepPlace(area, fn)
    local t = self._current
    if not (self._active and self._shown and t and GF.Within(t, area)) then return fn() end
    local x, y = Center(t)
    self:_SetHover(nil)
    fn()
    if x then
        local near = {}
        for _, f in ipairs(self:Collect()) do if GF.Within(f, area) then near[#near + 1] = f end end
        self._current = Closest(near, x, y) or t
    end
    self:_Place()
end

function GF.Current() return GF._current end
function GF.IsPadClick() return GF._padClicking == true end
function GF.IsShown() return GF._active and GF._shown end

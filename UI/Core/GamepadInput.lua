--[[
    ArcadiaNexus – Gamepad-Eingabe für Spiele
    UI/Core/GamepadInput.lua

    Roadmap 1.5, Schritt 6.2 (docs/rebuild/PLAN_ROADMAP_1.5.md, Abschnitt 9.4). Native WoW-Schnittstelle, ohne ConsolePort.

    Ablauf:
        - Aktiv, solange das Spielfenster eines Spiels mit RegisterGame{ input } sichtbar ist (Fokusmodus meldet das),
          das Gamepad in WoW eingeschaltet ist (CVar GamePadEnable) und die Einstellung padEnabled nicht aus ist.
        - Pad-Taste → Aktion (eigene Belegung aus InputBindingStore, sonst action.pad) → input.send(action.key, down):
          das Spiel bekommt dieselbe Taste wie von der Tastatur.
        - Abfangen über OVERRIDE-BINDUNGEN (wie der Fokusmodus): nur belegte Tasten werden auf einen unsichtbaren
          Button gebunden (Vorrang vor der WoW-Belegung), unbelegte bleiben bei WoW. Druck und Loslassen kommen als
          OnClick(self, padTaste, down). Kein SetPropagateKeyboardInput im laufenden Betrieb: das ist im Kampf
          geschützt (ADDON_ACTION_BLOCKED, Befund 2026-11-16). Bindungen ändern sich nur außerhalb des Kampfes;
          im Kampf wird bis PLAYER_REGEN_ENABLED gewartet.
        - Umschalttasten (G-5): WoW meldet Pad-Tasten, die als Shift/Strg/Alt emuliert werden
          (GamePadEmulateShift/Ctrl/Alt), als RSHIFT/RCTRL/RALT. Ein Tastatur-Rahmen hört nur mit (gibt alles weiter)
          und übersetzt diese Ereignisse zurück in die Pad-Taste. Emulierte Tasten werden nicht gebunden.
        - Linker Stick = Steuerkreuz (vier Richtungen, dominante Achse, Schwelle mit Hysterese). Eigener Rahmen, der
          Stick-Ereignisse nicht weitergibt (unterdrückt die Charakterbewegung, ingame bestätigt). Geschaltet über
          Show/Hide, damit das auch im Kampf sofort wirkt.
        - K-1 (docs/rebuild/PLAN_K1_ANALOGSTICK.md), opt-in: Spiele mit input.stick = { mode = "analog" | "8way",
          move = fn(x, y), inner?, outer? } bekommen in der laufenden Runde statt der vier Richtungen den Vektor:
          radiale Totzone (inner 0,15, outer 0,95), |v| ≤ 1; "8way" liefert −1/0/1 je Achse mit 10° Hysterese.
          move nur bei Änderung. (0, 0) bei Moduswechsel (Fokus-Navigation, Dialog), Verlassen, Neuaufbau und
          wenn das Steuerkreuz eine Richtung drückt (zuletzt aktive Quelle gilt). Fokus-Navigation bleibt bei vier
          Richtungen. Tastatur sieht GamepadInput nicht: Tasten und Stick verrechnet das Spiel selbst.
        - Offener Dialog (UI.IsInputOverlayOpen): nichts senden (gebundene Tasten bleiben gesperrt).
        - Beim Verlassen werden gehaltene Aktionen losgelassen (send(key, false)).
        - Ansicht „Bibliothek“ (PLAN_SPIELEBIBLIOTHEK Schritt 6, B-16): Ohne Spielfenster melden das Raster, das Tab „Sammlungen“, das Postfach und das
          Fenster „Was gibt's Neues?“ sich per GI:SetLibrarySource(quelle, frame, decl) an. Solange eine Quelle sichtbar
          ist, läuft die Fokus-Navigation mit ihr als Wurzel (nur Fokus-Befehle, keine Spielaktionen). Ein Spielfenster
          hat immer Vorrang. Listenansicht ohne Spiel: keine Quelle, Gamepad aus.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI = ArcadiaNexus.UI

local GI = {}
UI.GamepadInput = GI

GI.BUTTON_NAME = "ArcadiaNexusGamepadButton"
GI.MODIFIER_CVARS = { RSHIFT = "GamePadEmulateShift", RCTRL = "GamePadEmulateCtrl", RALT = "GamePadEmulateAlt" }
GI.STICK_PRESS = 0.5
GI.STICK_RELEASE = 0.35
GI.STICK_NAMES = { Left = true, Movement = true }
-- K-1: radiale Totzone und Acht-Richtungs-Hysterese (Grad hinter der Sektorgrenze).
GI.STICK_INNER = 0.15
GI.STICK_OUTER = 0.95
GI.SECTOR_HYSTERESIS = 10
GI.SECTOR_DIR = { { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 }, { 0, -1 }, { 1, -1 } }
GI.DPAD = { PADDUP = true, PADDDOWN = true, PADDLEFT = true, PADDRIGHT = true }

GI._gameId = nil
GI._decl = nil
GI._map = nil       -- alle gebundenen Tasten (Spielaktionen ∪ Fokus-Navigation); nil = Gamepad aus
GI._gameMap = nil   -- button → Spielaktion (leer bei Spielen ohne input)
GI._focusMap = nil  -- button → Fokus-Befehl (Schritt 6.6)
GI._focusOn = false
GI._down = {}       -- quelle ("PAD…", "K:PAD…", "S:PAD…") → action
GI._stickButton = nil
GI._bound = {}      -- aktuell gesetzte Override-Bindungen { [padTaste] = true }
GI._stickOn = false
GI._stickX, GI._stickY = 0, 0 -- zuletzt an input.stick.move gesendeter Vektor (K-1)
GI._stickFn = nil            -- move-Funktion, die ihn bekam (für das (0, 0) beim Abschalten)
GI._stickSector = nil        -- "8way": aktueller Sektor 0…7 (0 = rechts, gegen den Uhrzeigersinn)
GI._view = nil      -- Spielfenster laut Fokusmodus
GI._viewGameId = nil
GI._root = nil      -- aktuelle Wurzel der Fokus-Navigation (Spielfenster oder Bibliothek)
GI._library = {}    -- quelle → { frame, decl } (Raster, Sammlungen, Fenster „Was gibt's Neues?“)
GI._libraryOn = false
GI.LIBRARY_ORDER = { "grid", "collections", "profile", "history", "mail", "whatsnew" } -- Raster und Sammlungen zuerst (das Fenster liegt darüber als Dialog); Liste: nur das Fenster

local function InCombat() return InCombatLockdown and InCombatLockdown() end

--- Steuert das Gamepad gerade dieses Spiel? (Spiele zeigen damit z. B. Fokusanzeigen nur für Gamepad-Spieler.)
function GI.IsActiveFor(gameId)
    return GI._map ~= nil and GI._gameId == gameId
end

function GI.IsEnabled()
    local CS = ArcadiaNexus.ClientSettingsStore
    if CS and CS.GetFlag and CS.GetFlag("padEnabled", true) == false then return false end
    return not GetCVar or GetCVar("GamePadEnable") == "1"
end

--- Wirksame Belegung eines Spiels: { [button] = action } (eigene Belegung vor Standard, erste Aktion gewinnt).
function GI.BuildMap(gameId, decl)
    local overrides = ArcadiaNexus.InputBindingStore and ArcadiaNexus.InputBindingStore.Get(gameId) or {}
    local map = {}
    for _, action in ipairs(decl.actions) do
        local button = overrides[action.id]
        if button == nil then button = action.pad end
        if type(button) == "string" and map[button] == nil then map[button] = action end
    end
    return map
end

--- Pad-Taste, die WoW unter diesem Tastennamen als Umschalttaste meldet (RSHIFT → z. B. "PADLTRIGGER"), sonst nil.
function GI.ModifierButton(key)
    local cvar = GI.MODIFIER_CVARS[key]
    local value = cvar and GetCVar and GetCVar(cvar)
    return type(value) == "string" and value:match("^PAD") and value or nil
end

--- Ist diese Pad-Taste gerade als Umschalttaste emuliert? Dann zählen nur ihre Tastatur-Ereignisse.
function GI.IsEmulated(button)
    for key in pairs(GI.MODIFIER_CVARS) do
        if GI.ModifierButton(key) == button then return true end
    end
    return false
end

local function Send(action, down)
    local fn
    if action._send then
        fn = function() action._send(down) end
    elseif GI._decl then
        fn = function() GI._decl.send(action.key, down) end
    else
        return
    end
    local ok, err = pcall(fn)
    if not ok and GH_LogError then GH_LogError("GamepadInput", tostring(GI._gameId) .. ": " .. tostring(err)) end
end

--- Fokus-Navigation statt Spielaktionen (G-7): Spiel ohne Aktionen, offener Dialog oder keine laufende Runde.
function GI:_FocusMode()
    if not self._map then return false end
    if not (self._decl and self._decl.actions) then return true end
    if UI.IsInputOverlayOpen and UI.IsInputOverlayOpen() then return true end
    -- Spiel verlangt während der Runde zeitweise den Fokus (input.focus.when, z. B. Joker-Farbwahl in BubbleShooter).
    local when = self._decl.focus and self._decl.focus.when
    if when then
        local ok, yes = ArcadiaNexus.SafeCall("GamepadInput", when)
        if ok and yes then return true end
    end
    local GS = ArcadiaNexus.GameSession
    local cur = GS and GS.GetCurrent and GS:GetCurrent()
    return not (cur and cur.gameId == self._gameId)
end

function GI:_ActiveMap()
    if self:_FocusMode() then return self._focusMap or {} end
    return self._gameMap or {}
end

--- Moduswechsel (Runde beginnt/endet, Dialog auf/zu): gehaltene Aktionen loslassen, Fokus-Navigation umschalten.
function GI:_CheckMode()
    local focus = self:_FocusMode()
    if focus == self._focusOn then return end
    self._focusOn = focus
    self:ReleaseAll()
    local GF = UI.GamepadFocus
    if GF then GF:SetActive(focus) end
end

--- Druck einer Pad-Taste aus Quelle src (Bindung, Umschalttaste oder Stick). Rückgabe: true = gesendet.
function GI:Press(button, src)
    if not self._map then return false end
    self:_CheckMode()
    local action = self:_ActiveMap()[button]
    if not action then return false end
    src = src or button
    -- K-1: Das Steuerkreuz übernimmt die Bewegung vom Stick (zuletzt aktive Quelle gilt). Andere Tasten (Feuer …)
    -- lassen die Stick-Bewegung stehen.
    if src == button and GI.DPAD[button] then self:_StickZero() end
    if self._down[src] then
        -- Eine Pad-Taste meldet sich nicht zweimal, ohne losgelassen zu werden: das Loslassen wurde verpasst
        -- (Befund 2026-11-17: Dauerfeuer, danach keine Eingaben mehr). Erst loslassen, dann neu drücken.
        if src ~= button then return true end
        self:Release(button, src)
    end
    self._down[src] = action
    Send(action, true)
    return true
end

function GI:Release(button, src)
    src = src or button
    local action = self._down[src]
    if not action then return false end
    self._down[src] = nil
    Send(action, false)
    return true
end

GI.MODIFIER_DOWN = {
    RSHIFT = function() return IsShiftKeyDown and IsShiftKeyDown() end,
    RCTRL  = function() return IsControlKeyDown and IsControlKeyDown() end,
    RALT   = function() return IsAltKeyDown and IsAltKeyDown() end,
}

--- Gehaltene emulierte Tasten loslassen, deren Umschalttaste WoW nicht mehr als gedrückt meldet.
function GI:_CheckModifiers()
    self:_CheckMode()
    for src in pairs(self._down) do
        local button = type(src) == "string" and src:match("^K:(.+)$")
        if button then
            local held = false
            for key, isDown in pairs(GI.MODIFIER_DOWN) do
                if GI.ModifierButton(key) == button and isDown() then held = true end
            end
            if not held then self:Release(button, src) end
        end
    end
end

function GI:ReleaseAll()
    for src, action in pairs(self._down) do
        self._down[src] = nil
        Send(action, false)
    end
    self._stickButton = nil
    self:_StickZero()
end

-- ── Stick analog (K-1) ───────────────────────────────────────

--- Radiale Totzone: unter inner (0, 0), darüber Richtung erhalten und Betrag auf 0…1 zwischen inner und outer.
function GI.RadialDeadzone(x, y, inner, outer)
    x, y = tonumber(x) or 0, tonumber(y) or 0
    inner, outer = inner or GI.STICK_INNER, outer or GI.STICK_OUTER
    local m = math.sqrt(x * x + y * y)
    if m <= 0 or m < inner then return 0, 0 end
    local s = (m - inner) / (outer - inner)
    if s > 1 then s = 1 end
    return x / m * s, y / m * s
end

--- Acht-Richtungs-Sektor eines Vektors (0 = rechts, 2 = oben, gegen den Uhrzeigersinn) oder nil bei (0, 0).
--- last: bisheriger Sektor; er bleibt, bis der Winkel SECTOR_HYSTERESIS Grad hinter seiner Grenze liegt.
function GI.Sector8(x, y, last)
    x, y = x or 0, y or 0
    if x == 0 and y == 0 then return nil end
    local angle = math.deg(math.atan2(y, x)) % 360
    if last then
        local diff = math.abs(((angle - last * 45) + 540) % 360 - 180)
        if diff <= 22.5 + GI.SECTOR_HYSTERESIS then return last end
    end
    return math.floor((angle + 22.5) / 45) % 8
end

--- Achsen eines Sektors: −1/0/1 je Achse.
function GI.SectorVector(sector)
    local d = sector and GI.SECTOR_DIR[sector + 1]
    if not d then return 0, 0 end
    return d[1], d[2]
end

--- Vektor an input.stick.move, nur bei Änderung.
function GI:_SendStick(fn, x, y)
    if x == self._stickX and y == self._stickY then return end
    self._stickX, self._stickY, self._stickFn = x, y, fn
    local ok, err = pcall(fn, x, y)
    if not ok and GH_LogError then GH_LogError("GamepadInput", tostring(self._gameId) .. " stick: " .. tostring(err)) end
end

--- Stick-Bewegung beenden: genau ein move(0, 0), falls zuletzt etwas anderes gesendet wurde.
function GI:_StickZero()
    self._stickSector = nil
    local fn = self._stickFn
    if fn and (self._stickX ~= 0 or self._stickY ~= 0) then self:_SendStick(fn, 0, 0) end
end

--- Analoger Weg für Spiele mit input.stick (nur in der laufenden Runde, nicht in der Fokus-Navigation).
function GI:_OnStickAnalog(st, x, y)
    x, y = GI.RadialDeadzone(x, y, st.inner, st.outer)
    if st.mode == "8way" then
        self._stickSector = GI.Sector8(x, y, self._stickSector)
        x, y = GI.SectorVector(self._stickSector)
    end
    self:_SendStick(st.move, x, y)
end

-- ── Stick → Steuerkreuz ──────────────────────────────────────

local function StickButton(x, y, threshold)
    local ax, ay = math.abs(x or 0), math.abs(y or 0)
    if ax < threshold and ay < threshold then return nil end
    if ax >= ay then return x > 0 and "PADDRIGHT" or "PADDLEFT" end
    return y > 0 and "PADDUP" or "PADDDOWN"
end

function GI:OnStick(stick, x, y)
    if not GI.STICK_NAMES[stick] or not self._map then return end
    -- Moduswechsel zuerst: er lässt alles los (auch die Stick-Richtung), bevor die neue Richtung gesetzt wird.
    self:_CheckMode()
    -- K-1: Spiele mit input.stick bekommen in der Runde den Vektor statt PADD*-Drücken.
    local st = self._decl and self._decl.stick
    if st and not self._focusOn then return self:_OnStickAnalog(st, x, y) end
    local current = self._stickButton
    -- Hysterese: Neue Richtung erst ab STICK_PRESS; die aktuelle bleibt, solange die Auslenkung über STICK_RELEASE liegt.
    local want = StickButton(x, y, GI.STICK_PRESS)
    if not want and current and StickButton(x, y, GI.STICK_RELEASE) then want = current end
    if want == current then return end
    if current then self:Release(current, "S:" .. current) end
    self._stickButton = want
    if want then self:Press(want, "S:" .. want) end
end

-- ── Belegung ändern (Reiter „Gamepad“, Schritt 6.3) ──────────

local function InputOf(gameId)
    local GR = ArcadiaNexus.GameRegistry
    local info = gameId and GR and GR.GetById and GR.GetById(gameId)
    -- Nur Deklarationen mit Spielaktionen; reine Fokus-Hinweise haben nichts zu belegen.
    return info and info.input and info.input.actions and info.input or nil
end

--- Wirksame Belegung je Aktion: { [actionId] = "PAD…" | nil (frei) }.
function GI.Effective(gameId)
    local decl = InputOf(gameId)
    if not decl then return {} end
    local overrides = ArcadiaNexus.InputBindingStore.Get(gameId)
    local out = {}
    for _, a in ipairs(decl.actions) do
        local b = overrides[a.id]
        if b == nil then b = a.pad end
        out[a.id] = type(b) == "string" and b or nil
    end
    return out
end

--- Speichert die wirksame Taste einer Aktion; entspricht sie dem Standard, wird keine Überschreibung abgelegt.
local function StoreEffective(gameId, action, button)
    local value = button or false
    if (button or nil) == action.pad then value = nil end
    if value == false and action.pad == nil then value = nil end
    ArcadiaNexus.InputBindingStore.Set(gameId, action.id, value)
end

--- Belegt eine Aktion mit einer Pad-Taste. Hatte eine andere Aktion dieselbe Taste, bekommt sie die bisherige
--- Taste dieser Aktion (Tausch; war keine, ist sie danach frei). Rückgabe: true | false.
function GI:Assign(gameId, actionId, button)
    local decl = InputOf(gameId)
    if not decl or type(button) ~= "string" or not button:match("^PAD") then return false end
    local eff = GI.Effective(gameId)
    local target
    for _, a in ipairs(decl.actions) do if a.id == actionId then target = a end end
    if not target then return false end
    local old = eff[actionId]
    for _, a in ipairs(decl.actions) do
        if a.id ~= actionId and eff[a.id] == button then StoreEffective(gameId, a, old) end
    end
    StoreEffective(gameId, target, button)
    if gameId == self._gameId then self:Refresh() end
    return true
end

--- Aktion ohne Taste.
function GI:Unbind(gameId, actionId)
    local decl = InputOf(gameId)
    if not decl then return false end
    for _, a in ipairs(decl.actions) do
        if a.id == actionId then
            StoreEffective(gameId, a, nil)
            if gameId == self._gameId then self:Refresh() end
            return true
        end
    end
    return false
end

--- Standardbelegung eines Spiels wiederherstellen.
function GI:ResetGame(gameId)
    ArcadiaNexus.InputBindingStore.Reset(gameId)
    if gameId == self._gameId then self:Refresh() end
end

--- Blizzard-Symbol (Atlas) einer Pad-Taste für den angeschlossenen Controller, sonst nil.
function GI.ButtonAtlas(button)
    local text = button and GetBindingText and GetBindingText(button) or nil
    return type(text) == "string" and text:match("|A:([^:|]+)") or nil
end

-- ── Bindungen und Stick-Rahmen (nur außerhalb des Kampfes) ────

--- Tasten-Skripte des Mithörers (Umschalttasten L1/L2/R2 als RSHIFT/RCTRL/RALT), gesetzt in _SetupFrames.
function GI._OnModifierKeyDown(_, key)
    local button = GI._map and GI.ModifierButton(key)
    if button then GI:Press(button, "K:" .. button) end
end

function GI._OnModifierKeyUp(_, key)
    local button = GI.ModifierButton(key)
    if button then GI:Release(button, "K:" .. button) end
end

--- Gewünschte Bindungen: alle belegten Tasten des aktiven Spiels außer den emulierten Umschalttasten.
function GI:_WantedBindings()
    local want = {}
    for button in pairs(self._map or {}) do
        if not GI.IsEmulated(button) then want[button] = true end
    end
    return want
end

--- Weitergabe-Einstellungen der Rahmen, einmalig und nur außerhalb des Kampfes. Reihenfolge wichtig: erst
--- Weitergabe an, dann Tastatur an (ein neuer Rahmen gibt standardmäßig nichts weiter).
function GI:_SetupFrames()
    if self._framesReady or not self._keyFrame then return end
    if InCombat() then self._pending = true; return end
    local keys, stick = self._keyFrame, self._stickFrame
    keys:SetPropagateKeyboardInput(true)
    -- Tasten-Skripte erst nach der Weitergabe: Ein OnKeyDown-Skript schaltet die Tastatur des Rahmens ein. In Init
    -- gesetzt, verschluckte der Rahmen bei /reload oder Login im Kampf jede Taste bis Kampfende (PLAN_AUDIT_2026-11-22, U-01).
    keys:SetScript("OnKeyDown", GI._OnModifierKeyDown)
    keys:SetScript("OnKeyUp", GI._OnModifierKeyUp)
    keys:EnableKeyboard(true)
    stick:EnableKeyboard(false)
    stick:EnableGamePadButton(false)
    stick:SetPropagateKeyboardInput(false)
    stick:EnableGamePadStick(true)
    -- Mithörer für das Loslassen: Pad-Tasten an, gibt alles weiter (Bindungen und WoW bleiben unberührt).
    local watch = self._watchFrame
    watch:EnableKeyboard(false)
    watch:EnableGamePadStick(false)
    watch:SetPropagateKeyboardInput(true)
    watch:EnableGamePadButton(true)
    self._framesReady = true
    self:_SyncStick()
end

--- Stick-Rahmen nur sichtbar, solange ein Spiel aktiv ist. Show/Hide ist auch im Kampf erlaubt; ein versteckter
--- Rahmen bekommt keine Stick-Ereignisse, die Bewegung geht sofort wieder an WoW (Befund 2026-11-16: Spielende im
--- Kampf ließ die Bewegung sonst bis zum nächsten Kampfende gesperrt).
function GI:_SyncStick()
    local stick = self._stickFrame
    if not stick then return end
    local want = self._framesReady and self._map ~= nil or false
    if want then stick:Show() else stick:Hide() end
    local watch = self._watchFrame
    if watch then if want then watch:Show() else watch:Hide() end end
    self._stickOn = want
end

function GI:_Sync()
    self:_SyncStick()
    if InCombat() then
        self._pending = true
        -- Spiel im Kampf beendet, Pad-Tasten noch gebunden: WoW sperrt ClearOverrideBindings im Kampf. Einmal je Kampf
        -- ein Hinweis, dass Steuerkreuz und Tasten erst nach dem Kampf wieder WoW gehören (PLAN_AUDIT_2026-11-22, U-02).
        if self._map == nil and next(self._bound) and not self._combatHint then
            self._combatHint = true
            local L = ArcadiaNexus.GetLocaleTable and ArcadiaNexus.GetLocaleTable("UI")
            print("|cffffaa00[Arcadia]|r " .. tostring(L and L.pad_combat_release))
        end
        return
    end
    self._pending, self._combatHint = false, false
    self:_SetupFrames()
    local btn = self._button
    if btn then
        ClearOverrideBindings(btn)
        self._bound = {}
        local prefixes = GI.ModifierPrefixes()
        for button in pairs(self:_WantedBindings()) do
            for _, prefix in ipairs(prefixes) do
                SetOverrideBindingClick(btn, true, prefix .. button, GI.BUTTON_NAME, button)
            end
            self._bound[button] = true
        end
    end
end

--- Bindungs-Vorsätze für gehaltene Pad-Umschalttasten. Hält man z. B. L1 (= Alt), meldet WoW Kreuz als "ALT-PAD1"
--- (Befund 2026-11-17, Pinball: bei gehaltenem L1 ging keine andere Taste). Deshalb wird jede belegte Taste auch mit
--- allen Kombinationen der auf dem Pad liegenden Umschalttasten gebunden (WoW-Reihenfolge ALT, CTRL, SHIFT).
function GI.ModifierPrefixes()
    local mods = {}
    for _, m in ipairs({ { "ALT-", "RALT" }, { "CTRL-", "RCTRL" }, { "SHIFT-", "RSHIFT" } }) do
        if GI.ModifierButton(m[2]) then mods[#mods + 1] = m[1] end
    end
    local out = { "" }
    for _, m in ipairs(mods) do
        for i = 1, #out do out[#out + 1] = out[i] .. m end
    end
    -- Reihenfolge innerhalb der Vorsätze ist durch die Schleife bereits ALT, CTRL, SHIFT.
    return out
end

-- ── Aktivierung ──────────────────────────────────────────────

--- Spielfenster gewechselt (Fokusmodus): passendes Spiel aktivieren oder alles abschalten.
function GI:SetView(view, gameId)
    self._view, self._viewGameId = view, gameId
    self:_Apply()
end

--- Quelle der Ansicht „Bibliothek“ an- (frame) oder abmelden (nil). decl: Fokus-Hinweise wie input.focus.
function GI:SetLibrarySource(key, frame, decl)
    if frame then self._library[key] = { frame = frame, decl = decl } else self._library[key] = nil end
    self:_Apply()
end

--- Sichtbare Bibliotheks-Quelle nach GI.LIBRARY_ORDER: frame, decl (oder nil).
function GI:_LibraryRoot()
    for _, key in ipairs(GI.LIBRARY_ORDER) do
        local src = self._library[key]
        if src and src.frame.IsVisible and src.frame:IsVisible() then return src.frame, src.decl end
    end
    return nil
end

--- Läuft das Gamepad gerade in der Ansicht „Bibliothek“?
function GI.IsLibrary() return GI._map ~= nil and GI._libraryOn end

--- Wurzel bestimmen (Spielfenster vor Bibliothek) und alles danach ausrichten.
function GI:_Apply()
    local GR = ArcadiaNexus.GameRegistry
    local view, gameId = self._view, self._viewGameId
    local info = view and gameId and GR and GR.GetById and GR.GetById(gameId)
    local root, decl, library
    if info then
        root, decl = view, info.input
    else
        gameId = nil
        root, decl = self:_LibraryRoot()
        library = root ~= nil
    end
    local want = root ~= nil and GI.IsEnabled()
    if want and root == self._root and gameId == self._gameId and decl == self._decl and self._map ~= nil then return end
    self:ReleaseAll()
    self._gameId, self._decl, self._map, self._gameMap, self._focusMap, self._root = nil, nil, nil, nil, nil, nil
    self._libraryOn = false
    if want then
        -- Jedes Spielfenster: Fokus-Navigation (Schritt 6.6); Spiele mit input zusätzlich ihre Aktionen.
        -- Bibliothek: nur Fokus-Navigation.
        self._gameId, self._decl, self._root, self._libraryOn = gameId, decl, root, library or false
        self:_BuildMaps()
    end
    local GF = UI.GamepadFocus
    if GF then GF:SetRoot(want and root or nil, decl) end
    self._focusOn = nil
    self:_CheckMode()
    self:_Sync()
end

--- Spielaktionen, Fokus-Befehle und die Vereinigung (= gebundene Tasten) aufbauen.
function GI:_BuildMaps()
    self._gameMap = self._decl and self._decl.actions and GI.BuildMap(self._gameId, self._decl) or {}
    local GF = UI.GamepadFocus
    self._focusMap = GF and GF.Map(self._decl) or {}
    local all = {}
    for button, action in pairs(self._focusMap) do all[button] = action end
    for button, action in pairs(self._gameMap) do all[button] = action end
    self._map = all
end

--- Belegung neu lesen (nach Änderungen im Gamepad-Reiter).
function GI:Refresh()
    if self._map then
        self:ReleaseAll()
        self:_BuildMaps()
        self:_Sync()
    end
end

function GI:Init()
    if self._button then return end
    -- Ziel der Override-Bindungen: OnClick(self, padTaste, down) bei Druck und Loslassen.
    local btn = CreateFrame("Button", GI.BUTTON_NAME, UIParent)
    btn:RegisterForClicks("AnyDown", "AnyUp")
    btn:SetScript("OnClick", function(_, button, down)
        if GI.IsEmulated(button) then return end
        if down then GI:Press(button) else GI:Release(button) end
    end)
    btn:RegisterEvent("PLAYER_REGEN_ENABLED")
    btn:SetScript("OnEvent", function() if GI._pending then GI:_Sync() end end)
    self._button = btn

    -- Hört Umschalttasten mit; gibt jede Taste weiter (Weitergabe einmalig gesetzt, nie im Kampf). Die Skripte setzt
    -- _SetupFrames nach der Weitergabe (U-01); bis dahin hat der Rahmen keine Tastatur.
    local keys = CreateFrame("Frame", nil, UIParent)
    self._keyFrame = keys

    -- Stick: eigener Rahmen ohne Weitergabe (Tasten und Tastatur aus, damit nur der Stick betroffen ist).
    local stick = CreateFrame("Frame", nil, UIParent)
    stick:Hide()
    stick:SetScript("OnGamePadStick", function(_, name, x, y) GI:OnStick(name, x, y) end)
    self._stickFrame = stick

    -- Loslassen: Die Override-Bindung meldet nur das Drücken zuverlässig (Befund 2026-11-17). Dieser Rahmen hört
    -- OnGamePadButtonUp mit und gibt jede Taste weiter; emulierte Umschalttasten laufen über den Tastatur-Weg.
    local watch = CreateFrame("Frame", nil, UIParent)
    watch:Hide()
    watch:SetScript("OnGamePadButtonUp", function(_, button)
        -- Emulierte Umschalttasten melden ihr Loslassen ebenfalls hier (Befund 2026-11-17: L2/R2 hingen).
        if GI.IsEmulated(button) then GI:Release(button, "K:" .. button) else GI:Release(button) end
    end)
    -- Zweite Sicherung für L1/L2/R2: Solange eine emulierte Taste gehalten gilt, prüfen, ob WoW die zugehörige
    -- Umschalttaste (Shift/Strg/Alt) noch als gedrückt meldet.
    watch:SetScript("OnUpdate", function() GI:_CheckModifiers() end)
    self._watchFrame = watch
    self:_SetupFrames()
    -- Eine Bibliotheks-Quelle kann sich vor Init angemeldet haben (ohne Bindungen): neu anwenden, nicht überspringen.
    self._root = nil

    local FM = UI.FocusMode
    if FM and FM.AddViewListener then
        FM.AddViewListener(function(view, gameId) GI:SetView(view, gameId) end)
        self:SetView(FM.GetView())
    end
end

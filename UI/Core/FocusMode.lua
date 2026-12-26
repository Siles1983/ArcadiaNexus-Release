--[[
    ArcadiaNexus – Fokusmodus (Hub beim Spiel ausblenden)
    UI/Core/FocusMode.lua

    Roadmap 1.5, Schritt 2 (docs/rebuild/PLAN_ROADMAP_1.5.md, Abschnitt 4):
        - Solange ein Spielfenster im Hub sichtbar ist, schaltet eine F-Taste den übrigen Hub
          durchsichtig (Stärke einstellbar, 0 % = unsichtbar). Das Spielfenster bleibt voll sichtbar
          (SetIgnoreParentAlpha). Der Hub wird nie versteckt: OnHide des Hauptfensters verlässt das Spiel.
        - Die Taste wird per Override-Bindung abgefangen (Vorrang vor der Belegung des Spielers, ohne sie
          zu ändern), aber nur, solange ein Spielfenster sichtbar ist. Im Kampf werden Bindungen erst nach
          PLAYER_REGEN_ENABLED gesetzt oder entfernt.
        - Durchsichtige Hub-Elemente werden für die Maus gesperrt (unter 100 % Sichtbarkeit).
        - Automatisch beim Spielstart (GAME_SESSION_BEGIN), wieder eingeblendet beim Spielende
          (GAME_SESSION_END) und wenn das Spielfenster verschwindet.

    Einstellungen (ClientSettingsStore): focusAuto (bool), focusKey ("F1"–"F12"), focusAlpha (0–100, Schritt 5),
    focusFadeMs (0–1200, Schritt 100), focusBarAlpha (30–100, Schritt 5).

    Überblenden (docs/rebuild/PLAN_FOKUSMODUS_FEINSCHLIFF.md, Schritt 1):
        - Ausblenden dauert focusFadeMs (0 = sofort), Einblenden höchstens 0,3 s (F-3, E-F4).
        - Ein Übergang startet immer beim aktuellen Wert; die Dauer gilt für die volle Strecke 1 → focusAlpha,
          eine Teilstrecke (Umkehr mitten im Übergang) dauert anteilig.
        - Maussperre sofort zu Beginn des Ausblendens, Freigabe sofort zu Beginn des Einblendens.
        - Spielfenster weg oder gewechselt, Hauptfenster zu: sofort, ohne Übergang.
        - OnUpdate nur während eines Übergangs (und im Fokus für die Leiste, Schritt 3).
    Controlsleiste (Schritt 2): Schiene/Pfosten blenden im selben Takt wie der Hub aus, ein eigener Rahmen ein
    (UI.GameControlsBar.SetFocusBlend). Bei 100 % Sichtbarkeit bleibt die Leiste unverändert.
    Schritt 3: Im Fokus wird die Leiste auf max(focusBarAlpha, focusAlpha) gedimmt (nie blasser als der Hub).
    Voll sichtbar (Übergang focusHoverMs), solange die Maus darüber steht, ein Dropdown der Leiste offen ist
    oder der Gamepad-Fokusrahmen sichtbar ist. Abfrage alle 0,05 s, nur im Fokus und nur unter 100 %.
]]

local ArcadiaNexus = _G.ArcadiaNexus
local UI = ArcadiaNexus.UI

local FM = {}
UI.FocusMode = FM

FM.KEYS = { "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12" }
FM.DEFAULT_KEY = "F9"
FM.DEFAULT_ALPHA = 0
FM.ALPHA_STEP = 5
FM.FADE_MAX_MS = 1200
FM.FADE_STEP_MS = 100
FM.DEFAULT_FADE_MS = 800
FM.FADE_IN_MAX_MS = 300
FM.BAR_MIN = 30
FM.DEFAULT_BAR_ALPHA = 30
FM.HOVER_POLL = 0.05
FM.DEFAULT_HOVER_MS = 200
FM.BUTTON_NAME = "ArcadiaNexusFocusToggleButton"

local VALID_KEY = {}
for _, k in ipairs(FM.KEYS) do VALID_KEY[k] = true end

local function CS() return ArcadiaNexus.ClientSettingsStore end

-- ── Einstellungen ────────────────────────────────────────────

function FM.GetAuto()
    local s = CS()
    return s and s.GetFlag("focusAuto", false) or false
end

function FM.SetAuto(on)
    local s = CS()
    if s then s.SetFlag("focusAuto", on) end
end

function FM.GetKey()
    local s = CS()
    local k = s and s.GetString and s.GetString("focusKey", FM.DEFAULT_KEY)
    return VALID_KEY[k] and k or FM.DEFAULT_KEY
end

function FM.SetKey(key)
    if not VALID_KEY[key] then return false end
    local s = CS()
    if s and s.SetString then s.SetString("focusKey", key) end
    FM:_SyncBinding()
    return true
end

--- Rundet auf 0–100 und den Schritt; nil bei ungültiger Eingabe.
function FM.NormalizeAlpha(v)
    v = tonumber(v)
    if not v or v ~= v then return nil end
    v = math.floor(v / FM.ALPHA_STEP + 0.5) * FM.ALPHA_STEP
    if v < 0 then v = 0 elseif v > 100 then v = 100 end
    return v
end

function FM.GetAlpha()
    local s = CS()
    return FM.NormalizeAlpha(s and s.GetNumber("focusAlpha", FM.DEFAULT_ALPHA)) or FM.DEFAULT_ALPHA
end

--- Speichert die Sichtbarkeit in Prozent. Rückgabe: gespeicherter Wert oder nil (ungültig, nichts geändert).
function FM.SetAlpha(v)
    v = FM.NormalizeAlpha(v)
    if not v then return nil end
    local s = CS()
    if s then s.SetNumber("focusAlpha", v) end
    -- Im Fokus sofort (Slider-Rückmeldung); läuft gerade das Ausblenden, geht es zum neuen Ziel weiter.
    if FM._faded then FM:_Apply(FM._tween and FM.GetFadeMs() or 0) end
    return v
end

--- Rundet auf 0–1200 ms und den Schritt; nil bei ungültiger Eingabe.
function FM.NormalizeFadeMs(v)
    v = tonumber(v)
    if not v or v ~= v then return nil end
    v = math.floor(v / FM.FADE_STEP_MS + 0.5) * FM.FADE_STEP_MS
    if v < 0 then v = 0 elseif v > FM.FADE_MAX_MS then v = FM.FADE_MAX_MS end
    return v
end

function FM.GetFadeMs()
    local s = CS()
    return FM.NormalizeFadeMs(s and s.GetNumber("focusFadeMs", FM.DEFAULT_FADE_MS)) or FM.DEFAULT_FADE_MS
end

--- Speichert die Dauer des Ausblendens. Rückgabe: gespeicherter Wert (ms) oder nil (ungültig, nichts geändert).
function FM.SetFadeMs(v)
    v = FM.NormalizeFadeMs(v)
    if not v then return nil end
    local s = CS()
    if s then s.SetNumber("focusFadeMs", v) end
    return v
end

--- Rundet auf 30–100 und den Schritt; nil bei ungültiger Eingabe.
function FM.NormalizeBarAlpha(v)
    v = FM.NormalizeAlpha(v)
    if v and v < FM.BAR_MIN then v = FM.BAR_MIN end
    return v
end

function FM.GetBarAlpha()
    local s = CS()
    return FM.NormalizeBarAlpha(s and s.GetNumber("focusBarAlpha", FM.DEFAULT_BAR_ALPHA)) or FM.DEFAULT_BAR_ALPHA
end

--- Speichert die Sichtbarkeit der Controlsleiste im Fokus (%). Rückgabe: gespeicherter Wert oder nil.
function FM.SetBarAlpha(v)
    v = FM.NormalizeBarAlpha(v)
    if not v then return nil end
    local s = CS()
    if s then s.SetNumber("focusBarAlpha", v) end
    FM:_ApplyBar()
    FM:_SyncTicker()
    return v
end

--- Einblenden: höchstens 0,3 s, nie langsamer als das Ausblenden (0 = sofort).
function FM.GetFadeInMs()
    return math.min(FM.GetFadeMs(), FM.FADE_IN_MAX_MS)
end

--- Sekunden für den Slider (0–1,2, Schritt 0,1). Komma wird als Dezimaltrenner akzeptiert.
function FM.GetFadeSeconds()
    return FM.GetFadeMs() / 1000
end

function FM.SetFadeSeconds(v)
    if type(v) == "string" then v = v:gsub(",", ".") end
    v = tonumber(v)
    if not v then return nil end
    local ms = FM.SetFadeMs(v * 1000)
    return ms and ms / 1000
end

-- ── Zustand ──────────────────────────────────────────────────

FM._main = nil       -- ArcadiaNexus_MainFrame
FM._view = nil       -- sichtbares Spielfenster (Container)
FM._viewId = nil
FM._faded = false
FM._blocked = nil    -- { { frame, mouse, wheel }, ... }
FM._bound = nil      -- Taste der aktiven Override-Bindung
FM._autoFor = nil    -- Spiel, dessen Session begonnen hat, bevor sein Fenster sichtbar war
FM._alpha = 1        -- aktuelle Sichtbarkeit des Hubs (auch mitten im Übergang)
FM._tween = nil      -- { from, to, dur, t } während eines Übergangs
FM._animFrame = nil  -- Helferframe; OnUpdate nur während eines Übergangs oder im Fokus mit gedimmter Leiste
FM._ticking = false
FM._hover = 0        -- 0 = Leiste gedimmt, 1 = voll sichtbar (Maus, Dropdown, Gamepad)
FM._held = false
FM._pollT = math.huge

function FM.IsFaded() return FM._faded end
function FM.GetView() return FM._view, FM._viewId end

local function Containers(fn)
    local GR = ArcadiaNexus.GameRegistry
    if not (GR and GR.Iterate) then return end
    GR.Iterate(GR.FILTER_REGISTRY, function(info)
        local c = GR.GetContainer(info.id)
        if c then fn(info.id, c) end
    end)
end

local function FindView()
    local view, id
    Containers(function(gameId, c)
        if not view and c.IsVisible and c:IsVisible() then view, id = c, gameId end
    end)
    return view, id
end

-- ── Maussperre für den durchsichtigen Hub ────────────────────

local function Disable(list, f)
    local ok, mouse = pcall(f.IsMouseEnabled, f)
    local ok2, wheel = pcall(f.IsMouseWheelEnabled, f)
    mouse = ok and mouse or false
    wheel = ok2 and wheel or false
    if mouse or wheel then
        list[#list + 1] = { frame = f, mouse = mouse, wheel = wheel }
        if mouse then f:EnableMouse(false) end
        if wheel then f:EnableMouseWheel(false) end
    end
end

local function DisableTree(list, f)
    if f._focusExempt then return end
    Disable(list, f)
    for _, child in ipairs({ f:GetChildren() }) do DisableTree(list, child) end
end

--- Dialog, der auch bei ausgeblendetem Hub zu sehen und zu bedienen ist (UI.ShowChoicePopup; Audit 1.3.0, N-018).
function FM.Exempt(frame)
    frame._focusExempt = true
    if frame.SetIgnoreParentAlpha then frame:SetIgnoreParentAlpha(true) end
end

--- Sperrt alle Hub-Frames außer dem Spielfenster (und dessen Inhalt) für die Maus.
function FM:_Block()
    if self._blocked or not self._main then return end
    local list, path = {}, {}
    local p = self._view and self._view:GetParent()
    while p and p ~= self._main do path[p] = true; p = p:GetParent() end
    local function Walk(frame)
        Disable(list, frame)
        for _, child in ipairs({ frame:GetChildren() }) do
            if child ~= self._view then
                if path[child] then Walk(child) else DisableTree(list, child) end
            end
        end
    end
    Walk(self._main)
    self._blocked = list
end

function FM:_Unblock()
    local list = self._blocked
    self._blocked = nil
    if not list then return end
    for _, rec in ipairs(list) do
        if rec.mouse then rec.frame:EnableMouse(true) end
        if rec.wheel then rec.frame:EnableMouseWheel(true) end
    end
end

-- ── Darstellung ──────────────────────────────────────────────

local function Ease(x)
    return x * x * (3 - 2 * x)
end

--- Fortschritt der Fokus-Darstellung: 0 = Hub voll da, 1 = Hub auf der eingestellten Sichtbarkeit.
function FM:GetBlend()
    local span = 1 - FM.GetAlpha() / 100
    if span <= 0 then return 0 end
    local t = (1 - (self._alpha or 1)) / span
    if t < 0 then return 0 elseif t > 1 then return 1 end
    return t
end

function FM:_SetHubAlpha(a)
    self._alpha = a
    if self._main then self._main:SetAlpha(a) end
    local GCB = UI.GameControlsBar
    if self._view and GCB and GCB.SetFocusBlend then GCB.SetFocusBlend(self._view, self:GetBlend()) end
    self:_ApplyBar()
end

-- ── Controlsleiste im Fokus (Schritt 3) ─────────────────────

--- Sichtbarkeit der gedimmten Leiste (0,3–1): nie blasser als der Hub.
function FM.GetBarDim()
    return math.max(FM.GetBarAlpha(), FM.GetAlpha()) / 100
end

local function HoverSeconds()
    local L = ArcadiaNexus.Layout
    local ms = L and L.gameControls and L.gameControls.focusHoverMs or FM.DEFAULT_HOVER_MS
    return ms / 1000
end

function FM:_ApplyBar()
    local GCB = UI.GameControlsBar
    if not (self._view and GCB and GCB.SetFocusDim) then return end
    GCB.SetFocusDim(self._view, 1 - self:GetBlend() * (1 - FM.GetBarDim()) * (1 - self._hover))
end

function FM:_IsHeld()
    local GCB, view = UI.GameControlsBar, self._view
    if GCB and view and (GCB.IsMouseOver(view) or GCB.IsMenuOpen(view)) then return true end
    local GF = UI.GamepadFocus
    return GF and GF.IsShown and GF.IsShown() and true or false
end

--- Die Leiste braucht die Abfrage nur im Fokus, unter 100 % und wenn das Spiel eine Leiste hat.
function FM:_NeedsPoll()
    local GCB = UI.GameControlsBar
    return self._faded and self._view ~= nil and GCB ~= nil and FM.GetBarDim() < 1
        and #GCB.GetBars(self._view) > 0
end

function FM:_PollBar(elapsed)
    self._pollT = self._pollT + elapsed
    if self._pollT >= FM.HOVER_POLL then
        self._pollT = 0
        self._held = self:_IsHeld()
    end
    local goal = self._held and 1 or 0
    if self._hover == goal then return end
    local step = elapsed / HoverSeconds()
    if goal > self._hover then
        self._hover = math.min(goal, self._hover + step)
    else
        self._hover = math.max(goal, self._hover - step)
    end
    self:_ApplyBar()
end

function FM:_OnUpdate(elapsed)
    elapsed = elapsed or 0
    if self._tween then self:_Step(elapsed) end
    if self:_NeedsPoll() then self:_PollBar(elapsed) end
    self:_SyncTicker()
end

--- OnUpdate an, solange ein Übergang läuft oder die Leiste beobachtet wird; sonst aus.
function FM:_SyncTicker()
    local f = self._animFrame
    if not f then return end
    local need = self._tween ~= nil or self:_NeedsPoll()
    if need == self._ticking then return end
    self._ticking = need
    if need then
        self._pollT = math.huge
        f:SetScript("OnUpdate", function(_, elapsed) FM:_OnUpdate(elapsed) end)
    else
        f:SetScript("OnUpdate", nil)
    end
end

function FM:_StopTween()
    self._tween = nil
    self:_SyncTicker()
end

--- Ende des Übergangs (oder sofortiges Setzen): Ist der Hub wieder voll da, folgt das Spielfenster wieder dem Hub.
function FM:_Settle()
    if not self._faded and self._view and self._alpha >= 1 then
        self._view:SetIgnoreParentAlpha(false)
    end
end

function FM:_Step(elapsed)
    local tw = self._tween
    if not tw then return self:_StopTween() end
    tw.t = tw.t + (elapsed or 0)
    local x = tw.dur > 0 and tw.t / tw.dur or 1
    if x >= 1 then
        self:_SetHubAlpha(tw.to)
        self:_StopTween()
        self:_Settle()
        return
    end
    self:_SetHubAlpha(tw.from + (tw.to - tw.from) * Ease(x))
end

--- Startet den Übergang zum Ziel ab dem aktuellen Wert. durMs gilt für die volle Strecke 1 → focusAlpha.
function FM:_TweenTo(target, durMs)
    local cur = self._alpha or 1
    local span = 1 - FM.GetAlpha() / 100
    local dist = math.abs(target - cur)
    if not durMs or durMs <= 0 or dist < 0.001 or span <= 0 or not self._animFrame then
        self:_StopTween()
        self:_SetHubAlpha(target)
        self:_Settle()
        return
    end
    local dur = durMs / 1000 * math.min(1, dist / span)
    self._tween = { from = cur, to = target, dur = dur, t = 0 }
    self:_SyncTicker()
end

--- Zeigt den Zustand an. durMs: Dauer für die volle Strecke (nil/0 = sofort).
function FM:_Apply(durMs)
    local main, view = self._main, self._view
    if not main then return end
    if self._faded and view then
        local a = FM.GetAlpha() / 100
        view:SetIgnoreParentAlpha(true)
        if a < 1 then self:_Block() else self:_Unblock() end
        self:_TweenTo(a, durMs)
    else
        self:_Unblock()
        self:_TweenTo(1, durMs)
    end
end

--- on: aus- bzw. einblenden. instant = ohne Übergang.
function FM:SetFaded(on, instant)
    on = on and self._view ~= nil or false
    self._faded = on
    local dur = 0
    if not instant then dur = on and FM.GetFadeMs() or FM.GetFadeInMs() end
    self:_Apply(dur)
end

function FM:Toggle()
    if not self._view then return end
    self:SetFaded(not self._faded)
end

-- ── Taste (Override-Bindung) ─────────────────────────────────

function FM:_SyncBinding()
    local btn = self._button
    if not btn then return end
    local want = nil
    if self._view and self._main and self._main:IsVisible() then want = FM.GetKey() end
    if want == self._bound then self._pendingBind = false; return end
    if InCombatLockdown and InCombatLockdown() then
        self._pendingBind = true
        return
    end
    self._pendingBind = false
    ClearOverrideBindings(btn)
    if want then SetOverrideBindingClick(btn, true, want, FM.BUTTON_NAME) end
    self._bound = want
end

-- ── Ereignisse ───────────────────────────────────────────────

--- Andere UI-Module (Gamepad) erfahren, welches Spielfenster sichtbar ist: fn(view, gameId) bzw. fn(nil, nil).
FM._viewListeners = {}
function FM.AddViewListener(fn)
    FM._viewListeners[#FM._viewListeners + 1] = fn
end

function FM:_OnViewChanged()
    local view, id = FindView()
    if view ~= self._view then
        if self._faded or self._tween or self._alpha < 1 then
            self._faded = false
            self:_Apply(0)
        end
        self._view, self._viewId = view, id
        self._hover, self._held = 0, false
        for _, fn in ipairs(self._viewListeners) do
            local ok, err = pcall(fn, view, id)
            if not ok and GH_LogError then GH_LogError("FocusMode", "View-Listener: " .. tostring(err)) end
        end
    end
    if view and self._autoFor == id then
        self._autoFor = nil
        self:SetFaded(true)
    end
    self:_SyncBinding()
end

function FM:_OnSessionBegin(gameId)
    if not FM.GetAuto() then return end
    if self._view and self._viewId == gameId then
        self:SetFaded(true)
    else
        self._autoFor = gameId
    end
end

function FM:_OnSessionEnd()
    self._autoFor = nil
    if self._faded then self:SetFaded(false) end
end

--- Einmalig nach dem Aufbau des Hubs und der Renderer (MainFrame Init).
function FM:Init(main)
    if self._main or not main then return end
    self._main = main

    local btn = CreateFrame("Button", FM.BUTTON_NAME, UIParent)
    btn:SetScript("OnClick", function() FM:Toggle() end)
    self._button = btn

    self._animFrame = CreateFrame("Frame")

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function()
        if FM._pendingBind then FM:_SyncBinding() end
    end)
    self._eventFrame = ev

    local function changed() FM:_OnViewChanged() end
    Containers(function(_, c)
        if c.HookScript then
            c:HookScript("OnShow", changed)
            c:HookScript("OnHide", changed)
        end
    end)
    main:HookScript("OnShow", changed)
    main:HookScript("OnHide", changed)

    local bus = ArcadiaNexus.EventBus
    if bus then
        bus:On("GAME_SESSION_BEGIN", function(gameId) FM:_OnSessionBegin(gameId) end)
        bus:On("GAME_SESSION_END", function() FM:_OnSessionEnd() end)
    end
    self:_OnViewChanged()
end

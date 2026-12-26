local ArcadiaNexus = _G.ArcadiaNexus
--[[
    Argus – Final Assault – Eingabe-Anbindung (Phase 1b)
    Games/ArgusFinalAssault/Render/Input.lua

    Umsetzungsvertrag §6.2–6.4: Tastatur über einen unbenannten Key-Frame am Spielfeld (UI.SetKeyPropagation, im Kampf
    ändert die Funktion selbst nichts), Maus über das Feld (OnMouseDown/Up, Zeigerposition einmal je Frame im
    Renderer), Gamepad über RegisterGame{ input } mit demselben Handler wie die Tastatur. Alle Wege enden in
    AFA_Engine:KeyDown/KeyUp/MouseButton/MouseMove.
]]

local A = _G.ArcadiaNexus
local GAME_ID = "ARGUSASSAULT"
local In = {}
A.AFA_Input = In

In.KEYMAP = {
    UP = "UP", W = "UP", DOWN = "DOWN", S = "DOWN", LEFT = "LEFT", A = "LEFT", RIGHT = "RIGHT", D = "RIGHT",
    SPACE = "FIRE", LSHIFT = "FOCUS", RSHIFT = "FOCUS", K = "ABILITY", ESCAPE = "PAUSE", P = "PAUSE",
}

--- WoW-Tastenname → Spielaktion oder nil.
function In.Map(key)
    if type(key) ~= "string" then return nil end
    return In.KEYMAP[string.upper(key)]
end

local function Engine() return A.AFA_Engine end
--- Briefing vor dem Level (Phase 4.4) nimmt Feuer/Esc an, solange es offen ist.
local function Briefing(action)
    local R = A.AFA_Renderer
    return R and R.BriefingKey and R:BriefingKey(action) or false
end

--- Gamepad-Deklaration für RegisterGame (§6.4). Diagonalen entstehen aus zwei gehaltenen Richtungen.
In.PAD = {
    actions = {
        { id = "MOVE_UP",    key = "UP",     pad = "PADDUP",       hold = true, labelKey = "pad_action_up" },
        { id = "MOVE_DOWN",  key = "DOWN",   pad = "PADDDOWN",     hold = true, labelKey = "pad_action_down" },
        { id = "MOVE_LEFT",  key = "LEFT",   pad = "PADDLEFT",     hold = true, labelKey = "pad_action_left" },
        { id = "MOVE_RIGHT", key = "RIGHT",  pad = "PADDRIGHT",    hold = true, labelKey = "pad_action_right" },
        { id = "FIRE",       key = "SPACE",  pad = "PAD1",         hold = true, labelKey = "pad_action_fire" },
        { id = "FOCUS",      key = "LSHIFT", pad = "PADRSHOULDER", hold = true, labelKey = "afa_pad_focus" },
        { id = "ABILITY",    key = "K",      pad = "PAD2",         labelKey = "afa_pad_ability" },
        { id = "PAUSE",      key = "ESCAPE", pad = "PADFORWARD",   labelKey = "pad_action_pause" },
    },
    send = function(key, down)
        local action = In.Map(key)
        if not action then return end
        if down then
            if not Briefing(action) then Engine():KeyDown(action) end
        else
            Engine():KeyUp(action)
        end
    end,
    -- K-1 (PLAN_K1_ANALOGSTICK): linker Stick stufenlos statt vier Richtungen; Ausschlag = Tempo. Das Steuerkreuz
    -- bleibt über MOVE_* belegbar; die Engine nimmt gehaltene Richtungstasten vor dem Stick.
    stick = {
        mode = "analog",
        move = function(x, y) Engine():StickMove(x, y) end,
    },
    -- Fokus-Navigation (PR-09, Phase 4.7): Slot-Menü, Karte, Hangar, Briefing und Ergebnis liegen außerhalb der
    -- Sitzung bzw. im Dialog und sind damit ohnehin im Fokusmodus; das Pause-Menü verlangt ihn während der Runde.
    focus = {
        exclude = function(f) local R = A.AFA_Renderer; return R ~= nil and R:PadExclude(f) end,
        when = function() return Engine().state == "PAUSED" end,
        back = function() local R = A.AFA_Renderer; if R then R:PadBack() end end,
        preferred = function() local R = A.AFA_Renderer; return R and R:PadPreferred() or nil end,
        actions = {
            { id = "AFA_START", pad = "PADFORWARD", labelKey = "pad_action_pause",
              run = function() local R = A.AFA_Renderer; if R then R:PadStart() end end },
        },
    },
}

--- Key-Frame am Eltern-Frame anlegen (einmal).
function In:Attach(parent)
    if self.keyFrame then return self.keyFrame end
    local UI = A.UI
    local kf = CreateFrame("Frame", nil, parent)
    kf:SetAllPoints(parent)
    UI.SetKeyPropagation(kf, true)
    kf:EnableKeyboard(false)
    kf:SetScript("OnKeyDown", function(f, key)
        if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then UI.SetKeyPropagation(f, true); return end
        if A.DevKey and A.DevKey(GAME_ID, key) then UI.SetKeyPropagation(f, false); return end
        local action = In.Map(key)
        local used = action ~= nil and (Briefing(action) or Engine():KeyDown(action))
        UI.SetKeyPropagation(f, not used)
    end)
    kf:SetScript("OnKeyUp", function(_, key)
        local action = In.Map(key)
        if action then Engine():KeyUp(action) end
    end)
    self.keyFrame = kf
    return kf
end

--- Tastatur nur annehmen, solange ein Spiel läuft (sonst geht jede Taste an WoW).
function In:SetActive(on)
    local kf = self.keyFrame
    if not kf then return end
    kf:EnableKeyboard(on and true or false)
    if not on then A.UI.SetKeyPropagation(kf, true) end
end

--- Maustasten am Spielfeld (Links Feuer bei „Halten/Umschalten“, Rechts Präzision, Mitte Fähigkeit).
function In:AttachMouse(field)
    field:EnableMouse(true)
    field:SetScript("OnMouseDown", function(_, button) Engine():MouseButton(button, true) end)
    field:SetScript("OnMouseUp", function(_, button) Engine():MouseButton(button, false) end)
end

--- Zeigerposition in Welteinheiten (einmal je Frame aus dem Renderer). k = px je WE.
function In.CursorToWorld(field, k)
    local cx, cy = GetCursorPosition()
    local s = field:GetEffectiveScale()
    local left, bottom = field:GetLeft(), field:GetBottom()
    if not (cx and s and s > 0 and left and bottom and k and k > 0) then return 0, 0, false end
    local x, y = (cx / s - left) / k, (cy / s - bottom) / k
    return x, y, field:IsMouseOver() and true or false
end

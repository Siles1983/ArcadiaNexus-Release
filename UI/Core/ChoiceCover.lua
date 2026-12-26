--[[
    ArcadiaNexus – UI/Core/ChoiceCover.lua
    Option `cover` von UI.ShowChoicePopup (PLAN_AUDIT_2026-11-22, M-09).

    Ein Auswahlfenster liegt normal auf DIALOG. Liegt ein mausaktives Fenster darüber (etwa ein Ergebnis-Overlay
    auf FULLSCREEN_DIALOG), wäre es nicht klickbar. Mit `cover = frame` hebt ShowChoicePopup das Fenster über diesen
    Frame und legt einen Mausschild darüber, damit dessen Knöpfe solange nicht reagieren.

    Der Schild ist ein Kind des Auswahlfensters: Er verschwindet mit jedem Verbergen des Fensters (auch über
    popup:Hide() oder das Schließen des Elternfensters). Verschwindet der abgedeckte Frame, wird der Schild gelöst.
    Strata und FrameLevel werden beim Lösen auf den Stand vor dem Anheben zurückgesetzt.
]]

local ArcadiaNexus = _G.ArcadiaNexus
ArcadiaNexus.UI = ArcadiaNexus.UI or {}
local UI = ArcadiaNexus.UI

local POPUP_ABOVE_SHIELD = 20

local function TopMouseLevel(frame, best)
    if frame and frame.IsMouseEnabled and frame:IsMouseEnabled() then
        best = math.max(best or 0, frame.GetFrameLevel and frame:GetFrameLevel() or 0)
    end
    if frame and frame.GetChildren then
        local children = { frame:GetChildren() }
        for i = 1, #children do
            best = TopMouseLevel(children[i], best)
        end
    end
    return best or 1
end

local function Buttons(popup)
    local out = {}
    for _, key in ipairs({ "btn1", "btn2", "prevBtn", "nextBtn" }) do
        local btn = popup[key]
        if btn and btn.GetFrameLevel and btn.SetFrameLevel then out[#out + 1] = btn end
    end
    return out
end

--- Löst die Abdeckung: Schild aus, Strata/FrameLevel auf den Stand vor dem Anheben. Idempotent.
function UI.ReleaseChoiceCover(popup)
    if not popup then return end
    if popup._coverShield then popup._coverShield:Hide() end
    local saved = popup._coverSaved
    popup._coverFrame, popup._coverSaved = nil, nil
    if not saved then return end
    if saved.strata and popup.SetFrameStrata then popup:SetFrameStrata(saved.strata) end
    if saved.level and popup.SetFrameLevel then popup:SetFrameLevel(saved.level) end
    for i = 1, #saved.buttons do
        local item = saved.buttons[i]
        item.frame:SetFrameLevel(item.level)
    end
end

local function HookCoverHide(cover)
    if cover._anChoiceCoverHooked or not cover.HookScript then return end
    cover._anChoiceCoverHooked = true
    cover:HookScript("OnHide", function(self)
        for _, popup in pairs(UI._choicePopups or {}) do
            if popup._coverFrame == self then UI.ReleaseChoiceCover(popup) end
        end
    end)
end

--- Hebt `popup` über `cover`. Ohne sichtbaren `cover` wird eine bestehende Abdeckung gelöst.
function UI.ApplyChoiceCover(popup, cover)
    if not popup then return end
    if not cover or not cover.IsShown or not cover:IsShown() then
        UI.ReleaseChoiceCover(popup)
        return
    end
    if popup._coverFrame and popup._coverFrame ~= cover then UI.ReleaseChoiceCover(popup) end
    if not popup._coverSaved then
        local buttons = {}
        local list = Buttons(popup)
        for i = 1, #list do buttons[i] = { frame = list[i], level = list[i]:GetFrameLevel() } end
        popup._coverSaved = {
            strata = popup.GetFrameStrata and popup:GetFrameStrata() or "DIALOG",
            level = popup.GetFrameLevel and popup:GetFrameLevel() or 1,
            buttons = buttons,
        }
    end
    local shield = popup._coverShield
    if not shield then
        shield = CreateFrame("Frame", nil, popup)
        shield:EnableMouse(true)
        if shield.EnableKeyboard then shield:EnableKeyboard(false) end
        popup._coverShield = shield
    end
    local strata = cover.GetFrameStrata and cover:GetFrameStrata() or "FULLSCREEN_DIALOG"
    local shieldLevel = TopMouseLevel(cover) + 1
    shield:ClearAllPoints()
    shield:SetAllPoints(cover)
    shield:SetFrameStrata(strata)
    shield:Show()
    local level = shieldLevel + POPUP_ABOVE_SHIELD
    popup:SetFrameStrata(strata)
    popup:SetFrameLevel(level)
    local list = Buttons(popup)
    for i = 1, #list do list[i]:SetFrameLevel(level + 1) end
    -- Erst jetzt: popup:SetFrameLevel verschiebt seine Kinder mit, der Schild läge sonst unter `cover` oder über dem Fenster.
    shield:SetFrameLevel(shieldLevel)
    if popup.Raise then popup:Raise() end
    popup._coverFrame = cover
    HookCoverHide(cover)
end
